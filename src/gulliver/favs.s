; GUlliver: the favourites (docs/design/GULLIVER.md "Favourites"): kept, changed, removed;
; favpage.s shows them. They are in data/shared/ADDRESS.INI, a line each:
;       link=ADDRESS NAME | GROUP | *
; with the star for the start page and the menu; the parts from the end may be left out.
; This code runs in the borrowed background screen behind the file's text (marks.s Overlay),
; with the INI part above it: marks.s's own, and what favpage.s needs too.
; Own code.

        .include "geos.inc"
        .include "web.inc"

        .import text : absolute
        .import value, LoadList, Save, Index, Names, Lower, IniSet, IniDel, iniSkip, SecAddresses, HttpText, NoFile
        .import GateFor, gate, base, title, typed, textBuf, message
        .import favEnd
        .import SwapUrl, entry
        .importzp mp
        .export FavJumps, favAsk, favPick, favStars, favNames, n, me, aP, tP, gP, xP, star, Get, Name, Menus, Digits

ADDRESS_MAX     = 150           ; an address that is kept
NAME_END        = VALUE_MAX - GROUP_MAX - 8     ; a name ends before this place in the line
newLine         = fileHeader    ; the line that Put makes

        .segment "BSS"

favAsk:         .res 1          ; what to ask before FAV_DO: 0 nothing, 1 the box for words, $80 yes or no
favPick:        .res 1          ; the menu's favourite that was chosen
favStars:       .res 1          ; those in the menu and on the start page
favNames:       .res FAV_PICKS * FAV_NAME

        .segment "FAVS"

FavJumps:
        jmp Add                 ; (FAV_ADD and so on: 3 each)
        jmp AskDo
        jmp Do
        jmp Pick
        jmp AddLink

prefix:         .res 1, 0       ; $80: Put writes "http://" first

.macro Text at                  ; A/Y = a text
        lda #<(at)
        ldy #>(at)
.endmacro

QName:          .byte BOLDON, "Name:", PLAINTEXT, 0
QAddress:       .byte BOLDON, "Address:", PLAINTEXT, 0
QGroup:         .byte BOLDON, "Group (empty: none):", PLAINTEXT, 0
QBookGone:      .byte "Remove this address book?", 0
QBook:          .byte BOLDON, "The new address book:", PLAINTEXT, 0
QRemove:        .byte "Remove this favourite?", 0
TKept:          .byte "It is a favourite now.", 0
TGone:          .byte "The favourite is removed.", 0
TDone:          .byte "Changed.", 0
TThere:         .byte "It is a favourite already.", 0
TNot:           .byte "Not kept: this is a page of GUlliver itself.", 0
TLong:          .byte "Not kept: the address is too long.", 0
TFull:          .byte "Not kept: the list is full.", 0
TStars:         .byte "The start page has six already.", 0
OwnUrl:         .byte "gulliver:", 0

        .segment "INI"

gated:          .res 1, 0
n:              .res 1, 0       ; the favourite's number
me:             .res 1, 0       ; the one that is changed
what:           .res 1, 0       ; what is done to it: the letter in the link
aP:             .res 2, 0       ; its address, name and group
tP:             .res 2, 0
gP:             .res 2, 0
xP:             .res 2, 0       ; what is behind the group
star:           .res 1, 0       ; $80: on the start page
sep:            .res 1, 0
from:           .res 1, 0
next:           .res 1, 0
Empty:          .byte 0

; Get: favourite n: aP, tP, gP its parts (zero-ended), star. C set: there is none.
Get:    ldx n
        cpx favEnd
        bcs @r
        lda favL,x
        sta r2L
        lda favH,x
        sta r2H
        ldy #0
@copy:  lda (r2),y
        cmp #' '                ; (the line's end)
        bcc @end
        sta value,y
        iny
        cpy #VALUE_MAX
        bcc @copy
@end:   lda #0
        sta value,y
        tax
        lda #' '
        jsr Part
        sta aP
        sty aP + 1
        lda #'|'
        jsr Part
        sta tP
        sty tP + 1
        lda #'|'
        jsr Part
        sta gP
        sty gP + 1
        lda #'|'
        jsr Part
        sta xP
        sty xP + 1
        ldy from
        ldx #0
        lda value,y
        cmp #'*'
        bne :+
        ldx #$80
