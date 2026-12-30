; GUlliver: a page's body to what reads it (docs/design/GULLIVER.md): HTML as it
; is, idreamtin8bits.com's feed and posts through feed.s, any other text as it
; stands in <pre>. BodyStart, BodyByte (A), BodyEnd, called by http.s. A file
; (K_OTHER) is not shown: it is saved (`filing`: down.s), but for an error's.
; Own code.

        .include "web.inc"

        .import RdStart, RdByte, RdEnd, FeedStart, FeedByte, FeedEnd, PostStart, PostByte, PlainByte
        .import GophStart, GophByte, GophEnd
        .import wantFile, kind, httpCode, filing, looking, url, pathAt, picking, PicByte
        .export BodyStart, BodyByte, BodyEnd

        .segment "BSS"

take:   .res 2                  ; the routine for each byte
at:     .res 1

        .segment "RODATA"

Pre:            .byte "<pre>"
PreEnd:
FeedPath:       .byte "/u64-feed.json", 0
PostPath:       .byte "/u64-feed/", 0

        .segment "CODE"

BodyStart:
        lda picking
        beq :+
        jmp @picture
:       ldx httpCode            ; to be saved whatever it is? (not what sends it on; Gopher's: 0)
        cpx #'3'
        bcs :+
        lsr wantFile
        bcc :+
        jmp @file
:       lda httpCode            ; ("200": a page that may be a file: http.s Look)
        lsr
        eor #'2' >> 1
        bne :+
        inc looking
:       lda kind
        beq @html
        cmp #K_GOPHER
        beq @menu
        cmp #K_OTHER
        beq @file
        cmp #K_JSON
        bne @text
        ldx #0
        jsr IsPath
        bne @plain
        lda #<FeedByte
        ldy #>FeedByte
        jsr Set
        jmp FeedStart
@text:  ldx #PostPath - FeedPath
        jsr IsPath
        bne @plain
        lda #<PostByte
        ldy #>PostByte
        jsr Set
        jmp PostStart
@plain: lda #<PlainByte
        ldy #>PlainByte
        jsr Set
        jsr RdStart
        lda #0
        sta at
@pre:   ldx at
        lda Pre,x
        jsr RdByte
        inc at
        lda at
        cmp #PreEnd - Pre
        bcc @pre
        rts
@html:  lda #<RdByte
        ldy #>RdByte
        jsr Set
        jmp RdStart
@menu:  lda #<GophByte
        ldy #>GophByte
        jsr Set
        jmp GophStart
@picture:
        lda #<PicByte           ; (which sees whether it is one)
        ldy #>PicByte
        jmp Set
@file:  lda httpCode            ; (0: Gopher's)
        cmp #'3'
        bcs :+
        inc filing
:       lda #<Drop
        ldy #>Drop
        jsr Set
        jmp RdStart

Set:    sta take
        sty take + 1
Drop:   rts

BodyByte:
        jmp (take)

BodyEnd:
        lda picking
        bne Drop
        lda kind
        cmp #K_GOPHER
        beq :+
        jmp RdEnd
:       jmp GophEnd

; IsPath: Z set when the page's path begins with the text at FeedPath + X.
IsPath: ldy pathAt
@ch:    lda FeedPath,x
        beq @r
        cmp url,y
        bne @r
        inx
        iny
        bne @ch
@r:     rts
