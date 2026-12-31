; Input driver for a joystick in either control port, at MOUSE_BASE (docs/design/DRIVERS.md).
;
; The pointer starts slowly and gets faster while the stick is held, with GEOS's three
; variables: from minMouseSpeed to maxMouseSpeed (in 1/32 dot an interrupt; at least one dot),
; by mouseAccel / 32 each time. Fire is the left button. In 80 columns twice as far to the sides. Own code.

        .include "geos.inc"
        .include "hw.inc"
        .include "pointer.inc"

        .segment "INPUT"

        jmp DrvInit                     ; InitMouse
        jmp DrvSlow                     ; SlowMouse: a menu opens
        jmp DrvUpdate                   ; UpdateMouse
.if MACHINE = 128
        jmp Done                        ; SetMouse
.endif

        PointerVars
speed:  .byte 0
part:   .byte 0                         ; the part of a dot still to go
dots:   .byte 0                         ; this time's
stick:  .byte 0                         ; both ports' lines, low: pressed

UP      = $01
DOWN    = $02
LEFT    = $04
RIGHT   = $08
PORT1_POTS = $7F                        ; CIA1 port A as the kernal has it between keys

; DrvInit: the pointer at the top left; X = 0 (whether a joystick is there cannot be seen).
DrvInit:
        lda #8
        sta mouseXPos
        sta mouseYPos
        lda #$80
        sta mouseData
        lda #$FF                        ; no direction
        sta inputData
        ldx #0
        stx mouseXPos+1
        stx pressFlag
DrvSlow:
        lda minMouseSpeed
        sta speed
Done:   rts

DrvUpdate:
        lda #4                          ; (no movement: the middle)
        sta dir
        ldx #0                          ; no column driven: neither a key nor space
        stx cia1DdrA                    ; reads as the stick
        lda cia1PortB
        and cia1PortA
        sta stick
        dex
        stx cia1DdrA
        lda #PORT1_POTS
        sta cia1PortA
        lda stick
        and #UP | DOWN | LEFT | RIGHT
        eor #UP | DOWN | LEFT | RIGHT
        bne Go
        jsr DrvSlow
        jmp Buttons

Go:     lda mouseAccel                  ; faster
        lsr a
        lsr a
        lsr a
        lsr a
        lsr a
        adc speed                       ; (C: rounded)
        bcs Most
        cmp maxMouseSpeed
        bcc :+
Most:   lda maxMouseSpeed
:       sta speed
        clc
        adc part
        pha                             ; dots = the sum / 32, C its bit 8
        and #$1F
        sta part
        pla
        ror a
        lsr a
        lsr a
        lsr a
        lsr a
        bne :+
        lda #1
:       sta dots
        lda stick
        and #LEFT | RIGHT
        eor #LEFT | RIGHT
        beq NoSide
        and #LEFT
        php
        lda dots
.if MACHINE = 128
        bit graphMode                   ; (80 columns: dots half as wide)
        bpl :+
        asl a
:
.endif
        ldx #0
        plp
        beq :+                          ; (right)
        eor #$FF
        clc
        adc #1
        dex
:       MoveX
NoSide: lda stick
        and #UP | DOWN
        eor #UP | DOWN
        beq Buttons
        ldx #0
        and #UP
        beq Down1
        lda dots
        bne :+                          ; (always)
Down1:  sec
        sbc dots                        ; (A = 0)
        dex
:       MoveY
Buttons:
        Direction
        lda stick
        LeftButton
        rts

        DirTable
