; GUru: the right mouse button's menu for what is under the pointer (docs/design/GURU.md "The right
; mouse button"). It runs its own loop, as GUlliver's (src/gulliver/ctx.s) and the desktop's do,
; and only says what was chosen; guru.s does it (Do). Its box is made of whole cells, for its
; colours. A part (far.s): it has no variables of its own.
; Own code.

        .include "geos.inc"
        .include "guru.inc"

        .import state, wide, cols, feVec, BarColours, Flush, CursorOff, RowText, Home, out, fListPress
        .export CtxMenu, ctxTop, ctxBottom

Rectangle       = $C124         ; GEOS jump table
FrameRectangle  = $C127
InvertRectangle = $C12A
SetPattern      = $C139
PutString       = $C148
UseSystemFont   = $C14B
GetNextChar     = $C2A7
ITEM_H          = 14            ; as GEOS's menus
BOX_CELLS       = 21            ; of 8 dots; of 16 in 80 columns:
BOX_CELLS80     = 11
NONE            = $FF
POINTER         = 5             ; from feVec: the kernal's extension that draws the pointer in 80 columns
SCREEN_CELLS    = 40

        .segment "BSS"

ctxTop:         .res 1          ; the rows of cells that it lies on
ctxBottom:      .res 1
group:          .res 1          ; its place in Groups
items:          .res 1
hover:          .res 1
at:             .res 1
y0:             .res 1
y1:             .res 1
x0:             .res 2
x1:             .res 2
word:           .res 1          ; where a word begins and ends in its row
wordEnd:        .res 1

        .segment "MENU"

; CtxMenu: A = DO_*, N set: nothing chosen. C set: there was no menu.
CtxMenu:
        jsr Which
        bmi @none
        jsr Flush               ; (the mark; the cursor may come with it)
        jsr CursorOff
        jsr Popup
        cmp #NONE
        beq @r
        clc
        adc group
        tax
        lda Groups,x
@r:     clc
        rts
@none:  lda #NONE
        sec
        rts

; Which: X = group = the menu for what is under the pointer; N set: none.
Which:  lda state
        cmp #S_LIVE
        beq @live
        cmp #S_LIST
        beq @list
        ldx #G_READ
        cmp #S_END
        beq @is
        ldx #G_NONE
        bne @is
@list:  lda #$80
        jsr fListPress          ; (marks it; back in this part)
        ldx #G_PAGE
        bcs @is
        ldx #G_BOARD
        bcc @is                 ; (always)
@live:  jsr Address
        ldx #G_BOARDS
        bcs @is
        ldx #G_ADDRESS
@is:    stx group
        txa
        rts

; Address: the word under the pointer at `out`, when it is a web address: with "http://" before
; it when it has none. C set: it is none.
Address:
        lda mouseXPos + 1       ; its column: 320 / 40: 8 dots, 80 of them: 4; 640 dots: twice that
        sta y1
        lda mouseXPos
        lsr y1
        ror
        lsr y1
        ror
        ldy cols
        cpy #COLS_MAX
        beq :+
        lsr y1
        ror
:       bit wide
        bpl :+
        lsr y1
        ror
:       sta word
        lda mouseYPos
        lsr
        lsr
        lsr
        tax
        jsr RowText
        lda #0
        sta out,y
        sty wordEnd
        jsr Home
        ldx word
        cpx wordEnd
        bcs @no
@from:  lda out,x               ; back to its beginning
        jsr Part
        bcs @first
        dex
        bpl @from
@first: inx
        stx word
        ldy #0                  ; the word at the start of `out`
@copy:  lda out,x
        jsr Part
        bcs @end
        sta out,y
        inx
        iny
        bne @copy
@end:   lda #0
        sta out,y
@tail:  dey                     ; a full stop behind it is the sentence's
        bmi @no
        lda out,y
        ldx #TAILS - 1
@t:     cmp Tails,x
        beq @cut
        dex
        bpl @t
        bmi @is
@cut:   lda #0
        sta out,y
        beq @tail
@is:    ldx #0                  ; "http", "gopher:", "www."
        ldy #0
@s:     lda Schemes,x
        beq @yes
        lda out,y
        ora #$20
        cmp Schemes,x
        bne @next
        inx
        iny
        bne @s
@next:  inx                     ; (to the next one)
        lda Schemes - 1,x
        bne @next
        ldy #0
        lda Schemes,x
        bne @s
        jsr Bare                ; none of these: "idreamtin8bits.com/files"?
        bcc @add
@no:    sec
        rts
@yes:   lda Schemes - 1,x
        cmp #'.'
        bne @got
@add:
        ldy #COLS_MAX + 1 - HTTP_LEN - 1        ; seven places on (the longest row's word has no room for
        lda #0                  ; more: cut there)
        sta out + COLS_MAX + 1 - HTTP_LEN
@on:    lda out,y
        sta out + HTTP_LEN,y
        dey
        bpl @on
        lda #0
        sta out + COLS_MAX + 1
        ldx #HTTP_LEN - 1
@http:  lda Http,x
        sta out,x
        dex
        bpl @http
@got:   clc
        rts
