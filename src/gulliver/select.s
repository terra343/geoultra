; GUlliver: a part of the page selected with the mouse, to be copied (copy.s;
; docs/design/GULLIVER.md "Copy and save"). It is kept as two places in the page's text, so it
; stays when the page scrolls or is laid out again. A drag selects; a press and its
; release on the same spot are a click, on a link or on a picture. Own code.

        .include "geos.inc"
        .include "web.inc"
        .include "doc.inc"

        .import LineGet, lines, inLine, textBuf, top, drawn, gap, left, rowY, wide, docAt
        .import CharWidth, Up, Down
        .export PlaceAt, SelNone, SelStart, SelUp, SelDrag, SelRow, SelOff, SelAll, SelOrder, selOn, selPic, selFrom, selUntil

InvertRectangle = $C12A         ; GEOS jump table
NEAR            = 4             ; dots the pointer may move in a click
PAGE_END        = TOP_Y + ROWS * 10

        .segment "BSS"

selOn:          .res 1          ; there is one
selPic:         .res 2          ; or a picture that was clicked: its LN_LINK; 0: none
selA:           .res 2          ; where the drag began and where it is: places in the text
selB:           .res 2
down:           .res 1          ; the button is down on the page
downX:          .res 2
downY:          .res 1
selFrom:        .res 2          ; SelOrder's, InvRow's: from the first to before the second
selUntil:       .res 2
place:          .res 2          ; Walk: stop at this place
limit:          .res 2          ; or at this dot
dotX:           .res 2
at:             .res 1
style:          .res 1
row:            .res 1

        .segment "CODE"

; SelNone: none (a new page). Destroys A.
SelNone:
        lda #0
        sta selOn
        sta down
        sta selPic
        sta selPic + 1
        rts

; SelStart: the button went down. C set: not on the page.
SelStart:
        lda mouseYPos
        cmp #TOP_Y
        bcc @no
        cmp #PAGE_END
        bcs @no2
        lda mouseXPos + 1
        ldx mouseXPos
        bit wide
        bpl :+
        cpx #<608               ; (left of the scroll bar)
        sbc #>608
        jmp @x
:       cpx #<304
        sbc #>304
@x:     bcs @no2
        jsr SelOff
        jsr PlaceAt
        bcs @r
        sta selA
        sta selB
        stx selA + 1
        stx selB + 1
        lda mouseXPos
        sta downX
        lda mouseXPos + 1
        sta downX + 1
        lda mouseYPos
        sta downY
        inc down
@r:     clc
        rts
@no:    sec
@no2:   rts

; SelUp: the button came up. C clear: a click on the page.
SelUp:  lda down
        beq @no
        lda #0
        sta down
        lda selOn
        bne @no
        jsr PlaceAt             ; on a picture: that one
        bcs @r
        lda inLine + LN_STYLE
        and #LS_PICTURE
        cmp #LS_PICTURE
        bne @r
        lda inLine + LN_LINK
        sta selPic
        lda inLine + LN_LINK + 1
        sta selPic + 1
@r:     clc
        rts
@no:    sec
        rts

; SelOff: nothing selected any more, on the screen too.
SelOff: lda selOn
        bne :+
        jmp SelNone
:       jsr SelOrder
        jsr Invert
        jmp SelNone

; SelAll: the whole page. (The caller draws anew.)
SelAll: jsr SelNone
        sta selA
        sta selA + 1
        lda docAt
        sta selB
        lda docAt + 1
        sta selB + 1
        inc selOn
        rts

