; The taller file box's strip block (filebox.s, modules 158 and 159):
; Block sets r0-r3L for the 5-byte block at gRow0 (gRow0, gRows,
; gCard0, gCards, gStamp, in that order in each module) and its copy at
; GF_SGEN - 4 in REU bank 17 (the stamp last, at GF_SGEN). Included
; where the module's own gRow0 is defined.
Block:  lda #<gRow0
        sta r0L
        lda #>gRow0
        sta r0H
        lda #<(GF_SGEN - 4)
        sta r1L
        lda #>(GF_SGEN - 4)
        sta r1H
        lda #5
        sta r2L
        lda #0
        sta r2H
        lda #GF_BANK
        sta r3L
        rts
