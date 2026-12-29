; frame: the frame of a GEOS application: a screen, a menu, an icon table and
; a dialogue box. It runs on GEOS 2.0 and on GeoUltra, and on a C128 in 40 and in
; 80 columns: there it asks the kernal to double the x coordinates.
; Build: docs/reference/DEVELOPER_GUIDE.md, "Building".

        .include "ex.inc"
        .segment "CODE"

; GEOS calls this once. Afterwards rts: MainLoop waits for the user and calls
; the routines named in the tables below.
Start:  bit c128Flag            ; only a C128's kernal knows DOUBLE_W: a C64's
        bpl @c64                ; takes it as part of the number
        jsr Wide
@c64:   lda #2                  ; the screen in GEOS's usual grey
        jsr SetPattern
        lda #0
        sta r2L
        lda #199
        sta r2H
        lda #0
        sta r3L
        sta r3H
        lda rightMargin
        sta r4L
        lda rightMargin+1
        sta r4H
        jsr Rectangle
        LoadW r0L, Icons        ; every application needs an icon table
        jsr DoIcons
        LoadW r0L, Menu
        lda #0                  ; the pointer over the menu's first item
        jmp DoMenu

; Wide: DOUBLE_W into the high byte of every x coordinate in the menus, and
; DOUBLE_B into the box's cards. In 40 columns the kernal ignores them.
Wide:   ldx #WIDE_N - 1
@next:  lda WideLo,x
        sta r0L
        lda WideHi,x
        sta r0H
        ldy #0
        lda (r0L),y
        ora #>DOUBLE_W
        sta (r0L),y
        dex
        bpl @next
        rts

; Menu routines. GotoFirstMenu first: it closes the menu.
About:  jsr GotoFirstMenu
        LoadW r0L, Box
        jmp DoDlgBox            ; back when OK is clicked, r0L = OK

Quit:   jsr GotoFirstMenu
        jmp EnterDeskTop

; The main menu: top, bottom, left, right, the number of items; then for each
; item its text, its type and its submenu or routine.
Menu:   .byte 0, 14
MenuL:  .word 0
MenuR:  .word 34
        .byte HORIZONTAL | 1
        .word TxtGeos
        .byte SUB_MENU
        .word Geos

Geos:   .byte 15, 15 + 2 * 14 + 1
GeosL:  .word 0
GeosR:  .word 64
        .byte VERTICAL | 2
        .word TxtAbout
        .byte MENU_ACTION
        .word About
        .word TxtQuit
        .byte MENU_ACTION
        .word Quit

; One icon without a picture: the least GEOS asks for.
Icons:  .byte 1
        .word 0                 ; where the pointer goes
        .byte 0
        .word 0                 ; no picture: not drawn, not clickable
        .byte 0, 0, 1, 1
        .word 0

; The box: GEOS's usual place and size, two lines of text and OK.
Box:    .byte DEF_DB_POS | 1
        .byte DBTXTSTR, 16, 32
        .word TxtBox1
        .byte DBTXTSTR, 16, 48
        .word TxtBox2
        .byte OK, 1, 72
        .byte 0

WideLo: .byte <(MenuL+1), <(MenuR+1), <(GeosL+1), <(GeosR+1)
WIDE_N  = * - WideLo
WideHi: .byte >(MenuL+1), >(MenuR+1), >(GeosL+1), >(GeosR+1)

TxtGeos:        .byte "geos", 0
TxtAbout:       .byte "about", 0
TxtQuit:        .byte "quit", 0
TxtBox1:        .byte "Frame", 0
TxtBox2:        .byte "The frame of an application.", 0
