; GUlliver: the start page's own links, and changing them (docs/design/GULLIVER.md "The start page's
; links"; the user's wish, 2026-12-31). They are lines as a favourite's (favs.s), in data/gulliver/START.INI:
;       link=ADDRESS NAME | SECTION | TEXT
; Without that file the list below is used (StartList, in the REU); the first change writes it, "restore
; the first ones" removes it. "gulliver:p" is the page to change them; its links are
; "gulliver:do/12N" with a capital (favs.s has the small letters).
; This code runs in the borrowed background screen (marks.s Overlay), with the INI part above it.
; Own code.

        .include "geos.inc"
        .include "engine.inc"
        .include "web.inc"

        .import text : absolute
        .import value, Load, Save, Index, Names, IniSet, IniDel, iniSkip, iniLen, iniFolder, iniPath, NoFile, Lower
        .import FileEngine, FromBank, Send, HtmlOn, RdByte, RdLetter, HttpText
        .import base, textBuf, typed, message, favEnd, favAsk
        .import n, me, tP, aP, gP, xP, Get, Name, Digits
        .importzp tx, mp
        .export StartJumps, StartPage

newLine         = fileHeader    ; the line that Put makes

.macro Text at                  ; A/Y = a text
        lda #<(at)
        ldy #>(at)
.endmacro
.macro Html at                  ; a text of bank TEXT_BANK to RdByte
        LoadW tx, at
        jsr HtmlOn
.endmacro

        .segment "START2"       ; (record 3, only read from the REU)

