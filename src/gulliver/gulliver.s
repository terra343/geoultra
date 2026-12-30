; GUlliver, the web browser of GeoUltra 64 and 128 (docs/design/GULLIVER.md): start,
; menu, keys and clicks, fetching and the history. The page comes from http.s
; through body.s and read.s to page.s and lay.s, and show.s draws it, all a piece
; at a time from appMain (Tick), so that it can be stopped and used meanwhile.
; Own code.

        .include "geos.inc"
        .include "web.inc"
        .include "doc.inc"

        .import ShowInit, ShowPage, ShowScroll, ShowMore, ShowAddress, ShowStatus, ShowBar, LinkAt, Clear
        .import top, drawn, wide
        .import PageNew, LinkGet, lines, cut, textBuf, ReuDo
        .import HttpStart, HttpStep, HttpStop, location, total
        .import UrlJoin, UrlGate, UrlBase, url, base, gate, scheme
        .import RdStart, RdByte, RdEnd
        .import __BSS_RUN__, __BSS_SIZE__
        .export FileEngine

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
TYPED_MAX       = 60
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
wantTop:        .res 2          ; go there when the lines are there
typed:          .res TYPED_MAX + 1
status:         .res 48
num:            .res 3
at:             .res 1
lastLines:      .res 2

        .segment "START"

Start:  jmp Begin

        .segment "CODE"

Begin:  lda #<__BSS_RUN__       ; (GEOS clears no memory)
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
        lda #0
        ldx #200
        jsr Clear
        lda #ST_WR_FORE         ; (the page only on the screen: drawn anew after a
        sta dispBufferOn        ; menu or a box)
        ldx #0
@gate:  lda GateText,x
        sta gate,x
        beq :+
        inx
        bne @gate
:       bit wide                ; menu and box twice as wide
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
        lda redraw
        beq @fetch
        lda #0
        sta redraw
        jsr ShowAddress
        jsr ShowPage
        jsr Status
@fetch: lda loading
        beq @draw
        jsr Fetch
@draw:  jsr Wanted
        lda #3
        jsr ShowMore
        lda loading
        bne @r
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
        jsr ShowBar
        jsr Status
@r:     rts

; Wanted: back on a page seen before: to its line, as soon as it is there.
Wanted: lda wantTop
        ora wantTop + 1
        beq @r
        lda wantTop
        clc
        adc #ROWS
        tax
        lda wantTop + 1
        adc #0
        cpx lines
        sbc lines + 1
        bcc @go
        lda loading
        bne @r
        sta wantTop             ; (shorter by now: at its top)
        sta wantTop + 1
        rts
@go:    lda wantTop
        ldx wantTop + 1
        ldy #0
        sty wantTop
        sty wantTop + 1
        jmp SetTop
@r:     rts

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
Status: LoadW tx, TLoading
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
Go:     jsr KeepTop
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
        lda #1
        sta redraw
        ldx #0                  ; a page of our own?
@own:   lda StartUrl,x
        beq @start
        cmp url,x
        bne @web
        inx
        bne @own
@start: jsr UrlBase
        LoadW tx, StartPage
        jmp Html
@web:   lda scheme
        cmp #U_HTTP
        beq @http
        cmp #U_HTTPS
        bne @other
        jsr UrlBase             ; (what is shown when it fails)
        jsr UrlGate
        bcs @long
@http:  jsr UrlBase
        jsr ShowAddress
        lda #<TConnect
        ldy #>TConnect
        jsr ShowStatus
        jsr HttpStart
        txa
        bne Failed
        inc loading
        rts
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
@ch:    ldy #0
        lda (tx),y
        beq @end
        jsr RdByte
        IncW tx
        jmp @ch
@end:   jmp RdEnd

; Stop: no more of the page that comes.
Stop:   lda loading
        beq :+
        lda #0
        sta loading
        jsr HttpStop
:       rts

CopyStart:
        ldx #0
@c:     lda StartUrl,x
        sta url,x
        beq @r
        inx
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

; --- what the user does

; Press (otherPressVec): a link, or the scroll bar.
Press:  lda mouseData
        bmi @r
        jsr LinkAt
        bcs @bar
        jsr LinkGet
        bcs @r
        jsr Stop
        lda #<textBuf
        ldy #>textBuf
        jsr UrlJoin
        bcs @r
        jmp Go
@bar:   lda mouseXPos + 1       ; the bar: its upper half a page up
        ldx mouseXPos
        bit wide
        bpl :+
        lsr
        tay
        txa
        ror
        tax
        tya
:       cmp #>308
        bcc @r
        cpx #<308
        bcc @r
        lda mouseYPos
        cmp #TOP_Y
        bcc @r
        cmp #STATUS_Y - 3
        bcs @r
        cmp #(TOP_Y + STATUS_Y - 3) / 2
        bcs PageDown
        bcc PageUp
