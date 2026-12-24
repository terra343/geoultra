; Text: LoadCharSet, UseSystemFont, GetCharWidth, GetRealSize, PutChar,
; SmallPutChar, PutString, i_PutString, PutDecimal. Written from the
; HG2G2022 descriptions; checked against GEOS 2.0 with the conformance
; harness (tests/conformance/text.py). Styles: bold, underline and
; reverse here; italic and outline in overlay module 165 (issue #52),
; which builds each styled row and draws it through DrawRow.

        .include "geos.inc"
.if MACHINE = 128
        .import CallOut, FarToB0, B0_DrawCell80, B0_DrawRow80
        .export glyphWidth, cellWidth, rowNo, clipLo, clipEnd
.endif

        .export LoadCharSet, UseSystemFont, GetCharWidth, GetRealSize
        .export PutChar, SmallPutChar, PutString, i_PutString, PutDecimal
        .export StringWidth, DeleteChar
.if MACHINE = 64
        .import GetScanLine
.else
        .import NormalizeX
        .import rowLo, rowHi    ; (scanline.inc, at the end)
LAST_ROW        = 25
.endif
        .import SystemFont, GraphicsString, OvlCall, Numbered
        .include "texts.inc"            ; (TX_BASE)

        .segment "DATA"

lastWidth:      .byte 0
glyphWidth:     .byte 0
cellWidth:      .byte 0
rowNo:          .byte 0
column:         .byte 0
prevBit:        .byte 0
clipLo:         .byte 0             ; the cell's first column inside the margins
clipEnd:        .byte 0             ; and the column after its last (ClipCols)
fastOn:         .byte 0             ; $80: DrawCell draws by bytes (FastGlyph)
fShift:         .byte 0             ; FastGlyph's shift: count, bit 7 to the left
fMaskH:         .byte 0             ; the cell's columns as screen bits, in the
fMaskL:         .byte 0             ; first card and the next (FastSetup)
fInvH:          .byte 0             ; their complements (the bits the glyph
fInvL:          .byte 0             ; leaves alone)
fG:             .res 3              ; WideGlyph: the glyph's columns as 24
                                    ; screen bits from x & $FFF8 (WideSetup)
fC:             .res 3              ; and the cell's (bold: one more)
fBold:          .byte 0             ; SET_BOLD when bold (WideSetup)
digits:         .res 5
digitCount:     .byte 0
decFormat:      .byte 0
swMode:         .byte 0
swIndex:        .byte 0

        .segment "RODATA"

bitMask:
        .byte $80, $40, $20, $10, $08, $04, $02, $01
decLo:  .byte <10000, <1000, <100, <10, <1
decHi:  .byte >10000, >1000, >100, >10, >1

        .segment "CODE"                 ; (not under I/O: GEOS 2.0 allows it with I/O on)

; LoadCharSet: r0 = font header. Destroys A, Y. (Loops: GEOS keeps the
; four values, then the two pointers, one after the other from
; baselineOffset on.)
LoadCharSet:
        ldy #3                  ; baselineOffset, curSetWidth, curHeight
@head:  lda (r0),y
        sta baselineOffset,y
        dey
        bpl @head
        ldy #4
@ptr:   clc                     ; index table, bitstream = header + offset
        lda (r0),y
        adc r0L
        sta baselineOffset,y
        iny
        lda (r0),y
        adc r0H
        sta baselineOffset,y
        iny
        cpy #8
        bne @ptr
        rts
        .assert curSetWidth = baselineOffset + 1 && curHeight = baselineOffset + 3, error, "LoadCharSet"
        .assert curIndexTable = baselineOffset + 4 && cardDataPntr = baselineOffset + 6, error, "LoadCharSet"

; UseSystemFont. Destroys A, X, Y, r0.
UseSystemFont:
        lda #<SystemFont
        sta r0L
        lda #>SystemFont
        sta r0H
        jmp LoadCharSet

; GetCharWidth: A = character. Returns A = plain width (0 below 32).
; Destroys Y.
GetCharWidth:
        cmp #32
        bcs @char
        lda #0
        rts
@char:  sec
        sbc #32
        asl
        tay
        iny
        iny
        lda (curIndexTable),y
        dey
        dey
        sec
        sbc (curIndexTable),y
        rts

; GetRealSize: A = character, X = style mode. Returns Y = width with the
; style, X = height, A = baseline offset.
GetRealSize:
        stx column
        jsr GetCharWidth
        tay
        lda column
        and #SET_BOLD
        beq @outline
        iny
@outline:
        ldx curHeight
        lda column
        and #SET_OUTLINE
        beq @plain
        iny
        iny
        inx
        inx
        lda baselineOffset      ; outline: baseline 2 lower
        clc
        adc #2
        rts
@plain: lda baselineOffset
        rts

; PutChar: A = character or escape code, r11 = x, r1H = baseline y.
; Returns r11 = next x. Destroys A, X, Y, r1L, r2-r10, r12, r13.
PutChar:
        cmp #32
        bcs @print
        jmp Escape
@print: pha
.if MACHINE = 128
        jsr NormR11
        pla
        pha
.endif
        ldx currentMode
        jsr GetRealSize
        sty lastWidth
        lda r11H                ; left of leftMargin: skip, advance, fault
        cmp leftMargin+1
        bcc @left
        bne @right
        lda r11L
        cmp leftMargin
        bcc @left
@right: lda r11L                ; r13 = right edge = x + width - 1
        clc
        adc lastWidth
        sta r13L
        lda r11H
        adc #0
        sta r13H
        lda r13L
        bne @dec
        dec r13H
@dec:   dec r13L
        lda rightMargin+1
        cmp r13H
        bcc @fault
        bne @draw
        lda rightMargin
        cmp r13L
        bcc @fault
@draw:  pla
        jsr DrawChar
        jmp Advance
@left:  pla
        jsr Advance
        jmp StringFault
@fault: pla
StringFault:
        lda StringFaultVec
        ora StringFaultVec+1
        beq @none
        CALLOUT StringFaultVec
@none:  rts

; r11 += lastWidth
Advance:
        lda r11L
        clc
        adc lastWidth
        sta r11L
        bcc @end
        inc r11H
@end:   rts

; SmallPutChar: A = printable character, no escapes, no margin faults.
SmallPutChar:
        pha
        ldx currentMode
        jsr GetRealSize
        sty lastWidth
        pla
        jsr DrawChar
        jmp Advance

; Draw character A (32 or above) at r11/r1H in currentMode, clipped to
; leftMargin..rightMargin, windowTop..windowBottom and the screen.
; Italic or outline: module 165 (Styled), which returns to our caller.
DrawChar:
        tax
        lda currentMode
        and #SET_ITALIC | SET_OUTLINE
        beq :+
        txa
        jmp Styled
:       txa
        pha
        jsr GetCharWidth
        sta glyphWidth
        sta cellWidth
        jsr ClipCols            ; (destroys A, X, Y; the character is on the stack)
        lda currentMode
        and #SET_BOLD
        beq @nobold
        inc cellWidth
@nobold:
        pla
        sec
        sbc #32
        asl
        tay
        lda (curIndexTable),y   ; r9 = bit offset of the glyph
        sta r9L
        iny
        lda (curIndexTable),y
        sta r9H
.if MACHINE = 128
        .segment "KCODE"
; NormR11: r11 as a pixel of this screen when it has DOUBLE_W (bits 15 and
; 14 differ). Destroys A, X.
NormR11:
        lda r11H
        asl a
        eor r11H
        bpl :+
        ldx #r11
        jmp NormalizeX
:       rts
        .segment "CODE"
        bit graphMode
        bmi DrawCell
.endif
        jsr FastSetup           ; (a plain glyph inside the margins: by bytes)

; Draw the cell (glyphWidth bits of the glyph at r9, cellWidth columns)
; row by row in currentMode.
DrawCell:
.if MACHINE = 128
        bit graphMode
        bpl :+
        jsr FarToB0
        .addr B0_DrawCell80 - 1
:
.endif
        lda r1H                 ; top above the screen: nothing is drawn (as
        cmp baselineOffset      ; GEOS 2.0, measured: not even the rows
        bcs @top                ; below line 0; tests/conformance/text.py)
        rts
@top:   bit fastOn
        bpl @slow
        jmp FastGlyph
@slow:  lda cardDataPntr
        sta r4L
        lda cardDataPntr+1
        sta r4H
        lda #0
        sta rowNo
@row:   lda rowNo
        cmp curHeight
        bcs @done
        lda r1H                 ; r10H = screen line
        sec
        sbc baselineOffset
        clc
        adc rowNo
        sta r10H
        cmp windowTop
        bcc @next
        lda windowBottom
        cmp r10H
        bcc @next
        lda r10H
        cmp #SC_PIX_HEIGHT
        bcs @next
        jsr DrawRow
@next:  clc
        lda r4L
        adc curSetWidth
        sta r4L
        lda r4H
        adc curSetWidth+1
        sta r4H
        inc rowNo
        jmp @row
@done:  rts

; --- Text by bytes (issue #12: at 1 MHz the pixel path made all text
; several times slower than GEOS 2.0) ---------------------------------------

; FastSetup (DrawChar, r9 = the glyph's bit offset): fastOn = $80 when the
; glyph can be drawn 8 pixels at a time: no underline or reverse
; (italic and outline are drawn plain anyway), its cell at most 16
; columns, inside the margins (ClipCols: clipLo 0, clipEnd past the cell)
; and the screen (x 0 to x + cell <= 320). A plain glyph of at most 8
; columns: fMaskH/L = its columns as screen bits (FastGlyph's two bytes);
; a bold one or a wider one (the C= sign in menus, issue #12): fastOn bit
; 6 too and fG/fC (WideSetup, three bytes). Then fShift = the font bits'
; shift to the screen bit (x & 7) - (r9 & 7), r9 = the glyph's first font
; byte (r9 / 8), r8 = x & $FFF8. Destroys A, X, Y, r1L.
FastSetup:
        lda #0
        sta fastOn
        beq @test
@out:   rts                     ; (the branches' near exit)
@test:  lda currentMode
        and #SET_UNDERLINE | SET_REVERSE
        bne @out
        lda cellWidth
        cmp #WIDE_MAX + 1
        bcs @out
        lda clipLo
        bne @out
        lda clipEnd
        cmp cellWidth
        bcc @out
        lda r11H
        beq @in
        cmp #1
        bne @out
        lda r11L                ; (x 256-319: x + cell <= 320)
        clc
        adc cellWidth
        bcs @out
        cmp #<320 + 1
        bcs @out
@in:    lda currentMode         ; bold, or wider than 8: three bytes
        and #SET_BOLD
        bne @wide
        lda glyphWidth
        cmp #9
        bcc @narrow
@wide:  jsr WideSetup
        jmp @common
@narrow:
        ldx glyphWidth          ; the mask: glyphWidth bits from the left
        lda #0
        beq @mtest
@m:     sec
        ror a
@mtest: dex
        bpl @m
        sta fMaskH
        lda #0
        sta fMaskL
        lda r11L                ; shifted to x & 7
        and #7
        tax
        beq @shift
@ms:    lsr fMaskH
        ror fMaskL
        dex
        bne @ms
@shift: lda fMaskH
        eor #$FF
        sta fInvH
        lda fMaskL
        eor #$FF
        sta fInvL
@common:
        lda r9L                 ; fShift = (x & 7) - (r9 & 7)
        and #7
        sta r1L
        lda r11L
        and #7
        sec
        sbc r1L
        bpl @right
        eor #$FF                ; (to the left: |d| with bit 7)
        adc #1
        ora #$80
@right: sta fShift
        lsr r9H                 ; r9 = its first font byte (r9 / 8)
        ror r9L
        lsr r9H
        ror r9L
        lsr r9H
        ror r9L
        lda r11L                ; r8 = x & $FFF8
        and #$F8
        sta r8L
        lda r11H
        sta r8H
        lda fastOn              ; ($40 from WideSetup, else 0)
        ora #$80
        sta fastOn
@no:    rts

; FastGlyph (DrawCell, FastSetup's fastOn): the glyph's rows that are
; visible (one block: inside windowTop..windowBottom and the screen) by
; bytes: the screen address computed once and stepped (+1 in a card,
; +313 into the next card row), the font pointer stepped by
; curSetWidth. Per row two font bytes are shifted into place and the
; cell's columns written into the screen's two bytes (the first card and
; the next) of both buffers as the pixel path does: set where the glyph
; has a bit, cleared elsewhere in the cell. Destroys A, X, Y, r2, r3,
; r5, r6, r10H, rowNo.
FastGlyph:
        lda r1H                 ; r10H = the glyph's top line
        sec
        sbc baselineOffset
        sta r10H
        clc                     ; rowNo = its end line (exclusive), at
        adc curHeight           ; most the window's bottom + 1 and 200
        bcc :+
        lda #$FF
:       sta rowNo
        lda windowBottom
        cmp #SC_PIX_HEIGHT - 1
        bcc :+
        lda #SC_PIX_HEIGHT - 1
:       clc
        adc #1
        cmp rowNo
        bcs :+
        sta rowNo
:       lda cardDataPntr        ; r2 = the font's first row + the glyph's
        clc                     ; first byte
        adc r9L
        sta r2L
        lda cardDataPntr+1
        adc r9H
        sta r2H
@skip:  lda r10H                ; rows above the window: skipped
        cmp windowTop
        bcs @first
        cmp rowNo
        bcs @none
        inc r10H
        clc
        lda r2L
        adc curSetWidth
        sta r2L
        lda r2H
        adc curSetWidth+1
        sta r2H
        jmp @skip
@first: cmp rowNo
        bcc :+
@none:  rts
:       tax
        jsr GetScanLine
        clc
        lda r5L
        adc r8L
        sta r5L
        lda r5H
        adc r8H
        sta r5H
        clc
        lda r6L
        adc r8L
        sta r6L
        lda r6H
        adc r8H
        sta r6H
        bit fastOn              ; bold or wide: three bytes a row
        bvc @row
        jmp WideRows
@row:   ldy #1
        lda (r2),y
        sta r3L
        dey
        lda (r2),y
        sta r3H
        lda fShift
        beq @put
        bmi @left
        tax
@r:     lsr r3H
        ror r3L
        dex
        bne @r
        beq @put
@left:  and #$7F
        tax
@l:     asl r3L
        rol r3H
        dex
        bne @l
@put:   lda r3H                 ; the first card (Y = 0)
        and fMaskH
        sta r3H
        lda (r5),y
        and fInvH
        ora r3H
        sta (r5),y
        lda (r6),y
        and fInvH
        ora r3H
        sta (r6),y
        lda fMaskL              ; the next card, when the cell reaches it
        beq @step
        and r3L
        sta r3L
        ldy #8
        lda (r5),y
        and fInvL
        ora r3L
        sta (r5),y
        lda (r6),y
        and fInvL
        ora r3L
        sta (r6),y
@step:  inc r10H
        lda r10H
        cmp rowNo
        bcs @end
        clc                     ; the font's next row
        lda r2L
        adc curSetWidth
        sta r2L
        lda r2H
        adc curSetWidth+1
        sta r2H
        lda r10H                ; the screen's next line
        and #7
        beq @card
        inc r5L                 ; (in the card: its low 3 bits, no carry)
        inc r6L
        jmp @row
@card:  clc                     ; into the next card row: + 320 - 7
        lda r5L
        adc #<313
        sta r5L
        lda r5H
        adc #>313
        sta r5H
        clc
        lda r6L
        adc #<313
        sta r6L
        lda r6H
        adc #>313
        sta r6H
        jmp @row
@end:   rts

        .segment "KCODE"        ; (the low kernal area: room since DrawLine
                                ; went to module 135)

; WideSetup (FastSetup): a bold glyph, or one wider than 8 columns (the C=
; sign that Berkeley's programs and the desktop put in their menus is 11):
; fG = the glyph's columns, fC = the cell's (bold: each column one more
; to the right, GEOS's bold), both as 24 screen bits from x & $FFF8;
; fBold = SET_BOLD or 0; fastOn = $40. At most 16 columns plus x & 7 fit
; in the three bytes. Destroys A, X.
WIDE_MAX        = 16            ; the widest cell drawn by bytes
WideSetup:
        lda #0
        sta fG
        sta fG+1
        sta fG+2
        ldx glyphWidth
        beq @shift
@ones:  sec                     ; glyphWidth bits from the left
        ror fG
        ror fG+1
        ror fG+2
        dex
        bne @ones
@shift: lda r11L                ; shifted to x & 7
        and #7
        tax
        beq @cell
@sh:    lsr fG
        ror fG+1
        ror fG+2
        dex
        bne @sh
@cell:  lda fG                  ; fC = fG, bold: fG | fG >> 1
        sta fC
        lda fG+1
        sta fC+1
        lda fG+2
        sta fC+2
        lda currentMode
        and #SET_BOLD
        sta fBold
        beq @end
        lda fG
        lsr
        ora fC
        sta fC
        lda fG+1
        ror
        ora fC+1
        sta fC+1
        lda fG+2
        ror
        ora fC+2
        sta fC+2
@end:   lda #$40
        sta fastOn
        rts

; WideRows (FastGlyph, bit 6 of fastOn): the rows as FastGlyph draws them
; (r2 the font row, r5/r6 the screen at x & $FFF8 on line r10H, rowNo the
; end), but three font bytes shifted into r3L, r3H, r4L; bold: the glyph's
; columns kept and each set bit also set one to the right; then the cell's
; columns (fC) written into up to three cards of both buffers: set where
; the row has a bit, cleared elsewhere in the cell, the rest kept.
; Destroys A, X, Y, r2-r6, r10H.
WideRows:
@row:   ldy #0
        lda (r2),y
        sta r3L
        iny
        lda (r2),y
        sta r3H
        iny
        lda (r2),y
        sta r4L
        lda fShift
        beq @bold
        bmi @left
        tax
@r:     lsr r3L
        ror r3H
        ror r4L
        dex
        bne @r
        beq @bold
@left:  and #$7F
        tax
@l:     asl r4L
        rol r3H
        rol r3L
        dex
        bne @l
@bold:  lda fBold
        beq @put
        lda r3L                 ; (each byte's lowest bit carries into the
        and fG                  ; next byte's highest)
        sta r3L
        lsr
        ora r3L
        sta r3L
        lda r3H
        and fG+1
        sta r3H
        ror
        ora r3H
        sta r3H
        lda r4L
        and fG+2
        sta r4L
        ror
        ora r4L
        sta r4L
@put:   ldx #0
        ldy #0
@card:  lda fC,x
        beq @step               ; (the cell ends before this card)
        lda (r5),y              ; screen ^ ((screen ^ row) & cell)
        eor r3L,x
        and fC,x
        eor (r5),y
        sta (r5),y
        lda (r6),y
        eor r3L,x
        and fC,x
        eor (r6),y
        sta (r6),y
        tya
        clc
        adc #8
        tay
        inx
        cpx #3
        bne @card
@step:  inc r10H
        lda r10H
        cmp rowNo
        bcs @end
        clc                     ; the font's next row
        lda r2L
        adc curSetWidth
        sta r2L
        lda r2H
        adc curSetWidth+1
        sta r2H
        lda r10H                ; the screen's next line
        and #7
        beq @next
        inc r5L                 ; (in the card: its low 3 bits, no carry)
        inc r6L
        jmp @row
@next:  clc                     ; into the next card row: + 320 - 7
        lda r5L
        adc #<313
        sta r5L
        lda r5H
        adc #>313
        sta r5H
        clc
        lda r6L
        adc #<313
        sta r6L
        lda r6H
        adc #>313
        sta r6H
        jmp @row
@end:   rts
        .assert r4L = r3H + 1 && r3H = r3L + 1, error, "WideRows: r3L, r3H, r4L in a row"

        .segment "CODE"

; One pixel row of the character: font row at r4, glyph at bit r9.
SC_BYTE_LEN     = 8000          ; a bitmap's bytes (its end: base | $1F40)
        .assert <SCREEN_BASE = 0 && <BACK_SCR_BASE = 0 && (>SCREEN_BASE & $1F) = 0 && (>BACK_SCR_BASE & $1F) = 0, error, "DrawRow: bitmaps on 8 KB boundaries"
        PORT128 "text: the wider system font in 80 columns"
DrawRow:
.if MACHINE = 128
        bit graphMode
        bpl :+
        jmp DrawRow80
        .segment "KCODE"
; DrawRow80: r8 and rowNo kept, which StyledOv has its state in.
DrawRow80:
        lda r8L
        pha
        lda r8H
        pha
        lda rowNo
        pha
        jsr @draw
        pla
        sta rowNo
        pla
        sta r8H
        pla
        sta r8L
        rts
@draw:  jsr FarToB0
        .addr B0_DrawRow80 - 1
        .segment "CODE"
:
.endif
        ldx r10H
        jsr GetScanLine
        lda r5H                 ; r12 = the end of r5's bitmap ($A000 or
        ora #>(SC_BYTE_LEN - 1) ; $6000 + 8000): a pixel past x 319 runs on
        sta r12H                ; into the next card row, as in GEOS 2.0
        lda r11L                ; r5/r6 += x & $FFF8
        and #$F8
        sta r12L
        clc
        adc r5L
        sta r5L
        lda r11H
        adc r5H
        sta r5H
        lda r12L
        clc
        adc r6L
        sta r6L
        lda r11H
        adc r6H
        sta r6H
        lda r11L
        and #7
        tax
        lda bitMask,x
        sta r7L                 ; screen bit
        lda r9L                 ; r2 = r4 + r9 / 8, r3L = font bit
        sta r2L
        lda r9H
        lsr
        ror r2L
        lsr
        ror r2L
        lsr
        ror r2L
        sta r2H
        clc
        lda r2L
        adc r4L
        sta r2L
        lda r2H
        adc r4H
        sta r2H
        lda r9L
        and #7
        tax
        lda bitMask,x
        sta r3L
        lda #<SC_BYTE_LEN
        sta r12L
        lda r10H                ; screen lines 152-159 drawn into the
        sec                     ; background: nothing past their card row
        sbc #152                ; (r12 = the background's base + $1900).
        cmp #8                  ; geoWrite prints a line in two bands, lines
        bcs :+                  ; 144-151 and 152-159 ($7680-$78FF); a
        bit dispBufferOn        ; character of the second past x 319 wrapped
        bvc :+                  ; into the printer driver at $7900 (its jump
        lda r12H                ; table: the user's brochure hung on page 3,
        and #$E0                ; 2026-11-21; tests/print/gwbroch.py)
        ora #>$1900
        sta r12H
        lda #0
        sta r12L
:       lda #0
        sta column
        sta prevBit
@col:   lda #0                  ; font bit of this column
        ldx column
        cpx glyphWidth
        bcs @bit
        ldy #0
        lda (r2),y
        and r3L
        beq @bit
        lda #1
@bit:   tax
        lda currentMode
        and #SET_BOLD
        beq @nobold
        txa
        ora prevBit
        stx prevBit
        tax
@nobold:
        lda currentMode         ; underline: the row under the baseline
        and #SET_UNDERLINE      ; inverted over the cell, after bold (and
        beq @noul               ; outline), as GEOS 2.0 (measured, #52: a
        lda baselineOffset      ; descender there leaves a gap)
        clc
        adc #1
        cmp rowNo
        bne @noul
        txa
        eor #1
        tax
@noul:  lda currentMode
        and #SET_REVERSE
        beq @put
        txa
        eor #1
        tax
@put:   lda column              ; only the columns inside the margins
        cmp clipLo              ; (ClipCols: SmallPutChar clips, HG2G;
        bcc @skip               ; geoPublish narrows the margins to a
        cmp clipEnd             ; column, issue #1)
        bcs @skip
        lda r5H                 ; only within the bitmap (r5 < r12: geoWrite
        cmp r12H                ; prints a 640-dot line as two card rows,
        bcc @write              ; x 320-639 drawn as the next row's 0-319;
        bne @skip               ; the user's PDF lost a character a line at
        lda r5L                 ; x 320 until 2026-11-16, when only x < 320
        cmp r12L                ; was drawn)
        bcs @skip
@write: ldy #0
        txa
        beq @clear
        lda (r5),y
        ora r7L
        sta (r5),y
        lda (r6),y
        ora r7L
        sta (r6),y
        jmp @skip
@clear: lda r7L
        eor #$FF
        sta r13L
        lda (r5),y
        and r13L
        sta (r5),y
        lda (r6),y
        and r13L
        sta (r6),y
@skip:  lsr r7L                 ; next screen pixel
        bcc @font
        lda #$80
        sta r7L
        clc
        lda r5L
        adc #8
        sta r5L
        bcc @b6
        inc r5H
@b6:    clc
        lda r6L
        adc #8
        sta r6L
        bcc @font
        inc r6H
@font:  lsr r3L                 ; next font bit
        bcc @x
        lda #$80
        sta r3L
        inc r2L
        bne @x
        inc r2H
@x:     inc column
        lda column
        cmp cellWidth
        beq @end
        jmp @col
@end:   rts

; ClipCols: clipLo/clipEnd = the cell's columns (from r11) inside
; leftMargin..rightMargin, 0..255: columns clipLo to clipEnd - 1 are drawn.
; Signed 16-bit (r11 may be a little negative). Destroys A, X, Y.
; Own code from HG2G's description of SmallPutChar and GEOS 2.0's
; behaviour measured in the conformance harness (tests/conformance/text.py).
        .segment SEG_CLIP
ClipCols:
        lda leftMargin          ; leftMargin - x
        sec
        sbc r11L
        tax
        lda leftMargin+1
        sbc r11H
        jsr @clamp
        stx clipLo
        lda rightMargin         ; rightMargin - x + 1
        sec
        sbc r11L
        tax
        lda rightMargin+1
        sbc r11H
        inx
        bne :+
        clc
        adc #1
:       jsr @clamp
        stx clipEnd
        rts
@clamp: tay                     ; A:X signed -> X 0..255
        bpl :+
        ldx #0
        rts
:       beq :+
        ldx #$FF
:       rts
        .segment "CODE"

; Italic and outline (DrawChar, A = the character): module 165.
Styled: jsr OvlCall
        .byte 165, 0

; Escape codes below 32 and StringWidth: overlay module 132 (room in
; the resident kernal for the fast path). Stubs entered like the routines.
Escape: jsr OvlCall
        .byte 132, 0
StringWidth:
        jsr OvlCall
        .byte 132, 3

; r0 += 1, A = (r0)
NextByte:
        inc r0L
        bne @get
        inc r0H
@get:   ldy #0
        lda (r0),y
        rts

        .segment "CODE"                 ; (not under I/O: GEOS 2.0 allows it with I/O on)

; PutString: r0 = string, r11 = x, r1H = y. Returns r0 at the NULL. An
; address in $D800-$DFFF is one of GeoUltra's texts by its number
; (gettext.s Numbered: r0 = it, fetched), so menus and dialogues can
; hold numbers; no program can have a string there, under the I/O area.
PutString:
        lda r0H
        and #$F8
        cmp #>TX_BASE
        bne @loop
        jsr Numbered
@loop:  ldy #0
        lda (r0),y
        beq @end
        jsr PutChar
        inc r0L
        bne @loop
        inc r0H
        bne @loop
@end:   rts

; i_PutString: .word x, .byte y, string, 0 follow the jsr.
i_PutString:
        pla
        sta r0L
        pla
        sta r0H
        jsr NextByte
        sta r11L
        jsr NextByte
        sta r11H
        jsr NextByte
        sta r1H
        inc r0L
        bne @put
        inc r0H
@put:   jsr PutString
        lda r0H                 ; return to the byte after the NULL
        pha
        lda r0L
        pha
        rts

        .segment SEG_BF         ; $BF40-$BFFF (GEOS 2.0's kernal starts there too)

; PutDecimal: A = format, r0 = number, r11 = x, r1H = y.
PutDecimal:
        sta decFormat
        ldx #0                  ; five digits, most significant first
@digit: ldy #0
@sub:   lda r0L
        sec
        sbc decLo,x
        pha
        lda r0H
        sbc decHi,x
        bcc @less
        sta r0H
        pla
        sta r0L
        iny
        bne @sub
@less:  pla
        tya
        sta digits,x
        inx
        cpx #5
        bne @digit
        ldx #0                  ; first digit to print
        lda decFormat
        and #SET_SUPRESS
        beq @first
@lead:  cpx #4
        beq @first
        lda digits,x
        bne @first
        inx
        bne @lead
@first: stx digitCount
        lda decFormat           ; right justify in the field width
        bmi @print
        lda #0
        sta r0L
@width: lda digits,x
        ora #'0'
        jsr GetCharWidth
        clc
        adc r0L
        sta r0L
        inx
        cpx #5
        bne @width
        lda decFormat
        and #$3F
        sec
        sbc r0L
        bcc @print
        clc
        adc r11L
        sta r11L
        bcc @print
        inc r11H
@print: ldx digitCount
@out:   lda digits,x
        ora #'0'
        stx digitCount
        jsr PutChar
        ldx digitCount
        inx
        cpx #5
        bne @out
        rts

; StringWidth (GeoUltra, no GEOS jump table entry): r0 = string (up to
; 255 bytes). Returns r2 = its width in pixels in the current font,
; following the style codes in it from currentMode (bold is wider);
; position codes are skipped. For centring and laying out text by its
; measured width. Destroys A, X, Y.
        .segment "CODE"

; DeleteChar (for GetString) and EraseLast (BACKSPACE): module 132.
DeleteChar:
        jsr OvlCall
        .byte 132, 6
EraseLast:
        jsr OvlCall
        .byte 132, 9


; --- Overlay module 132: control codes and string widths ------------------

        .segment "OVL132"
        .scope Mod132

        jmp EscapeOv            ; entry 0 (text.s Escape)
        jmp StringWidthOv       ; entry 3 (text.s StringWidth)
        jmp DeleteCharOv        ; entry 6 (text.s DeleteChar)
        jmp EraseLastOv         ; entry 9 (text.s EraseLast)

; Escape codes below 32. Multi-byte codes read their parameters through
; r0 (PutString keeps r0 on the current byte).
EscapeOv:
        cmp #BACKSPACE
        bne @notBs
        jmp EraseLastOv
@notBs: cmp #CR
        beq @cr
        cmp #LF
        beq @lf
        cmp #UPLINE
        beq @up
        cmp #HOME
        beq @home
        cmp #GOTOX
        beq @gotox
        cmp #GOTOY
        beq @gotoy
        cmp #GOTOXY
        beq @gotoxy
        cmp #ESC_GRAPHICS
        beq @graphics
        ldx #6                  ; style codes
@style: cmp styleCode,x
        beq @setStyle
        dex
        bpl @style
        cmp #PLAINTEXT
        bne @end
        lda #SET_PLAINTEXT
        sta currentMode
@end:   rts
@setStyle:
        lda currentMode
        and styleAnd,x
        ora styleOr,x
        sta currentMode
        rts
@cr:    lda leftMargin
        sta r11L
        lda leftMargin+1
        sta r11H
@lf:    lda r1H
        sec
        adc curHeight
        sta r1H
        rts
@up:    lda r1H                 ; up curHeight lines (LF goes down one more)
        sec
        sbc curHeight
        sta r1H
        rts
@home:  lda #0
        sta r11L
        sta r11H
        sta r1H
        rts
@gotox: jsr NextByte
        sta r11L
        jsr NextByte
        sta r11H
        rts
@gotoy: jsr NextByte
        sta r1H
        rts
@gotoxy:
        jsr @gotox
        jmp @gotoy
@graphics:                      ; a graphics string up to its NULL, which
        inc r0L                 ; also ends this string: leave r0 one before
        bne @gs                 ; the NULL for PutString's increment
        inc r0H
@gs:    jsr GraphicsString
        sec
        lda r0L
        sbc #2
        sta r0L
        bcs @gsEnd
        dec r0H
@gsEnd: rts

StringWidthOv:
        lda currentMode
        sta swMode
        lda #0
        sta r2L
        sta r2H
        sta swIndex
@loop:  ldy swIndex
        lda (r0),y
        beq @done
        inc swIndex
        cmp #32
        bcc @code
        ldx swMode
        jsr GetRealSize
        tya
        clc
        adc r2L
        sta r2L
        bcc @loop
        inc r2H
        bne @loop
@code:  ldx #6                  ; style codes as PutChar
@style: cmp styleCode,x
        beq @set
        dex
        bpl @style
        cmp #PLAINTEXT
        bne @pos
        lda #SET_PLAINTEXT
        sta swMode
        jmp @loop
@set:   lda swMode
        and styleAnd,x
        ora styleOr,x
        sta swMode
        jmp @loop
@pos:   ldx #2                  ; skip the parameters of position codes
        cmp #GOTOX
        beq @skip
        dex
        cmp #GOTOY
        beq @skip
        ldx #3
        cmp #GOTOXY
        bne @loop
@skip:  txa
        clc
        adc swIndex
        sta swIndex
        jmp @loop
@done:  rts

styleCode:
        .byte ULINEON, ULINEOFF, REVON, REVOFF, BOLDON, ITALICON, OUTLINEON
styleAnd:
        .byte $FF, <~SET_UNDERLINE, $FF, <~SET_REVERSE, $FF, $FF, $FF
styleOr:
        .byte SET_UNDERLINE, 0, SET_REVERSE, 0, SET_BOLD, SET_ITALIC, SET_OUTLINE

; DeleteChar (GeoUltra, for GetString): A = the character before r11 in
; currentMode; moves r11 back by its width and clears its cell.
DeleteCharOv:
        ldx currentMode
        jsr GetRealSize
        sty lastWidth

; BACKSPACE: move r11 back by the last character's width and clear that
; cell (in the font's height, per dispBufferOn and the window).
EraseLastOv:
        lda r11L
        sec
        sbc lastWidth
        sta r11L
        bcs @x
        dec r11H
@x:     lda r11L
        pha
        lda r11H
        pha
        lda currentMode
        pha
        lda #SET_PLAINTEXT      ; an empty plain cell of lastWidth columns
        sta currentMode
        sta glyphWidth
        lda lastWidth
        sta cellWidth
        lda #0                  ; (the pixel path: FastSetup not run)
        sta fastOn
        jsr ClipCols            ; (its own margins, not the last character's)
        jsr DrawCell
        pla
        sta currentMode
        pla
        sta r11H
        pla
        sta r11L
        rts
        .endscope
        .segment "CODE"

; --- Italic and outline (issue #52) -------------------------------------------

        .segment "OVL165"
        .scope Mod165

        jmp StyledOv            ; entry 0 (text.s Styled)

; As GEOS 2.0 draws them (measured with the conformance harness in VICE,
; tests/conformance/text.py; clean-room, no code looked at):
; - outline: the cell 2 columns wider and 2 rows higher (its top 2 rows
;   above the plain cell's, GetRealSize); in it the glyph (bold applied
;   first) one column right and one row down, widened by one pixel all
;   round, without the glyph's own pixels;
; - italic: row r of a cell of H rows moved (H - 1 - r) / 2 pixels to the
;   right, the cell's bytes with it (the last two rows stay);
; - underline and reverse after that, over the cell (DrawRow).
; Each row is built (SB_LEN bytes, bit 7 of the first the cell's first
; column) and drawn by DrawRow as a plain glyph of cellWidth columns,
; r11 moved by the row's slant. Only core routines are called. Values
; kept across DrawRow: r1L, r8, r10L (PutChar may destroy them) and the
; scratch at $9F70; Build's and GRow's own: r5-r7 (DrawRow sets those
; afresh).

SB_LEN          = 9             ; a row's bytes: 72 columns at most
sMode           = r1L           ; currentMode as called
sBase           = r8L           ; baselineOffset as called
sOut            = r8H           ; 2 for outline, else 0
sHeight         = r10L          ; the cell's rows
sK              = r5L           ; Build: the font row read
sEnd            = r5H           ; Build: the row after the last one
sOutB           = r7L           ; GRow: the byte and bit written
sOutM           = r7H
sW              = $9F70         ; the glyph's columns in the font
sG              = $9F71         ; (2) the glyph's bit offset
sX              = $9F73         ; (2) r11 as called
glyphBuf        = $9F80         ; a font row, bold applied ($9F7F: 0)
dilBuf          = glyphBuf + SB_LEN     ; outline: the widened rows
rowBuf          = dilBuf + SB_LEN       ; outline: the row drawn
        .assert rowBuf + SB_LEN <= $A000, error, "Mod165: the scratch"

; StyledOv: A = the character, drawn at r11/r1H in currentMode (italic
; or outline, with any other styles). Destroys A, X, Y, r1L, r2-r10, r12,
; r13 (as PutChar).
StyledOv:
        pha
        jsr GetCharWidth
        sta sW
        pla
        sec
        sbc #32
        asl
        tay
        lda (curIndexTable),y
        sta sG
        iny
        lda (curIndexTable),y
        sta sG+1
        lda r11L
        sta sX
        lda r11H
        sta sX+1
        lda baselineOffset
        sta sBase
        lda currentMode
        sta sMode
        ldx #0
        and #SET_OUTLINE
        beq :+
        ldx #2
:       stx sOut
        txa
        clc
        adc curHeight
        sta sHeight
        txa                     ; the cell sOut rows higher (also DrawRow's
        clc                     ; underline row: baselineOffset + 1)
        adc sBase
        sta baselineOffset
        lda sW                  ; cellWidth = w (+ 1 bold) (+ 2 outline)
        clc
        adc sOut
        tax
        lda sMode
        and #SET_BOLD
        beq :+
        inx
:       stx cellWidth
        stx glyphWidth          ; (DrawRow: every column from the row)
        lda sMode               ; DrawRow: underline and reverse only
        and #SET_UNDERLINE | SET_REVERSE
        sta currentMode
        lda r1H                 ; top above the screen: nothing (DrawCell)
        cmp baselineOffset
        bcc @done
        lda #0
        sta rowNo
@row:   lda rowNo
        cmp sHeight
        bcs @done
        sec                     ; r10H = the screen line
        lda r1H
        sbc baselineOffset
        clc
        adc rowNo
        sta r10H
        cmp windowTop
        bcc @next
        lda windowBottom
        cmp r10H
        bcc @next
        lda r10H
        cmp #SC_PIX_HEIGHT
        bcs @next
        jsr Build               ; (r4: the row)
        lda sMode
        and #SET_ITALIC
        beq :+
        lda sHeight             ; r11 += (H - 1 - row) / 2
        clc
        sbc rowNo
        lsr a
        clc
        adc sX
        sta r11L
        lda sX+1
        adc #0
        sta r11H
:       jsr ClipCols
        lda #0
        sta r9L
        sta r9H
        jsr DrawRow
        lda sX
        sta r11L
        lda sX+1
        sta r11H
@next:  inc rowNo
        jmp @row
@done:  lda sMode
        sta currentMode
        lda sBase
        sta baselineOffset
        rts

; Build: r4 = cell row rowNo: the font row (glyphBuf); outline (rowBuf):
; rows rowNo - 2 to rowNo widened (g | g >> 1 | g >> 2) without row
; rowNo - 1 moved one column (g >> 1).
Build:  lda #<glyphBuf
        sta r4L
        lda #>glyphBuf
        sta r4H
        lda sOut
        bne @outline
        lda rowNo
        jmp GRow
@outline:
        lda #<rowBuf
        sta r4L
        ldx #SB_LEN - 1
        lda #0
@clr:   sta dilBuf,x
        sta rowBuf,x
        dex
        bpl @clr
        ldx rowNo
        inx
        stx sEnd
        dex
        dex
        dex
        stx sK                  ; (above the font: $FE, $FF, skipped)
@k:     lda sK
        cmp curHeight
        bcs @skip
        jsr GRow
        jsr OrShr
        ldx sK                  ; row rowNo - 1, moved: the glyph itself
        inx
        cpx rowNo
        bne @dil
        ldx #SB_LEN - 1
@own:   lda glyphBuf,x
        sta rowBuf,x
        dex
        bpl @own
@dil:   jsr OrShr
        jsr OrShr
@skip:  inc sK
        lda sK
        cmp sEnd
        bne @k
        ldx #SB_LEN - 1         ; the widened rows without the glyph
@out:   lda rowBuf,x
        eor #$FF
        and dilBuf,x
        sta rowBuf,x
        dex
        bpl @out
        rts

; OrShr: dilBuf |= glyphBuf, then glyphBuf >>= 1 (a column to the right).
OrShr:  ldx #SB_LEN - 1
@o:     lda glyphBuf,x
        ora dilBuf,x
        sta dilBuf,x
        dex
        bpl @o
        inx
        ldy #SB_LEN
        clc
@s:     ror glyphBuf,x
        inx
        dey
        bne @s
        rts

; GRow: glyphBuf = font row A of the glyph (sW columns from bit sG of
; cardDataPntr + A * curSetWidth), bold: g | g >> 1. Keeps r4.
GRow:   tax
        lda cardDataPntr
        sta r2L
        lda cardDataPntr+1
        sta r2H
@mul:   dex
        bmi @at
        lda r2L
        clc
        adc curSetWidth
        sta r2L
        lda r2H
        adc curSetWidth+1
        sta r2H
        jmp @mul
@at:    lda sG+1                ; r2 += sG / 8
        sta r3H
        lda sG
        lsr r3H
        ror a
        lsr r3H
        ror a
        lsr r3H
        ror a
        clc
        adc r2L
        sta r2L
        lda r3H
        adc r2H
        sta r2H
        lda sG
        and #7
        tax
        lda bitMask,x
        sta r3L
        ldx #SB_LEN             ; (and the byte before it: bold's left)
        lda #0
@clr:   sta glyphBuf - 1,x
        dex
        bpl @clr
        sta sOutB
        lda #$80
        sta sOutM
        ldx sW                  ; (scratch past rowBuf: a glyph to 255
                                ; columns writes at most to $9FA0)
        beq @bold
@col:   ldy #0
        lda (r2),y
        and r3L
        beq @zero
        ldy sOutB
        lda glyphBuf,y
        ora sOutM
        sta glyphBuf,y
@zero:  lsr r3L
        bcc :+
        ror r3L
        inc r2L
        bne :+
        inc r2H
:       lsr sOutM
        bcc :+
        ror sOutM
        inc sOutB               ; (past SB_LEN, a glyph over 72 columns:
:       dex                     ; into the scratch after it, cut there)
        bne @col
@bold:  lda sMode
        and #SET_BOLD
        beq @end
        ldx #SB_LEN - 1         ; from the right: each byte | itself >> 1,
@b:     lda glyphBuf - 1,x      ; the last bit of the byte before it (not
        lsr a                   ; yet changed; before the first: 0) in
        lda glyphBuf,x          ; front
        ror a
        ora glyphBuf,x
        sta glyphBuf,x
        dex
        bpl @b
@end:   rts

        .endscope

.if MACHINE = 128
        .segment "CODE"
        .include "scanline.inc"
.endif
