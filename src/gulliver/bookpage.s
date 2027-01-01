; GUlliver: the page "gulliver:books" with the address books, and what its links do: another one,
; a new one (src/inc/books.inc does it, for GUru too; docs/design/GULLIVER.md "Address books").
; This code runs in the borrowed background screen (marks.s Overlay), books.inc's buffer below it.
; Own code.

        .include "geos.inc"
        .include "engine.inc"
        .include "web.inc"

        .import FileEngine, HtmlOn, BooksPage, BooksFoot, RdByte, Send, base, textBuf, typed, entry, favAsk
        .import text : absolute, FromBank, __BOARDS_SIZE__
        .importzp tx
        .export BookPart

        .segment "BOARDS"
        .scope Table               ; (gulliver.s Parts takes it to the REU at the start)
        .include "boards.inc"
        .endscope

        .segment "BOOK"

BookPart:
        jmp Part

BOOKS_BUF       = $6000
Standard        = BOOKS_BUF + $BA0      ; (the text made of it: from $300 on; tests/gulliver/read.py: it ends before)
        .assert __BOARDS_SIZE__ <= $460, lderror, "bookpage.s: Standard"
        .assert text = BOOKS_BUF, lderror, "bookpage.s: BOOKS_BUF"
        .include "books.inc"

Part:   lda entry
        cmp #BOOK_PAGE
        beq Shown
        bcc :+
        jmp Changed
:
        jsr Boards              ; BOOK_FIRST
        jmp BookFirst

; Shown (BOOK_PAGE): that page, when base names it, to RdByte.
Shown:  lda base + 1            ; ("gulliver:"; another's: "http")
        cmp #'u'
        bne @r
        lda base + 9
        cmp #'b'
        bne @r
        jsr BooksRead
        LoadW tx, BooksPage
        jsr HtmlOn
        BkText bookNow
        jsr Send
        BkText TOthers
        jsr Send
        lda #0
@one:   sta at
        cmp bookN
        bcs @end
        BkText TItem
        jsr Send
        lda at
        ora #'0'
        jsr RdByte
        BkText TItem2
        jsr Send
        lda at
        jsr BookAt
        jsr Send
        BkText TItem3
        jsr Send
        lda at
        ora #'0'
        jsr RdByte
        BkText TItem4
        jsr Send
        lda at
        clc
        adc #1
        bne @one                ; (always)
@end:   LoadW tx, BooksFoot
        jmp HtmlOn
@r:     rts
at:     .res 1, 0
kind:   .res 1, 0

; Changed (BOOK_DO): the link "gulliver:do/03x" in textBuf: book 3 in use; "03w": it is removed; "00y", "00z": a new one with the
; name in `typed`, empty or with our boards. A/Y = a message; favAsk: the list is shown next.
Changed:
        lda #$80
        sta favAsk
        jsr Boards
        jsr BooksRead
        bcs @no
        lda textBuf + 14
        sec
        sbc #'y'
        sta kind
        bcs @new
        lda textBuf + 13
        and #$0F
        cmp bookN
        bcs @no
        ldx kind
        inx
        bmi @drop
        jsr BookTake
        jmp @done
@new:   BkText typed
        jsr BookName
        bcs @no
        lda kind
        jsr BookMake
@done:  bcs @no
        BkText TTaken
        rts
@drop:  jsr BookDrop            ; "03w"
        lda #0                  ; (the same page again)
        sta favAsk
        bcs @no
        BkText TGone
        rts
@no:    BkText TNot
        rts

; Boards: the standard book's boards out of the REU.
Boards: LoadW r0, Standard
        LoadW r1, BOARDS_AT
        LoadW r2, __BOARDS_SIZE__
        jmp FromBank

TOthers:
        .byte "</b><ul>", 0
TItem:  .byte "<li><a href=gulliver:do/0", 0
TItem2: .byte "x>", 0
TItem3: .byte "</a> - <a href=gulliver:do/0", 0
TItem4: .byte "w>remove</a>", 0
TTaken: .byte "This address book is in use now.", 0
TGone:  .byte "The address book is removed.", 0
TNot:   .byte "Not done: the name is in use, or an error.", 0
