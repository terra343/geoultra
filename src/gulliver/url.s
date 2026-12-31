; GUlliver: addresses (docs/design/GULLIVER.md "Fetching"). UrlJoin: a link of
; the page `base` as a whole address in `url`; UrlGate: that address asked from
; the gateway (https); UrlSplit: host, port and path for http.s. The Python
; measure is urllib's urljoin (tests/gulliver/web.py). Own code.

        .include "web.inc"

        .export SwapUrl, UrlJoin, UrlGate, UrlSplit, UrlBase, IsAlnum, FindPath
        .export url, base, gate, scheme, held, HexDigits, host, port, pathAt

        .segment "ZEROPAGE" : zeropage

lp:     .res 2                  ; the link read

        .segment "BSS"

url:    .res URL_SIZE
base:   .res URL_SIZE
gate:   .res GATE_SIZE                 ; "http://host:port/read?a=", from the settings
host:   .res HOST_SIZE
port:   .res 2
pathAt: .res 1                  ; the path's place in url
scheme: .res 1
len:    .res 1                  ; url's length so far
from:   .res 1
to:     .res 1
colon:  .res 1
held:   .res URL_SIZE           ; (UrlGate)

        .segment "RODATA"

Schemes:        .byte "http", 0, "https", 0, "gopher", 0, "telnet", 0, 0
HexDigits:      .byte "0123456789ABCDEF"

        .segment "CODE"

; SwapUrl: base and url change places, for what works with the page's address. Destroys A, X, Y.
SwapUrl:
        ldx #URL_SIZE - 1
@b:     ldy url,x
        lda base,x
        sta url,x
        tya
        sta base,x
        dex
        cpx #$FF
        bne @b
        rts

; UrlJoin: A/Y = a link's text, zero-ended. A = scheme = U_*; url = the whole
; address, without a "#..." part. C set when it is too long or no address.
; Destroys X, Y, lp.
UrlJoin:
        sta lp
        sty lp + 1
        ldy #0
        sty len
        sty scheme
@skip:  lda (lp),y              ; (spaces before it)
        beq @kind
        cmp #' ' + 1
        bcs @kind
        inc lp
        bne @skip
        inc lp + 1
        bne @skip
@kind:  lda (lp),y              ; letters up to a ":" are a scheme
        cmp #':'
        beq @named
        iny
        cmp #'+'
        beq @kind
        cmp #'-'
        beq @kind
        cmp #'.'
        beq @kind
        jsr IsAlnum
        bcs @kind
        ldy #0
        lda (lp),y
        cmp #'/'
        bne @relative
        iny
        lda (lp),y
        cmp #'/'
        beq @host
        jsr BaseHost            ; "/path"
        jmp @rest
@host:  jsr BaseScheme          ; "//host/path"
        jmp @rest
@relative:
        cmp #'?'
        beq @query
        cmp #'#'
        beq @same
        cmp #0
        beq @same
        jsr BaseFolder          ; "name", "../name"
        jmp @rest
@same:  ldx #0
        beq @base
@query: ldx #'?'
@base:  jsr BaseTo              ; the page's own, without its "?..." for one
        jmp @rest
@named: cpy #0
        beq @bad
        jsr FindScheme
        cmp #U_OTHER
        beq @other
        ldy colon               ; "scheme://" or none of ours
        iny
        lda (lp),y
        cmp #'/'
        bne @other
        iny
        lda (lp),y
        cmp #'/'
        bne @other
        jsr PutScheme
        ldy colon
        bpl @copy               ; (always: from its ":" on)
@other: lda #U_OTHER
        sta scheme
        clc
        rts
@bad:   sec
        rts
@rest:  bcs @bad
        ldy #0
