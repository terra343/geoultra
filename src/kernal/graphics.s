; Graphics primitives: GetScanLine, SetPattern, HorizontalLine,
; InvertLine, RecoverLine, VerticalLine, Rectangle, FrameRectangle,
; InvertRectangle, RecoverRectangle, ImprintRectangle, BitmapUp,
; DrawPoint, TestPoint, DrawLine and the inline i_ variants. Written from the HG2G2022 descriptions (parameters, Uses,
; Destroys); checked against GEOS 2.0 with the conformance harness.

        .include "geos.inc"
        .include "hw.inc"
.if MACHINE = 128
        .import CallOut, FarToB0
.endif

.if MACHINE = 64
        .export GetScanLine, SetPattern, HorizontalLine, VerticalLine
        .export Rectangle, FrameRectangle
        .export InvertLine, RecoverLine, InvertRectangle, RecoverRectangle
        .export ImprintRectangle, BitmapUp
        .export BitmapClip, BitOtherClip
        .export DrawPoint, TestPoint, DrawLine
        .import OvlCall, SysRAMOp
        .export JtRamOp
.else                           ; (in RAM block 0, entered by draw80.s; the inline
        .export B0_SetPattern = SetPattern, CallInput, CallSync
        .export G_GetScanLine = GetScanLine, G_HorizontalLine = HorizontalLine, G_VerticalLine = VerticalLine, G_Rectangle = Rectangle
        .export G_FrameRectangle = FrameRectangle, G_InvertLine = InvertLine, G_RecoverLine = RecoverLine, G_InvertRectangle = InvertRectangle
        .export G_RecoverRectangle = RecoverRectangle, G_ImprintRectangle = ImprintRectangle, G_BitmapUp = BitmapUp, G_BitmapClip = BitmapClip
        .export G_BitOtherClip = BitOtherClip, G_DrawPoint = DrawPoint, G_TestPoint = TestPoint, G_DrawLine = DrawLine
        .export bmStore1, bmStore2      ; (gate128.s JtRamOp)
        .export rowLo, rowHi    ; variants below reach them by gate128.s's stubs)
        .import InlineLeaveRts
        .import B0_Rectangle, B0_RecoverRectangle, B0_ImprintRectangle, B0_FrameRectangle, B0_BitmapUp
.endif
        .export i_Rectangle, i_FrameRectangle, i_RecoverRectangle
        .export i_ImprintRectangle, i_BitmapUp, InlineArgs, InlineReturn
        .import patterns

        .segment "DATA"

kMask:  .res 1
kInv:   .res 1
kBits:  .res 1
kPat:   .res 1
kY:     .res 1
kSave:  .res 4
kOp:    .res 1          ; LineOp: OP_PATTERN, OP_INVERT, OP_RECOVER, OP_IMPRINT
kDisp:  .res 1          ; dispBufferOn at the start of a LineOp

OP_PATTERN      = 0
OP_INVERT       = 1
OP_RECOVER      = 2
OP_IMPRINT      = 3

        .segment "RODATA"

; The card rows' offsets in the screen. A 26th for y 200-207, which
; programs reach when they draw past the screen's end (geoWrite's
; Rectangle to y 202 when a page scrolls back): GEOS 2.0's tables give
; that row $A2A0 (its line table read one entry on: the high bytes' first
; and the next table's), inside the screen where geoWrite redraws; the
; same here. Without it the address came out at $9F00: the overlay
; scratch and the menu bar's first line were overwritten (a blank
; rectangle, then a hang; the user's hand test 2026-11-20). Rows from 208
; on (GEOS 2.0: zero page and variables) are clamped to this one.
LAST_ROW        = 25
rowLo:
        .repeat 25, row
        .byte <(row * 320)
        .endrepeat
        .byte <$02A0
rowHi:
        .repeat 25, row
        .byte >(row * 320)
        .endrepeat
        .byte >$02A0
leftMask:
        .byte $FF, $7F, $3F, $1F, $0F, $07, $03, $01
rightMask:
        .byte $80, $C0, $E0, $F0, $F8, $FC, $FE, $FF
bitMask:
        .byte $80, $40, $20, $10, $08, $04, $02, $01

        .segment SEG_B0_HI

        .include "scanline.inc"

.if MACHINE = 64
; ScanGate: the jump table's GetScanLine. Programs call it between InitForIO
; and DoneWithIO too, with the C64's ROM over $E000-$FFFF (ScreenPhoto, #156);
; GEOS 2.0 has the routine at $CA7D, below the ROM. (The C128's InitForIO
; keeps the RAM in.) X = y, returns r5 and r6, destroys A.
        .export ScanGate
        .segment "KCODE"
ScanGate:
        lda CPU_PORT
        pha
        lda #RAM_ALL
        sta CPU_PORT
        jsr GetScanLine
        pla
        sta CPU_PORT
        rts
        .segment SEG_B0_HI
.endif

; SetPattern: A = system pattern 0-31; curPattern points to its 8 bytes.
SetPattern:
        asl
        asl
        asl
        clc
        adc #<patterns
        sta curPattern
        lda #0
        adc #>patterns
        sta curPattern+1
        rts

; HorizontalLine: A = pattern byte, r3 = x1, r4 = x2, r11L = y.
; Destroys A, X, Y, r5-r8, r11H.
HorizontalLine:
        sta r11H
        lda #OP_PATTERN
        jmp LineOp

; InvertLine: r3 = x1, r4 = x2, r11L = y; inverts per dispBufferOn (with
; both buffers on, the background gets the inverted foreground).
; Destroys A, X, Y, r5-r8.
InvertLine:
        lda #OP_INVERT
        jmp LineOp

; RecoverLine: r3 = x1, r4 = x2, r11L = y; background to foreground.
; Destroys A, X, Y, r5-r8.
RecoverLine:
        lda #OP_RECOVER
        jmp LineOp

; ImprintLine (no jump table entry): foreground to background.
ImprintLine:
        lda #OP_IMPRINT

; One screen line from r3 to r4 at r11L, card by card, with operation A.
LineOp:
        sta kOp
        lda dispBufferOn
        sta kDisp
        lda kOp                 ; all but the pattern line address both
        beq @scan               ; buffers whatever dispBufferOn says
        lda #ST_WR_FORE | ST_WR_BACK
        sta dispBufferOn
@scan:  ldx r11L
        jsr GetScanLine
        lda kDisp
        sta dispBufferOn
        lda r3L
        and #$F8
        sta r7L
        lda r4L                 ; r8L = number of cards after the first
        and #$F8                ; (the low byte of the 16-bit card
        sec                     ; difference, as GEOS 2.0)
        sbc r7L
        sta r8L
        lda r4H
        sbc r3H
        sta r8H
        lda r3H                 ; the first card: any high byte other than
        beq @page               ; 0 counts as one page, as on GEOS 2.0
        lda #1                  ; (GEOS 128's DOUBLE_W/ADD1_W flags then
