; GUlliver: Gopher (docs/design/GULLIVER.md "Gopher"; the protocol: RFC 1436, its
; addresses: RFC 4266). http.s connects, asks and reads; here are what to ask for
; (GophAsk), what the answer is (GophKind), and a menu made into HTML for the page's
; reader, a byte at a time: GophStart, GophByte, GophEnd. A menu is shown in the fixed
; font, as its lines are laid out for one. tests/gulliver/webread.py `gopher_html` is
; the same in Python. Own code.

        .include "web.inc"

        .import RdStart, RdByte, RdLetter, RdEnd, HexDigits, PlainByte, Out, IsAlnum
        .import url, host, pathAt, scheme, location, FindPath
        .export GophAsk, GophKind, GophStart, GophByte, GophEnd, GophSearch, GophWords

TAB             = 9
LF              = 10
CR              = 13
FIELDS          = 4             ; selector, host, port, and what Gopher+ adds
ROW_MAX         = 254
row             = location      ; a line of the menu (http.s: where a redirect goes, which
                                ; Gopher has not; GophAsk's selector before that)

        .segment "ZEROPAGE" : zeropage

gp:     .res 2

        .segment "BSS"

rowLen:         .res 1
begins:         .res FIELDS + 1 ; where its fields begin (0: the text)
fields:         .res 1          ; tabs
at:             .res 1
raw:            .res 1          ; (Field) $80: not in "%" form
to:             .res 2          ; (Code) the routine a byte goes to
urlLen:         .res 1

        .segment "RODATA"

Title:          .byte "<title>", 0
TitleEnd:       .byte "</title><pre>", 0
Link:           .byte "<a href=", '"', "gopher://", 0
LinkUrl:        .byte "<a href=", '"', 0
LinkMid:        .byte '"', ">", 0
LinkEnd:        .byte "</a>", 0
Types:          .byte "107h"            ; (their icons, after the file's)

        .segment "CODE"

; GophKind: A = K_*, from the type in url (a letter after the first "/"; none: a menu).
GophKind:
        jsr Type
        beq @menu
        cmp #'1'
        beq @menu
        cmp #'7'
        beq @menu
        cmp #'0'
        beq @text
        cmp #'h'
        beq @html
        lda #K_OTHER
        rts
@menu:  lda #K_GOPHER
        rts
@text:  lda #K_TEXT
        rts
@html:  lda #K_HTML
        rts

; Type: A = the type, 0 when none is given; X = its place in url.
Type:   ldx pathAt
        lda url,x
        beq @r
        inx
        lda url,x
@r:     rts

; GophAsk: the selector, its "%" forms undone, to the buffer A/Y, zero-ended.
GophAsk:
        sta gp
        sty gp + 1
        jsr Type
        ldy #0
        cmp #0
        beq @end
@ch:    inx
        lda url,x
        beq @end
        cmp #'%'
        bne @put
        lda url + 1,x
        jsr Hex
        bcs @as
        asl
        asl
        asl
        asl
        sta at
        lda url + 2,x
        jsr Hex
        bcs @as
        inx
        inx
        ora at
        beq @ch                 ; (a zero would end it)
        cmp #CR                 ; (and a line's end would ask for something else)
        beq @ch
        cmp #LF
        beq @ch
        bne @put
@as:    lda #'%'
@put:   sta (gp),y
        iny
        bne @ch
@end:   lda #0
        sta (gp),y
        rts

; Hex: the digit A -> its value; C set when it is none. Keeps X, Y.
Hex:    sec
        sbc #'0'
        cmp #10
        bcc @r
        ora #$20                ; (letters: "A" - "0" is $11)
        sbc #$31
        cmp #6
        bcs @r
        adc #10
        clc
@r:     rts

GophStart:
        jsr RdStart
        lda #<Title
        ldy #>Title
        jsr Out
        lda #0
        sta rowLen
        tax
@host:  stx at
        lda host,x
        beq @end
        jsr PlainByte
        ldx at
        inx
        bne @host
@end:   lda #<TitleEnd
        ldy #>TitleEnd
        jmp Out

GophByte:
        cmp #CR
        beq @r
        cmp #LF
        beq Line
        ldx rowLen
        cpx #ROW_MAX
        bcs @r
        sta row,x
        inc rowLen
@r:     rts

GophEnd:
        lda rowLen
        beq :+
        jsr Line
:       jmp RdEnd

; Line: the line in row as HTML: an icon, its text, a link when GUlliver can go there.
Line:   ldx rowLen
        lda #0
        sta row,x
        sta rowLen
        sta fields
        sta raw
        ldx row
        beq @lf
        cpx #'.'                ; "." alone: the end
        bne @split
        ldx row + 1
        beq @r
@split: tax
        tay                     ; the tabs to zeros
@ch:    lda row,x
        beq @kind
        inx
        cmp #TAB
        bne @ch
        lda #0
        sta row - 1,x
        cpy #FIELDS
        bcs @ch
        iny
        txa
        sta begins,y
        bne @ch
@kind:  sty fields
        lda row
        beq @lf
        cmp #'i'
        beq @info
        cmp #'3'
        beq @info
        cpy #3
        bcc @info
        ldx #3
@type:  cmp Types,x
        beq @icon
        dex
        bpl @type
@icon:  txa                     ; ($FF: a file, which is no link)
        pha
        clc
        adc #$80 + ICON_MENUS + 1
        jsr RdLetter
        pla
        bmi @text
        cmp #3
        beq @web
        bne @link
@info:  jsr @space              ; (as wide as an icon)
        jsr @space
        jsr @space
@text:  jsr Text
@lf:    lda #LF
        .byte $2C               ; (BIT: over the next)
@space: lda #' '
        jmp RdByte
@r:     rts
@web:   ldy begins + 1          ; "URL:http://...": any address
        ldx #0
@url:   lda row,y
        cmp UrlMark,x
        bne @link
        iny
        inx
        cpx #4
        bcc @url
        sty begins + 1
        lda #<LinkUrl
        ldy #>LinkUrl
        jsr Out
        ror raw                 ; (C set)
        ldx #1
        jsr Field
        jmp @name
@link:  lda #<Link
        ldy #>Link
        jsr Out
        ldx #2
        jsr Field
        lda #':'
        jsr RdByte
        ldx #3
        jsr Field
        lda #'/'
        jsr RdByte
        lda row
        jsr RdByte
        ldx #1
        jsr Field
@name:  lda #<LinkMid
        ldy #>LinkMid
        jsr Out
        jsr Text
        lda #<LinkEnd
        ldy #>LinkEnd
        jsr Out
        jmp @lf

UrlMark:        .byte "URL:"

; Text: the line's text, as HTML writes it.
Text:   ldx #1
@ch:    stx at
        lda row,x
        beq @r
        jsr PlainByte
        ldx at
        inx
        bne @ch
@r:     rts

; Field: the line's field X into a link, in "%" form (raw: only what would end
; the link).
Field:  lda #<RdByte
        sta to
        lda #>RdByte
        sta to + 1
        lda begins,x
        tax
@ch:    stx at
        lda row,x
        beq @r
        bit raw
        bpl @code
        cmp #'"'
        beq @code
        jsr PlainByte
        jmp @next
@code:  jsr Code
@next:  ldx at
        inx
        bne @ch
@r:     rts

; Code: A in "%" form to the routine `to`.
Code:   cmp #'-'
        bcc @hex
        cmp #'9' + 1            ; "-./0-9"
        bcc @plain
        cmp #'_'
        beq @plain
        cmp #'~'
        beq @plain
        jsr IsAlnum
        bcs @plain
@hex:   pha
        lda #'%'
        jsr @plain
        pla
        pha
        lsr
        lsr
        lsr
        lsr
        tax
        lda HexDigits,x
        jsr @plain
        pla
        and #$0F
        tax
        lda HexDigits,x
@plain: jmp (to)

; GophSearch: C set when url is a search without its words ("%09" and them).
GophSearch:
        lda scheme
        cmp #U_GOPHER
        clc
        bne @r
        jsr FindPath
        jsr Type
        cmp #'7'
        clc
        bne @r
@ch:    inx
        lda url,x
        sec
        beq @r
        cmp #'%'
        bne @ch
        lda url + 1,x
        cmp #'0'
        bne @ch
        lda url + 2,x
        cmp #'9'
        bne @ch
        clc
@r:     rts

; GophWords: the words at A/Y added to url. C set: too long.
GophWords:
        sta gp
        sty gp + 1
        lda #<@put
        sta to
        lda #>@put
        sta to + 1
        ldx #$FF
@len:   inx
        lda url,x
        bne @len
        stx urlLen
        lda #TAB
        jsr Code
        ldy #0
@ch:    sty at
        lda (gp),y
        beq @end
        jsr Code
        ldy at
        iny
        bne @ch
@end:   ldx urlLen
        cpx #URL_SIZE - 1
        bcs @r
        sta url,x
@r:     rts
@put:   ldx urlLen
        cpx #URL_SIZE - 1
        bcs :+
        sta url,x
        inc urlLen
:       rts
