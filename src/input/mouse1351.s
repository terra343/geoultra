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

guMouse2        = $C0E6         ; (info.s: GeoUltra's right button)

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
dNew:   .byte 0
dir:    .byte 0                         ; the direction's index: 4 + 3 * x + y
lastBtn:.byte $80                       ; last button state read from the port
lastBtn2:.byte $80                      ; the right button's (bit 7 clear: held)
relWait:.byte 0                         ; interrupts a release has waited

RELEASE_WAIT = 60                       ; (about a second: a busy program
                                        ; still gets its click)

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
        beq @y
        pha                             ; dir +/- 3: right or left
        lda #3
        cpx #0
        bpl :+
        lda #<-3
:       clc
        adc dir
        sta dir
        pla
        clc
        adc mouseXPos
        sta mouseXPos
        txa
        adc mouseXPos+1
        sta mouseXPos+1
@y:     lda sidPotY
        ldy oldY
        jsr Delta
        sty oldY
        cmp #0
        beq @button
        sta dNew                        ; mouseYPos -= delta (pot Y grows
        cpx #0                          ; upwards)
        bmi @down
        inc dir                         ; up: dir + 1; past line 0 $FF,
        lda mouseYPos                   ; which the kernal reads as off the
        sec                             ; top (CheckMousePos: 228 and up)
        sbc dNew
        bcs @ySet
        lda #$FF
        bne @ySet
@down:  dec dir                         ; down: dir - 1; an 8-bit carry or
        lda mouseYPos                   ; 228 and up would read as off the
        sec                             ; top: SC_PIX_HEIGHT instead, off
        sbc dNew                        ; the bottom (issue #4: a fast move
        bcs @bottom                     ; down from near the bottom put the
        cmp #228                        ; pointer at the top)
        bcc @ySet
@bottom:
        lda #SC_PIX_HEIGHT
@ySet:  sta mouseYPos

@button:
        ldx dir                         ; the direction, INPUT_BIT when it
        lda DirTab,x                    ; changed
        cmp inputData
        beq @fire
        sta inputData
        lda pressFlag
        ora #INPUT_BIT
        sta pressFlag
@fire:  lda #$FF                        ; no keyboard column driven, or
        sta cia1PortA                   ; space (column 7, row 4) would
        lda cia1PortB                   ; read as the button (bit 4)
        ldx #PORT1_POTS
        stx cia1PortA
        pha
        jsr Right                       ; (bit 0: the right button)
        pla
        and #$10
        beq @same
        lda #$80
@same:  cmp lastBtn                     ; only a change of the port counts, so
        beq @end                        ; mouseData set by software stays
        tax
        bpl @take                       ; (a press: at once)
        lda pressFlag                   ; a release while MainLoop has not yet
        and #MOUSE_BIT                  ; taken the press (MOUSE_BIT set,
        beq @take                       ; mouseData held) waits: lastBtn
        lda mouseData                   ; unchanged, so the next interrupt
        bmi @take                       ; tries again. Else a click made while
        inc relWait                     ; the application is busy (press and
        lda relWait                     ; release in between) is lost (#7).
        cmp #RELEASE_WAIT               ; But at most RELEASE_WAIT interrupts:
        bcc @end                        ; a program's own loop waiting for the
@take:  lda #0                          ; release inside its press routine
        sta relWait                     ; (the desktop's drag) never let
        txa                             ; MainLoop take the press, and waited
        sta lastBtn                     ; for ever (the user's hand test at
        sta mouseData                   ; 1 MHz, 2026-12-18)
        lda pressFlag
        ora #MOUSE_BIT
        sta pressFlag
@end:   rts

; dir (4 + 3 * x + y, x and y -1, 0 or 1; y 1 = up) to a joystick direction.
DirTab: .byte 5, 4, 3                   ; left: down, -, up
        .byte 6, $FF, 2                 ; none: down, -, up
        .byte 7, 0, 1                   ; right: down, -, up

; Right: the port's bit 0 (A, low: the right button held) into
; guMouse2: bit 7 its state; at a press bit 6 set as well (cleared by
; the reader, so a click between two reads is not lost). Destroys A.
Right:  and #$01
        beq :+
        lda #$80
:       cmp lastBtn2
        beq @end
        sta lastBtn2
        cmp #0
        bne @up
        lda guMouse2                    ; pressed: held, and a press seen
        and #$7F
        ora #$40
        sta guMouse2
        rts
@up:    lda guMouse2                    ; released
        ora #$80
        sta guMouse2
@end:   rts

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
