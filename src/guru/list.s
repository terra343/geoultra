; GUru: its own pages: the list of boards, nine rows at a time, with one marked, a group of the
; address book as a folder; what is asked; a board's entry (docs/design/GURU.md "The boards"). They go through the board's screen (pet.s), as all
; of our texts. A part (far.s): it has no variables of its own.
; Own code.

        .include "geos.inc"
        .include "guru.inc"

        .import PetByte, curX, Page, Print, PutLetter, Call, Quit, Note, BellOut
        .import state, first, known, from
        .import BoardsLoad, BoardRead, AddressRead, EntryRead, EntryWrite, EntryNew, EntryGone, EntrySwap, KindSet, Entry, Scheme
        .import boardN, host, name, kind
        .export List, ListKey, ListPress, ListDo, EditKey, Ask, AskKey, SureKey
        .import fBooks, fBookTyped
        .export AskFor, inGroup, sel, clicked, typed

FIRST_ROW       = 5             ; the first board's
PAGE            = 9             ; boards: a digit each
ROW_LEN         = 38            ; the marked row's
fields          = FIELDS        ; boards.s
NAME            = $64
ADDRESS         = 9             ; (behind "telnet://")
GROUP           = $D0
REST            = $E0

PET_HOME            = $13           ; PETSCII
DOWN            = $11
REV             = $12
REV_OFF         = $92
WHITE           = $05
GREY            = $9B
YELLOW          = $9E
BACK            = $FF           ; `view`: the row that leaves the folder; below it, from $80 on, a folder
FOLDERS_MAX     = 16            ; (more groups: their boards stand in the list itself)
counts          = FOLDERS + FOLDERS_MAX * (GROUP_MAX + 1)       ; how many boards each has
VIEW_MAX        = 45 + FOLDERS_MAX

        .segment "BSS"

