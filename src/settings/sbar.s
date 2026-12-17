; GeoUltra Settings: the scroll bar of a list (#68), looking and working
; as the desktop's (desktop list.s Strip, listin.s): a framed strip with
; an arrow box at each end and a grey thumb; an arrow moves a line, a
; click above or below the thumb a page. In the core, so that every
; page's overlay can call it (the serial numbers, pser.s; the Drives
; page's folder browser, pdrives.s). Own design and code.
;
; The caller fills sbX (the strip's left edge, a word; it is SB_W
; pixels wide, its left line shared with the list's frame), sbY0 and
; sbY1 (its top and bottom line), sbTop (the first row shown), sbCount
; (the rows in all) and sbRows (the rows shown), then calls SbarDraw or
; SbarPress.

        .include "geos.inc"
        .include "settings.inc"

        .export SbarDraw, SbarPress, sbX, sbY0, sbY1, sbTop, sbCount, sbRows

SB_W            = 9             ; the strip: x to x + 8
ARROW_H         = 8             ; an arrow's box: y0 to y0 + 8
THUMB_PAT       = 2             ; grey (as the desktop's)

        .segment "CODE"

; SbarDraw: the strip cleared and framed, the two arrows in their boxes,
; the thumb. Destroys A, X, Y, r2-r4, r11L.
SbarDraw:
        lda #0
        jsr SetPattern
        jsr Rect
        jsr Rectangle
        jsr Rect                ; the frame and the arrows' boxes
        lda #$FF
        jsr FrameRectangle
        jsr Rect
        lda sbY0
        clc
        adc #ARROW_H
        sta r2H
        lda #$FF
        jsr FrameRectangle
        jsr Rect
        lda sbY1
        sec
        sbc #ARROW_H
        sta r2L
        lda #$FF
        jsr FrameRectangle
        ldx #0                  ; the arrows: up from the top box, down
        ldy sbY0                ; from the bottom one (a row of the shape
        iny                     ; each line, mirrored for the down arrow)
        iny
@up:    jsr ArrowRow
        iny
        inx
        cpx #ARROW_ROWS
        bcc @up
        ldx #0
        lda sbY1
        sec
        sbc #2
        tay
@down:  jsr ArrowRow
        dey
        inx
        cpx #ARROW_ROWS
        bcc @down
        jsr ThumbRows           ; the thumb: grey, x + 1 to x + 7
        lda #1
        jsr AtX
        sta r3L
        stx r3H
        lda #SB_W - 2
        jsr AtX
        sta r4L
        stx r4H
        lda #THUMB_PAT
        jsr SetPattern
        jsr Rectangle
        lda #0
        jmp SetPattern

; ArrowRow: row X of the arrow's shape as a line at y Y (from x + 4 -
; its half width to x + 4 + it). Keeps X, Y.
ArrowRow:
        txa
        pha
        tya
        pha
        sty r11L
        lda #4
        sec
        sbc ArrowHalf,x
        jsr AtX
        sta r3L
        stx r3H
        pla
        pha
        tay
        tsx                     ; (the row number: the stack's second byte)
        lda $0102,x
        tax
        lda #4
        clc
        adc ArrowHalf,x
        jsr AtX
        sta r4L
        stx r4H
        lda #$FF
        jsr HorizontalLine
        pla
        tay
        pla
        tax
        rts

; The arrow pointing up, a half width per line from its tip (as the
; desktop's IC_UP: a point, wider, a stem).
ArrowHalf:      .byte 0, 1, 2, 3, 1
ARROW_ROWS      = * - ArrowHalf

; SbarPress: a click on the strip: an arrow moves sbTop a line, the
; track above or below the thumb a page (never past the end). C clear:
; the click was on the strip (sbTop as it now is; the caller draws the
; list again), C set: not on it. Destroys A, X, Y, r2-r4.
SbarPress:
        lda mouseYPos
        cmp sbY0
        bcc @out
        cmp sbY1
        beq :+
        bcs @out
:       lda mouseXPos           ; x - sbX in 0 .. SB_W - 1
        sec
        sbc sbX
        tax
        lda mouseXPos + 1
        sbc sbX + 1
        bne @out
        cpx #SB_W
        bcc @in
@out:   sec
        rts
@in:    lda mouseYPos
        sec
        sbc sbY0
        cmp #ARROW_H + 1
        bcc @lineUp
        lda sbY1
        sec
        sbc mouseYPos
        cmp #ARROW_H + 1
        bcc @lineDown
        jsr ThumbRows           ; the track: above the thumb, below it
        lda mouseYPos
        cmp r2L
        bcc @pageUp
        cmp r2H
        beq @yes                ; (on the thumb: nothing)
        bcc @yes
        lda sbRows
        bne @down
@lineDown:
        lda #1
@down:  clc                     ; down by A, at most to count - rows
        adc sbTop
        bcs @last
        sta sbTop
        lda sbCount
        sec
        sbc sbRows
        bcc @first              ; (all of them shown)
        cmp sbTop
        bcs @yes
@lastV: sta sbTop
        jmp @yes
@last:  lda sbCount
        sec
        sbc sbRows
        bcs @lastV
@first: lda #0
        sta sbTop
        beq @yes
@lineUp:
        lda #1
        bne @up
@pageUp:
        lda sbRows
@up:    sta r2L                 ; up by A, at most to 0
        lda sbTop
        sec
        sbc r2L
        bcs :+
        lda #0
:       sta sbTop
@yes:   clc
        rts

; Rect: r2-r4 = the strip.
Rect:   lda sbY0
        sta r2L
        lda sbY1
        sta r2H
        lda #0
        jsr AtX
        sta r3L
        stx r3H
        lda #SB_W - 1
        jsr AtX
        sta r4L
        stx r4H
        rts

; AtX: A/X = sbX + A.
AtX:    clc
        adc sbX
        pha
        lda sbX + 1
        adc #0
        tax
        pla
        rts

; ThumbRows: r2L/r2H = the thumb's first and last line in the track
; (between the arrows' boxes): the track's height times sbTop / sbCount
; and (sbTop + sbRows) / sbCount; the whole track when all rows show.
; Destroys A, X, Y.
ThumbRows:
        lda sbY0
        clc
        adc #ARROW_H + 1
        sta r2L                 ; (the track's first line)
        lda sbY1
        sec
        sbc #ARROW_H + 1
        sta r2H                 ; (its last)
        sec
        sbc r2L
        clc
        adc #1
        sta trackH
        lda sbCount
        cmp sbRows
        beq @end                ; (all shown: the whole track)
        bcc @end
        lda sbTop
        jsr Scale
        clc
        adc r2L
        sta first               ; (Scale destroys X and Y)
        lda sbTop
        clc
        adc sbRows
        jsr Scale
        clc
        adc r2L
        sec
        sbc #1
        ldy first
        sty r2L
        cmp r2L                 ; (at least a line)
        bcs :+
        tya
:       sta r2H
@end:   rts

; Scale: A = A * trackH / sbCount (A <= sbCount: at most trackH).
; Destroys X, Y.
Scale:  sta mul
        lda #0
        sta prod
        sta prod + 1
        ldx trackH
        beq @div
@add:   lda prod
        clc
        adc mul
        sta prod
        bcc :+
        inc prod + 1
:       dex
        bne @add
@div:   ldx #0                  ; prod / sbCount by subtraction (the
@sub:   lda prod                ; result is at most trackH: few rounds)
        sec
        sbc sbCount
        tay
        lda prod + 1
        sbc #0
        bcc @end
        sta prod + 1
        sty prod
        inx
        bne @sub
@end:   txa
        rts

        .segment "BSS"

sbX:            .res 2
sbY0:           .res 1
sbY1:           .res 1
sbTop:          .res 1
sbCount:        .res 1
sbRows:         .res 1
trackH:         .res 1
mul:            .res 1
prod:           .res 2
first:          .res 1          ; (ThumbRows)
