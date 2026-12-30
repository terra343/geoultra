; GUlliver, the web browser of GeoUltra 64 and 128 (docs/design/GULLIVER.md): start,
; menu, keys and clicks, fetching and the history. The page comes from http.s
; through body.s and read.s to page.s and lay.s, and show.s draws it, all a piece
; at a time from appMain (Tick), so that it can be stopped and used meanwhile.
; Own code.

        .include "geos.inc"
        .include "web.inc"
        .include "doc.inc"

        .import ShowInit, ShowPage, ShowScroll, ShowMore, ShowAddress, ShowStatus, ShowBar, LinkAt, Clear
        .import top, drawn, wide, ShowTitle, Paint, PaintMenu, MenuGone, thumbAt, thumbH
        .import GophSearch, GophWords
        .import PicClick, PicTick, PicStop, PicSwitch, picsOn, picLink, picNext
        .import PageNew, PageFlush, LinkGet, LineGet, LineOf, inLine, docAt, lines, cut, textBuf, ReuDo
        .import HttpCan, HttpStart, HttpStep, HttpStop, location, total
        .import UrlJoin, UrlGate, UrlBase, url, base, gate, scheme
        .import RdStart, RdByte, RdEnd
        .import __BSS_RUN__, __BSS_SIZE__, __TEXTS_RUN__, __TEXTS_SIZE__, __ONCE_SIZE__
        .import __COPY_LOAD__, __DOCX_LOAD__, __DOCX_SIZE__, CopyIt, CopyDo
        .import SelStart, SelUp, SelDrag, SelAll, selPic
        .import __MARKS_LOAD__, __MARKS_RUN__, __MARKS_SIZE__
        .import MarksInit, MarkAdd, MarkDrop, MarksHtml, SearchUrl, GateFor, GateSave, GateAgain, gateHost, gateKind, Send
        .export FileEngine, typed, note, Status, ByGate, Up, Down

DoMenu          = $C151         ; GEOS jump table
GotoFirstMenu   = $C1BD
DoDlgBox        = $C256
EnterDeskTop    = $C22C
StartMouseMode  = $C14E
StashRAM        = $C2C8
FetchRAM        = $C2CB
i_Rectangle     = $C19F
SetPattern      = $C139

guExtTable      = $C0E4         ; GeoUltra's extension jump table is at this address
FE_ENTRY        = 30
HIST_BANK       = 5             ; the history: 256 bytes an address
HIST_MAX        = 64
OWN_LEN         = 9             ; "gulliver:", the pages of our own
TYPED_MAX       = 60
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

        .assert __ONCE_SIZE__ <= $300, lderror, "ONCE is longer than PAGES: BSS lies over it"

        .segment "START"

Start:  jmp Begin

        .segment "CODE"

Begin:  LoadW r0, __TEXTS_RUN__ ; our own pages to the REU: BSS lies over them
        LoadW r1, __TEXTS_RUN__
        LoadW r2, __TEXTS_SIZE__
        lda #TEXT_BANK
        sta r3L
        jsr StashRAM
        LoadW r0, __MARKS_LOAD__ ; (marks.s: where it runs)
        LoadW r1, __MARKS_RUN__
        LoadW r2, __MARKS_SIZE__
        jsr StashRAM
        LoadW r0, __COPY_LOAD__
        LoadW r1, __COPY_LOAD__
        LoadW r2, __DOCX_LOAD__ + __DOCX_SIZE__ - __COPY_LOAD__
        jsr StashRAM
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
        lda #ST_WR_FORE | ST_WR_BACK
        sta dispBufferOn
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
        ldx #0                  ; (from the start page on)
        jsr CopyStart
        jmp Go

; FileEngine: the engine's entry (A = function, Y, r0-r4).
FileEngine:
        jmp (feVec)

; Double: the x of the menus and the box, given for 40 columns, for 80.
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
        rts

; Tick (appMain): what there is to do, a little at a time.
Tick:   lda menuNumber          ; (nothing over an open menu)
        bne @r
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
:       rts

