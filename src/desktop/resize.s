; GeoUltra Desktop: a DNP drive's size from the context menu's "disk >"
; submenu (overlay 7, with the menu; the user's decisions of 2026-12-17:
; "fit to files" and "size...", a dialog with the tracks, - and +).
; The drive is DISK_PATH ("/x", ctxmenu.s SubItems: the cursor's drive
; in "/", else the list's); FE_RESIZE writes it back and loads it again
; at the new size (src/kernal/engineresize.s). Own code.

        .include "geos.inc"
        .include "desktop.inc"

        .import FileEngine, Busy, Idle, Refresh, Dialog, Error
        .export Ov_ResizeFit, Ov_ResizeSize

MIN_TRACKS      = 2             ; (engineresize.s)
MAX_TRACKS      = 255
DRIVE_AT        = 6             ; NowText: the drive letter ("?")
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
        ldx #0                  ; "Drive D: 12 tracks now", built in
        lda #<NowText           ; sizeLine, then copied
        ldy #>NowText
        jsr Cat
        lda DISK_PATH + 1       ; (its letter in capitals)
        and #$DF
        sta sizeLine + DRIVE_AT
        lda have
        jsr Num
        lda #<NowEnd
        ldy #>NowEnd
        jsr Cat
        ldx #NOW_LEN - 1
:       lda sizeLine,x
        sta nowLine,x
        dex
        bpl :-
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
        lda #<sizeLine
        sta r0L
        lda #>sizeLine
        sta r0H
        lda #SIZE_Y
        sta r1H
        lda #<SIZE_X
        sta r11L
        lda #>SIZE_X
        sta r11H
        jmp PutString

; SizeText: sizeLine = "New size: N tracks (K KB)".
SizeText:
        ldx #0
        lda #<NewText
        ldy #>NewText
        jsr Cat
        lda want
        jsr Num
        lda #<TracksKB
        ldy #>TracksKB
        jsr Cat
        stx at
        lda #0                  ; want * KB_PER_TRACK: six shifts
        sta numH
        lda want
        ldy #6
:       asl
        rol numH
        dey
        bne :-
        ldx numH
        jsr Digits
        ldx at
        jsr CatDigits
        lda #<KBEnd
        ldy #>KBEnd
        ; (on into Cat)

; Cat: the zero-ended text at A/Y added to sizeLine at X, zero-ended;
; X after it. Destroys A, Y, r0.
Cat:    sta r0L
        sty r0H
        ldy #0
@c:     lda (r0),y
        sta sizeLine,x
        beq @end
        inx
        iny
        bne @c
@end:   rts
        .assert KB_PER_TRACK = 64, error, "SizeText: six shifts"

; Num: A in decimal added to sizeLine at X; CatDigits: Digits' digits.
Num:    stx at
        ldx #0
        jsr Digits
        ldx at
CatDigits:
        lda #<digits
        ldy #>digits
        jmp Cat

        .include "digits.inc"

sizeDlg:
        .byte DEF_DB_POS | 1
        .byte DBTXTSTR, TXT_LN_X, TXT_LN_1_Y + 6
        .word nowLine
        .byte DBTXTSTR, TXT_LN_X, TXT_LN_2_Y + 6
        .word sizeLine
        .byte DBUSRICON, 2, BTN_Y
        .word minusRec
        .byte DBUSRICON, 5, BTN_Y
        .word plusRec
        .byte OK, DBI_X_0, DBI_Y_2
        .byte CANCEL, DBI_X_2, DBI_Y_2
        .byte 0
minusRec:
        .word MinusIcon
        .byte 0, 0, 2, BTN_H
        .word Minus
plusRec:
        .word PlusIcon
        .byte 0, 0, 2, BTN_H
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
        .word NoRoom1
        .byte DBTXTSTR, TXT_LN_X, TXT_LN_2_Y + 6
        .word NoRoom2
        .byte OK, DBI_X_2, DBI_Y_2
        .byte 0

NowText:        .byte "Drive ?: ", 0

NowEnd:         .byte " tracks now", 0
NOW_LEN         = 24
NewText:        .byte "New size: ", 0
TracksKB:       .byte " tracks (", 0
KBEnd:          .byte " KB)", 0
NoRoom1:        .byte "No room left in the REU", 0
NoRoom2:        .byte "for a larger drive.", 0

; Scratch (overlay data)
want:   .res 1                  ; the new size
have:   .res 1                  ; the drive's tracks now
at:     .res 1
nowLine:        .res NOW_LEN    ; "Drive D: 255 tracks now"
sizeLine:       .res 32         ; "New size: 255 tracks (16320 KB)"
numL:   .res 1                  ; (Digits)
numH:   .res 1
tmpY:   .res 1
lead:   .res 1
digit:  .res 1
digits: .res 6
