; GeoUltra Desktop: a DNP drive's size from the context menu's "disk >"
; submenu (overlay 7, with the menu; the user's decisions of 2026-12-17:
; "fit to files" and "size...", a dialog with the tracks, - and +).
; The drive is DISK_PATH ("/x", ctxmenu.s SubItems: the cursor's drive
; in "/", else the list's); FE_RESIZE writes it back and loads it again
; at the new size (src/kernal/engineresize.s). Own code.

        .include "geos.inc"
        .include "desktop.inc"
        .include "texts.inc"

        .import FileEngine, Busy, Idle, Refresh, Dialog, Error
        .import Phrase0, PhraseTo, LetterAt, num1, num2, stBuf  ; (list.s)
        .export Ov_ResizeFit, Ov_ResizeSize

MIN_TRACKS      = 2             ; (engineresize.s)
MAX_TRACKS      = 255
KB_PER_TRACK    = 64
SIZE_Y          = DEF_DB_TOP + TXT_LN_2_Y + 6 ; the new size's baseline
SIZE_X          = DEF_DB_LEFT + TXT_LN_X
BTN_Y           = 50            ; - and +: their top in the dialog
BTN_H           = 12

        .segment "OV7"

; Ov_ResizeFit (list.s CtxDo): the drive as small as its files allow
; (FE_RESIZE with 0); the list read again. An error: a dialog.
Ov_ResizeFit:
        lda #0
        beq Resize              ; (always)

; Ov_ResizeSize (list.s CtxDo): a dialog with the drive's tracks; - and +
; change the new size by a track (MIN_TRACKS-MAX_TRACKS), OK makes it
; (FE_RESIZE), Cancel leaves the drive.
Ov_ResizeSize:
        jsr PathRegs
        lda #<(DISK_PATH + 3)   ; its tracks: FE_MOUNTINFO's r3L
        sta r1L
        lda #>(DISK_PATH + 3)
        sta r1H
        lda #FE_MOUNTINFO
        jsr FileEngine
        txa
        beq :+
        jmp Error
:       lda r3L
        sta want
        sta have
        sta num1                ; "Drive D: 12 tracks now"
        lda #0
        sta num1+1
        lda DISK_PATH + 1
        jsr LetterAt
        lda #T_RESIZE_NOW
        ldx #<nowLine
        ldy #>nowLine
        jsr PhraseTo
        jsr SizeText
        lda #<sizeDlg
        sta r0L
        lda #>sizeDlg
        sta r0H
        jsr Dialog
        lda sysDBData
        cmp #OK
        bne @end
        lda want
        cmp have
        bne Resize
@end:   rts

; Resize: the drive at A tracks (0: to fit); the list read again (its
; free blocks). INSUFF_SPACE (no room in the REU): a dialog of its own;
; another error: Error's.
Resize: sta r2L
        jsr PathRegs
        jsr Busy                ; (written back, loaded again: a moment)
        lda #FE_RESIZE
        jsr FileEngine
        jsr Idle                ; (keeps X)
        txa
        bne @fail
        jmp Refresh
@fail:  cpx #INSUFF_SPACE       ; (the REU's room, not the disk's)
        bne :+
        lda #<noRoomDlg
        sta r0L
        lda #>noRoomDlg
        sta r0H
        jmp Dialog
:       jmp Error

; PathRegs: r0 = DISK_PATH.
PathRegs:
        lda #<DISK_PATH
        sta r0L
        lda #>DISK_PATH
        sta r0H
        rts

; Minus, Plus (the dialog's - and +): the new size a track less or more,
; shown at once.
Minus:  lda want
        cmp #MIN_TRACKS + 1
        bcc Show
        dec want
        bcs Show                ; (always)
Plus:   lda want
        cmp #MAX_TRACKS
        bcs Show
        inc want
Show:   lda #0                  ; the line cleared, then drawn anew
        jsr SetPattern
        lda #SIZE_Y - 9
        sta r2L
        lda #SIZE_Y + 2
        sta r2H
        lda #<SIZE_X
        sta r3L
        lda #>SIZE_X
        sta r3H
        lda #<(DEF_DB_RIGHT - 8)
        sta r4L
        lda #>(DEF_DB_RIGHT - 8)
        sta r4H
        jsr Rectangle
        jsr SizeText
        lda #<stBuf
        sta r0L
        lda #>stBuf
        sta r0H
        lda #SIZE_Y
        sta r1H
        lda #<SIZE_X
        sta r11L
        lda #>SIZE_X
        sta r11H
        jmp PutString

; SizeText: stBuf = "New size: N tracks (K KB)".
SizeText:
        lda #0                  ; want * KB_PER_TRACK: six shifts
        sta num1+1
        sta num2+1
        lda want
        sta num1
        ldy #6
:       asl
        rol num2+1
        dey
        bne :-
        sta num2
        lda #T_RESIZE_NEW
        jmp Phrase0
        .assert KB_PER_TRACK = 64, error, "SizeText: six shifts"

sizeDlg:
        .byte DEF_DB_POS | 1
        .byte DBTXTSTR, TXT_LN_X, TXT_LN_1_Y + 6
        .word nowLine
        .byte DBTXTSTR, TXT_LN_X, TXT_LN_2_Y + 6
        .word stBuf
        .byte DBUSRICON, 2, BTN_Y
        .word minusRec
        .byte DBUSRICON, 5, BTN_Y
        .word plusRec
        .byte OK, DBI_X_0, DBI_Y_2
        .byte CANCEL, DBI_X_2, DBI_Y_2
        .byte 0
minusRec:
        .word MinusIcon
        .byte 0, 0, 2 | BTN_WIDE, BTN_H
        .word Minus
plusRec:
        .word PlusIcon
        .byte 0, 0, 2 | BTN_WIDE, BTN_H
        .word Plus

; The icons: 2 cards by BTN_H rows, one packet of unique bytes each (a
; frame with - or +). Own design.
MinusIcon:
        .byte $80 + 2 * BTN_H
        .byte $FF, $FF, $80, $01, $80, $01, $80, $01, $80, $01
        .byte $9F, $F9, $9F, $F9
        .byte $80, $01, $80, $01, $80, $01, $80, $01, $FF, $FF
PlusIcon:
        .byte $80 + 2 * BTN_H
        .byte $FF, $FF, $80, $01, $81, $81, $81, $81, $81, $81
        .byte $9F, $F9, $9F, $F9
        .byte $81, $81, $81, $81, $81, $81, $80, $01, $FF, $FF

noRoomDlg:
        .byte DEF_DB_POS | 1
        .byte DBTXTSTR, TXT_LN_X, TXT_LN_1_Y + 6
        .word TX_BASE + T_RESIZE_REU_1
        .byte DBTXTSTR, TXT_LN_X, TXT_LN_2_Y + 6
        .word TX_BASE + T_RESIZE_REU_2
        .byte OK, DBI_X_2, DBI_Y_2
        .byte 0

; Scratch (overlay data)
want:   .res 1                  ; the new size
have:   .res 1                  ; the drive's tracks now
nowLine:        .res PHRASE_LINE ; "Drive D: 255 tracks now"
