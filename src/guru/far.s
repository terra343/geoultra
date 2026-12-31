; GUru: the parts that take turns at $4600 (guru.cfg, docs/design/GURU.md): loaded with the
; program, put into the REU at the start, fetched when one of their routines is called.
; Own code.

        .include "geos.inc"
        .include "guru.inc"

        .import __APP_LAST__
        .import __PLIST_START__, __PLIST_LAST__, __PFILE_START__, __PFILE_LAST__, __PTEXT_START__, __PTEXT_LAST__
        .import __PMENU_START__, __PMENU_LAST__, __PFONT_START__, __PFONT_LAST__, __PBOOK_START__, __PBOOK_LAST__
        .import XStart, PStart, XByte, XTurn, XStop, XGone
        .import LogSave, ScreenCopy, AddressCopy, PasteLoad, LookStart, LookKey, LookEnd
        .import List, ListKey, ListPress, ListDo, EditKey, Ask, AskKey, SureKey, BoardKeep, Dialled, BoardsLoad
        .import CtxMenu, Pc80, Font48, AskFor, BookInit, Books, BookKey, BookPress, BookTyped
        .export PartsOut
        .export fXStart, fPStart, fXByte, fXTurn, fXStop, fXGone
        .export fLogSave, fScreenCopy, fAddressCopy, fPasteLoad, fLookStart, fLookKey, fLookEnd
        .export fList, fListKey, fListPress, fListDo, fEditKey, fAsk, fAskKey, fSureKey, fBoardKeep, fDialled, fBoardsLoad
        .export fCtxMenu, fPc80, fFont48, fAskFor, fBookInit, fBooks, fBookKey, fBookPress, fBookTyped

StashRAM        = $C2C8         ; GEOS jump table
FetchRAM        = $C2CB

        .segment "ZEROPAGE" : zeropage

fz:     .res 2

        .segment "BSS"

partNow:        .res 1          ; the part at $4600, 0: none
inPart:         .res 1          ; the one whose routine is running, 0: none
farA:           .res 1
farX:           .res 1
farY:           .res 1

        .segment "START"

; PartsOut: all of them to the REU, each at the address where it was loaded. Before anything else: BSS
; and the buffers lie there.
PartsOut:
        LoadW r0, __APP_LAST__
        LoadW r1, __APP_LAST__
        LoadW r2, PARTS_END - __APP_LAST__
        lda #PART_BANK
        sta r3L
        jmp StashRAM

        .segment "CODE"

.macro Stub part, to
        jsr Far
        .byte part
        .word to
.endmacro
fList:          Stub 1, List
fListKey:       Stub 1, ListKey
fListPress:     Stub 1, ListPress
fListDo:        Stub 1, ListDo
fEditKey:       Stub 1, EditKey
fAsk:           Stub 1, Ask
fAskKey:        Stub 1, AskKey
fSureKey:       Stub 1, SureKey
fBoardKeep:     Stub 1, BoardKeep
fDialled:       Stub 1, Dialled
fBoardsLoad:    Stub 1, BoardsLoad
fXStart:        Stub 2, XStart
fPStart:        Stub 2, PStart
fXByte:         Stub 2, XByte
fXTurn:         Stub 2, XTurn
fXStop:         Stub 2, XStop
fXGone:         Stub 2, XGone
fLogSave:       Stub 3, LogSave
fScreenCopy:    Stub 3, ScreenCopy
fAddressCopy:   Stub 3, AddressCopy
fPasteLoad:     Stub 3, PasteLoad
fLookStart:     Stub 3, LookStart
fLookKey:       Stub 3, LookKey
fLookEnd:       Stub 3, LookEnd
fCtxMenu:       Stub 4, CtxMenu
fPc80:          Stub 5, Pc80            ; (they stay in memory; what they read is the part)
fFont48:        Stub 5, Font48
fAskFor:        Stub 1, AskFor
fBookInit:      Stub 6, BookInit
fBooks:         Stub 6, Books
fBookKey:       Stub 6, BookKey
fBookPress:     Stub 6, BookPress
fBookTyped:     Stub 6, BookTyped

; Far (from a stub): the part fetched when it is another one, its routine called; when a part called it,
; that one is there again afterwards. A, X, Y and the flags go in and come out; r0-r3 only when
; nothing is fetched. A part keeps no variables of its own: they would be new each time.
Far:    sta farA
        stx farX
        sty farY
        pla
        sta fz
        pla
        sta fz + 1
        lda inPart
        pha
        ldy #1
        lda (fz),y
        sta inPart
        jsr Part
        ldy #2
        lda (fz),y
        sta @call + 1
        iny
        lda (fz),y
        sta @call + 2
        lda farA
        ldx farX
        ldy farY
@call:  jsr $FFFF
        php
        sta farA
        stx farX
        sty farY
        pla
        tay                     ; (the flags)
        pla
        sta inPart
        beq :+
        tax
        tya
        pha
        txa
        jsr Part
        pla
        tay
:       tya
        pha
        lda farA
        ldx farX
        ldy farY
        plp
        rts

; Part: A = the part that has to be at $4600. Destroys A, X.
Part:   cmp partNow
        beq @r
        sta partNow
        asl
        tax
        lda #0
        sta r0L
        lda #>PART_AT
        sta r0H
        lda From - 2,x
        sta r1L
        lda From - 1,x
        sta r1H
        lda Size - 2,x
        sta r2L
        lda Size - 1,x
        sta r2H
        lda #PART_BANK
        sta r3L
        jmp FetchRAM
@r:     rts

LIST_SIZE       = __PLIST_LAST__ - __PLIST_START__
FILE_SIZE       = __PFILE_LAST__ - __PFILE_START__
TEXT_SIZE       = __PTEXT_LAST__ - __PTEXT_START__
MENU_SIZE       = __PMENU_LAST__ - __PMENU_START__
FONT_SIZE       = __PFONT_LAST__ - __PFONT_START__
BOOK_SIZE       = __PBOOK_LAST__ - __PBOOK_START__
AT_FILE         = __APP_LAST__ + LIST_SIZE
AT_TEXT         = AT_FILE + FILE_SIZE
AT_MENU         = AT_TEXT + TEXT_SIZE
AT_FONT         = AT_MENU + MENU_SIZE
AT_BOOK         = AT_FONT + FONT_SIZE
PARTS_END       = AT_BOOK + BOOK_SIZE
        .assert PARTS_END <= DIAL_AT, lderror, "far.s: the file reaches net.inc's DIAL_AT"
        .assert __PLIST_START__ = PART_AT, lderror, "far.s: PART_AT"

        .segment "RODATA"

From:   .word __APP_LAST__, AT_FILE, AT_TEXT, AT_MENU, AT_FONT, AT_BOOK
Size:   .word LIST_SIZE, FILE_SIZE, TEXT_SIZE, MENU_SIZE, FONT_SIZE, BOOK_SIZE
