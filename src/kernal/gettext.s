; Texts by number (docs/design/LOCALISATION.md): GeoUltra's own texts are
; tables in the REU, one bank a language, made from lang/ by
; tools/dev/mktexts.py (the layout is there); the same for a language in
; the cartridge and for a pack from the stick. Resident, under the I/O
; area: called with $01 = $30, as MainLoop runs programs, through the
; info block's guText ($C0EB):
;
;       lda #T_NAME             ; (numbers below 256: ldx #0)
;       ldx #>T_NAME
;       jsr ...  jmp (guText)
; Own code.

        .include "geos.inc"
        .include "hw.inc"
        .include "reumap.inc"

        .import SysRAMOp, guLang
        .export GetText

TX_INDEX        = $20           ; the table: 2048 words, a text's offset

        .segment "IOCODE"

; GetText: A/X = a text's number (low, high; below 2048), r0 = a buffer,
; r2L = its size (2-255): the text, zero-ended, cut when it is longer
; than the buffer. In the language in use (guLang, its bank); a text it
; lacks in English; none at all: an empty one. The buffer's bytes after
; the text's zero are changed too. Keeps r0-r15; destroys A, X, Y.
GetText:
        asl a                   ; tAt = the index's word for it
        sta tAt
        txa
        rol a
        sta tAt+1
        ldx #6
@save:  lda r0L,x               ; r0, r1, r2, r3L
        sta tRegs,x
        dex
        bpl @save
        lda guLang
        jsr Find
        bne @got
        lda #REU_TEXTS          ; (not there: the English one)
        jsr Find
        beq @end                ; (r1 = 0: none; A = 0 the empty text)
@got:   lda tRegs               ; its bytes, as many as the buffer takes
        sta r0L
        lda tRegs+1
        sta r0H
        lda tRegs+4
        sta r2L
        ldy #REU_FETCH          ; (r2H 0, r3L its bank: Find)
        jsr SysRAMOp
        ldy tRegs+4             ; a zero in the last one
        dey
        .byte $2C               ; (bit abs: skips the ldy)
@end:   ldy #0
        lda tRegs
        sta r0L
        lda tRegs+1
        sta r0H
        lda #0
        sta (r0),y
        ldx #6
@back:  lda tRegs,x
        sta r0L,x
        dex
        bpl @back
        rts

; Find: r1 = the text's offset in bank A (r3L = the bank, r2H = 0); Z set
; when it is not there. The word is fetched straight into r1.
Find:   sta r3L
        lda tAt
        clc
        adc #TX_INDEX
        sta r1L
        lda tAt+1
        adc #0
        sta r1H
        lda #r1L
        sta r0L
        lda #0
        sta r0H
        sta r2H
        lda #2
        sta r2L
        ldy #REU_FETCH
        jsr SysRAMOp
        lda r1L
        ora r1H
        rts

        .segment "IODATA"

tAt:    .word 0
tRegs:  .res 7                  ; the caller's r0, r1, r2, r3L
