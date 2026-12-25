; GU PostScript: fonts (tools/gwps.py Fonts and Font). Each font ID (a
; family and a size) the document uses gets a slot: its 96 widths
; (FONTW), height and baseline, and the name of its file (FONTNAMES),
; found as geoWrite finds fonts: FindFTypes over the FONT files (on
; GeoUltra also drive E's GU fonts and the installed ones), the ID in
; each file's header at $80, the size's record. Slot 0 is GeoUltra's
; system font: for IDs 0 and 128 (BSW, BSW128) and for any font not
; found (as gwps draws it). The glyphs' bits come from a font image in
; FONTBUF (LoadImage), only while the prolog is written. Own code.

        .include "psw.inc"

        .export FontInit, FindFont, SlotAX, UseSlot, LoadImage, Width, Height, Base
        .export GlyphSetup, GlyphBits, imageW, fHeight, fBase, curSlot
        .import PutHex, Wide, FileEngine

FindFTypes      = $C23B
FindFile        = $C20B
GetFHdrInfo     = $C229
dirEntryBuf     = $8400
FONT            = 8             ; GEOS file type
r6L = $0E
r6H = $0F
r9L = $14
r9H = $15
LIST_MAX        = 15            ; font files FindFTypes lists

        .segment "ZEROPAGE"

wp:     .res 2                  ; the slot in use's widths
lp:     .res 2                  ; a name in the font list

        .segment "CODE"

; FontInit: slot 0 = the system font (its widths, height, baseline);
; no other slots yet. Destroys A, X, Y.
FontInit:
        jsr NarrowFont
        lda curHeight
        sta slotH
        lda baselineOffset
        sta slotB
        lda #$FF                ; (an ID no font has)
        sta slotFid
        sta slotFidH
        lda curIndexTable
        sta op
        lda curIndexTable + 1
        sta op + 1
        php                     ; (the system font lies under the I/O area)
        sei
        jsr RamOn
        ldx #0                  ; widths: offset[c + 1] - offset[c]
        ldy #0
:       iny
        iny
        lda (op),y
        dey
        dey
        sec
        sbc (op),y
        sta FONTW,x
        iny
        iny
        inx
        cpx #96
        bcc :-
        jsr RamOff
        plp
        jsr WideFont
        lda #1
        sta nSlot
        lda #$FF
        sta loaded              ; (no image in FONTBUF)
        lda #0
        jmp UseSlot

; FindFont: a slot for the font ID A/X (lo/hi) unless it has one: its
; file looked for (FindFTypes, the header's ID = the ID's family), its
; size's record read into FONTBUF for the widths, height and baseline.
; Not found (or no slot left): nothing, SlotOf then gives the system
; font. No record file may be open. Destroys all.
FindFont:
        sta fid
        stx fid + 1
        jsr SlotOf
        cmp #0
        bne @end                ; (it has one)
        jsr System
        bcs @end                ; (the system font's IDs)
        lda nSlot
        cmp #FONT_SLOTS
        bcs @end
        jsr Family              ; fam = fid >> 6
        jsr Look                ; its file's name in name
        bcs @end
        jsr Read                ; its size's record into FONTBUF
        bcs @end
        ldx nSlot               ; the slot: ID, metrics, name
        lda fid
        sta slotFid,x
        lda fid + 1
        sta slotFidH,x
        lda FONTBUF + 3
        sta slotH,x
        lda FONTBUF
        sta slotB,x
        txa
        jsr Widths
        ldx nSlot
        jsr NamePtr
        ldy #16
:       lda name,y
        sta (op),y
        dey
        bpl :-
        lda nSlot
        sta loaded
        inc nSlot
@end:   rts

; System: C set when fid is the system font's (family 0 or 128).
System: lda fid + 1
        and #$DF
        bne @no
        lda fid
        and #$C0
        bne @no
        sec
        rts
@no:    clc
        rts

; Family: fam = fid >> 6.
Family: lda fid
        sta fam
        lda fid + 1
        sta fam + 1
        ldy #6
:       lsr fam + 1
        ror fam
        dey
        bne :-
        rts

; Look: name = the FONT file whose header holds fam (at $80), among the
; FONT files FindFTypes lists. C set: none.
Look:   lda #0                  ; the list, cleared
        tay
:       sta FONTLIST,y
        sta FONTLIST + $100,y
        iny
        bne :-
        lda #<FONTLIST
        sta r6L
        lda #>FONTLIST
        sta r6H
        lda #FONT
        sta r7L
        lda #LIST_MAX
        sta r7H
        lda #0
        sta r10L
        sta r10H
        jsr FindFTypes
        txa
        bne @none
        lda #<FONTLIST
        sta lp
        lda #>FONTLIST
        sta lp + 1
        lda #LIST_MAX
        sta left
@each:  ldy #0
        lda (lp),y
        beq @none
        lda lp
        sta r6L
        lda lp + 1
        sta r6H
        jsr FindFile
        txa
        bne @next
        lda #<dirEntryBuf
        sta r9L
        lda #>dirEntryBuf
        sta r9H
        jsr GetFHdrInfo
        txa
        bne @next
        lda fileHeader + $80
        cmp fam
        bne @next
        lda fileHeader + $81
        cmp fam + 1
        bne @next
        ldy #16                 ; found: its name
:       lda (lp),y
        sta name,y
        dey
        bpl :-
        lda #0
        sta name + 16
        clc
        rts
@next:  lda lp
        clc
        adc #17
        sta lp
        bcc :+
        inc lp + 1
:       dec left
        bne @each
@none:  sec
        rts

; Read: record (fid & 63, the size) of the font file `name` into
; FONTBUF. C set: not there.
Read:   lda #<name
        sta r0L
        lda #>name
        sta r0H
        jsr OpenRecordFile
        txa
        bne @no
        lda fid
        and #63
        jsr PointRecord
        txa
        bne @close
        lda #<FONTBUF
        sta r7L
        lda #>FONTBUF
        sta r7H
        lda #<FONT_MAX
        sta r2L
        lda #>FONT_MAX
        sta r2H
        jsr ReadRecord
        txa
        bne @close
        lda r7L                 ; (empty: r7 unchanged)
        cmp #<FONTBUF
        bne :+
        lda r7H
        cmp #>FONTBUF
        beq @close
:       jsr CloseRecordFile
        clc
        rts
@close: jsr CloseRecordFile
@no:    sec
        rts

; Widths: slot A's 96 widths from the image in FONTBUF (its index table:
; offset[c + 1] - offset[c]; a width is under 256).
Widths: jsr WPtr                ; gp = the slot's widths
        lda FONTBUF + 4         ; op = the index table
        clc
        adc #<FONTBUF
        sta op
        lda FONTBUF + 5
        adc #>FONTBUF
        sta op + 1
        ldx #0                  ; X = the character - 32
@w:     txa
        asl a
        tay
        iny
        iny
        lda (op),y
        dey
        dey
        sec
        sbc (op),y
        pha
        txa
        tay
        pla
        sta (gp),y
        inx
        cpx #96
        bcc @w
        rts

; SlotAX: A = the slot of the font ID A/X (lo/hi). SlotOf: of fid (0:
; the system font, or not found). Keep X, Y.
SlotAX: sta fid
        stx fid + 1
SlotOf: stx keep
        ldx nSlot
@find:  dex
        beq @sys
        lda slotFid,x
        cmp fid
        bne @find
        lda slotFidH,x
        cmp fid + 1
        bne @find
        txa
        ldx keep
        rts
@sys:   lda #0
        ldx keep
        rts

; UseSlot: slot A in use: its widths (wp), height and baseline. Keeps X,
; Y.
UseSlot:
        stx keep
        sty keepY
        sta curSlot
        tax
        lda slotH,x
        sta fHeight
        lda slotB,x
        sta fBase
        txa
        jsr WPtr
        lda gp
        sta wp
        lda gp + 1
        sta wp + 1
        ldx keep
        ldy keepY
        rts

; WPtr: gp = slot A's widths (FONTW + A * 96). Keeps X.
WPtr:   sta tmp
        lda #0
        sta tmp + 1
        ldy #5                  ; A * 32
:       asl tmp
        rol tmp + 1
        dey
        bne :-
        lda tmp                 ; * 3
        asl a
        sta gp
        lda tmp + 1
        rol a
        sta gp + 1
        lda gp
        clc
        adc tmp
        sta gp
        lda gp + 1
        adc tmp + 1
        sta gp + 1
        lda gp
        clc
        adc #<FONTW
        sta gp
        lda gp + 1
        adc #>FONTW
        sta gp + 1
        rts

; NamePtr: op = slot X's file name (FONTNAMES + X * 17). Keeps X.
NamePtr:
        lda #<FONTNAMES
        sta op
        lda #>FONTNAMES
        sta op + 1
        txa
        beq @end
        tay
@add:   lda op
        clc
        adc #17
        sta op
        bcc :+
        inc op + 1
:       dey
        bne @add
@end:   rts

; LoadImage: slot A's font image in FONTBUF (slot 0: the system font,
; copied from under the I/O area; others: their file's record), unless
; it is there already. No record file may be open. Destroys A, X, Y.
LoadImage:
        cmp loaded
        beq @end
        sta loaded
        cmp #0
        beq System0
        tax
        jsr NamePtr
        ldy #16
:       lda (op),y
        sta name,y
        dey
        bpl :-
        ldx loaded
        lda slotFid,x
        sta fid
        jsr Read
@end:   rts

; System0: the system font as a font record in FONTBUF: header, index
; table (SYS_INDEX: 98 words, characters 32-128 with the C= sign at 128 as
; in GEOS 2.0's font, and the end; tools/mkfont.py), bits (height rows of
; set width bytes).
SYS_INDEX       = 2 * 98

System0:
        jsr NarrowFont
        lda baselineOffset
        sta FONTBUF
        lda curSetWidth
        sta FONTBUF + 1
        lda curSetWidth + 1
        sta FONTBUF + 2
        lda curHeight
        sta FONTBUF + 3
        lda #8
        sta FONTBUF + 4
        lda #0
        sta FONTBUF + 5
        sta FONTBUF + 7
        lda #8 + SYS_INDEX
        sta FONTBUF + 6
        php
        sei
        jsr RamOn
        lda curIndexTable
        sta op
        lda curIndexTable + 1
        sta op + 1
        ldy #SYS_INDEX - 1
:       lda (op),y
        sta FONTBUF + 8,y
        dey
        cpy #$FF
        bne :-
        lda cardDataPntr
        sta op
        lda cardDataPntr + 1
        sta op + 1
        lda #<(FONTBUF + 8 + SYS_INDEX)
        sta gp
        lda #>(FONTBUF + 8 + SYS_INDEX)
        sta gp + 1
        ldx curHeight
@row:   ldy #0
:       lda (op),y
        sta (gp),y
        iny
        cpy curSetWidth         ; (the system font's rows are under 256)
        bne :-
        lda op
        clc
        adc curSetWidth
        sta op
        bcc :+
        inc op + 1
:       lda gp
        clc
        adc curSetWidth
        sta gp
        bcc :+
        inc gp + 1
:       dex
        bne @row
        jsr RamOff
        plp
        jmp WideFont

; RamOn: the RAM under the I/O area to be seen (the system font is there), with
; interrupts off; RamOff: as it was. The C128 does it by its MMU, not by the
; port (until 2026-12-26 its PostScript had the I/O registers' bytes for the
; system font's letters). Destroy A.
RamOn:  bit C128_FLAG
        bmi :+
        lda CPU_PORT
        sta port
        lda #$30
        sta CPU_PORT
        rts
:       lda MMU_CR
        sta port
        lda #MMU_RAM
        sta MMU_CR
        rts
RamOff: lda port
        bit C128_FLAG
        bmi :+
        sta CPU_PORT
        rts
:       sta MMU_CR
        rts

; WideFont: the screen's own system font again. NarrowFont: the 40 columns'
; system font in its place and in use: GeoUltra128 has a wider one for 80
; columns (as GEOS 128), but a document is laid out and printed with the
; narrow one, on either screen. Nothing may be drawn between the two.
; Destroy A, X, Y, r0.
WideFont:
        jsr Wide
        bpl Nothing
        lda #$80
        bne ScrFont             ; (always)
NarrowFont:
        jsr Wide
        bmi :+
        jmp UseSystemFont       ; (there is only this one)
:       lda #0
ScrFont:
        php                     ; (the interrupt draws the pointer by graphMode)
        sei
        sta graphMode
        lda r2L
        pha
        lda #KEYS_FONT
        sta r2L
        lda #FE_KEYS
        jsr FileEngine
        pla
        sta r2L
        lda #$80
        sta graphMode
        plp
Nothing:
        rts

; Width: A = the width of character A (32-127) in the slot in use, style
; X (GetRealSize: bold +1, outline +2). Keeps X, Y.
Width:  sty keepY
        sec
        sbc #32
        tay
        lda (wp),y
        ldy keepY
        pha
        txa
        and #BOLD
        beq :+
        pla
        clc
        adc #1
        pha
:       txa
        and #OUTLINE
        beq :+
        pla
        clc
        adc #2
        pha
:       pla
        rts

; Height, Base: A = the slot's height and baseline offset in style X
; (outline 2 more). Keep X, Y.
Height: lda fHeight
        jmp Plus2
Base:   lda fBase
Plus2:  pha
        txa
        and #OUTLINE
        beq :+
        pla
        clc
        adc #2
        rts
:       pla
        rts

; GlyphSetup: character A's cell in style X (CELL_STYLES; a space without
; reverse) in the image in FONTBUF (the slot in use loaded), as gwps's
; Font.cell and the kernal's text.s draw it: imageW = the columns of its
; rows, cellW = the cell's (its advance), cellB = the baseline's row,
; cellH = its rows (outline: 2 more of each). GlyphBits then writes the
; rows as hex, each padded to whole bytes. Destroy A, X, Y, op.
GlyphSetup:
        sta code
        cmp #' '
        bne :+
        txa
        and #CELL_STYLES & ~REVERSE
        tax
:       stx style
        lda code
        jsr Width
        sta cellW
        sta imageW
        jsr Base
        sta cellB
        jsr Height
        sta cellH
        lda code
        ldx #0
        jsr Width               ; the font's own width (no style)
        sta glyphW0
        lda style               ; italic: the top row's slant more
        and #ITALIC
        beq :+
        lda #0
        jsr Slant
        clc
        adc cellW
        sta imageW
:       lda FONTBUF + 4         ; the index table
        clc
        adc #<FONTBUF
        sta op
        lda FONTBUF + 5
        adc #>FONTBUF
        sta op + 1
        lda code                ; the glyph's first bit: offset[code - 32]
        sec
        sbc #32
        asl a
        tay
        lda (op),y
        sta first
        iny
        lda (op),y
        sta first + 1
        rts

; Slant: A = the columns row A of an italic cell is moved to the right,
; (cellH - 1 - A) / 2.
Slant:  clc
        sbc cellH               ; (A - cellH - 1)
        eor #$FF                ; (cellH - A)
        sec
        sbc #1
        lsr a
        rts

GlyphBits:
        lda #0
        sta row
@row:   lda #0
        sta col
        sta acc
        sta bits
        lda style               ; the row's first column in the cell: 0,
        and #ITALIC             ; italic: 0 less its slant
        beq :+
        lda row
        jsr Slant
        eor #$FF
        clc
        adc #1
:       sta cellX
@col:   lda #0
        ldx cellX
        cpx cellW               ; (outside the cell, below 0 too: blank)
        bcs @put
        jsr Pixel
        sta pix
        lda style               ; the row under the baseline inverted
        and #UNDERLINE
        beq :+
        clc
        lda cellB
        adc #1
        cmp row
        bne :+
        jsr Invert
:       lda style
        and #REVERSE
        beq :+
        jsr Invert
:       lda pix
@put:   jsr Shift
        inc cellX
        inc col
        lda col
        cmp imageW
        bcc @col
@fill:  lda bits                ; to a whole byte
        beq :+
        lda #0
        jsr Shift
        jmp @fill
:       inc row
        lda row
        cmp cellH
        bcc @row
        rts

Invert: lda pix
        eor #1
        sta pix
        rts

; Pixel: A = 0 or 1, the cell's pixel at column cellX of row `row` before
; underline and reverse. Outline: the glyph a column right and a row down,
; widened by a pixel all round, without the glyph itself.
Pixel:  ldx cellX
        ldy row
        lda style
        and #OUTLINE
        beq Glyph
        dex
        dey
        jsr Glyph               ; the glyph itself: blank
        eor #1
        beq @end
        ldy row                 ; any of the 3 x 3 up and left of it?
@y:     ldx cellX
@x:     jsr Glyph
        bne @end
        dex
        txa
        clc
        adc #3
        cmp cellX               ; (three columns)
        bne @x
        dey
        tya
        clc
        adc #3
        cmp row
        bne @y
        lda #0
@end:   rts

; Glyph: A = 0 or 1 (Z set on 0), the font's bit at column X of row Y, or
; the one before it when bold; 0 outside the glyph. Keeps X, Y.
Glyph:  jsr FontBit
        bne @end
        lda style
        and #BOLD
        beq @end
        dex
        jsr FontBit
        inx                     ; (Z from A again)
        cmp #0
@end:   rts

; Shift: A (0 or 1) into the byte being made; a full byte written as hex.
Shift:  lsr a
        rol acc
        inc bits
        lda bits
        cmp #8
        bne :+
        lda acc
        jsr PutHex
        lda #0
        sta bits
        sta acc
:       rts

; FontBit: A = 0 or 1 (Z set on 0), the font's bit at column X of the
; glyph (from `first`) in row Y; 0 outside it. Keeps X, Y.
FontBit:
        cpx glyphW0
        bcs @none
        cpy fHeight
        bcs @none
        stx keep
        sty keepY
        txa
        adc first               ; (C clear)
        sta pos
        lda first + 1
        adc #0
        lsr a                   ; the byte in the row: pos / 8, and the
        sta pos + 1             ; font's bits
        lda pos
        and #7
        tax
        lda pos
        ror a
        lsr pos + 1
        ror a
        lsr pos + 1
        ror a
        clc
        adc FONTBUF + 6
        sta gp
        lda pos + 1
        adc FONTBUF + 7
        clc
        adc #>FONTBUF
        sta gp + 1
        .assert <FONTBUF = 0, error, "font.s: FONTBUF at a page"
@row:   dey                     ; and Y rows of the set width
        bmi @at
        lda gp
        clc
        adc FONTBUF + 1
        sta gp
        lda gp + 1
        adc FONTBUF + 2
        sta gp + 1
        bne @row
@at:    iny                     ; (0)
        lda (gp),y
        and Mask,x
        beq :+
        lda #1
:       ldx keep
        ldy keepY
        cmp #0
        rts
@none:  lda #0
        rts

Mask:   .byte $80, $40, $20, $10, $08, $04, $02, $01

        .segment "BSS"

port:   .res 1                  ; RamOn: what it was

nSlot:  .res 1
curSlot: .res 1
loaded: .res 1                  ; the slot whose image is in FONTBUF
slotFid: .res FONT_SLOTS
slotFidH: .res FONT_SLOTS
slotH:  .res FONT_SLOTS
slotB:  .res FONT_SLOTS
fid:    .res 2
fam:    .res 2
name:   .res 17
left:   .res 1
fHeight: .res 1
fBase:  .res 1
keep:   .res 1
keepY:  .res 1
code:   .res 1
style:  .res 1
glyphW0: .res 1
imageW: .res 1                  ; (four in a row: emit.s Type3)
cellW:  .res 1
cellB:  .res 1
cellH:  .res 1
cellX:  .res 1
first:  .res 2
row:    .res 1
col:    .res 1
pix:    .res 1
acc:    .res 1
bits:   .res 1
pos:    .res 2
