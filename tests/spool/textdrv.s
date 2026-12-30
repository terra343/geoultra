; A GEOS printer driver for the spooler's test of text pages and driver
; slots (tests/spool/sp7.py): it prints nothing; each call's kind (as
; logdrv.s: 1 InitForPrint ... 7 SetNLQ) plus ID is logged at LOG, each
; string's length and sum added up. ID ($10, $20 ...): defined by the test,
; to tell drivers apart. StartASCII answers with the byte at ANSWER. Own code.

r0              = $02
LOG             = $0280         ; a count, then the calls (60 at most)
LENGTH          = $02C0         ; (word) the strings' characters
SUM             = $02C2         ; (word) and their sum
ANSWER          = $02C4         ; StartASCII's X, set by the test
p               = $FB           ; (zero page the driver may use)

        .segment "CODE"

        jmp Init                ; InitForPrint
        jmp Start               ; StartPrint
        jmp Buffer              ; PrintBuffer
        jmp Stop                ; StopPrint
        jmp Dims                ; GetDimensions
        jmp Ascii               ; PrintASCII
        jmp SAscii              ; StartASCII
        jmp Nlq                 ; SetNLQ

Init:   lda #ID + 1
        .byte $2C
Start:  lda #ID + 2
        .byte $2C
Buffer: lda #ID + 3
        .byte $2C
Stop:   lda #ID + 4
        .byte $2C
Nlq:    lda #ID + 7
        jsr Log
        ldx #0
        rts
SAscii: lda #ID + 6
        jsr Log
        ldx ANSWER
        rts
Dims:   ldx #80
        ldy #94
        lda #0
        rts
Ascii:  lda #ID + 5
        jsr Log
        lda r0
        sta p
        lda r0+1
        sta p+1
@next:  ldy #0
        lda (p),y
        beq @end
        clc
        adc SUM
        sta SUM
        bcc :+
        inc SUM+1
:       inc LENGTH
        bne :+
        inc LENGTH+1
:       inc p
        bne @next
        inc p+1
        bne @next
@end:   rts

Log:    ldx LOG
        cpx #60
        bcs :+
        sta LOG+1,x
        inc LOG
:       rts