; Fetch: what has come of the page.
Fetch:  jsr HttpStep
        cmp #HS_WAIT
        beq @r
        cmp #HS_MORE
        beq @more
        cmp #HS_DONE
        beq @done
        cmp #HS_REDIRECT
        beq @there
        lda #0
        sta loading
        jmp Failed
@done:  lda #0
        sta loading
        jmp Status
@more:  lda seconds             ; (once a second: it takes as long as 1 KB)
        cmp said
        beq @r
        sta said
        jmp Status
@there: lda #0
        sta loading
        dec jumps
        beq @many
        jsr UrlBase             ; (it may be a part of an address)
        LoadW r0, location
        lda r0L
        ldy r0H
        jsr UrlJoin
        bcs @many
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
Go:     jsr GophSearch          ; a search of Gopher's: what for?
        bcc @go
        lda #0
        sta typed
        lda #<TSearch
        ldy #>TSearch
        jsr Typed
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
@start: lda url,x
        pha
        jsr UrlBase
        jsr RdStart
        pla
        cmp #'l'                ; gulliver:list, the addresses with "remove"
        beq @list
        LoadW tx, StartPage
        jsr HtmlOn
        jsr GateAgain           ; which gateway, as it is now
        ldx gateKind
        lda ByL,x
        sta tx
        lda ByH,x
        sta tx + 1
        jsr HtmlOn
        lda #<gateHost
        ldy #>gateHost
        jsr Send
        LoadW tx, StartKeys
        jsr HtmlOn
        clc
        bcc @marks
@list:  LoadW tx, ListPage
        jsr HtmlOn
        sec
@marks: jsr MarksHtml
        jmp RdEnd
@web:   jsr HttpCan             ; this Ultimate itself, else the gateway
        bcc @http
        lda scheme
        cmp #U_HTTPS
        beq :+
        jmp @other
:       jsr UrlBase             ; (what is shown when it fails)
        ldx #0
        jsr GateFor
        jsr UrlGate
        bcc @http
        jmp @long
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
        pha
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
@gone:  lda gateKind            ; (FrogFind: nothing better to offer)
        beq @plain
        pla
        jsr PageNew
        lda #1
        sta redraw
        jsr RdStart
        LoadW tx, NoGate
        jsr HtmlOn
        ldy #$FF                ; the same page through FrogFind
@skip:  iny
        lda gateHost,y
        bne @skip
        tya
        clc
        adc #<base
        pha
        lda #>base
        adc #0
        tay
        pla
        jsr Send
        LoadW tx, NoGateEnd
        jsr HtmlOn
        jmp RdEnd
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

; Failed: X = why (HE_*, the file engine's errors): a page that says so.
Failed: lda #1
        sta redraw
        txa
        pha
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
        ldx #TEXT_BANK
        jsr ReuDo
        jsr FetchRAM
        lda char
        beq @end
        jsr RdByte
        IncW tx
        jmp HtmlOn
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

; Noted: A/Y = a message for the status line (Open clears it).
Noted:  sta note
        sty note + 1
        jmp Recover

; --- what the user does

; Press (otherPressVec): a link, or the scroll bar.
Press:  lda mouseData
        bmi @release
        jsr SelStart            ; (on the page: what it is shows when it comes up)
        bcs @bar
        rts
@release:
        jsr SelUp
        bcs @none
        lda selPic
        ora selPic + 1
        beq :+
        lda #<TPicSel
        ldy #>TPicSel
        jmp Noted
:       jsr LinkAt
        bcs @none
        sta picLink
        stx picLink + 1
        jsr LinkGet
        bcs @none
        jsr PicClick            ; (a picture is loaded into the page)
        bcc @none
        jsr Stop
        lda #<textBuf
        ldy #>textBuf
        jsr UrlJoin
        bcs @none
        ldx #OWN_LEN            ; "gulliver:drop/12" (UrlJoin leaves url for a scheme
                                ; not its own: textBuf) on a page of ours (no page
@own:   lda StartUrl - 1,x      ; of the web may take an address out)
        cmp textBuf - 1,x
        bne @go
        cmp base - 1,x
        bne @r
        dex
        bne @own
        lda textBuf + OWN_LEN
        cmp #'d'
        bne @go
        jsr MarkDrop
        pha                     ; (its message)
        tya
        pha
        jsr Reload
        pla
        tay
        pla
        jmp Noted
