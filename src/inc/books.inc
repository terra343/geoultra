; The address books of GUlliver and GUru (docs/design/GULLIVER.md "Address books"; the user's
; wish, 2026-12-31). The one in use is data/shared/ADDRESS.INI, so that all that reads it need
; not know of the others: those lie in data/shared/books/, NAME.INI each, and changing over
; moves two files. Its name is in data/shared/BOOK.TXT. At the first start there is none: the
; standard book is made, with the boards of `Standard` in two groups.
;
; The includer has engine.inc, FileEngine, `Standard` (boards.inc) and BOOKS_BUF, $B00 bytes on
; a page's edge that nobody uses meanwhile; what is in it is good until something else is called. All destroy A, X, Y,
; r0-r15. Own code.

BOOKS_MAX       = 8             ; shown, but for the one in use
BOOK_LEN        = 16            ; a name's letters
bkInfo          = BOOKS_BUF             ; FE_STAT's, FE_READDIR's
bkEntry         = BOOKS_BUF + $10       ; a long name
bkFolder        = BOOKS_BUF + $50       ; "/USB0/GEOULTRA/data/shared/"
bookNow         = BOOKS_BUF + $90       ; the name of the one in use
bookNew         = BOOKS_BUF + $A8       ; of the one to come
bookN           = BOOKS_BUF + $C0       ; the others
bkHandle        = BOOKS_BUF + $C1
bkFail          = BOOKS_BUF + $C2
bkPath          = BOOKS_BUF + $100      ; two paths
BK_TWO          = $80
bookNames       = BOOKS_BUF + $200      ; BOOK_LEN + 1 each
bkText          = BOOKS_BUF + $300      ; a new book's text

BkShared:       .byte "shared", 0
BkCurrent:      .byte "ADDRESS.INI", 0
BkTemp:         .byte "ADDRESS.TMP", 0
BkNameFile:     .byte "BOOK.TXT", 0
BkBooks:        .byte "books", 0
BkSlash:        .byte "books/", 0
BkIni:          .byte ".INI", 0
BkMine:         .byte "My book", 0              ; (one from before there were names)
BkStd:          .byte "Standard", 0
BkHead:         .byte "[addresses]", 13, 10, "format=1", 13, 10, 0
BkLine:         .byte "link=telnet://", 0
BkBar:          .byte " | ", 0
BkEnd:          .byte 13, 10, 0

.macro BkText at
        lda #<(at)
        ldy #>(at)
.endmacro

; BookFirst: the first start: no address book: the standard one.
BookFirst:
        jsr BookStart
        bcs @r
        BkText BkCurrent
        jsr BkIsFile
        beq @r
        BkText BkTemp           ; (a save cut short: inifile.inc takes it)
        jsr BkIsFile
        beq @r
        cpx #FILE_NOT_FOUND
        bne @r
        ldx #0                  ; (a change cut short: the one put away last taken back)
        jsr BkInFolder
        BkText bookNow
        jsr BkBook
        jsr BkToCurrent
        bcc @r
        ldx #$FF
@name:  inx
        lda BkStd,x
        sta bookNew,x
        bne @name
        jsr BkNewPath           ; (one of that name is there already: that one)
        jsr BkToCurrent
        bcc @is
        lda #1
        jsr BkWrite
        bcs @r
@is:    jmp BkNamed
@r:     rts

; BooksRead: bookNow, bookN and bookNames. C set: there is no folder.
BooksRead:
        jsr BookStart
        bcs @r
        ldx #0
        jsr BkInFolder
        BkText BkBooks
        jsr BkAdd
        jsr BkOne
        lda #FE_OPENDIR
        jsr FileEngine
        sta bkHandle
        txa
        bne @none               ; (no folder yet: no others)
@next:  LoadW r1, bkInfo
        LoadW r2, bkEntry
        lda #0
        sta r3L
        sta r3H
        ldy bkHandle
        lda #FE_READDIR
        jsr FileEngine
        txa
        bne @end
        jsr BkKeep
        lda bookN
        cmp #BOOKS_MAX
        bcc @next
@end:   ldy bkHandle
        lda #FE_CLOSE
        jsr FileEngine
@none:  clc
@r:     rts

; BkKeep: bkEntry, when it is a book, without ".INI" into bookNames.
BkKeep: ldy #$FF
@len:   iny
        lda bkEntry,y
        bne @len
        cpy #BOOK_LEN + 5
        bcs @r
        ldx #4
@ini:   dex
        bmi @is
        dey
        bmi @r
        lda bkEntry,y
        cmp BkIni,x
        beq @ini
        and #$DF                ; (small letters)
        cmp BkIni,x
        beq @ini
@r:     rts
@is:    tya                     ; (".INI" alone: none)
        beq @r
        lda #0
        sta bkEntry,y
        lda bookN
        jsr BookAt
        inc bookN
        ldy #$FF
