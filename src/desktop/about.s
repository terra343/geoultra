; GeoUltra Desktop: GeoUltra info, the About box (overlay 3, ovl.s;
; with the version note, note.s). Moved from ctxmenu.s (overlay 7) on
; 2026-12-10 to make room there for validate disk. Own code.

        .include "geos.inc"
        .include "desktop.inc"
        .include "texts.inc"
        .include "years.inc"

        .import TextR0          ; (errors.s; macro Picture)
        .import Dialog, FileEngine, Back
        .import RunE, appName, docShort, docDrive ; (open.s)
        .export Ov_About
Ov_About = About

guVersion       = $C0E2         ; GeoUltra's info block (kernal info.s):
guBuild         = $C0F5         ; major, minor; patch, then the build's
                                ; year (from 2000), month, day, hour,
                                ; minute
.if COLS80
vdcClrMode      = $88BE         ; GEOS 128: the colour mode, 0 none
ColorRectangle  = $C2FB
KBitmapUp       = $C142         ; (the kernal's: wide.s BitmapUp doubles)
.endif
ANS_SPLASH      = 21            ; About: the splash button
ANS_SYSTEM      = 22            ; and the system button
LINE_B          = 32            ; About: the version line's room
DBI_X_1         = 9             ; (between DBI_X_0 and DBI_X_2)
ABOUT_Y         = 14            ; About: the first line's baseline
ABOUT_DY        = 11

        .segment "OV3"

; About (geos > GeoUltra info): the name, the version with the build's
; time stamp (vMAJOR.MINOR.PATCH-YYYYMMDD-HHMM, from the kernal's info
; block, as the Makefile set it), the release ("Beta 1") and the copyright;
; OK, "system" (GU System on drive E, src/tools/gusystem.s: the system at a
; glance, #162) and "splash" (the boot splash from drive E, ShowSplash). The user,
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
        Picture SplashIcon, T_PIC_SPLASH
        Picture SystemIcon, T_PIC_SYSTEM
        lda #<aboutDlg
        sta r0L
        lda #>aboutDlg
        sta r0H
        jsr Dialog
        lda sysDBData
        cmp #ANS_SPLASH
        beq ShowSplash
        cmp #ANS_SYSTEM
        beq :+
        rts
:       ldx #SystemEnd - SystemName - 1
@name:  lda SystemName,x
        sta appName,x
        dex
        bpl @name
        lda #0                  ; (no document)
        sta docShort
        lda #8
        sta docDrive
        jmp RunE                ; (the core's: this overlay may go)

; SplashBtn, SystemBtn (DBUSRICON): the dialog ended with ANS_SPLASH, ANS_SYSTEM.
SplashBtn:
        lda #ANS_SPLASH
        bne Answer              ; (always)
SystemBtn:
        lda #ANS_SYSTEM
Answer: sta sysDBData
        jmp RstrFrmDialogue

; ShowSplash: drive E's "GU Splash" (8000 bytes of bitmap, 1000 of colours,
; src/tools/splash.toml) straight onto the screen until a key or a
; click, then the desktop drawn again. A file that cannot be read: the
; desktop again at once. In 80 columns "GU Splash 80", another picture and
; format (mksplash128.py, info): 200 lines of 80 bytes, then the coloured
; areas; without colours a line stands for the black band, as at the start.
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
.if COLS80
        lda dispBufferOn
        pha
        lda #ST_WR_FORE
        sta dispBufferOn
        jsr Lines
        bne :+
        jsr Areas
:       pla
        sta dispBufferOn
        txa
        bne @close
.else
        lda #<SCREEN_BASE
        ldx #>SCREEN_BASE
        ldy #<8000
        jsr ReadTo
        bne @close
        lda #<COLOR_MATRIX
        ldx #>COLOR_MATRIX
        ldy #<1000
        jsr ReadTo
.endif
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

.if COLS80
SP_LINE         = 80            ; bytes in a line of the picture
SP_LINES        = 200
SP_BAND         = 174           ; the line above the band (BAND_LINE)
SP_AREA         = 5             ; an area's bytes: colour, lines from and to,
SP_END          = $FF           ; cells from and to; the end's line "from"
BMP_PLAIN       = $80           ; BitmapUp's packing: so many bytes as they are

; Lines: the picture's lines from the file to the screen. X = 0 and Z set, or
; an error. Destroys A, Y, r0-r2.
Lines:  lda #0
        sta spLine
@line:  ldy #SP_LINE
        jsr ReadSome
        bne @end
        lda spLine
        cmp #SP_BAND
        bne @put
        lda vdcClrMode
        bne @put
        ldx #SP_LINE - 1
        lda #$FF
@set:   sta spBuf,x
        dex
        bpl @set
@put:   lda #<spPacked
        sta r0L
        lda #>spPacked
        sta r0H
        lda #0
        sta r1L
        lda spLine
        sta r1H
        lda #SP_LINE
        sta r2L
        lda #1
        sta r2H
        jsr KBitmapUp
        inc spLine
        lda spLine
        cmp #SP_LINES
        bne @line
        ldx #0
@end:   rts

; Areas: the colours, one area after the other. X as Lines.
; Destroys A, Y, r0-r5, r11L.
Areas:  ldy #SP_AREA
        jsr ReadSome
        bne @end
        lda spBuf+1
        cmp #SP_END
        beq @done
        sta r2L
        lda spBuf+2
        sta r2H
        lda spBuf+3
        jsr CellX
        sta r3L
        stx r3H
        lda spBuf+4
        jsr CellX
        ora #7
        sta r4L
        stx r4H
        lda spBuf
        jsr ColorRectangle
        jmp Areas
@done:  ldx #0
@end:   rts

; CellX: A/X (low, high) = the left edge of cell A (0-79).
CellX:  ldx #0
        stx tmpX
        asl a
        asl a
        rol tmpX
        asl a
        rol tmpX
        ldx tmpX
        rts

; ReadSome: Y bytes of the file to spBuf. X = 0 and Z set, or an error.
; Destroys A, Y, r1, r2.
ReadSome:
        lda #<spBuf
        sta r1L
        lda #>spBuf
        sta r1H
        sty r2L
        lda #0
        sta r2H
        lda #FE_READ
        ldy handle
        jsr FileEngine
        txa
        rts
.else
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
        .byte DBUSRICON, DBI_X_2, DBI_Y_2
        .word splashRec
        .byte DBUSRICON, DBI_X_1, DBI_Y_2
        .word systemRec
        .byte 0
splashRec:
        .word SplashIcon
        .byte 0, 0, 6 | BTN_WIDE, 16
        .word SplashBtn
systemRec:
        .word SystemIcon
        .byte 0, 0, 6 | BTN_WIDE, 16
        .word SystemBtn

NameText:       .byte BOLDON, "GeoUltra", PLAINTEXT, 0
DevText:        .byte "Beta 7", 0     ; (the release: "Beta 4", none at 1.0)
ByText:         .byte "(C) ", YEARS, " Xander Mol", 0 ; (years.inc: Makefile)
SiteText:       .byte "idreamtin8bits", 0
.if COLS80
SplashPath:     .byte "/e/GU Splash 80", 0
.else
SplashPath:     .byte "/e/GU Splash", 0
.endif
SystemName:     .byte "GU System", 0
SystemEnd:
SystemIcon:     .res PIC_ROOM
SplashIcon:     .res PIC_ROOM   ; (ShowAbout: from the language's table)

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
handle: .res 1                  ; ShowSplash: the file
.if COLS80
spLine: .res 1                  ; the picture's line
spPacked:
        .byte BMP_PLAIN + SP_LINE       ; (BitmapUp's data: one run)
spBuf:  .res SP_LINE
.endif
