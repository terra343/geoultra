; A program that asks with the place box (tests/uci/placebox.py): "s" saves, "o" opens.
; `path` is what it begins with and gets; `done` counts the answers, `error` is the call's X.
; Own code.

        .include "geos.inc"
        .include "placebox.inc"

        .segment "CODE"

Start:  lda #ST_WR_FORE         ; (the background screen's memory is watched)
        sta dispBufferOn
        jsr Paint
        ldx #0                  ; what the box may not change: the background screen's
@fill:  txa                     ; memory and the zero page from $80 on
        eor #$5A
        sta $6000,x
        sta $7E00,x
        inx
        bne @fill
        ldx #$80
@zp:    txa
        sta $00,x
        inx
        cpx #$FB
        bne @zp
        lda #<Key
        sta keyVector
        lda #>Key
        sta keyVector + 1
        rts

Key:    lda keyData
        ldx #0
        cmp #'s'
        beq @ask
        ldx #PB_OPEN
        cmp #'o'
        bne @r
@ask:   stx block + PB_FLAGS
        lda #<block
        sta r0L
        lda #>block
        sta r0H
        jsr PlaceBox
        stx error
        jsr Paint
        inc done
@r:     rts

Paint:  lda #2
        jsr $C139               ; SetPattern
        jsr $C19F               ; i_Rectangle
        .byte 0, 199
        .word 0, 319
        rts

        PlaceBoxCode

block:  .byte 0
        .word title, path
        .byte 0, "PB"
title:  .byte "Save the file as", 0
done:   .byte 0
error:  .byte $EE
path:   .res PB_SIZE
