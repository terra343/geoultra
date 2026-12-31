; GUlliver: the page on the screen (docs/design/GULLIVER.md "The program"), with
; GEOS's own drawing routines, so that one program does for the C64 and the C128 in
; 40 and 80 columns; only the widths differ (ShowInit). The page is ROWS lines of
; ROW_H from TOP_Y down, a scroll bar at its right, the address above it and the
; status line below, all in the desktop's look (theme.s). Lines are drawn as they come: ShowMore draws what is still
; missing, a few at a time, so the mouse stays quick. Own code.

        .include "geos.inc"
        .include "web.inc"
        .include "doc.inc"

        .import LineGet, PageFlush, lines, inLine, textBuf
        .import layWidth, layStep, url, base, ScrollDots, PicRow, ReuDo, IconData, Icons
        .export ShowInit, ShowPage, ShowScroll, ShowMore, ShowAddress, ShowStatus, ShowBar
        .export barX, SysFont, CharWidth, LinkAt, Clear, Say, FromX, FromTexts
        .exportzp sp
        .import SelRow, title, titleStyle, ByGate
        .export OwnUrl, gap, left, rowY, top, drawn, wide, ShowTitle, thumbAt, thumbH

SmallPutChar    = $C202         ; GEOS jump table
Rectangle       = $C124
SetPattern      = $C139
HorizontalLine  = $C118
FrameRectangle  = $C127
BitmapUp        = $C142
GetRealSize     = $C1B1
UseSystemFont   = $C14B
LoadCharSet     = $C1CC
C128_KIND       = $C013         ; bit 7: a C128
GMODE           = $3F           ; GEOS 128: bit 7: 80 columns

ROW_H           = 10
BASE            = 7             ; the letters' baseline in a row
TITLE_X         = 144           ; the title bar's first dot (40 columns)
BOX_X           = 67            ; the address's box
TRACK_Y         = BAR_Y + ARROW_H + 1   ; between the arrows
TRACK_H         = BAR_END - ARROW_H - TRACK_Y
THUMB_MIN       = 10
FetchRAM        = $C2CB         ; GEOS jump table
SHOWN_MAX       = 110           ; an address's letters above the page
SPOTS_MAX       = 40            ; links on the screen, a piece for each line

        .segment "ZEROPAGE" : zeropage

sp:     .res 2                  ; Say's text

        .segment "BSS"

wide:           .res 1          ; $80: 80 columns
left:           .res 1          ; the page's first dot
fixW:           .res 1          ; a letter's width in <pre> and text files
inUse:          .res 1          ; the font in use now: FONT_*
held:           .res 1          ; the one at `font`
barX:           .res 2          ; the scroll bar's
edgeX:          .res 2          ; the screen's last dot
widths:         .res 128        ; the letters', from $20
top:            .res 2          ; the first line shown
drawn:          .res 1          ; rows done
after:          .res 1          ; rows done once the first `gap` are (ShowScroll)
gap:            .res 1          ; (0: none missing at the top)
row:            .res 1
rowY:           .res 1
at:             .res 1
styleNow:       .res 1
linkNow:        .res 2
tmp:            .res 2          ; (Mode; ShowMore: rows to do, kept by Row)
spots:          .res 1
spotRow:        .res SPOTS_MAX  ; a link's piece: its row, from and to, number
spotL:          .res SPOTS_MAX
spotLH:         .res SPOTS_MAX
spotR:          .res SPOTS_MAX
spotRH:         .res SPOTS_MAX
spotN:          .res SPOTS_MAX
spotNH:         .res SPOTS_MAX
lineAt:         .res 2
thumbAt:        .res 1          ; the thumb's first dot and its height; 255: none
thumbH:         .res 1
shown:          .res 1          ; the title's letters that fit
titleW:         .res 2
shownUrl:       .res SHOWN_MAX + 1
iconNow:        .res 1          ; (Icon)

        .segment "FONT"                 ; (ONCE lies there at the start: ShowPage)

