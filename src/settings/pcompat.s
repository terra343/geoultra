; GeoUltra Settings: the Compatibility page (overlay 1, ovl.s; the user's
; decision of 2026-12-10: the Programs group's first tab; docs/design/
; SETTINGS.md). What helps old programs run, as [system] keys the kernal
; reads at the start (mount.s): the year-2000 correction (y2k=off turns
; it off), the backup copy at the first write-back (backup=off) and the
; protection bypass for licensed copies (protection=bypass, bypass.s;
; moved here from the Serials page, its disclaimer with it). All from
; the next fresh start. Install mode (the user, 2026-12-11; bypass.s):
; on at once, until the next fresh start, never in SETTINGS.INI; its
; state asked from the kernal (FE_INSTALL). Also the Language page (the System group): the
; programs' character set (charset=de, #32; from the System page).
; Own design and code.

        .include "geos.inc"
        .include "settings.inc"
        .include "engine.inc"

        .import ChoiceDraw, ChoicePress, IniFind, Plain, FileEngine
        .export Ov_CompatDraw, Ov_CompatPress, Ov_LangDraw, Ov_LangPress

        .segment "OV1"

ROW0            = PAGE_TOP + 20 ; the rows' baselines
DY              = 20
COL1            = 172
COL2            = 236
BK_SMALL        = 212           ; the backup row's three options
BK_ALL          = 290
INST_Y          = ROW0 + 3 * DY ; install mode's row (not an INI key)
NOTE_Y          = ROW0 + 4 * DY - 3 ; the notes and the disclaimer
NOTE_X          = PAGE_LEFT + 2
BOX             = 7             ; (as choice.s: a box, its text after it)
TEXT_DX         = 11
        .assert NOTE_Y + 50 <= PAGE_BOTTOM, error, "pcompat.s: the notes below the page"

; Ov_CompatDraw: the rows, install mode's row, then the notes (the start
; they take effect at, the bypass's disclaimer, install mode's).
Ov_CompatDraw:
        lda #<Rows
        ldx #>Rows
        jsr ChoiceDraw
        jsr InstDraw
        ldx #0
@note:  stx at
        lda NoteLo,x
        sta r0L
        lda NoteHi,x
        sta r0H
        lda #<NOTE_X
        sta r11L
        lda #>NOTE_X
        sta r11H
        lda NoteY,x
        sta r1H
        jsr PutString
        ldx at
        inx
        cpx #NOTES_N
        bcc @note
        rts

; Ov_CompatPress: a click on the rows; the bypass switched on: the
; disclaimer (as the Serials page had it).
Ov_CompatPress:
        jsr InstPress
        bcc @end
        jsr Bypass
        sta wasOn
        lda #<Rows
        ldx #>Rows
        jsr ChoicePress
        jsr Bypass
        bit wasOn
        bmi @end
        tax
        bpl @end
        lda #<DiscDlg
        ldx #>DiscDlg
        jmp Plain
@end:   rts

; InstDraw: install mode's row: its label, "off" and "on" with their
; boxes, the one in force filled (FE_INSTALL asked).
InstDraw:
        lda #<LInst
        sta r0L
        lda #>LInst
        sta r0H
        lda #<NOTE_X
        sta r11L
        lda #>NOTE_X
        sta r11H
        lda #INST_Y
        sta r1H
        jsr PutString
        ldx #0
@opt:   stx at
        lda OptLo,x
        sta r0L
        lda OptHi,x
        sta r0H
        lda OptX,x
        clc
        adc #TEXT_DX
        sta r11L
        lda #0
        adc #0
        sta r11H
        lda #INST_Y
        sta r1H
        jsr PutString
        ldx at
        inx
        cpx #2
        bcc @opt
; InstBoxes: the two boxes, the one in force filled.
InstBoxes:
        lda #$FF                ; (asked)
        sta r0L
        lda #FE_INSTALL
        jsr FileEngine
        lda r0L
        cpx #0                  ; (a build without the bypass module,
        beq :+                  ; BYPASS=0: no install mode, r0L left
        lda #0                  ; as it was: off)
:       asl                     ; (bit 7: on, the second box)
        lda #0
        rol
        sta inForce
        ldx #0
@box:   stx at
        lda #INST_Y - BOX + 1
        sta r2L
        lda #INST_Y
        sta r2H
        lda OptX,x
        sta r3L
        clc
        adc #BOX - 1
        sta r4L
        lda #0
        sta r3H
        sta r4H
        jsr SetPattern
        jsr Rectangle
        lda #$FF
        jsr FrameRectangle
        ldx at
        cpx inForce
        bne @next
        inc r2L
        inc r2L
        dec r2H
        dec r2H
        inc r3L
        inc r3L
        dec r4L
        dec r4L
        lda #1
        jsr SetPattern
        jsr Rectangle
