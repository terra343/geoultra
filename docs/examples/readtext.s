; readtext: a text file read from the Ultimate's own file system, through
; GeoUltra's file engine: the first lines of SETTINGS.INI in the home folder.
; The engine takes GEOS drives' paths (/a/...) the same way. Without GeoUltra it
; says so. A click returns to the desktop.
; Build: docs/reference/DEVELOPER_GUIDE.md, "Building".

        .include "ex.inc"
        .segment "CODE"

BUF_LEN = 512
LAST_Y  = 190

Start:  jsr Clear
        LoadW otherPressVec, Click
        clc                     ; no menu, no icons: the mouse switched on here
        jsr StartMouseMode      ; (clc: the pointer stays where it is)
        lda #16
        sta line
        lda guSignature
        cmp #'G'
        bne @other
        lda guSignature+1
        cmp #'U'
        beq @here
@other: lda #<TxtNoGU
        ldx #>TxtNoGU
        jmp PrintAt

@here:  LoadW r1L, path         ; FE_HOME: the home folder's path (32 bytes)
        lda #FE_HOME
        jsr FileEngine
        txa
        bne Failed
        ldx #0                  ; "/SETTINGS.INI" after it
@len:   lda path,x
        beq @add
        inx
        bne @len
@add:   ldy #0
@copy:  lda Name,y
        sta path,x
        beq @open
        inx
        iny
        bne @copy
@open:  LoadW r0L, path         ; FE_OPEN: A = a handle
        lda #FO_READ
        sta r2L
        lda #FE_OPEN
        jsr FileEngine
        cpx #0
        bne Failed
        sta handle
        LoadW r1L, buffer       ; FE_READ: r2 = the bytes it read
        LoadW r2L, BUF_LEN
        ldy handle
        lda #FE_READ
        jsr FileEngine
        stx error
        clc                     ; a zero after the last byte
        lda #<buffer
        adc r2L
        sta r0L
        lda #>buffer
        adc r2H
        sta r0H
        ldy #0
        tya
        sta (r0L),y
        ldy handle              ; at most four files are open at a time: close yours,
        lda #FE_CLOSE           ; after an error too
        jsr FileEngine
        ldx error
        beq Show

Failed: stx r0L                 ; (TECHNICAL_REFERENCE.md, "The file engine": the errors)
        stx error
        lda #<TxtError
        ldx #>TxtError
        jsr PrintAt
        lda error
        sta r0L
        lda #0
        sta r0H
        lda #%11000000
        jmp PutDecimal

; Show: the buffer line by line, until its end or the screen's.
Show:   LoadW from, buffer
@line:  lda from
        sta r0L
        lda from+1
        sta r0H
        ldy #0
@find:  lda (r0L),y             ; the line's end: a byte below a space
        cmp #' '
        bcc @found
        iny
        bne @find
        rts                     ; (a line of 256 characters: not for this example)
@found: sta ending
        lda #0
        sta (r0L),y
        iny                     ; the next line starts after it
        tya
        clc
        adc from
        sta from
        bcc @print
        inc from+1
@print: cpy #1                  ; nothing between CR and LF: no line
        beq @after
        lda r0L
        ldx r0H
        jsr PrintAt
@after: lda ending
        beq @end
        lda line
        cmp #LAST_Y
        bcc @line
@end:   rts

; PrintAt: the text at A/X on the next line.
PrintAt:
        sta r0L
        stx r0H
        lda #8
        sta r11L
        lda #0
        sta r11H
        lda line
        sta r1H
        clc
        adc #10
        sta line
        jmp PutString

; FileEngine: A = function, the other registers as it needs them. Back: X = 0 or
; an error, A as the function gives it.
FileEngine:
        pha
        clc
        lda guExtTable
        adc #EXT_FILEENGINE
        sta vector
        lda guExtTable+1
        adc #0
        sta vector+1
        pla
        jmp (vector)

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

; Click: GEOS calls it when the button goes down and when it comes up: only down
; counts (the program may have been started by a double click).
Click:  lda mouseData
        bpl Quit
        rts
Quit:   jmp EnterDeskTop

TxtNoGU:        .byte "This is not GeoUltra.", 0
TxtError:       .byte "Error ", 0
Name:           .byte "/SETTINGS.INI", 0

line:   .byte 0
handle: .byte 0
error:  .byte 0
ending: .byte 0
from:   .word 0
vector: .word 0
path:   .res 32 + 14
buffer: .res BUF_LEN + 1
