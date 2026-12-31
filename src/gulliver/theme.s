; GUlliver in the theme of the desktop (docs/design/GULLIVER.md "The look"): the
; colours of the theme that SETTINGS.INI names, read from its file
; (THEMES/<name>.ini, src/inc/themedef.inc has the whole format; here only the lines
; GUlliver uses), and put on the screen by areas of 8 x 8 cells. Own code; the VDC's
; colours for the C64's as in Settings (src/settings/wide.s).

        .include "geos.inc"
        .include "web.inc"

        .import base, IniRead, IniFind, iniFolder, wide
        .export MenuAreas, FavRow, ThemeRead, Paint, PaintMenu, MenuGone, menuOpen, titleStyle

ColorRectangle  = $C2FB         ; GEOS 128's jump table
SetColorMode    = $C2F5
VDC_CLR2        = 2             ; 640 x 200, 8 x 8 cells (monochrome with 16 KB)
MMU_CONFIG      = $FF00
CPU_PORT        = $01
RAM_IO          = $35
BORDER          = $D020
C128_KIND       = $C013         ; bit 7: a C128
NAME_MAX        = 15
WORDS_MAX       = 47            ; the longest line that is read
ON_LEN          = 4             ; " on "

        .segment "ZEROPAGE" : zeropage

np:     .res 2

        .segment "BSS"

path            = base          ; "THEMES/" name ".ini" (only at the start, when there is no page yet)
words           = path + 7 + NAME_MAX + 5
titleStyle:     .res 1          ; the title bar's: its second letter (sTripes, sOlid)
colours:                        ; ink << 4 | paper, in the order of Keys
cBorder:        .res 1
cDesk:          .res 1
cMenu:          .res 1
cTitle:         .res 1
cStatus:        .res 1
cTool:          .res 1
KEYS_N          = * - colours
cPage:          .res 1          ; made from the desk's
line:           .res 1
menuOpen:       .res 1          ; an open menu's colours are on
idx:            .res 1

; What only the start needs lies where the page's buffers are afterwards (PAGES,
; page.s): called once, before a page is begun.
        .segment "ONCE"

Defaults:       .byte $FF, $BF, $BF, $BF, $1C, $BF      ; the theme "GeoUltra"
Folder:         .byte "THEMES/"
FOLDER_LEN      = * - Folder
Default:        .byte "GeoUltra", 0
Ext:            .byte ".ini", 0
SetIni:         .byte "SETTINGS.INI", 0
SetTmp:         .byte "SETTINGS.TMP", 0
SecDesktop:     .byte "desktop", 0
SecTheme:
KeyTheme:       .byte "theme", 0
Keys:                           ; (all within 256 bytes)
KBorder:        .byte "border", 0
KDesk:          .byte "desk", 0
KMenu:          .byte "menubar", 0
KTitle:         .byte "titlebar", 0
KStatus:        .byte "status", 0
KTool:          .byte "toolbar", 0
KeyAt:          .byte KBorder - Keys, KDesk - Keys, KMenu - Keys, KTitle - Keys, KStatus - Keys, KTool - Keys
        .assert * - KeyAt = KEYS_N, error, "theme.s: a key per colour"
Names:          .byte "black", 0, "white", 0, "red", 0, "cyan", 0, "purple", 0
                .byte "green", 0, "blue", 0, "yellow", 0, "orange", 0, "brown", 0
                .byte "light red", 0, "dark grey", 0, "grey", 0
                .byte "light green", 0, "light blue", 0, "light grey", 0, 0
; How light the C64's colours are: with lighter ink than paper a theme is a dark one.
Light:          .byte 0, 15, 4, 10, 5, 8, 2, 13, 6, 3, 8, 3, 7, 13, 7, 11

; ThemeRead: the colours; the background screen's part is borrowed (marks.s). What
; is not there is as in the theme "GeoUltra". (ONCE: only at the start.)
ThemeRead:
        ldx #KEYS_N - 1
@def:   lda Defaults,x
        sta colours,x
        dex
        bpl @def
        lda #'t'
        sta titleStyle
        ldx #FOLDER_LEN + Ext - Default - 1