@next:  ldx at
        inx
        cpx #2
        bcc @box
        rts

; InstPress: a click on install mode's row: C clear (handled; on: its
; note in a box first), else C set (another row's).
InstPress:
        lda #INST_Y + 2         ; the row's band: baseline - 9 to + 2
        cmp mouseYPos
        bcc @other
        sbc #11
        cmp mouseYPos
        bcs @other
        lda mouseXPos+1         ; (both options in the first 256 pixels)
        bne @on
        lda mouseXPos
        cmp #COL1
        bcc @done               ; (left of "off")
        cmp #COL2
        bcs @on
        lda #0                  ; off
        beq @set
@on:    lda #1
@set:   sta r0L
        lda #FE_INSTALL
        jsr FileEngine
        jsr InstBoxes
        lda inForce
        beq @done
        lda #<InstDlg
        ldx #>InstDlg
        jsr Plain
@done:  clc
        rts
@other: sec
        rts

; Ov_LangDraw, Ov_LangPress: the Language page (the System group's
; fourth tab; docs/design/LOCALISATION.md, the user's decisions of
; 2026-12-23): GeoUltra's own language, the programs' character set
; (charset=de, #32), how dates and numbers are shown.
; "Deutsch" is in German on purpose: found by who reads no English.
Ov_LangDraw:
        lda #<LangRows
        ldx #>LangRows
        jsr ChoiceDraw
        ldx #LNOTES - 1
@note:  stx at
        lda LNoteLo,x
        sta r0L
        lda LNoteHi,x
        sta r0H
        lda LNoteY,x
        sta r1H
        lda #<NOTE_X            ; (PutString moves r11 past 255: both bytes)
        sta r11L
        lda #>NOTE_X
        sta r11H
        jsr PutString
        ldx at
        dex
        bpl @note
        rts
Ov_LangPress:
        lda #<LangRows
        ldx #>LangRows
        jmp ChoicePress

LCOL2           = 248
LIST            = $80           ; (choice.s ROW_LIST)
LangRows:
        .byte 4
        .byte ROW0                      ; GeoUltra's own texts (#33; the packs
        .word LLang, SSystem, KLang     ; of 1.1 come into this list)
        .byte 2, LIST
        .word COL1, TEnglish, 0
        .word COL1, TDeutsch, VGerman
        .byte ROW0 + DY                 ; programs' characters (#32)
        .word LChar, SSystem, KChar
        .byte 2, LIST
        .word COL1, TEnglish, 0
        .word COL1, TGerman, VGerman
        .byte ROW0 + 2 * DY             ; dates
        .word LDates, SSystem, KDates
        .byte 4, LIST
        .word COL1, TDName, 0
        .word COL1, TDDot, VDot
        .word COL1, TDIso, VIso
        .word COL1, TDUs, VUs
        .byte ROW0 + 3 * DY             ; the sign in 1.5
        .word LNumbers, SSystem, KDecimal
        .byte 2, 0
        .word COL1, TNPoint, 0
        .word LCOL2, TNComma, VComma
LNOTE           = ROW0 + 4 * DY + 4
LNOTES          = 3
        .assert LNOTE + 22 <= PAGE_BOTTOM, error, "pcompat.s: the Language page's notes below the page"
LNoteLo:        .byte <LNote1, <LNote2, <LNote3
LNoteHi:        .byte >LNote1, >LNote2, >LNote3
LNoteY:         .byte LNOTE, LNOTE + 11, LNOTE + 22

; Bypass: A = $80 when [system] protection=bypass, else 0.
Bypass: lda #<SSystem
        sta r0L
        lda #>SSystem
        sta r0H
        lda #<KProt
        sta r1L
        lda #>KProt
        sta r1H
        jsr IniFind
        bcs @off
        ldy #5                  ; "bypass" (any case)
@c:     lda (r2),y
        ora #$20
        cmp VBypass,y
        bne @off
        dey
        bpl @c
        lda #$80
        rts
@off:   lda #0
        rts

Rows:   .byte 3
        .byte ROW0                      ; the year-2000 correction (y2k.s)
        .word LY2k, SSystem, KY2k
        .byte 2, 0
        .word COL1, TOn, 0
        .word COL2, TOff, VOff
        .byte ROW0 + DY                 ; the backup copy (writeback.s; the
        .word LBackup, SSystem, KBackup ; user, 2026-12-11: none, images up
        .byte 3, 1                      ; to 2 MB (the default, no key), all)
        .word COL1, TNone, VOff
        .word BK_SMALL, TSmall, 0
        .word BK_ALL, TAll, VAll
        .byte ROW0 + 2 * DY             ; the protection bypass (bypass.s)
        .word LBypass, SSystem, KProt
        .byte 2, 0
        .word COL1, TOff, 0
        .word COL2, TOn, VBypass

NOTES_N         = 5
NoteLo: .byte <Note1, <Note2, <Disc1, <Disc2, <INote
NoteHi: .byte >Note1, >Note2, >Disc1, >Disc2, >INote
NoteY:  .byte NOTE_Y, NOTE_Y + 11, NOTE_Y + 25, NOTE_Y + 36, NOTE_Y + 50
Note1:  .byte "The first three: from the next", 0
Note2:  .byte "fresh start.", 0
INote:  .byte "Install: now, until the next start.", 0
LNote1: .byte "Language and programs: from the next", 0
LNote2: .byte "fresh start. Programs in German: German", 0
LNote3: .byte "GEOS's keyboard and umlauts.", 0
Disc1:  .byte "Bypass: for applications you own a", 0
Disc2:  .byte "licensed copy of; your responsibility.", 0
DiscDlg:                        ; (DESIGN.md's wording, the user's of
        .byte DEF_DB_POS | 1    ; 2026-10-29; as the Serials page had it)
        .byte DBTXTSTR, TXT_LN_X, 16
        .word DiscA
        .byte DBTXTSTR, TXT_LN_X, 28
        .word DiscB
        .byte DBTXTSTR, TXT_LN_X, 40
        .word DiscC
        .byte DBTXTSTR, TXT_LN_X, 52
        .word DiscD
        .byte OK, DBI_X_2, DBI_Y_2
        .byte 0
DiscA:  .byte "For applications you own a", 0
DiscB:  .byte "licensed copy of. GEOS software", 0
DiscC:  .byte "is still under copyright; use is", 0
DiscD:  .byte "your own responsibility.", 0

LY2k:           .byte "Year 2000", 0
LBackup:        .byte "Backup copy", 0
LChar:          .byte "Programs", 0
LLang:          .byte "GeoUltra", 0
LDates:         .byte "Dates", 0
LNumbers:       .byte "Numbers", 0
TDeutsch:       .byte "Deutsch", 0
TDName:         .byte "12 Nov 1986", 0
TDDot:          .byte "12.11.1986", 0
TDIso:          .byte "1986-11-12", 0
TDUs:           .byte "11/12/1986", 0
TNPoint:        .byte "1.5", 0
TNComma:        .byte "1,5", 0
KLang:          .byte "language", 0
KDates:         .byte "dates", 0
KDecimal:       .byte "decimal", 0
VDot:           .byte "dot", 0
VIso:           .byte "iso", 0
VUs:            .byte "us", 0
VComma:         .byte "comma", 0
LBypass:        .byte "Bypass", 0
LInst:          .byte "Install", 0
OptX:           .byte COL1, COL2
        .assert COL2 + BOX < 256, error, "pcompat.s: install's options in the first 256 pixels"
OptLo:          .byte <TOff, <TOn
OptHi:          .byte >TOff, >TOn
InstDlg:                        ; install mode on: what it is for
        .byte DEF_DB_POS | 1
        .byte DBTXTSTR, TXT_LN_X, 16
        .word InstA
        .byte DBTXTSTR, TXT_LN_X, 28
        .word InstB
        .byte DBTXTSTR, TXT_LN_X, 40
        .word InstC
        .byte DBTXTSTR, TXT_LN_X, 52
        .word InstD
        .byte OK, DBI_X_2, DBI_Y_2
        .byte 0
InstA:  .byte "Only for installing programs from", 0
InstB:  .byte "their original disk images (D64).", 0
InstC:  .byte "Start GeoUltra afresh afterwards;", 0
InstD:  .byte "see the manual before normal work.", 0
TOn:            .byte "on", 0
TOff:           .byte "off", 0
TNone:          .byte "none", 0
TSmall:         .byte "small images", 0
TAll:           .byte "all", 0
VAll:           .byte "all", 0
TEnglish:       .byte "English", 0
TGerman:        .byte "German", 0
VOff:           .byte "off", 0
VGerman:        .byte "de", 0
VBypass:        .byte "bypass", 0
SSystem:        .byte "system", 0
KY2k:           .byte "y2k", 0
KBackup:        .byte "backup", 0
KChar:          .byte "charset", 0
KProt:          .byte "protection", 0
at:             .byte 0
wasOn:          .byte 0
inForce:        .byte 0
