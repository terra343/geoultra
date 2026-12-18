; GeoUltra Desktop: geos > GeoUltra > remove stick (overlay 7, the
; context menu's; overlay 2 until 2026-12-17, when overlay 2 needed the
; room): the drives written back and the session saved, then a box
; until the stick is back (docs/design/PHASES.md, "Sticks coming and
; going"). Own code.

        .include "geos.inc"
        .include "desktop.inc"

        .import FileEngine, Dialog, work
        .export Ov_MRemove

        .segment "OV7"

; Ov_MRemove (geos > GeoUltra > remove stick; Bruce Thomas's question,
; 2026-11-29; the user's design, 2026-12-17): the session saved as with
; hibernate now (the drives written back), then a box until the stick
; is back: OK looks for GeoUltra's home folder (StickBack); not there,
; it says so and waits again. Nothing writes to the stick meanwhile: no
; program runs, and the drives have nothing left to write back.
Ov_MRemove:
        jsr GotoFirstMenu
        ldy #2
        lda #FE_REBOOT
        jsr FileEngine
        cpx #0
        bne @fail
        tax                     ; (A = 1: resumed, the stick was back)
        bne @end
        lda #<RemoveDlg
        ldx #>RemoveDlg
@ask:   sta r0L
        stx r0H
        jsr Dialog
        jsr StickBack
        beq @end
        lda #<NotBackDlg
        ldx #>NotBackDlg
        bne @ask                ; (always)
@fail:  lda #<FailDlg
        ldx #>FailDlg
        sta r0L
        stx r0H
        jmp Dialog
@end:   rts

; StickBack: Z set when GeoUltra's home folder can be found (FE_HOME,
; then FE_STAT on it without its last "/"); also without an Ultimate,
; where there is no stick to wait for.
StickBack:
        lda #<work
        sta r1L
        lda #>work
        sta r1H
        lda #FE_HOME
        jsr FileEngine
        txa
        bne @yes                ; (no Ultimate)
        ldy #$FF
:       iny
        lda work,y
        bne :-
        dey                     ; (its last "/" dropped)
        lda #0
        sta work,y
        lda #<work
        sta r0L
        lda #>work
        sta r0H
        lda #<stickInfo
        sta r1L
        lda #>stickInfo
        sta r1H
        lda #FE_STAT
        jsr FileEngine
        txa
        rts
@yes:   lda #0
        rts

RemoveDlg:      .byte DEF_DB_POS | 1
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_1_Y + 6
                .word RemoveText
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_2_Y + 6
                .word RemoveText2
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_3_Y + 6
                .word RemoveText3
                .byte OK, DBI_X_2, DBI_Y_2
                .byte 0
NotBackDlg:     .byte DEF_DB_POS | 1
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_1_Y + 6
                .word NotBackText
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_2_Y + 6
                .word NotBackText2
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_3_Y + 6
                .word RemoveText3
                .byte OK, DBI_X_2, DBI_Y_2
                .byte 0
FailDlg:        .byte DEF_DB_POS | 1
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_1_Y + 6
                .word FailText
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_2_Y + 6
                .word FailText2
                .byte OK, DBI_X_2, DBI_Y_2
                .byte 0
RemoveText:     .byte BOLDON, "You can remove the stick.", PLAINTEXT, 0
RemoveText2:    .byte "Put it back in the same port,", 0
RemoveText3:    .byte "then click OK.", 0
NotBackText:    .byte BOLDON, "The stick is not back yet.", PLAINTEXT, 0
NotBackText2:   .byte "Put it in the port it came from,", 0
stickInfo:      .res INFO_LEN
FailText:       .byte BOLDON, "Not saved:", PLAINTEXT, 0
FailText2:      .byte "a drive could not be written.", 0
