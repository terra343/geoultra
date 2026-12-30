; File engine: the Ultimate's Command Interface for gush's network
; commands (docs/design/FILE_ENGINE.md "Functions"; engine.s has the module
; list): module 80 FE_UCI, a command sent as given and its reply's data
; taken, through the exchange every Ultimate call uses (module 36,
; engineult.s), so the protocol lives in one place. Here for its room:
; FE_FOLDER, where a program keeps its files (docs/design/PROGRAMS.md). Own code.

        .include "geos.inc"
        .include "hw.inc"
        .include "kcalls.inc"
        .include "engine.inc"

        .import OvlCall, SysRAMOp, guSafe

        .segment "OVL80"
        .scope Mod80

        jmp OvUci               ; entry 0
        jmp OvFolder            ; entry 3

        .include "fereu.inc"
        .include "feult.inc"
        .include "fehome.inc"

; FE_UCI: r0 = a command (its target, command and bytes), r1L = its
; length (2 to U_CMD_MAX), r2 = a buffer for the reply's data, r3 = its
; size (0: none wanted). r3 = the data's length, r4 = the status's first
; two characters; X = 0, or the error (FE_ULTIMATE: the Ultimate said
; no; DEV_NOT_FOUND: no Command Interface; FE_BAD_PATH: a length out of
; range).
OvUci:  ldx #FE_BAD_PATH
        lda argR1
        cmp #2
        bcc @end
        cmp #U_CMD_MAX + 1
        bcs @end
        sta uLen
        lda argR0               ; the command to uCmd
        sta r5L
        lda argR0+1
        sta r5H
        ldy uLen
@cmd:   dey
        lda (r5),y
        sta uCmd,y
        tya
        bne @cmd
        lda argR2               ; the reply to r2 .. r2 + r3
        sta r0L
        clc
        adc argR3
        sta uEnd
        lda argR2+1
        sta r0H
        adc argR3+1
        sta uEnd+1
        lda argR3
        ora argR3+1
        bne :+
        jsr UNoData
:       jsr UExec
        lda r0L                 ; its length: where it ended
        sec
        sbc argR2
        sta argR3
        lda r0H
        sbc argR2+1
        sta argR3+1
        lda uStat
        sta argR4
        lda uStat+1
        sta argR4+1
@end:   rts

; FE_FOLDER: the folder of a program in the home folder, made when it is not
; there: r0 = its name (1 to 12 letters, "gulliver"; "shared": files of more than one
; program), Y = 0: data/<name>/, 1: temp/<name>/, r1 = a buffer of 52 bytes for the
; path, with a "/" at its end. X = 0, or the error: DEV_NOT_FOUND without a home
; folder and after a safe start (the program goes on with its defaults and saves
; nothing), FE_BAD_PATH (name or Y), else not made (the stick full, locked). Destroys r4.
OvFolder:
        ldx #DEV_NOT_FOUND
        bit guSafe
        bmi @no
        ldx #FE_BAD_PATH
        lda feY
        cmp #2
        bcs @no
        asl                     ; its kind: 5 letters each
        asl
        adc feY
        sta kindAt
        lda argR0
        sta r5L
        lda argR0+1
        sta r5H
        ldy #$FF                ; the name's length
@len:   iny
        lda (r5),y
        bne @len
        dey
        cpy #12
        bcs @no
        jsr Home                ; (diskBlkBuf = its path, in it now)
        txa
        bne @no
        ldx #DEV_NOT_FOUND
        lda diskBlkBuf
        beq @no
        jmp @path
@no:    rts
@path:
        lda argR1               ; the path for the caller
        sta r6L
        lda argR1+1
        sta r6H
        ldy #0
@home:  lda diskBlkBuf,y
        beq @kind
        sta (r6),y
        iny
        bne @home
@kind:  ldx kindAt
@kc:    lda Kinds,x
        beq @slash
        sta (r6),y
        iny
        inx
        bne @kc
@slash: lda #'/'
        sta (r6),y
        iny
        tya                     ; r6 on: the name with (r5)'s index
        clc
        adc r6L
        sta r6L
        bcc :+
        inc r6H
:       ldy #0
@name:  lda (r5),y
        beq @last
        sta (r6),y
        iny
        bne @name
@last:  lda #'/'
        sta (r6),y
        iny
        lda #0
        sta (r6),y
        ldy #0                  ; into both, each made first (there already: an
        jsr Into                ; error that says nothing)
        txa
        bne @end
        ldy #$80
        jsr Into
@end:   rts

; Into: a folder of the current one made and gone into: Y = 0 the kind's, $80 the
; name's. X = 0 or the error.
Into:   sty intoWhat
        lda #U_MKDIR
        jsr @do
        lda #U_CD
@do:    jsr UBegin
        bit intoWhat
        bmi @name
        ldx kindAt
@kc:    lda Kinds,x
        beq @go
        jsr UPut
        inx
        bne @kc
@name:  lda argR0               ; (UExec used the registers)
        sta r5L
        lda argR0+1
        sta r5H
        ldx #0
@ch:    txa
        tay
        lda (r5),y
        beq @go
        jsr UPut
        inx
        bne @ch
@go:    jsr UNoData
        jmp UExec

Kinds:          .byte "data", 0, "temp", 0
kindAt          = argR4         ; (the engine's work area: this module comes afresh
intoWhat        = argR4 + 1     ; from the REU after each UExec)

        .endscope
