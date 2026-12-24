; GetScanLine, for graphics.s and, on the C128 (where the drawing code is in
; RAM block 0), for text.s too: a line's address for every character.

; GetScanLine: X = y. Returns r5/r6 = line addresses in the foreground
; and background screen as selected by dispBufferOn. Destroys A.
        PORT128 "graphics: NormalizeX, and the VDC bitmap (80 bytes a line) in 80 columns"
GetScanLine:
        tya
        pha
        txa
        lsr
        lsr
        lsr
        tay
        cpy #LAST_ROW           ; (past the screen: row 25, as GEOS 2.0)
        bcc :+
        ldy #LAST_ROW
:       txa
        and #7
        clc
        adc rowLo,y
        sta r5L
        sta r6L
        lda rowHi,y
        adc #0
        pha
        clc
        adc #>BACK_SCR_BASE
        sta r6H
        pla
        clc
        adc #>SCREEN_BASE
        sta r5H
        bit dispBufferOn
        bpl @noFore
        bvs @done               ; both: r5 foreground, r6 background
        lda r5L                 ; foreground only
        sta r6L
        lda r5H
        sta r6H
        bne @done               ; (always: a high byte of the screen)
@noFore:
        bvc @none
        lda r6L                 ; background only
        sta r5L
        lda r6H
        sta r5H
        bne @done               ; (always)
@none:  lda #<(SCREEN_BASE + 12 * 320 + 160)
        sta r5L
        sta r6L
        lda #>(SCREEN_BASE + 12 * 320 + 160)
        sta r5H
        sta r6H
@done:  pla
        tay
        rts