@path:  lda Folder,x
        sta path,x
        dex
        bpl @path
        lda #0                  ; (the home folder)
        sta iniFolder + 1
        LoadW r0, SetIni
        LoadW r1, SetTmp
        jsr IniRead
        bcs @file
        LoadW r0, SecDesktop
        LoadW r1, KeyTheme
        jsr IniFind
        bcs @file
        tay
        beq @file
        cpy #NAME_MAX + 1
        bcs @file
        lda #0
        sta path + FOLDER_LEN,y
@name:  dey
        lda (r2),y
        sta path + FOLDER_LEN,y
        tya
        bne @name
@file:  ldx #$FF
@end:   inx
        lda path,x
        bne @end
        tay
@ext:   lda Ext,y
        sta path,x
        beq @load
        inx
        iny
        bne @ext
@load:  LoadW r0, path
        LoadW r1, path          ; (no other file in its place)
        jsr IniRead
        bcs @page
        ldx #KEYS_N - 1
@key:   stx line
        LoadW r0, SecTheme
        lda KeyAt,x
        clc
        adc #<Keys
        sta r1L
        lda #>Keys
        adc #0
        sta r1H
        jsr IniFind
        bcs @next
        jsr Pair
@next:  ldx line
        dex
        bpl @key
@page:  lda cDesk               ; the page: black on white, in a dark theme the
        jsr Lighter             ; desk's colours
        lda cDesk
        bcs :+
        lda #$01
:       sta cPage
        rts

; Lighter: C set: colour A's ink is lighter than its paper. Destroys A, X, Y.
Lighter:
        pha
        and #$0F
        tay
        pla
        lsr
        lsr
        lsr
        lsr
        tax
        lda Light,y
        cmp Light,x
        lda #0
        rol
        eor #1
        lsr
        rts

; Pair: line `line` of the theme, r2 with A letters: "stripes, dark grey on light
; grey", into its colour. What is not understood stays as it was.
Pair:   cmp #WORDS_MAX + 1
        bcs @r
        tay
        lda #0
        sta words,y
@copy:  dey
        bmi @look
        lda (r2),y
        ora #$20                ; (small letters; space, comma and digits stay)
        sta words,y
        bne @copy
@look:  ldx #$FF
@comma: inx
        lda words,x
        beq @none
        cmp #','
        bne @comma
        ldy line
        cpy #cTitle - colours
        bne :+
        lda words + 1
        sta titleStyle
:       inx
        inx                     ; (", ")
        bne @first
@none:  ldx #0
@first: jsr Colour
        bcs @r
        ldy line
        beq @set                ; (the border has one)
        asl
        asl
        asl
        asl
        pha
        txa
        clc
        adc #ON_LEN
        tax
        jsr Colour
        pla
        bcs @r
        ora idx
@set:   sta colours,y
@r:     rts

; Colour: A, idx = the colour named at words,x; X past it; Y = line; C set: none.
Colour: LoadW np, Names
        lda #0
        sta idx
        stx path                ; (its text has been read)
@name:  ldx path
        ldy #0
        lda (np),y
        beq @none
@ch:    lda (np),y
        beq @end
        cmp words,x
        bne @skip
        inx
        iny
        bne @ch
@end:   lda words,x             ; (the word ends here too)
        beq @yes
        cmp #' '
        beq @yes
@skip:  ldy #$FF                ; past the name and its 0
@past:  iny
        lda (np),y
        bne @past
        tya
        sec
        adc np
        sta np
        bcc :+
        inc np + 1
:       inc idx
        bne @name
@yes:   ldy line
        lda idx
        clc
        rts
@none:  sec
        rts

        .segment "RODATA"

VdcInk:         .byte 0, 15, 8, 7, 10, 4, 2, 13, 12, 12, 9, 0, 1, 5, 3, 14
VdcPaper:       .byte 0, 15, 8, 7, 10, 4, 2, 13, 12, 12, 9, 1, 14, 5, 3, 14
; The areas: first and last column and row of cells (40 a row), which colour.
Areas:          .byte 0, 17, 0, 1, cMenu - colours
                .byte 18, 39, 0, 1, cTitle - colours
                .byte 0, 7, 2, 3, cTool - colours
                .byte 8, 39, 2, 3, cPage - colours
                .byte 0, 38, 4, 22, cPage - colours
                .byte 39, 39, 4, 22, cDesk - colours
                .byte 0, 39, 23, 24, cStatus - colours