; Part: C clear: the letter A belongs to a word. Keeps A, X, Y.
Part:   cmp #' ' + 1
        bcc @no
        cmp #'<'
        beq @no
        cmp #'>'
        beq @no
        cmp #'"'
        beq @no
        cmp #'('
        beq @no
        clc
        rts
@no:    sec
        rts
; Bare: C clear: `out` begins as a web address without a scheme: names with dots between, up to its end or a "/",
; the last of two letters (a country) or one of Ends. So "readme.txt", "1.5", a mail address and "a.org:6510"
; (a board) are none. Destroys A, X, Y, word, wordEnd.
Bare:   ldy #0
        sty wordEnd             ; where the last name begins; 0: no dot yet
        sty word                ; where this one does
@ch:    lda out,y
        beq @end
        cmp #'/'
        beq @end
        cmp #'.'
        beq @dot
        cmp #'-'
        beq @next
        cmp #'0'
        bcc @no
        cmp #'9' + 1
        bcc @next
        jsr Alpha
        bcs @no
@next:  iny
        bne @ch
@dot:   cpy word                ; (nothing before it)
        beq @no
        iny
        sty word
        sty wordEnd
        bne @ch                 ; (always)
@end:   lda wordEnd
        beq @no
        tya                     ; its length
        sec
        sbc wordEnd
        cmp #2
        bne @list
        ldy wordEnd
        lda out,y
        jsr Alpha
        bcs @r
        lda out + 1,y
        jmp Alpha
@list:  sta word                ; one of Ends, as long as that?
        ldx #0
@one:   lda Ends,x
        beq @no
        cmp word
        bne @skip
        txa
        pha
        ldy wordEnd