@copy:  iny
        lda bkEntry,y
        sta (r6),y
        bne @copy
        rts

; BookAt: r6, A/Y = the name of book A of the others.
BookAt: sta r6L
        asl
        asl
        asl
        asl
        clc
        adc r6L                 ; * 17: below 256
        sta r6L
        lda #>bookNames
        sta r6H
        tay
        lda r6L
        rts
        .assert <bookNames = 0 && BOOKS_MAX * (BOOK_LEN + 1) < 256, error, "books.inc: BookAt"

; BookName: the name typed at A/Y as a file can have it, into bookNew. C set: nothing typed.
BookName:
        sta r6L
        sty r6H
        ldy #0
        ldx #0
@ch:    lda (r6),y
        cmp #' '                ; (its 0; a line's end in a file made by hand)
        bcc @end
        iny
        cmp #' '
        beq @blank
        cmp #'-'
        beq @put
        cmp #'0'
        bcc @dash
        cmp #'9' + 1
        bcc @put
        cmp #'A'
        bcc @dash
        cmp #'Z' + 1
        bcc @put
        cmp #'a'
        bcc @dash
        cmp #'z' + 1
        bcc @put
@dash:  lda #'-'
        bne @put
@blank: cpx #0                  ; (none at the beginning)
        beq @ch
@put:   sta bookNew,x
        inx
        cpx #BOOK_LEN
        bcc @ch
@end:   dex                     ; (nor at the end)
        bmi @no
        lda bookNew,x
        cmp #' '
        beq @end
        lda #0
        sta bookNew + 1,x
        clc
        rts
@no:    sec
        rts

; BookTake (after BooksRead): book A of the others is the one in use. C set: not done, all as before.
BookTake:
        jsr BkPick
        jsr BkAway
        bcs BkR
        jsr BkNewPath           ; books/NEW.INI to ADDRESS.INI
        jsr BkToCurrent
        bcs BkBack
; BkNamed: the one in use is called bookNew now.
BkNamed:
        BkText BkNameFile
        jsr BkOpen
        bcs @done               ; (then its name is lost, no more)
        LoadW r1, bookNew
        ldx #$FF
@len:   inx
        lda bookNew,x
        bne @len
        stx r2L
        sta r2H
        jsr BkOut
@done:  clc
BkR:    rts

; BkPick: bookNew = the name of book A of the others.
BkPick: jsr BookAt
        ldy #$FF
@copy:  iny
        lda (r6),y
        sta bookNew,y
        bne @copy
        rts

; BookDrop (after BooksRead): book A of the others is removed, its file with it. C set: not done.
BookDrop:
        jsr BkPick
        jsr BkNewPath
        jsr BkOne
        lda #FE_DELETE
        jsr FileEngine
        cpx #1                  ; (C set: an error)
        rts

; BookMake (after BooksRead): a new book bookNew, in use at once: A = 0: empty, 1: with the standard
; boards. C set: not done, all as before: there is one of that name, or an error.
BookMake:
        pha
        jsr BkAway
        pla
        bcs BkR
        pha
        jsr BkNewPath
        jsr BkStat
        cpx #FILE_NOT_FOUND
        bne @no
        pla
        jsr BkWrite
        bcc BkNamed
        bcs BkBack              ; (always)
@no:    pla
; BkBack: the one that was in use put back. C set.
BkBack: ldx #0
        jsr BkInFolder
        BkText BkCurrent
        jsr BkAdd
        jsr BkOne
        lda #FE_DELETE          ; (half a one)
        jsr FileEngine
        ldx #0
        jsr BkInFolder
        BkText bookNow
        jsr BkBook
        jsr BkToCurrent
        sec
        rts

; BkAway: the one in use into the folder of the others. C set: not done.
BkAway: ldx #0
        jsr BkInFolder
        BkText BkBooks
        jsr BkAdd
        jsr BkOne
        lda #0
        sta r2L
        lda #FE_MKDIR           ; (it may be there)
        jsr FileEngine
        ldx #0
        jsr BkInFolder
        BkText BkCurrent
        jsr BkAdd
        ldx #BK_TWO
        jsr BkInFolder
        BkText bookNow
        jsr BkBook
BkMove: LoadW r0, bkPath
        LoadW r1, bkPath + BK_TWO
        lda #0
        sta r2L
        lda #FE_MOVE
        jsr FileEngine
        cpx #1                  ; (C set: an error)
        rts

; BkToCurrent: the file of path 1 to ADDRESS.INI. C set: not done.
BkToCurrent:
        ldx #BK_TWO
        jsr BkInFolder
        BkText BkCurrent
        jsr BkAdd
        jmp BkMove

; BkNewPath: path 1 = books/NEW.INI.
BkNewPath:
        ldx #0
        jsr BkInFolder
        BkText bookNew