@page:  sta r7H                 ; stay on the screen and out of the kernal)
        jsr AddR7
        lsr r8H                 ; cards: one 16-bit shift, then two of the
        ror r8L                 ; low byte only, as GEOS 2.0 (its
        lsr r8L                 ; HorizontalLine): the same for x up to
        lsr r8L                 ; 319, at most 63 for a wild x2 (the German
                                ; geoSpell draws to x = $3F01, issue #51;
                                ; three 16-bit shifts gave 223 cards, past
                                ; the screen into the kernal)
        lda r3L
        and #7
        tax
        lda leftMask,x
        sta r7L
        lda r4L
        and #7
        tax
        lda rightMask,x
        sta r7H
        lda r8L
        bne @multi
        lda r7L
        and r7H
        jmp PutMasked
@multi: lda r7L
        jsr PutMasked
        jsr NextCard
        ldx r8L                 ; the whole cards between the first and
        dex                     ; the last
        beq @last
        jsr FullCards
@last:  lda r7H
        jmp PutMasked

; FullCards (LineOp): X (1 or more) whole cards from r5/r6 on with kOp,
; r5/r6 left on the card after them. A pattern line writes its byte into
; both buffers, recover and imprint copy one buffer's byte into the other
; (what PutMasked does with mask $FF), stepping Y by 8 (issue #12: per
; card PutMasked and NextCard cost about four times as much at 1 MHz).
; Invert goes card by card through PutMasked (it depends on dispBufferOn).
; Destroys A, X, Y, r8L.
FullCards:
        ldy #0
        lda kOp
        beq @pat
        cmp #OP_INVERT
        beq @inv
        cmp #OP_RECOVER
        beq @rec
