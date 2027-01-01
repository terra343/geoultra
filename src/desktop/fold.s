; GeoUltra Desktop: the sidebar's headings and their sections, folded and
; unfolded with a click on the heading (overlay 3, which had the room; the
; headings' drawing was in the core until 2027-01-01). sideFold: a bit for
; each folded section, kept as SETTINGS.INI's [desktop] folded=
; (inifile.s). Own code.

        .include "geos.inc"
        .include "desktop.inc"
        .include "texts.inc"

        .import Text, SideText, Paint, TextWidth, SideRedraw, FoldSave
        .import hText, sideY, bottom, tHead, sideW, px0, px1, py0, py1, pcol
        .import cHeadP, boldOn, tx, clip, textBuf, sideFold, secFold, headTops
        .export Ov_SideHeading, Ov_Fold

HEAD_STEP       = 10            ; a heading's lines and the gap after it
HEAD_IN         = 8             ; a heading's box: a cell in from both edges
SECTIONS        = 4             ; drives, Ultimate, favourites, recent
        .assert T_SIDE_ULTIMATE = T_SIDE_DRIVES + 1 && T_SIDE_FAV = T_SIDE_DRIVES + 2 && T_SIDE_RECENT = T_SIDE_DRIVES + 3, error, "the sections' numbers"

        .segment "OV3"

; SideHeading: the heading, text A (T_SIDE_*; plain, no style codes) on the
; next cell row, in the theme's heading style: inverted (a box around
; the text), band (the sidebar's width), underlined, plain (bold). Its
; colours leave out the first and the last cell: the lines at the sidebar's
; edges are in them and keep their ink (#137). In the first cell a small
; triangle: down, its section open; right, folded (secFold, which SideItem
; goes by, set here). Its row in headTops, for Ov_Fold. C set when there is
; no room left. Called by the sidebar's drawing in the core, also from this
; overlay's own SideRedraw (mount.s).
Ov_SideHeading:
        sta hText
        lda sideY               ; on a cell row
        clc
        adc #7
        and #$F8
        sta sideY
        clc
        adc #7
        cmp bottom
        bcc :+
        beq :+
        sec
        rts
:       jsr Mark
        lda hText
        ldx #0
        jsr Text                ; (errors.s: to textBuf)
        lda tHead
        cmp #ST_PLAIN
        beq @text               ; (plain: no colours of its own)
        lda #1                  ; the heading colours on its cells
        sta px0
        lda sideW
        sec
        sbc #HEAD_IN + 1
        lsr a
        lsr a
        lsr a
        sta px1
        lda sideY
        lsr a
        lsr a
        lsr a
        sta py0
        sta py1
        lda cHeadP
        sta pcol
        jsr Paint
@text:  lda tHead               ; bold when underlined or plain
        cmp #ST_UNDERLINED
        bcc :+
        lda #SET_BOLD
        sta currentMode
        lda #1
        sta boldOn
:       lda #HEAD_IN + 2
        sta tx
        lda sideY
        clc
        adc #6
        tay
        lda sideW
        sec
        sbc #HEAD_IN + 1
        sta clip
        lda #<textBuf
        ldx #>textBuf
        jsr SideText
        lda #0
        sta currentMode
        sta boldOn
        lda tHead
        cmp #ST_UNDERLINED
        beq @under
        bcs @done               ; (plain)
        lda sideY               ; inverted or band: the box inverted
        sta r2L
        clc
        adc #7
        sta r2H
        lda #0
        sta r3H
        sta r4H
        lda tHead
        bne @band
        lda #HEAD_IN            ; inverted: from there to the text's end + 6
        sta r3L
        lda #<textBuf
        sta r0L
        lda #>textBuf
        sta r0H
        jsr TextWidth
        lda r2L
        clc
        adc #HEAD_IN + 2 + 6
        sta r4L
        lda sideY               ; (TextWidth used r2)
        sta r2L
        clc
        adc #7
        sta r2H
        jmp @inv
@band:  lda #HEAD_IN
        sta r3L
        lda sideW
        sec
        sbc #HEAD_IN + 1
        sta r4L
@inv:   jsr InvertRectangle
        jmp @done
@under: lda sideY               ; underlined: a line under it
        clc
        adc #7
        sta r11L
        lda #HEAD_IN + 2
        sta r3L
        lda #0
        sta r3H
        sta r4H
        lda sideW
        sec
        sbc #HEAD_IN + 3
        sta r4L
        lda #$FF
        jsr HorizontalLine
@done:  lda sideY
        clc
        adc #HEAD_STEP
        sta sideY
        clc
        rts

; Mark: heading hText's row noted, secFold set (not 0: folded), its
; triangle drawn in the first cell. Destroys A, X, Y, r3, r4, r11L.
Mark:   lda hText
        sec
        sbc #T_SIDE_DRIVES
        tax
        bne :+                  ; the first one: none of the others yet
        stx headTops + 1
        stx headTops + 2
        stx headTops + 3
:       lda sideY
        sta headTops,x
        lda sideFold
        and FoldBit,x
        sta secFold
        bne @right
        sta r3H                 ; down: lines of 7, 5, 3 and 1
        sta r4H
        lda #0
        sta r3L
        lda #6
        sta r4L
        lda sideY
        clc
        adc #2
        sta r11L
@down:  lda #$FF
        jsr HorizontalLine
        inc r11L
        inc r3L
        dec r4L
        lda r4L
        cmp r3L
        bcs @down
        rts
@right: lda #0                  ; right: seven lines from x 1, longer, then
        sta r3H                 ; shorter (no vertical ones: a line's x counts
        sta r4H                 ; double in 80 columns, which leaves gaps)
        lda #1
        sta r3L
        ldx #6
@row:   txa
        pha
        clc
        adc sideY
        sta r11L
        lda Ends,x
        sta r4L
        lda #$FF
        jsr HorizontalLine
        pla
        tax
        dex
        bpl @row
        rts
Ends:   .byte 1, 2, 3, 4, 3, 2, 1

; Ov_Fold (desktop.s, Press: a click on no line): on a heading, its
; section folded or unfolded: the sidebar drawn again first (the save
; takes a moment). Elsewhere nothing.
Ov_Fold:
        lda mouseXPos+1
        bne @end
        lda mouseXPos
        cmp sideW
        bcs @end
        ldx #SECTIONS - 1
@head:  lda headTops,x
        beq @next               ; (not on the screen)
        lda mouseYPos
        sec
        sbc headTops,x
        bcc @next
        cmp #HEAD_STEP - 1
        bcc @hit
@next:  dex
        bpl @head
@end:   rts
@hit:   lda sideFold
        eor FoldBit,x
        sta sideFold
        jsr SideRedraw          ; (its headings are in this overlay)
        jmp FoldSave
FoldBit:        .byte 1, 2, 4, 8 ; (inifile.s FoldBits, FoldCh: the same order)
