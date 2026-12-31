; GUru: its own pages: the list of boards, nine at a time, with one marked; what is asked; a board's
; entry (docs/design/GURU.md "The boards"). They go through the board's screen (pet.s), as all
; of our texts. A part (far.s): it has no variables of its own.
; Own code.

        .include "geos.inc"
        .include "guru.inc"

        .import PetByte, curX, Page, Print, PutLetter, Call, Quit, Note, BellOut
        .import state, first, known, from
        .import BoardsLoad, BoardRead, AddressRead, EntryRead, EntryWrite, EntryNew, EntryGone, EntryUp, KindSet, Entry, Scheme
        .import boardN, host, name, kind
        .export List, ListKey, ListPress, ListDo, EditKey, Ask, AskKey, SureKey
        .export sel, clicked, typed

FIRST_ROW       = 5             ; the first board's
PAGE            = 9             ; boards: a digit each
ROW_LEN         = 38            ; the marked row's
fields          = FIELDS        ; boards.s
NAME            = $64
ADDRESS         = 9             ; (behind "telnet://")
GROUP           = $D0

PET_HOME            = $13           ; PETSCII
DOWN            = $11
REV             = $12
REV_OFF         = $92
WHITE           = $05
GREY            = $9B
YELLOW          = $9E

.enum                           ; asking: what is typed
        A_CALL                  ; an address, to be called
        A_NEW                   ; one for the list
        A_NAME                  ; the marked entry's name, address, group
        A_ADDRESS
        A_GROUP
.endenum

        .segment "BSS"

sel:            .res 1          ; the marked board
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
        lda sel
        cmp boardN
        bcc ListPage
        ldx boardN
        dex
        stx sel
ListPage:
        jsr Page
        Tell TList
        jsr First               ; at = the page's first board
@row:   jsr Row
        inc at
        inc row
        lda row
        cmp #FIRST_ROW + PAGE
        bcc @row
        Tell TKeys
        lda from
        beq :+
        Tell TBackK
        jmp :++
:       Tell TQuitK
:       Tell TKeys2
        lda boardN
        cmp #PAGE + 1
        bcc @r
        Tell TMore               ; "page 1 of 3"
        lda sel
        jsr Digit
        Tell TOf
        ldx boardN
        dex
        txa
        jmp Digit
@r:     rts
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
        cpx boardN
        bcs @fill
        cpx sel
        bne :+
        lda #REV
        jsr PetByte
:       ldx at
        jsr BoardRead
        lda #YELLOW
        jsr PetByte
        lda #' '
        jsr PetByte
        lda row
        clc
        adc #'1' - FIRST_ROW
        jsr PetByte
        Tell TGap
        LoadA name
        ldx name
        bne :+
        LoadA host
