; Input driver for the Commodore 1351 mouse in proportional mode,
; control port 1, at MOUSE_BASE ($FE80). Moves the pointer freely; the
; kernal keeps it within the mouse limits (CheckMousePos).
;
; The movement calculation follows the algorithm published in the
; Commodore 1351 Mouse User's Manual (pot value difference over 7 bits,
; bit 0 noise discarded). Adapted: own code, GEOS variables and limits.
;
; The movement's direction goes to inputData+0 as a joystick's (0 = right,
; counter-clockwise to 7 = down and right, $FF = none), with INPUT_BIT when
; it changes: geoPaint's scroll tool reads it through inputVector (HG2G
; chapter 10, "Input Driver": mouse drivers convert a moving mouse to a
; direction). Without it inputData stayed 0, "right", and geoPaint
; scrolled to the right at once (issue #5).
;
; The left button is GEOS's (mouseData, pressFlag). The right button
; (the 1351's "up" line, port bit 0) goes only to GeoUltra's guMouse2
; ($C0E6, info.s): GEOS applications see nothing new; GeoUltra's desktop
; reads it (its context menu).

        .include "geos.inc"
        .include "hw.inc"
        .include "pointer.inc"          ; (what every driver does with a movement and the buttons)

        .segment "INPUT"

        jmp DrvInit                     ; InitMouse
        jmp DrvSlow                     ; SlowMouse
        jmp DrvUpdate                   ; UpdateMouse
.if MACHINE = 128
        jmp DrvSlow                     ; SetMouse: (the pots are read by
.endif                                  ; UpdateMouse)
        PORT128 "input driver: speed at 2 MHz"

oldX:   .byte 0
oldY:   .byte 0
dOld:   .byte 0
        PointerVars
lastWheel:.byte WHEEL                   ; the wheel's lines (low: a click)
WHEEL = $0C

PORT1_POTS = $7F                        ; CIA1 port A bits 7/6 = 0/1

DrvInit:
        lda #8
        sta mouseXPos
        sta mouseYPos
        lda #0
        sta mouseXPos+1
        sta pressFlag
        lda #$80
        sta mouseData
        lda #$FF                        ; no direction
        sta inputData
        lda cia1DdrA
        ora #$C0
        sta cia1DdrA
        lda #PORT1_POTS
        sta cia1PortA
        lda sidPotX
        sta oldX
        lda sidPotY
        sta oldY
DrvSlow:
        rts

DrvUpdate:
        lda #PORT1_POTS
        sta cia1PortA
        lda #4                          ; (no movement: the middle)
        sta dir
        lda sidPotX
        ldy oldX
        jsr Delta
        sty oldX
        cmp #0
        beq PotY
        MoveX
PotY:   lda sidPotY
        ldy oldY
        jsr Delta
        sty oldY
        cmp #0
        beq Button
        MoveY

Button:
        Direction
        lda #$FF                        ; no keyboard column driven, or
        sta cia1PortA                   ; space (column 7, row 4) would
        lda cia1PortB                   ; read as the button (bit 4)
        ldx #PORT1_POTS
        stx cia1PortA
        pha
        jsr Right                       ; (bit 0: the right button)
        pla
        LeftButton
        rts

        DirTable

; Right: the port's bit 0 (A, low: the right button held) into
; guMouse2: bit 7 its state; at a press bit 6 set as well (cleared by
; the reader, so a click between two reads is not lost). And the wheel (the
; MicroMys protocol: the Ultimate's "Mouse + Wheel", MicroMys, MouSTer): the
; port's bit 2 (up) or 3 (down) low for a moment is a click; the same bit of
; guMouse2 set, cleared by the reader (filebox.s OvWheel). Destroys A, X.
Right:  tax
        and #WHEEL
        cmp lastWheel
        beq @right
        sta lastWheel
        eor #WHEEL
        ora guMouse2
        sta guMouse2
@right: txa
        and #$01
        RightButton

; A = new pot value, Y = previous value. Returns A/X = signed movement
; (low/high), Y = the new value.
Delta:  sty dOld
        sta dNew
        sec
        sbc dOld
        and #$7F
        cmp #$40
        bcs @neg
        lsr
        beq @zero
        ldx #0
        ldy dNew
        rts
@neg:   ora #$C0
        cmp #$FF
        beq @zero
        sec
        ror
        ldx #$FF
        ldy dNew
        rts
@zero:  lda #0
        tax
        ldy dNew
        rts
