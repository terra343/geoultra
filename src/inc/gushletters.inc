; The language's letters in gush's own font (codes 129 and up; tools/fonts/
; gush6.py has the German ones and room for LETTERS_MAX): a language pack
; brings its own (packs.inc). Text number 0 is no text: its place in the
; table is the pack's own parts, so GetText fetches them, up to a zero-ended
; 255 bytes: the count, three offsets, the letters of 6 pixels, those of 8.
; Included by gush's console (console.s) and lp after `Font`; the includer has
; lettersEnd, the code after the last letter there is, and with COLS80 a
; buffer of 255 bytes, LETTERS_BUF. Own code.

        .include "packs.inc"
        .include "gushfont_max.inc"     ; (generated: LETTERS_MAX)
LETTERS_AT      = Font + (129 - 32) * 8
        .assert PACK_HEAD + 2 * 8 * LETTERS_MAX + 1 <= 255, error, "gushletters.inc: too many for one fetch"

        .byte 0                         ; (GetText's zero after the last one)
        .assert * = LETTERS_AT + 8 * LETTERS_MAX + 1, error, "gushletters.inc: straight after Font"

; Letters: them into Font, lettersEnd set. Destroys A, X, Y, r0, r2L.
Letters:
.if COLS80
        lda #<LETTERS_BUF
        sta r0L
        lda #>LETTERS_BUF
        sta r0H
        lda #255
.else                                   ; (straight to their place: the parts'
        lda #<(LETTERS_AT - PACK_HEAD)  ; head falls into 128's empty cell)
        sta r0L
        lda #>(LETTERS_AT - PACK_HEAD)
        sta r0H
        lda #PACK_HEAD + 8 * LETTERS_MAX + 1
.endif
        sta r2L
        lda #0
        tax
        jsr @get
.if COLS80
        lda LETTERS_BUF + PACK_LETTERS
.else
        lda LETTERS_AT - PACK_HEAD + PACK_LETTERS
.endif
        beq @own
        cmp #LETTERS_MAX + 1            ; (a later version's pack may have more)
        bcc :+
        lda #LETTERS_MAX
:       tay
        clc
        adc #129
        sta lettersEnd
.if COLS80
        tya                             ; behind the narrow ones
        asl a
        asl a
        asl a
        sta r0L                         ; (their bytes)
        tay
        ldx #0
@copy:  lda LETTERS_BUF + PACK_HEAD,y
        sta LETTERS_AT,x
        iny
        inx
        cpx r0L
        bne @copy
.else
        ldx #PACK_HEAD - 1
        lda #0
@blank: sta LETTERS_AT - PACK_HEAD,x
        dex
        bpl @blank
.endif
        rts
@own:   lda #129                        ; the cartridge's: English none, German 7
        ldx guLang
        cpx #REU_TEXTS_EN
        beq :+
        lda #129 + 7
:       sta lettersEnd
        rts
@get:   jmp (guText)