; BkBook: "books/", the name A/Y and ".INI" behind path X.
BkBook: pha
        tya
        pha
        BkText BkSlash
        jsr BkAdd
        pla
        tay
        pla
        jsr BkAdd
        BkText BkIni
        jmp BkAdd

; BkInFolder: path X (0, BK_TWO) = the shared folder; BkAdd: the text A/Y behind it. X = its end.
BkInFolder:
        BkText bkFolder
BkAdd:  sta r6L
        sty r6H
        ldy #0
@copy:  lda (r6),y
        sta bkPath,x
        beq @r
        inx
        iny
        bne @copy
@r:     rts

; BkIsFile: Z set: there is a file A/Y in the shared folder. X = FE_STAT's error.
BkIsFile:
        jsr BkIn
BkStat: jsr BkOne
        LoadW r1, bkInfo
        lda #0
        sta r2L
        sta r2H
        lda #FE_STAT
        jsr FileEngine
        cpx #0
        rts
; BkIn: path 1 = the file A/Y there.
BkIn:   pha
        tya
        pha
        ldx #0
        jsr BkInFolder
        pla
        tay
        pla
        jmp BkAdd
BkOne:  LoadW r0, bkPath
        rts

; BookStart: bkFolder, bookNow; bookN = 0. C set: there is no folder.
BookStart:
        LoadW r0, BkShared
        LoadW r1, bkFolder
        ldy #0
        sty bookN
        lda #FE_FOLDER
        jsr FileEngine
        cpx #1
        bcs @r
        ldx #$FF
@mine:  inx
        lda BkMine,x
        sta bookNow,x
        bne @mine
        BkText BkNameFile
        jsr BkIn
        jsr BkOne
        lda #FO_READ
        sta r2L
        lda #FE_OPEN
        jsr FileEngine
        sta bkHandle
        txa
        bne @ok
        LoadW r1, bkEntry
        LoadW r2, BOOK_LEN
        ldy bkHandle
        lda #FE_READ
        jsr FileEngine
        ldx r2L
        lda #0
        sta bkEntry,x
        ldy bkHandle
        lda #FE_CLOSE
        jsr FileEngine
        BkText bkEntry          ; (written by hand it may be anything)
        jsr BookName
        bcs @ok
        ldx #BOOK_LEN
@copy:  lda bookNew,x
        sta bookNow,x
        dex
        bpl @copy
@ok:    clc
@r:     rts

; BkOpen: the file A/Y in the shared folder to be written. C set: not done. BkOut: r1, r2 into it, and closed.
BkOpen: jsr BkIn
        jsr BkOne
        lda #FO_WRITE
        sta r2L
        lda #FE_OPEN
        jsr FileEngine
        sta bkHandle
        cpx #1
        rts
BkOut:  ldy bkHandle
        lda #FE_WRITE
        jsr FileEngine
        stx bkFail
        ldy bkHandle
        lda #FE_CLOSE
        jsr FileEngine
        txa
        ora bkFail
        cmp #1
        rts

; BkWrite: ADDRESS.INI: A = 0: an empty book, 1: the standard one. C set: not done.
BkWrite:
        pha
        LoadW r7, bkText
        BkText BkHead
        jsr BkPut
        pla
        beq @done
        LoadW r8, Standard
@line:  ldy #0
        lda (r8),y
        beq @done
        cmp #'|'
        bne @board
        lda r8L                 ; a group: r5 = its name
        clc
        adc #1
        sta r5L
        lda r8H
        adc #0
        sta r5H
        bne @next               ; (always)
@board: BkText BkLine
        jsr BkPut
        lda r8L
        ldy r8H
        jsr BkPut
        BkText BkBar
        jsr BkPut
        lda r5L
        ldy r5H
        jsr BkPut
        BkText BkEnd
        jsr BkPut
@next:  ldy #0                  ; behind its 0
@skip:  lda (r8),y
        inc r8L
        bne :+
        inc r8H
:       cmp #0
        bne @skip
        beq @line               ; (always)
@done:  lda r7L                 ; (from a page's edge on)
        sta bkInfo
        lda r7H
        sec
        sbc #>bkText
        sta bkInfo + 1
        BkText BkCurrent
        jsr BkOpen
        bcs @r
        LoadW r1, bkText
        lda bkInfo
        sta r2L
        lda bkInfo + 1
        sta r2H
        jmp BkOut
@r:     rts
        .assert <bkText = 0, error, "books.inc: bkText"
; BkPut: the text A/Y to r7, which goes on.
BkPut:  sta r6L
        sty r6H
        ldy #0
@copy:  lda (r6),y
        beq @end
        sta (r7),y
        iny
        bne @copy
@end:   tya
        clc
        adc r7L
        sta r7L
        bcc :+
        inc r7H
:       rts

