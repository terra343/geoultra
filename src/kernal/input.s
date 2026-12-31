; The input driver in use (docs/design/DRIVERS.md; module 184, FE_INPUT):
; one of the kernal's own three (modules 185-187: the 1351, a joystick, a
; NEOS mouse) or a driver's file, into MOUSE_BASE. A copy as it started
; and its number go to REU bank 1 (INPUT_REU, INPUT_STATE), with a count
; that goes up at each change: a task has its own copy of this memory, and
; taskcwd.s gives it the driver in use when it comes back. Own code.

        .include "geos.inc"
        .include "hw.inc"
        .include "engine.inc"

        .import OvlCall, SysRAMOp
        .export inputNow

.if ::MACHINE = 64
DRV_SIZE        = $017A         ; $FE80-$FFF9 (driver.cfg)
.else
DRV_SIZE        = $0180         ; $FD00-$FE7F (driver128.cfg)
.endif
guMouse2        = $C0E6         ; (info.s)
DRV_MIN         = 12            ; (the jumps alone)

; A driver's file
DF_KIND         = 4             ; 1: input
DF_MAJOR        = 5             ; the interface it was written for
DF_MINOR        = 6
DF_NEEDS        = 7             ; (nothing known yet: anything is refused)
DF_LEN64        = 9             ; the C64 code's length, the C128's
DF_LEN128       = 11
DF_NAME         = 16            ; its name, with a zero
DF_CODE         = 32            ; the C64's code, then the C128's
IF_MAJOR        = 1             ; the interface there is
IF_MINOR        = 0

.if ::MACHINE = 64
        .segment "DATA"
.else
        .segment "KEXT"         ; (DATA is full there)
.endif
inputNow:       .byte 0         ; the count this task's driver is of

        .segment "OVL184"
        .scope Mod184

        jmp OvInput             ; entry 0: FE_INPUT
        jmp OvCold              ; entry 3: the cold start

; OvCold: the 1351's driver, which the kernal comes with, as the one in
; use (the REU may still hold what was there before).
OvCold: ldx #INPUT_1351
        stx argR2
        jmp Keep

; OvInput (FE_INPUT): r2L = 0-2 one of the three, INPUT_FILE the file's
; bytes at r0 (r1 of them), INPUT_ASK: only r2L = the one in use and its
; name at r0. X = 0; FE_BAD_PATH: no such driver, no driver's file, for
; another machine or interface; DEV_NOT_FOUND: the device does not
; answer. After an error the 1351's driver is in use (never without one),
; but for a file that is refused: then nothing has changed.
OvInput:
        php                     ; (no interrupt in between: it would call a
        sei                     ; driver that has not been started)
        jsr Change
        plp
        rts

Change: lda argR2
        cmp #INPUT_ASK
        beq @ask
        cmp #INPUT_FILE
        beq @file
        cmp #INPUT_OWN
        bcs @bad
        jsr Own
        jmp @start
@file:  jsr Check
        bcs @bad
        jsr Code
@start: jsr Start
        txa
        beq Keep
        lda #INPUT_1351         ; (not there: the 1351's)
        sta argR2
        jsr Own
        jsr Start
        jsr Keep
        ldx #DEV_NOT_FOUND
        rts
@bad:   ldx #FE_BAD_PATH
        rts
@ask:   ldy #REU_FETCH
        jsr State
        ldy #INPUT_NAME_LEN - 1
        lda argR0
        sta r0L
        lda argR0 + 1
        sta r0H
:       lda name,y
        sta (r0),y
        dey
        bpl :-
        lda kind
        sta argR2
        ldx #0
        rts

; Keep: the driver at MOUSE_BASE and its number (argR2) into the REU, the
; count one up, here and there. X = 0.
Keep:   lda guMouse2            ; the right button: not held, no press
        ora #$80
        and #$FF - $40
        sta guMouse2
        lda argR2
        sta kind
        cmp #INPUT_FILE         ; (its name: from the file)
        beq :+
        ldx #0
        stx name
:       inc inputNow
        lda inputNow
        sta count
        lda #<MOUSE_BASE
        sta r0L
        lda #>MOUSE_BASE
        sta r0H
        lda #<INPUT_REU
        sta r1L
        lda #>INPUT_REU
        sta r1H
        lda #<DRV_SIZE
        sta r2L
        lda #>DRV_SIZE
        sta r2H
        ldy #REU_STASH
        jsr Bank1
        ldy #REU_STASH
        jsr State
        ldx #0
        rts

; State: count, kind and name <-> the REU, Y the command.
State:  lda #<count
        sta r0L
        lda #>count
        sta r0H
        lda #<INPUT_STATE
        sta r1L
        lda #>INPUT_STATE
        sta r1H
        lda #INPUT_NAME_LEN + 2
        sta r2L
        lda #0
        sta r2H
