; GUlliver, the web browser of GeoUltra 64 and 128 (docs/design/GULLIVER.md): start,
; menu, keys and clicks, fetching and the history. The page comes from http.s
; through body.s and read.s to page.s and lay.s, and show.s draws it, all a piece
; at a time from appMain (Tick), so that it can be stopped and used meanwhile.
; Own code.

        .include "geos.inc"
        .include "web.inc"
        .include "placebox.inc"
        .include "net.inc"
        .include "doc.inc"

        .import ShowInit, ShowPage, ShowScroll, ShowMore, ShowAddress, ShowStatus, ShowBar, LinkAt, Clear
        .import top, drawn, wide, ShowTitle, FromX, FromTexts, Paint, PaintMenu, MenuAreas, FavRow, MenuGone, menuOpen, thumbAt, thumbH
        .import GophSearch, GophWords
        .import PicClick, PicTick, PicStop, PicSwitch, picsOn, picLink, picNext
        .import PageNew, PageFlush, LinkGet, LineGet, LineOf, inLine, docAt, lines, cut, textBuf, ReuDo
        .import HttpCan, HttpStart, HttpStep, HttpStop, location, total, httpCode
        .import UrlJoin, UrlGate, UrlBase, url, base, gate, scheme, held
        .import RdStart, RdByte, RdEnd, RdLetter
        .export Icons, HtmlOn, StartTop, StartPage, StartEnd, HelpPage, ListPage, EditPage, EditAddress, EditGroup, EditStart, EditEnd, PlacesHead, Through, ByGate, ByFrog, ByCompanion, ByOwn
        .export Logo40, Logo80, IconData
        .exportzp tx
        .import __BSS_RUN__, __BSS_SIZE__, __ONCE_RUN__, __ONCE_SIZE__
        .import __TEXTS_LOAD__, __MARKS_LOAD__, CopyIt, CopyDo
        .import SelStart, SelUp, SelDrag, SelAll, selPic
        .import ctxDo, ctxRect, ctxFirst, SelOff, docSel
        .export feVec, wantFile
        .import MarksInit, OwnPage, Overlay, favAsk, favPick, favStars, favNames, HttpText, SearchUrl, SearchOf, GateFor, GateSave, GateAgain, gateHost, gateKind, Send, message
        .import more, placeBlock
        .export FileEngine, typed, note, Status, Up, Down, loading, said

DoMenu          = $C151         ; GEOS jump table
GotoFirstMenu   = $C1BD
InvertRectangle = $C12A
DoDlgBox        = $C256
ImprintRectangle = $C250
RecoverRectangle = $C12D
EnterDeskTop    = $C22C
StartMouseMode  = $C14E
StashRAM        = $C2C8
GetBlock        = $C1E4
ReadFile        = $C1FF
FetchRAM        = $C2CB
i_Rectangle     = $C19F
SetPattern      = $C139

CPU_PORT        = $01
RAM_IO          = $35
KEY_ROW         = $DC00         ; the CIA's keyboard lines
KEY_COLUMN      = $DC01
FE_KEYS         = 38            ; r2L = 0: the English keyboard, 1: the setting's (engine.inc)
guExtTable      = $C0E4         ; GeoUltra's extension jump table is at this address
FE_ENTRY        = 30
BACK_BANK       = 5             ; what GUru left (net.inc DIAL_*), behind down.s LAST_AT's
BACK_AT         = $A200
HIST_BANK       = 5             ; the history: 256 bytes an address
HIST_MAX        = 64
OWN_LEN         = 9             ; "gulliver:", the pages of our own
PART_AT         = $5000
PART_MAX        = $2F00         ; (gulliver.cfg R1, R2)
NAME_MAX        = 16
seconds         = $851B         ; GEOS variable

        .segment "ZEROPAGE" : zeropage

tx:     .res 2                  ; Html's text

        .segment "BSS"

feVec:          .res 2
loading:        .res 1          ; a page is coming
redraw:         .res 1          ; all to be drawn anew
said:           .res 1          ; the second when the status line was drawn
jumps:          .res 1          ; redirects still allowed
getIt:          .res 1          ; 1: what comes next is to be saved (Visit), what comes is (body.s)
wantFile:       .res 1
direct:         .res 1          ; pages over http not through the Companion: bit 0 this one, bit 7
                                ; none, for it did not answer (until the start page is opened)
wrapped:        .res 1          ; this one goes through it, url.s `held` is its own address
histAt:         .res 1          ; the page shown (a ring of HIST_MAX)
histBack:       .res 1          ; pages before it
histFor:        .res 1          ; pages after it (gone back from)
histTopL:       .res HIST_MAX   ; where each was
histTopH:       .res HIST_MAX
histPosL:       .res HIST_MAX   ; its place in the text (PlaceOf)
histPosH:       .res HIST_MAX
wantPos:        .res 2
wantTop:        .res 2          ; go there when the lines are there
typed:          .res TYPED_MAX + 1
status:         .res 48
note:           .res 2          ; a message in the status line until the next page (0: none)
num:            .res 3
at:             .res 1
lastLines:      .res 2
char:           .res 1          ; (HtmlOn)

        .assert __ONCE_RUN__ + __ONCE_SIZE__ <= __BSS_RUN__, lderror, "ONCE is longer than PAGES and FONT: BSS lies over it"

        .segment "START"

.macro Text2 at                 ; A/Y = a text
        lda #<(at)
        ldy #>(at)
.endmacro

Start:  jmp Begin

        .segment "ONCE"

Begin:  jsr Parts               ; our own pages and marks.s, copy.s, save.s to the REU
        lda #<__BSS_RUN__       ; (GEOS clears no memory)
        sta r0L
        lda #>__BSS_RUN__
        sta r0H
        ldx #>(__BSS_SIZE__ + 255)
        ldy #0
        tya
@bss:   sta (r0),y
        iny
        bne @bss
        inc r0H
        dex
        bne @bss
        lda guExtTable
        clc
        adc #FE_ENTRY
        sta feVec
        lda guExtTable + 1
        adc #0
        sta feVec + 1
        lda guMouse2            ; (a right press from before)
        and #$FF - $40
        sta guMouse2
        lda #ST_WR_FORE | ST_WR_BACK
        sta dispBufferOn
        lda #0                  ; the English keyboard (addresses need : / ~), as gush: with
        jsr Keyboard            ; [system] charset=de it is another
        jsr ShowInit
        jsr MarksInit           ; (the theme)
        lda #0
        ldx #200
        jsr Clear
        jsr Paint
        lda #ST_WR_FORE         ; (the page only on the screen: drawn anew after a
        sta dispBufferOn        ; menu or a box)
        bit wide                ; menu and box twice as wide
        bpl :+
        jsr Double