@go:    jmp Go
@none:  rts
@bar:   lda mouseXPos + 1       ; r0: x as in 40 columns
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

Recover:                        ; (a menu closed, a box gone)
        jsr MenuGone
        lda #1
        sta redraw
        rts

; --- the menus

; A menu opens: its colours; r0 = it.
OGeos:  lda #0
        ldx #<GeosMenu
        ldy #>GeosMenu
        bne Opens
OPage:  LoadW PicItem, TPics
        bit picsOn
        bpl :+
        LoadW PicItem, TPicsOn
:       lda #1
        ldx #<PageMenu
        ldy #>PageMenu
        bne Opens
OGo:    lda #2
        ldx #<GoMenu
        ldy #>GoMenu
Opens:  stx tx                  ; (PaintMenu uses r0)
        sty tx + 1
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
        jmp EnterDeskTop
MKeep:  jsr GotoFirstMenu
Keep:   jsr MarkAdd
        jmp Noted
MList:  jsr GotoFirstMenu
List:   ldx #ListUrl - StartUrl
        jsr CopyOwn
        jmp Go
MSearch:
        jsr GotoFirstMenu
Search: lda #0
        sta typed
        lda #<TSearch
        ldy #>TSearch
        jsr Typed
        bcs @r
        jsr Stop
        jsr SearchUrl
        bcs @r
        jmp Go
@r:     rts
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
        cmp #DISK               ; (SaveAs)
        beq @r
        cmp #CANCEL
        beq @no
        lda typed
        beq @no
        lda #OK
        clc
@r:     rts
@no:    sec
        rts

MOpen:  jsr GotoFirstMenu
Ask:    lda #0
        sta typed
        lda #<TAddress
        ldy #>TAddress
        jsr Typed
        bcs @r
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
        beq @join
        inx
        iny
        bne @copy
@join:  jsr Stop
        lda #<textBuf
        ldy #>textBuf
        jsr UrlJoin
        bcs @r
        jmp Go
@r:     rts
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
SaveAs: ldx #DOC_PREP           ; the page as a geoWrite document: its name, and the drive
@ask:   jsr CopyDo
        ldx #DISK
        stx DriveIcon
        ldx #NAME_MAX
        stx TypedLen
        jsr Typed
        ldx #0
        stx DriveIcon
        ldx #TYPED_MAX
        stx TypedLen
        ldx #DOC_NEXT
        cmp #DISK
        beq @ask
        cmp #OK
        bne @r
        ldx #DOC_WRITE
        jsr CopyDo
        jmp Noted
@r:     rts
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

HttpText:       .byte "http://", 0
StartUrl:       .byte "gulliver:start", 0
ListUrl:        .byte "gulliver:list", 0
TConnect:       .byte "Connecting ...", 0
TLoading:       .byte "Loading ... ", 0
TReady:         .byte "Ready. ", 0
TPicSel:        .byte "This picture is selected: C= C copies it.", 0
TCut:           .byte "Too long, the rest is left out. ", 0
TBytes:         .byte " bytes", 0

ByL:            .byte <ByFrog, <ByCompanion, <ByOwn      ; (gateKind)
ByH:            .byte >ByFrog, >ByCompanion, >ByOwn

        .segment "TEXTS"                ; (in the REU: HtmlOn)

StartPage:
        .byte "<title>GUlliver</title><h1>GUlliver</h1>"
        .byte "<p>Web pages on GeoUltra. Choose a place, or type an address with C= O."
        .byte "<ul><li><a href=http://bbs.idreamtin8bits.com/u64-feed.json>IDreamtIn8Bits.com: the latest posts</a>"
        .byte "<li><a href=http://frogfind.com/>FrogFind</a>: pages made simple"
        .byte "<li><a href=http://info.cern.ch/>info.cern.ch</a>: where the web began"
        .byte "<li><a href=gopher://gopher.floodgap.com/>Floodgap</a>: Gopher, menus and texts from before the web</ul>"
        .byte 0
