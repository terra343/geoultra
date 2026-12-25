; The C128's drawing entries in RAM block 0 (segment B0CODE): each GEOS
; routine goes to graphics.s in 40 columns and to src/vdc/ in 80
; (graphMode); and the text's cells for 80 columns. Empty for the C64.
; docs/design/C128.md, "The kernal's gates"; the interface of src/vdc/:
; src/inc/vdc.inc.
;
; The configurations here: the kernal's in block 0 (RAM_ALL, 8 KB common
; RAM at the top) sees the program, block 1's kernal below $E000 with its
; fonts and patterns, and this code. src/vdc/ needs I/O, and its part under
; $D000 16 KB of common RAM: ToVdc switches, all code here stays visible.

        .include "geos.inc"

.if MACHINE = 128
        .include "vdc.inc"
        .import CallInput, CallSync
        .import glyphWidth, cellWidth, rowNo, clipLo, clipEnd   ; (text.s)
        .import VdcNormalizeX
        .import VdcBitRows, VdcInit, VdcShow, VdcPointer
        .export vdcParPattern, VdcAppCall13, VdcAppCall14, ToVdc
        .export B0_DrawCell80, B0_DrawRow80, B0_Sprites80, B0_InitVdc, B0_ShowVdc

RAM_B0_8K       = %01001010     ; mmuRam: 8 KB common RAM at the top
RAM_B0_16K      = %01001011     ; 16 KB

        .segment "VDCDATA"