:       LoadW keyVector, Key
        LoadW otherPressVec, Press
        LoadW RecoverVector, Recover
        LoadW r0, Menu
        lda #0
        jsr DoMenu
        LoadW appMain, Tick
        LoadW r0, textBuf       ; back from a board that a page called: that page
        LoadW r1, BACK_AT
        LoadW r2, 256
        lda #BACK_BANK
        sta r3L
        jsr FetchRAM
        ldx #3
@back:  lda textBuf,x
        cmp Guli,x
        bne @start
        dex
        bpl @back
@page:  inx
        lda textBuf + DIAL_BACK - DIAL_AT,x
        sta textBuf,x
        bne @page
        txa
        beq @start
        lda textBuf + 1         ; ("gulliver:": UrlJoin has no address for it)
        cmp #'u'
        bne @join
        ldx #$FF
@own:   inx
        lda textBuf,x
        sta url,x
        bne @own
        lda #U_OTHER
        sta scheme
        jmp Go
@join:  jmp Join
@start: ldx #0                  ; (from the start page on)
        jsr CopyStart
        jmp Go
Guli:   .byte "GUll"

; Double: the x of the menu bar and the box, given for 40 columns, for 80; the menus under
; their titles, which are narrower there, and their colours' columns.
Double: ldx #DoublesEnd - Doubles - 2
@one:   lda Doubles,x
        sta tx
        lda Doubles + 1,x
        sta tx + 1
        ldy #0
        lda (tx),y
        asl
        sta (tx),y
        iny
        lda (tx),y
        rol
        sta (tx),y
        dex
        dex
        bpl @one
        ldx #MenusEnd - Menus80 - 4
@menu:  lda Menus80,x
        sta tx
        lda Menus80 + 1,x
        sta tx + 1
        ldy #0
        lda Menus80 + 2,x
        sta (tx),y
        iny
        lda Menus80 + 3,x
        sta (tx),y
        dex
        dex
        dex
        dex
        bpl @menu
        rts

; Where, and the word that goes there: x in dots; the first and last column of 8 dots.
.macro Cells80 menu, left, right
        .word MenuAreas + 5 * menu
        .byte left / 8, right / 8
        .assert (right & 15) = 15, error, "gulliver.s: Menus80"
.endmacro
Menus80:
        .word GX1, 111, PX0, 36, PX1, 207, OX0, 72, OX1, 191, FX0, 95, FX1, 335
        Cells80 0, 0, 111
        Cells80 1, 36, 207
        Cells80 2, 72, 191
        Cells80 3, 95, 335
MenusEnd:

Doubles:                        ; (Double)
        .word MX1, BX0, BX1
DoublesEnd:

        .segment "FIRST"

; Parts: records 1 and 2 of our file, by way of PART_AT, to the REU, each at
; the address it is linked to (gulliver.cfg). The directory entry is still where the file
; was found. One that cannot be read: back to the desktop.
Parts:  jsr BackRegs            ; (what GUru left lies where the records are read)
        jsr StashRAM
        inc DIAL_AT             ; (once)
        lda dirEntryBuf + 1     ; the record table
        sta r1L
        lda dirEntryBuf + 2
        sta r1H
        LoadW r4, diskBlkBuf
        jsr GetBlock
        txa
        bne @no
        lda diskBlkBuf + 4      ; record 1, and 2 for later
        sta r1L
        lda diskBlkBuf + 5
        sta r1H
        lda diskBlkBuf + 6
        pha
        lda diskBlkBuf + 7
        pha
        lda #<__TEXTS_LOAD__
        ldy #>__TEXTS_LOAD__
        jsr @part
        pla
        sta r1H
        pla
        sta r1L
        lda #<__MARKS_LOAD__
        ldy #>__MARKS_LOAD__
@part:  pha
        tya
        pha
        LoadW r7, PART_AT
        LoadW r2, PART_MAX
        jsr ReadFile
        pla
        sta r1H
        pla
        sta r1L
        txa
        bne @no
        LoadW r0, PART_AT
        LoadW r2, PART_MAX      ; (all of it: what follows a part is not used)
        lda #TEXT_BANK
        sta r3L
        jmp StashRAM
@no:    jmp EnterDeskTop

; BackRegs: r0-r3: the 256 bytes at DIAL_AT and their place in the REU.
BackRegs:
        LoadW r0, DIAL_AT
        LoadW r1, BACK_AT
        LoadW r2, 256
        lda #BACK_BANK
        sta r3L
        rts

        .segment "CODE"

; FileEngine: the engine's entry (A = function, Y, r0-r4).
FileEngine:
        jmp (feVec)