:       jsr PrintRow
@fill:  lda curX                ; (the mark to the row's end)
        cmp #ROW_LEN
        bcs @off
        lda #' '
        jsr PetByte
        jmp @fill
@off:   lda #REV_OFF
        jmp PetByte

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
        ldx #DO_REMOVE
        cmp #KEY_DELETE
        beq @do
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
        cmp boardN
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
        cpx boardN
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
        cmp boardN
        bcc @mark
        jsr First
        lda at
        adc #PAGE - 1           ; (C is set)
        cmp boardN
        bcs @r
        ldx boardN
        dex
        txa
@mark:  jmp Mark
Letters:        .byte "cendq"
LETTERS         = * - Letters
LetterDo:       .byte DO_ASK, DO_EDIT, DO_NEW, DO_REMOVE

; ListDo: DO_CALL to DO_ASK, with the marked board.
ListDo: tax
        lda DoHi,x
        pha
        lda DoLo,x
        pha
        rts
.define Dos Go - 1, Edit - 1, Remove - 1, Up - 1, Down - 1, New - 1, Ask - 1
DoLo:   .lobytes Dos
DoHi:   .hibytes Dos
        .assert DO_ASK = 6 && DO_CALL = 0, error, "list.s: Dos"

Go:     ldx sel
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
.define Asks TAskCall, TAskNew, TAskName, TAskAddress, TAskGroup
AskLo:  .lobytes Asks
AskHi:  .hibytes Asks
Most:   .byte TYPED_MAX, TYPED_MAX, NAME_MAX - 1, TYPED_MAX, GROUP_MAX - 1
From:   .byte 0, 0, NAME, ADDRESS, GROUP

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
        cpy #A_NAME
        beq @name
        cpy #A_GROUP
        beq @group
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
        bcs @not
        jsr Entry
        lda oldKind
        sta kind
        jsr KindSet
        jsr EntryNew
        bcs @not
        ldx boardN              ; it is the last one: its entry, for a name
        dex
        beq @back
        stx sel
        jmp Edit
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
@write: ldx sel
        jsr EntryWrite
        bcc Edit
@not:   jsr List
        LoadA TNot
        jmp Note
@back:  ldy asking              ; (an entry's address left out: it stays)
        cpy #A_ADDRESS
        beq Edit
        jmp List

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
Edit:   ldx sel
        beq Ours
        jsr EntryRead
        ldx sel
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
        ldx sel
        jsr EntryWrite
        bcs :+
        jmp Edit
:
        jmp NotDone

Remove: ldx sel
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
        ldx sel
        jsr EntryGone
        bcs NotDone
@back:  jmp List

Up:     ldx sel
        cpx #2                  ; (ours stays the first)
        bcc Bell
        dec sel
        bne Swap                ; (always)
Down:   ldx sel
        beq Bell
        inx
        cpx boardN
        bcs Bell
        inc sel
Swap:   txa                     ; (the lower one of the two)
        pha
        jsr BoardsLoad
        pla
        tax
        jsr EntryUp
        bcs NotDone
        jmp ListPage
Bell:   jmp BellOut

NotDone:
        jsr List
        LoadA TNot
        jmp Note

; ListPress: A = 0: a click on the page: that board called. $80: which one is under the pointer:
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
        bcs @none
        adc at                  ; (C is clear)
        cmp boardN
        bcs @none
        sta clicked
        jsr Mark
        pla
        bmi @is
        lda #DO_CALL
        jmp ListDo
@is:    clc
        rts
@none:  pla
        sec
        rts

        .assert FIRST_ROW = 5, error, "list.s: Page and TList are five rows"
TList:          .byte WHITE, " Which one?", CR, CR, 0
TGap:           .byte "  ", GREY, 0
TKeys:          .byte CR, CR, YELLOW, " RETURN", GREY, " or its digit: call it", CR
                .byte YELLOW, " C", GREY, "  call another address", CR
                .byte YELLOW, " N", GREY, "  a new board for the list", CR
                .byte YELLOW, " E", GREY, "  change it     ", YELLOW, "D", GREY, "  remove it", CR
                .byte YELLOW, " + -", GREY, "  move it up or down", CR
                .byte YELLOW, " Q", GREY, "  ", 0
TQuitK:         .byte "quit", 0
TBackK:         .byte "back to GUlliver", 0
TKeys2:         .byte CR, " RUN/STOP or the right button: a menu", CR, 0
TMore:          .byte " Cursor left and right: page ", 0
TOf:            .byte " of ", 0
TAskCall:       .byte WHITE, " The board's address and port:", CR
                .byte GREY, " (such as bbs.somewhere.com:6400)", CR, CR, YELLOW, " ", 0
TAskNew:        .byte WHITE, " The new board's address and port:", CR
                .byte GREY, " (such as bbs.somewhere.com:6400)", CR, CR, YELLOW, " ", 0
TAskAddress:    .byte WHITE, " Its address and port:", CR, CR, YELLOW, " ", 0
TAskName:       .byte WHITE, " Its name:", CR, CR, YELLOW, " ", 0
TAskGroup:      .byte WHITE, " Its group in GUlliver's favourites", CR, " (empty: none):", CR, CR, YELLOW, " ", 0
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