sel:            .res 1          ; the marked row of `view`
view:           .res VIEW_MAX   ; what the rows are: a board's number, a folder, BACK
viewN:          .res 1
folderN:        .res 1
inGroup:        .res GROUP_MAX + 1      ; the folder that is open; empty: none
board:          .res 1          ; (View's)
wanted:         .res 1          ; Follow's
clicked:        .res 1          ; the one under the pointer
before:         .res 1
row:            .res 1
at:             .res 1
asking:         .res 1
typedMax:       .res 1
typedN:         .res 1
typed:          .res TYPED_MAX + 1

        .segment "LIST"

; List: the page with the boards.
List:   lda #S_LIST
        sta state
        lda #0
        sta first
        jsr Page
        jsr BoardsLoad
        jsr View
        lda sel
        cmp viewN
        bcc ListPage
        ldx viewN
        dex
        stx sel
ListPage:
        jsr Page
        lda inGroup
        bne :+
        Tell TList
        jmp :++
:       lda #WHITE              ; (two rows as well)
        jsr PetByte
        lda #' '
        jsr PetByte
        LoadA inGroup
        jsr Print
        Tell TUnder
:       jsr First               ; at = the page's first board
@row:   jsr Row
        inc at
        inc row
        lda row
        cmp #FIRST_ROW + PAGE
        bcc @row
        lda #CR
        jsr PetByte
        lda viewN               ; more than a page: which, right under the list (at the page's end
        cmp #PAGE + 1           ; nobody saw it: the user, 2027-01-01); a click there: the next
        bcc :+
        Tell TMore
        lda sel
        jsr Digit
        Tell TOf
        ldx viewN
        dex
        txa
        jsr Digit
        Tell TTurn
:       Tell TKeys
        lda from
        beq :+
        Tell TBackK
        jmp :++
:       Tell TQuitK
:       Tell TKeys2
        rts
Digit:  ldx #'0'                ; board A's page
@page:  inx
        sec
        sbc #PAGE
        bcs @page
        txa
        jmp PetByte

; First: at = the first board of the page that `sel` is on, row = its row.
First:  lda #0
@page:  sta at
        clc
        adc #PAGE
        cmp sel
        bcc @page
        beq @page
        lda #FIRST_ROW
        sta row
        rts

; Row: board `at` in row `row`; none: an empty row.
Row:    lda #PET_HOME
        jsr PetByte
        ldx row
@down:  txa
        pha
        lda #DOWN
        jsr PetByte
        pla
        tax
        dex
        bne @down
        ldx at
        cpx viewN
        bcs @fill
        cpx sel
        bne :+
        lda #REV
        jsr PetByte
:       lda #YELLOW
        jsr PetByte
        lda #' '
        jsr PetByte
        lda row
        clc
        adc #'1' - FIRST_ROW
        jsr PetByte
        Tell TGap
        ldx at
        lda view,x
        bmi @folder
        tax
        jsr BoardRead
        LoadA name
        ldx name
        bne :+
        LoadA host
:       jsr PrintRow
        jmp @fill
@folder:
        cmp #BACK
        bne :+
        LoadA TUp
        jsr PrintRow
        jmp @fill
:       and #$7F
        pha
        jsr FolderAt
        jsr PrintRow
        Tell TCount
        pla
        tax
        lda counts,x
        jsr Number
        lda #')'
        jsr PetByte
@fill:  lda curX                ; (the mark to the row's end)
        cmp #ROW_LEN
        bcs @off
        lda #' '
        jsr PetByte
        jmp @fill
@off:   lda #REV_OFF
        jmp PetByte

; Number: A, to 99.
Number: ldx #'0' - 1
        sec
@ten:   inx
        sbc #10
        bcs @ten
        adc #'0' + 10
        pha
        txa
        cmp #'0'
        beq :+
        jsr PetByte
:       pla
        jmp PetByte

; View: the rows of the list for `inGroup`: in a folder the way back and its boards, else ours, the boards
; without a group, and a folder for each group. After BoardsLoad.
View:   lda #0
        sta viewN
        sta folderN
        ldx inGroup             ; (the first row: ours is board 0)
        beq :+
        lda #BACK
:       jsr @put
        lda #1
        sta board
@one:   ldx board
        cpx boardN
        bcs @done
        jsr EntryRead
        lda inGroup
        beq @top
        LoadA inGroup
        jsr Same
        bne @next
@plain: lda board
        jsr @put
        jmp @next
@top:   lda fields + GROUP
        beq @plain
        lda #0                  ; its folder: there already?
@folder:
        cmp folderN
        bcs @new
        pha
        jsr FolderAt
        jsr Same
        beq @count
        pla
        clc
        adc #1
        bne @folder             ; (always)
@count: pla
        tax
        inc counts,x
        bne @next               ; (always)
@new:   cmp #FOLDERS_MAX
        bcs @plain
        pha
        jsr FolderAt
        ldy #$FF
@name:  iny
        lda fields + GROUP,y
        sta (r14),y
        bne @name
        pla
        tax
        lda #1
        sta counts,x
        inc folderN
@next:  inc board
        bne @one                ; (always)
@done:  lda inGroup
        beq @folders
        lda viewN               ; its last board is gone: so is the folder
        cmp #2
        bcs @r
        lda #0
        sta inGroup
        jmp View
@folders:
        ldx #0
@f:     cpx folderN
        bcs @r
        txa
        ora #$80
        jsr @put
        inx
        bne @f                  ; (always)
@put:   ldy viewN               ; keeps X
        sta view,y
        inc viewN
@r:     rts
        .assert GROUP_MAX = 16, error, "list.s: FolderAt"

; FolderAt: r14, A/Y = the name of folder A.
FolderAt:
        sta r14L
        lda #0
        sta r14H
        lda r14L
        ldy #4                  ; * 17
@x2:    asl
        rol r14H
        dey
        bne @x2
        adc r14L
        sta r14L
        lda r14H
        adc #>FOLDERS
        sta r14H
        tay
        lda r14L
        rts
        .assert <FOLDERS = 0, error, "list.s: FolderAt"

; Same: Z set: the text A/Y is the entry's group, small letters as capitals. r14 = it.
Same:   sta r14L
        sty r14H
        ldy #0
@ch:    lda (r14),y
        jsr Small
        sta r15L
        lda fields + GROUP,y
        jsr Small
        cmp r15L
        bne @r
        iny
        cmp #0
        bne @ch
@r:     rts
Small:  cmp #'A'
        bcc :+
        cmp #'Z' + 1
        bcs :+
        ora #$20
:       rts

; Cur: X = the marked row's board; N set: a folder, or the way back. Z set: our own.
Cur:    ldx sel
        lda view,x
        tax
        rts

; Follow: the list again after a change, its mark on what `wanted` is; its folder is open.
Follow: jsr View
        ldx viewN
@look:  dex
        beq @is
        lda view,x
        cmp wanted
        bne @look
@is:    stx sel
        rts

; Into: the folder A = $80 + its number, or BACK, is opened.
Into:   cmp #BACK
        beq Out
        and #$7F
        jsr FolderAt
        ldy #$FF
@copy:  iny
        lda (r14),y
        sta inGroup,y
        bne @copy
        lda #1                  ; (its first board)
        sta sel
        jmp List
; Out: back to all, the mark on the folder.
Out:    LoadA inGroup
        ldx #0
@keep:  lda inGroup,x
        sta typed,x
        inx
        cpx #GROUP_MAX + 1
        bcc @keep
        lda #0
        sta inGroup
        jsr View
        ldx #0
@one:   cpx folderN
        bcs @none
        txa
        pha
        jsr FolderAt
        ldy #$FF
@same:  iny
        lda (r14),y
        cmp typed,y
        bne @next
        cmp #0
        bne @same
        pla
        ora #$80
        sta wanted
        jsr Follow
        jmp List
@next:  pla
        tax
        inx
        bne @one                ; (always)
@none:  lda #0
        sta sel
        jmp List

; PrintRow: the text A/Y, not past the row's end.
PrintRow:
        sta r15L
        sty r15H
@ch:    lda curX
        cmp #ROW_LEN
        bcs @r
        ldy #0
        lda (r15),y
        beq @r
        jsr PutLetter
        inc r15L
        bne @ch
        inc r15H
        bne @ch
@r:     rts

; Mark: board A is the marked one, on the screen too.
Mark:   ldx sel
        stx before
        sta sel
        jsr First
        lda before              ; the same page?
        sec
        sbc at
        bcc @other
        cmp #PAGE
        bcs @other
        lda before
        jsr @one
        lda sel
@one:   pha
        jsr First
        pla
        sta before
        sec
        sbc at
        clc
        adc row
        sta row
        lda before
        sta at
        jmp Row
@other: jmp ListPage

; ListKey: the key A on that page.
ListKey:
        cmp #KEY_WHEEL_UP
        beq @up
        cmp #KEY_WHEEL_DOWN
        beq @down
        cmp #KEY_UP
        beq @up
        cmp #KEY_DOWN
        beq @down
        cmp #KEY_LEFT
        beq @left
        cmp #KEY_RIGHT
        beq @right
        ldx #DO_CALL
        cmp #13
        beq @do
        cmp #KEY_DELETE
        bne :+
        lda inGroup             ; (out of a folder)
        beq @r
        jmp Out
:
        ldx #DO_UP
        cmp #'+'
        beq @do
        ldx #DO_DOWN
        cmp #'-'
        beq @do
        cmp #'1'
        bcc @r
        cmp #'9' + 1
        bcc @digit
        ora #$20                ; (capitals too)
        ldy #LETTERS - 1
@l:     cmp Letters,y
        beq @letter
        dey
        bpl @l
@r:     rts
@letter:
        cmp #'q'
        bne :+
        jmp Quit
:       ldx LetterDo,y
@do:    txa
        jmp ListDo
@digit: pha
        jsr First
        pla
        sec
        sbc #'1'
        clc
        adc at
        cmp viewN
        bcs @r
        sta sel
        lda #DO_CALL
        beq ListDo              ; (always)
@up:    lda sel
        beq @r
        sec
        sbc #1
        jmp Mark
@down:  ldx sel
        inx
        cpx viewN
        bcs @r
        txa
        jmp Mark
@left:  lda sel
        sbc #PAGE               ; (C is set)
        bcc @r
        jmp Mark
@right: lda sel                 ; (to the last one, when that page is shorter)
        clc
        adc #PAGE
        cmp viewN
        bcc @mark
        jsr First
        lda at
        adc #PAGE - 1           ; (C is set)
        cmp viewN
        bcs @r
        ldx viewN
        dex
        txa
@mark:  jmp Mark
Letters:        .byte "cendbq"
LETTERS         = * - Letters
LetterDo:       .byte DO_ASK, DO_EDIT, DO_NEW, DO_REMOVE, DO_BOOKS

; ListDo: DO_CALL to DO_BOOKS, with the marked row: a folder can only be opened.
ListDo: cmp #DO_NEW
        bcs @do
        pha
        jsr Cur
        bmi @folder
        pla
@do:    tax
        lda DoHi,x
        pha
        lda DoLo,x
        pha
        rts
@folder:
        pla
        bne @not
        txa
        jmp Into
@not:   LoadA TFolder
        jmp Note
.define Dos Go - 1, Edit - 1, Remove - 1, Up - 1, Down - 1, New - 1, Ask - 1, Books - 1
DoLo:   .lobytes Dos
DoHi:   .hibytes Dos
        .assert DO_BOOKS = 7 && DO_CALL = 0, error, "list.s: Dos"

Books:  jmp fBooks

Go:     jsr Cur
        jsr BoardRead
        bcs GoR
        lda #1
        sta known
        jmp Call
GoR:    rts

New:    lda #A_NEW
        bne AskFor              ; (always)
; Ask: an address to be typed, to be called. AskFor: A = A_*.
Ask:    lda #A_CALL
AskFor: sta asking
        lda #0
        sta first
        jsr Page
        ldx asking
        lda AskLo,x
        ldy AskHi,x
        jsr Print
        ldx asking
        lda Most,x
        sta typedMax
        lda #0
        sta typedN
        ldy From,x              ; what it is now
        beq @ask
        ldx #0
@was:   lda fields,y
        beq @got
        sta typed,x
        iny
        inx
        cpx typedMax
        bcc @was
        ldx #0                  ; (too long for here: typed anew)
@got:   stx typedN
        lda #0
        sta typed,x
        LoadA typed
        jsr Print
@ask:   lda #S_ASK
        sta state
        rts
.define Asks TAskCall, TAskNew, TAskName, TAskAddress, TAskGroup, TAskBook, TAskBooks
AskLo:  .lobytes Asks
AskHi:  .hibytes Asks
Most:   .byte TYPED_MAX, TYPED_MAX, NAME_MAX - 1, TYPED_MAX, GROUP_MAX - 1, 16, 16      ; (books.inc BOOK_LEN)
From:   .byte 0, 0, NAME, ADDRESS, GROUP, 0, 0

; AskKey: the key A for it. RUN/STOP opens the menu, as everywhere.
AskKey: ldx typedN
        cmp #13
        beq @done
        cmp #KEY_DELETE
        beq @del
        cmp #KEY_LEFT
        beq @del
        cmp #' '
        bcc @r
        cmp #127
        bcs @r
        cpx typedMax
        bcs @r
        sta typed,x
        inc typedN
        jmp PutLetter
@del:   txa
        beq @r
        dec typedN
        lda #$14
        jmp PetByte
@r:     rts
@done:  lda #0
        sta typed,x
        ldy asking
        cpy #A_BOOK
        bcc :+
        tya
        tax
        LoadA typed
        jmp fBookTyped
:       cpy #A_NAME
        bne :+
        jmp @name
:       cpy #A_GROUP
        bne :+
        jmp @group
:
        txa                     ; an address: nothing typed: back
        bne :+
        jmp @back
:
        LoadA typed
        jsr AddressRead
        bcs @again
        ldy asking
        bne @keep               ; (not A_CALL)
        sty known
        jmp Call
@again: lda asking
        jmp AskFor
@keep:  cpy #A_NEW
        beq @new
        lda kind                ; only the address, the rest stays
        pha
        lda oldKind
        sta kind
        pla
        beq :+
        sta kind                ; (one was typed with it)
:       jsr Address
        jmp @write
@new:   lda kind
        sta oldKind
        jsr BoardsLoad          ; (the text at $6000 may be gone)
        bcs @no1
        lda boardN              ; more are not shown: then the last one is not it
        cmp #BOARDS_MAX
        bcs @no1
        jsr Entry
        lda oldKind
        sta kind
        jsr KindSet
        ldx #GROUP_MAX - 1      ; (made in a folder: it belongs there)
@in:    lda inGroup,x
        sta fields + GROUP,x
        dex
        bpl @in
        lda #0                  ; (no star: View read others)
        sta fields + REST
        jsr EntryNew
        bcs @no1
        ldx boardN              ; it is the last one: its entry, for a name
        dex
        beq @back
        stx wanted
        jsr Follow
        jmp Edit
@no1:   jmp @not
@name:  txa                     ; (without a name the host shows)
        ldx #NAME
        bne @text
@group: ldx #GROUP
@text:  ldy #$FF
@copy:  iny
        lda typed,y
        sta fields,x
        inx
        cmp #0
        bne @copy
        lda oldKind
        sta kind
        jsr KindSet
@write: jsr BoardsLoad          ; (a copy of the screen, a saved session: the file's text is gone)
        bcs @not
        jsr Cur
        stx wanted
        jsr EntryWrite
        bcs @not
        lda asking              ; another group: that folder
        cmp #A_GROUP
        bne :++
        ldx wanted              ; (as it is in the file now)
        jsr EntryRead
        ldx #GROUP_MAX - 1
:       lda fields + GROUP,x
        sta inGroup,x
        dex
        bpl :-
:       jsr Follow
        jmp Edit
@not:   jsr List
        LoadA TNot
        jmp Note
@back:  ldy asking              ; (an entry's address left out: it stays)
        cpy #A_ADDRESS
        bne :+
        jmp Edit
:       jmp List

; Address: `typed` into the address of `fields`, without "telnet://" and what follows it, with `kind`.
Address:
        ldx #0
@scheme:
        lda typed,x
        ora #$20
        cmp Scheme,x
        bne @from
        inx
        cpx #ADDRESS
        bcc @scheme
        bcs @copy0
@from:  ldx #0
@copy0: ldy #0
@copy:  lda typed,x
        cmp #' ' + 1
        bcc @end
        cmp #'/'
        beq @end
        sta fields + ADDRESS,y
        inx
        iny
        bne @copy
@end:   lda #0
        sta fields + ADDRESS,y
        jmp KindSet

        .segment "BSS"
oldKind:        .res 1          ; the entry's

        .segment "LIST"

; Edit: the marked board's entry, a letter for each thing.
Edit:   jsr Cur
        beq Ours
        jsr EntryRead
        jsr Cur
        jsr BoardRead
        lda kind
        sta oldKind
        jsr Bare
        lda #S_EDIT
        sta state
        jsr Page
        Tell TEdit
        Tell TName
        LoadA fields + NAME
        jsr PrintRow
        Tell TAddress
        LoadA fields + ADDRESS
        jsr PrintRow
        Tell TGroup
        LoadA fields + GROUP
        jsr PrintRow
        Tell TKind
        lda oldKind
        sta kind
        tax
        lda KindLo,x
        ldy KindHi,x
        jsr Print
        Tell TEditKeys
        rts
.define KindTexts TAuto, TAnsi, TWide
; Bare: the address of `fields` without its type (KindSet puts it back).
Bare:   lda #K_AUTO
        sta kind
        jmp KindSet
KindLo: .lobytes KindTexts
KindHi: .hibytes KindTexts

; Ours: GUru's own entry is not in the file.
Ours:   LoadA TOurs
        jmp Note

; EditKey: the key A there.
EditKey:
        ora #$20
        ldx #A_NAME
        cmp #'n'
        beq @ask
        inx
        cmp #'a'
        beq @ask
        inx
        cmp #'g'
        beq @ask
        cmp #'t'
        beq @kind
        cmp #'d'
        beq Remove
        jmp List
@ask:   txa
        jmp AskFor
@kind:  ldx kind                ; the next one
        inx
        cpx #K_WIDE + 1
        bcc :+
        ldx #K_AUTO
:       stx kind
        jsr KindSet
        jsr BoardsLoad          ; (the file's text may be gone)
        jsr Cur
        jsr EntryWrite
        bcs :+
        jmp Edit
:
        jmp NotDone

Remove: jsr Cur
        beq Ours
        jsr BoardRead
        lda #S_SURE
        sta state
        jsr Page
        Tell TRemove
        LoadA name
        ldx name
        bne :+
        LoadA host
:       jsr PrintRow
        Tell TSure
        rts

; SureKey: "y" removes it.
SureKey:
        ora #$20
        cmp #'y'
        bne @back
        jsr BoardsLoad
        jsr Cur
        jsr EntryGone
        bcs NotDone
@back:  jmp List

Up:     ldx sel
        dex
        bmi Bell
        jsr SwapWith
        dec sel
        jmp ListPage
Down:   ldx sel
        inx
        cpx viewN
        bcs Bell
        jsr SwapWith
        inc sel
        jmp ListPage
; SwapWith: the marked board and row X's change places, when they are boards of the file; else not back to Up or Down.
SwapWith:
        lda view,x
        beq @no
        bmi @no
        pha
        jsr Cur
        beq @no1
        jsr BoardsLoad
        jsr Cur
        pla
        tay
        jsr EntrySwap
        bcs SwapBad
        rts
@no1:   pla
@no:    pla
        pla
Bell:   jmp BellOut

SwapBad:
        pla
        pla
NotDone:
        jsr List
        LoadA TNot
        jmp Note

; ListPress: A = 0: a click on the page: that board called, or the next page. $80: which one is under the pointer:
; `clicked`, and marked; C set: none.
ListPress:
        pha
        jsr First
        lda mouseYPos
        lsr
        lsr
        lsr
        sec
        sbc #FIRST_ROW
        bcc @none
        cmp #PAGE
        beq @turn
        bcs @none
        adc at                  ; (C is clear)
        cmp viewN
        bcs @none
        sta clicked
        jsr Mark
        pla
        bmi @is
        lda #DO_CALL
        jmp ListDo
@is:    jsr Cur                 ; (a folder: the page's menu)
        asl
        rts
@turn:  pla                     ; the row under the list, "Page 1 of 3"
        bmi @not                ; (the right button: nothing there)
        lda viewN
        cmp #PAGE + 1
        bcc @not
        lda at                  ; the next page; after the last the first again
        adc #PAGE - 1           ; (C is set)
        cmp viewN
        bcc :+
        lda #0
:       jmp Mark
@none:  pla
@not:   sec
        rts

        .assert FIRST_ROW = 5, error, "list.s: Page and TList are five rows"
TList:          .byte WHITE, " Which one?", CR, CR, 0
TUnder:         .byte CR, CR, 0
TGap:           .byte "  ", GREY, 0
TUp:            .byte "..  back to all", 0
TCount:         .byte " (", 0
TFolder:        .byte "A folder: it is there as long as a board is in it.", 0
TKeys:          .byte CR, YELLOW, " RETURN", GREY, " or its digit: call it", CR
                .byte YELLOW, " C", GREY, "  call another address", CR
                .byte YELLOW, " N", GREY, "  a new board for the list", CR
                .byte YELLOW, " E", GREY, "  change it     ", YELLOW, "D", GREY, "  remove it", CR
                .byte YELLOW, " + -", GREY, "  move it up or down", CR
                .byte YELLOW, " B", GREY, "  address books", CR
                .byte YELLOW, " Q", GREY, "  ", 0
TQuitK:         .byte "quit", 0
TBackK:         .byte "back to GUlliver", 0
TKeys2:         .byte CR, " RUN/STOP or the right button: a menu", CR, 0
TMore:          .byte YELLOW, " Page ", 0
TTurn:          .byte GREY, "  cursor left/right, click", CR, 0
TOf:            .byte " of ", 0
TAskCall:       .byte WHITE, " The board's address and port:", CR
                .byte GREY, " (such as bbs.somewhere.com:6400)", CR, CR, YELLOW, " ", 0
TAskNew:        .byte WHITE, " The new board's address and port:", CR
                .byte GREY, " (such as bbs.somewhere.com:6400)", CR, CR, YELLOW, " ", 0
TAskAddress:    .byte WHITE, " Its address and port:", CR, CR, YELLOW, " ", 0
TAskName:       .byte WHITE, " Its name:", CR, CR, YELLOW, " ", 0
TAskGroup:      .byte WHITE, " Its group: the folder it is in", CR, " (empty: none):", CR, CR, YELLOW, " ", 0
TAskBook:       .byte WHITE, " The new address book's name:", CR, CR, YELLOW, " ", 0
TAskBooks:      .byte WHITE, " The new address book's name", CR, " (it gets our boards):", CR, CR, YELLOW, " ", 0
TEdit:          .byte WHITE, " Change this board", CR, CR, 0
TName:          .byte YELLOW, " N", GREY, "  name:    ", WHITE, 0
TAddress:       .byte CR, YELLOW, " A", GREY, "  address: ", WHITE, 0
TGroup:         .byte CR, YELLOW, " G", GREY, "  group:   ", WHITE, 0
TKind:          .byte CR, YELLOW, " T", GREY, "  type:    ", WHITE, 0
TEditKeys:      .byte CR, CR, YELLOW, " D", GREY, "  remove it", CR, CR, " Any other key: back to the boards", 0
TAuto:          .byte "PETSCII or ANSI by itself", 0
TAnsi:          .byte "ANSI from the start", 0
TWide:          .byte "PETSCII, 80 columns*", CR, CR, GREY, " * on the C128's 80-column screen;", CR, "   40 on all others", 0
TRemove:        .byte WHITE, " Remove this board?", CR, CR, YELLOW, " ", 0
TSure:          .byte CR, CR, GREY, " Y: yes. Any other key: no", 0
TNot:           .byte "Not done: the address book could not be written.", 0
TOurs:          .byte "GUru's own entry: it cannot be changed.", 0
