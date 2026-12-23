; GeoUltra Desktop: the note after an upgrade (overlay 3; issue #24, the
; user's decisions of 2026-12-05). Own code.
;
; StartNote (desktop.s, the start, once the desktop is drawn): one
; dialog when GeoUltra was updated since the last start (verNew, set by
; inifile.s VerCheck from SETTINGS.INI's [system] version=, the old
; version in oldVer) and/or a hibernated session of another build was
; set aside as HIBERNAT.OLD (the kernal's guHibOld, hibresume.s); both
; flags cleared, so it shows once. Nothing otherwise. (Before it,
; Start asks when no GEOULTRA folder was found: home.s, overlay 9.)

        .include "geos.inc"
        .include "desktop.inc"
        .include "texts.inc"

        .import Dialog, verNew, oldVer, Arrow
        .import Phrase0, TextAt, textAt4, stBuf ; (list.s)
        .export Ov_StartNote
Ov_StartNote = StartNote

GU_HIB_OLD      = $C0FD         ; the kernal's info block (info.s guHibOld)
GU_SAFE         = $C0FE         ; (info.s guSafe: bit 7 a safe start, bit 6
                                ; said)

        .segment "OV3"

StartNote:
        lda GU_SAFE             ; a safe start not yet said: that note
        and #$C0
        cmp #$80
        bne :+
        jsr Arrow
        jmp SafeNote
:       lda verNew
        ora GU_HIB_OLD
        bmi :+
        rts
:       jsr Arrow               ; (icons.s: the folder's list is still to be
                                ; sorted, SortNow; IdleKeep left the
                                ; hourglass, and Dialog's BusyPause, with
                                ; busyDepth 0, kept it: OK was clicked with
                                ; the hourglass, issue #63. SortNow's
                                ; Busy/Idle draw it again and take it away)
        ldx #3 * LINE_STEP      ; the lines: all empty first
@e:     lda #<Empty
        sta line1,x
        lda #>Empty
        sta line1+1,x
        txa
        sec
        sbc #LINE_STEP
        tax
        bcs @e
        bit verNew
        bpl @hib
        lda #<(TX_BASE + T_NOTE_UPDATED)           ; "GeoUltra was updated"
        sta line1
        lda #>(TX_BASE + T_NOTE_UPDATED)
        sta line1+1
        lda #<stBuf             ; "from OLD to NEW."
        sta line2
        lda #>stBuf
        sta line2+1
        lda #<oldVer
        ldx #>oldVer
        jsr TextAt
        lda #<ThisVer
        sta textAt4
        lda #>ThisVer
        sta textAt4+1
        lda #T_NOTE_FROM_TO
        jsr Phrase0
@hib:   bit GU_HIB_OLD
        bpl @show
        lda #<(TX_BASE + T_NOTE_KEPT_1)             ; "A session of another build"
        sta line3               ; "is kept as HIBERNAT.OLD."
        lda #>(TX_BASE + T_NOTE_KEPT_1)
        sta line3+1
        lda #<(TX_BASE + T_NOTE_KEPT_2)
        sta line4
        lda #>(TX_BASE + T_NOTE_KEPT_2)
        sta line4+1
@show:  lda #0
        sta verNew
        sta GU_HIB_OLD
        lda #<noteDlg
        sta r0L
        lda #>noteDlg
        sta r0H
        jmp Dialog

; SafeNote: "Safe start (CTRL held):" and what it means, once (bit 6).
SafeNote:
        lda GU_SAFE
        ora #$40
        sta GU_SAFE
        lda #<safeDlg
        sta r0L
        lda #>safeDlg
        sta r0H
        jmp Dialog

safeDlg:
        .byte DEF_DB_POS | 1
        .byte DBTXTSTR, TXT_LN_X, TXT_LN_1_Y + 6
        .word TX_BASE + T_SAFE_1
        .byte DBTXTSTR, TXT_LN_X, TXT_LN_2_Y + 6
        .word TX_BASE + T_SAFE_2
        .byte DBTXTSTR, TXT_LN_X, TXT_LN_3_Y + 6
        .word TX_BASE + T_SAFE_3
        .byte DBTXTSTR, TXT_LN_X, TXT_LN_3_Y + 22
        .word TX_BASE + T_SAFE_4
        .byte OK, DBI_X_2, DBI_Y_2
        .byte 0

; The dialog: four text lines (an unused one an empty string; line1 to
; line4 LINE_STEP bytes apart: StartNote clears them by index), and OK.
LINE_STEP       = 5
noteDlg:
        .byte DEF_DB_POS | 1
        .byte DBTXTSTR, TXT_LN_X, TXT_LN_1_Y + 6
line1:  .word Empty
        .byte DBTXTSTR, TXT_LN_X, TXT_LN_2_Y + 6
line2:  .word Empty
        .byte DBTXTSTR, TXT_LN_X, TXT_LN_3_Y + 6
line3:  .word Empty
        .byte DBTXTSTR, TXT_LN_X, TXT_LN_3_Y + 22
line4:  .word Empty
        .assert line4 - line1 = 3 * LINE_STEP, error, "note.s: the lines' spacing"
        .byte OK, DBI_X_2, DBI_Y_2
        .byte 0

ThisVer:        .byte VERSION_TEXT, 0
Empty:          .byte 0