@imp:   lda (r5),y              ; imprint: foreground into background
        sta (r6),y
        jsr @step
        bne @imp
        beq @adv
@rec:   lda (r6),y              ; recover: background into foreground
        sta (r5),y
        jsr @step
        bne @rec
        beq @adv
@pat:   lda r11H                ; (inline: the common case, Rectangle)
        sta r8L
@pl:    lda r8L
        sta (r6),y
        sta (r5),y
        tya
        clc
        adc #8
        tay
        bne :+
        inc r5H
        inc r6H
:       dex
        bne @pl
@adv:   tya                     ; r5/r6 += Y (a whole page already added)
        clc
        adc r5L
        sta r5L
        bcc :+
        inc r5H
:       tya
        clc
        adc r6L
        sta r6L
        bcc :+
        inc r6H
:       rts
@step:  tya                     ; Y += 8 (a page: r5H, r6H + 1); X - 1,
        clc                     ; Z set at the end
        adc #8
        tay
        bne :+
        inc r5H
        inc r6H
:       dex
        rts
@inv:   stx r8L
@iloop: lda #$FF
        jsr PutMasked
        jsr NextCard
        dec r8L
        bne @iloop
        rts

; r5 += r7, r6 += r7
AddR7:  clc
        lda r5L
        adc r7L
        sta r5L
        lda r5H
        adc r7H
        sta r5H
        clc
        lda r6L
        adc r7L
        sta r6L
        lda r6H
        adc r7H
        sta r6H
        rts

; r5 += 8, r6 += 8
NextCard:
        clc
        lda r5L
        adc #8
        sta r5L
        bcc @fore
        inc r5H
@fore:  clc
        lda r6L
        adc #8
        sta r6L
        bcc @back
        inc r6H
@back:  rts

; Apply the LineOp operation to the bits of mask A at (r5) and (r6).
PutMasked:
        sta kMask
        eor #$FF
        sta kInv
        ldy #0
        ldx kOp
        beq @pattern
        dex
        beq @invert
        dex
        beq @recover
        lda (r5),y              ; imprint: foreground into background
        and kMask
        sta kBits
        lda (r6),y
        and kInv
        ora kBits
        sta (r6),y
        rts
@recover:
        lda (r6),y              ; background into foreground
        and kMask
        sta kBits
        lda (r5),y
        and kInv
        ora kBits
        sta (r5),y
        rts
@invert:
        bit kDisp
        bpl @backOnly
        lda (r5),y
        eor kMask
        sta (r5),y
        bvc @end                ; foreground only
        sta (r6),y              ; background gets the whole new foreground
@end:   rts                     ; byte, edge bits included (as GEOS 2.0)
@backOnly:
        bvc @end
        lda (r6),y
        eor kMask
        sta (r6),y
        rts
@pattern:                       ; as GEOS 2.0: the background (or the only
        lda r11H                ; buffer) is the source, the result goes
        and kMask               ; to both
        sta kBits
        lda (r6),y
        and kInv
        ora kBits
        sta (r6),y
        sta (r5),y
        rts

; VerticalLine: A = pattern byte (bit 7 for the lines with y & 7 = 0),
; r3L = y1, r3H = y2, r4 = x. Destroys A, X, Y, r5-r7.
VerticalLine:
        ldx r4H                 ; x from 512 (GEOS 128's DOUBLE_W flag): off
        cpx #2                  ; the screen; GEOS 2.0 adds the whole x and
        bcs @off                ; writes into memory there (also its own
        sta kPat                ; kernal through the back buffer), the screen
        lda r4L                 ; stays the same; nothing is written here
        and #7
        tax
        lda bitMask,x
        sta kMask
        eor #$FF
        sta kInv
        lda r3L
        sta kY
@line:  ldx kY                  ; the address at the start and at each
        jsr GetScanLine         ; card's first line (GetScanLine's own rows
        lda r4L                 ; from 200 on as GEOS 2.0's); in a card the
        and #$F8                ; next line is + 1 (issue #12: once per
        sta r7L                 ; line cost much at 1 MHz)
        lda r4H
        sta r7H
        jsr AddR7
