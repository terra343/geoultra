; GUlliver: the pages with the favourites (favs.s has them; docs/design/GULLIVER.md
; "Favourites"): all of them under their groups, one to change, and those of the start page.
; A group is a link on the list, "gulliver:list/12": the page of the group that favourite 12 is in.
; This code runs in the borrowed background screen (marks.s Overlay), with the INI part
; above it.
; Own code.

        .include "geos.inc"
        .include "web.inc"

        .import LoadList, Lower, Send, base, textBuf, value, favEnd
        .import n, me, aP, tP, gP, star, Get, Name, Menus, Digits
        .import HtmlOn, RdByte, ListPage, PlacesHead, EditPage, EditAddress, EditGroup, EditStart, EditEnd
        .importzp tx, mp

        .segment "FAVP"

; Page (FAV_PAGE): the page that base names, to RdByte: "gulliver:list", "gulliver:edit/12"; of the
; start page the favourites.
Page:   lda base + 1            ; ("gulliver:"; another's: "http")
        cmp #'u'
        bne @r
        lda base + 9
        cmp #'l'
        bne :+
        jmp AllPage
:       cmp #'s'
        bne :+
        jmp Starred
:       cmp #'e'
        bne @r
        jmp Edit
@r:     rts

what:           .res 1, 0       ; a link's letter (DoLink)
editing:        .res 1, 0       ; $80: Groups for the edit page
headed:         .res 1, 0
haveNext:       .res 1, 0
char:           .res 1, 0
cur:            .res GROUP_MAX + 1, 0   ; (Groups; Compare, CopyGroup: X from cur on)
nxt:            .res GROUP_MAX + 1, 0
own:            .res GROUP_MAX + 1, 0

.macro Text at                  ; A/Y = a text
        lda #<(at)
        ldy #>(at)
.endmacro

ItemHtml:       .byte "<li><a href=", '"', 0
MidHtml:        .byte '"', ">", 0
EditHtml:       .byte "</a> - <a href=gulliver:edit/", 0
EditedHtml:     .byte ">edit"
EndHtml:        .byte "</a>", 0
DoHtml:         .byte " - <a href=gulliver:do/", 0
GroupHtml:      .byte "<li><a href=gulliver:list/", 0
CountHtml:      .byte "</a> (", 0
BooksHtml:      .byte "</ul><p><a href=gulliver:books>Address books</a>", 0
HeadHtml:       .byte "</ul><h2>", 0
HeadEnd:        .byte "</h2><ul>", 0
AllHtml:        .byte "<li><a href=gulliver:list>All favourites (", 0
AllEnd:         .byte ")</a></ul>", 0
NoneHtml:       .byte "<p>None yet.", 0
WChange:        .byte "change", 0
WNew:           .byte "another", 0
WNone:          .byte "none", 0
WYes:           .byte "yes", 0
WNo:            .byte "no", 0
WRemove:        .byte "remove it", 0

; AllPage: all of them, group after group: those without one first, then by name.
AllPage:
        LoadW tx, ListPage
        jsr HtmlOn
        jsr LoadList
        jsr Menus
        lda base + 13
        cmp #'/'                ; (or "gulliver:edit/12", when that one has gone)
        bne @all
        jsr Number
        sta n
        jsr Get
        bcs @all
        ldx #own - cur
        jsr CopyGroup
        lda own
        bne Folder
@all:   lda favEnd
        bne :+
        Text NoneHtml
        jsr Send
        jmp @end
:       lda #0
        sta editing
        jsr Groups
@end:   Text BooksHtml
        jmp Send

; Folder: the page of the group `own`.
Folder: Text HeadHtml
        jsr Send
        Text own
        jsr Send
        Text HeadEnd
        jsr Send
        lda #0
        sta n
@one:   jsr Get
        bcs @end
        ldx #own - cur
        jsr Compare
        bne :+
        jsr Edited
:       inc n
        bne @one                ; (always)
@end:   LoadW tx, EditEnd
        jmp HtmlOn

; Edited: favourite n, with the link to change it.
Edited: jsr Item
        Text EditHtml
        jsr Send
        lda n
        jsr Two
        Text EditedHtml
        jmp Send
; Number: A = the two digits behind "gulliver:list/", "gulliver:edit/".
Number: ldx #15
@base:  lda base,x              ; (Digits reads textBuf)
        sta textBuf,x
        dex
        cpx #14
        bcs @base
        ldx #14
        jmp Digits

; Groups: the favourites without a group, and a link for each group; with editing only the links, but the
; one of `own`.
Groups: lda #0
        sta cur
@group: lda #0
        sta n
        sta headed
        sta haveNext
@one:   jsr Get
        bcc :+
        jmp @done
:       ldx #cur - cur
        jsr Compare
        bne @other
        lda headed
        bne @item
        inc headed
        lda cur
        beq @item
        bit editing
        bmi @link
        lda n
        sta me
        jmp @next
@item:  bit editing
        bmi @next
        lda cur
        bne @more
        jsr Edited
        jmp @next
@more:  inc headed              ; (counted)
        bne @next               ; (always)
@link:  ldx #own - cur
        jsr Compare
        beq @next
        lda #'c'
        jsr DoLink
        lda n
        jsr Two
        lda gP
        ldy gP + 1
        jsr Linked
        jmp @next
@other: bcc @next               ; (its group has been)
        lda haveNext            ; the first of the groups to come?
        beq @take
        ldx #nxt - cur
        jsr Compare
        bcs @next
@take:  inc haveNext
        ldx #nxt - cur
        jsr CopyGroup
@next:  inc n
        beq :+
        jmp @one
:
@done:  bit editing
        bmi @on
        lda cur
        beq @on
        lda headed
        beq @on
        Text GroupHtml          ; the group's link: its first one's number, its name, how many
        jsr Send
        lda me
        jsr Two
        lda #'>'
        jsr RdByte
        Text cur
        jsr Send
        Text CountHtml
        jsr Send
        lda headed
        jsr Count
        lda #')'
        jsr RdByte
@on:    lda haveNext
        beq @r
        ldx #GROUP_MAX
@n:     lda nxt,x
        sta cur,x
        dex
        bpl @n
        bpl :+
        jmp @group
:
@r:     rts

; Compare: the group gP with the one at cur + X, small letters as capitals. Z, C as cmp's.
Compare:
        jsr GroupAt
@c:     lda cur,x
        jsr Lower
        sta char
        lda (mp),y
        jsr Lower
        cmp char
        bne @r
        cmp #0
        beq @r
        inx
        iny
        bne @c
@r:     rts
GroupAt:
        lda gP
        sta mp
        lda gP + 1
        sta mp + 1
        ldy #0
        rts
; CopyGroup: the group gP to cur + X.
CopyGroup:
        jsr GroupAt
@c:     lda (mp),y
        sta cur,x
        beq @r
        inx
        iny
        bne @c
@r:     rts

; Item: favourite n as a link, without its "</a>".
Item:   Text ItemHtml
        jsr Send
        lda aP
        ldy aP + 1
        jsr Send
        Text MidHtml
        jsr Send
        jsr Name
        jmp Send

; Starred: the start page's: those with a star, and the link to all.
Starred:
        jsr LoadList
        jsr Menus
        lda favEnd
        beq @r
        LoadW tx, PlacesHead
        jsr HtmlOn
        lda #0
        sta n
        sta me
@one:   jsr Get
        bcs @all
        bit star
        bpl @next
        jsr Item
        Text EndHtml
        jsr Send
        inc me
        lda me
        cmp #FAV_PICKS
        bcs @all
@next:  inc n
        bne @one
@all:   Text AllHtml
        jsr Send
        lda favEnd
        jsr Count
        Text AllEnd
        jmp Send
@r:     rts

; Edit: the page "gulliver:edit/12": what favourite 12 is, each with a link that changes it.
Edit:   jsr Number
        sta me
        jsr LoadList
        lda me
        sta n
        jsr Get
        bcc :+
        jmp AllPage             ; (it has gone)
:       LoadW tx, EditPage
        jsr HtmlOn
        jsr Name
        jsr Send
        lda #'n'
        jsr Change
        LoadW tx, EditAddress
        jsr HtmlOn
        lda aP
        ldy aP + 1
        jsr Send
        ldy #$FF                ; (longer than the box takes: as it is)
:       iny
        lda value,y
        bne :-
        cpy #TYPED_MAX + 1
        bcs :+
        lda #'a'
        jsr Change
:       LoadW tx, EditGroup
        jsr HtmlOn
        ldx #own - cur
        jsr CopyGroup
        Text own
        ldx own
        bne :+
        Text WNone
:       jsr Send
        lda star
        pha
        lda #$80
        sta editing
        jsr Groups              ; the others it can be in
        lda own
        beq :+
        lda #'u'
        jsr DoLink
        Text WNone
        jsr Linked
:       lda #'g'
        jsr DoLink
        Text WNew
        jsr Linked
        LoadW tx, EditStart
        jsr HtmlOn
        pla
        asl
        Text WYes
        bcs :+
        Text WNo
:       jsr Send
        lda #'s'
        jsr Change
        LoadW tx, EditEnd
        jsr HtmlOn
        lda #'r'
        jsr DoLink
        Text WRemove
        jmp Linked

; Change: the link "change" for the letter A; DoLink: a link's beginning; Linked: its text A/Y and end.
Change: jsr DoLink
        Text WChange
Linked: pha                     ; (RdByte destroys Y too)
        tya
        pha
        lda #'>'
        jsr RdByte
        pla
        tay
        pla
        jsr Send
        Text EndHtml
        jmp Send
DoLink: sta what
        Text DoHtml
        jsr Send
        lda me
        jsr Two
        lda what
        jmp RdByte

; Two: A as two digits to RdByte. Count: without a zero before it.
Count:  cmp #10
        bcs Two
        adc #'0'
        jmp RdByte
Two:    ldx #'0' - 1
        sec
@ten:   inx
        sbc #10
        bcs @ten
        adc #10 + '0'
        pha
        txa
        jsr RdByte
        pla
        jmp RdByte