font:           .res 970        ; one of Fonts (FONT_MAX)

        .segment "CODE"

        .segment "RODATA"

        .segment "TEXTS"                ; (in the REU: ShowPage fetches this screen's)
        .include "gulfixed.inc"         ; Fixed40, Fixed80, Page40, Page80 (tools/fonts/narrow4.py)
FONT_MAX        = Fixed80End - Fixed80
        .assert FONT_MAX = 970, error, "show.s: font's size"
        .assert Fixed80 - Fixed40 <= FONT_MAX && Page80End - Page80 <= FONT_MAX && Page80 - Page40 <= FONT_MAX, error, "show.s: font"
FONT_FIXED      = 0             ; in Fonts, and behind it 80 columns'
FONT_PAGE       = 4
FONT_SYSTEM     = $FF           ; GEOS's: with a language pack its brackets and some more are letters, so
                                ; what comes from the web is in our own

        .segment "RODATA"

NoTitle:        .byte "GUlliver", 0
Fonts:          .word Fixed40, Fixed80, Page40, Page80

        .segment "CODE"

        .segment "ONCE"

; ShowInit: the screen's kind, the letters' widths, layWidth and layStep.
ShowInit:
        lda C128_KIND
        and GMODE
        and #$80
        sta wide
        beq @40
        LoadW layWidth, 600
        LoadW barX, 624
        LoadW edgeX, 639
        lda #24
        ldx #8
        ldy #8
        bne @set
@40:    LoadW layWidth, 297    ; (a space may stand past it)
        LoadW barX, 311
        LoadW edgeX, 319
        lda #14
        ldx #4
        ldy #4
@set:   sta layStep
        sty fixW
        stx left
        lda #FONT_SYSTEM
        sta inUse
        sta held
        ldx #FONT_PAGE
        jsr FontAt
        LoadW r0, $7000         ; (this code lies where `font` will be)
        LoadW r2, FONT_MAX
        lda #TEXT_BANK
        sta r3L
        jsr FetchRAM
        jsr LoadCharSet
        lda #$20
        sta at
@ch:    lda at
        ldx #0
        jsr GetRealSize
        tya
        ldx at
        sta widths - $20,x
        inc at
        lda at
        cmp #$7F
        bne @ch
        ldx #ICON_COUNT - 1     ; the icons: letters from $80 on
@icon:  lda #24
        ldy #44
        cpx #ICON_MENUS         ; (Gopher's: three letters of the fixed font)
        bcc :+
        lda #12
        ldy #24
:       bit wide
        bpl :+
        tya
:       sta widths + $60,x
        dex
        bpl @icon
        jmp UseSystemFont

        .segment "CODE"

; CharWidth (for lay.s): A = a letter, X = its LS_*: A = its width in dots.
CharWidth:
        tay
        txa
        and #LS_PRE
        beq @prop
        cpy #$80
        bcc @fix
        lda widths - $20,y      ; (a Gopher menu's icon)
        rts
@prop:
        txa
        and #LS_BOLD | LS_HEAD
        cmp #1                  ; (bold: a dot wider)
        lda widths - $20,y
        adc #0
        rts
@fix:   lda fixW
        rts

; Font: the font of styleNow (LS_PRE is the same for a whole line); PageFont: the page's. SysFont:
; GEOS's again. Destroy A, X, Y, r0, r1L, r2, r3L.
Font:   ldx #FONT_FIXED
        lda styleNow
        and #LS_PRE
        bne FontX
PageFont:
        ldx #FONT_PAGE
FontX:  cpx inUse
        beq FontR
        stx inUse
        cpx held
        beq @use
        stx held
        lda r1H                 ; (the letters' baseline)
        pha
        jsr FontAt
        LoadW r0, font
        LoadW r2, FONT_MAX
        lda #TEXT_BANK
        sta r3L
        jsr FetchRAM
        pla
        sta r1H
@use:   LoadW r0, font
        jmp LoadCharSet
SysFont:
        lda #FONT_SYSTEM
        cmp inUse
        beq FontR
        sta inUse
        jmp UseSystemFont
FontAt: bit wide                ; r1 = where font X is in TEXT_BANK
        bpl :+
        inx
        inx
:       lda Fonts,x
        sta r1L
        lda Fonts + 1,x
        sta r1H
FontR:  rts

; Mode: currentMode of styleNow.
Mode:   ldx #0
        lda styleNow
        and #LS_PRE             ; (bold is a dot wider: not in the fixed font)
        bne :+
        lda styleNow
        and #LS_BOLD | LS_HEAD
        beq :+
        ldx #SET_BOLD
:       txa
        ldx styleNow
        stx tmp
        lsr tmp                   ; LS_BOLD
        lsr tmp                   ; LS_ITALIC
        bcc :+
        ora #SET_ITALIC
:       tay
        txa
        and #LS_LINK
        beq :+
        tya
        ora #SET_UNDERLINE
        tay
:       sty currentMode
        rts

; Clear: rows A to X - 1 (dots) in the pattern 0, the page's width and the bar's.
Clear:  sta r2L
        dex
        stx r2H
        lda #0
        sta r3L
        sta r3H
        lda edgeX
        sta r4L
        lda edgeX + 1
        sta r4H
        lda #0
        jsr SetPattern
        jmp Rectangle

; ShowPage: from `top`, all anew: ShowMore draws.
ShowPage:
        lda #TOP_Y - 1
        ldx #STATUS_Y - 2
        jsr Clear
        lda #0
        sta drawn
        sta gap
        sta spots
        jmp ShowBar

; ShowScroll: from `top`, which went A rows on (1 to ROWS - 1), or with C set back:
; the picture moves, ShowMore draws the rows that came in.
ShowScroll:
        sta row
        ror tmp                 ; bit 7: back
        lda gap                 ; (the last one not finished; links left out:
        bne ShowPage            ; all anew)
        lda spots
        cmp #SPOTS_MAX
        bcs ShowPage
        bit tmp
        bmi @back
        lda row
        cmp drawn
        bcs ShowPage
        lda drawn
        sec
        sbc row
        sta drawn
        lda #0
        sec
        sbc row
        jsr MoveSpots
        jsr Dots
        clc
        jsr ScrollDots
        jsr Dots
        sta tmp
        lda #TOP_Y + ROWS * ROW_H
        sec
        sbc tmp
        ldx #STATUS_Y - 3
        bne @clear
@back:  lda drawn
        clc
        adc row
        cmp #ROWS
        bcc :+
        lda #ROWS
:       sta after
        lda row
        sta gap
        jsr MoveSpots
        jsr Dots
        sec
        jsr ScrollDots
        lda #0
        sta drawn
        jsr Dots
        clc
        adc #TOP_Y - 1
        tax
        lda #TOP_Y - 1
@clear: sta r2L                 ; dots A to X, without the bar
        stx r2H
        jsr BarX
        lda r3L
        sec
        sbc #1
        sta r4L
        lda r3H
        sbc #0
        sta r4H
        lda #0
        sta r3L
        sta r3H
        jsr SetPattern
        jsr Rectangle
        jmp ShowBar
Dots:   lda row                 ; A = the rows' dots
        asl
        asl
        adc row
        asl
        .assert ROW_H = 10, error, "show.s: Dots"
        rts

; MoveSpots: A = the rows the links move by (a byte with a sign); those gone from
; the screen are left out.
MoveSpots:
        sta at
        ldx #0                  ; from x to y
        ldy #0
@one:   cpx spots
        bcs @end
        lda spotRow,x
        clc
        adc at
        cmp #ROWS               ; (below 0 is above it, too)
        bcs @next
        sta spotRow,y
        lda spotL,x
        sta spotL,y
        lda spotLH,x
        sta spotLH,y
        lda spotR,x
        sta spotR,y
        lda spotRH,x
        sta spotRH,y
        lda spotN,x
        sta spotN,y
        lda spotNH,x
        sta spotNH,y
        iny
@next:  inx
        bne @one
@end:   sty spots
        rts

; ShowMore: up to A rows more, as far as there are lines. C set: something drawn.
ShowMore:
        sta row
        lda drawn
        cmp #ROWS
        bcs @none
        jsr IsLine
        bcs @none
        lda row
        pha
        jsr PageFlush
        pla
        sta tmp
@row:   jsr Row
        inc drawn
        lda gap                 ; the gap at the top closed: on below
        beq :+
        cmp drawn
        bne :+
        lda after
        sta drawn
        lda #0
        sta gap
:        dec tmp
        beq @some
        lda drawn
        cmp #ROWS
        bcs @some
        jsr IsLine
        bcc @row
@some:  jsr SysFont             ; (the address, the status line, menus)
        sec
        rts
@none:  clc
        rts

; IsLine: lineAt = top + drawn; C set: no such line (yet).
IsLine: lda top
        clc
        adc drawn
        sta lineAt
        lda top + 1
        adc #0
        sta lineAt + 1
        lda lineAt
        cmp lines
        lda lineAt + 1
        sbc lines + 1
        rts

; Row: line lineAt in row `drawn`.
Row:    lda tmp
        pha
        lda lineAt
        ldx lineAt + 1
        jsr LineGet
        lda drawn               ; its place
        asl
        sta rowY
        asl
        asl
        adc rowY
        .assert ROW_H = 10, error, "show.s: Row"
        adc #TOP_Y
        sta rowY
        lda inLine + LN_STYLE
        and #LS_PICTURE
        cmp #LS_PICTURE
        bne :+
        jsr PicRow
        jmp @end
:       and #LS_BLANK
        beq :+
        jmp @end
:       lda inLine + LN_STYLE
        and #LS_RULE
        beq :+
        jmp @rule
:       lda inLine + LN_STYLE
        sta styleNow
        bpl :+
        jsr Bullet
:       lda rowY
        clc
        adc #BASE
        sta r1H
        lda left
        clc
        adc inLine + LN_X
        sta r11L
        lda #0
        adc #0
        sta r11H
        lda inLine + LN_LINK
        sta linkNow
        lda inLine + LN_LINK + 1
        sta linkNow + 1
        lda styleNow
        and #LS_LINK
        beq :+
        jsr SpotOn
:       jsr Font
        jsr Mode
        lda #0
        sta at
@byte:  ldx at
        cpx inLine + LN_COUNT
        bcs @eol
        inc at
        lda textBuf,x
        bmi @icon
        cmp #$20
        bcc @code
        jsr SmallPutChar
        jmp @byte
@code:  jsr Code
        jsr Mode
        jmp @byte
@icon:  jsr Icon
        jmp @byte
@eol:   lda styleNow
        and #LS_LINK
        beq @end
        jsr SpotOff
@end:   lda #0
        sta currentMode
        jsr SelRow
        pla
        sta tmp
        rts
@rule:  jsr Across
        lda rowY
        clc
        adc #ROW_H / 2
        sta r11L
        lda #$FF
        jsr HorizontalLine
        jmp @end

; Icon: icon A - $80 of the start page or a Gopher menu, at the line's start (gulliver.s has them in the REU).
Icon:   and #$7F
        sta iconNow
        tay
        lda r1H                 ; (the letters' baseline: kept)
        pha
        tya
        sta r1L
        asl
        asl
        adc r1L
        asl
        asl
        adc r1L                 ; 21 bytes each
        adc #<IconData
        sta r1L
        lda #>IconData
        adc #0
        sta r1H
        LoadW r0, shownUrl      ; (free here)
        lda #21
        jsr FromTexts
        lda wide                ; (bit 7: twice as wide)
        ora #1
        sta r1L
        sta r2L
        ldy #8                  ; Gopher's: a card wide, 8 lines from 1 on; the others 2, 9
        lda iconNow             ; from 0 on: within the row, which is what scrolls
        cmp #ICON_MENUS
        bcs :+
        iny
        inc r2L
:       sty r2H
        lda #0
        adc rowY                ; (C: 1)
        sta r1H
        jsr BitmapUp
        pla
        sta r1H
        ldy iconNow
        lda #ICON_MENUS - 1
        cmp iconNow             ; (C set: a heading's, bold)
        lda r11L
        adc widths + $60,y
        sta r11L
        rts

; FromTexts: A bytes of the texts' bank from r1 to r0.
FromTexts:
        ldx #TEXT_BANK
        jsr ReuDo
        jmp FetchRAM

; Across: r3, r4 = the page's first and last dot.
Across: lda left
        sta r3L
        ldx #0
        stx r3H
        clc
        adc layWidth
        sta r4L
        txa
        adc layWidth + 1
        sta r4H
        rts

; Bullet: before an item, 3 dots each way (5 wide in 80 columns).
Bullet: lda #1
        jsr SetPattern
        lda rowY
        clc
        adc #3
        sta r2L
        adc #2
        sta r2H
        lda left
        clc
        adc inLine + LN_X
        sec
        sbc #8
        sta r3L
        ldx #0
        stx r3H
        clc
        adc #2
        bit wide
        bpl :+
        adc #2
:       sta r4L
        stx r4H
        jmp Rectangle

; Code: A = a DOC_* code in a line.
Code:   cmp #DOC_BOLD
        beq @bold
        cmp #DOC_BOLDEND
        beq @noBold
        cmp #DOC_ITALIC
        beq @italic
        cmp #DOC_ITALICEND
        beq @noItalic
        cmp #DOC_LINK
        beq @link
        cmp #DOC_LINKEND
        bne @r
        lda styleNow
        and #LS_LINK
        beq @r
        jsr SpotOff
        lda #<~LS_LINK
        bne @and
@bold:  lda #LS_BOLD
@or:    ora styleNow
@set:   sta styleNow
@r:     rts
@noBold:
        lda #<~LS_BOLD
@and:   and styleNow
        jmp @set
@italic:
        lda #LS_ITALIC
        bne @or
@noItalic:
        lda #<~LS_ITALIC
        bne @and
@link:  inc linkNow
        bne :+
        inc linkNow + 1
:       jsr SpotOn
        lda #LS_LINK
        bne @or

; SpotOn, SpotOff: a piece of link linkNow begins, ends at r11.
SpotOn: ldx spots
        cpx #SPOTS_MAX
        bcs @r
        lda drawn
        sta spotRow,x
        lda r11L
        sta spotL,x
        lda r11H
        sta spotLH,x
        lda linkNow             ; (counted from 1 in the lines)
        sec
        sbc #1
        sta spotN,x
        lda linkNow + 1
        sbc #0
        sta spotNH,x
@r:     rts
SpotOff:
        ldx spots
        cpx #SPOTS_MAX
        bcs @r
        lda r11L
        sta spotR,x
        lda r11H
        sta spotRH,x
        inc spots
@r:     rts

; LinkAt: the link under the pointer: A/X = its number; C set: none.
LinkAt: lda mouseYPos
        sec
        sbc #TOP_Y
        bcc @none
        ldx #$FF
@div:   inx
        sbc #ROW_H              ; (C is set until it goes below 0)
        bcs @div
        stx row
        ldy spots
@spot:  dey
        bmi @none
        lda spotRow,y
        cmp row
        bne @spot
        lda mouseXPos
        cmp spotL,y
        lda mouseXPos + 1
        sbc spotLH,y
        bcc @spot
        lda mouseXPos
        cmp spotR,y
        lda mouseXPos + 1
        sbc spotRH,y
        bcs @spot
        lda spotN,y
        ldx spotNH,y
        clc
        rts
@none:  sec
        rts

; ShowBar: the scroll bar, as the desktop's: a frame, an arrow in a box at each end,
; and grey where the page is and how much of it is on the screen.
ShowBar:
        jsr BarX
        lda #BAR_Y
        sta r2L
        lda #BAR_END
        sta r2H
        lda #0
        jsr SetPattern
        jsr Rectangle
        jsr BarX
        lda #$FF
        jsr FrameRectangle
        lda #BAR_Y + ARROW_H
        jsr @box
        lda #BAR_END - ARROW_H
        jsr @box
        lda #2                  ; the arrows, three lines each
        sta row
@arrow: lda barX                ; 4 dots in, less one a line; twice that in 80
        clc
        adc #4
        sec
        sbc row
        bit wide
        bpl :+
        adc #3                  ; (C is set: 4)
        sec
        sbc row
:       sta r3L
        lda barX + 1
        sta r3H
        sta r4H
        lda edgeX
        sec
        sbc #4
        clc
        adc row
        bit wide
        bpl :+
        sec
        sbc #3
        clc
        adc row
:       sta r4L
        lda row
        clc
        adc #BAR_Y + 3
        jsr @line
        lda #BAR_END - 3
        sec
        sbc row
        jsr @line
        dec row
        bpl @arrow
        lda #$FF
        sta thumbAt
        sta thumbH
        lda lines + 1           ; all of it on the screen?
        bne @long
        lda lines
        cmp #ROWS + 1
        bcc @r
@long:  jsr Thumb
        lda #2
        jsr SetPattern
        jsr BarX
        lda thumbAt
        sta r2L
        clc
        adc thumbH
        sbc #0                  ; (C is clear: one less)
        sta r2H
        jsr Rectangle
        jsr BarX
        lda #$FF
        jmp FrameRectangle
@r:     rts
@box:   pha
        jsr BarX
        pla
@line:  sta r11L
        lda #$FF
        jmp HorizontalLine

BarX:   lda barX
        sta r3L
        lda barX + 1
        sta r3H
        lda edgeX
        sta r4L
        lda edgeX + 1
        sta r4H
        rts

; Thumb: thumbH = TRACK_H * ROWS / lines, but THUMB_MIN at least; thumbAt = TRACK_Y +
; what is left of the way * top / (lines - ROWS).
Thumb:  lda lines
        sta r0L
        lda lines + 1
        sta r0H
        lda #ROWS
        sta r3L
        lda #0
        sta r3H
        lda #TRACK_H
        jsr MulDiv
        cpx #THUMB_MIN
        bcs :+
        ldx #THUMB_MIN
:       stx thumbH
        lda lines
        sec
        sbc #ROWS
        sta r0L
        lda lines + 1
        sbc #0
        sta r0H
        lda top
        sta r3L
        lda top + 1
        sta r3H
        lda #TRACK_H
        sec
        sbc thumbH
        jsr MulDiv
        txa
        clc
        adc #TRACK_Y
        sta thumbAt
        rts

; MulDiv: X = A * r3 / r0, at most A. Destroys r1, r2.
MulDiv: sta r2H
        sta at
        lda #0
        sta r1L                 ; r1/r2L: the product, 24 bits
        sta r1H
        sta r2L
        ldy #8
@mul:   asl r1L
        rol r1H
        rol r2L
        asl r2H
        bcc @m
        lda r1L
        clc
        adc r3L
        sta r1L
        lda r1H
        adc r3H
        sta r1H
        bcc @m
        inc r2L
@m:     dey
        bne @mul
        ldx #0                  ; how often r0 goes into it
@div:   lda r1L
        sec
        sbc r0L
        sta r1L
        lda r1H
        sbc r0H
        sta r1H
        lda r2L
        sbc #0
        sta r2L
        bcc @done
        inx
        cpx at
        bcc @div
@done:  rts

; ShowTitle: the title bar beside the menu: the page's title, in the theme's stripes.
ShowTitle:
        lda #0
        sta r2L
        jsr SetPattern
        lda #TOOL_Y - 1
        sta r2H
        lda #MENU_X + 1         ; (an open menu's lower edge goes too)
        jsr FromX
        jsr Rectangle
        lda #MENU_Y
        jsr Across1
        lda titleStyle
        cmp #'t'
        bne @text
        lda #TITLE_X
        jsr FromX
        lda #3
@stripe:
        sta row
        jsr Across1
        lda row
        clc
        adc #2
        cmp #MENU_Y - 1
        bcc @stripe
@text:  LoadW sp, title
        lda title
        bne :+
        LoadW sp, NoTitle
:       lda #0                  ; how much of it fits, and its width
        sta shown
        sta titleW
        sta titleW + 1
@measure:
        ldy shown
        lda (sp),y
        beq @have
        tax
        lda widths - $20,x
        sec                     ; (bold: a dot wider)
        adc titleW
        tay
        lda titleW + 1
        adc #0
        bit wide
        bpl @40
        cmp #>(2 * TITLE_W)
        bcc @fits
        cpy #<(2 * TITLE_W)
        bcc @fits
        bcs @have
@40:    cpy #TITLE_W
        bcs @have
@fits:  sta titleW + 1
        sty titleW
        inc shown
        bne @measure
@have:  lda #TITLE_X            ; in the middle of the bar: r3 = its first dot
        jsr FromX
        lda edgeX
        sec
        sbc r3L
        tax
        lda edgeX + 1
        sbc r3H
        tay
        txa
        sec
        sbc titleW
        tax
        tya
        sbc titleW + 1
        lsr
        tay
        txa
        ror
        clc
        adc r3L
        sta r11L
        sta r3L
        tya
        adc r3H
        sta r11H
        sta r3H
        lda r3L                 ; clear around it
        clc
        adc titleW
        tax
        lda r3H
        adc titleW + 1
        tay
        txa
        clc
        adc #4
        sta r4L
        tya
        adc #0
        sta r4H
        lda r3L
        sec
        sbc #5
        sta r3L
        bcs :+
        dec r3H
:       lda #1
        sta r2L
        lda #MENU_Y - 1
        sta r2H
        lda r11L
        pha
        lda r11H
        pha
        jsr Rectangle
        pla
        sta r11H
        pla
        sta r11L
        jsr PageFont
        lda #BASE + 3
        sta r1H
        lda #SET_BOLD
        sta currentMode
        lda #0
        sta at
@ch:    ldy at
        cpy shown
        bcs @r
        lda (sp),y
        jsr SmallPutChar
        inc at
        bne @ch
@r:     lda #0
        sta currentMode
        jmp SysFont
TITLE_W         = 156           ; the widest title, in 40 columns

; FromX: r3 = A, twice that in 80 columns, r4 = the screen's last dot.
FromX:  ldx #0
        bit wide
        bpl :+
        asl
        bcc :+
        inx
:       sta r3L
        stx r3H
        lda edgeX
        sta r4L
        lda edgeX + 1
        sta r4H
        rts
; Across1: a line at A from r3 to r4.
Across1:
        sta r11L
        lda #$FF
        jmp HorizontalLine

; ShowAddress: what is above the page: the title, the buttons, the page's address.
ShowAddress:
        jsr ShowTitle
        lda #TOOL_Y - 1         ; (from the bar's lower edge on: an open menu's sides reach there)
        ldx #BAR_Y
        jsr Clear
        lda #BAR_Y
        jsr Line
        LoadW r0, textBuf       ; (the buttons, from the REU)
        LoadW r1, Icons
        lda #ICONS_SIZE
        jsr FromTexts
        LoadW r0, textBuf
        lda #TOOL_Y + 1
        sta r1H
        lda #ICONS_H
        sta r2H
        lda wide                ; (bit 7: twice as wide)
        sta r1L
        ora #ICONS_W
        sta r2L
        jsr BitmapUp
        lda #TOOL_Y + 1
        sta r2L
        lda #TOOL_Y + ICONS_H
        sta r2H
        lda #BOX_X
        jsr FromX
        lda r4L
        sec
        sbc #2
        sta r4L
        lda #$FF
        jsr FrameRectangle
        lda #TOOL_Y + 3 + BASE
        sta r1H
        jsr PageFont
        jsr OwnUrl
        lda #BOX_X + 4
        jsr FromX
        lda r3L
        sta r11L
        lda r3H
        jsr SayAt
        jmp SysFont

; OwnUrl: sp = the page's address; of one through the gateway its own, not the gateway's.
OwnUrl: LoadW sp, base
        jsr ByGate              ; Y = where the gateway's ends
        bcs @r
@ask:   iny                     ; ("/read?a=", "/get?a=")
        lda base,y
        beq @r
        cmp #'?'
        bne @ask
        iny
        lda base,y
        cmp #'a'
        bne @r
        iny
        iny
@its:   ldx #0
@ch:    lda base,y
        beq @end
        iny
        cmp #'%'
        bne @put
        lda base,y              ; ("%3A": our own and the Companion's: capitals)
        beq @end
        iny
        jsr Hex
        asl
        asl
        asl
        asl
        sta tmp
        lda base,y
        beq @end
        iny
        jsr Hex
        ora tmp
        cmp #' '
        bcc @ch
@put:   sta shownUrl,x
        inx
        cpx #SHOWN_MAX
        bcc @ch
@end:   lda #0
        sta shownUrl,x
        LoadW sp, shownUrl
@r:     rts
Hex:    cmp #'A'
        bcc :+
        sbc #'A' - 10 - '0'
:       and #$0F
        rts

; ShowStatus: the text at A/Y in the status line.
ShowStatus:
        sta sp
        sty sp + 1
        lda #STATUS_Y - 2
        ldx #200
        jsr Clear
        lda #STATUS_Y - 2
        jsr Line
        lda #STATUS_Y + BASE
        sta r1H
        jmp SayOn

; Line: a line across the screen at A.
Line:   sta r11L
        lda #0
        sta r3L
        sta r3H
        lda edgeX
        sta r4L
        lda edgeX + 1
        sta r4H
        lda #$FF
        jmp HorizontalLine

; Say: the text at A/Y from the page's left at r1H, as much as fits.
Say:    sta sp
        sty sp + 1
SayOn:  lda left
        sta r11L
        lda #0
SayAt:  sta r11H
        lda #0
        sta currentMode
        sta at
@ch:    ldy at
        lda (sp),y
        beq @r
        lda edgeX               ; (the widest letter, and the address's box)
        sec
        sbc #14
        tax
        lda edgeX + 1
        sbc #0
        tay
        cpx r11L
        tya
        sbc r11H
        bcc @r
        ldy at
        lda (sp),y
        cmp #$20
        bcc :++
        cmp #$7F                ; (an address may have any byte, the font has 95 letters)
        bcc :+
        lda #'?'
:       jsr SmallPutChar
:       inc at
        bne @ch
@r:     rts