@loop:  lda kY
        and #7
        tax
        lda kPat
        and bitMask,x
        beq @set
        lda kMask
@set:   sta kBits
        ldy #0
        lda (r6),y              ; background as source (see PutMasked)
        and kInv
        ora kBits
        sta (r6),y
        sta (r5),y
        lda kY
        cmp r3H
        beq @done
        inc kY
        lda kY
        and #7
        beq @line
        inc r5L                 ; (in the card: no carry)
        inc r6L
        jmp @loop
@done:
@off:   rts

; Rectangle: r2L = y1, r2H = y2, r3 = x1, r4 = x2, filled with the
; current pattern. Destroys A, X, Y, r5-r8, r11.
Rectangle:
        lda r2L
        sta r11L
@loop:  lda r11L
        and #7
        tay
        lda (curPattern),y
        jsr HorizontalLine
        lda r11L
        cmp r2H
        beq @done
        inc r11L
        jmp @loop
@done:  rts

; FrameRectangle: A = pattern byte, r2L/r2H = y1/y2, r3/r4 = x1/x2.
; Destroys A, X, Y, r5-r8, r11.
FrameRectangle:
        sta kPat
        lda r2L
        sta r11L
        lda kPat
        jsr HorizontalLine
        lda r2H
        sta r11L
        lda kPat
        jsr HorizontalLine
        ldx #3
@save:  lda r3,x
        sta kSave,x
        dex
        bpl @save
        lda r2L
        sta r3L
        lda r2H
        sta r3H
        lda kSave               ; left edge
        sta r4L
        lda kSave+1
        sta r4H
        lda kPat
        pha
        jsr VerticalLine
        lda kSave+2             ; right edge
        sta r4L
        lda kSave+3
        sta r4H
        pla
        jsr VerticalLine
        ldx #3
@rest:  lda kSave,x
        sta r3,x
        dex
        bpl @rest
        rts

; InvertRectangle, RecoverRectangle, ImprintRectangle: r2L/r2H = y1/y2,
; r3/r4 = x1/x2. Destroy A, X, Y, r5-r8, r11.
InvertRectangle:
        lda #OP_INVERT
        bne RectOp
RecoverRectangle:
        lda #OP_RECOVER
        bne RectOp
ImprintRectangle:
        lda #OP_IMPRINT
RectOp: sta kPat
        lda r2L
        sta r11L
@loop:  lda kPat
        jsr LineOp
        lda r11L
        cmp r2H
        beq @done
        inc r11L
        jmp @loop
@done:  rts