@r:     rts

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
        lda #1
        sta redraw
        rts

; --- the menus' items

MAbout: jsr GotoFirstMenu
        LoadW r0, AboutBox
        jsr DoDlgBox
        jmp Recover
MQuit:  jsr GotoFirstMenu
Quit:   jsr Stop
        jmp EnterDeskTop
MOpen:  jsr GotoFirstMenu
Ask:    lda #0
        sta typed
        LoadW r5, typed
        LoadW r0, OpenBox
        jsr DoDlgBox
        jsr Recover
        lda r0L
        cmp #CANCEL
        beq @r
        lda typed
        beq @r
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
        beq :+
        jsr Stop
        jsr RdEnd               ; (what came is the page)
        jmp Recover
:       rts
MBack:  jsr GotoFirstMenu
        jmp Back
MFor:   jsr GotoFirstMenu
        jmp Forward
MStart: jsr GotoFirstMenu
GoStart:
        jsr CopyStart
        jmp Go

        .segment "RODATA"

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
        .byte SHORTCUT | 'o'
        .word Ask
        .byte SHORTCUT | 'r'
        .word Reload
        .byte SHORTCUT | 'h'
        .word GoStart
        .byte SHORTCUT | 'q'
        .word Quit
KeysEnd:

HttpText:       .byte "http://", 0
GateText:       .byte "http://frogfind.com/read?a=", 0
StartUrl:       .byte "gulliver:start", 0
TConnect:       .byte "Connecting ...", 0
TLoading:       .byte "Loading ... ", 0
TReady:         .byte "Ready. ", 0
TCut:           .byte "Too long, the rest is left out. ", 0
TBytes:         .byte " bytes", 0

StartPage:
        .byte "<title>GUlliver</title><h1>GUlliver</h1>"
        .byte "<p>Web pages on GeoUltra. Choose a place, or type an address with C= O."
        .byte "<ul><li><a href=http://bbs.idreamtin8bits.com/u64-feed.json>IDreamtIn8Bits.com: the latest posts</a>"
        .byte "<li><a href=http://frogfind.com/>FrogFind</a>: search, and pages made simple"
        .byte "<li><a href=http://info.cern.ch/>info.cern.ch</a>: where the web began</ul>"
        .byte "<p><b>Keys:</b> cursor up and down a line, SPACE and cursor right a page down, cursor left "
        .byte "a page up, HOME the top, the left arrow back, RUN/STOP stops a page that comes.</p>", 0
NoPage: .byte "<h2>This page did not come</h2><p>The address was not found, the server does not answer, or "
        .byte "the Ultimate has no network connection.<p>C= R tries again, the left arrow goes back.", 0
NotHttp:
        .byte "<h2>This page did not come</h2><p>The answer is not that of a web server.", 0
OtherPage:
        .byte "<h2>Not for GUlliver</h2><p>It opens web pages, http:// and, through FrogFind, https://.", 0

        .segment "DATA"

Menu:   .byte 0, 14
MX0:    .word 0
MX1:    .word 84
        .byte 3 | HORIZONTAL
        .word TGeos
        .byte SUB_MENU
        .word GeosMenu
        .word TPage
        .byte SUB_MENU
        .word PageMenu
        .word TGo
        .byte SUB_MENU
        .word GoMenu
GeosMenu:
        .byte 14, 14 + 14 * 2 + 1
GX0:    .word 0
GX1:    .word 90
        .byte 2 | VERTICAL
        .word TAbout
        .byte MENU_ACTION
        .word MAbout
        .word TQuit
        .byte MENU_ACTION
        .word MQuit
PageMenu:
        .byte 14, 14 + 14 * 3 + 1
PX0:    .word 29
PX1:    .word 130
        .byte 3 | VERTICAL
        .word TOpen
        .byte MENU_ACTION
        .word MOpen
        .word TReload
        .byte MENU_ACTION
        .word MReload
        .word TStop
        .byte MENU_ACTION
        .word MStop
GoMenu: .byte 14, 14 + 14 * 3 + 1
OX0:    .word 57
OX1:    .word 140
        .byte 3 | VERTICAL
        .word TBack
        .byte MENU_ACTION
        .word MBack
        .word TFor
        .byte MENU_ACTION
        .word MFor
        .word TStart
        .byte MENU_ACTION
        .word MStart
TGeos:  .byte "geos", 0
TPage:  .byte "page", 0
TGo:    .byte "go", 0
TAbout: .byte "about GUlliver", 0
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
        .word TAddress
        .byte DBGETSTRING, 12, 28, r5, TYPED_MAX
        .byte OK, 1, 44
        .byte CANCEL, 26, 44
        .byte 0
TAddress:
        .byte BOLDON, "Address of the page:", PLAINTEXT, 0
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