:       stx star
        lda gP                  ; a long group's rest away
        sta mp
        lda gP + 1
        sta mp + 1
        ldy #$FF
@group: iny
        lda (mp),y
        beq @has
        cpy #GROUP_MAX
        bcc @group
        lda #0
        sta (mp),y
@has:
        clc
@r:     rts

; Part: the part of `value` from X to the letter A or the end, without spaces around it:
; A/Y = its address, X = where the next one begins.
Part:   sta sep
@skip:  lda value,x
        cmp #' '
        bne @from
        inx
        bne @skip
@from:  stx from
@l:     lda value,x
        beq @last
        cmp sep
        beq @cut
        inx
        bne @l
@last:  stx next
        beq @trim
        bne @trim
@cut:   inx
        stx next
        dex
@trim:  cpx from
        beq @z
        dex
        lda value,x
        cmp #' '
        beq @trim
        inx
@z:     lda #0
        sta value,x
        ldx next
        lda #<value
        clc
        adc from
        ldy #>value
        bcc :+
        iny
:       rts

; Menus: favStars, favNames: those with a star. newLine = what `value` had.
Menus:  ldy #$FF
@k:     iny
        lda value,y
        sta newLine,y
        bne @k
        sta favStars
        sta n
        lda #<favNames
        sta r3L
        lda #>favNames
        sta r3H
@one:   jsr Get
        bcs @r
        bit star
        bpl @next
        jsr Name
        ldy #0
@copy:  lda (mp),y
        beq @end
        sta (r3),y
        iny
        cpy #FAV_NAME - 1
        bcc @copy
        lda #0
@end:   sta (r3),y
        lda r3L
        clc
        adc #FAV_NAME
        sta r3L
        bcc :+
        inc r3H
:       inc favStars
        lda favStars
        cmp #FAV_PICKS
        bcs @r
@next:  inc n
        bne @one
@r:     rts

; Name: mp, A/Y = its name, else its address.
Name:   ldy #0
        lda tP
        sta mp
        lda tP + 1
        sta mp + 1
        lda (mp),y
        bne :+
        lda aP
        sta mp
        lda aP + 1
        sta mp + 1
:       lda mp
        ldy mp + 1
        rts

; Digits: A = the number of the two digits at textBuf + X.
Digits: lda textBuf,x
        and #$0F
        sta n
        asl
        asl
        adc n
        asl
        sta n
        lda textBuf + 1,x
        and #$0F
        adc n
        rts

        .segment "FAVS"

; Put: newLine = the parts in a line again. r2 = it.
Put:    ldx #0
        bit prefix
        bpl @a
@http:  lda HttpText,x
        beq @a
        sta newLine,x
        inx
        bne @http
@a:     lda aP
        ldy aP + 1
        jsr @at
@addr:  lda (mp),y
        cmp #' ' + 1
        bcc @name
        sta newLine,x
        iny
        inx
        cpx #ADDRESS_MAX
        bcc @addr
@name:  ldy #0
        lda tP
        sta mp
        lda tP + 1
        sta mp + 1
        lda (mp),y
        beq @group
        lda #' '
        sta newLine,x
        inx
        lda #NAME_END
        jsr @words
@group: lda gP
        ldy gP + 1
        jsr @at
        lda (mp),y
        ora star
        beq @end
        jsr @bar
        txa
        clc
        adc #GROUP_MAX
        jsr @words
        bit star
        bpl @end
        jsr @bar
        lda #'*'
        sta newLine,x
        inx
@end:   lda #0
        sta newLine,x
        LoadW r2, newLine
        rts
@at:    sta mp
        sty mp + 1
        ldy #0
        rts
@bar:   lda #' '
        sta newLine,x
        inx
        lda #'|'
        sta newLine,x
        inx
        lda #' '
        sta newLine,x
        inx
        rts
@words: sta sep                 ; (they go into a page again, and between bars)
@w:     lda (mp),y
        beq @wr
        cmp #'<'
        beq @blank
        cmp #'&'
        beq @blank
        cmp #'|'
        bne @put
        lda #'-'
        bne @put