; SelDrag (Tick): follow the pointer while the button is down.
SelDrag:
        lda down
        beq @r
        lda gap                 ; (rows still missing at the top)
        bne @r
        lda selOn
        bne @on
        lda mouseYPos           ; far enough from where it went down?
        sec
        sbc downY
        jsr @far
        bcs @on
        lda mouseXPos + 1
        cmp downX + 1
        bne @on                 ; (or nearly: a page's middle, no matter)
        lda mouseXPos
        sbc downX
        beq @r
        jsr @far
        bcc @r
@on:    jsr PlaceAt
        bcs @edge
        pha
        cmp selB
        bne @new
        cpx selB + 1
        beq @same
@new:   lda selB                ; from the old end to the new one, turned
        sta selFrom
        lda selB + 1
        sta selFrom + 1
        pla
        sta selB
        sta selUntil
        stx selB + 1
        stx selUntil + 1
        lda #1
        sta selOn
        jsr Order
        jsr Invert
        jmp @edge
@same:  pla
@edge:  lda mouseYPos           ; beyond the page: it scrolls
        cmp #TOP_Y
        bcs :+
        jmp Up
:       cmp #PAGE_END
        bcc @r
        jmp Down
@far:   bcs :+                  ; C set: the difference A (C as sbc left it) is NEAR or more
        eor #$FF
        adc #1
:       cmp #NEAR
@r:     rts

; SelOrder: from, until = the selection, the first place first.
SelOrder:
        ldx #1
@c:     lda selA,x
        sta selFrom,x
        lda selB,x
        sta selUntil,x
        dex
        bpl @c
Order:  lda selUntil
        cmp selFrom
        lda selUntil + 1
        sbc selFrom + 1
        bcs @r
        ldx #1
@swap:  lda selFrom,x
        ldy selUntil,x
        sta selUntil,x
        tya
        sta selFrom,x
        dex
        bpl @swap
@r:     rts

; Invert: the letters from `from` to `until` that are on the screen turned.
Invert: lda #0
        sta row
@row:   lda row
        cmp drawn
        bcs @r
        jsr RowLine
        lda rowY
        pha
        lda row
        asl
        sta rowY
        asl
        asl
        adc rowY
        adc #TOP_Y
        sta rowY
        jsr InvRow
        pla
        sta rowY
        inc row
        bne @row
@r:     rts

; RowLine: the line of row A in inLine, textBuf.
RowLine:
        clc
        adc top
        pha
        lda top + 1
        adc #0
        tax
        pla
        jmp LineGet

; SelRow (show.s Row): the line inLine was drawn at rowY: its selected part turned.
SelRow: lda selOn
        beq Ret
        jsr SelOrder
; InvRow: the letters of inLine at rowY from `from` to `until`.
InvRow: lda inLine + LN_COUNT
        beq Ret
        lda #$7F
        sta limit + 1
        lda selFrom
        ldx selFrom + 1
        jsr Walk
        lda dotX
        pha
        lda dotX + 1
        pha
        lda selUntil
        ldx selUntil + 1
        jsr Walk
        pla
        sta r3H
        pla
        sta r3L
        lda dotX                   ; r4 = the last dot
        sec
        sbc #1
        sta r4L
        lda dotX + 1
        sbc #0
        sta r4H
        lda r4L
        cmp r3L
        lda r4H
        sbc r3H
        bcc Ret                 ; (none in this line)
        lda rowY
        sta r2L
        clc
        adc #9
        sta r2H
        jmp InvertRectangle
Ret:    rts

; PlaceAt: A/X = the place in the text under the pointer, or next to it; inLine = its
; line. C set: no line there at all.
PlaceAt:
        lda drawn
        beq @no
        lda mouseYPos
        sec
        sbc #TOP_Y
        bcs :+
        lda #0
:       ldx #$FF
@div:   inx
        sbc #10
        bcs @div
        txa
        cmp drawn
        bcc :+
        lda drawn
        sbc #1
:       jsr RowLine
        lda mouseXPos
        sta limit
        lda mouseXPos + 1
        sta limit + 1
        lda #$FF
        tax
        jsr Walk
        lda inLine + LN_POS
        clc
        adc at
        pha
        lda inLine + LN_POS + 1
        adc #0
        tax
        pla
        clc
        rts
@no:    sec
        rts

; Walk: along inLine as far as place A/X of the text or the middle of a letter at dot
; `limit`: dotX = the dot, `at` = the bytes before it.
Walk:   sec                     ; the place in this line: 0-255
        sbc inLine + LN_POS
        sta place
        txa
        sbc inLine + LN_POS + 1
        bcs :+
        lda #0                  ; (before it)
        sta place
:       beq :+
        lda #$FF
        sta place
:       lda left
        clc
        adc inLine + LN_X
        sta dotX
        lda #0
        sta at
        adc #0
        sta dotX + 1
        lda inLine + LN_STYLE
        sta style
@byte:  ldy at
        cpy inLine + LN_COUNT
        bcs @r
        cpy place
        bcs @r
        lda textBuf,y
        cmp #' '
        bcs @char
        cmp #DOC_BOLD
        bne :+
        lda style
        ora #LS_BOLD
        bne @set
:       cmp #DOC_BOLDEND
        bne @next
        lda style
        and #<~LS_BOLD
@set:   sta style
@next:  inc at
        bne @byte
@char:  ldx style
        jsr CharWidth
        pha
        lsr
        clc
        adc dotX
        tay
        lda dotX + 1
        adc #0
        cpy limit
        sbc limit + 1
        pla
        bcs @r                  ; (the pointer is before its middle)
        adc dotX
        sta dotX
        bcc @next
        inc dotX + 1
        bne @next
@r:     rts
