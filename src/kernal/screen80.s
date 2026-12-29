; The routines only GEOS 128 has (jumptab128.txt): the screen mode, soft
; sprites, colour cards, and the block moves between the two RAM blocks. In
; RAM block 0; gate128.s has a stub for each. Written from HG2G2022
; chapter 20, checked against GEOS 128 2.0 (tests/conformance128/). Empty
; for the C64.
;
; Most of it lies under $D000 (segment VDCLOCODE), seen with I/O and 16 KB of
; common RAM only: entered with ToVdc (draw80.s).

        .include "startpic.inc"
        .include "geos.inc"

.if MACHINE = 128
        .include "vdc.inc"
        .export scrRight, B0_SetNewMode, B0_StartScreen, B0_NormalizeX
        .import ToVdc, FarToB1, ScreenFont
        .import VdcNormalizeX, VdcInit, VdcShow, SetMode, VdcRamType, vdcBusy

        .segment "DATA"

scrRight:       .word 319       ; the screen's last pixel (machine.inc
                                ; SCR_RIGHT)

        .segment "B0CODE"

B0_NormalizeX = VdcNormalizeX

; The entries: `php` and ToVdc's call, which return to the stub's caller.
.macro  LOWER name, routine
        .import routine
        .export .ident(.concat("B0_", .string(name)))
.ident(.concat("B0_", .string(name))):
        php
        jsr ToVdc
        .addr routine
.endmacro
        LOWER TempHideMouse, VdcTempHideMouse
        LOWER HideOnlyMouse, VdcHideOnlyMouse
        LOWER SetMsePic, VdcSetMsePic
        LOWER DrawSprite, VdcDrawSprite
        LOWER PosSprite, VdcPosSprite

.macro  LOWERS name             ; (those of this file)
        .export .ident(.concat("B0_", .string(name)))
.ident(.concat("B0_", .string(name))):
        php
        jsr ToVdc
        .addr .ident(.concat("Lo", .string(name)))
.endmacro
        LOWERS Show             ; (task128.s)
        LOWERS Restore          ; (load.s)
        LOWERS SetColorMode
        LOWERS ColorCard
        LOWERS ColorRectangle
        LOWERS DoBOp
        LOWERS MoveBData
        LOWERS SwapBData
        LOWERS VerifyBData
        LOWERS AccessCache

; SetNewMode: the screen of graphMode: scrRight, rightMargin, the picture on
; (the other one off), the system font. Destroys A, X, Y, r0.
B0_SetNewMode:
        jsr ApplyMode
        jsr FarToB1
        .addr ScreenFont - 1

; B0_BlockTo: diskBlkBuf to r0, in this RAM block. Destroys A, Y.
        .export B0_BlockTo
B0_BlockTo:
        ldy #0
:       lda diskBlkBuf,y
        sta (r0),y
        iny
        bne :-
        rts

; B0_StartScreen (cold start): the VDC set up, graphMode from the display
; key, its picture on. A = StartState (startpic.inc): in 80 columns the start
; picture stays in the VDC's RAM. Destroys A, X, Y, r5.
B0_StartScreen:
        jsr StartVdc
ApplyMode:
        ldx #0
        bit graphMode
        bpl :+
        ldx #2
:       lda rights,x
        sta scrRight
        sta rightMargin
        lda rights+1,x
        sta scrRight+1
        sta rightMargin+1
        php
        jsr ToVdc
        .addr LoShow
StartVdc:
        php
        jsr ToVdc
        .addr LoStart
rights: .word 319, VDC_WIDTH - 1

        .segment "VDCLOCODE"

; LoStart: the VDC set up for PAL or NTSC, the display key read. Interrupts
; on or off. A = StartState. Destroys A, X, Y, r5.
LoStart:
        sta r5L
        and #PIC_KEEP
        beq @key
        lda r5L                 ; the screen as before the restart
        .assert PIC_KEEP80 << 4 = $80, error, "screen80.s: PIC_KEEP80"
        asl a
        asl a
        asl a
        asl a
        and #$80
        jmp @mode
