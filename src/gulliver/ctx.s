; GUlliver: the right mouse button's menu for what is under the pointer (docs/design/
; GULLIVER.md "The right mouse button"). It runs its own loop, as the desktop's does, and only
; says what was chosen: ctxDo; gulliver.s does it (CtxDoes), and keeps what is under the menu. This code runs in the borrowed
; background screen (marks.s Overlay).
; Own code.

        .include "geos.inc"
        .include "web.inc"
        .include "doc.inc"

        .import PageFlush, LineOf, LineGet, ReuDo, selUntil, selFrom, selOn, selPic, PlaceAt, inLine, LinkAt, LinkGet, picLink, PicIs, textBuf, wide, barX, SysFont, message, feVec, entry
        .export Ctx, ctxDo, ctxRect, ctxFirst

Rectangle       = $C124         ; GEOS jump table
FrameRectangle  = $C127
InvertRectangle = $C12A
SetPattern      = $C139
PutString       = $C148
GetNextChar     = $C2A7
FetchRAM        = $C2CB
DOC_BANK        = 1             ; (page.s has the banks)
ITEM_H          = 14            ; as GEOS's menus
BOX_W           = 154
NONE            = $FF
POINTER         = 5             ; from feVec: the kernal's extension that draws the pointer in 80 columns

        .segment "BSS"

ctxDo:          .res 1          ; CD_*; 0: nothing
ctxRect:        .res 6          ; the menu as Rectangle has it in r2 to r4
ctxFirst:       .res 1          ; its group's place in Groups; N set: no menu

        .segment "CTX"

.macro Text at                  ; A/Y = a text
        lda #<(at)
        ldy #>(at)
.endmacro

Ctx:    jsr NoRight             ; (seen)
        lda #0
        sta ctxDo
        lda entry
        cmp #CTX_OPEN
        beq @open
        jsr Which
        sta ctxFirst
        bmi @r
        jmp Where
@open:  jsr Popup
        cmp #NONE
        beq @r
        clc
        adc first
        tax
        lda Groups,x
        sta ctxDo
        cmp #CD_PAINT
        beq :+
        cmp #CD_KEEPIT
        bne :++
:       jsr Name
        jmp @r
:       cmp #CD_ORIGINAL        ; the Companion's "/pic?" is made "/get?", which gives it as it is
        bne @r
        ldx #2
@get:   lda TGetPath,x
        sta textBuf + 1,x
        dex
        bpl @get
@r:     Text message            ; (it stays)
        rts

TGetPath:       .byte "get"
pos:            .res 2, 0
many:           .res 1, 0
skip:           .res 1, 0
char:           .res 1, 0
first:          .res 1, 0       ; the group's place in Groups
count:          .res 1, 0
hover:          .res 1, 0
at:             .res 1, 0
y0:             .res 1, 0       ; (in this order: ctxRect)
y1:             .res 1, 0
x0:             .res 2, 0
x1:             .res 2, 0

; Which: A = X = first = the group for what is under the pointer; N set: none.
Which:  ldx #G_NONE
        lda mouseYPos
        cmp #TOOL_Y
        bcc @is
        cmp #STATUS_Y - 1
        bcs @is
        ldx #G_ADDRESS
        cmp #BAR_Y
        bcc @is
        ldx #G_SELECTED
        lda selOn
        bne @is
        sta selPic
        sta selPic + 1
        jsr PlaceAt
        bcs @page
        sta selFrom             ; (for Name)
        stx selFrom + 1
        lda inLine + LN_STYLE   ; a picture?
        and #LS_PICTURE
        cmp #LS_PICTURE
        bne @link
        lda inLine + LN_LINK
        sta selPic
        ldx inLine + LN_LINK + 1
        stx selPic + 1
        sec                     ; (its link: they count from 1 there)
        sbc #1
        bcs :+
        dex
:       jsr @get
        ldx #G_PICTURE
        bcc @is
@page:  ldx #G_PAGE
@is:    stx first
        txa
        rts
