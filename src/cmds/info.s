; info: what a file is: an external gush command in /e/bin (docs/reference/
; GUSH_COMMANDS.md; #83; geoShell has the idea, none of its code or texts is
; used): its kind, size and date, and for a GEOS file what its header says:
; class, author, the program that made it, and the comment. The lines are the
; desktop's info box's texts (lang/texts.txt KIND_, SIZE_, INFO_), so both say
; the same in every language. Own code, GeoUltra.

        .include "geos.inc"
        .include "gushapi.inc"

ERR_WORDS       = $F9           ; (gush.inc: the wrong words for the command)
FI_KIND         = 0             ; FE_STAT's info block (FILE_ENGINE.md)
FI_GTYPE        = 3
FI_SIZE         = 4
FI_DATE         = 8
K_FOLDER        = 2             ; its kinds: up to here no file,
K_GEOS          = 3
K_CBM           = 4
K_UFILE         = 5             ; a file on the Ultimate, sized in bytes
KINDS_N         = 7             ; KIND_ texts: the kinds, then the GEOS types
GTYPES_N        = 16            ; (from 1)
O_AUTHOR        = $61           ; a file header: the author (20 bytes),
APPL_DATA       = 7             ; (a GEOS file type: a document)
O_PARENT        = $75           ; the document's program,
COMMENT_MAX     = 96            ; the comment (O_GHINFO_TXT) at most
CLASS_MAX       = 16            ; a class or program, with its version
AUTHOR_MAX      = 20
LINE_W          = 52            ; gush's 53 columns less one: a full row ends
                                ; by itself, and a new line after it is empty

        .segment "ZEROPAGE"

at:             .res 1          ; the place in a text
n:              .res 1          ; letters left, or a line's end

        .segment "CODE"

        .byte "GCMD", GU_API_VERSION
        jmp Main

; Main: each file named, an empty line between them. C set: one could not be
; shown (said).
Main:   lda #0
        sta bad
        lda #1
        sta word
        jsr GU_ARGC
        sta argc
        cmp #2
        bcs @file
        ldx #ERR_WORDS
        ldy #$FF
        jsr GU_FAIL
        sec
        rts
@file:  jsr One
        inc word
        lda word
        cmp argc
        bcs @end
        jsr GU_NEWLINE
        jmp @file
@end:   lda bad                 ; (C set when not 0)
        cmp #1
        rts

; One: word `word`. bad set when it is not there (said).
One:    ldx word
        jsr GU_ARG
        lda #<info
        sta r1L
        lda #>info
        sta r1H
        lda #0
        sta r2L
        sta r2H
        lda #FE_STAT
        jsr GU_FILEENGINE
        txa
        beq :+
        inc bad
        ldy word
        jmp GU_FAIL
:       ldy #0                  ; its header kept: a > file's writes use
@keep:  lda fileHeader,y        ; fileHeader
        sta header,y
        iny
        bne @keep
        ldx word                ; its name as given
        jsr GU_ARG
        lda r0L
        ldy r0H
        jsr GU_PRINT
        jsr GU_NEWLINE
        jsr Kind
        jsr Size
        jsr Date
        lda info + FI_KIND
        cmp #K_GEOS
        bne @end
        lda #<(TX_BASE + T_INFO_CLASS)
        ldy #>(TX_BASE + T_INFO_CLASS)
        ldx #O_GHFNAME
        jsr Class
        lda #<(TX_BASE + T_INFO_AUTHOR)
        ldy #>(TX_BASE + T_INFO_AUTHOR)
        ldx #O_AUTHOR
        jsr Author
        lda info + FI_GTYPE     ; (a document names its program)
        cmp #APPL_DATA
        bne :+
        lda #<(TX_BASE + T_INFO_PROGRAM)
        ldy #>(TX_BASE + T_INFO_PROGRAM)
        ldx #O_PARENT
        jsr Class
:       jmp Comment
@end:   rts

; Kind: its kind; a GEOS file's by its type (as the desktop's infobox.s
; KindLine: KIND_'s order).
Kind:   lda info + FI_KIND
        cmp #K_GEOS
        bne @kind
        lda info + FI_GTYPE
        beq @geos
        cmp #GTYPES_N
        bcs @geos
        adc #KINDS_N - 1        ; (C clear)
        bne @say                ; (always)
@geos:  lda #K_GEOS
@kind:  cmp #KINDS_N
        bcc @say
        lda #KINDS_N - 1
@say:   clc
        adc #<(TX_BASE + T_KIND_ROOT)
        ldy #>(TX_BASE + T_KIND_ROOT)
        jmp Say
        .assert >(TX_BASE + T_KIND_ROOT) = >(TX_BASE + T_KIND_INPUT128), error, "info: the kinds in one page"

; Size: blocks, or a file on the Ultimate's bytes; nothing for a folder.
Size:   lda info + FI_KIND
        cmp #K_FOLDER + 1
        bcc @end
        ldx #T_SIZE_BLOCK
        cmp #K_UFILE
        beq @bytes
        bcc @one
