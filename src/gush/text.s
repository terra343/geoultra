; gush: its texts (docs/design/LOCALISATION.md): each a number in
; lang/texts.txt, in the REU in every language, fetched into txBuf when it
; is printed (so one text at a time: nothing keeps a pointer into it over
; another Print). Whole sentences, with %1 %2 %3 for the names and numbers
; (Phrase). Core code: the overlays call it. Own code.

        .include "geos.inc"
        .include "gush.inc"

        .import ConPut, ConPuts, ConNewLine, Decimal, num
        .export TextAt, Phrase, SayPhrase, PhStr, PhNum, PhLong, phW, txBuf

TX_MAX          = 64            ; a text's bytes with its zero (mktexts.py
                                ; DRAWN holds every SH_ text to it)
PH_STR          = 0             ; what a place holds: a text at phLo/Hi,
PH_NUM          = 1             ; the number phLo/Hi,
PH_LONG         = 2             ; or the 32 bits in num
PLACES          = 3

        .segment "CODE"

; TextAt: r0 = the text at A/Y (low, high); a text's number as an address
; (TX_BASE + T_...) is fetched into txBuf first, and r0 = txBuf then.
; Keeps r1-r15; destroys A, X, Y.
TextAt: sta r0L
        sty r0H
        cpy #>TX_BASE
        bcc @end
        cpy #>TX_BASE + 8
        bcs @end
        lda r2L                 ; (the caller's: df prints from r1 and r2)
        pha
        tya                     ; A/X = the number
        sec
        sbc #>TX_BASE
        tax
        lda r0L
        pha
        lda #<txBuf
        sta r0L
        lda #>txBuf
        sta r0H
        lda #TX_MAX
        sta r2L
        pla
        jsr @get                ; (keeps r0-r15)
        pla
        sta r2L
@end:   rts
@get:   jmp (guText)
        .assert <TX_BASE = 0, error, "TextAt: TX_BASE on a page"

; Phrase: the text at A/Y (as TextAt) printed, %1-%3 in it filled in from
; the places (PhStr, PhNum, PhLong, set before; a number right-aligned in
; phW columns, 1 again afterwards). SayPhrase: and a new line. Destroys
; A, X, Y, r0.
SayPhrase:
        jsr Phrase
        jmp ConNewLine
Phrase: jsr TextAt
@ch:    ldy #0                  ; (ConPut keeps r0)
        lda (r0),y
        beq @end
        jsr Next
        cmp #'%'
        bne @put
        lda (r0),y
        sec
        sbc #'1'
        cmp #PLACES
        bcs @sign
        tax
        jsr Next
        lda r0L
        pha
        lda r0H
        pha
        jsr Place
        pla
        sta r0H
        pla
        sta r0L
        jmp @ch
@sign:  lda #'%'
@put:   jsr ConPut
        jmp @ch
@end:   lda #1
        sta phW
        rts

Next:   inc r0L                 ; (A kept)
        bne :+
        inc r0H
:       rts

; Place: place X printed.
Place:  lda phKind,x
        beq @str
        cmp #PH_LONG
        beq @dec
        lda phLo,x
        sta num
        lda phHi,x
        sta num+1
        lda #0
        sta num+2
        sta num+3
@dec:   lda phW
        jmp Decimal
@str:   lda phLo,x
        sta r0L
        lda phHi,x
        sta r0H
        jmp ConPuts

; PhStr: place X (0: %1) = the text at A/Y (not a text's number).
; PhNum: = the number A/Y (low, high). PhLong: = the 32 bits that num
; holds when Phrase comes to it (one such place a phrase, and no PH_NUM
; before it). Destroy A.
PhStr:  sta phLo,x
        tya
        sta phHi,x
        lda #PH_STR
        sta phKind,x
        rts
PhNum:  sta phLo,x
        tya
        sta phHi,x
        lda #PH_NUM
        sta phKind,x
        rts
PhLong: lda #PH_LONG
        sta phKind,x
        rts

        .segment "DATA"

phW:            .byte 1         ; a number's columns (Phrase: 1 afterwards)

        .segment "BSS"          ; (each written before it is read: PhStr..)

phKind:         .res PLACES
phLo:           .res PLACES
phHi:           .res PLACES
txBuf:          .res TX_MAX
