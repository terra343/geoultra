; GUlliver: a page fetched over HTTP/1.0 (docs/design/GULLIVER.md "Fetching")
; through the Ultimate's network target, with FE_UCI, commands that firmware
; 3.14d has (gush's wget uses the same). It never waits: HttpStart connects and
; asks, HttpStep takes what has come and gives the body on, a byte at a time, so
; GUlliver stays usable meanwhile; HttpStop gives up. Gopher (gopher.s) goes the same
; way. Own code.

        .include "geos.inc"
        .include "web.inc"
        .include "net.inc"
        .assert HS_WAIT = TS_WAIT && HS_MORE = TS_MORE && HS_DONE = TS_DONE && HS_ERROR = TS_ERROR, error, "http.s: HS_*"
        .assert HOST_SIZE = NET_HOST_MAX, error, "http.s: host"

        .import TcpOpen, TcpClose, TcpRead, TcpPut, TcpFlush, tcpLeft
        .import UrlSplit, url, scheme, host, port, pathAt
        .import BodyStart, BodyByte, BodyEnd, GophAsk, GophKind
        .export HttpCan, HttpStart, HttpStep, HttpRead, HttpStop = TcpClose
        .export location, httpCode = status, kind, total, filing, looking, length, hasLength, httpLeft = tcpLeft
        .importzp hp

.enum                           ; hState: what the next byte belongs to
        H_STATUS
        H_NAME                  ; a header's name
        H_VALUE
        H_BODY
.endenum

.enum                           ; the headers that count (Names)
        F_TYPE
        F_LOCATION
        F_LENGTH
        F_NONE
.endenum
NAME_SIZE       = 16
TYPE_SIZE       = 24

        .segment "ZEROPAGE" : zeropage

tp:     .res 2                  ; a text of the request

        .segment "BSS"

hState:         .res 1
skip:           .res 1          ; (Text's place)
lineLen:        .res 1
field:          .res 1
name:           .res NAME_SIZE
status:         .res 3          ; "200"
kind:           .res 1          ; K_*
filing:         .res 1          ; the body is a file to save (body.s)
looking:        .res 1          ; the page's first bytes are still to be looked at (Look)
type:           .res TYPE_SIZE
length:         .res 3          ; the body's, when the server says it
hasLength:      .res 1
total:          .res 3          ; the body's bytes so far
CLEARED = * - hState            ; (by HttpStart)
location:       .res URL_SIZE   ; where a redirect goes, else empty (gopher.s: a menu's line)

        .segment "RODATA"

Get:            .byte "GET ", 0
Proto:          .byte " HTTP/1.0", CR, LF, "Host: ", 0
; (FrogFind has a short page for old browsers and answers one that says it is.)
Rest:           .byte CR, LF, "User-Agent: Mozilla/2.0 (compatible; GUlliver/0.1; Commodore 64)", CR, LF
                .byte "Accept: text/html, text/plain", CR, LF
                .byte "Connection: close", CR, LF, CR, LF, 0
LineEnd:        .byte CR, LF, 0
Names:          .byte "content-type", 0
NLocation:      .byte "location", 0
NLength:        .byte "content-length", 0
NameAt:         .byte 0, NLocation - Names, NLength - Names

        .segment "CODE"

; HttpCan: can this Ultimate fetch an address of `scheme` itself? C clear: yes. The one
; place that knows: a firmware with HTTPS is a test here and a second way in HttpStart
; (docs/design/GULLIVER.md "Another way to the network"). Destroys A.
HttpCan:
        lda scheme              ; (U_HTTP is 0)
        beq @yes
        cmp #U_GOPHER
        beq @yes
        sec
        rts
@yes:   clc
        rts

; HttpStart: url asked for. X = 0, or the error (HE_ADDRESS, the file engine's).
HttpStart:
        lda #0
        ldx #CLEARED
@clear: sta hState - 1,x
        dex
        bne @clear
        sta location
        lda #F_NONE
        sta field
        jsr HttpCan
        bcs @no
        jsr UrlSplit
        bcs @no
        lda #<host              ; a connection
        sta r5L
        lda #>host
        sta r5H
        lda port
        ldx port + 1
        jsr TcpOpen
        txa
        bne @r
        lda scheme
        cmp #U_GOPHER
        beq @gopher
        lda #<Get
        ldy #>Get
        jsr Text
        lda pathAt
        clc
        adc #<url
        tax
        lda #>url
        adc #0
        tay
        txa
        jsr Text
        lda #<Proto
        ldy #>Proto
        jsr Text
        lda #<host
        ldy #>host
        jsr Text
        lda #<Rest
        ldy #>Rest
@last:  jsr Text
        jsr TcpFlush
        txa
        beq @r
        pha
        jsr HttpStop
        pla
        tax
@r:     rts
@no:    ldx #HE_ADDRESS
        rts
@gopher:                        ; Gopher: the selector is all it asks for, and the
        lda #<location          ; answer begins with the page
        ldy #>location
        jsr GophAsk
        lda #<location
        ldy #>location
        jsr Text
        lda #0
        sta location
        lda #H_BODY
        sta hState
        jsr GophKind
        sta kind
        jsr BodyStart
        lda #<LineEnd
        ldy #>LineEnd
        jmp @last

; Text: the zero-ended text at A/Y into the request. An error shows at the last TcpFlush.
Text:   sta tp
        sty tp + 1
        ldy #0
@ch:    lda (tp),y
        beq @r
        iny
        sty skip
        jsr TcpPut
        ldy skip
        bne @ch
@r:     rts

; HttpRead: what has come, `tcpLeft` bytes at hp, as it is. A = HS_MORE; HS_WAIT; HS_DONE (the
; server closed it); HS_ERROR (X = why), the socket closed.
HttpRead:
        jsr TcpRead
        cmp #TS_ERROR
        beq HttpBad
        rts

; Look: a page (body.s) whose first bytes no text has is a file: sites send .cvt and .prg
; without a type, or as text.
Look:   ldy #0
        sty looking
@ch:    lda (hp),y
        cmp #' '
        bcs @is
        cmp #14                 ; (TAB to CR)
        bcs @file
        cmp #9
        bcc @file
@is:    iny
        cpy tcpLeft                ; (no more there)
        beq @r
        cpy #8
        bcc @ch
@r:     rts
@file:  inc filing
        rts

; HttpStep: what has come, read as the page. A = HS_*; X = why, for HS_ERROR. The socket
; is closed for all but HS_WAIT, HS_MORE and HS_FILE.
HttpStep:
        jsr HttpRead
        cmp #HS_DONE
        beq HttpEnd                ; the server closed it: all is there
        cmp #HS_MORE
        bne @r
@byte:  lda looking
        beq :+
        jsr Look
:       ldy filing
        bne @file
        lda (hp),y
        jsr Byte
        bcs @not
        IncW hp
        lda hState              ; as long as it said it would be?
        cmp #H_BODY
        bne @next
        jsr Redirect            ; (its own few words are not shown)
        bcs HttpEnd
        jsr Whole
        bcs HttpEnd
@next:  lda tcpLeft
        bne :+
        dec tcpLeft + 1
:       dec tcpLeft
        lda tcpLeft
        ora tcpLeft + 1
        bne @byte
        lda #HS_MORE
@r:     rts
@file:  lda #HS_FILE
        rts
@not:   ldx #HE_NOT_HTTP
HttpBad:
        txa
        pha
        jsr HttpStop
        pla
        tax
        lda #HS_ERROR
        rts
HttpEnd:
        jsr HttpStop
        lda hState
        cmp #H_BODY
        beq :+
        ldx #HE_NOT_HTTP        ; (it ended before the page)
        lda #HS_ERROR
        rts
:       jsr Redirect
        bcs @there
        jsr BodyEnd
        lda #HS_DONE
        rts
@there: lda #HS_REDIRECT
        rts

; Whole: C set when the body has the length its header gave.
Whole:  lda hasLength
        beq @no
        ldx #2
@c:     lda total,x
        cmp length,x
        bne @no
        dex
        bpl @c
        sec
        rts
@no:    clc
        rts

; Redirect: C set when the answer is "elsewhere" and says where.
Redirect:
        lda status
        cmp #'3'
        bne @no
        lda location
        beq @no
        sec
        rts
@no:    clc
        rts

; Byte: A, the answer's next. C set when it is no HTTP.
Byte:   ldx hState
        cpx #H_BODY
        bne @head
        inc total
        bne :+
        inc total + 1
        bne :+
        inc total + 2
:       jsr BodyByte
@ok:    clc
        rts
@head:  cmp #CR
        beq @ok
        cmp #LF
        beq @eol
        cpx #H_STATUS
        beq @status
        cpx #H_VALUE
        beq @value
        cmp #':'
        beq @named
        ora #$20
        ldx lineLen
        cpx #NAME_SIZE - 1
        bcs @ok
        sta name,x
        inc lineLen
        bne @ok
@named: jsr Which
        lda #H_VALUE
        sta hState
        lda #0
        sta lineLen
        beq @ok
@value: jsr Value
        clc
        rts
@status:                        ; "HTTP/1.1 200 ..."
        ldx lineLen
        cpx #12
        bcs @ok
        inc lineLen
        cpx #4
        bcs :+
        cmp HttpName,x
        bne @bad
:       cpx #9
        bcc @ok
        sta status - 9,x
        bcs @ok1
@eol:   ldy lineLen             ; a line's end
        lda #0
        sta lineLen
        cpx #H_STATUS
        bne :+
        cpy #12
        bcc @bad
:       cpx #H_NAME
        bne :+
        tya
        beq @body               ; an empty one: the page follows
:       lda #H_NAME
        sta hState
@ok1:   clc
        rts
@body:  lda #H_BODY
        sta hState
        jsr Kind
        jsr Redirect
        bcs @ok1
        jsr BodyStart
        clc
        rts
@bad:   sec
        rts

HttpName:       .byte "HTTP"

; Which: field = the header named.
Which:  ldy lineLen
        lda #0
        sta name,y
        ldx #F_NONE - 1
@one:   ldy NameAt,x
        stx field
        ldx #0
@ch:    lda Names,y
        cmp name,x
        bne @next
        iny
        inx
        cmp #0
        bne @ch
        rts
@next:  ldx field
        dex
        bpl @one
        lda #F_NONE
        sta field
        rts

; Value: A, a byte of the header field's value; spaces before it left out.
Value:  ldy lineLen
        bne :+
        cmp #' '
        beq @r
:       ldx field
        beq @type
        dex
        beq @location
        dex
        bne @r
        sec                     ; its length: length * 10 + A
        sbc #'0'
        cmp #10
        bcs @r
        inc lineLen
        sta hasLength           ; (kept a moment)
        ldx #2                  ; * 2, kept, * 4 more, together
@keep:  lda length,x
        pha
        dex
        bpl @keep
        jsr Twice
        jsr Twice
        clc
        ldx #0
        ldy #3
@add:   pla
        adc length,x
        sta length,x
        inx
        dey
        bne @add
        jsr Twice
        lda length
        clc
        adc hasLength
        sta length
        bcc :+
        inc length + 1
        bne :+
        inc length + 2
:       lda #1
        sta hasLength
@r:     rts
@type:  cpy #TYPE_SIZE - 1
        bcs @r
        cmp #';'                ; (its character set: UTF-8 is taken)
        bne :+
        lda #0
:       cmp #'A'
        bcc :+
        ora #$20
:       sta type,y
        lda #0
        sta type + 1,y
        inc lineLen
        rts
@location:
        cpy #URL_SIZE - 1       ; (a longer one goes nowhere: HE_ADDRESS)
        bcs @tooLong
        sta location,y
        lda #0
        sta location + 1,y
        inc lineLen
        rts
@tooLong:
        lda #':'                ; (no address: UrlJoin refuses it)
        sta location
        rts

Twice:  asl length
        rol length + 1
        rol length + 2
        rts

; Kind: kind = what the page is, from its type; none is HTML.
Kind:   lda #K_HTML
        ldx type
        beq @is
        ldy #0
@one:   ldx #0
@ch:    lda Types,y
        beq @found
        cmp type,x
        bne @next
        iny
        inx
        bne @ch
@next:  iny
        lda Types,y
        bne @next
        iny
        iny
        bne @one                ; (the last, empty, is found)
@found: lda Types + 1,y
@is:    sta kind
        rts

        .segment "RODATA"
Types:          .byte "text/html", 0, K_HTML
                .byte "application/xhtml", 0, K_HTML
                .byte "application/json", 0, K_JSON
                .byte "text/", 0, K_TEXT
                .byte 0, K_OTHER
