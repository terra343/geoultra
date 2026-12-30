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
        .include "texts.inc"
        .include "engine.inc"

        .import ChoiceDraw, ChoicePress, IniFind, Plain, FileEngine, Notes, dirty, langNew, newFormats
        .import choiceRow, sel, Choose, DrawPage, Ask2
        .export Ov_CompatDraw, Ov_CompatPress, Ov_LangDraw, Ov_LangPress, Ov_FreshAsk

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
DLG_X           = DEF_DB_LEFT + TXT_LN_X ; a dialogue box's text (Notes)
DLG_Y           = DEF_DB_TOP + 16
DLG_W           = DEF_DB_RIGHT - DLG_X - 5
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
        lda #<CompatNotes
        ldx #>CompatNotes
        jmp Notes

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
        lda #<(TX_BASE + T_CMP_INSTALL)
        sta r0L
        lda #>(TX_BASE + T_CMP_INSTALL)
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
; The languages: English, German and each pack in the home folder's lang
; (Scan, once for each time this overlay is fetched: its places in LangRows
; are empty then). The list has each language in that language ("English",
; "Deutsch": not translated), found by who reads no other; a pack that is not
; in PackNames by its file's name. Another language sets the other rows as
; well (Ov_LangPress, Follow).
R_PROG          = 0             ; LangRows' rows (the language the last one:
R_DATES         = 1             ; its options vary)
R_NUMBERS       = 2
R_TIME          = 3
R_LANG          = 4
Ov_LangDraw:
        lda scanned
        bne :+
        inc scanned
        jsr Scan
:
        lda #<LangRows
        ldx #>LangRows
        jsr ChoiceDraw
        lda #<LangNotes
        ldx #>LangNotes
        jmp Notes
Ov_LangPress:
        lda dirty               ; (a change here: asked for a fresh start
        pha                     ; once it is saved, Ov_FreshAsk)
        lda #0
        sta dirty
        lda sel + R_LANG
        sta langOpt
        lda sel + R_PROG
        sta progOpt
        lda #<LangRows
        ldx #>LangRows
        jsr ChoicePress
        lda dirty
        beq @same
        lda sel + R_PROG
        cmp progOpt
        beq :+
        jsr Fresh