vdcParPattern:  .res 8          ; the current pattern (VdcRectangle's)
goA:            .res 1          ; ToVdc
goY:            .res 1

        .segment "B0CODE"

; ToVdc: `jsr ToVdc`, `.addr routine` with the caller's status on the stack
; below: the routine of src/vdc/ in the place of this jsr's routine, with
; I/O and 16 KB of common RAM meanwhile. All registers and flags go through,
; both ways. Also from an interrupt (the prompt's PosSprite): interrupts off
; around goA, goY and @to; the one after plp comes only behind the jsr.
ToVdc:  sei
        sta goA
        sty goY
        pla
        sta @from+1
        pla
        sta @from+2
        ldy #2
@from:  lda $FFFF,y
        sta @to,y               ; (@to + 1 and + 2)
        dey
        bne @from
        lda #RAM_IO
        sta CPU_PORT
        lda #RAM_B0_16K
        sta mmuRam
        ldy goY
        lda goA
        plp
@to:    jsr $FFFF
        php
        sei
        sta goA
        lda #RAM_B0_8K
        sta mmuRam
        lda #RAM_ALL
        sta CPU_PORT
        lda goA
        plp
        rts

; Norm34, Norm3, Norm4: the special bits (DOUBLE_W, ADD1_W) out of the x
; words r3, r4 in 40 columns (src/vdc/ does it itself in 80); NormCards:
; DOUBLE_B out of a bitmap's x and width (r1L, r2L). A, X, Y kept.
        .segment "KCODE"        ; (in block 1, seen from here; no room in block 0)
Norm34: jsr Norm3
Norm4:  stx goY
        ldx #r4
        bne Norm                ; (always)
Norm3:  stx goY
        ldx #r3
Norm:   sta goA
        jsr VdcNormalizeX
        lda goA
        ldx goY
        rts
NormCards:
        asl r1L
        lsr r1L
        asl r2L
        lsr r2L
        rts

; Rect40: G_Rectangle, r3 and r4 left as they came (GEOS 128).
Rect40: lda r3H
        pha
        lda r4H
        pha
        jsr Norm34
        jsr G_Rectangle
        pla
        sta r4H
        pla
        sta r3H
        rts
        .segment "B0CODE"

; The GEOS routines: G_name (graphics.s) or Vdcname; NORM: what 40 columns
; need first.
.macro  DRAWS name, norm
        .local @vdc
        .import .ident(.concat("G_", .string(name))), .ident(.concat("Vdc", .string(name)))
        .export .ident(.concat("B0_", .string(name)))
.ident(.concat("B0_", .string(name))):
        php
        bit graphMode
        bmi @vdc
    .ifnblank norm
        jsr norm
    .endif
        plp
        jmp .ident(.concat("G_", .string(name)))
@vdc:   jsr ToVdc
        .addr .ident(.concat("Vdc", .string(name)))
.endmacro
        DRAWS GetScanLine
        DRAWS HorizontalLine, Norm34
        DRAWS VerticalLine, Norm4
        DRAWS FrameRectangle, Norm34
        DRAWS InvertLine, Norm34
        DRAWS RecoverLine, Norm34
        DRAWS InvertRectangle, Norm34
        DRAWS RecoverRectangle, Norm34
        DRAWS ImprintRectangle, Norm34
        DRAWS BitmapUp, NormCards
        DRAWS BitmapClip, NormCards
        DRAWS BitOtherClip, NormCards
        DRAWS DrawPoint, Norm3
        DRAWS TestPoint, Norm3
        DRAWS DrawLine, Norm34

; Rectangle: the pattern is copied first: src/vdc/ does not see it.
        .import G_Rectangle, VdcRectangle
        .export B0_Rectangle
B0_Rectangle:
        bit graphMode
        bmi @vdc
        jmp Rect40
@vdc:   ldy #7
@copy:  lda (curPattern),y
        sta vdcParPattern,y
        dey
        bpl @copy
        php
        jsr ToVdc
        .addr VdcRectangle

; VdcAppCall13, VdcAppCall14 (src/vdc/bitmap.s, for BitOtherClip): the
; program's routine (r13), (r14) with the program's view of the memory,
; through CALLOUT in graphics.s. Destroys what that routine destroys.
VdcAppCall13:
        jsr Block0
        jsr CallInput
        jmp BackToVdc
VdcAppCall14:
        jsr Block0
        jsr CallSync
BackToVdc:
        pha
        lda #RAM_IO
        sta CPU_PORT
        lda #RAM_B0_16K
        sta mmuRam
        pla
        rts
Block0: pha
        lda #RAM_B0_8K
        sta mmuRam
        lda #RAM_ALL
        sta CPU_PORT
        pla
        rts

; B0_Sprites80 (MainLoop): the soft pointer and sprites; A not 0: another
; pointer first (VP_..., hw128.inc). Destroys A, X, Y.
B0_Sprites80:
        php
        jsr ToVdc
        .addr VdcPointer

; B0_InitVdc (cold start): the VDC set up, its picture off. Destroys A, X,
; Y, r5.
B0_InitVdc:
        php
        jsr ToVdc
        .addr VdcInit

; B0_ShowVdc: the 80-column picture on or off, by graphMode. Destroys A, X.
B0_ShowVdc:
        php
        jsr ToVdc
        .addr VdcShow

; --- Text in 80 columns -------------------------------------------------------------
;
; A character's cell is built here, its rows one after the other in cellBuf,
; the first column in the bit it has in the font (bitShift), so that it is
; shifted once, by VdcBitRows; with bold, underline and
; reverse in it, and drawn by VdcBitRows in one call (large ones in parts).

CELL_BUF        = 48            ; (a row of the widest)
CELL_BYTES      = 33            ; a row's bytes at most (cellWidth 255)
fontPtr         = r12           ; the font's row
                                ; (from CellSetup on: the glyph's byte)
QUICK_BYTES     = 3             ; Quick: a glyph of so many bytes a row at most

        .assert SET_BOLD = $40, error, "BuildRow: bit currentMode"

        .segment "VDCDATA"

cellBuf:        .res CELL_BUF
glyphMask:      .res CELL_BYTES ; the glyph's columns in a row
rowBytes:       .res 1
bitShift:       .res 1          ; the glyph's first bit in its first byte
bufUsed:        .res 1          ; bytes in cellBuf
bufRows:        .res 1          ; rows
bufLine:        .res 1          ; the first one's line on the screen
rowsLeft:       .res 1
invert:         .res 1          ; this row: $FF or 0

        .segment "B0CODE"

; B0_DrawCell80 (text.s DrawCell): the cell of glyphWidth columns of the glyph
; at bit r9 of the font, cellWidth columns wide, at r11/r1H, clipped
; (clipLo, clipEnd, the window). Destroys A, X, Y, r2-r10, r12, r13, rowNo.
B0_DrawCell80:
        lda r1H                 ; top above the screen: nothing (as in 40
        sec                     ; columns)
        sbc baselineOffset
        bcs @top
        rts
@top:   sta r10H
        lda cardDataPntr
        sta fontPtr
        lda cardDataPntr+1
        sta fontPtr+1
        lda curHeight
        ldx #0
        beq Rows                ; (always)

; B0_DrawRow80 (text.s DrawRow): one row of it: r4 = the font's row, r10H =
; the line, rowNo = the row's number (the underline's).
B0_DrawRow80:
        lda r4L
        sta fontPtr
        lda r4H
        sta fontPtr+1
        lda #1
        ldx rowNo
Rows:   sta rowsLeft
        stx rowNo
        jsr CellSetup
        bcc :+
        rts
:       lda currentMode         ; a plain glyph, its rows all in the window:
        and #<~(SET_SUPERSCRIPT | SET_SUBSCRIPT | 1)    ; copied as it is
        bne @slow
        lda glyphWidth          ; (an empty cell: not the font's bits;
        beq @slow               ; DeleteChar)
        lda rowBytes
        cmp #QUICK_BYTES + 1
        bcs @slow
        ldy rowsLeft
        cpy #CELL_BUF / QUICK_BYTES + 1
        bcs @slow
        lda r10H
        cmp windowTop
        bcc @slow
        sta bufLine
        adc rowsLeft            ; (C set: the line behind the last, + 1)
        bcs @slow
        sbc #1                  ; (C clear: - 2)
        cmp windowBottom
        beq :+
        bcs @slow
:       sty bufRows
        ldx #0
@quick: ldy #0
:       lda (fontPtr),y
        sta cellBuf,x
        inx
        iny
        cpy rowBytes
        bne :-
        jsr NextRow
        dec rowsLeft
        bne @quick
        beq Flush               ; (always)
@slow:  jsr GlyphMask
@row:   lda rowsLeft
        beq @flush
        lda r10H
        cmp windowTop
        bcc @next
        cmp #SC_PIX_HEIGHT
        bcs @flush
        ldx windowBottom
        cpx r10H
        bcc @flush
        lda bufUsed             ; no room for another row: drawn
        clc
        adc rowBytes
        cmp #CELL_BUF + 1
        bcc :+
        jsr Flush
:       jsr BuildRow
@next:  jsr NextRow
        inc rowNo
        inc r10H
        dec rowsLeft
        bne @row
@flush: lda bufRows
        bne Flush
@end:   rts

; NextRow: fontPtr to the font's next row. Destroys A.
NextRow:
        lda fontPtr
        clc
        adc curSetWidth
        sta fontPtr
        lda fontPtr+1
        adc curSetWidth+1
        sta fontPtr+1
        rts

; Flush: cellBuf's rows on the screen, the buffer empty. bufRows is not 0.
; Destroys A, X, Y, r2, r5-r8.
Flush:  lda clipLo              ; the first column drawn: its byte and bit
        clc
        adc bitShift
        ror a
        lsr a
        lsr a
        clc
        adc #<cellBuf
        sta r2L
        lda #0
        adc #>cellBuf
        sta r2H
        jsr @draw
        lda #0
        sta bufUsed
        sta bufRows
        rts
@draw:  ldx bufLine
        ldy bufRows
        lda clipLo
        clc
        adc bitShift
        and #7
        php
        jsr ToVdc
        .addr VdcBitRows

; CellSetup: r3, r4 = the first and last pixel drawn, r9 = rowBytes,
; fontPtr on the glyph's byte in the row, bitShift, rowBytes; the buffer
; empty. Output: carry set: nothing to draw. Destroys A, X, Y.
CellSetup:
        ldx clipEnd             ; the last column drawn: the cell's, or the
        cpx cellWidth           ; margin's
        bcc :+
        ldx cellWidth
:       dex
        cpx #$FF
        beq @out
        cpx clipLo
        bcs @some
@out:   sec
        rts
@some:
        lda r11L
        clc
        adc clipLo
        sta r3L
        lda r11H
        adc #0
        sta r3H
        txa
        clc
        adc r11L
        sta r4L
        lda r11H
        adc #0
        sta r4H
        lda r3H                 ; on the screen: 0 to 639
        bmi @out
        cmp #>VDC_WIDTH
        bcc @left
        bne @out
        lda r3L
        cmp #<VDC_WIDTH
        bcs @out
@left:  lda r4H
        cmp #>VDC_WIDTH
        bcc @in
        bne @cut
        lda r4L
        cmp #<VDC_WIDTH
        bcc @in
@cut:   lda #<(VDC_WIDTH - 1)
        sta r4L
        lda #>(VDC_WIDTH - 1)
        sta r4H
@in:    lda r9L
        and #7
        sta bitShift
        lda r9H                 ; the glyph's first byte: r9 / 8
        lsr a
        ror r9L
        lsr a
        ror r9L
        lsr a
        ror r9L
        tax
        lda r9L
        clc
        adc fontPtr
        sta fontPtr
        txa
        adc fontPtr+1
        sta fontPtr+1
        ldx cellWidth           ; (cellWidth - 1 + bitShift) / 8 + 1: the sum
        dex                     ; has nine bits
        txa
        clc
        adc bitShift
        ror a
        lsr a
        lsr a
        clc
        adc #1
        sta rowBytes
        sta r9L
        lda #0
        sta r9H
        sta bufUsed
        sta bufRows
        clc
        rts

; GlyphMask: glyphMask for BuildRow. Destroys A, X, Y.
GlyphMask:
        ldx #0                  ; glyphWidth ones from bit bitShift on:
        lda glyphWidth          ; those from the left, less the first
        clc
        adc bitShift
        tay
        bcc @mask
        lda #$FF                ; (256 and more: one byte done)
        sta glyphMask
        inx
        tya
        sbc #8                  ; (C set)
        tay
@mask:  cpy #8
        bcc @part
        lda #$FF
        sta glyphMask,x
        tya
        sbc #8
        tay
        inx
        cpx #CELL_BYTES
        bcc @mask
@part:  lda maskBits,y
@rest:  cpx #CELL_BYTES
        bcs @done
        sta glyphMask,x
        lda #0
        inx
        bne @rest               ; (always)
@done:  ldy bitShift
        lda maskBits,y
        eor #$FF
        and glyphMask
        sta glyphMask
        rts
maskBits:
        .byte $00, $80, $C0, $E0, $F0, $F8, $FC, $FE

; BuildRow: row rowNo of the cell, from fontPtr, behind the others in
; cellBuf. Destroys A, X, Y, r5, r7.
BuildRow:
        lda bufRows
        bne :+
        lda r10H
        sta bufLine
:       inc bufRows
        lda currentMode         ; reverse, and the underline's row, which is
        and #SET_REVERSE        ; inverted (text.s DrawRow)
        beq :+
        lda #$FF
:       sta invert
        lda currentMode
        and #SET_UNDERLINE
        beq @from
        ldx baselineOffset
        inx
        cpx rowNo
        bne @from
        lda invert
        eor #$FF
        sta invert
@from:  ldy #0
        sty r7L                 ; (bold: the last bit of the byte before)
        ldx bufUsed
@byte:  lda (fontPtr),y
        and glyphMask,y
        bit currentMode
        bvc @store
        sta r5L                 ; bold: each column also one to the right
        lsr r7L
        ror a
        rol r7L                 ; (its last bit, for the next byte)
        ora r5L
@store: eor invert
        sta cellBuf,x
        inx
        iny
        cpy rowBytes
        bcc @byte
        stx bufUsed
        rts
.endif