@link:  jsr LinkAt
        bcs @page
        jsr @get
        bcs @page
        jsr PicIs               ; one that is not loaded yet
        ldx #G_UNLOADED
        bcc @is
        ldx #G_OWN              ; "gulliver:...": only to open; so is what is no address
        lda textBuf
        cmp #'g'
        bne :+
        lda textBuf + 1
        cmp #'u'
        beq @is
:       ldx #G_LINK
        bne @is
@get:   sta picLink
        stx picLink + 1
        jmp LinkGet

; Count: count = the items of the menu `first`.
Count:  ldx first
        ldy #$FF
@count: iny
        lda Groups,x
        inx
        cmp #0
        bne @count
        sty count
        rts

; Where: ctxRect: the menu's place at the pointer.
Where:  jsr Count
        lda mouseXPos           ; its place: at the pointer, whole on the screen
        ldx mouseXPos + 1
        sta x0
        stx x0 + 1
        clc
        adc #BOX_W
        sta x1
        txa
        adc #0
        sta x1 + 1
        lda barX
        cmp x1
        lda barX + 1
        sbc x1 + 1
        bcs @y
        lda barX
        sta x1
        sbc #BOX_W - 1          ; (C is clear)
        sta x0
        lda barX + 1
        sta x1 + 1
        sbc #0
        sta x0 + 1
@y:     ldx count
        jsr ItemDy
        clc
        adc #1
        sta y1                  ; (its height)
        lda #STATUS_Y - 3       ; (above the status line)
        sec
        sbc y1
        cmp mouseYPos
        bcc :+
        lda mouseYPos
:       sta y0
        clc
        adc y1
        sta y1
        ldx #5
@keep:  lda y0,x
        sta ctxRect,x
        dex
        bpl @keep
        Text message
        rts

; Popup: the menu at ctxRect. A = the item that was clicked, from 0; NONE: closed without.
Popup:  ldx #5
@rect:  lda ctxRect,x
        sta y0,x
        dex
        bpl @rect
        lda ctxFirst
        sta first
        jsr Count
        jsr SysFont
        jsr BoxRegs
        lda #0
        jsr SetPattern
        jsr Rectangle
        jsr BoxRegs
        lda #$FF
        jsr FrameRectangle
        lda #0
        sta at
@item:  lda at                  ; the items' texts
        clc
        adc first
        tax
        lda Groups,x
        asl
        tax
        lda Texts - 2,x
        sta r0L
        lda Texts - 1,x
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
        cmp count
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
@input: lda guMouse2            ; the right button again, RUN/STOP: closed
        and #$40
        bne @closed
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
        jsr NoRight
@none:  lda #NONE
        rts

NoRight:
        php
        sei
        lda guMouse2
        and #$FF - $40
        sta guMouse2
        plp
        rts
NoPress:
        php
        sei
        lda pressFlag
        and #$FF - MOUSE_BIT
        sta pressFlag
        plp
        rts

; Pointer: 80 columns: MainLoop draws it, which waits now.
Pointer:
        lda feVec
        clc
        adc #POINTER
        sta @draw + 1
        lda feVec + 1
        adc #0
        sta @draw + 2
@draw:  jmp $FFFF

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
        cpx count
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
        inc r3L                 ; (within the frame)
        bne :+
        inc r3H
:       lda r4L
        bne :+
        dec r4H
:       dec r4L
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
        .assert x1 = x0 + 2 && r4L = r3L + 2, error, "ctx.s: BoxRegs"

; The menus: CD_* each, 0 ends one.
Groups:
G_PAGE          = * - Groups
        .byte CD_BACK, CD_FORWARD, CD_RELOAD, CD_KEEP, CD_ADDRESS, CD_ALL, CD_SAVE, 0
G_LINK          = * - Groups
        .byte CD_OPEN, CD_GET, CD_KEEPIT, CD_COPYIT, 0
G_OWN           = * - Groups
        .byte CD_OPEN, 0
