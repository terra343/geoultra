; GeoUltra Desktop: two panes, each drive's disk name on its pane's path
; line (#59, suggested by Bruce Thomas): after the path, before the drive
; letters (listin.s), for a pane on drive A-D; on the active pane's
; inverted line inverted too. Drawn from ClockTick right after the
; letters (theme.s), as they are: ListDraw also runs inside overlays,
; and the resident desktop has no room for it (overlay 6). Own design
; and code.

        .include "geos.inc"
        .include "desktop.inc"

        .import panes, active, pathY, path, rootsSeen, TextWidth
        .export Ov_PaneNames

PATH_X          = 4             ; the path's x in its pane (list.s: listL + 4)
NAME_GAP        = 8             ; between the path and the name
NAME_MAX        = 16            ; a disk name's characters
LET_PITCH       = 9             ; a letter's slot (listin.s LET_PITCH)
PATH_FETCH      = 64            ; the other pane's path: its first bytes

        .segment "OV6"

; Ov_PaneNames: both panes' disk names. Destroys A, X, Y, r0-r15.
Ov_PaneNames:
        lda panes
        beq @end
        lda curDrive
        sta home
        lda #0
@pane:  sta pn
        jsr OnePane
        lda pn
        eor #1
        bne @pane
        lda home                ; the current drive again, opened (as the
        cmp curDrive            ; sidebar, desktop.s Sidebar)
        beq @end
        jsr SetDevice
        jmp OpenDisk
@end:   rts

; OnePane: pane pn's name, when its path is a drive (A-D) and there is
; room between the path and the letters.
OnePane:
        jsr PanePath            ; pp = its path
        lda pp + 1              ; "/x" or "/x/...": x a drive A-D
        ora #$20
        sec
        sbc #'a'
        cmp #4
        bcs @out
        ldx pp + 2
        beq :+
        cpx #'/'
        bne @out
:       adc #8                  ; (C clear)
        jsr SetDevice
        jsr OpenDisk
        txa
        beq @read
@out:   rts
@read:
        ldy #0                  ; the name ($A0-padded)
@ch:    lda (r5),y
        cmp #$A0
        beq @zero
        sta pname,y
        iny
        cpy #NAME_MAX
        bcc @ch
@zero:  lda #0
        sta pname,y
        tya
        beq @end
        jsr Clip                ; clip = where the letters start - 3
        lda #<pp                ; x = the pane's left + PATH_X + the
        sta r0L                 ; path's width + NAME_GAP
        lda #>pp
        sta r0H
        lda #0
        sta currentMode
        jsr TextWidth
        lda pn
        beq :+
        lda #PANE_W
:       clc
        adc #PANE_LEFT + PATH_X + NAME_GAP
        adc r2L
        sta r11L
        lda #0
        adc r2H
        sta r11H
        cmp clip + 1            ; no room: nothing
        bcc :+
        bne @end
        lda r11L
        cmp clip
        bcs @end
:       lda r11L                ; (its x, for both inversions)
        sta nx
        lda r11H
        sta nx + 1
        jsr Invert              ; (the active pane: its line inverted)
        lda clip
        sta rightMargin
        lda clip + 1
        sta rightMargin + 1
        lda #<pname
        sta r0L
        lda #>pname
        sta r0H
        lda pathY
        sta r1H
        jsr PutString
        lda #<SCREEN_RIGHT
        sta rightMargin
        lda #>SCREEN_RIGHT
        sta rightMargin + 1
        jmp Invert
@end:   rts

; Invert: on the active pane, the name's room (nx to clip, the path
; line's rows as list.s PaneMark) inverted: white before the name is
; drawn, as its line again after. Keeps r11.
Invert: lda pn
        cmp active
        bne @end
        lda pathY
        sec
        sbc #7
        sta r2L
        clc
        adc #8
        sta r2H
        lda nx
        sta r3L
        lda nx + 1
        sta r3H
        lda clip
        sta r4L
        lda clip + 1
        sta r4H
        lda r11L
        pha
        lda r11H
        pha
        jsr InvertRectangle
        pla
        sta r11H
        pla
        sta r11L
@end:   rts

; PanePath: pp = pane pn's path (the active one's from list.s, the
; other's first bytes from the REU: list.s SwapPane's state), ended.
PanePath:
        lda pn
        cmp active
        bne @other
        ldx #0
@c:     lda path,x
        sta pp,x
        inx
        cpx #PATH_FETCH - 1
        bcc @c
        bcs @cut
@other: lda #<pp
        sta r0L
        lda #>pp
        sta r0H
        lda #0
        sta r1L
        sta r2H
        lda #PANE_PAGE
        sta r1H
        lda #PATH_FETCH - 1
        sta r2L
        lda #PANE_BANK
        sta r3L
        jsr FetchRAM
@cut:   lda #0
        sta pp + PATH_FETCH - 1
        rts

; Clip: clip = pane pn's right end - 2 - its letters' room - 3. The
; letters counted as listin.s BuildSet counts them (keep the two alike):
; the sort arrow, the drives with an image (A-D), E, and U when the
; Ultimate has roots (rootsSeen 2).
Clip:   ldy #2                  ; the arrow and E
        ldx #3
@d:     lda driveType,x
        beq :+
        iny
:       dex
        bpl @d
        lda rootsSeen
        and #ROOTS_SEEN
        cmp #2
        bne :+
        iny
:       lda pn                  ; the right end: PANE_W or 2 * PANE_W,
        clc                     ; less 2 and 3
        adc #1
        tax
        lda #0
        sta clip + 1
.if PANE_LEFT
        lda #PANE_LEFT
.endif
@w:     clc
        adc #<PANE_W
        bcc :+
        inc clip + 1
:       dex
        bne @w
        sec
        sbc #5
        bcs :+
        dec clip + 1
:       dey                     ; less a letter's slot each
        bmi @done
        sec
        sbc #LET_PITCH
        bcs :-
        dec clip + 1
        bcc :-
@done:  sta clip
        rts

pn:             .byte 0         ; the pane drawn
home:           .byte 0         ; the current drive at the start
clip:           .word 0
nx:             .word 0         ; the name's x
pname:          .res NAME_MAX + 1
pp:             .res PATH_FETCH
