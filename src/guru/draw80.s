; GUru: the PETSCII screen on the C128's 80-column screen (docs/design/GURU.md "80 columns"):
; draw.s's counterpart for the VDC. A board's 40 columns stand there in letters twice as wide,
; 80 columns (the switch in the menu) in the machine's own of 8 x 8. A row is drawn a dot line at
; a time, all of its changed cells in one run: the VDC counts its address itself. Own code.

        .include "geos.inc"
        .include "guru.inc"

        .import PetRow, cols, lower
        .import font, shownX, shownY
        .importzp cp, kp
        .import RomToSrc, Pc, PcOwn, PcMarks
        .export ansi, Pet80, Pc80, Init80, Row80, MoveUp80, Turn80, Bar80, Border80

VDC_ADDR        = $D600
VDC_DATA        = $D601
VDCR_ADDR_HI    = 18            ; and 19: where to
VDCR_CONTROL    = 24
VDC_COPY        = $80           ; there: the count copies, else it fills
VDCR_COLORS     = 26
VDCR_COUNT      = 30            ; starts it
VDCR_DATA       = 31            ; a byte there, and one on
VDCR_FROM_HI    = 32            ; and 33: where from
scr80colors     = $88BD         ; GEOS: register 26 as it is to be
vdcClrMode      = $88BE
VDC_CLR2        = 2             ; 640 x 200, 8 x 8 cells; stays 0 with 16 KB of VDC RAM
MMU_NO_IO       = 1
SetColorMode    = $C2F5         ; GEOS 128's jump table
TempHideMouse   = $C2D7
CELLS80         = 80
CARDS80         = $4000
ROW80           = 8 * CELLS80   ; bytes in a row of cells
CHUNK           = ROW80 / 4     ; the VDC copies at a time
BAR80           = $0E           ; the menus: black on light grey
SRC             = $6000         ; the background screen: the characters as the ROM has them

        .segment "ZEROPAGE" : zeropage

to:     .res 2                  ; in the VDC's memory
sp:     .res 2                  ; Init80
dots:   .res 1

        .segment "BSS"

ansi:           .res 1          ; not 0: the PC's characters and colours (ansi.s)
first:          .res 1          ; the cells to draw
until:          .res 1
rowN:           .res 1
line:           .res 1
flags:          .res 1
config:         .res 1
control:        .res 1
from:           .res 2
n:              .res 1

        .segment "RODATA"

Row80Lo:
        .repeat ROWS + 1, I
        .byte <(ROW80 * I)
        .endrepeat
Row80Hi:
        .repeat ROWS + 1, I
        .byte >(ROW80 * I)
        .endrepeat
Card80Lo:
        .repeat ROWS + 1, I
        .byte <(CARDS80 + CELLS80 * I)
        .endrepeat
Card80Hi:
        .repeat ROWS + 1, I
        .byte >(CARDS80 + CELLS80 * I)
        .endrepeat
; Four dots, each twice.
Twice:  .byte $00, $03, $0C, $0F, $30, $33, $3C, $3F, $C0, $C3, $CC, $CF, $F0, $F3, $FC, $FF
; The C64's colours as the VDC's nearest (RGBI), as ink on black.
; ANSI's sixteen as the VDC's: they are the same ones.
PcInks: .byte $00, $80, $40, $C0, $20, $A0, $60, $E0, $10, $90, $50, $D0, $30, $B0, $70, $F0
Inks:   .byte $00, $F0, $80, $70, $A0, $40, $20, $D0, $C0, $C0, $90, $10, $E0, $50, $30, $E0

        .segment "CODE"

; Init80: the colours on, and the characters at SRC turned into `font`: the first dot lines of
; all 256 (128 of each set), then all the second ones.
Init80: lda #0
        sta ansi
        lda #VDC_CLR2
        jsr SetColorMode
Turned: LoadW sp, SRC
        LoadW @to + 1, font
        lda #0
        sta line
@line:  lda line
        sta sp
        lda #>SRC
        sta sp + 1
        ldx #0
@ch:    ldy #0
        lda (sp),y
@to:    sta font,x
        lda sp
        clc
        adc #8
        sta sp
        bcc :+
        inc sp + 1
:       inx
        bne @ch
        inc @to + 2
        inc line
        lda line
        cmp #8
        bcc @line
        rts

; Pet80, Pc80: draw.s's FontPet and FontPc here; most of the PC's letters (mkcp437.py) are from the
; machine's ROM, too.
Pet80:  jsr RomToSrc
        jmp Turned
Pc80:   jsr RomToSrc            ; (its second set: SRC + $400)
        LoadW @out + 1, SRC + $800
        ldx #0
@ch:    stx line
        lda Pc,x
        ldy #0
        sty sp + 1
        asl                     ; * 8
        php                     ; (C: from the ROM)
        asl
        rol sp + 1
        asl
        rol sp + 1
        sta sp
        plp
        bcs @rom
        lda sp                  ; (C is clear)
        adc #<PcOwn
        sta sp
        lda sp + 1
        adc #>PcOwn
        bne @copy