StartList:                      ; (the headings' icons go by the names: Icon)
        .byte "[addresses]", 13, 10, "format=1", 13, 10
        .byte "link=gulliver:ask Search | Search | with the Companion, your choice of services (C= S)", 13, 10
        .byte "link=http://boingsearch.com/?q= BoingSearch | Search | the whole web", 13, 10
        .byte "link=http://wiby.me/?q= Wiby | Search | small sites in the old style", 13, 10
        .byte "link=http://frogfind.com/?q= FrogFind | Search | the whole web, often away", 13, 10
        .byte "link=http://bbs.idreamtin8bits.com/u64-feed.json IDreamtIn8Bits.com | Commodore | the latest posts", 13, 10
        .byte "link=http://www.zimmers.net/ Zimmers.net | Commodore | the large archive", 13, 10
        .byte "link=http://68k.news/ 68k.news | News | headlines for old computers", 13, 10
        .byte "link=gopher://gopher.floodgap.com/ Floodgap | Gopher | menus and texts from before the web", 13, 10
        .byte "link=gopher://gopherpedia.com/7/lookup Gopherpedia | Gopher | search in Wikipedia", 13, 10
        .byte "link=http://theoldnet.com/ The Old Net | The old web | sites as they were (a long page)", 13, 10
        .byte "link=http://info.cern.ch/ info.cern.ch | The old web | where the web began", 13, 10
START_LEN       = * - StartList
StartPage:                      ; what comes under the links (marks.s Bottom goes on)
        .byte "<hr><p><a href=gulliver:p>Change this page</a><p>Pages over https come through ", 0
PHead:  .byte "<title>The start page</title><h1>The start page</h1><p>Its links, in their sections. "
        .byte "<a href=gulliver:do/00W>A new one</a> - <a href=gulliver:do/00Z>Restore the first ones</a>"
        .byte " - <a href=gulliver:start>Back</a><p>The favourites on it: <a href=gulliver:list>all favourites</a>.", 0
PFoot:  .byte "<p><a href=gulliver:p>All links of the start page</a> - <a href=gulliver:start>The start page</a>", 0
PName:  .byte "<title>The start page</title><h1>A link of the start page</h1><p><b>Name:</b> ", 0
PAddress:
        .byte "<p><b>Address:</b> ", 0
PSection:
        .byte "<p><b>Section:</b> ", 0
PText:  .byte "<p><b>Text:</b> ", 0

        .segment "STRT"

StartJumps:
        jmp Page                ; (START_PAGE and so on: 3 each)
        jmp AskDo
        jmp Do

editing:        .res 1, 0       ; $80: the page to change them
first:          .res 1, 0       ; the section's first one
last:           .res 1, 0       ; (Up)
unread:         .res 1, 0       ; $80: the file could not be read
what:           .res 1, 0

HeadA:          .byte "<h2>", 0
HeadB:          .byte "</h2><ul>", 0
ItemA:          .byte "<li><a href=", '"', 0
ItemB:          .byte '"', ">", 0
LinkEnd:        .byte "</a>", 0
Colon:          .byte ": ", 0
Dash:           .byte " - ", 0
DoA:            .byte "<a href=gulliver:do/", 0
EditA:          .byte " - <a href=gulliver:p/", 0
EditB:          .byte ">change", 0
WUp:            .byte "up", 0
WDown:          .byte "down", 0
WRemove:        .byte "remove", 0
WChange:        .byte "change", 0
ListEnd:        .byte "</ul>", 0
StartFolder:    .byte "gulliver", 0
StartIni:       .byte "START.INI", 0
StartTmp:       .byte "START.TMP", 0
QName:          .byte BOLDON, "Name:", PLAINTEXT, 0
QAddress:       .byte BOLDON, "Address:", PLAINTEXT, 0
QSection:       .byte BOLDON, "Section:", PLAINTEXT, 0
QText:          .byte BOLDON, "Text (or none):", PLAINTEXT, 0
QRemove:        .byte "Remove this link?", 0
QRestore:       .byte "Restore the first links?", 0
TDone:          .byte "Changed.", 0
TNew:           .byte "It is under My places.", 0
TBack:          .byte "As it was at first.", 0
Mine:           .byte "My places", 0
Empty           = * - 1
IconOf:         .byte "scngt"           ; Search, Commodore, News, Gopher, The old web: the names' first letters
ICONS           = * - IconOf

; LoadStart: the links in `text`, their places (Index).
LoadStart:
        lda #0
        sta unread
        LoadW iniFolder, StartFolder
        LoadW r0, StartIni
        LoadW r1, StartTmp
        jsr Load
        ror unread              ; (no folder, or a file that cannot be read: shown all the
        bmi @ours               ; same, but nothing is written over it)
        lda iniLen
        ora iniLen + 1
        bne @go
@ours:  LoadW r0, text
        LoadW r1, StartList
        LoadW r2, START_LEN + 1 ; (what is behind it does not matter: a 0 follows)
        jsr FromBank
        LoadW iniLen, START_LEN
        lda #0
        sta text + START_LEN
@go:    jmp Index

; Page (START_PAGE): the links on "gulliver:start", or "gulliver:p", "gulliver:p/12", to RdByte.
Page:   lda base + 1            ; ("gulliver:"; another's: "http")
        cmp #'u'
        beq :+
        rts
:       lda base + 9
        ldx #0
        cmp #'s'
        beq @list
        ldx #$80
        cmp #'p'
        beq :+
        rts
:       lda base + 10
        bne One
@list:  stx editing
        txa
        beq :+
        Html PHead
:       jsr LoadStart
        lda #0
        sta first
@one:   lda first
        sta n
        jsr Get
        bcs @end
        jsr Section             ; a section that has not been: all of it
        lda #0
        sta n
@before:
        lda n
        cmp first
        beq @new
        jsr Get
        jsr Same
        beq @next
        inc n
        bne @before             ; (always)
@new:   jsr Head
@item:  jsr Get
        bcs @done
        jsr Same
        bne :+
        jsr Item
:       inc n
        bne @item               ; (always)
@done:  Text ListEnd
        jsr Send
@next:  inc first
        bne @one                ; (always)
@end:   bit editing
        bmi @r
        Html StartPage
@r:     rts

; One: "gulliver:p/12": that link, each part with "change".
One:    lda base + 11
        sta textBuf
        lda base + 12
        sta textBuf + 1
        ldx #0
        jsr Digits
        sta me
        jsr LoadStart
        lda me
        sta n
        jsr Get
        bcs @end
        Html PName
        jsr Name
        jsr Send
        lda #'N'
        jsr Change
        Html PAddress
        lda aP
        ldy aP + 1
        jsr Send
        lda #'A'
        jsr Change
        Html PSection
        lda gP
        ldy gP + 1
        jsr Send
        lda #'G'
        jsr Change
        Html PText
        lda xP
        ldy xP + 1
        jsr Send
        lda #'T'
        jsr Change
@end:   Html PFoot
        rts

; Section: the section of the link in `value` into `section`; Same: Z set: it is that one.
section:        .res GROUP_MAX + 1, 0
Section:
        jsr SecAt
@c:     lda (mp),y
        sta section,y
        beq @r
        iny
        bne @c
@r:     rts
Same:   jsr SecAt
@s:     lda (mp),y
        cmp section,y
        bne @r2
        iny
        cmp #0
        bne @s
@r2:    rts
SecAt:  lda gP
        sta mp
        lda gP + 1
        sta mp + 1
        ldy #0
        rts

; Head: its heading, with the icon that ours has.
Head:   lda section
        beq @plain
        Text HeadA
        jsr Send
        lda section
        jsr Lower
        ldx #ICONS - 1
@i:     cmp IconOf,x
        beq @icon
        dex
        bpl @i
        bmi @name
@icon:  txa
        clc
        adc #$81
        jsr RdLetter
@name:  Text section
        jsr Send
@plain: Text HeadB
        jmp Send

; Item: link n: its name, its text; with `editing` what can be done with it.
Item:   Text ItemA
        jsr Send
        lda aP
        ldy aP + 1
        jsr Send
        Text ItemB
        jsr Send
        jsr Name
        jsr Send
        Text LinkEnd
        jsr Send
        bit editing
        bmi @edit
        ldy #0
        lda xP
        sta mp
        lda xP + 1
        sta mp + 1
        lda (mp),y
        beq @r
        Text Colon
        jsr Send
        lda xP
        ldy xP + 1
        jmp Send
@edit:  Text EditA
        jsr Send
        lda n
        jsr Two
        Text EditB
        jsr Send
        Text LinkEnd
        jsr Send
        lda n
        sta me
        lda #'U'
        ldx #WUp - HeadA
        jsr DoLink
        lda #'D'
        ldx #WDown - HeadA
        jsr DoLink
        lda #'R'
        ldx #WRemove - HeadA
        jmp DoLink
@r:     rts

; Change: the link "change" for the letter A; DoLink: the letter A, link `me`, the word at HeadA + X.
Change: ldx #WChange - HeadA
DoLink: sta what
        txa
        pha
        Text Dash
        jsr Send
        Text DoA
        jsr Send
        lda me
        jsr Two
        lda what
        jsr RdByte
        lda #'>'
        jsr RdByte
        pla
        ldy #>HeadA
        clc
        adc #<HeadA
        bcc :+
        iny
:       jsr Send
        Text LinkEnd
        jmp Send
        .assert WChange - HeadA < 256, error, "startpage.s: DoLink"

; Two: A as two digits to RdByte.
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

; Which: the link that textBuf names ("gulliver:do/12N"): me, what, its parts. C set: there is none.
Which:  lda textBuf + 14
        sta what
        ldx #12
        jsr Digits
        sta me
        jsr LoadStart
        lda me
        sta n
        jmp Get

; AskDo (START_ASK): favAsk, its question (A/Y) and `typed`, as favs.s AskDo.
AskDo:  lda #0
        sta favAsk
        sta typed
        jsr Which
        lda what
        ldx #Asks - AskFor - 1
@look:  cmp AskFor,x
        beq @this
        dex
        bpl @look
        Text message            ; ("U", "D": nothing to ask)
        rts
@this:  lda #1
        cpx #5                  ; "R", "Z": yes or no
        bcc :+
        lda #$80
:       sta favAsk
        txa
        asl
        tax
        cpx #2 * 4
        bcs @r
        ldy Parts,x             ; what it is now
        lda aP,y
        sta mp
        lda aP + 1,y
        sta mp + 1
        ldy #0
@copy:  lda (mp),y
        sta typed,y
        beq @r
        iny
        cpy #TYPED_MAX
        bcc @copy
        lda #0
        sta typed,y
@r:     lda Asks,x
        ldy Asks + 1,x
        rts
AskFor:         .byte "NAGTWRZ"
Asks:           .word QName, QAddress, QSection, QText, QAddress, QRemove, QRestore
Parts:          .word tP - aP, aP - aP, gP - aP, xP - aP

prefix:         .res 1, 0       ; $80: Put writes "http://" first
other           = textBuf       ; (the link in it has been read; diskBlkBuf has favL, favH)

; Do (START_DO): what the link in textBuf says, with the answer in `typed`. A/Y = a message.
Do:     lda #0
        sta favAsk              ; (the same page again)
        sta prefix
        jsr Which
        lda #0                  ; is there one?
        rol
        sta last
        lda what
        cmp #'W'
        bne :+
        jmp @new
:       cmp #'Z'
        bne :+
        jmp @restore
:       ldx last
        beq :+
        jmp NoFile
:       cmp #'R'
        bne :+
        jmp @remove
:       cmp #'U'
        bne :+
        jmp Up
:       cmp #'D'
        bne :+
        jmp Down
:       ldx #<(tP - aP)
        cmp #'N'
        beq @part
        ldx #<(gP - aP)
        cmp #'G'
        beq @part
        ldx #<(xP - aP)
        cmp #'T'
        beq @part
        jsr Scheme
        bcc @part               ; (no address: as it was)
        jmp Done
@part:  lda #<typed
        sta aP,x
        lda #>typed
        sta aP + 1,x
        jsr Put
        lda me
        jsr SetLine
        jmp Saved
@new:   LoadW aP, typed
        LoadW tP, Empty
        LoadW xP, Empty
        LoadW gP, Mine
        jsr Scheme
        bcs Done
        jsr Put
        lda favEnd
        cmp #FAVS_MAX
        bcs NoR
        jsr SetLine
        bcs NoR
        jsr SaveIt
        bcs NoR
        Text TNew
        rts
@remove:
        lda me
        sta iniSkip
        jsr Names
        jsr IniDel
        jmp Saved
@restore:
        LoadW r0, iniPath       ; (LoadStart made it)
        lda #FE_DELETE
        jsr FileEngine
        cpx #1
        bcc :+
        cpx #FILE_NOT_FOUND
        bne NoR
:       Text TBack
        rts
; Saved: the text is written, unless C is set: then something went wrong. A/Y = the message.
Saved:  bcs NoR
        jsr SaveIt
        bcs NoR
Done:   Text TDone
        rts
NoR:    jmp NoFile
SaveIt: asl unread
        bcs NoSave
        Text SecOf
        jmp Save
NoSave: rts
SecOf:          .byte "addresses", 0

; Scheme: prefix: is the address in `typed` one without a scheme ("a.org/x")? C set: there is none at all.
; X = 0.
Scheme: ldx #$FF
@look:  inx
        lda typed,x
        beq @http
        cmp #':'
        bne @look
        lda typed + 1,x
        cmp #'/'
        beq @r
        lda typed               ; ("gulliver:ask")
        cmp #'g'
        beq @r
@http:  lda #$80
        sta prefix
@r:     ldx #0
        lda typed
        cmp #1                  ; (C clear: 0)
        bcc @none
        clc
        rts
@none:  sec
        rts

; Down: the link changes places with the next one in its section, as that one's Up does it.
Down:   jsr Section
@look:  inc n
        jsr Get
        bcs Done                ; (it is the last)
        jsr Same
        bne @look
        lda n
        sta me
; Up: the link changes places with the one before it in its section.
Up:     jsr Section
        lda #$FF
        sta last
        lda #0
        sta n
@look:  lda n
        cmp me
        beq @found
        jsr Get
        jsr Same
        bne :+
        lda n
        sta last
:       inc n
        bne @look               ; (always)
@found: bit last
        bmi @is                 ; (it is the first)
        jsr Get
        jsr Put
        ldx #0
@copy:  lda newLine,x
        sta other,x
        inx
        bne @copy
        lda last
        sta n
        jsr Get
        jsr Put
        lda me
        jsr SetLine
        bcs @no
        LoadW r2, other
        lda last
        jsr SetAt
        jmp Saved
@is:    jmp Done
@no:    jmp NoFile

; SetLine: newLine is link A from now on; SetAt: r2 is. C set: no room.
SetLine:
        ldx #<newLine
        stx r2L
        ldx #>newLine
        stx r2H
SetAt:  sta iniSkip
        jsr Names
        jmp IniSet

; Put: newLine = the parts in a line again.
Put:    ldx #0
        bit prefix
        bpl @a
@http:  lda HttpText,x
        beq @a
        sta newLine,x
        inx
        bne @http
@a:     ldy #<(aP - aP)
        jsr Words
        lda #' '
        jsr One1
        ldy #<(tP - aP)
        jsr Words
        jsr Bar
        ldy #<(gP - aP)
        jsr Words
        jsr Bar
        ldy #<(xP - aP)
        jsr Words
        lda #0
        sta newLine,x
        rts
Bar:    lda #' '
        jsr One1
        lda #'|'
        jsr One1
        lda #' '
One1:   cpx #VALUE_MAX - 1
        bcs :+
        sta newLine,x
        inx
:       rts
; Words: the part at aP + Y; what would end the line's part or a link is changed.
Words:  lda aP,y
        sta mp
        lda aP + 1,y
        sta mp + 1
        ldy #0
@w:     lda (mp),y
        beq @r
        cmp #'<'
        beq @blank
        cmp #'"'
        beq @blank
        cmp #'|'
        bne @put
        lda #'-'
        bne @put
@blank: lda #' '
@put:   jsr One1
        iny
        bne @w
@r:     rts
