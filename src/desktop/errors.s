; GeoUltra Desktop: the error dialog and the path join that both
; overlays use (actions and the recursion in overlay 2, mounting in
; overlay 3), so in the core. Moved from actions.s on 2026-11-11 when
; mounting got its own overlay. Own code.

        .include "geos.inc"
        .include "desktop.inc"

FULL_DIRECTORY  = 4             ; (GEOS: no free directory entry)
FE_BAD_PATH     = $49           ; (engine.inc: a path or name too long)

        .import entryName, Dialog, text, EscCh, EntryBack
        .export Error, Append, Text, TextR0, textBuf
        .export TextNo          ; (Text for list.s, which has its own Text)
        .include "texts.inc"

GU_TEXT         = $C0EB         ; the info block's guText (gettext.s)
TEXT_ROOM       = 48            ; textBuf: a line of a dialogue box

full = text                     ; (actions.s, mount.s: the path built)

        .segment "CODE"

; Append: "/" (unless full ends in one, Y its end) and entryName to full,
; cut at its 255th character (a path that long fails in the engine, with
; an error shown, rather than running past full).
Append: lda full-1,y
        cmp #'/'
        beq @name
        lda #'/'
        sta full,y
        iny
@name:  ldx #0
@n:     cpy #255
        bcs @cut
        lda entryName,x
        beq @cut                ; (the end: its zero)
        jsr EscCh               ; (a "/" of the name: NAME_SLASH, #26)
        sta full,y
        iny
        inx
        bne @n
@cut:   lda #0
        sta full,y
@end:   rts

; Error: X = the engine's error, shown (entryName on the first line):
; the common ones in words, the rest by number; ERR_PRINTER is no
; error but the note that entryName is the printer now (inifile.s) (the user's test
; 2026-11-13: "failed: error $03" for a full drive said too little).
Error:  jsr EntryBack             ; (the name shown with its "/", #26;
        txa                     ; X kept)
        pha
        ldx #ERRS - 1
@find:  cmp ErrCodes,x
        beq @word
        dex
        bpl @find
        ldx #ERRS               ; (T_ERR_NUMBER)
@word:  txa                     ; its text (lang/texts.txt: the numbers
        clc                     ; from T_ERR_NO_ROOM on in ErrCodes' order)
        adc #T_ERR_NO_ROOM
        ldx #0
        jsr Text
        pla
        jsr Hex                 ; (its "%1", when it has one)
        lda #<errDlg
        sta r0L
        lda #>errDlg
        sta r0H
        jmp Dialog

; Text: text A/X (T_*) to textBuf (the kernal's gettext.s; the desktop
; runs with $01 = $30, as it asks).
Text:   ldy #<textBuf
        sty r0L
        ldy #>textBuf
        sty r0H
        ldy #TEXT_ROOM
TextR0: sty r2L                 ; (or to r0, Y bytes)
        jmp (GU_TEXT)
TextNo  = Text

; Hex: A as two hex digits in place of textBuf's "%1".
Hex:    ldy #$FF
        pha
@at:    iny
        lda textBuf,y
        beq @none
        cmp #'%'
        bne @at
        pla
        pha
        lsr a
        lsr a
        lsr a
        lsr a
        jsr @d
        sta textBuf,y
        pla
        and #$0F
        jsr @d
        sta textBuf+1,y
        rts
@none:  pla
        rts
@d:     cmp #10
        bcc :+
        adc #'A' - '0' - 10 - 1
:       adc #'0'
        rts

        .segment "DATA"

errDlg: .byte DEF_DB_POS | 1
        .byte DBTXTSTR, TXT_LN_X, TXT_LN_1_Y + 6
        .word entryName
        .byte DBTXTSTR, TXT_LN_X, TXT_LN_2_Y + 6
errLine:
        .word textBuf
        .byte OK, DBI_X_2, DBI_Y_2
        .byte 0
ErrCodes:       .byte INSUFF_SPACE, FULL_DIRECTORY, WR_PR_ON, FILE_EXISTS, DIR_NOT_EMPTY
                .byte FILE_NOT_FOUND, ERR_IMAGE, FE_MOUNTED, FE_NO_SLOT, ERR_REU
                .byte ERR_INIMG, FE_IN_TASK, FE_NO_TASK, ERR_PRINTER, FE_BAD_PATH
ERRS = * - ErrCodes
        .assert T_ERR_NUMBER = T_ERR_NO_ROOM + ERRS, error, "errors.s: ErrCodes and lang/texts.txt"

        .segment "BSS"

textBuf:        .res TEXT_ROOM  ; Text: the text asked for last
