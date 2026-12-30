; The colours under the taller file box in 80 columns (#135; in 40 columns:
; filebox.s StripColour, which calls this module 183 there). A program in one
; of the VDC's colour modes clears the colours under its dialog for the height
; it asked for; its own showed through in the rows we add. Here: the colour
; cells of the strip to the REU, and each of their rows given the colours of the
; row above the strip; at the box's end the program's own back. The VDC is
; read and written with interrupts off (the pointer's drawing uses it too), a
; row at a time. Empty for the C64. Own design and code.

        .include "geos.inc"

.if MACHINE = 128
        .include "vdc.inc"      ; (hw.inc too)
        .include "kcalls.inc"
        .include "filebox.inc"
        .import SysRAMOp

        .segment "OVL183"
        .scope Mod183

STRIP_BANK      = 1             ; REU bank 1 $E990-$EFFF (ARCHITECTURE.md)
STRIP_AT        = $E990
ROW_MAX         = 55            ; module 158's widest strip in 80 columns
ROWS_MAX        = 29            ; (mode 4 has 32: the last three stay)
        .assert STRIP_AT + ROW_MAX * ROWS_MAX <= $F000, error, "filebox80.s: the cells run into the folders"

        jmp Take                ; entry 0 (module 155, the strip saved)
        jmp Put                 ; entry 3 (module 155, the strip back)

; Take, Put: in a colour mode, the strip's cells kept and coloured as the row
; above, or put back. Destroy A, X, Y, r0-r3.
None:   rts
Take:   lda #$90
        .byte $2C               ; (bit abs: the next lda skipped)
Put:    lda #$91
        sta cOp
        ldx vdcClrMode
        beq None                ; (monochrome: no cells)
        cpx #VDC_MODES
        bcs None
        lda shift,x
        sta cShift
        lda last,x
        sta cLast
        jsr Block               ; (gRow0 to gStamp: lines, module 158's)
        ldy #$91
        jsr SysRAMOp
        lda gRow0               ; its last row of cells
        clc
        adc gRows
        sec
        sbc #1
        jsr ToCell
        cmp cLast
        bcs :+
        sta cLast
:       lda gRow0               ; the row above: the last line of the box
        sec                     ; the program asked for
        sbc #1
        jsr ToCell
        sta cRow
        lda gCards
        cmp #ROW_MAX + 1
        bcs @end
        lda #<STRIP_AT
        sta r1L
        lda #>STRIP_AT
        sta r1H
        lda #ROWS_MAX
        sta cLeft
@row:   lda cRow
        cmp cLast
        bcs @end                ; (all done)
        inc cRow
        dec cLeft
        bmi @end
        lda cOp
        lsr a
        bcs @put
        jsr ReadRow             ; take: the cells to the REU, in their
        jsr Reu                 ; place the colours of the row above (it
        dec cRow                ; has the box's by then)
        jsr ReadRow
        inc cRow
        bne @write              ; (always)
@put:   jsr Reu                 ; put: the program's cells
@write: jsr WriteRow
        clc
        lda r1L
        adc gCards
        sta r1L
        bcc @row
        inc r1H
        bne @row                ; (always)
@end:   rts

; ToCell: A = a line -> the row of cells it lies in. Destroys X.
ToCell: ldx cShift
@s:     lsr a
        dex
        bne @s
        rts

; Reu: the row's cells (kept) to or from the REU at r1 (cOp). Destroys A, X,
; Y, r0, r2, r3L.
Reu:    lda #<kept
        sta r0L
        lda #>kept
        sta r0H
        lda gCards
        sta r2L
        lda #0
        sta r2H
        lda #STRIP_BANK
        sta r3L
        ldy cOp
        jmp SysRAMOp

; ReadRow: the cells of row cRow to kept. WriteRow: kept to row cRow.
; Interrupts off meanwhile. Destroy A, X, Y.
ReadRow:
        jsr Addr
        lda CPU_PORT
        pha
        php
        jsr Seek
@b:     VdcWait
        lda vdcData
        sta kept,x
        inx
        cpx gCards
        bne @b
        beq Done                ; (always)
WriteRow:
        jsr Addr
        lda CPU_PORT
        pha
        php
        jsr Seek
@b:     lda kept,x
        VdcWait
        sta vdcData
        inx
        cpx gCards
        bne @b
Done:   plp
        pla
        sta CPU_PORT
        rts

; Addr: cLo/cHi = the VDC's address of row cRow (not 0) at the strip's first
; card. Destroys A, X.
Addr:   ldx vdcClrMode
        lda baseHi,x
        sta cHi
        lda baseLo,x
        clc
        adc gCard0              ; (under 80: C clear)
        ldx cRow
@row:   adc #80
        bcc :+
        inc cHi
        clc
:       dex
        bne @row
        sta cLo
        rts

; Seek: interrupts off, I/O in, the VDC's address = cLo/cHi, its data
; register chosen. Returns X = 0. Destroys A.
Seek:   sei
        lda #RAM_IO
        sta CPU_PORT
        ldx #VDCR_ADDR_HI
        stx vdcAddr
        VdcWait
        lda cHi
        sta vdcData
        inx
        stx vdcAddr
        VdcWait
        lda cLo
        sta vdcData
        lda #VDCR_DATA
        sta vdcAddr
        ldx #0
        rts

        .include "tallblk.inc"

; By colour mode (vdc.inc): the cells' height as a shift, the address
; of the first one in the VDC's memory, the last row of them.
shift:  .byte 0, 3, 3, 2, 1
baseHi: .byte 0, >ATTR_CLR1, >ATTR_CLR2, >ATTR_CLR2, >ATTR_CLR2
baseLo: .byte 0, <ATTR_CLR1, 0, 0, 0
last:   .byte 0, 21, 24, 49, 99
cOp:    .byte 0                 ; $90 take, $91 put
cShift: .byte 0
cLast:  .byte 0
cRow:   .byte 0
cLeft:  .byte 0
cLo:    .byte 0
cHi:    .byte 0
gRow0:  .byte 0                 ; (tallblk.inc's order)
gRows:  .byte 0
gCard0: .byte 0
gCards: .byte 0
gStamp: .byte 0                 ; (not used here: its place in the block, Block)
kept:   .res ROW_MAX, 0
        .endscope
.endif
