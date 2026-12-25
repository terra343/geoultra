; GeoUltra128, 80 columns: the soft pointer and the soft sprites 1-7 (the
; VDC has none). Interface: src/inc/vdc.inc. Written from HG2G2022, chapter
; 12 "Soft Sprites", and what GEOS 128 2.0 was seen to do.
;
; The sprites' data are where programs put them: pictures at SPRITE_PICS in
; block 1 (byte 63: bit 7: at most 9 pixels wide, bits 0-6: lines), enabled,
; doubled and y in the VIC-II's registers; x only through VdcPosSprite (it
; has 10 bits), and a new picture through VdcDrawSprite. The pointer: 16 x 8 (VdcSetMsePic) at mouseXPos, mouseYPos,
; when sprite 0 is enabled.
;
; Every object on the screen has the bytes it covers saved; it is taken away
; by putting them back, in the reverse order of drawing: 1 to 7, then the
; pointer. The buffers lie at GEOS 128's places in block 0, $133B-$1CEC,
; which is seen only with mmuConfig on block 0: Block0On.

        .include "geos.inc"
        .include "vdc.inc"

        .export VdcTempHideMouse, VdcHideOnlyMouse, VdcSetMsePic, VdcPosSprite, VdcDrawSprite
        .export VdcSprites, VdcPointer, VdcSpriteInit, sprShown
        .import VdcSeek, RowVdc, VdcNormalizeX, vdcBusy, spCol1, row, twice

OBJECTS         = 8
POINTER         = 0
PTR_LINES       = 8
PTR_BYTES       = 3             ; 16 pixels, shifted
PTR_SHIFTED     = PTR_LINES * PTR_BYTES
SPR_BYTES       = 7             ; 48 pixels, shifted
SPR_LINES       = 21
SPR_BUFFER      = SPR_BYTES * SPR_LINES * 2
SPR_NARROW      = $80           ; byte 63
VIC_LEFT        = 24            ; the VIC-II's position of the screen's
VIC_TOP         = 50            ; first pixel
SPRITE_SIZE     = 64

; Block 0 (HG2G2022, "GEOS 128 back RAM")
sprSave         = $133B         ; 7 buffers of 294 bytes
mouseSave       = $1B55         ; 24
softZeros       = $1B6D         ; 192: the pointer's mask, 8 times shifted
softOnes        = $1C2D         ; 192: its picture

RAM_BLOCK0      = %00111110     ; mmuConfig: block 0 and I/O

vicSprDoubleY   = $D017
vicSprDoubleX   = $D01D

.macro  Block0On
        lda #RAM_BLOCK0
        sta mmuConfig
.endmacro
.macro  Block1On
        lda #RAM_IO
        sta mmuConfig
.endmacro

        .segment "VDCLODATA"

sprShown:       .res 1          ; bit n: object n is on the screen
sprNew:         .res 1          ; not 0: a picture has changed
sprXLo:         .res OBJECTS    ; VdcPosSprite's x
sprXHi:         .res OBJECTS
curXLo:         .res OBJECTS    ; as drawn: x,
curXHi:         .res OBJECTS
curY:           .res OBJECTS    ; y (the pointer's; the sprites' as the VIC-II)
curDoubleX:     .res 1          ; and the VIC-II's bits
curDoubleY:     .res 1
objCol:         .res OBJECTS    ; what is saved: first byte in the line,
objRow:         .res OBJECTS    ; line,
objBytes:       .res OBJECTS    ; bytes a line (0: nothing),
objLines:       .res OBJECTS    ; lines
saveZp:         .res 2          ; what an interrupted program may be using
saveRow:        .res 1
saveCol:        .res 1
number:         .res 1          ; the object being drawn
lines:          .res 1          ; still to do
bytes:          .res 1
index:          .res 1
saveIndex:      .res 1
shift:          .res 1
wide:           .res 1          ; $80: doubled in x
tall:           .res 1          ; $80: doubled in y
again:          .res 1          ; $80: this line once more
nibbleY:        .res 1
putCount:       .res 1
picLine:        .res 3
picShifted:     .res SPR_BYTES
; The busy pointer: an hourglass (own drawing), as the arrow. The program's
; own picture (ptrPicture) stays for the time after it.
glass:  .dbyt $0000, $8001, $E007, $F81F, $F81F, $E007, $8001, $0000
        .dbyt $FFFF, $300C, $0E70, $03C0, $0240, $0990, $37EC, $FFFF
        .assert * - glass = 2 * 2 * PTR_LINES, error, "glass"