Bank1:  lda #1
        sta r3L
        jmp SysRAMOp

; Own: the kernal's driver argR2 to its place.
Own:    lda argR2               ; (OvlCall returns to Own's caller)
        beq @mouse
        lsr a
        bne @neos
        jsr OvlCall
        .byte 186, 0
@mouse: jsr OvlCall
        .byte 185, 0
@neos:  jsr OvlCall
        .byte 187, 0

; Start: the driver's InitMouse, the pointer where it was. X: 0 or
; DEV_NOT_FOUND (the 1351's says nothing: 0).
Start:  lda CPU_PORT
        pha
        lda #RAM_IO
        sta CPU_PORT
        ldx #2
@save:  lda mouseXPos,x
        pha
        dex
        bpl @save
        jsr InitMouse
        lda argR2
        bne :+
        tax
:       stx err
        ldx #0
@back:  pla
        sta mouseXPos,x
        inx
        cpx #3
        bcc @back
        pla
        sta CPU_PORT
        ldx err
        rts
        .assert mouseYPos = mouseXPos + 2, error, "input.s: Start's three bytes"

; Check: is the file at argR0 (argR1 bytes) a driver for this machine and
; interface? C clear: r0 = its code, r1 = the length, name set.
Check:  lda argR0
        sta r0L
        lda argR0 + 1
        sta r0H
        lda argR1 + 1           ; (the descriptor whole)
        bne :+
        lda argR1
        cmp #DF_CODE + DRV_MIN
        bcc @no
:       ldy #DF_NEEDS
@sig:   lda (r0),y
        cmp Sign,y
        bne @no
        dey
        bpl @sig
        ldy #DF_NAME + INPUT_NAME_LEN - 1
        ldx #INPUT_NAME_LEN - 1
        lda #0
        beq :+                  ; (always: a zero at the end)
@name:  lda (r0),y
:       sta name,x
        dey
        dex
        bpl @name
.if ::MACHINE = 64
        ldy #DF_LEN64
.else
        ldy #DF_LEN128
.endif
        lda (r0),y
        sta r1L
        iny
        lda (r0),y
        sta r1H
        bne :+                  ; between DRV_MIN and DRV_SIZE bytes
        lda r1L
        cmp #DRV_MIN
        bcc @no
:       lda #<DRV_SIZE
        cmp r1L
        lda #>DRV_SIZE
        sbc r1H
        bcc @no
        ldx #DF_CODE            ; r3 = where its code starts: after the
        ldy #0                  ; descriptor
.if ::MACHINE = 128
        ldy #DF_LEN64           ; and the C64's
        lda (r0),y
        clc
        adc #DF_CODE
        tax
        iny
        lda (r0),y
        adc #0
        tay
        bcs @no                 ; (a length no file has)
.endif
        stx r3L
        sty r3H
        txa                     ; its end (r2) within what was read
        clc
        adc r1L
        sta r2L
        tya
        adc r1H
        sta r2H
        bcs @no
        lda argR1
        cmp r2L
        lda argR1 + 1
        sbc r2H
        bcc @no
        lda r0L
        clc
        adc r3L
        sta r0L
        lda r0H
        adc r3H
        sta r0H
        clc
        rts
@no:    sec
        rts

; Code: r1 bytes at r0 to MOUSE_BASE.
Code:   lda #<MOUSE_BASE
        sta r2L
        lda #>MOUSE_BASE
        sta r2H
        ldy #0
        ldx r1H
        beq @rest
:       lda (r0),y
        sta (r2),y
        iny
        bne :-
        inc r0H
        inc r2H
@rest:  cpy r1L
        beq :+
        lda (r0),y
        sta (r2),y
        iny
        bne @rest
:       rts

Sign:           .byte "GUDR", 1, IF_MAJOR, IF_MINOR, 0
err:            .byte 0
count:          .byte 0         ; (these three: INPUT_STATE)
kind:           .byte 0
name:           .res ::INPUT_NAME_LEN
        .assert kind = count + 1 && name = kind + 1, error, "input.s: State"
        .endscope

; The kernal's own three: each module its driver (src/input/, linked at
; MOUSE_BASE, filled up to DRV_SIZE) and the copy to there. Interrupts are off (Own).
.macro Driver mod, file
        .segment .concat("OVL", .string(mod))
        .scope .ident(.concat("Mod", .string(mod)))
        ldx #0
@b:     lda code,x
        sta MOUSE_BASE,x
        lda code + DRV_SIZE - 256,x
        sta MOUSE_BASE + DRV_SIZE - 256,x
        inx
        bne @b
        rts
code:   .incbin file
        .endscope
.endmacro

        Driver 185, "mouse1351.bin"
        Driver 186, "joystick.bin"
        Driver 187, "neos.bin"