:       lda sel + R_LANG        ; another language: programs, dates and
        cmp langOpt             ; numbers as it has them (the user,
        beq @formats            ; 2026-12-24); each can be changed after it.
        sta langOpt             ; (Not by `row`: the page drawn after a
        jsr Fresh               ; list's choice has changed it.)
        ldx langOpt
        lda dateOf,x
        sta langDate
        cpx #1                  ; numbers: a comma, but for English
        lda #0
        rol a
        sta langNumber
        ldy #0                  ; programs: German's characters with German
        cpx #1
        bne :+
        iny
:       tya
        ldx #R_PROG
        jsr Follow
        lda langDate
        ldx #R_DATES
        jsr Follow
        lda langNumber
        ldx #R_NUMBERS
        jsr Follow
        lda #0                  ; (24 hours: every language so far)
        ldx #R_TIME
        jsr Follow
        jsr DrawPage
@formats:                       ; dates, numbers and time as chosen, for
        lda sel + R_DATES       ; Ov_FreshAsk (the options in the order of
        sta newFormats          ; guDates' values)
        ldx #'.'
        lda sel + R_NUMBERS
        beq :+
        ldx #','
:       stx newFormats + 1
        lda sel + R_TIME
        lsr a
        lda #0
        ror a
        sta newFormats + 2
        lda #NEW_FORMATS
        jsr Mark
@same:  pla
        ora dirty
        sta dirty
        rts
; Follow: option A of row X in force.
Follow: stx choiceRow
        jmp Choose

; Scan: the packs of the folder lang into LangRows (langCount, their option's
; text and value) and dateOf. Without one, or a home folder: none. Destroys
; A, X, Y, r0-r3.
Scan:   lda #<entry
        sta r1L
        lda #>entry
        sta r1H
        lda #FE_HOME
        jsr FileEngine
        cpx #1
        bcs @end
        lda #<entry
        sta r0L
        lda #>entry
        sta r0H
        ldy #$FF
@e:     iny
        lda entry,y
        bne @e
        ldx #$FF
@add:   inx
        lda SFolder,x
        sta entry,y
        iny
        cmp #0
        bne @add
        lda #FE_OPENDIR
        jsr FileEngine
        sta handle
        txa
        bne @end
@read:  lda langCount
        cmp #LANGS_MAX
        bcs @close
        lda #<info
        sta r1L
        lda #>info
        sta r1H
        lda #<entry
        sta r2L
        lda #>entry
        sta r2H
        lda #0
        sta r3L
        sta r3H
        lda #FE_READDIR
        ldy handle
        jsr FileEngine
        txa
        bne @close
        jsr Pack
        jmp @read
@close: lda #FE_CLOSE
        ldy handle
        jsr FileEngine
@end:   rts

; Pack: `entry`, when it is "name.gul" with letters only (2 to CODE_LEN - 1),
; as the next option. Destroys A, X, Y, r0, r1.
Pack:   ldy #0
@name:  lda entry,y
        ora #$20
        cmp #'a'
        bcc @ext
        cmp #'z' + 1
        bcs @end
        sta entry,y
        iny
        cpy #CODE_LEN
        bcc @name
@end:   rts
@ext:   cpy #2
        bcc @end
        sty nameLen
        ldx #0
@x:     lda entry,y
        ora #$20                ; (the "." has the bit; its zero: $20)
        cmp SExt,x
        bne @end
        iny
        inx
        cpx #EXT_LEN
        bne @x
        ldy nameLen
        lda #0
        sta entry,y
        ldx langCount           ; r1 = its value's place: codes + 8 * count
        txa
        asl a
        asl a
        asl a
        .assert CODE_LEN = 8 && LANGS_MAX <= 32, error, "pcompat.s: Pack"
        clc
        adc #<codes
        sta r1L
        lda #>codes
        adc #0
        sta r1H
        ldy #CODE_LEN - 1
@c:     lda entry,y
        sta (r1),y
        dey
        bpl @c
        txa                     ; r0 = its option: 6 bytes each
        asl a
        sta r0L
        asl a
        adc r0L
        adc #<LangOpts
        sta r0L
        lda #>LangOpts
        adc #0
        sta r0H
        lda #1                  ; (dates: 12.11.1986)
        sta dateOf,x
        ldy #2                  ; the text: its code, the value too
        lda r1L
        sta (r0),y
        ldy #4
        sta (r0),y
        lda r1H
        iny
        sta (r0),y
        ldy #3
        sta (r0),y
        ldx #0                  ; or its name, when it is known here
@known: lda PackNames,x
        beq @done
        cmp entry
        bne @no
        lda PackNames + 1,x
        cmp entry + 1
        bne @no
        lda entry + 2
        bne @no
        ldy #2
        lda PackNames + 2,x
        sta (r0),y
        iny
        lda PackNames + 3,x
        sta (r0),y
        lda PackNames + 4,x
        ldx langCount
        sta dateOf,x
        bpl @done               ; (always)
@no:    txa
        clc
        adc #5
        tax
        bne @known              ; (always)
@done:  inc langCount
        rts

LANGS_MAX       = 11            ; the list's languages, the first two GeoUltra's own
CODE_LEN        = 8
; code, name, its option of the dates (LangRows). (Francais, Espanol: the
; system font has the letters only while that language is in use.)
PackNames:
        .byte "nl"
        .addr TDutch
        .byte 1
        .byte "fr"
        .addr TFrench
        .byte 1
        .byte "sv"
        .addr TSwedish
        .byte 2
        .byte "es"
        .addr TSpanish
        .byte 1
        .byte "it"
        .addr TItalian
        .byte 1
        .byte "da"
        .addr TDanish
        .byte 1
        .byte "no"
        .addr TNorwegian
        .byte 1
        .byte "fi"
        .addr TFinnish
        .byte 1
        .byte "pl"
        .addr TPolish
        .byte 1
        .byte 0
TDutch:         .byte "Nederlands", 0
TFrench:        .byte "Francais", 0
TSwedish:       .byte "Svenska", 0
TSpanish:       .byte "Espanol", 0
TItalian:       .byte "Italiano", 0
TDanish:        .byte "Dansk", 0
TNorwegian:     .byte "Norsk", 0
TFinnish:       .byte "Suomi", 0
TPolish:        .byte "Polski", 0
SFolder:        .byte "lang", 0
SExt:           .byte ".gul", $20
EXT_LEN         = * - SExt
dateOf:         .byte 0, 1
                .res LANGS_MAX - 2
codes:          .res LANGS_MAX * CODE_LEN
scanned:        .byte 0         ; (0 again whenever the overlay is fetched)
nameLen:        .byte 0
handle:         .byte 0
langDate:       .byte 0
langNumber:     .byte 0
entry:          .res FE_LONG_MAX + 8 ; a path, a folder entry's name
info:           .res FE_INFO_LEN

; Fresh, Mark: langNew gets NEW_LANG, or A.
Fresh:  lda #NEW_LANG
Mark:   ora langNew
        sta langNew
        rts
NEW_LANG        = $01           ; langNew: only after a fresh start
NEW_FORMATS     = $80           ; newFormats, in use as soon as saved
GU_FORMATS      = $C0EE         ; the info block's guDates, guDecimal, guHours
langOpt:        .byte 0
progOpt:        .byte 0

; Ov_FreshAsk (settings.s DoOk, DoSave: SETTINGS.INI written): another date,
; number or time format is in use at once (the user's hand test,
; 2026-12-24); another language or character set: "Reboot fresh now?" (the
; user, 2026-12-24: a plain reboot brings the session back in the old
; language). Yes: a fresh start, as geos > GeoUltra > reboot fresh.
; Asked while any page is shown, and drawing it anew fetches that page's
; overlay over this one: so Ask2, not Plain, and DrawPage as the last call.
Ov_FreshAsk:
        lda langNew
        bpl @ask
        ldx #2
:       lda newFormats,x
        sta GU_FORMATS,x
        dex
        bpl :-
@ask:   lda langNew
        ldx #0
        stx langNew
        and #NEW_LANG
        beq @end
        lda #<FreshDlg
        ldx #>FreshDlg
        jsr Ask2
        cmp #YES
        bne @draw
        ldy #0
        lda #FE_REBOOT
        jsr FileEngine          ; (back only with an error: a drive that
        lda #<BadDlg            ; could not be written back)
        ldx #>BadDlg
        jsr Ask2
@draw:  jmp DrawPage
@end:   rts

BadDlg: .byte DEF_DB_POS | 1
        .byte DBTXTSTR, TXT_LN_X, TXT_LN_1_Y + 6
        .word TX_BASE + T_LANG_FRESH_BAD
        .byte OK, DBI_X_0, DBI_Y_2
        .byte 0

FreshDlg:
        .byte DEF_DB_POS | 1
        .byte DBTXTSTR, TXT_LN_X, TXT_LN_1_Y + 6
        .word TX_BASE + T_LANG_FRESH_1
        .byte DBTXTSTR, TXT_LN_X, TXT_LN_2_Y + 6
        .word TX_BASE + T_LANG_FRESH_2
        .byte DBTXTSTR, TXT_LN_X, TXT_LN_3_Y + 6
        .word TX_BASE + T_FRESH_2
        .byte YES, DBI_X_0, DBI_Y_2
        .byte NO, DBI_X_2, DBI_Y_2
        .byte 0

LCOL2           = 248
LIST            = $80           ; (choice.s ROW_LIST)
LangRows:
        .byte 5
        .byte ROW0 + DY                 ; programs' characters (#32)
        .word TX_BASE + T_LANG_PROGRAMS, SSystem, KChar
        .byte 2, LIST
        .word COL1, TEnglish, 0
        .word COL1, TDeutsch, VGerman
        .byte ROW0 + 2 * DY             ; dates
        .word TX_BASE + T_LANG_DATES, SSystem, KDates
        .byte 4, LIST
        .word COL1, TX_BASE + T_LANG_DATE_NAME, 0
        .word COL1, TDDot, VDot
        .word COL1, TDIso, VIso
        .word COL1, TDUs, VUs
        .byte ROW0 + 3 * DY             ; the sign in 1.5
        .word TX_BASE + T_LANG_NUMBERS, SSystem, KDecimal
        .byte 2, 0
        .word COL1, TNPoint, 0
        .word LCOL2, TNComma, VComma
        .byte ROW0 + 4 * DY             ; the time of day (the user, 2026-12-24)
        .word TX_BASE + T_LANG_TIME, SSystem, KHours
        .byte 2, 0
        .word COL1, TX_BASE + T_LANG_24, 0
        .word LCOL2, TX_BASE + T_LANG_12, V12
        .byte ROW0                      ; GeoUltra's own texts (#33; the last
        .word LLang, SSystem, KLang     ; one: Scan adds the packs)
langCount:
        .byte 2, LIST
LangOpts:
        .word COL1, TEnglish, 0
        .word COL1, TDeutsch, VGerman
        .repeat LANGS_MAX - 2
        .word COL1, 0, 0
        .endrepeat
        .assert ROW0 + 4 + 12 * LANGS_MAX < PAGE_CLEAR, error, "pcompat.s: the open list below what DrawPage clears"
LNOTE           = ROW0 + 5 * DY + 4
        .assert LNOTE + 22 <= PAGE_BOTTOM, error, "pcompat.s: the Language page's notes below the page"
LangNotes:
        .byte NOTE_X, LNOTE, 11, 3
        .byte 190
        .word NOTE_MORE | T_LANG_NOTE, T_LANG_NOTE2
        .byte 0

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
        .word TX_BASE + T_CMP_Y2K, SSystem, KY2k
        .byte 2, 0
        .word COL1, TX_BASE + T_CMP_ON, 0
        .word COL2, TX_BASE + T_CMP_OFF, VOff
        .byte ROW0 + DY                 ; the backup copy (writeback.s; the
        .word TX_BASE + T_CMP_BACKUP, SSystem, KBackup ; user, 2026-12-11: none, images up
        .byte 3, 1                      ; to 2 MB (the default, no key), all)
        .word COL1, TX_BASE + T_CMP_NONE, VOff
        .word BK_SMALL, TX_BASE + T_CMP_SMALL, 0
        .word BK_ALL, TX_BASE + T_CMP_ALL, VAll
        .byte ROW0 + 2 * DY             ; the protection bypass (bypass.s)
        .word TX_BASE + T_CMP_BYPASS, SSystem, KProt
        .byte 2, 0
        .word COL1, TX_BASE + T_CMP_OFF, 0
        .word COL2, TX_BASE + T_CMP_ON, VBypass

CompatNotes:                    ; (Notes: x, baseline, pitch, gap; widths)
        .byte NOTE_X, NOTE_Y, 11, 3
        .byte 150
        .word T_CMP_NOTE_START
        .byte 190
        .word NOTE_MORE | T_CMP_NOTE_BYPASS, T_CMP_NOTE_BYPASS2
        .byte PAGE_WIDTH
        .word T_CMP_NOTE_INSTALL
        .byte 0
DiscDlg:                        ; (DESIGN.md's wording, the user's of
        .byte DEF_DB_POS | 1    ; 2026-10-29; as the Serials page had it)
        .byte DB_USR_ROUT
        .word DiscText
        .byte OK, DBI_X_2, DBI_Y_2
        .byte 0
DiscText:                       ; (the dialogue box's lines: Notes)
        lda #<DiscNotes
        ldx #>DiscNotes
        jmp Notes
DiscNotes:
        .byte DLG_X, DLG_Y, 12, 0
        .byte 150
        .word NOTE_MORE | T_CMP_DISCLAIMER, NOTE_MORE | T_CMP_DISCLAIMER2, T_CMP_DISCLAIMER3
        .byte 0

.if COLS80
        .export LLang           ; (help.s)
.endif
LLang:          .byte "GeoUltra", 0
TDeutsch:       .byte "Deutsch", 0
TDDot:          .byte "12.11.1986", 0
TDIso:          .byte "1986-11-12", 0
TDUs:           .byte "11/12/1986", 0
TNPoint:        .byte "1.5", 0
TNComma:        .byte "1,5", 0
KLang:          .byte "language", 0
KDates:         .byte "dates", 0
KHours:         .byte "hours", 0
V12:            .byte "12", 0
KDecimal:       .byte "decimal", 0
VDot:           .byte "dot", 0
VIso:           .byte "iso", 0
VUs:            .byte "us", 0
VComma:         .byte "comma", 0
OptX:           .byte COL1, COL2
        .assert COL2 + BOX < 256, error, "pcompat.s: install's options in the first 256 pixels"
OptLo:          .byte <(TX_BASE + T_CMP_OFF), <(TX_BASE + T_CMP_ON)
OptHi:          .byte >(TX_BASE + T_CMP_OFF), >(TX_BASE + T_CMP_ON)
InstDlg:                        ; install mode on: what it is for
        .byte DEF_DB_POS | 1
        .byte DB_USR_ROUT
        .word InstText
        .byte OK, DBI_X_2, DBI_Y_2
        .byte 0
InstText:
        lda #<InstNotes
        ldx #>InstNotes
        jmp Notes
InstNotes:
        .byte DLG_X, DLG_Y, 12, 0
        .byte DLG_W - 4
        .word NOTE_MORE | T_CMP_INST_FOR, T_CMP_INST_FOR2
        .byte DLG_W
        .word T_CMP_INST_AFTER
        .byte DLG_W
        .word T_CMP_INST_MANUAL
        .byte 0
VAll:           .byte "all", 0
TEnglish:       .byte "English", 0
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