@rom:   lda sp + 1
        clc
        adc #>(SRC + $400)
@copy:  sta sp + 1
@byte:  lda (sp),y
@out:   sta SRC + $800
        inc @out + 1
        bne :+
        inc @out + 2
:       iny
        cpy #8
        bcc @byte
        ldx line
        inx
        bne @ch
        jsr Marks
        ldy #0                  ; to SRC, 2 KB
@page:
        .repeat 8, I
        lda SRC + $800 + $100 * I,y
        sta SRC + $100 * I,y
        .endrepeat
        iny
        bne @page
        jmp Turned

        .segment "PCFONT"

; Marks: the accents on the letters from $80 on, at SRC + $800. A small letter's two upper rows are free; a
; capital goes down for its one row and loses its third.
Marks:  ldx #MARKED - 1
@one:   lda PcMarks,x
        beq @next
        ldy #0
        sty sp + 1
        pha
        txa
        asl
        asl
        asl
        rol sp + 1
        sta sp                  ; (SRC's low byte is 0)
        lda sp + 1
        adc #>(SRC + $C00)      ; (C is clear)
        sta sp + 1
        pla
        cmp #CEDILLA
        beq @below
        stx line
        asl                     ; (C: a capital)
        tax
        ldy #0
        bcs @capital
        lda Tops - 2,x
        sta (sp),y
        iny
        lda Tops - 1,x
        sta (sp),y
        jmp @back
@capital:
        ldy #1                  ; its third row is written over: rows 1, 0 to 2, 1
        lda (sp),y
        iny
        sta (sp),y
        ldy #0
        lda (sp),y
        iny
        sta (sp),y
        dey
        lda Tops - 2,x
        sta (sp),y
@back:  ldx line
        bpl @next               ; (always)
@below: ldy #7
        lda #$18
        sta (sp),y
@next:  dex
        bpl @one
        rts
CEDILLA         = 7
MARKED          = 38            ; (mkcp437.py MARKS)
Tops:           .byte $0C, $18, $30, $18, $18, $66, $66, $00, $18, $24, $3B, $6E ; as numbered there

        .segment "CODE"

; Row80: the cells A to Y of row X, dots and colours. Destroys cp, kp.
Row80:  sta first
        sty until
        stx rowN
        jsr TempHideMouse
        ldx rowN
        jsr PetRow
        ldx rowN
        lda Row80Lo,x
        sta to
        lda Row80Hi,x
        sta to + 1
        jsr AddCell
        LoadW @plain + 1, font
        LoadW @turned + 1, font
        LoadW @pcFont + 1, font
        lda #8
        sta line
@line:  jsr VdcOn
        jsr SetTo
        ldy first
        lda ansi
        bne @pc
@cell:  lda (cp),y
        bmi @rev
        ora lower               ; (exactly $80 for the small letters)
        tax
@plain: lda font,x
        jmp @put
@rev:   and #$7F
        ora lower
        tax
@turned:
        lda font,x
        eor #$FF
@put:   bit cols                ; (80: bit 6)
        bvs @one
        sta dots
        lsr
        lsr
        lsr
        lsr
        tax
        lda Twice,x
:       bit VDC_ADDR
        bpl :-
        sta VDC_DATA
        lda dots
        and #$0F
        tax
        lda Twice,x
@one:
:       bit VDC_ADDR
        bpl :-
        sta VDC_DATA
        iny
        cpy until
        bcc @cell
        beq @cell
        bne @done               ; (always)
@pc:    lda (cp),y              ; a PC's: one of 256
        tax
@pcFont:
        lda font,x
:       bit VDC_ADDR
        bpl :-
        sta VDC_DATA
        iny
        cpy until
        bcc @pc
        beq @pc
@done:  jsr VdcOff
        inc @plain + 2
        inc @turned + 2
        inc @pcFont + 2
        lda #CELLS80
        jsr AddTo
        dec line
        beq :+
        jmp @line
:       lda vdcClrMode
        beq @r
        ldx rowN
        lda Card80Lo,x
        sta to
        lda Card80Hi,x
        sta to + 1
        jsr AddCell
        jsr VdcOn
        jsr SetTo
        ldy first
        lda ansi
        bne @pcCard
@card:  lda (kp),y
        tax
        lda Inks,x
        bit cols
        bvs @once
:       bit VDC_ADDR
        bpl :-
        sta VDC_DATA
@once:
:       bit VDC_ADDR
        bpl :-
        sta VDC_DATA
        iny
        cpy until
        bcc @card
        beq @card
        jmp VdcOff
@pcCard:
        lda (kp),y              ; ink and paper
        and #$0F
        tax
        lda PcInks,x
        lsr
        lsr
        lsr
        lsr
        sta dots
        lda (kp),y
        lsr
        lsr
        lsr
        lsr
        tax
        lda PcInks,x
        ora dots
:       bit VDC_ADDR
        bpl :-
        sta VDC_DATA
        iny
        cpy until
        bcc @pcCard
        beq @pcCard
        jmp VdcOff
@r:     rts
        .assert (80 & $40) <> 0 && (40 & $40) = 0, error, "draw80.s: bit cols"

; AddCell: `to` = its cell `first`. AddTo: A more.
AddCell:
        lda first
        bit cols
        bvs AddTo
        asl
AddTo:  clc
        adc to
        sta to
        bcc :+
        inc to + 1
:       rts

; MoveUp80: the picture X rows up: the dots, then the colours; by the VDC, a piece at a time
; (always from further down than it goes to: the pieces may lie over each other).
MoveUp80:
        stx rowN
        jsr TempHideMouse
        ldx rowN
        lda Row80Lo,x
        sta from
        lda Row80Hi,x
        sta from + 1
        lda #0
        sta to
        sta to + 1
        lda #ROWS
        sec
        sbc rowN
        asl
        asl
        ldx #CHUNK
        jsr Copy
        lda vdcClrMode
        beq CopyR
        ldx rowN
        lda Card80Lo,x
        sta from
        lda Card80Hi,x
        sta from + 1
        LoadW to, CARDS80
        lda #ROWS
        sec
        sbc rowN
        ldx #CELLS80
; Copy: A times X bytes from `from` to `to`.
Copy:   sta n
        stx line
@piece: jsr VdcOn
        ldx #VDCR_CONTROL
        jsr At
        lda VDC_DATA
        sta control
        ora #VDC_COPY
        sta VDC_DATA
        jsr Where
        ldx #VDCR_FROM_HI
        lda from + 1
        jsr Put
        inx
        lda from
        jsr Put
        ldx #VDCR_COUNT
        lda line
        jsr Put
        ldx #VDCR_CONTROL       ; (waits until it is done)
        lda control
        jsr Put
        jsr VdcOff
        lda line
        jsr AddTo
        lda line
        clc
        adc from
        sta from
        bcc :+
        inc from + 1
:       dec n
        bne @piece
CopyR:  rts

; Turn80: the cursor's cell (shownX, shownY) the other way round, as it stands on the screen.
Turn80: jsr TempHideMouse
        ldx shownY
        lda Row80Lo,x
        sta to
        lda Row80Hi,x
        sta to + 1
        lda shownX
        sta first
        jsr AddCell
        lda #8
        sta line
@line:  jsr VdcOn
        jsr @byte
        bit cols
        bvs :+
        inc to                  ; (even before: never over a page's end)
        jsr @byte
        dec to
:       jsr VdcOff
        lda #CELLS80
        jsr AddTo
        dec line
        bne @line
        rts
@byte:  jsr SetTo
        lda VDC_DATA
        eor #$FF
        pha
        jsr SetTo
        pla
        sta VDC_DATA
        rts

; Bar80: the menus' colours in the cells r0H to A (of 40) of the rows X to Y.
Bar80:  sec
        sbc r0H
        sta n                   ; (one less than there are)
        inc n
        asl n
        sty until
        stx rowN
        lda vdcClrMode
        beq CopyR
        jsr TempHideMouse
@row:   ldx rowN
        lda Card80Lo,x
        sta to
        lda Card80Hi,x
        sta to + 1
        lda r0H
        asl
        jsr AddTo
        jsr VdcOn
        jsr SetTo
        ldy n
        lda #BAR80
@cell:
:       bit VDC_ADDR
        bpl :-
        sta VDC_DATA
        dey
        bne @cell
        jsr VdcOff
        inc rowN
        lda until
        cmp rowN
        bcs @row
        rts

; Border80: the border in the C64's colour A.
Border80:
        tax
        lda Inks,x
        lsr
        lsr
        lsr
        lsr
        sta dots
        lda scr80colors
        and #$F0
        ora dots
        pha
        jsr VdcOn
        ldx #VDCR_COLORS
        pla
        jsr Put
; VdcOff: the interrupts and the memory as before VdcOn (the VDC has one register pointer,
; which the interrupt uses too). Keep Y; Off keeps X too.
VdcOff: lda config
        sta MMU_CONFIG
        lda flags
        pha
        plp
        rts
VdcOn:  php
        pla
        sei
        sta flags
        lda MMU_CONFIG
        sta config
        and #<~MMU_NO_IO
        sta MMU_CONFIG
        rts

; Where: the VDC's address = `to`. SetTo: and its data register chosen, ready.
Where:  ldx #VDCR_ADDR_HI
        lda to + 1
        jsr Put
        inx
        lda to
Put:    jsr At
        sta VDC_DATA
        rts
SetTo:  jsr Where
        ldx #VDCR_DATA
At:     stx VDC_ADDR
:       bit VDC_ADDR
        bpl :-
        rts
