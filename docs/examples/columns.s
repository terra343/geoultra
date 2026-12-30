; columns: a program for the C128's two screens. In 80 columns it has a
; layout of its own, colour, and a loop of its own that keeps the pointer
; moving; in 40 columns, and on a C64, it shows its simple screen. A click
; returns to the desktop.
; Build: docs/reference/DEVELOPER_GUIDE.md, "Building".

        .include "ex.inc"
        .segment "CODE"

Start:  jsr Clear
        clc                     ; no menu, no icons: the mouse switched on here
        jsr StartMouseMode      ; (clc: the pointer stays where it is)
        jsr Is80
        bcs @wide
        LoadW otherPressVec, Click
        ldx #Line40 - Lines
        jmp Print               ; (and back to MainLoop)

@wide:  ldx #Line80 - Lines
        jsr Print
        ldx #LineTwo - Lines
        jsr Print
        jsr Colours
; A loop of its own, as games have. It does not return to MainLoop, which draws
; the pointer in 80 columns: so the loop asks GeoUltra to draw it. And cli: GEOS
; calls a program's start with interrupts off, and only MainLoop switches them
; on; without them neither the mouse nor its button is read.
        cli
@loop:  jsr Pointer
        bit mouseData           ; bit 7 clear: the button is down
        bmi @loop
@up:    jsr Pointer             ; until it is up again, or the desktop would get the click
        bit mouseData
        bpl @up
Quit:   jsr Is80
        bcc @end
        lda #0                  ; the colours off, as they were
        jsr SetColorMode
@end:   jmp EnterDeskTop

; Click: GEOS calls it when the button goes down and when it comes up: only down
; counts (the program may have been started by a double click).
Click:  lda mouseData
        bpl Quit
        rts

; Is80: C set on a C128 in 80 columns. c128Flag first: on a C64 graphMode's
; address is one of the kernal's own bytes.
Is80:   clc
        bit c128Flag
        bpl @no
        bit graphMode
        bpl @no
        sec
@no:    rts

; Colours: mode 1 works with every C128's 16 KB of VDC memory; it leaves 176 of
; the 200 lines, so nothing is drawn below them. The other modes need 64 KB.
; Every cell gets its colour after the change: foreground * 16 + background.
Colours:
        lda #1
        jsr SetColorMode
        ldx #0
@next:  stx area
        lda Areas,x
        sta r2L
        lda Areas+1,x
        sta r2H
        lda Areas+2,x
        sta r3L
        lda Areas+3,x
        sta r3H
        lda Areas+4,x
        sta r4L
        lda Areas+5,x
        sta r4H
        lda Areas+6,x
        jsr ColorRectangle
        lda area
        clc
        adc #7
        tax
        cpx #AREAS_LEN
        bne @next
        rts

; Pointer: +35 of the extension table, on GeoUltra only. GEOS 128 2.0 has no
; such call: there a program returns to MainLoop instead.
Pointer:
        lda guSignature
        cmp #'G'
        bne @no
        lda guSignature+1
        cmp #'U'
        bne @no
        clc
        lda guExtTable
        adc #EXT_POINTER
        sta vector
        lda guExtTable+1
        adc #0
        sta vector+1
        jmp (vector)
@no:    rts

; Clear: the whole screen, whatever its width.
Clear:  lda #0
        jsr SetPattern
        lda #0
        sta r2L
        sta r3L
        sta r3H
        lda #199
        sta r2H
        lda rightMargin
        sta r4L
        lda rightMargin+1
        sta r4H
        jmp Rectangle

; Print: the line at offset X of Lines: x (a word), y and the text.
Print:  lda Lines,x
        sta r11L
        lda Lines+1,x
        sta r11H
        lda Lines+2,x
        sta r1H
        txa
        clc
        adc #<(Lines+3)
        sta r0L
        lda #>(Lines+3)
        adc #0
        sta r0H
        jmp PutString

Lines:
Line40: .word 16
        .byte 40
        .byte "40 columns: 320 pixels wide", 0
Line80: .word 16
        .byte 40
        .byte "80 columns: this half is black on white", 0
LineTwo:
        .word 336
        .byte 40
        .byte "and this one is white on blue", 0

; y1, y2, x1, x2, colours (the VDC's: 0 black, 2 blue, 15 white)
Areas:  .byte 0, 175
        .word 0, 319
        .byte $0F
        .byte 0, 175
        .word 320, 639
        .byte $F2
AREAS_LEN = * - Areas

area:   .byte 0
vector: .word 0