ptrPicture:     .res 2 * 2 * PTR_LINES  ; (right after glass: Shift's Y)

pictures        = glass         ; Shift's: + 0 the hourglass,
PTR_OWN         = ptrPicture - pictures ; + PTR_OWN the program's
        .assert PTR_OWN + 2 * 2 * PTR_LINES <= 256, error, "Shift: Y"

hotX:           .byte 0         ; of the picture in use (a program's: 0, 0)
hotY:           .byte 0
skip:           .res 1          ; DrawPointer: bytes left of the screen

        .segment "VDCLORODATA"

; The user's pointer, programs' ARROW: mask (0: cleared, white) and picture
; (1: set), two bytes a line, then the hot spot's x and y. At first the
; classic arrow, GeoUltra's own drawing, its point top left, with a white
; edge (as mkpointers.py's); another by VdcSetMsePic with r0 = 1.
; Written there, but in this segment: one for the machine, not a task's
; (task128.s saves VDCLODATA).
design: .dbyt $07FF, $01FF, $007F, $001F, $001F, $001F, $001F, $001F
        .dbyt $C000, $F000, $FC00, $FF00, $FFC0, $FF00, $CF00, $03C0
        .byte 0, 0
DESIGN_SIZE     = * - design
        .assert DESIGN_SIZE = 2 * 2 * PTR_LINES + 2, error, "design"


bufLo:  .byte <mouseSave
        .repeat OBJECTS - 1, i
        .byte <(sprSave + i * SPR_BUFFER)
        .endrepeat
bufHi:  .byte >mouseSave
        .repeat OBJECTS - 1, i
        .byte >(sprSave + i * SPR_BUFFER)
        .endrepeat
objBit: .byte $01, $02, $04, $08, $10, $20, $40, $80

        .segment "VDCLOCODE"

; VdcPointer: A = 0: as VdcSprites; VP_GLASS: the pointer an hourglass,
; VP_OWN: its own picture again; drawn at once. Destroys A, X, Y.
VdcPointer:
        cmp #0
        beq :+
        pha
        jsr VdcHideOnlyMouse
        ldy #0
        pla
        bpl @shift
        ldy #<PTR_OWN
@shift: jsr Shift
:       jmp VdcSprites

; VdcSpriteInit (VdcInit): nothing on the screen, the arrow as the pointer.
; Destroys A, X, Y, r0.
VdcSpriteInit:
        lda #0
        sta sprShown
        sta r0L
        sta r0H
        ldx #OBJECTS - 1
@x:     sta sprXLo,x
        sta sprXHi,x
        dex
        bpl @x
        jmp SetPicture

; VdcTempHideMouse: the pointer and all soft sprites off the screen until
; the next VdcSprites; in 40 columns nothing. Destroys A, X.
VdcTempHideMouse:
        lda sprShown
        beq @end
        bit graphMode
        bpl @end
        tya
        pha
        inc vdcBusy
        jsr SaveState
        jsr HideAll
        jsr RestoreState
        dec vdcBusy
        pla
        tay
@end:   rts

; VdcHideOnlyMouse: only the pointer. Destroys A, X, Y.
VdcHideOnlyMouse:
        bit graphMode
        bpl @end
        inc vdcBusy
        jsr SaveState
        jsr HidePointer
        jsr RestoreState
        dec vdcBusy
@end:   rts

; SaveState, RestoreState: r5, row and spCol1, which an interrupted or
; calling routine may have in use. Destroy A.
SaveState:
        lda r5L
        sta saveZp
        lda r5H
        sta saveZp+1
        lda row
        sta saveRow
        lda spCol1
        sta saveCol
        rts
RestoreState:
        lda saveZp
        sta r5L
        lda saveZp+1
        sta r5H
        lda saveRow
        sta row
        lda saveCol
        sta spCol1
        rts

HidePointer:
        lda sprShown
        lsr
        bcc HideEnd
        asl
        sta sprShown
        ldx #POINTER
        jmp Erase
HideAll:
        jsr HidePointer
        ldx #OBJECTS - 1
@object:
        lda sprShown
        and objBit,x
        beq @next
        stx number
        jsr Erase
        ldx number
@next:  dex
        bne @object
        stx sprShown            ; (0)
HideEnd:
        rts

; Erase: object X: the saved bytes back. Destroys A, X, Y, r5.
Erase:
        lda objBytes,x
        beq HideEnd
        sta bytes
        lda objLines,x
        sta lines
        lda bufLo,x
        sta eraseFrom + 1
        lda bufHi,x
        sta eraseFrom + 2
        jsr ObjAddr
        Block0On
eraseLine:
        ldy #0
        jsr VdcSeek
eraseFrom:
        lda $FFFF,y             ; (own code: the buffer)
        VdcWait
        sta vdcData
        iny
        cpy bytes
        bne eraseFrom
        tya
        clc
        adc eraseFrom + 1
        sta eraseFrom + 1
        bcc :+
        inc eraseFrom + 2
:       jsr NextLine
        bne eraseLine
        Block1On
        rts

; ObjAddr: r5 = the VDC's address of object X. Destroys A.
ObjAddr:
        lda objRow,x
        sta row
        lda objCol,x
        sta spCol1
        jmp RowVdc

; NextLine: r5 to the next line. Output: Z set when that was the last one.
; Destroys A.
NextLine:
        lda r5L
        clc
        adc #VDC_LINE
        sta r5L
        bcc :+
        inc r5H
:       dec lines
        rts

; VdcSprites: the pointer and the soft sprites as they have to be now, for
; MainLoop (or an interrupt; it does nothing while the VDC is in use).
; Destroys A, X, Y.
VdcSprites:
        bit graphMode
        bpl HideEnd
        lda vdcBusy
        bne HideEnd
        inc vdcBusy
        jsr SaveState
        jsr SpritesChanged
        bcc @pointer
        jsr HideAll
        lda #0
        sta sprNew
        lda vicSprDoubleX
        sta curDoubleX
        lda vicSprDoubleY
        sta curDoubleY
        ldx #1
@sprite:
        lda vicSprEnable
        and objBit,x
        beq @next
        ora sprShown
        sta sprShown
        stx number
        jsr DrawSoft
        ldx number
@next:  inx
        cpx #OBJECTS
        bne @sprite
@pointer:
        lda vicSprEnable
        lsr
        bcs @on
        jsr HidePointer
        jmp @done
@on:    php                     ; the position at one moment (the input
        sei                     ; driver changes it in the interrupt)
        lda mouseXPos
        ldx mouseXPos+1
        ldy mouseYPos
        plp
        sta index
        lda sprShown
        lsr
        bcc @draw
        lda index
        cmp curXLo
        bne @move
        cpx curXHi
        bne @move
        cpy curY
        beq @done
@move:  txa
        pha
        tya
        pha
        jsr HidePointer
        pla
        tay
        pla
        tax
@draw:  lda index
        sta curXLo
        stx curXHi
        sty curY
        inc sprShown            ; (bit 0 was 0)
        jsr DrawPointer
@done:  jsr RestoreState
        dec vdcBusy
        rts

; SpritesChanged: are sprites 1-7 on the screen other than they have to be?
; Output: carry set: yes. Destroys A, X, Y.
SpritesChanged:
        lda vicSprEnable
        eor sprShown
        and #<~1
        bne @yes
        lda sprShown
        and #<~1
        beq @no
        lda sprNew
        bne @yes
        lda vicSprDoubleX
        cmp curDoubleX
        bne @yes
        lda vicSprDoubleY
        cmp curDoubleY
        bne @yes
        ldx #OBJECTS - 1
@sprite:
        lda sprShown
        and objBit,x
        beq @next
        txa
        asl
        tay
        lda vicSpr0Y,y
        cmp curY,x
        bne @yes
        lda sprXLo,x
        cmp curXLo,x
        bne @yes
        lda sprXHi,x
        cmp curXHi,x
        bne @yes
@next:  dex
        bne @sprite
@no:    clc
        rts
@yes:   sec
        rts

; Place: object X of `bytes` x `lines` at curXLo/curXHi, line A: what of it
; is on the screen (objCol ... objLines, bytes, lines, r5; shift = x & 7).
; Output: carry set: nothing. Destroys A.
Place:
        sta objRow,x
        lda #0
        sta objBytes,x
        lda curXLo,x
        cmp #<VDC_WIDTH
        lda curXHi,x
        sbc #>VDC_WIDTH
        bcs @none
        lda curXLo,x
        and #7
        sta shift
        lda curXHi,x
        sta objCol,x
        lda curXLo,x
        lsr objCol,x
        ror
        lsr objCol,x
        ror
        lsr
        sta objCol,x
        lda #VDC_LINE           ; right of the screen
        sec
        sbc objCol,x
        cmp bytes
        bcs :+
        sta bytes
:       lda #VDC_HEIGHT         ; below it
        sec
        sbc objRow,x
        beq @none
        bcc @none
        cmp lines
        bcs :+
        sta lines
:       lda lines
        sta objLines,x
        lda bytes
        sta objBytes,x
        jsr ObjAddr
        clc
        rts
@none:  sec
        rts

; DrawPointer: at curXLo, curXHi, curY. Destroys A, X, Y, r5.
DrawPointer:
        lda #PTR_BYTES
        sta bytes
        lda #PTR_LINES
        sta lines
        ldx #POINTER
        stx saveIndex
        lda curXLo              ; x less the hot spot, for Place; put back
        pha                     ; after it (VdcSprites compares it)
        lda curXHi
        pha
        lda curXLo
        sec
        sbc hotX
        sta curXLo
        lda curXHi
        sbc #0
        sta curXHi
        lda #0
        sta skip
        bcs @onX                ; left of the screen: whole bytes left out,
@left:  inc skip                ; at most 2 (the hot spot is below 16)
        dec bytes
        lda curXLo
        clc
        adc #8
        sta curXLo
        bcc @left
        inc curXHi              ; (0; x is 0-7 now: the byte at the edge)
@onX:   ldy #0                  ; Y = the picture's first line shown
        lda curY
        sec
        sbc hotY
        bcs @onY
        eor #$FF                ; above the screen: lines left out
        adc #1
        tay
        eor #$FF                ; (lines - Y)
        sec
        adc #PTR_LINES
        sta lines
        lda #0
@onY:   jsr Place
        pla
        sta curXHi
        pla
        sta curXLo
        bcs @end
        sty index
        tya                     ; its shifted picture: shift * 24 + Y * 3
        asl
        adc index
        sta index
        lda shift
        asl
        adc shift
        asl
        asl
        asl
        adc index
        adc skip
        sta index
        Block0On
@line:  ldy #0
        jsr VdcSeek
        ldy saveIndex
        ldx bytes
@save:  VdcWait
        lda vdcData
        sta mouseSave,y
        iny
        dex
        bne @save
        ldy #0
        jsr VdcSeek
        ldy saveIndex
        ldx index
        lda bytes
        sta putCount
@put:   lda mouseSave,y
        and softZeros,x
        ora softOnes,x
        VdcWait
        sta vdcData
        iny
        inx
        dec putCount
        bne @put
        sty saveIndex
        lda index
        clc
        adc #PTR_BYTES
        sta index
        jsr NextLine
        bne @line
        Block1On
@end:   rts

; DrawSoft: sprite X (1-7) as the VIC-II's registers and sprX... have it.
; Destroys A, X, Y, r5.
DrawSoft:
        lda sprXLo,x
        sta curXLo,x
        lda sprXHi,x
        sta curXHi,x
        lda bufLo,x
        sta softSave + 1
        sta softOld + 1
        lda bufHi,x
        sta softSave + 2
        sta softOld + 2
        txa                     ; its picture
        lsr
        ror
        ror
        and #<~(SPRITE_SIZE - 1)
        sta softPic + 1
        txa
        lsr
        lsr
        clc
        adc #>SPRITE_PICS
        sta softPic + 2
        lda #0                  ; doubled?
        sta index
        sta again
        ldy #0
        lda curDoubleX
        and objBit,x
        beq :+
        ldy #$80
:       sty wide
        ldy #0
        lda curDoubleY
        and objBit,x
        beq :+
        ldy #$80
:       sty tall
        ldy #SPRITE_SIZE - 1    ; byte 63: the size
        jsr PictureByte
        pha
        and #<~SPR_NARROW
        beq @full
        cmp #SPR_LINES + 1
        bcc :+
@full:  lda #SPR_LINES
:       bit tall
        bpl :+
        asl
:       sta lines
        pla                     ; bytes a line, one more for the shift
        asl                     ; carry: at most 9 pixels
        lda #4
        bit wide
        bpl :+
        lda #7
:       bcc :+
        lsr                     ; 2, or
        adc #0                  ; 3 (18 pixels and 7) + 1
:       sta bytes
        txa
        asl
        tay
        lda vicSpr0Y,y
        sta curY,x
        sec
        sbc #VIC_TOP            ; (above the screen: 206-255)
        jsr Place
        bcs softEnd
softLine:
        bit again
        bmi @ready              ; the second of two same lines
        ldy index
        ldx #0
@pic:   jsr PictureByte
        sta picLine,x
        iny
        inx
        cpx #3
        bne @pic
        sty index
        jsr ShiftLine
@ready: ldy #0
        jsr VdcSeek
        Block0On
        ldy #0
softRead:
        VdcWait
        lda vdcData
softSave:
        sta $FFFF,y             ; (own code: the buffer)
        iny
        cpy bytes
        bne softRead
        ldy #0
        jsr VdcSeek
softOld:
        lda $FFFF,y             ; (the same)
        ora picShifted,y
        VdcWait
        sta vdcData
        iny
        cpy bytes
        bne softOld
        Block1On
        tya
        clc
        adc softSave + 1
        sta softSave + 1
        sta softOld + 1
        bcc :+
        inc softSave + 2
        inc softOld + 2
:       lda tall
        eor again               ; ($80 and 0 in turn when doubled)
        sta again
        jsr NextLine
        bne softLine
softEnd:
        rts

; PictureByte: A = byte Y of the sprite's picture. Destroys nothing else.
PictureByte:
softPic:
        lda $FFFF,y             ; (own code)
        rts

; ShiftLine: picShifted = picLine's 3 bytes, each pixel twice when `wide`,
; `shift` pixels to the right. Destroys A, X, Y.
ShiftLine:
        lda #0
        ldx #SPR_BYTES - 1
@clear: sta picShifted,x
        dex
        bpl @clear
        bit wide
        bmi @double
        ldx #2
@copy:  lda picLine,x
        sta picShifted,x
        dex
        bpl @copy
        bmi @shift              ; (always)
@double:
        ldx #0
        ldy #0
@nibble:
        lda picLine,y
        pha
        lsr
        lsr
        lsr
        lsr
        jsr @twice
        pla
        and #$0F
        jsr @twice
        iny
        cpy #3
        bne @nibble
@shift: ldx shift
        beq @end
@bit:   lsr picShifted
        ror picShifted+1
        ror picShifted+2
        ror picShifted+3
        bit wide                ; (keeps the carry)
        bpl :+
        ror picShifted+4
        ror picShifted+5
        ror picShifted+6
:       dex
        bne @bit
@end:   rts
@twice: sty nibbleY
        tay
        lda twice,y
        ldy nibbleY
        sta picShifted,x
        inx
        rts

; VdcDrawSprite: r3L = sprite, r4 = its 64 bytes: the picture and the size
; byte into SPRITE_PICS; VdcSprites shows it. Destroys A, Y, r5.
VdcDrawSprite:
        lda r3L
        lsr
        ror
        ror
        and #<~(SPRITE_SIZE - 1)
        sta r5L
        lda r3L
        lsr
        lsr
        clc
        adc #>SPRITE_PICS
        sta r5H
        ldy #SPRITE_SIZE - 1
@byte:  lda (r4),y
        sta (r5),y
        dey
        bpl @byte
        sty sprNew
        rts

; VdcPosSprite: r3L = sprite, r4 = x (normalized on return), r5L = y: for
; the soft sprites, and in the VIC-II's registers as GEOS 128 has it (x / 2).
; Destroys A, X, Y, r6.
VdcPosSprite:
        ldx #r4
        jsr VdcNormalizeX
        php
        sei
        ldx r3L
        lda r4L
        sta sprXLo,x
        lda r4H
        sta sprXHi,x
        lsr
        sta r6H
        lda r4L
        ror
        clc
        adc #VIC_LEFT
        sta r6L
        bcc :+
        inc r6H
:       txa
        asl
        tay
        lda r6L
        sta vicSpr0X,y
        lda r5L
        clc
        adc #VIC_TOP
        sta vicSpr0Y,y
        lda objBit,x
        ora vicSprXMsb
        ldy r6H
        bne :+
        eor objBit,x
:       sta vicSprXMsb
        plp
        rts

; VdcSetMsePic: r0 = the pointer's picture in block 1, below $C000: 16 bytes
; mask (0: clears the pixel), 16 bytes picture (1: sets it), two bytes a
; line; or 0: the user's pointer (GEOS 128's ARROW). GeoUltra's own: r0 = 1:
; the picture at r1, its hot spot's x (below 16) and y (below 8) after it,
; is the user's pointer from now on, in use at once (pointer80.s). Destroys
; A, X, Y, r0.
VdcSetMsePic:
        jsr VdcHideOnlyMouse
SetPicture:
        ldx #0                  ; (a program's picture points top left)
        ldy #0
        lda r0H
        bne @hot
        lda r0L
        beq @own
        ldy #DESIGN_SIZE - 1
@new:   lda (r1),y
        sta design,y
        dey
        bpl @new
@own:   lda #<design
        sta r0L
        lda #>design
        sta r0H
        ldx design + DESIGN_SIZE - 2
        ldy design + DESIGN_SIZE - 1
@hot:   stx hotX
        sty hotY
        ldy #2 * 2 * PTR_LINES - 1
@copy:  lda (r0),y
        sta ptrPicture,y
        dey
        bpl @copy
        ldy #<PTR_OWN
; Shift: the pointer's buffers from the 32 bytes at pictures + Y. Destroys
; A, X, Y.
Shift:  inc vdcBusy             ; (no VdcSprites from half a picture)
        Block0On
        ldx #0                  ; not shifted: three bytes a line
@line:  lda pictures,y
        sta softZeros,x
        lda pictures+1,y
        sta softZeros+1,x
        lda #$FF
        sta softZeros+2,x
        lda pictures + 2 * PTR_LINES,y
        sta softOnes,x
        lda pictures + 2 * PTR_LINES + 1,y
        sta softOnes+1,x
        lda #0
        sta softOnes+2,x
        iny
        iny
        inx
        inx
        inx
        cpx #PTR_SHIFTED
        bne @line
@zeros: sec                     ; each of the other seven from the one
        ldy #PTR_BYTES          ; before it
:       lda softZeros - PTR_SHIFTED,x
        ror
        sta softZeros,x
        inx
        dey
        bne :-
        cpx #8 * PTR_SHIFTED
        bne @zeros
        ldx #PTR_SHIFTED
@ones:  clc
        ldy #PTR_BYTES
:       lda softOnes - PTR_SHIFTED,x
        ror
        sta softOnes,x
        inx
        dey
        bne :-
        cpx #8 * PTR_SHIFTED
        bne @ones
        Block1On
        dec vdcBusy
        rts
