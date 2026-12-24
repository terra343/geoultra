; gush: the files a word of cp, mv or rm stands for (#89). A word is one
; path; a pattern with too many matches for the command line (parse.s
; Expand: GLOB_MARK in front) is all of them, one after the other. Their
; names are read into gush's REU before the first is used, as the command
; changes the folder it walks. Own code.

        .include "geos.inc"
        .include "gush.inc"

        .import FileEngine, argLo, argHi, Say, failed, FailPath
        .export FilesOf, NextFile, stopped
        .exportzp filePtr

StashRAM        = $C2C8         ; GEOS jump table
FetchRAM        = $C2CB
GLOB_BANK       = 3             ; the REU: prog.s's HIGH_BANK, which is in
                                ; use only while a desk accessory runs
NAME_LEN        = 64            ; a name's room there: 1024 in the bank
NAMES_HI        = 4             ; 1024 / 256
FE_END_OF_DIR   = $48           ; (engine.inc)

        .segment "ZEROPAGE"

filePtr:        .res 2          ; the file at hand: its path

        .segment "CODE"

; FilesOf: word X's first file: filePtr and r0 = its path, C clear. C set:
; none (nothing matches any more: nothing said; more than 1024: said).
; Then NextFile for the others. Destroys A, X, Y, r0-r3.
FilesOf:
        lda argLo,x
        sta filePtr
        sta r0L
        lda argHi,x
        sta filePtr+1
        sta r0H
        ldy #0
        sty left
        sty left+1
        lda (filePtr),y
        cmp #GLOB_MARK
        beq @many
        clc                     ; (a path)
        rts
@many:  sty folder              ; the pattern to globPath; folder: the
@copy:  iny                     ; length up to its last "/"
        lda (filePtr),y
        sta globPath-1,y
        beq @open
        cmp #'/'
        bne @copy
        sty folder
        beq @copy               ; (always: Z is still cmp's)
@open:  lda #<globPath
        sta r0L
        lda #>globPath
        sta r0H
        lda #FE_OPENDIR
        jsr FileEngine
        sta handle
        txa
        bne @none
@entry: lda #<info
        sta r1L
        lda #>info
        sta r1H
        lda #<name
        sta r2L
        lda #>name
        sta r2H
        lda #0
        sta r3L
        sta r3H
        ldy handle
        lda #FE_READDIR
        jsr FileEngine
        txa
        bne @close
        lda left+1
        cmp #NAMES_HI
        bcs @toomany
        jsr NameAt
        jsr StashRAM
        inc left
        bne @entry
        inc left+1
        bne @entry              ; (always)
@close: txa                     ; (a listing broken off: nothing done
        pha                     ; with half of it)
        jsr Close
        pla
        tax
        cpx #FE_END_OF_DIR
        bne @broken
        lda #0                  ; from the first
        sta next
        sta next+1
        beq NextFile            ; (always)
@toomany:
        jsr Close
        inc failed
        ldtext T_SH_MANYNAMES
        jsr Say
@none:  sec
        rts
@broken:
        lda #<globPath
        ldy #>globPath
        jsr FailPath
        sec
        rts

Close:  ldy handle
        lda #FE_CLOSE
        jmp FileEngine

; NextFile: the next file of the word FilesOf was called for, as there. C
; set: no more, or the command was stopped (RUN/STOP). Destroys A, X, Y,
; r0-r3.
NextFile:
        lda stopped
        bne @no
        lda next
        cmp left
        lda next+1
        sbc left+1
        bcs @no                 ; (a plain path: left 0)
        lda left                ; (NameAt counts with left)
        pha
        lda left+1
        pha
        lda next
        sta left
        lda next+1
        sta left+1
        jsr NameAt
        pla
        sta left+1
        pla
        sta left
        jsr FetchRAM
        inc next
        bne :+
        inc next+1
:       ldx folder              ; the folder part, the name
        ldy #0
@name:  lda name,y
        beq @got
        cmp #'/'                ; (a "/" of the name: NAME_SLASH, #26)
        bne :+
        lda #NAME_SLASH
:       sta globPath,x
        inx
        beq @no                 ; (too long: cannot be, the engine listed it)
        iny
        bne @name
@got:   sta globPath,x          ; (its end: A = 0)
        lda #<globPath
        sta filePtr
        sta r0L
        lda #>globPath
        sta filePtr+1
        sta r0H
        clc
        rts
@no:    sec
        rts

; NameAt: r0-r3L for the transfer of name `left`: name, its place in the
; REU (left * 64), its length, GLOB_BANK. Destroys A.
NameAt: lda left+1
        sta r1H
        lda left
        sta r1L
        lda #0                  ; * 64: * 256 / 4
        lsr r1H
        ror r1L
        ror a
        lsr r1H
        ror r1L
        ror a
        ldx r1L                 ; (the middle byte is the address's high one)
        stx r1H
        sta r1L
        lda #<name
        sta r0L
        lda #>name
        sta r0H
        lda #NAME_LEN
        sta r2L
        lda #0
        sta r2H
        lda #GLOB_BANK
        sta r3L
        rts

        .segment "DATA"

stopped:        .byte 0         ; RUN/STOP in this command (files.s Options: 0)
handle:         .byte 0
folder:         .byte 0
left:           .word 0         ; the pattern's names
next:           .word 0         ; the next one to use

        .segment "HIGHBSS"

globPath:       .res 256
        .segment "BSS"
name:           .res NAME_LEN
info:           .res 16
