; GeoUltra128, 80 columns: the way back into the program for BitOtherClip.
; This segment has to lie at the same address in both RAM blocks, with the
; same bytes, in the common RAM: while it runs the block under it changes.
; Interface and rules: src/inc/vdc.inc.

        .include "geos.inc"
        .include "vdc.inc"

        .export VdcAppCall13, VdcAppCall14

COMMON_BITS     = $0F           ; mmuRam: the size and place of common RAM

        .segment "VDCBOTH"

; VdcAppCall13, VdcAppCall14: call the program's routine (r13), (r14) with
; the program's own memory everywhere (no common RAM, so also the kernal of
; block 1), then as it was. Destroys what the routine destroys, and A.
VdcAppCall13:
        ldx #0
        .byte $2C               ; bit abs: skips the next ldx
VdcAppCall14:
        ldx #r14 - r13
        lda mmuRam
        pha
        and #<~COMMON_BITS
        sta mmuRam              ; the next byte comes from block 1
        jsr @call
        pla
        sta mmuRam              ; and from here from block 0
        rts
@call:  cpx #0
        bne @r14
        jmp (r13)
@r14:   jmp (r14)