; CbmHeld: Z set: the C= key is down. Destroys A, X, Y. (On the C128 the hardware is visible as
; it is; there CPU_PORT only has the colour RAM's bank, for this moment.)
CbmHeld:
        php
        sei
        ldy CPU_PORT
        lda #RAM_IO
        sta CPU_PORT
        lda KEY_ROW
        pha
        lda #$7F                ; the row of C=
        sta KEY_ROW
        ldx KEY_COLUMN
        pla
        sta KEY_ROW
        sty CPU_PORT
        plp
        txa
        and #$20
        rts

; Tick (appMain): what there is to do, a little at a time.
Tick:   lda menuNumber          ; (nothing over an open menu)
        bne @r
        lda guMouse2            ; the right button
        and #$40
        bne Right
        jsr Anew
        jsr SelDrag
        lda loading
        beq @draw
        jsr Fetch
@draw:  jsr Wanted
        lda #3
        jsr ShowMore
        lda loading
        bne @r
        jsr PicTick
        lda lines               ; the bar once more when the page is complete
        cmp lastLines
        bne @bar
        lda lines + 1
        cmp lastLines + 1
        beq @r
@bar:   lda lines
        sta lastLines
        lda lines + 1
        sta lastLines + 1
        jsr ShowTitle
        jsr ShowBar
        jsr Status
@r:     rts

; Right: its menu (ctx.s), and what was chosen there.
Right:  ldx #CTX_MENU
        jsr Overlay
        ldx ctxFirst
        bmi @r
        jsr CtxArea             ; what is under it kept, and put back
        jsr ImprintRectangle
        ldx #CTX_OPEN
        jsr Overlay
        jsr CtxArea
        jsr RecoverRectangle
        ldx ctxDo
        beq @r
        lda CtxDoesL - 1,x
        sta tx
        lda CtxDoesH - 1,x
        sta tx + 1
        jmp (tx)
@r:     rts
CtxArea:
        ldx #5
@reg:   lda ctxRect,x
        sta r2L,x
        dex
        bpl @reg
        rts

; Anew: all drawn again, when something was over it (the page's lines by ShowMore).
Anew:   lda redraw
        beq @r
        lda #0
        sta redraw
        jsr ShowAddress
        jsr ShowPage
        jmp Status
@r:     rts

; Box: the box r0 (DoDlgBox), without the menu that was open behind it.
Box:    lda r0L
        pha
        lda r0H
        pha
        jsr Anew
        lda #ROWS
        jsr ShowMore
        pla
        sta r0H
        pla
        sta r0L
        LoadW r5, typed         ; (what DBGETSTRING fills)
        jmp DoDlgBox

; Wanted: back on a page seen before: to its line, as soon as it is there. It is the line's
; number, and its place in the text for when that is another line now (pictures).
Wanted: lda wantTop
        ora wantTop + 1
        beq @r
        lda loading
        beq @go
        lda docAt + 1           ; (2 KB on: enough for the lines below it)
        sec
        sbc #8
        bcc @r
        cmp wantPos + 1
        bcc @r
@go:    lda wantTop
        ldx wantTop + 1
        cmp lines
        txa
        sbc lines + 1
        bcs @seek
        lda wantTop
        jsr LineGet
        jsr PlaceOf
        cmp wantPos
        bne @seek
        cpx wantPos + 1
        bne @seek
        lda wantTop
        ldx wantTop + 1
        jmp @there
@seek:  lda wantPos
        ldx wantPos + 1
        jsr LineOf
@there: ldy #0
        sty wantTop
        sty wantTop + 1
        jmp SetTop
@r:     rts

; PlaceOf: A/X = the place in the text of the line LineGet got; for a picture's row the
; end of its link's.
PlaceOf:
        lda inLine + LN_STYLE
        and #LS_PICTURE
        eor #LS_PICTURE
        cmp #1                  ; (C clear: a picture)
        lda inLine + LN_POS
        ldx inLine + LN_POS + 1
        bcs :+
        sbc #0                  ; (1 less)
        bcs :+
        dex
:
Fetched:
        rts

; Fetch: what has come of the page.
Fetch:  jsr HttpStep
        cmp #HS_WAIT
        beq Fetched
        cmp #HS_MORE
        beq @more
        cmp #HS_DONE
        beq @done
        cmp #HS_REDIRECT
        beq @there
        ldy #0
        sty loading
        cmp #HS_FILE
        bne :+
        jmp File
:        jmp Failed
@done:  lda #0
        sta loading
        jsr ByGate              ; (the Companion says itself what is wrong)
        bcc @ok
        lda httpCode            ; an error, "4.." or "5..", with next to nothing in it
        cmp #'4'
        bcc @ok
        lda total + 1
        ora total + 2
        bne @ok
        LoadW tx, Refused
        jmp Offer
@ok:    jmp Status
@more:  lda seconds             ; (once a second: it takes as long as 1 KB)
        cmp said
        beq @r
        sta said
        jmp Status
@there: lda #0
        sta loading
        dec jumps
        beq @many
        jsr ByGate              ; the Companion: this one is not for it (at home, or no page)
        bcs :+
        lda #1
        ora direct
        sta direct
:       jsr UrlBase             ; (it may be a part of an address)
        LoadW r0, location
        lda r0L
        ldy r0H
        jsr UrlJoin
        bcs @many
        cmp #U_OTHER            ; ("mailto:": url is still the one that sent us here)
        beq @many
        jmp Open
@many:  ldx #HE_ADDRESS
        jmp Failed
@r:     rts

; Status: the status line: what goes on, the bytes that came.
Status: lda note + 1
        beq :+
        lda note
        ldy note + 1
        jmp ShowStatus
:       LoadW tx, TLoading
        lda loading
        bne @say
        LoadW tx, TReady
        lda cut
        beq @say
        LoadW tx, TCut
@say:   ldy #0
@ch:    lda (tx),y
        sta status,y
        beq @num
        iny
        bne @ch
@num:   sty at
        lda total
        ora total + 1
        ora total + 2
        beq @show
        jsr Decimal
        ldx #0
        ldy at
@b:     lda TBytes,x
        sta status,y
        beq @show
        inx
        iny
        bne @b
@show:  lda #<status
        ldy #>status
        jmp ShowStatus

; Decimal: total, 24 bits, into status from `at`.
Decimal:
        ldx #2
@copy:  lda total,x
        sta num,x
        dex
        bpl @copy
        lda #0
        pha                     ; (the digits' end)
@digit: lda #0                  ; num / 10
        ldy #24
@bit:   asl num
        rol num + 1
        rol num + 2
        rol
        cmp #10
        bcc :+
        sbc #10
        inc num
:       dey
        bne @bit
        ora #'0'
        pha
        lda num
        ora num + 1
        ora num + 2
        bne @digit
        ldy at
@out:   pla
        beq @end
        sta status,y
        iny
        bne @out
@end:   sty at
        rts

; Go: to the address in url (UrlJoin's scheme): a new entry in the history.
GoNot:  rts
Board:  jsr KeepTop             ; telnet: GUru's
        jsr Stop
        ldx #DL_DIAL
        jsr Overlay
        jmp Noted
Go:     lda scheme
        cmp #U_TELNET
        beq Board
        jsr GophSearch          ; a search of Gopher's: what for?
        bcc @go
        jsr Words
        bcs GoNot
        lda #<typed
        ldy #>typed
        jsr GophWords
        bcs GoNot
@go:    jsr KeepTop
        inc histAt
        lda histAt
        and #HIST_MAX - 1
        sta histAt
        lda histBack
        cmp #HIST_MAX - 1
        bcs :+
        inc histBack
:       lda #0
        sta histFor
        sta wantTop
        sta wantTop + 1
        jsr HistReu
        jsr StashRAM
Visit:  lda #6
        sta jumps
        lda direct
        and #$80
        ora getIt               ; (a file: not the Companion's page of it)
        sta direct
        lda getIt
        sta wantFile
        lda #0
        sta getIt

; Open: the page at url fetched and shown (a redirect's too).
Open:   jsr Stop
        jsr PageNew
        lda #0
        sta top
        sta top + 1
        sta total
        sta total + 1
        sta total + 2
        sta note + 1
        sta lastLines           ; (the title once more, with as many lines as before too)
        lda #1
        sta redraw
        ldx #0                  ; a page of our own?
@own:   cpx #OWN_LEN
        beq @start
        lda StartUrl,x
        cmp url,x
        bne @web
        inx
        bne @own
@start: lda #0                  ; (the Companion may be there again)
        sta direct
        jsr UrlBase
        jsr RdStart
        jsr OwnPage             ; (marks.s)
        jmp RdEnd
@web:   lda #0
        sta wrapped
        jsr UrlBase             ; (what is shown when it fails)
        jsr HttpCan             ; this Ultimate itself, else the gateway
        bcs @gate
        lda scheme              ; the web: through the Companion too, for its pictures
        ora direct
        bne @http
        lda gateKind
        cmp #GATE_COMPANION
        bne @http
        jsr ByGate              ; (its own pages, as they are)
        bcc @http
        inc wrapped
        bne @wrap
@gate:  lda scheme
        cmp #U_HTTPS
        beq @wrap
        jmp @other
@wrap:  ldx #0
        jsr GateFor
        jsr UrlGate
        bcc @http
        lda wrapped
        bne @alone
        jmp @long
@alone: lda #1                  ; its address too long, or the Companion does not answer ($81)
@past:  sta direct
        ldx #$FF
@held:  inx
        lda held,x
        sta url,x
        bne @held
        sta scheme              ; (U_HTTP)
        jmp Open
@http:  jsr UrlBase
        jsr ShowAddress
        lda #<TConnect
        ldy #>TConnect
        jsr ShowStatus
        jsr HttpStart
        txa
        bne @failed
        inc loading
        rts
@failed:
        ldy wrapped
        beq :+
        lda #$81
        bne @past
:       pha
        jsr ByGate              ; the gateway itself?
        bcs @plain
        lda gateKind
        cmp #GATE_OWN
        beq @gone
        sty at                  ; the Companion's address may be a new one: the
        jsr GateAgain           ; same from there
        ldy at
        jsr ByGate
        bcc @gone               ; (it is the same one)
        ldy at
        ldx #$FF
@host:  inx
        lda gateHost,x
        sta url,x
        bne @host
@rest:  lda base,y
        sta url,x
        beq @new
        iny
        inx
        bne @rest
@gone:  pla
        LoadW tx, NoGate
        jmp Offer
@new:   pla
        jmp @http
@plain: pla
        tax
        jmp Failed
@long:  ldx #HE_ADDRESS
        bne Failed
@other: jsr UrlBase
        LoadW tx, OtherPage
        jmp Html

; Offer: a page with the headline tx, and the same address through other readers.
Offer:  jsr PageNew
        jsr Redraw
        jsr RdStart
        jsr HtmlOn
        jsr OwnPage             ; (marks.s: Readers)
        jmp RdEnd

; Failed: X = why (HE_*, the file engine's errors): a page that says so.
Failed: txa
        pha
        jsr Redraw
        jsr PageNew
        pla
        LoadW tx, NoPage
        cmp #HE_NOT_HTTP
        bne Html
        LoadW tx, NotHttp

; Html: the page at tx, our own, zero-ended.
Html:   jsr RdStart
        jsr HtmlOn
        jmp RdEnd
HtmlOn: LoadW r0, char          ; (more of it to come; a byte at a time from the REU)
        lda tx
        sta r1L
        lda tx + 1
        sta r1H
        lda #1
        jsr FromTexts
        lda char
        beq @end
        bmi @icon               ; (an icon of the start page: show.s)
        jsr RdByte
@next:  IncW tx
        jmp HtmlOn
@icon:  jsr RdLetter
        jmp @next
@end:   rts

; ByGate: C clear when base is asked from the gateway; Y = where its address ends.
ByGate: ldy #$FF
@c:     iny
        lda gateHost,y
        beq @end
        cmp base,y
        beq @c
@no:    sec
        rts
@end:   lda base,y
        cmp #'/'
        bne @no
        clc
        rts

; Stop: no more of the page that comes.
Stop:   jsr PicStop
        lda loading
        beq :+
        lda #0
        sta loading
        jsr HttpStop
:       rts

CopyStart:
        ldx #0
CopyOwn:                        ; (X: from there in StartUrl)
        ldy #0
@c:     lda StartUrl,x
        sta url,y
        beq @r
        inx
        iny
        bne @c
@r:     lda #U_OTHER
        sta scheme
        rts

; KeepTop: where the page is, for coming back to it.
KeepTop:
        ldx histAt
        lda top
        sta histTopL,x
        lda top + 1
        sta histTopH,x
        jsr PageFlush
        lda top
        ldx top + 1
        jsr LineGet
        jsr PlaceOf
        ldy histAt
        sta histPosL,y
        txa
        sta histPosH,y
        rts

; HistReu: r0-r3 for url and the history's entry.
HistReu:
        LoadW r0, url
        lda #0
        sta r1L
        lda histAt
        sta r1H
        lda #URL_MAX + 1
        ldx #HIST_BANK
        jmp ReuDo

Back:   lda histBack
        cmp #2                  ; (the first entry is the start page)
        bcc @r
        jsr KeepTop
        dec histBack
        inc histFor
        ldx histAt
        dex
        jmp Again
@r:     rts

Forward:
        lda histFor
        beq :+
        jsr KeepTop
        dec histFor
        inc histBack
        ldx histAt
        inx
        jmp Again
:       rts

; Again: the history's entry X (modulo HIST_MAX) once more, where it was.
Again:  txa
        and #HIST_MAX - 1
        sta histAt
        tax
        lda histTopL,x
        sta wantTop
        lda histTopH,x
        sta wantTop + 1
        lda histPosL,x
        sta wantPos
        lda histPosH,x
        sta wantPos + 1
        jsr Stop
        jsr HistReu
        jsr FetchRAM
        LoadW r0, url           ; (joined with itself: its scheme)
        ldx #0
@copy:  lda url,x
        sta textBuf,x
        beq :+
        inx
        bne @copy
:       lda #<textBuf
        ldy #>textBuf
        jsr UrlJoin
        jmp Visit

Reload: jsr KeepTop
        ldx histAt
        jmp Again

; Question: a link of our own pages that ends in "q=" (textBuf) asks for the words; url =
; the search for them. A = 0: it is none; C set: no words.
Question:
        lda base + 1            ; ("gulliver:", not "gopher:")
        cmp #'u'
        bne @no
        ldx #$FF
@c:     inx
        cpx #GATE_SIZE
        beq @no
        lda textBuf,x
        sta gate,x
        bne @c
        lda gate - 1,x
        cmp #'='
        bne @no
        lda gate - 2,x
        cmp #'q'
        bne @no
        jsr Words
        bcs @r
        jsr SearchOf
        lda #1                  ; (C as SearchOf's)
        rts
@no:    lda #0
        clc
@r:     rts

; FavLink: the link "gulliver:do/12x" (textBuf): a favourite changed (favs.s).
FavLink:
        lda #0                  ; (no message that the question would take the place of)
        sta note + 1
        ldx #FAV_ASK
        jsr Overlay
        ldx favAsk
        beq @now
        bmi @sure
        jsr Typed
        bcc @now
        cmp #CANCEL             ; (nothing typed is an answer too)
        bne @now
@no:    rts
@sure:  jsr YesNo
        bne @no
@now:   ldx #FAV_DO
        jsr Overlay
        bit favAsk
        bpl :+
        jsr List                ; (it is gone)
        jmp @said
:       jsr Reload
@said:  Text2 message
        jmp Noted

; Noted: A/Y = a message for the status line (Open clears it).
Noted:  sta note
        sty note + 1
        jsr Recover
        lda #STATUS_Y - 1       ; it blinks twice
        sta r2L
        lda #199
        sta r2H
        lda #0
        jsr FromX
        lda #4
        sta at
@blink: jsr InvertRectangle     ; (keeps r2-r4)
        lda #8                  ; frames, which the interrupt counts
        sta dblClickCount
@wait:  lda dblClickCount
        bne @wait
        dec at
        bne @blink
        rts

; --- what the user does

; Press (otherPressVec): a link, or the scroll bar.
Press:  lda mouseData
        bmi @release
        jsr CbmHeld             ; with C=: as the right button (Tick)
        bne :+
        lda guMouse2
        ora #$40
        sta guMouse2
        rts
:       jsr SelStart            ; (on the page: what it is shows when it comes up)
        bcs PressBar
        rts
@release:
        jsr SelUp
        bcs PressR
        lda selPic
        ora selPic + 1
        beq :+
        lda #<TPicSel
        ldy #>TPicSel
        jmp Noted
:       jsr LinkAt
        bcs PressR
        sta picLink
        stx picLink + 1
Follow: lda picLink
        ldx picLink + 1
        jsr LinkGet
        bcs @none
        jsr PicClick            ; (a picture is loaded into the page)
        bcc @none
        jsr Stop
        lda #<textBuf
        ldy #>textBuf
        jsr UrlJoin
        bcs @none
        jsr Question            ; (a search of the start page)
        bcc :+
@out:   rts
:       bne @go
        ldx #OWN_LEN            ; "gulliver:do/12x" (UrlJoin leaves url for a scheme
                                ; not its own: textBuf) on a page of ours (no page
@own:   lda StartUrl - 1,x      ; of the web may take an address out)
        cmp textBuf - 1,x
        bne @go
        cmp base - 1,x
        bne @out
        dex
        bne @own
        lda textBuf + OWN_LEN
        cmp #'a'                ; "gulliver:ask"
        bne :+
        jmp Search
:       cmp #'d'                ; "gulliver:do/12x"
        beq @do
        ldx #$FF                ; "gulliver:help", "gulliver:list"
@own2:  inx
        lda textBuf,x
        sta url,x
        bne @own2
        beq @go
@do:    jmp FavLink
@go:    jmp Go
@none:
PressR: rts
PressBar:
        lda mouseXPos + 1       ; r0: x as in 40 columns
        ldx mouseXPos
        bit wide
        bpl :+
        lsr
        tay
        txa
        ror
        tax
        tya
:       sta r0H
        stx r0L
        ldy mouseYPos
        cpy #BAR_Y
        bcs @scroll
        cpy #TOOL_Y             ; the buttons, 16 dots each, and the address
        bcc @r
        cmp #0
        bne @ask
        txa
        lsr
        lsr
        lsr
        lsr
        cmp #BUTTONS
        bcs @ask
        asl
        tax
        lda Buttons,x
        sta tx
        lda Buttons + 1,x
        sta tx + 1
        jmp (tx)
@ask:   jmp Ask
@scroll:
        cmp #>311               ; the scroll bar: an arrow a line, beside the
        bcc @r                  ; thumb a page
        cpx #<311
        bcc @r
        cpy #BAR_END + 1
        bcs @r
        cpy #BAR_Y + ARROW_H + 1
        bcc @line
        cpy #BAR_END - ARROW_H
        bcs @down
        cpy thumbAt
        bcc @up
        tya
        sbc thumbH              ; (C is set)
        cmp thumbAt
        bcs @next
@r:     rts
@line:  jmp Up
@down:  jmp Down
@next:  jmp PageDown
@up:    jmp PageUp

; Key (keyVector).
        .byte WHEEL_MARK        ; (the kernal's filebox.s OvWheel: without it no wheel)
Key:    lda keyData
        ldx #KeysEnd - Keys - 3
@one:   cmp Keys,x
        beq @do
        dex
        dex
        dex
        bpl @one
        rts
@do:    lda Keys + 1,x
        sta tx
        lda Keys + 2,x
        sta tx + 1
        jmp (tx)

Down:   lda #1
        bne Move
Down3:  lda #3
        bne Move
PageDown:
        lda #ROWS - 1
Move:   clc                     ; A lines down, as far as there are
        adc top
        pha
        lda top + 1
        adc #0
        tax
        pla
        jmp SetTop
Up:     lda #1
        bne MoveUp
Up3:    lda #3
        bne MoveUp
PageUp: lda #ROWS - 1
MoveUp: sta at
        lda top
        sec
        sbc at
        tay
        lda top + 1
        sbc #0
        tax
        tya
        bcs SetTop
Home:   lda #0
        tax

; SetTop: line A/X at the top, or the last that leaves the screen full.
SetTop: sta r0L
        stx r0H
        lda lines               ; r1 = the last that can be
        sec
        sbc #ROWS
        sta r1L
        lda lines + 1
        sbc #0
        sta r1H
        bcs :+
        lda #0
        sta r1L
        sta r1H
:       lda r1L
        cmp r0L
        lda r1H
        sbc r0H
        bcs :+
        lda r1L
        sta r0L
        lda r1H
        sta r0H
:       lda r0L
        cmp top
        bne @new
        lda r0H
        cmp top + 1
        beq @r
@new:   lda r0L                 ; r1 = how far on
        sec
        sbc top
        sta r1L
        lda r0H
        sbc top + 1
        sta r1H
        lda r0L
        sta top
        lda r0H
        sta top + 1
        lda r1H
        beq @on
        cmp #$FF
        bne @page
        lda #0
        sec
        sbc r1L
        beq @page               ; (256)
        cmp #ROWS
        bcs @page
        sec
        jmp ShowScroll
@on:    lda r1L
        cmp #ROWS
        bcs @page
        jmp ShowScroll          ; (C is clear)
@page:  jmp ShowPage
@r:     rts

Recover:                        ; (a menu closed: what was under it, Opens; a box gone: all drawn anew)
        lda menuOpen
        beq Redraw
        jsr RecoverRectangle
        jmp MenuGone
Redraw: lda #1
        sta redraw
        rts

; --- the menus

; A menu opens: its colours; r0 = it.
OGeos:  lda #0
        ldx #<GeosMenu
        ldy #>GeosMenu
        bne Opens
OPage:  ldx #' '                ; (a star: it is on)
        bit picsOn
        bpl :+
        ldx #'*'
:       stx TPics
        lda #1
        ldx #<PageMenu
        ldy #>PageMenu
        bne Opens
OFavs:  ldx favStars            ; as many as there are
        ldy #1
        lda #14 + 1
@more:  clc
        adc #14
        dey
        bpl @more
        dex
        bmi :+
        ldy #0
        beq @more
:       sta FavMenu + 1
        lsr                     ; (the last row of cells that its colours take)
        lsr
        lsr
        sta FavRow
        clc
        lda favStars
        ora #VERTICAL
        adc #2                  ; (C is clear)
        sta FavItems
        lda #3
        ldx #<FavMenu
        ldy #>FavMenu
        bne Opens
OGo:    lda #2
        ldx #<GoMenu
        ldy #>GoMenu
Opens:  stx tx                  ; (PaintMenu uses r0)
        sty tx + 1
        pha                     ; (which menu: for its colours)
        ldy #5                  ; (r2 to r4, in the menu's order; the background screen is free
@area:  lda (tx),y              ; as long as a menu is open)
        sta r2L,y
        dey
        bpl @area
        jsr ImprintRectangle
        pla
        jsr PaintMenu
        lda tx
        sta r0L
        lda tx + 1
        sta r0H
        rts

; --- the menus' items

MAbout: jsr GotoFirstMenu
        LoadW r0, AboutBox
        jsr Box
        jmp Recover
MQuit:  jsr GotoFirstMenu
Quit:   jsr Stop
        lda #1                  ; the setting's again
        jsr Keyboard
        jmp EnterDeskTop
Keyboard:
        sta r2L
        lda #FE_KEYS
        jmp FileEngine
MKeep:  jsr GotoFirstMenu
Keep:   ldx #FAV_ADD
        jsr Overlay
        jmp Noted
MFav:   sec                     ; A = the item: a favourite
        sbc #2
        sta favPick
        jsr GotoFirstMenu
        ldx #FAV_OPEN
        jsr Overlay
        jmp Join
MList:  jsr GotoFirstMenu
List:   ldx #ListUrl - StartUrl
        jsr CopyOwn
        jmp Go
MSearch:
        jsr GotoFirstMenu
Search: jsr Words
        bcs SearchR
SearchIt:
        jsr Stop
        jsr SearchUrl
        bcs SearchR
        jmp Go
SearchR:
        rts
MGate:  jsr GotoFirstMenu
        ldx #0                  ; (the user's own, to change; empty: automatic)
        stx typed
        lda gateKind
        cmp #GATE_OWN
        bne @ask
        dex
@copy:  inx
        lda gateHost,x
        sta typed,x
        bne @copy
@ask:   lda #<TGate
        ldy #>TGate
        jsr Typed
        cmp #CANCEL
        beq @r
        jsr GateSave
        jmp Noted
@r:     rts

; Words: the box for a search's words. C as Typed's.
Words:  lda #0
        sta typed
        lda #<TSearch
        ldy #>TSearch           ; (Typed follows)

; Typed: the box with the question A/Y, `typed` what stands in it and then the
; answer. C set: nothing (A = 0), or Cancel (A = CANCEL).
Typed:  sta BoxText
        sty BoxText + 1
        LoadW r0, OpenBox
        jsr Box
        lda r0L
        pha
        jsr Recover
        pla
        cmp #CANCEL
        beq @no
        lda typed
        beq @no
        lda #OK
        clc
        rts
@no:    sec
        rts

MOpen:  jsr GotoFirstMenu
Ask:    lda #0
        sta typed
        lda #<TAddress
        ldy #>TAddress
        jsr Typed
        bcs JoinR
        ldx #0                  ; no "name:" before a "/": http://
@look:  lda typed,x
        beq @http
        cmp #'/'
        beq @http
        cmp #':'
        beq @port
        inx
        bne @look
@port:  lda typed + 1,x         ; ("host:80" is none either)
        cmp #'0'
        bcc @is
        cmp #'9' + 1
        bcs @is
@http:  ldx #0
@h:     lda HttpText,x
        beq @rest
        sta textBuf,x
        inx
        bne @h
@is:    ldx #0
@rest:  ldy #0
@copy:  lda typed,y
        sta textBuf,x
        beq Join
        inx
        iny
        bne @copy
Join:   jsr Stop
        lda #<textBuf
        ldy #>textBuf
        jsr UrlJoin
        bcs JoinR
        jmp Go
JoinR:  rts
MReload:
        jsr GotoFirstMenu
        jmp Reload
MStop:  jsr GotoFirstMenu
Halt:   lda loading
        beq Quiet
        jsr Stop
        jsr RdEnd               ; (what came is the page)
        jmp Recover
Quiet:  jsr PicStop
        lda #0
        tay
        jmp Noted
MCopy:  jsr GotoFirstMenu
Copy:   jsr CopyIt
        jmp Noted
All:    jsr SelAll
        jmp Recover
MSave:  jsr GotoFirstMenu
SaveAs: lda #0                  ; (the page, not what is selected)
        sta docSel
SaveIt: ldx #DOC_PREP           ; the page as a geoWrite document: its name, where to, the file
        bne SaveAt
PaintIt:
        ldx #COPY_NAME          ; a picture for geoPaint
        jsr CopyDo
        ldx #PAINT_PREP
SaveAt: txa
        pha
        jsr CopyDo
        ldx #DL_PLACEDOC
        jsr Place
        tay
        pla
        tax
        tya
        beq @r
        dex                     ; (DOC_WRITE, PAINT_WRITE)
        jsr CopyDo
        jmp Noted
@r:     rts

; Place: the place box (down.s: X = DL_PLACE, DL_PLACEDOC; its title is `message`), then all
; is drawn again. A = its answer (Z set: none).
Place:  jsr CopyDo
        jsr Recover
        jsr Anew
        lda #ROWS
        jsr ShowMore
        lda placeBlock + PB_RESULT
        rts

; YesNo: the box with `message`. A = 0, Z set: yes.
YesNo:  LoadW r0, MountBox
        jsr Box
        lda r0L
        pha
        jsr Recover
        pla
        sec
        sbc #YES
        rts

; What the right button's menus have beside that (CtxDoes).
PageAddress:
        jsr SelOff
        jmp Copy
CopyAll:
        jsr SelAll
        jsr Redraw
        jmp Copy
; LinkUrl: url = the link picLink's. C set: it is no address. What still comes is let go.
LinkUrl:
        lda loading
        beq :+
        jsr Stop
        jsr RdEnd
:       lda picLink
        ldx picLink + 1
        jsr LinkGet
JoinIt: lda #<textBuf
        ldy #>textBuf
        jmp UrlJoin
LinkFile:
        jsr LinkUrl
        jmp GetIt
Original:                       ; (textBuf: ctx.s)
        jsr Stop
        jsr JoinIt
GetIt:  bcs LinkR
        inc getIt
        jmp Go
LinkKeep:
        jsr LinkUrl
        bcs LinkR
        ldx #COPY_NAME
        jsr CopyDo
        ldx #FAV_LINK
        bne CopyNoted
LinkCopy:
        jsr LinkUrl
        bcs LinkR
        ldx #COPY_LINK
CopyNoted:
        jsr CopyDo
        jmp Noted
FindIt: ldx #COPY_WORDS
        jsr CopyDo
        lda typed
        beq :+
        jmp SearchIt
:
LinkR:  rts
PasteGo:
        ldx #COPY_PASTE
        jsr CopyDo
        lda textBuf
        beq LinkR
        jmp Join
SaveSel:
        inc docSel
        jmp SaveIt

; File: a file comes: where to and under which name (down.s), then the page it was on again.
File:   jsr RdEnd
        ldx #DL_PREP
@ask:   jsr CopyDo
        ldx more
        beq @end
        bpl @mount
        ldx #DL_PLACE
        jsr Place
        beq @drop
        ldx #DL_GET
        bne @ask
@drop:  ldx #DL_DROP
        bne @ask
@mount: jsr YesNo
        ldx #DL_KEPT
        tay
        bne @ask
        ldx #DL_MOUNT
        bne @ask
@end:   jsr Back
        lda #0                  ; (not forward to it)
        sta histFor
        lda #<message
        ldy #>message
        jmp Noted

MPics:  jsr GotoFirstMenu
        jsr PicSwitch
        pha
        lda #0                  ; (this page's too)
        sta picNext
        sta picNext + 1
        pla
        jmp Noted
MBack:  jsr GotoFirstMenu
        jmp Back
MFor:   jsr GotoFirstMenu
        jmp Forward
MStart: jsr GotoFirstMenu
GoStart:
        jsr CopyStart
        jmp Go

        .segment "RODATA"

.define CTXDOES Back, Forward, Reload, Keep, PageAddress, CopyAll, SaveAs, Follow, Follow, LinkFile, LinkKeep, LinkCopy, Copy, Original, FindIt, PasteGo, SaveSel, PaintIt
CtxDoesL:       .lobytes CTXDOES        ; (CD_*)
CtxDoesH:       .hibytes CTXDOES
        .assert CtxDoesH - CtxDoesL = CD_COUNT, error, "gulliver.s: CtxDoes"
Buttons:        .word Back, Forward, Reload, GoStart     ; (icons.inc)
BUTTONS         = (* - Buttons) / 2
Keys:   .byte KEY_DOWN
        .word Down
        .byte KEY_UP
        .word Up
        .byte KEY_WHEEL_DOWN
        .word Down3
        .byte KEY_WHEEL_UP
        .word Up3
        .byte ' '
        .word PageDown
        .byte KEY_RIGHT
        .word PageDown
        .byte KEY_LEFT
        .word PageUp
        .byte KEY_HOME
        .word Home
        .byte KEY_STOP
        .word Halt
        .byte KEY_LARROW
        .word Back
        .byte SHORTCUT | 'b'
        .word Back
        .byte SHORTCUT | 'f'
        .word Forward
        .byte SHORTCUT | 'c'
        .word Copy
        .byte SHORTCUT | 'w'
        .word SaveAs
        .byte SHORTCUT | 'a'
        .word All
        .byte SHORTCUT | 'o'
        .word Ask
        .byte SHORTCUT | 'r'
        .word Reload
        .byte SHORTCUT | 'h'
        .word GoStart
        .byte SHORTCUT | 'd'
        .word Keep
        .byte SHORTCUT | 'l'
        .word List
        .byte SHORTCUT | 's'
        .word Search
        .byte SHORTCUT | 'q'
        .word Quit
KeysEnd:

StartUrl:       .byte "gulliver:start", 0
ListUrl:        .byte "gulliver:list", 0
TConnect:       .byte "Connecting ...", 0
TLoading:       .byte "Loading ... ", 0
TReady:         .byte "Ready. ", 0
TPicSel:        .byte "Picture selected: C= C copies it.", 0
TCut:           .byte "Too long, the rest is left out. ", 0
TBytes:         .byte " bytes", 0


        .segment "TEXTS"                ; (in the REU: HtmlOn)

StartTop:                               ; (bytes from $80 on: HtmlOn; the icons of starticons.inc)
        .byte "<title>GUlliver</title><a href=gulliver:logo></a>"
        .byte "<p>Choose a place, or type an address: C= O.", 0
PlacesHead:
        .byte "<h2>", $80, "Favourites</h2><ul>", 0
StartPage:
        .byte "<h2>", $81, "Search</h2><ul>"
        .byte "<li><a href=gulliver:ask>Search</a>: with the Companion, your choice of services (C= S)"
        .byte "<li><a href=http://boingsearch.com/?q=>BoingSearch</a>: the whole web"
        .byte "<li><a href=http://wiby.me/?q=>Wiby</a>: small sites in the old style"
        .byte "<li><a href=http://frogfind.com/?q=>FrogFind</a>: the whole web, often away</ul>"
        .byte "<h2>", $82, "Commodore</h2><ul>"
        .byte "<li><a href=http://bbs.idreamtin8bits.com/u64-feed.json>IDreamtIn8Bits.com</a>: the latest posts"
        .byte "<li><a href=http://www.zimmers.net/>Zimmers.net</a>: the large archive</ul>"
        .byte "<h2>", $83, "News</h2><ul>"
        .byte "<li><a href=http://68k.news/>68k.news</a>: headlines for old computers</ul>"
        .byte "<h2>", $84, "Gopher</h2><ul>"
        .byte "<li><a href=gopher://gopher.floodgap.com/>Floodgap</a>: menus and texts from before the web"
        .byte "<li><a href=gopher://gopherpedia.com/7/lookup>Gopherpedia</a>: search in Wikipedia</ul>"
        .byte "<h2>", $85, "The old web</h2><ul>"
        .byte "<li><a href=http://theoldnet.com/>The Old Net</a>: sites as they were (a long page)"
        .byte "<li><a href=http://info.cern.ch/>info.cern.ch</a>: where the web began</ul>"
        .byte "<hr><p>Pages over https come through ", 0
ByFrog: .byte "FrogFind, which is often away: better is the GeoUltra Companion on your PC.", 0
ByCompanion:
        .byte "the GeoUltra Companion.", 0
ByOwn:  .byte "the gateway you set.", 0
StartEnd:
        .byte " <a href=gulliver:help>Help</a>", 0
HelpPage:
        .byte "<title>GUlliver: help</title><h1>Help</h1><h2>Keys</h2>"
        .byte "<ul><li>cursor up and down: a line<li>SPACE, cursor right: a page down<li>cursor left: a page up"
        .byte "<li>HOME: the top<li>left arrow: back<li>C= B, C= F: back, forward<li>C= R: loads it again<li>RUN/STOP: stops a page that comes"
        .byte "<li>C= O: an address<li>C= S: a search<li>C= D: this page a favourite<li>C= L: the favourites"
        .byte "<li>C= H: the start page<li>C= A, C= C: selects all, copies<li>C= W: saves the page for geoWrite<li>C= Q: quits</ul>"
        .byte "<h2>Pages over https</h2><p>The Ultimate cannot read them itself. The GeoUltra Companion on your PC "
        .byte "does it for GUlliver, and the search: switch on 'Web pages for GUlliver' there. GUlliver finds it "
        .byte "by itself. Without it they go through FrogFind, a free service that is often away."
        .byte "<p>Now they go through ", 0
ListPage:
        .byte "<title>Favourites</title><h1>Favourites</h1><p>C= D on a page puts it here.<ul>", 0
EditPage:
        .byte "<title>Favourites</title><h1>A favourite</h1><p><b>Name:</b> ", 0
EditAddress:
        .byte "<p><b>Address:</b> ", 0
EditGroup:
        .byte "<p><b>Group:</b> ", 0
EditStart:
        .byte "<p><b>On the start page:</b> ", 0
EditEnd:
        .byte "<p><a href=gulliver:list>All favourites</a>", 0
        .include "logo.inc"
        .include "starticons.inc"
        .include "icons.inc"            ; Icons
NoPage: .byte "<h2>This page did not come</h2><p>The address was not found, the server does not answer, or "
        .byte "the Ultimate has no network connection.<p>C= R tries again, the left arrow goes back.", 0
NotHttp:
        .byte "<h2>This page did not come</h2><p>The answer is not that of a web server.", 0
OtherPage:
        .byte "<h2>Not for GUlliver</h2><p>It opens web pages, http:// and, through a gateway, https://; and gopher://.", 0
NoGate: .byte "<h2>The gateway does not answer</h2><p>Is the GeoUltra Companion on, with "
        .byte "'Web pages for GUlliver' switched on? Does the PC's firewall let it answer? C= R tries again.", 0
Refused:
        .byte "<h2>The site gives no page</h2><p>It answers with an error. The address may be wrong, or the "
        .byte "site turns away browsers it does not know. With the GeoUltra Companion on, more sites answer.", 0
Through:
        .byte "<p>The same page <a href=", '"', "http://frogfind.com/read?a=", 0
        .byte '"', ">through FrogFind</a> or <a href=", '"', "http://boingsearch.com/browse/?url=", 0
        .byte '"', ">through BoingSearch</a>", 0

        .segment "DATA"

Menu:   .byte 0, MENU_Y
MX0:    .word 0
MX1:    .word MENU_X
        .byte 4 | HORIZONTAL
        .word TGeos
        .byte DYN_SUB_MENU
        .word OGeos
        .word TPage
        .byte DYN_SUB_MENU
        .word OPage
        .word TGo
        .byte DYN_SUB_MENU
        .word OGo
        .word TFavs
        .byte DYN_SUB_MENU
        .word OFavs
GeosMenu:
        .byte 14, 14 + 14 * 3 + 1
GX0:    .word 0
GX1:    .word 90
        .byte 3 | VERTICAL
        .word TAbout
        .byte MENU_ACTION
        .word MAbout
        .word TGateM
        .byte MENU_ACTION
        .word MGate
        .word TQuit
        .byte MENU_ACTION
        .word MQuit
PageMenu:
        .byte 14, 14 + 14 * 6 + 1
PX0:    .word 29
PX1:    .word 146
        .byte 6 | VERTICAL
        .word TOpen
        .byte MENU_ACTION
        .word MOpen
        .word TReload
        .byte MENU_ACTION
        .word MReload
        .word TStop
        .byte MENU_ACTION
        .word MStop
        .word TCopy
        .byte MENU_ACTION
        .word MCopy
        .word TSave
        .byte MENU_ACTION
        .word MSave
        .word TPics
        .byte MENU_ACTION
        .word MPics
GoMenu: .byte 14, 14 + 14 * 4 + 1
OX0:    .word 57
OX1:    .word 146
        .byte 4 | VERTICAL
        .word TBack
        .byte MENU_ACTION
        .word MBack
        .word TFor
        .byte MENU_ACTION
        .word MFor
        .word TStart
        .byte MENU_ACTION
        .word MStart
        .word TFind
        .byte MENU_ACTION
        .word MSearch
FavMenu:                        ; (OFavs: its height and its items' number)
        .byte 14, 14 + 14 * 2 + 1
FX0:    .word 78
FX1:    .word 200
FavItems:
        .byte 2 | VERTICAL
        .word TKeep
        .byte MENU_ACTION
        .word MKeep
        .word TList
        .byte MENU_ACTION
        .word MList
        .repeat FAV_PICKS, i
        .word favNames + i * FAV_NAME
        .byte MENU_ACTION
        .word MFav
        .endrepeat
TGeos:  .byte "geos", 0
TFavs:  .byte "favourites", 0
TPage:  .byte "page", 0
TGo:    .byte "go", 0
TAbout: .byte "about GUlliver", 0
TGateM: .byte "gateway", 0
TKeep:  .byte "add this page  ", CBM_LOGO, " D", 0
TCopy:  .byte "copy  ", CBM_LOGO, " C", 0
TSave:  .byte "save  ", CBM_LOGO, " W", 0
TPics:  .byte "  always show pictures", 0
TList:  .byte "show all  ", CBM_LOGO, " L", 0
TFind:  .byte "search  ", CBM_LOGO, " S", 0
TQuit:  .byte "quit  ", CBM_LOGO, " Q", 0
TOpen:  .byte "open address  ", CBM_LOGO, " O", 0
TReload:
        .byte "load again  ", CBM_LOGO, " R", 0
TStop:  .byte "stop", 0
TBack:  .byte "back  ", CBM_LOGO, " B", 0
TFor:   .byte "forward  ", CBM_LOGO, " F", 0
TStart: .byte "start page  ", CBM_LOGO, " H", 0

OpenBox:
        .byte SET_DB_POS, 48, 111
BX0:    .word 24
BX1:    .word 295
        .byte DBTXTSTR, 12, 18
BoxText:
        .word TAddress
        .byte DBGETSTRING, 12, 28, r5
        .byte TYPED_MAX
        .byte OK, 1, 44
        .byte CANCEL, 26, 44
        .byte 0
MountBox:
        .byte DEF_DB_POS | 1
        .byte DBTXTSTR, 16, 30
        .word message
        .byte YES, 1, 72
        .byte NO, 17, 72
        .byte 0
TAddress:
        .byte BOLDON, "Address of the page:", PLAINTEXT, 0
TSearch:
        .byte BOLDON, "Search for:", PLAINTEXT, 0
TGate:  .byte BOLDON, "The gateway (empty: automatic):", PLAINTEXT, 0
AboutBox:
        .byte DEF_DB_POS | 1
        .byte DBTXTSTR, 16, 22
        .word TAb1
        .byte DBTXTSTR, 16, 40
        .word TAb2
        .byte DBTXTSTR, 16, 52
        .word TAb3
        .byte OK, 17, 72
        .byte 0
TAb1:   .byte BOLDON, "GUlliver V0.1", PLAINTEXT, 0
TAb2:   .byte "Web pages for GeoUltra.", 0
TAb3:   .byte "idreamtin8bits.com", 0

