; GUru: the page with the address books: the one in use, the others to change over to, a new one
; (src/inc/books.inc does it, for GUlliver too). A part (far.s): it has no variables of its own.
; Own code.

        .include "geos.inc"
        .include "engine.inc"
        .include "guru.inc"

        .import FileEngine, PetByte, Page, Print, Note, state, first, drop, fAskFor, fList, inGroup, sel
        .export BookInit, Books, BookKey, BookPress, BookTyped

WHITE           = $05           ; PETSCII
GREY            = $9B
YELLOW          = $9E
FIRST_ROW       = 7             ; the first of the others

        .segment "BOOKS"

BOOKS_BUF       = $6000
        .include "books.inc"
        .include "boards.inc"

BookInit        = BookFirst

; Books: the page.
Books:  jsr Page
        lda #0
        sta first
        sta drop
        jsr BooksRead
        bcc :+
        jmp @no
:       lda #S_BOOKS
        sta state
        Tell TBooks
        LoadA bookNow
        jsr Print
        Tell TOthers
        lda #0
@one:   cmp bookN
        bcs @end
        pha
        lda #YELLOW
        jsr PetByte
        lda #' '
        jsr PetByte
        pla
        pha
        clc
        adc #'1'
        jsr PetByte
        Tell TGap
        pla
        pha
        jsr BookAt
        jsr Print
        lda #CR
        jsr PetByte
        pla
        clc
        adc #1
        bne @one                ; (always)
@end:   Tell TKeys
        rts
@no:    jsr fList
        LoadA TNot
        jmp Note
        .assert FIRST_ROW = 7, error, "books.s: Page, TBooks and TOthers are seven rows"

; BookKey: the key A there.
BookKey:
        ldx drop
        beq :+
        bpl Sure
:       cmp #'1'
        bcc Letter
        cmp #'9'
        bcs Letter
        sbc #'1' - 1            ; (C is clear)
; Take: book A of the others; after D it is the one to go: surely?
Take:   bit drop
        bmi Ask
        pha
        jsr BooksRead           ; (its text may be gone)
        pla
        bcs Fail
        cmp bookN
        bcc :+
        jmp Books
:       jsr BookTake
Taken:  bcs Fail
        lda #0                  ; its list from the beginning
        sta inGroup
        sta sel
        jmp fList
Fail:   jsr Books
        LoadA TNot
        jmp Note
; Ask: book A removed? Sure: the key A is the answer.
Ask:    pha
        jsr Page
        jsr BooksRead
        pla
        bcs Fail
        cmp bookN
        bcs Same
        sta drop
        inc drop                ; (1-8)
        pha
        Tell TDrop
        pla
        jsr BookAt
        jsr Print
        Tell TSure
        rts
Sure:   ora #$20
        cmp #'y'
        bne Same
        jsr BooksRead
        bcs Fail
        ldx drop
        dex
        txa
        cmp bookN
        bcs Same
        jsr BookDrop
        bcs Fail
Same:   jmp Books
; Letter: a key that is not a digit.
Letter:
        bit drop                ; (after D: then none)
        bmi @books
        ora #$20
        cmp #'d'
        beq @drop
        ldx #A_BOOK
        cmp #'n'
        beq @ask
        inx
        cmp #'s'
        beq @ask
        jmp fList
@ask:   txa
        jmp fAskFor
@books: jmp Books
@drop:  jsr Books
        lda bookN
        beq @r
        lda #$80
        sta drop
        LoadA TWhich
        jmp Note
@r:     rts

; BookPress: a click there.
BookPress:
        lda drop
        beq :+
        bpl @no                 ; (sure? a click is no yes)
:       lda mouseYPos
        lsr
        lsr
        lsr
        sec
        sbc #FIRST_ROW
        bcc @r
        cmp #BOOKS_MAX
        bcs @r
        jmp Take
@no:    jmp Books
@r:     rts

; BookTyped: the name for a new one was typed (A/Y); X = A_BOOK: empty, A_BOOKS: with our boards.
BookTyped:
        pha
        txa
        sec
        sbc #A_BOOK
        tax
        pla
        pha
        txa
        pha
        tya
        pha
        jsr BooksRead
        pla
        tay
        pla
        tax
        pla
        bcc :+
        jmp Fail
:
        stx bkInfo + 15         ; (BookName leaves it)
        jsr BookName
        bcc :+
        jmp Books               ; (nothing typed)
:       lda bkInfo + 15
        jsr BookMake
        jmp Taken

TBooks:         .byte WHITE, " Address books", CR, CR, GREY, " In use:  ", WHITE, 0
TOthers:        .byte CR, CR, 0
TGap:           .byte "  ", GREY, 0
TKeys:          .byte CR, YELLOW, " A digit", GREY, " or a click: use that one", CR
                .byte YELLOW, " N", GREY, "  a new one, empty", CR
                .byte YELLOW, " S", GREY, "  a new one with our boards", CR
                .byte YELLOW, " D", GREY, "  remove one", CR
                .byte CR, " GUlliver uses the same book.", CR
                .byte " Any other key: back to the boards", 0
TWhich:         .byte "Remove which one? Its digit, or a click", 0
TDrop:          .byte WHITE, " Remove this address book?", CR, CR, YELLOW, " ", 0
TSure:          .byte CR, CR, GREY, " Y: yes. Any other key: no", 0
TNot:           .byte "Not done: the name is in use, or an error.", 0
