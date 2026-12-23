; Digits for the desktop's overlays (ctxmenu.s, about.s): one copy of
; the code in each overlay that needs it (an overlay calls no other).
; The includer defines numL, numH, tmpY, lead, digit and digits (6
; bytes). Own code; moved here from ctxmenu.s on 2026-12-10.

; Digits: digits = A/X in decimal, zero-ended, no leading zeros.
; Keeps Y.
Digits: sta numL
        stx numH
        sty tmpY
        ldy #0                  ; each power of ten
        sty lead
        ldx #0
@pow:   lda #'0'
        sta digit
@sub:   lda numL
        sec
        sbc PowLo,x
        pha
        lda numH
        sbc PowHi,x
        bcc @next
        sta numH
        pla
        sta numL
        inc digit
        bne @sub
@next:  pla
        lda digit
        cmp #'0'
        bne @put
        ldy lead                ; (no leading zeros; the last one stays)
        beq @skip
@put:   ldy lead
        sta digits,y
        inc lead
@skip:  inx
        cpx #4
        bcc @pow
        lda numL                ; the ones
        ora #'0'
        ldy lead
        sta digits,y
        iny
        lda #0
        sta digits,y
        ldy tmpY
        rts
PowLo:  .byte <10000, <1000, <100, <10
PowHi:  .byte >10000, >1000, >100, >10
