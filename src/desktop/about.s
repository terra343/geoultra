; GeoUltra Desktop: GeoUltra info, the About box (overlay 3, ovl.s;
; with the version note, note.s). Moved from ctxmenu.s (overlay 7) on
; 2026-12-10 to make room there for validate disk. Own code.

        .include "geos.inc"
        .include "desktop.inc"
        .include "texts.inc"
        .include "years.inc"

        .import TextR0          ; (errors.s; macro Picture)
        .import Dialog, FileEngine, Back
        .export Ov_About
Ov_About = About

guVersion       = $C0E2         ; GeoUltra's info block (kernal info.s):
guBuild         = $C0F5         ; major, minor; patch, then the build's
                                ; year (from 2000), month, day, hour,
                                ; minute
ANS_SPLASH      = 21            ; About: the splash button
LINE_B          = 32            ; About: the version line's room
ABOUT_Y         = 14            ; About: the first line's baseline
ABOUT_DY        = 11

        .segment "OV3"

; About (geos > GeoUltra info): the name, the version with the build's
; time stamp (vMAJOR.MINOR.PATCH-YYYYMMDD-HHMM, from the kernal's info
; block, as the Makefile set it), the release ("Beta 1") and the copyright;
; OK and "splash" (the boot splash from drive E, ShowSplash). The user,
; 2026-11-13.
About:  jsr GotoFirstMenu
        ldy #0
        lda #'v'
        jsr Put
        lda guVersion
        jsr PutNum8
        lda #'.'
        jsr Put
        lda guVersion+1
        jsr PutNum8
        lda #'.'
        jsr Put
        lda guBuild             ; (the patch)
        jsr PutNum8
        lda #'-'
        jsr Put
        lda #'2'
        jsr Put
        lda #'0'
        jsr Put
        ldx #1                  ; year, month, day: two digits each
@date:  stx tmpX2
        lda guBuild,x
        jsr Put2
        ldx tmpX2
        inx
        cpx #4
        bcc @date
        lda #'-'
        jsr Put
@time:  stx tmpX2               ; hour, minute
        lda guBuild,x
        jsr Put2
        ldx tmpX2
        inx
        cpx #6
        bcc @time
        lda #0
        jsr Put
.if !COLS80
        Picture SplashIcon, T_PIC_SPLASH
.endif
        lda #<aboutDlg
        sta r0L
        lda #>aboutDlg
        sta r0H
.if COLS80
        jmp Dialog              ; (no splash there: it is a VIC-II picture)
.else
        jsr Dialog
        lda sysDBData
        cmp #ANS_SPLASH
        beq ShowSplash
        rts
.endif

.if !COLS80
; SplashBtn (DBUSRICON): the dialog ended with ANS_SPLASH.
SplashBtn:
        lda #ANS_SPLASH
        sta sysDBData
        jmp RstrFrmDialogue

; ShowSplash: drive E's "GU Splash" (8000 bytes of bitmap, 1000 of colours,
; src/tools/splash.toml) straight onto the screen until a key or a
; click, then the desktop drawn again. A file that cannot be read: the
; desktop again at once.
ShowSplash:
        lda #<SplashPath
        sta r0L
        lda #>SplashPath
        sta r0H
        lda #FO_READ
        sta r2L
        lda #FE_OPEN
        jsr FileEngine
        sta handle              ; (A: the handle; txa would lose it)
        txa
        bne @back
        lda #<SCREEN_BASE
        ldx #>SCREEN_BASE
        ldy #<8000
        jsr ReadTo
        bne @close
        lda #<COLOR_MATRIX
        ldx #>COLOR_MATRIX
        ldy #<1000
        jsr ReadTo
@close: lda #FE_CLOSE           ; (its own error: nothing more to do)
        ldy handle
        jsr FileEngine
        jsr Unpress             ; (the press on the button: not the end)
@wait:
        jsr GetNextChar
        bne @back
        lda pressFlag
        and #MOUSE_BIT
        beq @wait
        jsr Unpress
        lda mouseData
        bmi @wait               ; (a release: on)
@back:  jmp Back

; ReadTo: FE_READ of the splash file into A/X, Y = the length's low byte
; (8000 or 1000: the high byte from the low one). Z set when it went well.
ReadTo: sta r1L
        stx r1H
        sty r2L
        lda #>8000
        cpy #<8000
        beq :+
        lda #>1000
:       sta r2H
        lda #FE_READ
        ldy handle
        jsr FileEngine
        txa
        rts
.endif

; Unpress: the mouse bit of pressFlag cleared (safe against the IRQ).
Unpress:
        php
        sei
        lda pressFlag
        and #$FF - MOUSE_BIT
        sta pressFlag
        plp
        rts

; Put: A into about at Y; Y on.
Put:    sta about,y
        iny
        rts

; PutStr: the zero-ended text at A/X into about at Y; Y on.
PutStr: sta r0L
        stx r0H
        sty tmpY2
        ldy #0
@c:     lda (r0),y
        beq @end
        sty tmpX
        ldy tmpY2
        sta about,y
        inc tmpY2
        ldy tmpX
        iny
        bne @c
@end:   ldy tmpY2
        rts

; Put2: A (0-99) with two digits; PutNum8: A; PutNum: A/X in decimal.
Put2:   cmp #10
        bcs PutNum8
        pha
        lda #'0'
        jsr Put
        pla
PutNum8:
        ldx #0
PutNum: jsr Digits              ; (keeps Y)
        ldx #0
@c:     lda digits,x
        beq @end
        jsr Put
        inx
        bne @c
@end:   rts

aboutDlg:
        .byte DEF_DB_POS | 1
        .byte DBTXTSTR, TXT_LN_X, ABOUT_Y
        .word NameText
        .byte DBTXTSTR, TXT_LN_X, ABOUT_Y + ABOUT_DY
        .word about
        .byte DBTXTSTR, TXT_LN_X, ABOUT_Y + 2 * ABOUT_DY
        .word DevText
        .byte DBTXTSTR, TXT_LN_X, ABOUT_Y + 7 * ABOUT_DY / 2
        .word ByText
        .byte DBTXTSTR, TXT_LN_X, ABOUT_Y + 9 * ABOUT_DY / 2
        .word SiteText
        .byte OK, DBI_X_0, DBI_Y_2
.if !COLS80
        .byte DBUSRICON, DBI_X_2, DBI_Y_2
        .word splashRec
.endif
        .byte 0
.if !COLS80
splashRec:
        .word SplashIcon
        .byte 0, 0, 6, 16
        .word SplashBtn
.endif

NameText:       .byte BOLDON, "GeoUltra", PLAINTEXT, 0
DevText:        .byte "Beta 6", 0     ; (the release: "Beta 4", none at 1.0)
ByText:         .byte "(C) ", YEARS, " Xander Mol", 0 ; (years.inc: Makefile)
SiteText:       .byte "idreamtin8bits", 0
.if !COLS80
SplashPath:     .byte "/e/GU Splash", 0

SplashIcon:     .res PIC_ROOM   ; (ShowAbout: from the language's table)
.endif

        .include "digits.inc"

; Scratch (overlay data, fetched anew with the overlay)
numL:   .res 1
numH:   .res 1
tmpX:   .res 1
tmpY:   .res 1
lead:   .res 1
digit:  .res 1
digits: .res 6
about:  .res LINE_B             ; About's version line
tmpX2:  .res 1
tmpY2:  .res 1
.if !COLS80
handle: .res 1                  ; ShowSplash: the file
.endif
