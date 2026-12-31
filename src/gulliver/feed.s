; GUlliver: the news of idreamtin8bits.com, straight from its server over plain
; HTTP, without a gateway (docs/design/GULLIVER.md "Sources"):
;   http://bbs.idreamtin8bits.com/u64-feed.json
;     {"blogs":[{"title","date","slug","summary"}, ...]}, the latest posts
;   http://bbs.idreamtin8bits.com/u64-feed/SLUG.txt
;     a post's text, its lines cut at 38 letters, an empty line between paragraphs
; Both become HTML, a byte at a time, for the page's reader (read.s): FeedStart,
; FeedByte, FeedEnd; PostStart, PostByte (its end is RdEnd). Any JSON is taken, the
; four names are looked for in every "{ }"; what is no feed gives an empty page.
; tests/gulliver/webread.py `feed` is the same in Python. Own code (server's side:
; server/u64feed of the site, the same author).

        .import RdStart, RdByte, RdEnd
        .export FeedStart, FeedByte, FeedEnd, PostStart, PostByte, PlainByte, Out

KEY_MAX         = 7             ; "summary"
ROOM            = 8             ; the longest that one letter becomes: "&#x201C;"

.enum                                   ; the fields, as in Keys
        F_TITLE
        F_DATE
        F_SLUG
        F_SUMMARY
        F_COUNT
        F_KEY = F_COUNT                 ; the string is a name
        F_NONE                          ; it is nothing we want
.endenum

        .segment "ZEROPAGE" : zeropage

fp:     .res 2

        .segment "BSS"

inText:         .res 1          ; in a string
escape:         .res 1          ; after a "\"; 5-2: the digits of "\u" to come, and 1
valueNext:      .res 1          ; after a ":"
field:          .res 1          ; F_* the string goes to
known:          .res 1          ; F_* of the name before
char:           .res 1
at:             .res 1          ; (Out)
lens:           .res F_COUNT + 1
key:            .res KEY_MAX + 1
feedTitle:      .res 161
date:           .res 11
        .segment "LOW"          ; (page.s: not cleared)
slug:           .res 101
        .segment "BSS"
summary:        .res 241
newline:        .res 1          ; PostByte: the last was a line's end

        .segment "RODATA"

FieldLo:        .lobytes feedTitle, date, slug, summary, key
FieldHi:        .hibytes feedTitle, date, slug, summary, key
FieldMax:       .byte 160, 10, 100, 240, KEY_MAX
Keys:           .byte "title", 0, 0, 0
                .byte "date", 0, 0, 0, 0
                .byte "slug", 0, 0, 0, 0
                .byte "summary", 0
        .assert * - Keys = F_COUNT * (KEY_MAX + 1), error, "Keys: 8 each"

Head:           .byte "<title>IDreamtIn8Bits.com</title><h1>IDreamtIn8Bits.com</h1>", 0
Item:           .byte "<h2><a href=/u64-feed/", 0
ItemEnd:        .byte ".txt>", 0
TitleEnd:       .byte "</a></h2><p>", 0
DateEnd:        .byte ": ", 0
Para:           .byte "<p>", 0
Less:           .byte "&lt;", 0
AndSign:        .byte "&amp;", 0

        .segment "CODE"

FeedStart:
        jsr RdStart
        lda #0
        sta inText
        sta escape
        sta valueNext
        lda #F_NONE
        sta known
        jsr Empty
        lda #<Head
        ldy #>Head
; Out: the text at A/Y to the reader, as it stands.
Out:    sta fp
        sty fp + 1
        lda #0
        sta at
@ch:    ldy at
        lda (fp),y
        beq @end
        jsr RdByte
        inc at
        bne @ch
@end:   rts

FeedEnd = RdEnd

; Empty: nothing in the fields. Destroys A, X.
Empty:  lda #0
        ldx #F_COUNT - 1
@f:     sta lens,x
        dex
        bpl @f
        rts

; FeedByte: A = the feed's next byte. Destroys A, X, Y, fp, ptr.
FeedByte:
        bit inText
        bmi InString
        cmp #'"'
        beq @string
        cmp #':'
        beq @value
        cmp #'}'
        bne :+
        jmp Post
:       cmp #','
        beq @name
        cmp #'{'
        beq @object
        cmp #'['
        bne @r
        beq @name
@object:
        jsr Empty
@name:  lda #0
        sta valueNext
@r:     rts
@value: sta valueNext
        rts
@string:
        lda #$80
        sta inText
        ldx #F_KEY
        ldy valueNext
        beq @to
        ldx known
@to:    stx field
        cpx #F_NONE
        beq @r
        lda #0
        sta lens,x
        rts

