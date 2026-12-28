; GeoUltra Settings (docs/design/SETTINGS.md): the core. The start, the frame
; (title, the side list of pages, OK, Cancel and Save), the pages handed
; to their overlays (ovl.s), and SETTINGS.INI: read whole at the start
; (src/inc/inifile.inc), changed in memory by the pages (ini.inc,
; choice.s), written on OK or Save. Without an Ultimate (VICE) nothing
; is read or written: the pages show their defaults. Own design and code.

        .include "geos.inc"
        .include "engine.inc"
        .include "settings.inc"
        .include "texts.inc"

        .import WheelKeyed
        .import FirstLoad, ReadChrome, Colours, PageColours
        .import TitleBar, MarkOn, MarkOff, RowTop, Dialog
        .import OvlInit, DeskDraw, DeskPress, PtrDraw, PtrPress, PtrBack, SysDraw, SysPress
        .import TimeDraw, TimePress, ThemeDraw, ThemePress, ThemeAsk, ReuDraw, ReuPress
        .import DriveDraw, DrivePress, StartDraw, StartPress, PrintDraw, PrintPress
        .import SerDraw, SerPress, SerFor, CompatDraw, CompatPress, LangDraw, LangPress, FreshAsk, BoxDraw, BoxPress
        .import TasksDraw, TasksPress
        .import TextWidth, Phrase, Arg, phraseBuf
        .export langNew, newFormats
        .export FileEngine, dirty, NoRoom, Write, UseSettings, UseTheme, themeDirty
        .export themeLoaded, themeNo, themeCount, themePart, themeNames
        .export themePath, themeTmp, noFile, DrawPage, page, group, repaint, BarOn, BarOff, ThemesFull, Ask2
        .export Plain
        .import row
        .importzp SWATCH_X        ; (152: exported as zero page)
        .export Load, IniPaths, IniLoad, IniEmpty, IniSet, IniFind, iniLen, iniPath
        .export bpath, tpath, kinds, names, bOwner

.if COLS80
        .import scale, PageScale, MouseUnits, Flush, ColourMode
        .import HelpPage, HelpTick, choiceRows, openRow
        .export NameLo, NameHi
.endif
        .segment "ZEROPAGE"

feVec:          .res 2          ; the file engine's entry
pageVec:        .res 2          ; DrawPage, Press: the page's routine

        .segment "CODE"

; (ini.inc and inifile.inc are included at the end: Start stays at
; $0400, where GEOS starts the application.)

; Start: SETTINGS.INI read, the screen drawn on the Desktop page, the
; buttons and the mouse and keys taken; back to MainLoop.
Start:  lda r0L                 ; (ST_LD_DATA: started for an application
        sta startOpts           ; that refused its serial: the Serials page)
        jsr OvlInit             ; (ovl.s: the pages into the REU, while
                                ; dirEntryBuf still holds our entry)
        lda guExtTable          ; the file engine: guExtTable + FE_ENTRY
        clc
        adc #FE_ENTRY
        sta feVec
        lda guExtTable+1
        adc #0
        sta feVec+1
        jsr UseSystemFont
        lda #ST_WR_FORE | ST_WR_BACK ; both screens: dialogs give back
        sta dispBufferOn        ; what was under them
        jsr Load
        lda #0
        sta repaint
.if COLS80
        jsr ColourMode