@key:   lda #$80                ; a start is always in 80 columns, whatever the
                                ; display key says (#167); then twoscreens.s
@mode:  sta graphMode
        bpl @none               ; (40 columns: no picture to keep here)
        lda r5L
        and #PIC_ON | PIC_COLOUR | PIC_VDC
        sta r5L
        and #PIC_VDC
        bne @low
@none:  lda #0
        sta r5L
@low:   php                     ; (StartClear comes here with interrupts on:
        sei                     ; the frame's, from line 250, lasts past
:       bit vicCtrl1            ; NTSC's last line, 262: #152)
        bmi :-
@high:  bit vicCtrl1
        bpl @high
@line:  lda vicRaster           ; PAL has lines past 287
        cmp #$20
        bcs @pal
        bit vicCtrl1
        bmi @line
        lda #0
        beq @init               ; (always)
@pal:   lda #1
@init:  plp
        ora r5L                 ; (PIC_ON, PIC_COLOUR)
        sta startPic            ; (LoRestore)
        jmp VdcInit

; LoRestore (InitMachine: a program or the desktop starts): the VDC's registers
; as this kernal needs them, whatever a program left in them, and monochrome;
; then LoShow (24 and 26). GEOS 128 2.0 does the same at its warm start: a table
; of registers, then SetColorMode 0 (observed, all registers; and read in
; mist64/geos, kernal/hw/hw1b.s and kernal/c128/vdc_init.s, for the behaviour
; only). Not under the start picture, whose colours are on without vdcClrMode
; saying so. Destroys A, X, Y.
LoRestore:
        lda startPic
        bmi LoShow
        inc vdcBusy             ; (no VdcEnter: the pointer's drawing would go
        lda r5L                 ; to the wrong addresses before register 28)
        pha
        lda r5H
        pha
        jsr VdcRamType
        lda #VDC_MONO
        jsr SetMode
        pla
        sta r5H
        pla
        sta r5L
        dec vdcBusy
; LoShow: the picture of graphMode on, the other one off; 2 MHz in 80 columns
; (the VIC-II shows nothing then). Destroys A, X.
LoShow: ldx #1
        lda vicCtrl1
        and #<~($80 | VIC_ON)
        bit graphMode
        bmi :+
        dex
        ora #VIC_ON
:       sta vicCtrl1
        stx vicSpeed
        jmp VdcShow
VIC_ON          = $10           ; vicCtrl1: the picture on

        .segment "VDCLODATA"
startPic:       .byte 0         ; bit 7: the start picture is on (LoStart), until SetColorMode
        .segment "VDCLOCODE"

; --- Colour cards -------------------------------------------------------------------

        .import VdcSetColorMode, VdcColorCard, VdcColorRectangle

CARDS           = 40            ; the VIC-II's in a row
cardAt          = r5

; LoSetColorMode: A = the mode; 80 columns only.
LoSetColorMode:
        lsr startPic            ; (bit 7 off)
        bit graphMode
        bpl :+
        jmp VdcSetColorMode
:       sta vdcClrMode
        rts

; LoColorCard: r3 = x, r11L = y; carry set: A to the card, clear: A = the
; card. In 40 columns the VIC-II's colour matrix. Destroys A, X, Y, r5.
LoColorCard:
        bit graphMode
        bpl :+
        jmp VdcColorCard
:       pha
        php
        lda r11L
        jsr CardRow40
        jsr CardColumn
        plp
        pla
        bcs @set
        lda (cardAt),y
        rts
@set:   sta (cardAt),y
        rts

; CardRow40: cardAt = the colour matrix at line A. Destroys A, X.
CardRow40:
        lsr a
        lsr a
        lsr a
        tax
        lda #<COLOR_MATRIX
        sta cardAt
        lda #>COLOR_MATRIX
        sta cardAt+1
:       dex
        bmi :+
        jsr NextRow40
        jmp :-
:       rts
NextRow40:
        lda cardAt
        clc
        adc #CARDS
        sta cardAt
        bcc :+
        inc cardAt+1
:       rts

; CardOf: Y = the card of the word at X (r3: CardColumn). Destroys A, X.
CardColumn:
        ldx #r3
CardOf: lda 1,x
        lsr a
        lda 0,x
        ror a
        lsr a
        lsr a
        tay
        rts

; LoColorRectangle: A = colour, r2L/r2H = lines, r3/r4 = x. Destroys A, X, Y,
; r5.
LoColorRectangle:
        bit graphMode
        bpl :+
        jmp VdcColorRectangle
:       sta cardColor40
        lda r2H                 ; rows - 1
        lsr a
        lsr a
        lsr a
        sta cardRows
        lda r2L
        lsr a
        lsr a
        lsr a
        eor #$FF
        sec
        adc cardRows
        sta cardRows
        ldx #r4
        jsr CardOf
        sty cardLast40
        ldx #r3
        jsr CardOf
        sty cardFirst40
        lda r2L
        jsr CardRow40
@row:   ldy cardFirst40
        dey
        lda cardColor40
@card:  iny
        sta (cardAt),y
        cpy cardLast40
        bcc @card
        jsr NextRow40
        dec cardRows
        bpl @row
        rts

; --- Block moves between the RAM blocks -------------------------------------------

RAM_BLOCK0      = %00111110     ; mmuConfig: block 0 and I/O
BOP_MOVE        = 0             ; the mode in Y
BOP_BACK        = 1
BOP_SWAP        = 2
BOP_VERIFY      = 3

        .segment "VDCLODATA"
cardColor40:    .res 1          ; LoColorRectangle
cardFirst40:    .res 1
cardLast40:     .res 1
cardRows:       .res 1
bopPages:       .res 1          ; r2H's pages still to do
bopMode:        .res 1          ; DoBOp's Y
cacheA:         .res 1          ; AccessCache: what A gets besides
bopOther:       .res 1          ; OpVerify: the second side's byte
bopEnd:         .res 1          ; this page: Y to stop at

        .segment "VDCLOCODE"

blockConf:      .byte RAM_BLOCK0, RAM_IO

LoMoveBData:
        ldy #BOP_MOVE
        beq LoDoBOp             ; (always)
LoSwapBData:
        ldy #BOP_SWAP
        bne LoDoBOp             ; (always)
LoVerifyBData:
        ldy #BOP_VERIFY

; LoDoBOp: Y = the mode: 0: r2 bytes from r0 to r1; 1: from r1 to r0, but
; both in r3L's block, and r0, r1 come back exchanged (as GEOS 128 2.0
; does); 2: exchanged; 3: compared: X = A = 0 when equal, $FF. r3L, r3H =
; the block of r0 and r1: 0 = back, 1 = front. Destroys A, X, Y.
LoDoBOp:
        lda r3L
        and #1
        tax
        lda blockConf,x
        sta conf1+1
        cpy #BOP_BACK
        beq @conf2              ; (r3L's block for both)
        pha
        lda r3H
        and #1
        tax
        pla
        lda blockConf,x
@conf2: sta conf2+1
        sty bopMode
        cpy #BOP_BACK
        bne @op
        jsr SwapSides
        ldy #BOP_MOVE
@op:    lda opLo,y
        sta bopJump+1
        lda opHi,y
        sta bopJump+2
        lda r0H
        pha
        lda r1H
        pha
        lda r2H
        sta bopPages
        ldy #0
@page:  lda bopPages
        beq @rest
        sty bopEnd              ; (0: the whole page)
        jsr Bytes
        bne @end
        inc r0H
        inc r1H
        dec bopPages
        jmp @page
@rest:  ldx r2L
        beq @end
        stx bopEnd
        jsr Bytes
@end:   sta @result+1
        lda #RAM_IO
        sta mmuConfig
        pla
        sta r1H
        pla
        sta r0H
        lda bopMode             ; r0 and r1 come back as they were
        cmp #BOP_BACK
        bne @result
        jsr SwapSides
@result:
        lda #0
        tax
        rts

SwapSides:
        ldx r0L
        lda r1L
        sta r0L
        stx r1L
        ldx r0H
        lda r1H
        sta r0H
        stx r1H
        rts

; Bytes: from Y = 0 up to bopEnd: a byte of each side in A (the first's) and
; X (the second's), then the mode's routine. Output: A = 0, or $FF: a
; difference (Z). Leaves mmuConfig changed.
Bytes:
conf2:  lda #0
        sta mmuConfig
        lda (r1),y
        tax
conf1:  lda #0
        sta mmuConfig
        lda (r0),y
bopJump:
        jmp $FFFF
opLo:   .byte <OpMove, 0, <OpSwap, <OpVerify
opHi:   .byte >OpMove, 0, >OpSwap, >OpVerify
OpSwap: pha
        txa
        sta (r0),y              ; (conf1 is on)
        pla
OpMove: ldx conf2+1
        stx mmuConfig
        sta (r1),y
NextOne:
        iny
        cpy bopEnd
        bne Bytes
        lda #0
        tay
        rts
OpVerify:
        stx bopOther
        cmp bopOther
        beq NextOne
        lda #$FF
        rts

; --- The disk cache -------------------------------------------------------------------

CACHE           = $8000         ; in block 0: C128.md "The memory map", 3
CACHE_BLOCKS    = 21
CACHE_ERASE     = $FF

; LoAccessCache: r1H = block (0-20), r4 = the buffer, Y = the mode: 0: buffer
; to cache, 1: cache to buffer, 2: exchanged, 3: compared (Y = A = 0 when
; equal, $FF; X = 0), $FF: the first two bytes of all blocks 0. Destroys A, X, Y.
LoAccessCache:
        cpy #CACHE_ERASE
        beq @erase
        ldx #7                  ; r0-r3 come back unchanged
@save:  lda r0,x
        pha
        dex
        bpl @save
        lda #0
        sta r2L
        lda #1
        sta r2H
        lda r1H
        clc
        adc #>CACHE
        cpy #BOP_BACK
        beq @read
        sta r1H                 ; the buffer first, then the cache
        lda #<CACHE
        sta r1L
        lda r4L
        sta r0L
        lda r4H
        sta r0H
        lda #1
        sta r3L
        lda #0
        sta r3H
        beq @go                 ; (always)
@read:  sta r0H                 ; the cache first
        lda #<CACHE
        sta r0L
        lda r4L
        sta r1L
        lda r4H
        sta r1H
        lda #0
        sta r3L
        lda #1
        sta r3H
        ldy #BOP_MOVE
        lda #$7F                ; (A after a read, always, as GEOS 128)
        .byte $2C               ; bit abs: skips the next lda
@go:    lda #0
        sta cacheA
        jsr LoDoBOp
        ora cacheA
        tay
        ldx #0
@rest:  pla
        sta r0,x
        inx
        cpx #8
        bne @rest
        ldx #0
        tya
        rts
@erase: lda #RAM_BLOCK0
        sta mmuConfig
        ldy #CACHE_BLOCKS
        lda #>CACHE
        sta @a+2
        sta @b+2
        lda #0
@a:     sta CACHE
@b:     sta CACHE+1
        inc @a+2
        inc @b+2
        dey
        bne @a
        ldx #RAM_IO
        stx mmuConfig
        rts
        .assert <CACHE = 0, error, "CACHE: whole pages"
.endif