InString:
        ldx escape
        bne Escaped
        cmp #'"'
        beq @end
        cmp #'\'
        beq :+
        jmp Store
:       inc escape
        rts
@end:   lda #0
        sta inText
        ldx field
        cpx #F_KEY
        bne @r
        ldy lens + F_KEY        ; a name: which?
        sta key,y
        ldx #0
        stx known
@key:   txa
        asl a
        asl a
        asl a
        tay
        ldx #0
@ch:    lda key,x
        cmp Keys,y
        bne @next
        iny
        inx
        cmp #0
        bne @ch
        rts
@next:  inc known
        ldx known
        cpx #F_COUNT
        bcc @key
        inx                     ; (F_NONE)
        stx known
@r:     rts
        .assert F_NONE = F_COUNT + 1, error, "InString: known"

; The byte after a "\": "u" and four digits is a letter's number.
Escaped:
        dex
        bne @digit
        stx escape
        cmp #'u'
        beq @u
        cmp #'n'
        beq @space
        cmp #'r'
        beq @space
        cmp #'t'
        bne Store
@space: lda #' '
        bne Store
@u:     lda #5
        sta escape
        lda #'&'
        jsr Room
        bcc @drop
        jsr Put
        lda #'#'
        jsr Put
        lda #'x'
        jmp Put
@drop:  lda #F_NONE
        sta field
        rts
@digit: stx escape
        jsr Put
        lda escape
        cmp #1
        bne @r
        dec escape
        lda #';'
        jmp Put
@r:     rts

; Store: the letter A into the field, "<" and "&" as HTML writes them.
Store:  cmp #' '
        bcc @r
        cmp #'<'
        beq @less
        cmp #'&'
        bne Put
        ldy #AndSign - Less
        bne @word
@less:  ldy #0
@word:  jsr Room
        bcc @r
@ch:    lda Less,y
        beq @r
        iny
        sty at
        jsr Put
        ldy at
        bne @ch
@r:     rts

; Room: C set when the longest a letter becomes fits. Keeps A, Y.
Room:   pha
        ldx field
        cpx #F_NONE
        bcs @no
        lda lens,x
        adc #ROOM               ; (C is clear)
        bcs @no
        cmp FieldMax,x
        bcs @no
        pla
        sec
        rts
@no:    pla
        clc
        rts

; Put: A into the field, when it has room. Destroys A, X, Y.
Put:    ldx field
        cpx #F_NONE
        bcs @r
        sta char
        lda FieldLo,x
        sta fp
        lda FieldHi,x
        sta fp + 1
        lda lens,x
        cmp FieldMax,x
        bcs @r
        tay
        lda char
        sta (fp),y
        inc lens,x
@r:     rts

; Post: a "}": a post with a title and a slug goes to the page.
Post:   lda #0
        sta valueNext
        lda lens + F_TITLE
        beq @r
        lda lens + F_SLUG
        beq @r
        lda #<Item
        ldy #>Item
        jsr Out
        ldx #F_SLUG
        jsr OutField
        lda #<ItemEnd
        ldy #>ItemEnd
        jsr Out
        ldx #F_TITLE
        jsr OutField
        lda #<TitleEnd
        ldy #>TitleEnd
        jsr Out
        lda lens + F_DATE
        beq :+
        ldx #F_DATE
        jsr OutField
        lda #<DateEnd
        ldy #>DateEnd
        jsr Out
:       ldx #F_SUMMARY
        jsr OutField
        jsr Empty
@r:     rts

OutField:
        lda FieldLo,x
        sta fp
        lda FieldHi,x
        sta fp + 1
        lda #0
        ldy lens,x
        sta (fp),y
        lda fp
        ldy fp + 1
        jmp Out

; PostStart, PostByte: a post's text: an empty line is a paragraph, a line's end
; a space, so that the lines fit the page's width and not the server's.
PostStart:
        lda #0
        sta newline
        jmp RdStart
PostByte:
        cmp #13
        beq @r
        ldx #0
        cmp #10
        beq @line
        stx newline
        jmp PlainByte
@line:  ldx newline
        inc newline
        cpx #1
        beq @para
        bcs @many
        jmp RdByte
@many:  dec newline
@r:     rts
@para:  lda #<Para
        ldy #>Para
        jmp Out

; PlainByte: A, a byte of a text, as HTML writes it.
PlainByte:
        ldy #>Less
        cmp #'<'
        beq @less
        ldy #>AndSign
        cmp #'&'
        beq @and
        jmp RdByte
@less:  lda #<Less
        jmp Out
@and:   lda #<AndSign
        jmp Out