AREA_LEN        = 5
AREAS_END       = * - Areas
; The open menus: geos, page, go, favourites (gulliver.s GeosMenu, PageMenu, GoMenu, FavMenu;
; the last one's height changes). In 80 columns gulliver.s puts other columns there, of 8 dots
; and not of 16, the last ones odd (MENU_CELLS).
MenuAreas:
                .byte 0, 11, 2, 7, cMenu - colours
                .byte 3, 18, 2, 12, cMenu - colours
                .byte 7, 18, 2, 8, cMenu - colours
                .byte 9, 25, 2
FavRow:         .byte 16, cMenu - colours
        .assert TOP_Y - 1 = 4 * 8 && STATUS_Y - 2 = 23 * 8, error, "theme.s: Areas"

        .segment "CODE"

; Paint: the colours on the screen, and the border's.
Paint:  bit wide
        bpl @border
        lda #VDC_CLR2
        jsr SetColorMode
        jmp @areas
@border:
        php
        sei
        ldx cBorder
        bit C128_KIND
        bpl @c64
        lda MMU_CONFIG
        pha
        and #$FE
        sta MMU_CONFIG
        stx BORDER
        pla
        sta MMU_CONFIG
        jmp @done
@c64:   lda CPU_PORT
        pha
        lda #RAM_IO
        sta CPU_PORT
        stx BORDER
        pla
        sta CPU_PORT
@done:  plp
@areas:
AreasOn:
        ldx #0
@next:  jsr PaintArea
        lda line
        clc
        adc #AREA_LEN
        tax
        cpx #AREAS_END
        bne @next
        rts

; PaintMenu: menu A (0-3) opens: its place in the menu bar's colours. MenuGone: what is
; under it again.
PaintMenu:
        inc menuOpen
        sta line
        asl
        asl
        adc line
        .assert AREA_LEN = 5, error, "theme.s: PaintMenu"
        adc #AREAS_END
        tax
        bne PaintArea           ; (always)
MenuGone:
        lda menuOpen
        beq :+
        lda #0
        sta menuOpen
        beq AreasOn
:       rts

; PaintArea: the area at Areas + X; line = X. Destroys A, X, Y, r0-r5, r11L.
PaintArea:
        stx line
        ldy Areas + 4,x
        lda colours,y
        cpy #cTitle - colours   ; (a solid title bar: ink and paper change places)
        bne :+
        ldy titleStyle
        cpy #'o'
        bne :+
        asl
        adc #$80
        rol
        asl
        adc #$80
        rol
:       sta idx
        lda Areas + 3,x         ; its last row of dots
        asl
        asl
        asl
        ora #7
        sta r2H
        lda Areas + 2,x
        asl
        asl
        asl
        sta r2L
        bit wide
        bmi @80
        ldy #0                  ; row * 40
        sty r0H
        asl
        rol r0H
        asl
        rol r0H
        adc r2L
        bcc :+
        inc r0H
        clc
:       sta r0L                 ; (a multiple of 8: no carry below)
        lda r0H
        adc #>COLOR_MATRIX
        sta r0H
@row:   ldx line
        ldy Areas,x
        lda Areas + 1,x
        sta r1L
        lda idx
@cell:  sta (r0),y
        cpy r1L
        iny
        bcc @cell
        lda r0L
        clc
        adc #40
        sta r0L
        bcc :+
        inc r0H
:       lda r2L
        clc
        adc #8
        sta r2L
        cmp r2H
        bcc @row
        rts
@80:    lda Areas,x
        jsr Dots
        sta r3L
        sty r3H
        ldx line
        lda Areas + 1,x
        jsr Dots
        ora #15
        sta r4L
        sty r4H
        lda idx
        lsr
        lsr
        lsr
        lsr
        tax
        lda VdcInk,x
        asl
        asl
        asl
        asl
        sta r5L
        lda idx
        and #$0F
        tax
        lda VdcPaper,x
        ora r5L
        jmp ColorRectangle

; Dots: Y/A = 16 * A, high and low; of a menu (line) 8 * A.
Dots:   ldy #0
        sty r5H
        ldy #4
        ldx line
        cpx #AREAS_END
        bcc @asl
        dey
@asl:   asl
        rol r5H
        dey
        bne @asl
        ldy r5H
        rts
