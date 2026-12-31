; Input driver for the NEOS mouse, control port 1, at MOUSE_BASE (docs/design/DRIVERS.md).
;
; The mouse gives its movement since the last reading as four half bytes on the port's
; direction lines, one after each change of the fire line, which the driver drives:
; X high (line low), X low (high), Y high (low), Y low (high). X grows to the left, Y
; upwards, both signed. Left alone for about 0.2 ms it begins with X high again. Its left button
; is on that same line: while it is held there is no movement, so with this mouse nothing can be
; dragged by holding the button. Protocol from VICE 3.10's model of the mouse
; (src/joyport/mouse_neos.c); own code.
;
; The mouse needs time after each change: the waits count raster lines ($D012), which last as
; long on an Ultimate 64 with turbo or a C128 at 2 MHz.

        .include "geos.inc"
        .include "hw.inc"
        .include "pointer.inc"

        .segment "INPUT"

        jmp DrvInit                     ; InitMouse
        jmp DrvSlow                     ; SlowMouse
        jmp DrvUpdate                   ; UpdateMouse
.if MACHINE = 128
        jmp DrvSlow                     ; SetMouse
.endif

        PointerVars
moveX           = r2L                   ; what the mouse said
moveY           = r2H

FIRE            = $10
WAIT            = 2                     ; raster lines begun: 64 to 128 us
PORT1_POTS      = $7F                   ; CIA1 port A: the pots of port 1

; DrvInit: the pointer at the top left; X = DEV_NOT_FOUND when nothing answers: all lines high
; twice (the first reading can be a movement from before). Destroys A, X, Y, r0-r2.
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
        jsr Read
        ldx #8                          ; (until it begins with X high again)
        jsr Lines
        jsr Read
        ldx #0
        lda moveX
        and moveY
        cmp #$FF
        bne DrvSlow
        ldx #DEV_NOT_FOUND
DrvSlow:
        rts

DrvUpdate:
        lda #4                          ; (no movement: the middle)
        sta dir
        lda #$FF                        ; no keyboard column
        sta cia1PortA
        lda cia1PortB
        pha
        and #FIRE
        bne :+
        jmp Buttons                     ; (held: its line cannot be driven)
:       jsr Read
        lda #0
        sec
        sbc moveX
        beq NoX
        jsr Sign
        MoveX
NoX:    lda moveY
        beq Buttons
        jsr Sign
        MoveY
Buttons:
        lda #PORT1_POTS
        sta cia1PortA
        Direction
        pla
        LeftButton
        lda sidPotX                     ; the right one: $FF held, 0 not
        eor #$80
        and #$80
        RightButton

        DirTable

; Sign: X = A's sign, for MoveX and MoveY.
Sign:   ldx #0
        cmp #$80
        bcc :+
        dex
:       rts

; Read: moveX and moveY from the mouse, its line high and an input again. The time from one step
; to the next must stay below 0.2 ms, or it begins again: so the half bytes are only kept in the
; loop. Destroys A, X, Y, r1.
Read:   ldy #0
        sty cia1DdrA                    ; (a key held joins a line of port A with the driven one)
        lda #FIRE
        sta cia1DdrB
        ldy #4
Half:   tya                             ; the line (bit 4) low, high, low, high; the other
        asl a                           ; bits are inputs
        asl a
        asl a
        asl a
        sta cia1PortB
        ldx #WAIT
        jsr Lines
        lda cia1PortB                   ; the half byte that comes
        and #$0F
        sta r0L-1,y
        dey
        bne Half
        sty cia1DdrB
        dex                             ; (X = 0)
        stx cia1DdrA
        lda r1H                         ; Y = 4: X high; r1L X low, r0H Y high, r0L Y low
        asl a
        asl a
        asl a
        asl a
        ora r1L
        sta moveX
        lda r0H
        asl a
        asl a
        asl a
        asl a
        ora r0L
        sta moveY
        rts

; Lines: until X raster lines have begun. Destroys A, X.
Lines:  lda vicRaster
:       cmp vicRaster
        beq :-
        dex
        bne Lines
        rts