; INLCALL: a drawing routine, from the inline variants (in block 1 on the
; C128, where they find the caller's return address): there through a stub.
.macro  INLCALL name
    .if ::MACHINE = 64
        jsr name
    .else
        jsr .ident(.concat("In", .string(name)))
    .endif
.endmacro
        .segment "CODE"

; Inline variants: the parameters follow the jsr (.byte y1, y2,
; .word x1, x2, and for i_FrameRectangle a pattern byte).
i_Rectangle:
        jsr InlineRect
        INLCALL Rectangle
        jmp InlineReturn
i_RecoverRectangle:
        jsr InlineRect
        INLCALL RecoverRectangle
        jmp InlineReturn
i_ImprintRectangle:
        jsr InlineRect
        INLCALL ImprintRectangle
        jmp InlineReturn
i_FrameRectangle:
        jsr InlineRect
        inc inlineLen
        ldy #7
        lda (r5),y              ; r5 = inlinePtr after InlineRect
        INLCALL FrameRectangle
        jmp InlineReturn

.if MACHINE = 128
.macro  INLSTUB name            ; (its return is the stub's caller's)
.ident(.concat("In", .string(name))):
        jsr FarToB0
        .addr .ident(.concat("B0_", .string(name))) - 1
.endmacro
        INLSTUB Rectangle
        INLSTUB RecoverRectangle
        INLSTUB ImprintRectangle
        INLSTUB FrameRectangle
        INLSTUB BitmapUp
.endif

; Read the six rectangle bytes after the caller's jsr into r2-r4.
InlineRect:
        ldx #r2
        bne InlineArgs

; Read the six bytes after the caller's jsr into zero page from X on.
; inlinePtr (and r5) = address of the last byte of that jsr.
InlineArgs:
        pla                     ; our own return address
        sta inlineSelf
        pla
        sta inlineSelf+1
        pla
        sta inlinePtr
        sta r5L
        pla
        sta inlinePtr+1
        sta r5H
        ldy #1
@copy:  lda (r5),y
        sta $00,x
        inx
        iny
        cpy #7
        bne @copy
        lda #6
        sta inlineLen
        lda inlineSelf+1
        pha
        lda inlineSelf
        pha
        rts

; Return to the byte after the inline data (rts to its address - 1,
; which is the last data byte).
InlineReturn:
.if MACHINE = 128
        jsr InlineLeaveRts      ; (the caller's configuration)
.endif
        lda inlinePtr
        clc
        adc inlineLen
        tax
        lda inlinePtr+1
        adc #0
        pha
        txa
        pha
        rts

        .segment "DATA"
inlineSelf:     .res 2
inlinePtr:      .res 2
inlineLen:      .res 1

        .segment SEG_B0_HI

; BitmapUp: r0 = compacted bitmap, r1L = x in cards, r1H = y, r2L =
; width in cards, r2H = height in lines; drawn per dispBufferOn.
; Destroys A, X, Y, r0-r9L. Its first bytes and BitmapLine's stores are
; searched for by geoBASIC (BitmapLine's header, issue #50).
;
; Compaction (HG2G2022, "GEOS Compacted Bitmap Format"): COUNT 1-127
; repeats the next byte COUNT times, 129-219 copies the next COUNT-128
; bytes, 221-255 repeats the next COUNT-220 bytes of packets BIGCOUNT
; times (the byte after COUNT). The data is one stream over all lines.
BitmapUp:
        lda #0
        sta bmOther
        sta bmCount
        sta bmBig
@line:  jsr BitmapLine
        inc r1H
        dec r2H
        bne @line
        rts

; BitmapClip: as BitmapUp, but only a window of a larger bitmap: r2L / r2H
; = the window's width and height, r11L / r11H = cards left / right of
; it, r12 = lines above it. BitOtherClip: the same with the data from the
; application: r13 = routine that puts the next stream byte at (r0), r14
; = routine called before each new packet (resets r0 to its buffer).
; Destroys A, X, Y, r0-r12.
; In overlay module 135 (rarely used; the room went to the year-2000
; correction, y2k.s): stubs entered like the routines. Their state
; (bmOther, bmCount, bmBig) is resident, so BitOtherClip's calls into the
; application (r13, r14) may load other modules in between.
.if MACHINE = 64
BitmapClip:
        jsr OvlCall
        .byte 135, 0
BitOtherClip:
        jsr OvlCall
        .byte 135, 3
.endif

.if MACHINE = 64
        .segment "OVL135"

        jmp OvBitmapClip
        jmp OvBitOtherClip
        jmp OvDrawLine          ; entry 6 (DrawLine, issue #12: room)
.else                           ; (block 0 has room: no module)
BitmapClip      = OvBitmapClip
BitOtherClip    = OvBitOtherClip
DrawLine        = OvDrawLine
.endif

OvBitmapClip:
        lda #0
        .byte $2C               ; bit abs: skips the next lda
OvBitOtherClip:
        lda #$FF
        sta bmOther
        lda #0
        sta bmCount
        sta bmBig
@above: lda r12L                ; skip the lines above the window
        ora r12H
        beq @line
        lda r11L
        jsr Skip
        lda r2L
        jsr Skip
        lda r11H
        jsr Skip
        lda r12L
        bne @dec
        dec r12H
@dec:   dec r12L
        jmp @above
@line:  lda r11L
        jsr Skip
        jsr BitmapLine
        lda r11H
        jsr Skip
        inc r1H
        dec r2H
        bne @line
        rts

; Skip: A bytes of the stream.
Skip:   tax
        beq @end
@byte:  txa
        pha
        jsr BitmapByte
        pla
        tax
        dex
        bne @byte
@end:   rts

        .segment SEG_B0_HI

; BitmapLine: r2L bytes of the stream to line r1H from card r1L.
; Uses r3H (bytes left), r5/r6 (GetScanLine's line bases, moved on by a
; page past x = 256) and r9L (Y kept over BitmapByte, which uses Y).
; Each byte is written with "sta (r5),y" and then "sta (r6),y", Y the
; offset within the line: geoBASIC 1.0 (issue #50) follows BitmapUp's
; jump-table entry, finds "jsr <this routine>" / "inc r1H" there and in
; this routine the bytes $91 $0C, and changes them to $11/$24/$91 with
; the next store's operand made $0C, to OR a bitmap onto the screen.
; So BitmapUp must start with that jsr and inc r1H (no other $20 byte
; before it), and these two stores must be the first $91 $0C here, in
; the first 256 bytes, in this order. Behaviour observed in VICE
; (geoBASIC's start code); GEOS 2.0 writes its lines the same way
; (mist64/geos, bitmapup.s, read for the behaviour only).
BitmapLine:
        ldx r1H
        jsr GetScanLine
        lda r2L
        sta r3H
        lda r1L
        cmp #$20                ; x of 256 or more: the next page
        bcc blLow
        inc r5H
        inc r6H
blLow:   asl
        asl
        asl
        tay
blByte:  sty r9L
        jsr BitmapByte
        ldy r9L
bmStore1:
        sta (r5),y              ; (geoBASIC patches these two: above)
bmStore2:
        sta (r6),y
        tya
        clc
        adc #8
        bcc blSame
        inc r5H
        inc r6H
blSame:  tay
        dec r3H
        bne blByte
        rts

; JtRamOp (RepairJumpTab's and SaveJumpTab's transfer, load.s): SysRAMOp,
; then BitmapLine's two stores as built, so that geoBASIC's change
; (above; it leaves the second store on r5 when it quits) does not stay
; for the next program or the desktop. X from SysRAMOp; destroys A, Y.
.if MACHINE = 64
JtRamOp:
        jsr SysRAMOp
        lda #$91                ; sta (zp),y
        sta bmStore1
        lda #r6
        sta bmStore2+1
        rts
.endif

; Next byte of the compacted stream at r0.
BitmapByte:
        lda bmCount             ; inside a repeat or unique packet
        beq @packet
        dec bmCount
        lda bmRepeat
        bmi @unique
        lda bmValue
        rts
@unique:
        jmp StreamByte
@packet:
        lda bmBig               ; end of a bigcount group: again or done
        beq @header
        lda r0L
        cmp bmBigEnd
        bne @header
        lda r0H
        cmp bmBigEnd+1
        bne @header
        dec bmBigLeft
        beq @bigDone
        lda bmBigStart
        sta r0L
        lda bmBigStart+1
        sta r0H
        jmp @header
@bigDone:
        lda #0
        sta bmBig
@header:
        bit bmOther             ; BitOtherClip: SYNC before a new packet
        bpl @read               ; (not inside a bigcount group)
        lda bmBig
        bne @read
        jsr CallSync
@read:  jsr StreamByte
        cmp #128
        bcc @repeat
        cmp #220
        bcc @uniq
        sec                     ; bigcount: COUNT-220 bytes, BIGCOUNT times
        sbc #220
        pha
        jsr StreamByte
        sta bmBigLeft
        pla
        clc
        adc r0L
        sta bmBigEnd
        lda r0H
        adc #0
        sta bmBigEnd+1
        lda r0L
        sta bmBigStart
        lda r0H
        sta bmBigStart+1
        lda #1
        sta bmBig
        jmp @packet
@repeat:
        sta bmCount
        jsr StreamByte
        sta bmValue
        lda #0
        sta bmRepeat
        jmp BitmapByte
@uniq:  sec
        sbc #128
        sta bmCount
        lda #$80
        sta bmRepeat
        jmp BitmapByte

; A = (r0), r0 += 1
StreamByte:
        bit bmOther             ; BitOtherClip: APPINPUT fills (r0) first
        bpl @get
        jsr CallInput
@get:   ldy #0
        lda (r0),y
        inc r0L
        bne @end
        inc r0H
@end:   rts

CallInput:
        CALLOUT r13
CallSync:
        CALLOUT r14

; i_BitmapUp: .word data, .byte x, y, width, height follow the jsr.
        .segment "CODE"
i_BitmapUp:
        ldx #r0
        jsr InlineArgs
        INLCALL BitmapUp
        jmp InlineReturn

        .segment "DATA"
bmOther:        .res 1          ; $FF: BitOtherClip (data from r13)
bmCount:        .res 1          ; bytes left in the current packet
bmRepeat:       .res 1          ; 0 repeat, $80 unique
bmValue:        .res 1
bmBig:          .res 1          ; inside a bigcount group
bmBigLeft:      .res 1
bmBigStart:     .res 2
bmBigEnd:       .res 2

        .segment SEG_B0_POINTS                ; points and lines: low kernal area

; Pixel address in r5/r6 (per dispBufferOn, or both buffers when kOp is
; OP_RECOVER) and bit mask in ptMask for r3/r11L.
PointAddr:
        lda dispBufferOn
        pha
        lda kOp
        cmp #OP_RECOVER
        bne @scan
        lda #ST_WR_FORE | ST_WR_BACK
        sta dispBufferOn
@scan:  ldx r11L
        jsr GetScanLine
        pla
        sta dispBufferOn
        lda r3H                 ; any high byte other than 0 counts as
        beq @page               ; one page, as on GEOS 2.0 (see LineOp)
        lda #1
@page:  sta ptMask
        lda r3L
        and #$F8
        clc
        adc r5L
        sta r5L
        lda ptMask
        adc r5H
        sta r5H
        lda r3L
        and #$F8
        clc
        adc r6L
        sta r6L
        lda ptMask
        adc r6H
        sta r6H
        lda r3L
        and #7
        tax
        lda bitMask,x
        sta ptMask
        rts

; DrawPoint: r3 = x, r11L = y. N set: recover from the background; else
; carry set: set, carry clear: clear (per dispBufferOn).
; Destroys A, X, Y, r5, r6.
DrawPoint:
        php
        bpl @draw
        lda #OP_RECOVER
        sta kOp
        jsr PointAddr
        ldy #0
        lda (r6),y
        and ptMask
        sta kBits
        lda ptMask
        eor #$FF
        and (r5),y
        ora kBits
        sta (r5),y
        plp
        rts
@draw:  lda #OP_PATTERN
        sta kOp
        jsr PointAddr
        ldy #0
        plp                     ; as GEOS 2.0: the background (or the only
        bcc @clear              ; buffer) is the source, the result goes
        lda (r6),y              ; to both
        ora ptMask
        sta (r6),y
        sta (r5),y
        rts
@clear: lda ptMask
        eor #$FF
        and (r6),y
        sta (r6),y
        sta (r5),y
        rts

; TestPoint: r3 = x, r11L = y. Carry set when the pixel is set (the
; background is tested when both buffers are on). Destroys A, X, Y, r5,
; r6.
TestPoint:
        lda #OP_PATTERN
        sta kOp
        jsr PointAddr
        ldy #0
        lda (r6),y
        and ptMask
        cmp #1                  ; carry set when not zero
        rts

; DrawLine: r3/r11L to r4/r11H, Bresenham. N set: recover; else carry
; set: set, clear: clear. A horizontal line that is not recovered is a
; HorizontalLine in pattern $FF or $00. Destroys A, X, Y, r3-r13.
;
; Steps (as GEOS 2.0): the shallow case walks x from the endpoint with
; the smaller x, the steep case y from the one with the smaller y; error
; 2 * minor - major, a negative error adds 2 * minor, otherwise the minor
; coordinate steps towards the other end and 2 * (minor - major) is added.
; In module 135 since 2026-12-13 (issue #12: room in the resident kernal
; for the text's fast path): only applications (the jump table) and
; GraphicsString call it, with registers only, so nothing it reads can
; lie in the overlay slot; a call costs two module loads, little against
; a line's points.
        .segment SEG_B0_HI
.if MACHINE = 64
DrawLine:
        jsr OvlCall
        .byte 135, 6

        .segment "OVL135"
.endif
OvDrawLine:
        php
        bmi @any
        lda r11L
        cmp r11H
        beq @horiz
@any:   jmp LineAny
@horiz: lda r4L                 ; horizontal from right to left: GEOS 2.0
        cmp r3L                 ; draws it (geoWrite's filename box), and
        lda r4H                 ; HorizontalLine needs r3 <= r4: x swapped
        sbc r3H
        bcs @lr
        ldx r3L
        lda r4L
        sta r3L
        stx r4L
        ldx r3H
        lda r4H
        sta r3H
        stx r4H
@lr:    lda #$FF
        plp
        bcs @hl
        lda #0
@hl:    jmp HorizontalLine

LineAny:                        ; (php done by DrawLine)
        lda r11H                ; r7 = |dy|
        sec
        sbc r11L
        bcs @dy
        eor #$FF
        adc #1
@dy:    sta r7L
        lda #0
        sta r7H
        sec                     ; r12 = |dx|
        lda r4L
        sbc r3L
        sta r12L
        lda r4H
        sbc r3H
        sta r12H
        bpl @dx
        sec
        lda #0
        sbc r12L
        sta r12L
        lda #0
        sbc r12H
        sta r12H
@dx:    lda r12H                ; shallow when dx >= dy
        cmp r7H
        bne @cmp
        lda r12L
        cmp r7L
@cmp:   bcs @shallow
        jmp Steep

@shallow:
        lda r7L                 ; r9 = 2 * dy
        asl
        sta r9L
        lda r7H
        rol
        sta r9H
        sec                     ; r8 = 2 * dy - dx
        lda r9L
        sbc r12L
        sta r8L
        lda r9H
        sbc r12H
        sta r8H
        sec                     ; r10 = 2 * (dy - dx)
        lda r7L
        sbc r12L
        sta r10L
        lda r7H
        sbc r12H
        sta r10H
        asl r10L
        rol r10H
        jsr XOrder              ; start at the smaller x
        bcc @keep
        jsr SwapEnds
@keep:  lda #1                  ; y step towards the other end
        ldx r11H
        cpx r11L
        bcs @step
        lda #$FF
@step:  sta r13L
@hloop: plp
        php
        jsr DrawPoint
        lda r3H
        cmp r4H
        bne @hnext
        lda r3L
        cmp r4L
        beq @done
@hnext: inc r3L
        bne @herr
        inc r3H
@herr:  bit r8H
        bpl @hstep
        clc
        lda r8L
        adc r9L
        sta r8L
        lda r8H
        adc r9H
        sta r8H
        jmp @hloop
@hstep: clc
        lda r11L
        adc r13L
        sta r11L
        clc
        lda r8L
        adc r10L
        sta r8L
        lda r8H
        adc r10H
        sta r8H
        jmp @hloop
@done:  plp
        rts

Steep:  lda r12L                ; r9 = 2 * dx
        asl
        sta r9L
        lda r12H
        rol
        sta r9H
        sec                     ; r8 = 2 * dx - dy
        lda r9L
        sbc r7L
        sta r8L
        lda r9H
        sbc r7H
        sta r8H
        sec                     ; r10 = 2 * (dx - dy)
        lda r12L
        sbc r7L
        sta r10L
        lda r12H
        sbc r7H
        sta r10H
        asl r10L
        rol r10H
        lda r11H                ; start at the smaller y
        cmp r11L
        bcs @keep
        jsr SwapEnds
@keep:  lda #1                  ; x step towards the other end
        sta r13L
        lda #0
        sta r13H
        jsr XOrder
        bcc @vloop
        lda #$FF
        sta r13L
        sta r13H
@vloop: plp
        php
        jsr DrawPoint
        lda r11L
        cmp r11H
        beq @done
        inc r11L
        bit r8H
        bpl @vstep
        clc
        lda r8L
        adc r9L
        sta r8L
        lda r8H
        adc r9H
        sta r8H
        jmp @vloop
@vstep: clc
        lda r3L
        adc r13L
        sta r3L
        lda r3H
        adc r13H
        sta r3H
        clc
        lda r8L
        adc r10L
        sta r8L
        lda r8H
        adc r10H
        sta r8H
        jmp @vloop
@done:  plp
        rts

; Carry set when r3 >= r4 (from the other point of view: r4 is not right
; of r3).
XOrder: lda r3H
        cmp r4H
        bne @end
        lda r3L
        cmp r4L
@end:   rts

; Swap the endpoints r3/r11L and r4/r11H.
SwapEnds:
        ldx #1
@swap:  lda r3,x
        ldy r4,x
        sta r4,x
        sty r3,x
        dex
        bpl @swap
        lda r11L
        ldy r11H
        sta r11H
        sty r11L
        rts

        .segment "DATA"
ptMask:         .res 1