@end:   rts
@bytes: ldx #T_SIZE_BYTE
@one:   lda info + FI_SIZE + 1  ; (one: the first text, else the next)
        ora info + FI_SIZE + 2
        ora info + FI_SIZE + 3
        bne @more
        lda info + FI_SIZE
        cmp #1
        beq @say
@more:  inx
@say:   txa
        ldy #>TX_BASE
        jsr Out                 ; (r0, r2L destroyed: the number after it)
        ldx #3
@num:   lda info + FI_SIZE,x
        sta number,x
        dex
        bpl @num
        jsr Number
        jsr Tail
        jmp GU_NEWLINE
        .assert T_SIZE_BYTES < 256 && <TX_BASE = 0, error, "info: the sizes' numbers in a byte"

; Number: number in decimal, its own width.
Number: lda number
        sta r0L
        lda number + 1
        sta r0H
        lda number + 2
        sta r1L
        lda number + 3
        sta r1H
        lda #0
        jmp GU_DECIMAL

; Date: "2026-12-24 10:31" when the file has one.
Date:   lda info + FI_DATE + 1  ; (a month 1-12, else no date)
        beq @end
        cmp #13
        bcs @end
        lda #<(TX_BASE + T_INFO_DATE)
        ldy #>(TX_BASE + T_INFO_DATE)
        jsr Out
        lda #19                 ; the century: 80-99 are 19xx
        ldx info + FI_DATE
        cpx #80
        bcs :+
        lda #20
:       jsr Two
        ldx #0
@part:  stx at
        lda info + FI_DATE,x
        jsr Two
        ldx at
        lda Seps,x
        beq @done
        jsr GU_PUTC
        ldx at
        inx
        bne @part               ; (always)
@done:  jsr Tail
        jmp GU_NEWLINE
@end:   rts
Seps:           .byte "-- :", 0

; Two: A (0-99) as two digits.
Two:    ldx #'0' - 1
        sec
@ten:   inx
        sbc #10
        bcs @ten
        adc #10 + '0'
        pha
        txa
        jsr GU_PUTC
        pla
        jmp GU_PUTC

; Class, Author: "TEXT: NAME" for the text at A/Y and the name in the header
; at X (CLASS_MAX or AUTHOR_MAX characters, or up to a zero); no line for an
; empty one.
Author: pha
        lda #AUTHOR_MAX
        bne Field
Class:  pha
        lda #CLASS_MAX
Field:  sta n
        stx at
        lda header,x            ; (none, or bytes that are no text)
        cmp #' ' + 1
        bcc @none
        cmp #127
        bcs @none
        pla
        jsr Out
@ch:    ldx at
        lda header,x
        beq @end
        jsr Letter
        inc at
        dec n
        bne @ch
@end:   jsr Tail
        jmp GU_NEWLINE
@none:  pla
        rts

; Letter: A printed, a dot for what is no character.
Letter: cmp #' '
        bcc @dot
        cmp #127
        bcc :+
@dot:   lda #'.'
:       jmp GU_PUTC

; Comment: the header's comment, wrapped at words to the console's width, a
; CR in it a new line; nothing for an empty one.
Comment:
        ldx #0                  ; to buf, zero-ended
@copy:  lda header + O_GHINFO_TXT,x
        sta buf,x
        beq @go
        inx
        cpx #COMMENT_MAX
        bne @copy
        lda #0
        sta buf,x
@go:    ldx #0
@line:  stx at                  ; a line from `at`: up to the last space
        lda buf,x               ; that fits, a CR or the end
        beq @end
        lda #0
        sta n                   ; (the place of that space; 0: none)
        ldy #0
@fit:   lda buf,x
        beq @cut
        cmp #CR
        beq @cut
        cmp #' '
        bne :+
        stx n
:       inx
        iny
        cpy #LINE_W
        bcc @fit
        lda buf,x               ; (the word ends right there)
        beq @cut
        cmp #CR
        beq @cut
        cmp #' '
        beq @cut
        lda n
        beq @cut                ; (a word longer than a line)
        tax
@cut:   stx n                   ; the line's end
        ldx at
@ch:    cpx n
        beq @nl
        lda buf,x
        jsr Letter
        inc at
        ldx at
        bne @ch                 ; (always)
@nl:    jsr GU_NEWLINE
        ldx n                   ; past the space or CR
        lda buf,x
        beq @end
        cmp #CR
        beq @past
        cmp #' '
        bne @line
@past:  inx
        bne @line               ; (always)
@end:   rts

        .include "gushtext.inc"

        .segment "DATA"

argc:           .byte 0
word:           .byte 0
bad:            .byte 0

        .segment "BSS"          ; (each written before it is read)

info:           .res 16
number:         .res 4
buf:            .res COMMENT_MAX + 1
header:         .res 256
