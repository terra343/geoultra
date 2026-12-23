; gushtext.inc: GeoUltra's texts in an external gush command (docs/design/
; LOCALISATION.md; the SH_ texts of lang/texts.txt): fetched by the module
; itself through the kernal's guText, so gush's API stays as it is. One
; text at a time, in txBuf. Included in the module's CODE. Own code,
; GeoUltra.

        .include "texts.inc"
guText          = $C0EB         ; the kernal's info block: GetText
TX_MAX          = 64            ; (mktexts.py holds every SH_ text to it)

; Out: the text at A/Y (low, high) printed; a text's number as an address
; (TX_BASE + T_NAME) is fetched first, and one with %1 is printed up to
; there (Tail: the rest). Say: and the line's end. A fetch destroys X, r0
; and r2L (r1 and the rest are kept).
Say:    jsr Out
        jmp GU_NEWLINE
Out:    cpy #>TX_BASE
        bcs :+
        jmp GU_PRINT
:       pha                     ; A/X = the number
        tya
        sec
        sbc #>TX_BASE
        tax
        lda #<txBuf
        sta r0L
        lda #>txBuf
        sta r0H
        lda #TX_MAX
        sta r2L
        pla
        jsr @get
        ldx #0                  ; cut at the "%"
@ch:    lda txBuf,x
        beq @end
        cmp #'%'
        beq @cut
        inx
        bne @ch
@cut:   lda #0
        sta txBuf,x
        inx                     ; (past "%1")
        inx
@end:   stx txAt
        lda #<txBuf
        ldy #>txBuf
        jmp GU_PRINT
@get:   jmp (guText)

; Tail: the fetched text's part after its %1 (nothing when it has none).
Tail:   lda txAt
        clc
        adc #<txBuf
        ldy #>txBuf
        bcc :+
        iny
:       jmp GU_PRINT

        .pushseg
        .segment "BSS"
txBuf:          .res TX_MAX     ; (both written by Out before they are read)
txAt:           .res 1
        .popseg