.endif
        jsr FirstLoad           ; (chrome.s: the theme in use, its chrome)
        jsr ReadChrome
        jsr UseSettings
        lda #PAGE_DESKTOP
        bit startOpts           ; (the desktop's refusal notice, 2026-11-19:
        bpl :+                  ; dataFileName holds the application's class)
        lda #PAGE_SERIALS
:       jsr SetPage
        jsr DrawAll
        bit startOpts
        bpl :+
        jsr SerFor              ; (pser.s: its number asked)
:
.if COLS80
        lda #<HelpTick
        sta appMain
        lda #>HelpTick
        sta appMain+1
.endif
        lda #<Press
        sta otherPressVec
        lda #>Press
        sta otherPressVec+1
        lda #<Wheel
        sta keyVector
        lda #>Wheel
        sta keyVector+1
        lda #<Buttons
        sta r0L
        lda #>Buttons
        sta r0H
        jsr DoIcons             ; (their frames; their words are texts)
        ; (falls into ButtonTexts)

; ButtonTexts: the words of OK, Cancel and Save, in bold, centred in their
; frames (DoIcons drew these; the clicks are DoIcons's too). Destroys A,
; X, Y, r0-r13.
ButtonTexts:
.if COLS80
        lda #SCALE_PAGE
        sta scale
.endif
        ldx #2
@btn:   stx at
        lda WordLo,x
        sta r0L
        lda WordHi,x
        sta r0H
        jsr TextWidth
        sta wordW
        lda #BUTTON_W           ; x: the frame's + (its width - the word's)
        sec                     ; / 2, a pixel right (its shadow)
        sbc wordW
        lsr a
        ldx at
        sec
        adc WordX,x
        sta r11L
        lda #0
        adc WordXH,x
        sta r11H
        lda #BUTTON_Y + BUTTON_BASE
        sta r1H
        jsr PutString
        ldx at
        dex
        bpl @btn
        rts

; FileEngine: A = the function (docs/design/FILE_ENGINE.md).
FileEngine:
        jmp (feVec)

; Load: SETTINGS.INI in the home folder into the INI text; noFile set
; when there is none to write (no Ultimate, or too large or unreadable:
; then it is left alone).
Load:   lda #0
        sta iniSkip             ; (ini.inc resets it after each call, but
                                ; the first one found BSS's leftovers: on
                                ; the U64 the first row read was wrong,
                                ; 2026-11-13)
        sta curText
        sta bOwner              ; (bpath: BSS's leftovers, #76)
        sta themeDirty
        sta themeLoaded
        sta langNew
        jsr UseSettings
        lda #0
        sta dirty
        sta noFile
        jsr SettingsPaths
        bcs @none
        jsr IniLoad
        txa
        beq @end
@none:  inc noFile
        lda #0                  ; (an empty text: the defaults)
        sta iniLen
        sta iniLen+1
        jmp IniEmpty
@end:   rts

; SettingsPaths: inifile.inc's paths for SETTINGS.INI (C set: no home
; folder, no Ultimate).
SettingsPaths:
        lda #<IniName
        sta r0L
        lda #>IniName
        sta r0H
        lda #<TmpName
        sta r1L
        lda #>TmpName
        sta r1H
        jmp IniPaths

; UseSettings, UseTheme: ini.inc on SETTINGS.INI's text (iniText) or
; the theme file's (themeText; the Theme page): the other one's length
; kept (curText the one in use). Destroy A, X.
UseSettings:
        ldx #0
        beq Use
UseTheme:
        ldx #1
Use:    cpx curText
        beq @set
        lda iniLen              ; the length of the one left
        ldy curText
        sta textLenLo,y
        lda iniLen+1
        sta textLenHi,y
        stx curText
        lda textLenLo,x
        sta iniLen
        lda textLenHi,x
        sta iniLen+1
@set:   lda TextLo,x
        sta iniBase
        lda TextHi,x
        sta iniBase+1
        lda MaxLo,x
        sta iniMax
        lda MaxHi,x
        sta iniMax+1
        rts
TextLo: .byte <iniText, <themeText
TextHi: .byte >iniText, >themeText
MaxLo:  .byte <INI_MAX, <THEME_MAX
MaxHi:  .byte >INI_MAX, >THEME_MAX

; --- drawing

; DrawAll: the whole screen in the theme (chrome.s): cleared, the
; colours, a frame round it, the title bar, the lines between the parts,
; the side list, the page.
DrawAll:
        lda #0
        jsr SetPattern
        jsr Screen
        jsr Rectangle
Repaint:
.if COLS80
        lda #SCALE_PAGE
        sta scale
.endif
                                ; (the Theme page's "use": the buttons'
        jsr Colours             ; strip keeps DoIcons's buttons)
        jsr Screen
        lda #$FF
        jsr FrameRectangle
        jsr TitleBar
        lda #TITLE_LINE         ; the lines: under the title, above the
        jsr HLine               ; buttons, between the list and the page
        lda #BUTTON_LINE
        jsr HLine
        lda #TITLE_LINE
        sta r3L
        lda #BUTTON_LINE
        sta r3H
        lda #<SIDE_LINE
        sta r4L
        lda #>SIDE_LINE
        sta r4H
        lda #$FF
        jsr VerticalLine
        jsr DrawTabs
        jsr DrawSide
        jmp DrawPage

; Screen: r2-r4 = the whole screen.
Screen: lda #0
        sta r2L
        sta r3L
        sta r3H
        lda #199
        sta r2H
        lda #<FULL_RIGHT
        sta r4L
        lda #>FULL_RIGHT
        sta r4H
        rts

; HLine: a full-width line at y A.
HLine:  sta r11L
        lda #0
        sta r3L
        sta r3H
        lda #<FULL_RIGHT
        sta r4L
        lda #>FULL_RIGHT
        sta r4H
        lda #$FF
        jmp HorizontalLine

; DrawSide: the groups' names, the open one marked (chrome.s MarkOn).
DrawSide:
        ldx #0
@name:  stx at
        lda GroupLo,x
        sta r0L
        lda GroupHi,x
        sta r0H
        lda #SIDE_X
        sta r11L
        lda #0
        sta r11H
        txa
        jsr RowTop
        clc
        adc #SIDE_BASE
        sta r1H
        jsr PutString
        ldx at
        inx
        cpx #GROUPS_N
        bcc @name
        lda group
        jmp MarkOn

; SetPage: A = the page (PAGE_*) shown from now on; group = its group.
SetPage:
        sta page
        tax
        lda PageGroup,x
        sta group
        rts

; DrawTabs: the open group's pages as index-card tabs in the title bar,
; right of the line between list and page (x SIDE_LINE + 2 on, y 1-15):
; each one framed with its name, the shown one inverted; their left
; edges in tabX (a word each, one more for the last one's right edge:
; Press). Destroys A, X, Y, r0-r4, r11.
TAB_PAD         = 6             ; the space either side of a tab's name
DrawTabs:
        lda #0                  ; the bar's right part cleared
        jsr SetPattern
        lda #1
        sta r2L
        lda #TITLE_LINE - 1
        sta r2H
        lda #<(SIDE_LINE + 1)
        sta r3L
        lda #>(SIDE_LINE + 1)
        sta r3H
        lda #<(FULL_RIGHT - 1)
        sta r4L
        lda #>(FULL_RIGHT - 1)
        sta r4H
        jsr Rectangle
        lda #TITLE_LINE         ; the line under the bar whole again: the
        jsr HLine               ; shown tab's inversion took its piece out,
                                ; which the new tabs need not cover
        lda #<(SIDE_LINE + 2)
        sta tabX
        lda #>(SIDE_LINE + 2)
        sta tabXH
        ldx group
        lda GroupCount,x
        sta tabN
        lda #0
        sta tab
@tab:   jsr TabName             ; r0 = its name, A its width
        clc
        adc #2 * TAB_PAD
        ldx tab                 ; the next one's left edge
        clc
        adc tabX,x              ; (tabX the low bytes, tabXH the high)
        sta tabX + 1,x
        lda tabXH,x
        adc #0
        sta tabXH + 1,x
        jsr TabBox              ; r2-r4 = its box
        lda #$FF
        jsr FrameRectangle
        jsr TabName
        ldx tab
        lda tabX,x
        clc
        adc #TAB_PAD
        sta r11L
        lda tabXH,x
        adc #0
        sta r11H
        lda #TITLE_Y
        sta r1H
        jsr PutString
        jsr TabPage
        cmp page
        bne @next
        jsr TabBox              ; the shown one inverted (inside its frame)
        inc r2L
        inc r3L
        bne :+
        inc r3H
:       lda r4L
        bne :+
        dec r4H
:       dec r4L
        jsr InvertRectangle
@next:  inc tab
        lda tab
        cmp tabN
        bcc @tab
        rts

; TabName: r0 = tab `tab`'s page name; A = its width (plain).
TabName:
        jsr TabPage
        tax
        lda NameLo,x
        sta r0L
        lda NameHi,x
        sta r0H
        jmp TextWidth

; TabPage: A = tab `tab`'s page (TabPages after the group's first).
TabPage:
        ldx group
        lda GroupFirst,x
        clc
        adc tab
        tax
        lda TabPages,x
        rts

; TabBox: r2-r4 = tab `tab`'s frame (y 2 to the line under the bar).
TabBox: lda #2
        sta r2L
        lda #TITLE_LINE
        sta r2H
        ldx tab
        lda tabX,x
        sta r3L
        lda tabXH,x
        sta r3H
        lda tabX + 1,x
        sec
        sbc #2                  ; (a gap before the next)
        sta r4L
        lda tabXH + 1,x
        sbc #0
        sta r4H
        rts

; DrawPage: the page area cleared, the current page drawn (its
; overlay), or a note for pages still to come.
DrawPage:
        lda #0
.if COLS80
        sta scale               ; (SCALE_PAGE)
.endif
        jsr SetPattern
        lda #PAGE_TOP
        sta r2L
        lda #PAGE_CLEAR
        sta r2H
        lda #<PAGE_LEFT
        sta r3L
        lda #>PAGE_LEFT
        sta r3H
        lda #<(FULL_RIGHT - 1)  ; (inside the frame)
        sta r4L
        lda #>(FULL_RIGHT - 1)
        sta r4H
        jsr Rectangle
        jsr PageColours
        jsr UseSettings         ; (SETTINGS.INI's text for every page: the
                                ; Theme page takes the theme's itself; it
                                ; stayed in force for the next page, so a
                                ; change there went into the theme file)
.if COLS80
        ldx page                ; (what is shown beside it; its scale)
        jsr PageScale
.endif
        ldx page                ; the page's own drawing (its overlay)
        lda DrawLo,x
        sta pageVec
        lda DrawHi,x
        sta pageVec+1
.if COLS80
        lda #0                  ; (no rows yet: help.s Hover)
        sta choiceRows
        lda #$FF
        sta openRow
        jsr @draw
        jsr HelpPage
        jmp Flush
@draw:
.endif
        jmp (pageVec)

; --- the mouse

; Press (otherPressVec; the buttons are DoIcons's): a group's name opens
; that group (its first page), a tab in the title bar shows its page, a
; click in the page goes to its overlay.
Press:  lda mouseData
        bpl :+                  ; (a release: nothing)
        rts
:       lda #0                  ; a real click: no wheel's key code left over, also
        sta keyData             ; from the program before (WheelKeyed; the Drives
                                ; and Serials pages took each click for the wheel)
.if COLS80
        jsr @wide
        ldx page                ; (after a click on the page's own tab too)
        jsr PageScale
        jmp Flush
@wide:  lda #SCALE_PAGE
        sta scale
        jsr MouseUnits
.endif
        lda mouseYPos           ; the title bar: a tab?
        cmp #TITLE_LINE
        bcs :+
        jmp PressTab
:       lda mouseXPos+1
        bne @page
        lda mouseXPos
        cmp #SIDE_W
        bcs @page
        lda mouseYPos           ; the side list: which group?
        sec
        sbc #SIDE_TOP
        bcc PageEnd
        ldx #0
@row:   cmp #SIDE_ROW
        bcc @got
        sbc #SIDE_ROW
        inx
        cpx #GROUPS_N
        bcc @row
        rts
@got:   cpx group
        beq PageEnd
        stx at
        lda group               ; the old name back to normal, the new one
        jsr MarkOff             ; marked, its first page drawn
        ldx at
        stx group
        lda GroupFirst,x
        tax
        lda TabPages,x
        sta page
        lda group
        jsr MarkOn
        jsr DrawTabs
        jmp DrawPage
@page:  lda mouseYPos           ; the page area?
        cmp #PAGE_TOP
        bcc PageEnd
        cmp #PAGE_BOTTOM + 1
        bcs PageEnd
PagePress:
.if COLS80
        ldx page
        jsr PageScale
        jsr MouseUnits
.endif
        ldx page                ; the page's own (its overlay)
        lda PressLo,x
        sta pageVec
        lda PressHi,x
        sta pageVec+1
        jsr @go
        lda repaint             ; the Theme page's "use": all of it again
        beq PageEnd                ; in the theme (from here: an overlay may
        lda #0                  ; not call one)
        sta repaint
        lda #0                  ; above the buttons' strip cleared
        jsr SetPattern
        jsr Screen
        lda #BUTTON_LINE - 1
        sta r2H
        jsr Rectangle
        jmp Repaint
@go:    jmp (pageVec)
PageEnd: rts

; Wheel (keyVector): a click of the mouse's wheel, to the pages with a list
; that scrolls as a press, which they tell by keyData (sbar.s WheelKeyed).
; Other keys nothing.
        .byte WHEEL_MARK        ; (the kernal's filebox.s OvWheel)
Wheel:  jsr WheelKeyed
        bcc @end
        ldx page
        cpx #PAGE_SERIALS
        beq @go
        cpx #PAGE_DRIVES
        bne @end
@go:    jsr PagePress
        lda #0
        sta keyData
@end:   rts

; PressTab (a press in the title bar): the tab under the pointer shown.
PressTab:
        lda #0
        sta tab
@try:   ldx tab
        lda mouseXPos           ; past this tab's right edge?
        cmp tabX + 1,x
        lda mouseXPos+1
        sbc tabXH + 1,x
        bcc @in
        inc tab
        lda tab
        cmp tabN
        bcc @try
        rts
@in:    lda mouseXPos           ; before the first one's left edge: none
        cmp tabX
        lda mouseXPos+1
        sbc tabXH
        bcc @end
        jsr TabPage
        cmp page
        beq @end
        sta page
        jsr DrawTabs
        jmp DrawPage
@end:   rts

; --- the buttons (DoIcons)

; DoOk: the settings written (when changed), then back to the desktop;
; a failed write keeps the application open (the error said).
DoOk:   jsr ThemeAsk        ; (the theme shown, not used: asked; ptheme.s)
        jsr Write
        bcs :+
        jsr FreshAsk            ; (another language: a fresh start?)
        jmp EnterDeskTop
:       rts

; DoSave: the settings written, the application stays.
DoSave: jsr ThemeAsk
        jsr Write
        bcs :+
.if COLS80
        jsr FreshAsk
        jmp DrawPage            ; (its overlay back: help.s looks at its rows)
.else
        jmp FreshAsk
.endif
:       rts

; DoCancel: back to the desktop without writing, the mouse pointer as it is
; in SETTINGS.INI; asked first when something was changed.
DoCancel:
        lda dirty
        ora themeDirty
        beq @leave
        lda #<LeaveDlg
        ldx #>LeaveDlg
        jsr Plain
        cmp #YES
        beq @leave
        rts
@leave: jsr PtrBack             ; (the pointer page shows a choice at once)
        jmp EnterDeskTop

; Stamp: format=1 in section A/X of the text in memory when it has no
; format= yet: the file's own format number (issue #24, DESIGN.md "Upgrades"; a reader that finds
; none takes format 0, the same layout so far). A full text: left as it
; is. Destroys A, X, Y, r0-r2.
Stamp:  sta r0L
        stx r0H
        lda #<KFormat
        sta r1L
        lda #>KFormat
        sta r1H
        jsr IniFind             ; (one there: kept, also a newer
        bcc @r                  ; version's)
        lda #<VFormat
        sta r2L
        lda #>VFormat
        sta r2H
        jmp IniSet
@r:     rts

SGeoultra:      .byte "geoultra", 0
STheme1:        .byte "theme", 0
KFormat:        .byte "format", 0
VFormat:        .byte "1", 0

; Write: SETTINGS.INI written when changed (inifile.inc IniSave). C set
; when it failed (the error shown).
Write:  lda noFile              ; (no Ultimate: nothing to write)
        bne @ok
        lda dirty
        beq @theme
        jsr UseSettings         ; SETTINGS.INI (its paths again: the theme's
        jsr SettingsPaths       ; took inifile.inc's)
        lda #<SGeoultra         ; [geoultra] format=1
        ldx #>SGeoultra
        jsr Stamp
        jsr IniSave
        txa
        bne @fail
        lda #0
        sta dirty
        lda iniBase             ; [serials] to the kernal at once (serials.s
        sta r0L                 ; FE_SERIALS; the user, 2026-11-19)
        lda iniBase+1
        sta r0H
        lda iniLen
        sta r1L
        lda iniLen+1
        sta r1H
        lda #FE_SERIALS
        jsr FileEngine
@theme: lda themeDirty          ; the theme file (the Theme page)
        beq @ok
        jsr UseTheme
        lda #<themePath
        sta r0L
        lda #>themePath
        sta r0H
        lda #<themeTmp
        sta r1L
        lda #>themeTmp
        sta r1H
        jsr IniPaths
        lda #<STheme1           ; [theme] format=1
        ldx #>STheme1
        jsr Stamp
        jsr IniSave
        stx at                  ; (its error, across the switch back)
        jsr UseSettings
        ldx at
        txa
        bne @fail
        lda #0
        sta themeDirty
@ok:    jsr UseSettings
        clc
        rts
@fail:  jsr Hex                 ; "Not saved: error $xx"
        ldx #0
        lda #<failHex
        ldy #>failHex
        jsr Arg
        lda #<T_SET_NOT_SAVED
        ldx #>T_SET_NOT_SAVED
        jsr Phrase
        lda #<FailDlg
        ldx #>FailDlg
        jsr Plain
        sec
        rts

; Ask2 (the Theme page's questions, ptheme.s): the dialog at A/X over the
; page's plain colours, r5 (NameDlg's input) kept; A = its answer. The
; caller draws its part again (moved here from the page: its overlay is
; full).
Ask2:   pha
        txa
        pha
        lda r5L
        pha
        lda r5H
        pha
        jsr PageColours
        pla
        sta r5H
        pla
        sta r5L
        pla
        sta r0H
        pla
        sta r0L
        jmp Dialog              ; (chrome.s: over the desk's colours)

; ThemesFull (the Theme page's copy): no room for another theme file.
ThemesFull:
        ldx #0
        lda #<MaxThemes
        ldy #>MaxThemes
        jsr Arg
        lda #<T_SET_THEMES_MAX
        ldx #>T_SET_THEMES_MAX
        jsr Phrase
        lda #<FullDlg
        ldx #>FullDlg
        jmp Plain

; NoRoom (choice.s): the INI text is full; the change is not made.
NoRoom: lda #<RoomDlg
        ldx #>RoomDlg
        jmp Plain

; BarOn, BarOff (the Theme page's swatch rows, ptheme.s): a one-pixel
; frame round card row `row`'s 16 swatches drawn or taken away, just
; outside their cells (in the page's colours), so a swatch in the
; page's own colour shows too (the user, 2026-11-13). Destroys A, r2-r4.
BarOn:  lda #$FF
        bne BarFrame
BarOff: lda #0
BarFrame:
        pha
        lda row
        asl a
        asl a
        asl a
        sta r2H                 ; (the row's top)
        sec
        sbc #1
        sta r2L
        lda r2H
        clc
        adc #8
        sta r2H
        lda #<(SWATCH_X - 1)
        sta r3L
        lda #>(SWATCH_X - 1)
        sta r3H
        lda #<(SWATCH_X + 8 * 16)
        sta r4L
        lda #>(SWATCH_X + 8 * 16)
        sta r4H
        pla
        jmp FrameRectangle

; Plain: the dialog at A/X over the page's plain colours (a dialog draws
; no colours: the Theme page's swatches and preview showed through; the
; user's test 2026-11-13), then the page drawn again; A = the answer.
Plain:  pha
        txa
        pha
        jsr PageColours
        pla
        sta r0H
        pla
        sta r0L
        jsr Dialog              ; (chrome.s: over the desk's colours)
        pha
        jsr DrawPage
        pla
        rts

; Hex: A as two hex digits in failHex.
Hex:    pha
        lsr a
        lsr a
        lsr a
        lsr a
        jsr Digit
        sta failHex
        pla
        and #$0F
        jsr Digit
        sta failHex + 1
        lda #0
        sta failHex + 2
        rts
Digit:  cmp #10
        bcc :+
        adc #'A' - 10 - 1       ; (C set)
        rts
:       adc #'0'
        rts

; --- data

SIDE_X          = 6
SIDE_BASE       = 11            ; a page name's baseline below its row top

; Each page's drawing and click routines (stubs into its overlay, ovl.s),
; in PAGE_* order.
DrawLo:         .byte <ThemeDraw, <DeskDraw, <SysDraw, <TimeDraw, <DriveDraw, <ReuDraw
                .byte <PtrDraw, <StartDraw, <PrintDraw, <SerDraw, <CompatDraw, <LangDraw, <TasksDraw, <BoxDraw
DrawHi:         .byte >ThemeDraw, >DeskDraw, >SysDraw, >TimeDraw, >DriveDraw, >ReuDraw
                .byte >PtrDraw, >StartDraw, >PrintDraw, >SerDraw, >CompatDraw, >LangDraw, >TasksDraw, >BoxDraw
PressLo:        .byte <ThemePress, <DeskPress, <SysPress, <TimePress, <DrivePress, <ReuPress
                .byte <PtrPress, <StartPress, <PrintPress, <SerPress, <CompatPress, <LangPress, <TasksPress, <BoxPress
PressHi:        .byte >ThemePress, >DeskPress, >SysPress, >TimePress, >DrivePress, >ReuPress
                .byte >PtrPress, >StartPress, >PrintPress, >SerPress, >CompatPress, >LangPress, >TasksPress, >BoxPress
        .assert * - PressHi = PAGES_N, error, "a press routine per page"

; The groups (the side list) and their pages (the tabs), the user's
; grouping of 2026-12-10: Look (Theme, Desktop, Pointer), System (System,
; Start, Time, Language), Storage (Drives, REU, Tasks: 2026-12-13),
; Printing, Programs
; (Compatibility, Serials, File boxes: 2026-12-16).
GroupLo:        .byte <(TX_BASE + T_SET_G_LOOK), <(TX_BASE + T_SET_G_SYSTEM), <(TX_BASE + T_SET_G_STORAGE)
                .byte <(TX_BASE + T_SET_G_PRINTING), <(TX_BASE + T_SET_G_PROGRAMS)
GroupHi:        .byte >(TX_BASE + T_SET_G_LOOK), >(TX_BASE + T_SET_G_SYSTEM), >(TX_BASE + T_SET_G_STORAGE)
                .byte >(TX_BASE + T_SET_G_PRINTING), >(TX_BASE + T_SET_G_PROGRAMS)
GroupFirst:     .byte 0, 3, 7, 10, 11           ; (into TabPages)
; (Counts: each group's tabs, checked against TABS_MAX: tabX holds no
; more; the twenty-first sweep's open point, 2026-12-16.)
.macro Counts c0, c1, c2, c3, c4
        .assert c0 <= TABS_MAX && c1 <= TABS_MAX && c2 <= TABS_MAX && c3 <= TABS_MAX && c4 <= TABS_MAX, error, "settings.s: a group with more tabs than TABS_MAX"
        .byte c0, c1, c2, c3, c4
.endmacro
GroupCount:     Counts 3, 4, 3, 1, 3
TabPages:       .byte PAGE_THEME, PAGE_DESKTOP, PAGE_POINTER
                .byte PAGE_SYSTEM, PAGE_START, PAGE_TIME, PAGE_LANG
                .byte PAGE_DRIVES, PAGE_REU, PAGE_TASKS
                .byte PAGE_PRINT
                .byte PAGE_COMPAT, PAGE_SERIALS, PAGE_BOXES
        .assert * - TabPages = PAGES_N, error, "every page in a group"
PageGroup:      .byte 0, 0, 1, 1, 2, 2, 0, 1, 3, 4, 4, 1, 2, 4 ; (PAGE_* order)
        .assert * - PageGroup = PAGES_N, error, "a group per page"
        .assert GroupLo + GROUPS_N = GroupHi, error, "a name per group"
; The pages' names (the tabs), in PAGE_* order.
NameLo:         .byte <(TX_BASE + T_TAB_LOOK_THEME), <(TX_BASE + T_TAB_LOOK_DESKTOP), <(TX_BASE + T_TAB_SYS_SYSTEM)
                .byte <(TX_BASE + T_TAB_SYS_TIME), <(TX_BASE + T_TAB_STOR_DRIVES), <(TX_BASE + T_TAB_STOR_REU)
                .byte <(TX_BASE + T_TAB_LOOK_POINTER), <(TX_BASE + T_TAB_SYS_START), <(TX_BASE + T_TAB_PRINT)
                .byte <(TX_BASE + T_TAB_PROG_SERIALS), <(TX_BASE + T_TAB_PROG_COMPAT), <(TX_BASE + T_TAB_SYS_LANGUAGE)
                .byte <(TX_BASE + T_TAB_STOR_TASKS), <(TX_BASE + T_TAB_PROG_BOXES)
NameHi:         .byte >(TX_BASE + T_TAB_LOOK_THEME), >(TX_BASE + T_TAB_LOOK_DESKTOP), >(TX_BASE + T_TAB_SYS_SYSTEM)
                .byte >(TX_BASE + T_TAB_SYS_TIME), >(TX_BASE + T_TAB_STOR_DRIVES), >(TX_BASE + T_TAB_STOR_REU)
                .byte >(TX_BASE + T_TAB_LOOK_POINTER), >(TX_BASE + T_TAB_SYS_START), >(TX_BASE + T_TAB_PRINT)
                .byte >(TX_BASE + T_TAB_PROG_SERIALS), >(TX_BASE + T_TAB_PROG_COMPAT), >(TX_BASE + T_TAB_SYS_LANGUAGE)
                .byte >(TX_BASE + T_TAB_STOR_TASKS), >(TX_BASE + T_TAB_PROG_BOXES)
        .assert * - NameHi = PAGES_N, error, "a name per page"
IniName:        .byte "SETTINGS.INI", 0
TmpName:        .byte "SETTINGS.TMP", 0

Buttons:        .byte 3                 ; DoIcons: three, the pointer on OK
.if COLS80
                .word (BUTTON_OK_X * 8 + BUTTON_CARDS * 4) * 2
.else
                .word BUTTON_OK_X * 8 + BUTTON_W / 2
.endif
                .byte BUTTON_Y + 8
                .word ButtonIcon
                .byte BUTTON_OK_X | BTN_WIDE, BUTTON_Y, BUTTON_CARDS | BTN_WIDE, 16
                .word DoOk
                .word ButtonIcon
                .byte (BUTTON_OK_X + STEP_CARDS) | BTN_WIDE, BUTTON_Y, BUTTON_CARDS | BTN_WIDE, 16
                .word DoCancel
                .word ButtonIcon
                .byte (BUTTON_OK_X + 2 * STEP_CARDS) | BTN_WIDE, BUTTON_Y, BUTTON_CARDS | BTN_WIDE, 16
                .word DoSave
; Three buttons of 7 cards (6 until the texts moved to the tables: the
; German "speichern" is 48 pixels in bold), a card between them and one free
; at the right edge (the user, 2026-12-24: they touched, and Save's shadow
; broke the window's frame).
BUTTON_CARDS    = 7                     ; (the Makefile's ButtonIcon: as wide)
STEP_CARDS      = BUTTON_CARDS + 1
BUTTON_STEP     = STEP_CARDS * 8
.if COLS80                              ; (the icons doubled: cards 32 to 79; the
BTN_WIDE        = $80                   ; words' places in units, 2 for 3 pixels)
BUTTON_W        = (BUTTON_CARDS * 8 - 2) * 4 / 3
.else
BTN_WIDE        = 0
BUTTON_W        = BUTTON_CARDS * 8 - 2       ; (mkicons.py: the frame, the shadow)
.endif
BUTTON_BASE     = 9                     ; the word's baseline
WordLo:         .byte <(TX_BASE + T_SET_OK), <(TX_BASE + T_SET_CANCEL), <(TX_BASE + T_SET_SAVE)
WordHi:         .byte >(TX_BASE + T_SET_OK), >(TX_BASE + T_SET_CANCEL), >(TX_BASE + T_SET_SAVE)
.if COLS80
WordX:          .byte <(BUTTON_OK_X * 32 / 3), <((BUTTON_OK_X * 8 + BUTTON_STEP) * 4 / 3), <((BUTTON_OK_X * 8 + 2 * BUTTON_STEP) * 4 / 3)
WordXH:         .byte >(BUTTON_OK_X * 32 / 3), >((BUTTON_OK_X * 8 + BUTTON_STEP) * 4 / 3), >((BUTTON_OK_X * 8 + 2 * BUTTON_STEP) * 4 / 3)
.else
WordX:          .byte <(BUTTON_OK_X * 8), <(BUTTON_OK_X * 8 + BUTTON_STEP), <(BUTTON_OK_X * 8 + 2 * BUTTON_STEP)
WordXH:         .byte >(BUTTON_OK_X * 8), >(BUTTON_OK_X * 8 + BUTTON_STEP), >(BUTTON_OK_X * 8 + 2 * BUTTON_STEP)
.endif
BUTTON_OK_X     = 16                    ; (cards: OK 16, Cancel 24, Save 32)
        .assert BUTTON_OK_X + 3 * STEP_CARDS <= 40, error, "settings.s: the buttons past the screen"

LeaveDlg:       .byte DEF_DB_POS | 1
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_1_Y + 6
                .word TX_BASE + T_SET_LEAVE
                .byte YES, 1, DBI_Y_2
                .byte NO, DBI_X_2, DBI_Y_2
                .byte 0
FailDlg:        .byte DEF_DB_POS | 1
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_1_Y + 6
                .word phraseBuf
                .byte OK, 1, DBI_Y_2
                .byte 0
RoomDlg:        .byte DEF_DB_POS | 1
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_1_Y + 6
                .word TX_BASE + T_SET_INI_FULL
                .byte OK, 1, DBI_Y_2
                .byte 0
FullDlg:        .byte DEF_DB_POS | 1
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_1_Y + 6
                .word phraseBuf
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_2_Y + 6
                .word TX_BASE + T_SET_THEMES_DEL
                .byte OK, 1, DBI_Y_2
                .byte 0
MaxThemes:      .byte .sprintf("%d", THEMES_MAX), 0

        .include "buttonicon.inc"

        .include "ini.inc"
        .include "inifile.inc"

        .segment "BSS"

page:           .res 1          ; the page shown (PAGE_*)
group:          .res 1          ; its group (the side list's mark)
tab:            .res 1          ; DrawTabs, PressTab: a tab
tabN:           .res 1          ; the open group's tabs
tabX:           .res TABS_MAX + 1 ; their left edges (low bytes), then
tabXH:          .res TABS_MAX + 1 ; the high ones; the last: a right edge
startOpts:      .res 1          ; Start's r0L
at:             .res 1
wordW:          .res 1          ; ButtonTexts: a word's width
failHex:        .res 3          ; Write: the error's two digits
langNew:        .res 1          ; the Language page changed, not saved yet (pcompat.s:
newFormats:     .res 3          ; NEW_LANG, NEW_FORMATS; guDates, guDecimal, guHours)
dirty:          .res 1          ; something changed since the last write
noFile:         .res 1          ; nothing to write (no Ultimate)
iniText:        .res INI_MAX + 1 ; SETTINGS.INI's text and its zero
themeText:      .res THEME_MAX + 1 ; a theme file's text (the Theme page)
bpath:          .res 128        ; the Drives page's browser (pdrives.s,
tpath:          .res 146        ; kept in the core: its overlay is full):
kinds:          .res NAMES_MAX  ; the folder, a path built, the entries'
names:          .res NAMES_MAX * NAME_LEN ; kinds and names (settings.inc)
repaint:        .res 1          ; the Theme page's "use": DrawAll after its
                                ; click (Press)
bOwner:         .res 1          ; 1: bpath holds the Drives page's folder
                                ; (pdrives.s Home, BrowseStart set it;
                                ; pstart.s clears it where it takes bpath
                                ; for its own use; 0 from Load; #76)
curText:        .res 1          ; ini.inc's text: 0 SETTINGS.INI, 1 the theme
textLenLo:      .res 2          ; the other text's length while one is used
textLenHi:      .res 2
themeDirty:     .res 1          ; the theme's text changed since written
themeLoaded:    .res 1          ; the Theme page read its theme (once)
themeNo:        .res 1          ; the theme shown (themeNames)
themeCount:     .res 1          ; theme files listed
themePart:      .res 1          ; the part shown (themedef.inc's lines)
themeNames:     .res THEMES_MAX * THEME_NAME ; the theme files' names
themePath:      .res THEME_NAME + 11 ; "THEMES/<name>.ini" (inifile.inc),
themeTmp:       .res THEME_NAME + 11 ; "THEMES/<name>.tmp"