@same:  inx
        lda Ends,x
        cmp #' '
        bcc @yes                ; (the next one's length, or the end)
        lda out,y
        ora #$20
        cmp Ends,x
        bne @other
        iny
        bne @same
@yes:   pla
        clc
        rts
@other: pla
        tax
@skip:  txa                     ; to the next one
        sec
        adc Ends,x
        tax
        bne @one                ; (always)
@no:    sec
@r:     rts
; Alpha: C clear: A is a letter.
Alpha:  ora #$20
        cmp #'a'
        bcc @not
        cmp #'z' + 1
        rts
@not:   sec
        rts
Ends:           .byte 3, "com", 3, "org", 3, "net", 3, "edu", 3, "gov", 3, "dev", 3, "app", 4, "info", 6, "online", 0

Schemes:        .byte "http://", 0, "https://", 0, "gopher://", 0, "www.", 0, 0
Http:           .byte "http://"
HTTP_LEN        = * - Http
Tails:          .byte ".,;:!?)]'*"
TAILS           = * - Tails

; Popup: the menu at the pointer. A = the item that was clicked, from 0; NONE: closed without.
Popup:  ldx group               ; its items
        ldy #$FF
@count: iny
        lda Groups,x
        inx
        cmp #0
        bpl @count
        sty items
        ldx items               ; its height, in whole cells
        jsr ItemDy
        clc
        adc #1 + 7
        lsr
        lsr
        lsr
        sta y1                  ; (the rows)
        lda #ROWS
        sec
        sbc y1
        sta y0                  ; the last one it can begin in
        lda mouseYPos
        lsr
        lsr
        lsr
        cmp y0
        bcc :+
        lda y0
:       sta ctxTop
        clc
        adc y1
        sbc #0                  ; (C is clear: - 1)
        sta ctxBottom
        lda ctxTop
        asl
        asl
        asl
        sta y0
        lda ctxBottom
        asl
        asl
        asl
        ora #7
        sta y1
        lda mouseXPos + 1       ; the column
        lsr
        lda mouseXPos
        ror
        lsr
        lsr
        ldx #BOX_CELLS
        bit wide
        bpl :+
        lda mouseXPos + 1
        sta x0
        lda mouseXPos
        lsr x0
        ror
        lsr x0
        ror
        lsr
        lsr
        ldx #BOX_CELLS80
:       stx x1
        sta x0
        lda #SCREEN_CELLS
        sec
        sbc x1
        cmp x0
        bcs :+
        sta x0
:       lda x0
        sta r0H
        clc
        adc x1
        sbc #0                  ; (- 1)
        sta x1
        ldx ctxTop
        ldy ctxBottom
        jsr BarColours
        lda x1                  ; in dots
        clc
        adc #1
        jsr Dots
        sec
        sbc #1
        sta x1
        txa
        sbc #0
        sta x1 + 1
        lda x0
        jsr Dots
        sta x0
        stx x0 + 1
        jsr UseSystemFont
        lda #0
        sta currentMode
        jsr SetPattern
        jsr BoxRegs
        jsr Rectangle
        jsr BoxRegs
        lda #$FF
        jsr FrameRectangle
        lda #0
        sta at
@item:  lda at                  ; the items' texts
        clc
        adc group
        tax
        ldy Groups,x
        lda TextLo,y
        sta r0L
        lda TextHi,y
        sta r0H
        lda x0
        clc
        adc #6
        sta r11L
        lda x0 + 1
        adc #0
        sta r11H
        ldx at
        jsr ItemDy
        clc
        adc y0
        adc #10
        sta r1H
        jsr PutString
        inc at
        lda at
        cmp items
        bcc @item
        lda #NONE
        sta hover
        jsr NoPress             ; (one from before the menu)
; the pointer followed
@loop:  bit wide
        bpl :+
        jsr Pointer
:       jsr Under
        cmp hover
        beq @input
        pha
        lda hover
        jsr Invert
        pla
        sta hover
        jsr Invert
@input: bit guMouse2            ; the right button again, RUN/STOP: closed
        bvs @closed
        jsr GetNextChar
        cmp #KEY_STOP
        beq @none
        lda pressFlag
        and #MOUSE_BIT
        beq @loop
        jsr NoPress
        lda mouseData
        bmi @loop               ; (let go)
        jmp Under
@closed:
        php
        sei
        lda guMouse2
        and #$FF - $40
        sta guMouse2
        plp
@none:  lda #NONE
        rts

NoPress:
        php
        sei
        lda pressFlag
        and #$FF - MOUSE_BIT
        sta pressFlag
        plp
        rts

; Dots: cell A's first dot: X/A.
Dots:   ldx #0
        stx at
        asl
        asl
        asl
        rol at
        bit wide
        bpl :+
        asl
        rol at
:       ldx at
        rts

; Pointer: 80 columns: MainLoop draws it, which waits now.
Pointer:
        lda feVec
        clc
        adc #POINTER
        sta r0L
        lda feVec + 1
        adc #0
        sta r0H
        jmp (r0)

; ItemDy: A = item X's first dot below the menu's top. Destroys X.
ItemDy: lda #1
@one:   dex
        bmi @r
        clc
        adc #ITEM_H
        bne @one
@r:     rts

; Under: A = the item under the pointer, NONE outside.
Under:  lda mouseXPos
        cmp x0
        lda mouseXPos + 1
        sbc x0 + 1
        bcc @none
        lda x1
        cmp mouseXPos
        lda x1 + 1
        sbc mouseXPos + 1
        bcc @none
        lda mouseYPos
        sec
        sbc y0
        bcc @none
        beq @none
        sbc #1                  ; (C is set)
        ldx #$FF
@div:   inx
        sbc #ITEM_H
        bcs @div
        cpx items
        bcs @none
        txa
        rts
@none:  lda #NONE
        rts

; Invert: item A turned (NONE: nothing).
Invert: cmp #NONE
        beq @r
        tax
        jsr ItemDy
        clc
        adc y0
        pha
        jsr BoxRegs
        pla
        sta r2L
        clc
        adc #ITEM_H - 1
        sta r2H
        inc r3L                 ; (within the frame; a cell's first dot: no carry)
        dec r4L                 ; (nor here: a cell's last)
        jmp InvertRectangle
@r:     rts

BoxRegs:
        lda y0
        sta r2L
        lda y1
        sta r2H
        ldx #3
@c:     lda x0,x
        sta r3L,x
        dex
        bpl @c
        rts
        .assert x1 = x0 + 2 && r4L = r3L + 2, lderror, "menu.s: BoxRegs"

; The menus: DO_* each, NONE ends one.
Groups:
G_BOARD         = * - Groups
        .byte DO_CALL, DO_EDIT, DO_UP, DO_DOWN, DO_REMOVE, NONE
G_PAGE          = * - Groups
        .byte DO_ASK, DO_NEW, DO_BOOKS, NONE
G_BOARDS        = * - Groups
        .byte DO_COPY, DO_PASTE, DO_LOOK, DO_SAVE, DO_XMODEM, DO_PUNTER, DO_HANG, NONE
G_ADDRESS       = * - Groups
        .byte DO_WEB, DO_ADDRESS, DO_COPY, DO_PASTE, DO_LOOK, NONE
G_READ          = * - Groups
        .byte DO_COPY, DO_LOOK, DO_SAVE, DO_LEAVE, NONE
G_NONE          = $80

.define Texts TCall, TEdit, TRemove, TUp, TDown, TNew, TAsk, TBooks, TCopy, TPaste, TLook, TSave, TXmodem, TPunter, THang, TWeb, TAddress, TLeave
TextLo: .lobytes Texts
TextHi: .hibytes Texts
        .assert * - TextHi = DO_COUNT, error, "menu.s: a text for each DO_*"
TCall:          .byte "call this board", 0
TEdit:          .byte "change it", 0
TRemove:        .byte "remove it", 0
TUp:            .byte "move it up", 0
TDown:          .byte "move it down", 0
TNew:           .byte "a new board for the list", 0
TAsk:           .byte "call another address", 0
TBooks:         .byte "address books", 0
TCopy:          .byte "copy the screen", 0
TPaste:         .byte "paste the text", 0
TLook:          .byte "look back", 0
TSave:          .byte "save the session", 0
TXmodem:        .byte "receive with XMODEM", 0
TPunter:        .byte "receive with Punter", 0
THang:          .byte "hang up, to the list", 0
TWeb:           .byte "open it in GUlliver", 0
TAddress:       .byte "copy the address", 0
TLeave:         .byte "back to the list", 0