@copy:  lda (lp),y
        beq @end
        cmp #'#'
        beq @end
        cmp #' '
        bcc @next               ; (a line's end in it)
        beq @hex
        cmp #'"'                ; (these would end a link on our own pages)
        beq @hex
        cmp #'<'
        beq @hex
        cmp #'>'
        beq @hex
        jsr Put
        bcs @bad
@next:  iny
        bne @copy
@end:   jmp Tidy
@hex:   pha                     ; "%20"
        lda #'%'
        jsr Put
        pla
        pha
        lsr
        lsr
        lsr
        lsr
        ora #'0'                ; ($2x, $3x)
        jsr Put
        pla
        and #$0F
        tax
        lda HexDigits,x
        jsr Put
        bcs @bad
        bcc @next

; Put: A added to url. C set when it is full. Keeps Y.
Put:    ldx len
        cpx #URL_SIZE - 1
        bcs @r
        sta url,x
        inc len
@r:     rts

; FindScheme: the letters at lp up to Y (a ":"): A = scheme = U_*; colon = Y.
FindScheme:
        sty colon
        ldx #0
        stx scheme
@one:   ldy #0
@ch:    lda Schemes,x
        beq @end
        cpy colon
        beq @next
        lda (lp),y
        ora #$20
        cmp Schemes,x
        bne @next
        inx
        iny
        bne @ch
@end:   cpy colon
        bne @next
        lda scheme
        rts
@next:  lda Schemes,x
        beq :+
        inx
        bne @next
:       inx
        inc scheme
        lda Schemes,x
        bne @one
        lda #U_OTHER
        sta scheme
        rts

; PutScheme: the name of scheme.
PutScheme:
        ldy #0
        ldx scheme
        beq @put
@skip:  lda Schemes,y
        iny
        cmp #0
        bne @skip
        dex
        bne @skip
@put:   lda Schemes,y
        beq @r
        jsr Put
        iny
        bne @put
@r:     rts

; BaseScheme: "http:" of the page; scheme. C set when it is full.
BaseScheme:
        ldx #':'
        jsr BaseTo
        lda lp
        pha
        lda lp + 1
        pha
        lda #<base
        sta lp
        lda #>base
        sta lp + 1
        ldy len
        jsr FindScheme
        pla
        sta lp + 1
        pla
        sta lp
        lda #':'
        jmp Put

; BaseHost: "http://host:port" of the page.
BaseHost:
        jsr BaseScheme
        lda #'/'
        jsr Put
        jsr Put
        ldy len
@ch:    lda base,y
        beq @end
        cmp #'/'
        beq @end
        cmp #'?'
        beq @end
        jsr Put
        iny
        bne @ch
@end:   cpy #URL_SIZE           ; (C clear: it fits, base did)
        rts

; BaseFolder: the page's address up to its path's last "/".
BaseFolder:
        jsr BaseHost
        ldy len
        sty from                ; (no path: "/")
        ldx #0
        stx to
@find:  lda base,y
        beq @end
        cmp #'?'
        beq @end
        iny
        cmp #'/'
        bne @find
        sty to
        jmp @find
@end:   ldy from
        lda to
        bne @copy
        lda #'/'
        jmp Put
@copy:  lda base,y
        jsr Put
        iny
        cpy to
        bcc @copy
        clc
        rts

; BaseTo: the page's address up to the letter X (0: all of it) or its end.
BaseTo: stx to
        ldy #0
@ch:    lda base,y
        beq @end
        cmp to
        beq @end
        jsr Put
        iny
        bne @ch
@end:   lda to
        cmp #':'
        beq @r
        jsr UrlScheme
@r:     clc
        rts

; UrlScheme: scheme = that of the address in url.
UrlScheme:
        lda lp
        pha
        lda lp + 1
        pha
        lda #<url
        sta lp
        lda #>url
        sta lp + 1
        ldy #$FF
@ch:    iny
        lda url,y
        cmp #':'
        bne @ch
        jsr FindScheme
        pla
        sta lp + 1
        pla
        sta lp
        rts

; Tidy: the address whole: "/" when it has no path, "." and ".." in the path
; done. A = scheme, C clear; C set when it became too long or has no host.
Tidy:   ldx len
        lda #0
        sta url,x
        jsr FindPath
        bcs @no
        lda url,x
        cmp #'/'
        beq @path
        ldy len                 ; room for a "/"
        cpy #URL_SIZE - 1
        bcc @up
@no:    sec
        rts
@up:    lda url,y
        sta url + 1,y
        cpy pathAt
        beq @slash
        dey
        bne @up
@slash: lda #'/'
        sta url,y
        ldx pathAt
@path:  inx                     ; X reads, Y writes, both after a "/"
        txa
        tay
@part:  lda url,x
        cmp #'.'
        bne @copy
        lda url + 1,x
        jsr PartEnd
        beq @one
        cmp #'.'
        bne @copy
        lda url + 2,x
        jsr PartEnd
        bne @copy
        inx                     ; "..": back to the "/" before
        dey
        cpy pathAt
        beq @top
@back:  dey
        lda url,y
        cmp #'/'
        bne @back
@top:   iny
@one:   inx                     ; ".": nothing; past its "/"
        lda url,x
        cmp #'/'
        bne @part
        inx
        bne @part
@copy:  lda url,x
        sta url,y
        beq @end
        cmp #'?'
        beq @query
        inx
        iny
        cmp #'/'
        beq @part
        bne @copy
@query: lda url,x
        sta url,y
        beq @end
        inx
        iny
        bne @query
@end:   lda scheme
        clc
        rts

; PartEnd: Z set when A ends a part of a path. Keeps A, X, Y.
PartEnd:
        cmp #0
        beq @r
        cmp #'/'
        beq @r
        cmp #'?'
@r:     rts

; FindPath: X = pathAt = where url's path begins (or would). C set: no host.
FindPath:
        ldx #0
@colon: lda url,x
        inx
        cmp #':'
        bne @colon
        inx
        inx
        stx from
@ch:    lda url,x
        jsr PartEnd
        beq @end
        inx
        bne @ch
@end:   stx pathAt
        cpx from
        clc
        bne @r
        sec
@r:     rts

; UrlGate: url = the gateway's address for url: gate and url in its "%" form.
; C set when it is too long.
UrlGate:
        ldx #0
        stx len
@keep:  lda url,x
        sta held,x
        beq @gate
        inx
        bne @keep
@gate:  ldy #0
@g:     lda gate,y
        beq @url
        jsr Put
        iny
        bne @g
@url:   ldy #0
@ch:    lda held,y
        beq @end
        cmp #'-'
        bcc @hex
        cmp #':'
        beq @plain
        cmp #'_'
        beq @plain
        cmp #'~'
        beq @plain
        cmp #'9' + 1            ; "-./0-9"
        bcc @plain
        jsr IsAlnum
        bcs @plain
@hex:   pha
        lda #'%'
        jsr Put
        pla
        pha
        lsr a
        lsr a
        lsr a
        lsr a
        tax
        lda HexDigits,x
        jsr Put
        pla
        and #$0F
        tax
        lda HexDigits,x
        jsr Put
        jmp @next
@plain: jsr Put
@next:  bcs @full
        iny
        bne @ch
@end:   ldx len
        sta url,x
        lda #U_HTTP
        sta scheme
        clc
        rts
@full:  sec
        rts

; UrlBase: the page's address is url now.
UrlBase:
        ldx #URL_SIZE - 1
@c:     lda url,x
        sta base,x
        dex
        cpx #$FF
        bne @c
        rts

; UrlSplit: host, port (80, Gopher's 70, when none is given) and pathAt of url. C set when
; there is no host or its port is none.
UrlSplit:
        jsr FindPath
        bcs @bad
        lda #80
        ldx scheme
        cpx #U_GOPHER
        bne :+
        lda #70
:       sta port
        lda #0
        sta port + 1
        ldx from
        ldy #0
@h:     cpx pathAt
        beq @end
        lda url,x
        inx
        cmp #':'
        beq @port
        cmp #'@'                ; (a name and password: not asked for them)
        beq @bad
        sta host,y
        iny
        cpy #HOST_SIZE
        bcc @h
@bad:   sec
        rts
@port:  lda #0
        sta port
        sta port + 1
@digit: cpx pathAt
        beq @end
        lda url,x
        inx
        sec
        sbc #'0'
        cmp #10
        bcs @bad
        pha
        lda port + 1            ; port * 10
        sta to
        lda port
        asl port
        rol port + 1
        asl port
        rol port + 1
        clc
        adc port
        sta port
        lda to
        adc port + 1
        sta port + 1
        asl port
        rol port + 1
        pla
        clc
        adc port
        sta port
        bcc @digit
        inc port + 1
        bne @digit
@end:   lda #0
        sta host,y
        cpy #1                  ; (C clear for none)
        bcc @bad
        clc
        rts

; IsAlnum: C set when A is a letter or a digit. Keeps A, X, Y.
IsAlnum:
        cmp #'0'
        bcc @no
        cmp #'9' + 1
        bcc @yes
        cmp #'A'
        bcc @no
        cmp #'Z' + 1
        bcc @yes
        cmp #'a'
        bcc @no
        cmp #'z' + 1
        bcs @no
@yes:   sec
        rts
@no:    clc
        rts