ByFrog: .byte "<p>Pages over https and the search (C= S) go through FrogFind, which often finds nothing. Better: "
        .byte "the GeoUltra Companion on your PC, with 'Web pages for GUlliver' switched on. GUlliver "
        .byte "then finds it by itself.<p>Now: ", 0
ByCompanion:
        .byte "<p>Pages over https and the search (C= S) go through the GeoUltra Companion: ", 0
ByOwn:  .byte "<p>Pages over https and the search (C= S) go through the gateway you set: ", 0
StartKeys:
        .byte "<p><b>Keys:</b> cursor up and down a line, SPACE and cursor right a page down, cursor left "
        .byte "a page up, HOME the top, the left arrow back, RUN/STOP stops a page that comes.</p>", 0
ListPage:
        .byte "<title>GUlliver</title><h1>Addresses</h1><p>C= D on a page keeps its address here.", 0
NoPage: .byte "<h2>This page did not come</h2><p>The address was not found, the server does not answer, or "
        .byte "the Ultimate has no network connection.<p>C= R tries again, the left arrow goes back.", 0
NotHttp:
        .byte "<h2>This page did not come</h2><p>The answer is not that of a web server.", 0
OtherPage:
        .byte "<h2>Not for GUlliver</h2><p>It opens web pages, http:// and, through a gateway, https://; and gopher://.", 0
NoGate: .byte "<h2>The gateway does not answer</h2><p>Is the GeoUltra Companion on, with "
        .byte "'Web pages for GUlliver' switched on? Does the PC's firewall let it answer? C= R tries again.<p><a href=", '"', "http://frogfind.com", 0
NoGateEnd:
        .byte '"', ">Try it through FrogFind</a>", 0

        .segment "DATA"

Menu:   .byte 0, MENU_Y
MX0:    .word 0
MX1:    .word MENU_X
        .byte 3 | HORIZONTAL
        .word TGeos
        .byte DYN_SUB_MENU
        .word OGeos
        .word TPage
        .byte DYN_SUB_MENU
        .word OPage
        .word TGo
        .byte DYN_SUB_MENU
        .word OGo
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
        .byte 14, 14 + 14 * 7 + 1
PX0:    .word 29
PX1:    .word 146
        .byte 7 | VERTICAL
        .word TOpen
        .byte MENU_ACTION
        .word MOpen
        .word TReload
        .byte MENU_ACTION
        .word MReload
        .word TStop
        .byte MENU_ACTION
        .word MStop
        .word TKeep
        .byte MENU_ACTION
        .word MKeep
        .word TCopy
        .byte MENU_ACTION
        .word MCopy
        .word TSave
        .byte MENU_ACTION
        .word MSave
PicItem:
        .word TPics
        .byte MENU_ACTION
        .word MPics
GoMenu: .byte 14, 14 + 14 * 5 + 1
OX0:    .word 57
OX1:    .word 146
        .byte 5 | VERTICAL
        .word TBack
        .byte MENU_ACTION
        .word MBack
        .word TFor
        .byte MENU_ACTION
        .word MFor
        .word TStart
        .byte MENU_ACTION
        .word MStart
        .word TList
        .byte MENU_ACTION
        .word MList
        .word TFind
        .byte MENU_ACTION
        .word MSearch
TGeos:  .byte "geos", 0
TPage:  .byte "page", 0
TGo:    .byte "go", 0
TAbout: .byte "about GUlliver", 0
TGateM: .byte "gateway", 0
TKeep:  .byte "keep the address  ", CBM_LOGO, " D", 0
TCopy:  .byte "copy  ", CBM_LOGO, " C", 0
TSave:  .byte "save  ", CBM_LOGO, " W", 0
TPics:  .byte "  always show pictures", 0
TPicsOn:
        .byte "* always show pictures", 0
TList:  .byte "addresses  ", CBM_LOGO, " L", 0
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
TypedLen:
        .byte TYPED_MAX
        .byte OK, 1, 44
        .byte CANCEL, 26, 44
DriveIcon:
        .byte 0, 13, 44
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

Doubles:                        ; (Double)
        .word MX1, GX1, PX0, PX1, OX0, OX1, BX0, BX1
DoublesEnd:
