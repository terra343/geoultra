; GetPiece (enginepdf.s, modules 137 and 138): the page's colour bytes from
; pDone on, PIECE of them at most, into diskBlkBuf; pGot = how many, Z set and
; X = 0 when none is left. Destroys A, X, Y, r0-r3L.
GetPiece:
        lda #<COL_LEN           ; what is left
        sec
        sbc pDone
        tax
        lda #>COL_LEN
        sbc pDone+1
        bne @full
        cpx #PIECE
        bcc :+
@full:  ldx #PIECE
:       stx pGot
        txa
        beq @end
        stx r2L
        lda #0
        sta r2H
        lda #<diskBlkBuf
        sta r0L
        lda #>diskBlkBuf
        sta r0H
        lda pDone
        sta r1L
        clc
        lda pDone+1
        adc #>PDFCOL_AT
        sta r1H
        lda #PDFCOL_BANK
        sta r3L
        ldy #REU_FETCH
        jsr SysRAMOp
        lda pGot                ; (Z clear)
@end:   rts
