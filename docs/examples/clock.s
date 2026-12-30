; clock: a desk accessory: the time in a small window, drawn by a process
; twice a second. A click closes it. A desk accessory is loaded over the program
; that is running; GEOS saves that memory first and puts it back afterwards.
; Rules it keeps: small, only its own memory, nothing drawn in the top 16
; lines (the menu there), and it ends with RstrAppl.
; Build: docs/reference/DEVELOPER_GUIDE.md, "Building".

        .include "ex.inc"
        .segment "CODE"

TOP     = 80
BOTTOM  = 111
LEFT    = 112
RIGHT   = 207

Start:  bit c128Flag            ; in 80 columns the window twice as wide
        bpl @c64
        lda LeftX+1
        ora #>DOUBLE_W
        sta LeftX+1
        lda TextX+1
        ora #>DOUBLE_W
        sta TextX+1
        lda RightX+1
        ora #>(DOUBLE_W | ADD1_W)
        sta RightX+1
@c64:   lda #0                  ; the window: white, with a frame
        jsr SetPattern
        jsr Window
        jsr Rectangle
        jsr Window
        lda #$FF                ; the frame's line pattern: solid
        jsr FrameRectangle
        LoadW otherPressVec, Click
        clc                     ; no menu, no icons: the mouse switched on here
        jsr StartMouseMode      ; (clc: the pointer stays where it is)
        jsr Draw
        LoadW r0L, Table
        lda #1                  ; one process
        jsr InitProcesses
        ldx #0                  ; process 0 runs from now on
        jmp RestartProcess

; Click: GEOS calls it when the button goes down and when it comes up: only down
; counts (the accessory may have been started by a double click).
Click:  lda mouseData
        bpl Close
        rts
Close:  jmp RstrAppl            ; the program is back as it was; its processes too

; Window: the coordinates for Rectangle and FrameRectangle (which use them up).
Window: lda #TOP
        sta r2L
        lda #BOTTOM
        sta r2H
        lda LeftX
        sta r3L
        lda LeftX+1
        sta r3H
        lda RightX
        sta r4L
        lda RightX+1
        sta r4H
        rts

; Draw: the time as HH:MM:SS. MainLoop calls it for the process: short, and rts.
Draw:   lda hours
        ldx #0
        jsr Two
        lda minutes
        ldx #3
        jsr Two
        lda seconds
        ldx #6
        jsr Two
        lda TextX
        sta r11L
        lda TextX+1
        sta r11H
        lda #TOP + 19
        sta r1H
        LoadW r0L, Time
        jmp PutString

; Two: A (0-99) as two digits into Time at X.
Two:    ldy #'0'
@tens:  cmp #10
        bcc @ones
        sbc #10
        iny
        bne @tens
@ones:  ora #'0'
        sta Time+1,x
        tya
        sta Time,x
        rts

Table:  .word Draw, 25          ; the routine; every 25 frames (NTSC has 60 a second)
Time:   .byte "00:00:00  ", 0   ; (the spaces wipe a wider time's end)
LeftX:  .word LEFT
RightX: .word RIGHT
TextX:  .word LEFT + 24
