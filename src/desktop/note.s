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

        .import Dialog, verNew, oldVer, Arrow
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
        lda #<Updated           ; "GeoUltra was updated"
        sta line1
        lda #>Updated
        sta line1+1
        lda #<upBuf             ; "from OLD to NEW."
        sta line2
        lda #>upBuf
        sta line2+1
        ldy #0
        ldx #0
@f:     lda From,x
        beq @old
        sta upBuf,y
        iny
        inx
        bne @f
@old:   ldx #0
@o:     lda oldVer,x
        beq @to
        sta upBuf,y
        iny
        inx
        cpx #VER_MAX
        bcc @o
@to:    ldx #0
@t:     lda ToNew,x
        sta upBuf,y
        beq @hib
        iny
        inx
        bne @t
@hib:   bit GU_HIB_OLD
        bpl @show
        lda #<Kept1             ; "A session of another build"
        sta line3               ; "is kept as HIBERNAT.OLD."
        lda #>Kept1
        sta line3+1
        lda #<Kept2
        sta line4
        lda #>Kept2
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
        .word Safe1
        .byte DBTXTSTR, TXT_LN_X, TXT_LN_2_Y + 6
        .word Safe2
        .byte DBTXTSTR, TXT_LN_X, TXT_LN_3_Y + 6
        .word Safe3
        .byte DBTXTSTR, TXT_LN_X, TXT_LN_3_Y + 22
        .word Safe4
        .byte OK, DBI_X_2, DBI_Y_2
        .byte 0
Safe1:          .byte "Safe start (CTRL held):", 0
Safe2:          .byte "this session uses the", 0
Safe3:          .byte "defaults. Fix the settings", 0
Safe4:          .byte "in Settings, then restart.", 0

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

Updated:        .byte "GeoUltra was updated", 0
From:           .byte "from ", 0         ; (then oldVer and ToNew)
ToNew:          .byte " to ", VERSION_TEXT, ".", 0
Kept1:          .byte "A session of another build", 0
Kept2:          .byte "is kept as HIBERNAT.OLD.", 0
Empty:          .byte 0
upBuf:          .res 5 + VER_MAX + 4 + .strlen(VERSION_TEXT) + 2 ; ("from ", oldVer,
                                ; " to ", this version, ".", 0)
