; What every input driver does with a movement and with the buttons (mouse1351.s, neos.s,
; joystick.s): macros, as each driver is alone in its place at MOUSE_BASE (docs/design/DRIVERS.md).
; Taken out of mouse1351.s, whose notes on geoPaint (#5), the top line (#4) and lost clicks (#7)
; hold for all.

guMouse2        = $C0E6         ; (info.s: GeoUltra's right button)
RELEASE_WAIT    = 60            ; (about a second: a busy program still gets its click)

; PointerVars: the variables of the macros.
.macro PointerVars
dNew:   .byte 0
dir:    .byte 0                         ; the direction's index: 4 + 3 * x + y
lastBtn:.byte $80                       ; last button state read from the port
lastBtn2:.byte $80                      ; the right button's (bit 7 clear: held)
relWait:.byte 0                         ; interrupts a release has waited
.endmacro

; MoveX: the pointer A/X (signed, not 0) to the right; dir with it. Destroys A.
.macro MoveX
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
.endmacro

; MoveY: the pointer A/X (signed, not 0) up; dir with it. Destroys A.
.macro MoveY
        .local down, bottom, ySet
        sta dNew                        ; mouseYPos -= delta (pot Y grows
        cpx #0                          ; upwards)
        bmi down
        inc dir                         ; up: dir + 1; past line 0 $FF,
        lda mouseYPos                   ; which the kernal reads as off the
        sec                             ; top (CheckMousePos: 228 and up)
        sbc dNew
        bcs ySet
        lda #$FF
        bne ySet
down:  dec dir                         ; down: dir - 1; an 8-bit carry or
        lda mouseYPos                   ; 228 and up would read as off the
        sec                             ; top: SC_PIX_HEIGHT instead, off
        sbc dNew                        ; the bottom (issue #4: a fast move
        bcs bottom                     ; down from near the bottom put the
        cmp #228                        ; pointer at the top)
        bcc ySet
bottom:
        lda #SC_PIX_HEIGHT
ySet:  sta mouseYPos
.endmacro

; Direction: dir into inputData, with INPUT_BIT when it changed. Destroys A, X.
.macro Direction
        .local fire
        ldx dir                         ; the direction, INPUT_BIT when it
        lda DirTab,x                    ; changed
        cmp inputData
        beq fire
        sta inputData
        lda pressFlag
        ora #INPUT_BIT
        sta pressFlag
fire:
.endmacro

; LeftButton: A = the port, bit 4 low when it is held: mouseData and MOUSE_BIT. Destroys A, X.
.macro LeftButton
        .local same, take, end
        and #$10
        beq same
        lda #$80
same:  cmp lastBtn                     ; only a change of the port counts, so
        beq end                        ; mouseData set by software stays
        tax
        bpl take                       ; (a press: at once)
        lda pressFlag                   ; a release while MainLoop has not yet
        and #MOUSE_BIT                  ; taken the press (MOUSE_BIT set,
        beq take                       ; mouseData held) waits: lastBtn
        lda mouseData                   ; unchanged, so the next interrupt
        bmi take                       ; tries again. Else a click made while
        inc relWait                     ; the application is busy (press and
        lda relWait                     ; release in between) is lost (#7).
        cmp #RELEASE_WAIT               ; But at most RELEASE_WAIT interrupts:
        bcc end                        ; a program's own loop waiting for the
take:  lda #0                          ; release inside its press routine
        sta relWait                     ; (the desktop's drag) never let
        txa                             ; MainLoop take the press, and waited
        sta lastBtn                     ; for ever (the user's hand test at
        sta mouseData                   ; 1 MHz, 2026-12-18)
        lda pressFlag
        ora #MOUSE_BIT
        sta pressFlag
end:
.endmacro

; DirTab: dir (4 + 3 * x + y; x and y -1, 0 or 1; y 1 = up) to a joystick's direction.
.macro DirTable
DirTab: .byte 5, 4, 3                   ; left: down, -, up
        .byte 6, $FF, 2                 ; none: down, -, up
        .byte 7, 0, 1                   ; right: down, -, up
.endmacro

; RightButton: Z set when it is held: into guMouse2 when that changed; ends with rts. Destroys A.
.macro RightButton
        .local up, set, end
        beq :+
        lda #$80
:       cmp lastBtn2
        beq end
        sta lastBtn2
        asl a
        lda guMouse2
        bcs up
        and #$7F                        ; pressed: held, and a press seen
        ora #$40
        bne set                        ; (always)
up:    ora #$80                        ; released
set:   sta guMouse2
end:   rts
.endmacro