@blank: lda #' '
@put:   sta newLine,x
        inx
        iny
        cpx sep
        bcc @w
@wr:    rts

; --- the actions

; AddLink (FAV_LINK): url's address with the name in `typed`.
AddLink:
        jsr SwapUrl
        jsr Add
        pha
        tya
        pha
        jsr SwapUrl
        pla
        tay
        pla
        rts

; Add (FAV_ADD): the page's address and title. A/Y = a message. It is on the start page
; too as long as there is room.
Add:    ldx #0
@own:   lda OwnUrl,x
        beq @not
        cmp base,x
        bne @web
        inx
        bne @own
@not:   Text TNot
        rts
@long:  Text TLong
        rts
@web:   ldx #0                  ; a page through the gateway: its own address (the
        jsr GateFor             ; gateway may be another one day)
        ldx #$FF
@gated: inx
        lda gate,x
        beq @from
        cmp base,x
        beq @gated
        ldx #0
@from:  stx gated               ; (0: its own, taken as it is)
        ldy #0
@addr:  lda base,x
        beq @last0
        inx
        cmp #'%'
        bne @put
        lda gated
        beq @pct
        lda base,x              ; ("%3A": UrlGate's own; a "%20" of the page is
        cmp #'2'                ; "%2520" there: once back)
        bcc @pct
        jsr Hex
        bcs @pct
        asl
        asl
        asl
        asl
        sta n
        lda base + 1,x
        jsr Hex
        bcs @pct
        ora n
        cmp #' ' + 1            ; (a space ends an address)
        bcc @pct
        cmp #'"'                ; (and these a link on our own page)
        beq @pct
        cmp #'<'
        beq @pct
        cmp #'>'
        beq @pct
        inx
        inx
        bne @put
@pct:   lda #'%'
@put:   sta value,y
        iny
        cpy #ADDRESS_MAX
        bcc @addr
        bcs @long
@last0: sta value,y
        jsr LoadList
        bcc :+
        jmp NoFile
:       ldx #0                  ; there already?
@one:   cpx favEnd
        bcs @new
        lda favL,x
        sta r2L
        lda favH,x
        sta r2H
        ldy #$FF
@same:  iny
        lda value,y
        beq @last
        cmp (r2),y
        beq @same
        bne @next
@last:  lda (r2),y              ; (its address's end)
        cmp #' ' + 1
        bcs @next
        Text TThere
        rts
@next:  inx
        bne @one
@new:   cpx #FAVS_MAX
        bcs @full
        jsr Menus               ; (favStars; it needs `value`: the address again)
        ldy #$FF
@k:     iny
        lda newLine,y
        sta value,y
        bne @k
        LoadW aP, value
        LoadW tP, title
        lda entry
        cmp #FAV_LINK
        bne :+
        LoadW tP, typed
:
        LoadW gP, Empty     ; (an empty text)
        ldx #0
        stx prefix
        lda favStars
        cmp #FAV_PICKS
        bcs :+
        ldx #$80
:       stx star
        jsr Put
        lda #$FF                ; one line more
        sta iniSkip
        jsr Names
        jsr IniSet
        lda #0
        sta iniSkip
        bcs @full
        jsr SaveList
        bcc :+
        jmp NoFile
:       Text TKept
        rts
@full:  Text TFull
        rts

; SaveList: the file written; the menu as it is now. C set: not written.
SaveList:
        Text SecAddresses
        jsr Save
        bcs :+
        jsr Index
        jsr Menus
        clc
:       rts

; Hex: A = a hex digit: its value; C set: none.
Hex:    cmp #'0'
        bcc @no
        cmp #'9' + 1
        bcc @digit
        and #$DF
        cmp #'A'
        bcc @no
        cmp #'F' + 1
        bcs @no
        sbc #'A' - 10 - 1       ; (C is clear: one more)
        clc
        rts
@digit: and #$0F
        clc
        rts
@no:    sec
        rts

; Which: me, what: those of the link "gulliver:do/12x" (textBuf); the list. C as Get's.
Which:  ldx #12
        jsr Digits
        sta me
        lda textBuf + 14
        sta what
        jsr LoadList
        bcs @r
        lda me
        sta n
        jsr Get
@r:     rts

; AskDo (FAV_ASK): favAsk, its question (A/Y) and `typed` for what the link in textBuf does.
AskDo:  lda #0
        sta favAsk
        lda textBuf + 14        ; an address book (bookpage.s): a new one's name
        cmp #'w'
        bcc @fav
        beq @book
        cmp #'x'
        beq :+
        inc favAsk
        lda #0
        sta typed
:       Text QBook
        rts
@fav:   jsr Which
        bcc :+
        jmp NoFile              ; (FAV_DO says so too)
:       lda what
        ldx #tP - aP
        cmp #'n'
        beq @ask
        ldx #aP - aP
        cmp #'a'
        beq @ask
        ldx #gP - aP
        cmp #'g'
        beq @ask
        cmp #'r'
        beq @remove
        Text message            ; (nothing to ask)
        rts
@remove:
        jsr @sure
        Text QRemove
        rts
@book:  jsr @sure               ; (one to be removed)
        Text QBookGone
        rts
@sure:  lda #$80
        sta favAsk
        rts
@ask:   inc favAsk
        lda aP,x
        sta mp
        lda aP + 1,x
        sta mp + 1
        ldy #0
@copy:  lda (mp),y
        sta typed,y
        beq @asked
        iny
        cpy #TYPED_MAX
        bcc @copy
        lda #0
        sta typed,y
@asked: lda Questions,x
        ldy Questions + 1,x
        rts
Questions:      .word QAddress, QName, QGroup   ; (as aP, tP, gP)

; Do (FAV_DO): what the link in textBuf says, with the answer in `typed`. A/Y = a message.
Do:     jsr Which
        bcc :+
        jmp @no
:       lda #0
        sta prefix
        lda what
        cmp #'r'
        bne :+
        jmp @remove
:       cmp #'s'
        beq @star
        cmp #'n'
        beq @name
        cmp #'a'
        beq @address
        cmp #'u'
        beq @none
        cmp #'c'
        bne @group              ; "g": the one typed
        ldx #15                 ; "c12": the group that favourite 12 is in
        jsr Digits
        sta n
        jsr Get
        bcc :+
        jmp @no
:       lda gP
        sta mp
        lda gP + 1
        sta mp + 1
        ldy #$FF
@c:     iny
        lda (mp),y
        sta typed,y
        bne @c
        lda me
        sta n
        jsr Get
@group: LoadW gP, typed
        jmp @put
@none:  LoadW gP, Empty
        jmp @put
@name:  LoadW tP, typed
        jmp @put
@star:  lda star
        eor #$80
        sta star
        bpl @put
        lda favStars
        cmp #FAV_PICKS
        bcc @put
        Text TStars
        rts
@address:
        ldx #$FF
@look:  inx
        lda typed,x
        beq @http
        cmp #':'
        bne @look
        lda typed + 1,x
        cmp #'/'
        beq :+
@http:  lda #$80
        sta prefix
:       LoadW aP, typed
        lda typed
        beq @done
@put:   jsr Put
        lda me
        sta iniSkip
        jsr Names
        jsr IniSet
        bcs @no
        jsr SaveList
        bcs @no
@done:  Text TDone
        rts
@no:    jmp NoFile
@remove:
        lda me
        sta iniSkip
        jsr Names
        jsr IniDel
        jsr SaveList
        bcs @no
        Text TGone
        rts

; Pick (FAV_OPEN): textBuf = the address of the one chosen in the menu (it may have gone: the list).
Pick:   jsr LoadList
        lda #0
        sta n
@one:   jsr Get
        bcs @list
        bit star
        bpl @next
        dec favPick
        bmi @this
@next:  inc n
        bne @one
@list:  Text ListAt
        bne @to
@this:  lda aP
        ldy aP + 1
@to:    sta mp
        sty mp + 1
        ldy #$FF
@copy:  iny
        lda (mp),y
        sta textBuf,y
        bne @copy
        Text message            ; (it stays)
        rts
ListAt: .byte "gulliver:list", 0