G_PICTURE       = * - Groups
        .byte CD_COPY, CD_PAINT, CD_ORIGINAL, 0
G_UNLOADED      = * - Groups
        .byte CD_SHOW, CD_ORIGINAL, 0
G_SELECTED      = * - Groups
        .byte CD_COPY, CD_FIND, CD_SAVEIT, 0
G_ADDRESS       = * - Groups
        .byte CD_ADDRESS, CD_PASTE, CD_KEEP, 0
G_NONE          = $80

Texts:  .word TBack, TForward, TReload, TKeep, TAddress, TAll, TSave
        .word TOpen, TShow, TGet, TKeepIt, TAddress, TCopy, TOriginal, TFind, TPaste, TSave, TPaint
        .assert (* - Texts) / 2 = CD_COUNT, error, "ctx.s: a text for each CD_*"
TBack:          .byte PLAINTEXT, "back", 0
TForward:       .byte PLAINTEXT, "forward", 0
TReload:        .byte PLAINTEXT, "load again", 0
TKeep:          .byte PLAINTEXT, "add to the favourites", 0
TAddress:       .byte PLAINTEXT, "copy the address", 0
TAll:           .byte PLAINTEXT, "copy the whole page", 0
TSave:          .byte PLAINTEXT, "save for geoWrite", 0
TOpen:          .byte PLAINTEXT, "open", 0
TShow:          .byte PLAINTEXT, "show the picture", 0
TGet:           .byte PLAINTEXT, "save what it leads to", 0
TKeepIt         = TKeep
TCopy:          .byte PLAINTEXT, "copy", 0
TPaint:         .byte PLAINTEXT, "save for geoPaint", 0
TOriginal:      .byte PLAINTEXT, "save the original picture", 0
TFind:          .byte PLAINTEXT, "search for it", 0
TPaste:         .byte PLAINTEXT, "open the copied address", 0

; Name: selFrom, selUntil = the words of link picLink, which selFrom is a place in (copy.s COPY_NAME).
Name:   jsr PageFlush
        lda selFrom
        ldx selFrom + 1
        jsr LineOf              ; the line it begins in: with no more links before it than this one
@up:    sta selFrom
        stx selFrom + 1
        ldy picLink
        cpy inLine + LN_LINK
        lda picLink + 1
        sbc inLine + LN_LINK + 1
        bcs @here
        lda selFrom
        ldx selFrom + 1
        bne :+
        cmp #0
        beq @here
:       sec
        sbc #1
        bcs :+
        dex
:       pha
        txa
        pha
        jsr LineGet
        pla
        tax
        pla
        jmp @up
@here:  lda inLine + LN_POS
        sta pos
        lda inLine + LN_POS + 1
        sta pos + 1
        lda picLink             ; the links to pass over
        sec
        sbc inLine + LN_LINK
        sta many
        lda #0
        sta skip
@find:  jsr NextCode
        beq @no
        cmp #DOC_LINK
        bne @find
        dec many
        bpl @find
        jsr @place
        sta selFrom
        stx selFrom + 1
@last:  jsr NextCode
        beq @end
        cmp #DOC_LINKEND
        bne @last
@end:   jsr @place
        sta selUntil
        stx selUntil + 1
        rts
@no:    lda selFrom             ; (it is always there)
        sta selUntil
        lda selFrom + 1
        sta selUntil + 1
        rts
@place: lda pos
        ldx pos + 1
        rts

; NextCode: A = the page's next byte, but not the second one of a code. Z set: the end.
NextCode:
        LoadW r0, char
        lda pos
        sta r1L
        lda pos + 1
        sta r1H
        lda #1
        ldx #DOC_BANK
        jsr ReuDo
        jsr FetchRAM
        inc pos
        bne :+
        inc pos + 1
:       lda char
        ldx skip
        beq :+
        dec skip
        jmp NextCode
:       cmp #DOC_HEAD
        beq @two
        cmp #DOC_ITEM
        bne :+
@two:   inc skip
:       cmp #0
        rts
