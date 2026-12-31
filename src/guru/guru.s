; GUru: a terminal for bulletin boards on GeoUltra 64 and 128 (docs/design/GURU.md): the
; program: its own page with the boards, an address typed, the connection, the keyboard
; and the menu, which is there only when it is called. All of its own texts go through
; the board's screen too (pet.s). Own code.

        .include "geos.inc"
        .include "guru.inc"

        .import PetInit, PetCols, PetWidth, cols, wide, PetByte, lower, TelInit, TelByte
        .import DrawInit, DrawAll, DrawRows, KeepLeft, BarColours, Flush, CursorOff, Blink, Border
        .import TcpOpen, TcpClose, TcpRead, TcpPut, TcpFlush, tcpLeft
        .import BoardsLoad, BoardKeep, Dialled, BoardRead, AddressRead, boardN, host, port, name
        .import __BSS_RUN__, __BSS_SIZE__
        .import ansi, FontPet, FontPc, AnsiInit, AnsiByte
        .import XStart, XByte, XTurn, XStop, XGone, PStart, xfer, xraw, spoken
        .import PageGone, LogStart, LogPage, LogSave, ScreenCopy
        .importzp hp
        .export FileEngine, TelOut, TelReply, AnswerOut, BellOut, Note, NoteText

DoMenu          = $C151         ; GEOS jump table
Rectangle       = $C124
SetPattern      = $C139
PutString       = $C148
UseSystemFont   = $C14B
GotoFirstMenu   = $C1BD
InitProcesses   = $C103
RestartProcess  = $C106
EnterDeskTop    = $C22C
GetFile         = $C208
FE_KEYS         = 38            ; r2L = 0: the English keyboard, 1: the setting's (engine.inc)
guExtTable      = $C0E4         ; GeoUltra's extension jump table is at this address
FE_ENTRY        = 30            ; the file engine: guExtTable + 30
MENU_X          = 70
BOARD_X         = 29            ; its second menu's
MENU_X80        = 78            ; the same in 80 columns
BOARD_X80       = 36
GEOS_R80        = 142           ; the right edges of the menus below
BOARD_R80       = 206
ESC             = $1B
NOTE_TURNS      = 9             ; (of BLINK)
BLINK           = 20            ; screens (50 or 60 a second)
BAR_ROWS        = 2
FIRST_ROW       = 5             ; the first board's
READS           = 4             ; the most that one Tick takes from the board

CLR             = $93           ; PETSCII
SMALL           = $0E
WHITE           = $05
CYAN            = $9F
GREY            = $9B
YELLOW          = $9E

ITEMS           = 9             ; in the board menu; one more in 80 columns
MENU_BOTTOM     = 14 + 14 * (ITEMS + 1) + 1
MENU_ROWS       = MENU_BOTTOM / 8 ; the longest menu's last row

.enum                           ; state
        S_LIST                  ; our page with the boards
        S_ASK                   ; an address is typed
        S_LIVE                  ; connected
        S_END                   ; something to read, then the list
.endenum

        .segment "ZEROPAGE" : zeropage

tp:     .res 2                  ; a text of ours

        .segment "BSS"

feVec:          .res 2
state:          .res 1
barOn:          .res 1
lastY:          .res 1          ; the pointer's, at the last Tick
reads:          .res 1
typedN:         .res 1
typed:          .res HOST_MAX
from:           .res 1          ; not 0: GUlliver started us, and gets its page back
first:          .res 1          ; not 0: the board on the screen is the one it asked for
known:          .res 1          ; not 0: the board is in the address book
noted:          .res 1          ; not 0: a note is shown: this many turns of the cursor still
boardCols:      .res 1          ; a board's: 40, or 80 (the C128's 80-column screen)
barLast:        .res 1          ; the bar's last cell of 40 a row; the two menus' cells:
geosLast:       .res 1
boardFirst:     .res 1
boardLast:      .res 1
escape:         .res 1          ; not 0: the last byte was ESC, and nobody has seen it
bell:           .res 1          ; not 0: the border is still lit
at:             .res 1

        .segment "START"

.macro Say text
        lda #<(text)
        ldy #>(text)
        jsr Print
.endmacro

Start:  LoadW tp, __BSS_RUN__   ; (GEOS clears no memory)
        ldx #>(__BSS_SIZE__ + 255)
        ldy #0
        tya
@bss:   sta (tp),y
        iny
        bne @bss
        inc tp + 1
        dex
        bne @bss
        lda guExtTable
        clc
        adc #FE_ENTRY
        sta feVec
        lda guExtTable + 1
        adc #0
        sta feVec + 1
        lda #ST_WR_FORE         ; (the background screen's memory is ours)
        sta dispBufferOn
        lda #COLS
        sta boardCols
        jsr PetCols
        jsr DrawInit
        ldx #3
        bit wide
        bpl @cells
        ldx #MENUS80 - 4        ; the menus' places in 80 columns, and one choice more
@menu:  lda Menus80,x
        sta tp
        lda Menus80 + 1,x
        sta tp + 1
        ldy #0
        lda Menus80 + 2,x
        sta (tp),y
        dex
        dex
        dex
        dex
        bpl @menu
        ldx #7
@cells: ldy #3
@one:   lda Cells,x
        sta barLast,y
        dex
        dey
        bpl @one
        lda #0                  ; the English keyboard, whatever [system] charset= says
        jsr Keyboard
        lda #0
        jsr Border
        jsr BoardsLoad
        LoadW keyVector, Key
        LoadW otherPressVec, Press
        LoadW RecoverVector, Recover
        LoadW r0, Processes
        lda #1
        jsr InitProcesses
        ldx #0
        jsr RestartProcess
        LoadW appMain, Tick
        lda #0
        sta known
        jsr Dialled
        bcs :+
        inc from
        inc first
        LoadW QuitItem, TBackM
        jmp Call
:       jmp List

        .segment "CODE"

; FileEngine: the engine's entry (A = function, Y, r0-r4).
FileEngine:
        jmp (feVec)

; Tick (appMain): what the board sent, and all that changed on the screen.
Tick:   ldx mouseYPos           ; the pointer reaches the top edge: the menu
        lda lastY
        stx lastY
        beq :+
        txa
        bne :+
        jsr BarOn
:       lda state
        cmp #S_LIVE
        bne :+
        jsr TcpFlush            ; (also under a note: a board waits for the last word on its file)
:       lda barOn               ; (nothing moves under the menu or a note; the board waits)
        ora noted
        beq :+
        lda xfer                ; (but for a file, or the rest of a stopped one)
        beq @r
:       lda state
        cmp #S_LIVE
        bne @draw
        lda #READS
        sta reads
@read:  jsr TcpRead
        cmp #TS_WAIT
        beq @draw
        cmp #TS_MORE
        bne @gone
@byte:  ldy #0
        lda (hp),y
        ldx xfer                ; (a file, from a board without telnet)
        beq @tel
        ldx xraw
        beq @tel
        jsr XByte
        jmp @next
@tel:   jsr TelByte
@next:  inc hp
        bne :+
        inc hp + 1
:       lda tcpLeft
        bne :+
        dec tcpLeft + 1
:       dec tcpLeft
        lda tcpLeft
        ora tcpLeft + 1
        bne @byte
        dec reads
        bne @read
@draw:  lda noted
        bne @r
        jsr Flush
@r:     rts
@gone:  lda xfer
        beq :+
        jsr NoteGone            ; (an older one; what XGone says stays)
        jsr XGone
:       jsr TcpClose
        lda ansi
        bne @pc
        Say TGone
        jmp @ended
@pc:    ldy #0                  ; the same in ANSI (Print's are PETSCII's codes)
        sty at
@ch:    ldy at
        lda TGonePc,y
        beq @ended
        jsr AnsiByte
        inc at
        bne @ch                 ; (always)
@ended: jsr Ended
        jmp @draw               ; (under a note: when that has gone)

; What telnet.s gives: a letter for the screen; an answer: 255, A, X.
; A board that sends ESC [ is one for ANSI: PETSCII knows no ESC.
TelOut: ldx xfer
        beq :+
        jmp XByte
:       ldx ansi
        beq :+
        jmp AnsiByte
:       ldx escape
        bne @after
        cmp #ESC
        bne @pet
        inc escape
        rts
@after: ldx #0
        stx escape
        cmp #'['
        bne @pet
        jsr AnsiOn
        lda #ESC
        jsr AnsiByte
        lda #'['
        jmp AnsiByte
@pet:   jmp PetByte
AnswerOut       = TcpPut

; AnsiOn: the PC's screen from now on, empty. AnsiOff: the Commodore's again (not empty yet).
AnsiOn: jsr PageGone            ; (into the session's text, while its letters are known)
        lda #COLS_MAX
        jsr PetCols
        jsr FontPc
        jmp AnsiInit
AnsiOff:
        lda ansi
        beq @r
        jsr FontPet
        jmp BoardsLoad          ; (its text was where the characters were made)
@r:     rts
TelReply:
        pha
        txa
        pha
        lda #255
        jsr TcpPut
        pla
        sta at
        pla
        jsr TcpPut
        lda at
        jmp TcpPut

; BellOut: the border lit until the cursor's next turn.
BellOut:
        lda #1
        sta bell
        lda #15
        jmp Border

; Turn: the process: the cursor on and off.
Turn:   lda bell
        beq :+
        lda #0
        sta bell
        jsr Border
:       lda xfer
        beq :+
        jmp XTurn
:       lda noted
        beq :+
        dec noted
        bne @r
        jmp NoteGone
:       lda state
        cmp #S_LIVE
        beq :+
        cmp #S_ASK
        bne @r
:       lda #1
        jmp Blink
@r:     rts

; --- our own page

List:   lda #S_LIST
        sta state
        lda #0
        sta first
        jsr Page
        Say TList
        lda #0
        sta at
@board: ldx at
        jsr BoardRead
        lda #YELLOW
        jsr PetByte
        lda #' '
        jsr PetByte
        lda at
        clc
        adc #'1'
        jsr PetByte
        Say TGap
        lda #<name
        ldy #>name
        ldx name
        bne :+
        lda #<host
        ldy #>host
:       jsr Print
        lda #CR
        jsr PetByte
        inc at
        lda at
        cmp boardN
        bcc @board
        Say TKeys
        lda from
        beq :+
        Say TBackK
        jmp :++
:       Say TQuitK
:       Say TKeys2
        rts

; Page: an empty screen with our name.
Page:   jsr LogPage             ; (a board's screen was there)
        lda #0
        jsr Blink
        jsr AnsiOff
        lda #COLS
        jsr PetCols
        jsr PetInit
        Say TTitle
        rts

; Ended: what stands there may be read; a key, or a click, then the list.
Ended:  lda #S_END
        sta state
        lda #0
        jmp Blink

; Ask: an address to be typed.
Ask:    lda #0
        sta first
        jsr Page
        Say TAsk
        lda #0
        sta typedN
        lda #S_ASK
        sta state
        rts

; AskKey: the key A for it.
AskKey: ldx typedN
        cmp #13
        beq @done
        cmp #KEY_DELETE
        beq @del
        cmp #KEY_LEFT
        beq @del
        cmp #' ' + 1
        bcc @r
        cmp #127
        bcs @r
        cpx #COLS - 4           ; (one row)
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
        txa
        bne :+
        jmp List
:       lda #<typed
        ldy #>typed
        jsr AddressRead
        lda #0
        sta known
        bcc Call
        jmp Ask

; Choose: board X (from 0), when there is one.
Choose: cpx boardN
        bcs CallR
        jsr BoardRead
        bcs CallR
        lda #1
        sta known

; Call: host, port.
Call:   jsr Page
        Say TCall
        lda #<host
        ldy #>host
        jsr Print
        Say TDots
        jsr Flush               ; (now: the next takes a while)
        LoadW r5, host
        lda port
        ldx port + 1
        jsr TcpOpen
        txa
        beq @live
        Say TNoAnswer
        jmp Ended
@live:  lda boardCols
        jsr PetCols
        jsr PetInit
        jsr LogStart
        jsr TelInit
        lda #0
        sta escape
        sta spoken
        lda #S_LIVE
        sta state
CallR:  rts

; Print: the text at A/Y, up to its 0: ASCII, with PETSCII's colours and other codes.
Print:  sta tp
        sty tp + 1
@ch:    ldy #0
        lda (tp),y
        beq CallR
        jsr PutLetter
        inc tp
        bne @ch
        inc tp + 1
        bne @ch

; PutLetter: the ASCII letter A on the screen. Where a board has left the capitals and graphics on, a
; capital would be a graphic: a small one shows as a capital there.
PutLetter:
        bit lower
        bmi :+
        cmp #'A'
        bcc :+
        cmp #'Z' + 1
        bcs :+
        ora #$20
:
        jsr ToPet
        jmp PetByte

; ToPet: small letters and capitals change places. Keeps X, Y.
ToPet:  cmp #'A'
        bcc @r
        cmp #'Z' + 1
        bcc @big
        cmp #'a'
        bcc @r
        cmp #'z' + 1
        bcs @r
        sbc #$1F                ; ($41-$5A; C is clear)
@r:     rts
@big:   ora #$80                ; $C1-$DA
        rts

; --- the keyboard and the mouse

Key:    ldx xfer
        beq :+
        lda keyData             ; (a file is coming)
        cmp #KEY_STOP
        bne @not
        jmp XStop
@not:   rts
:       jsr NoteOff
        lda keyData
        cmp #KEY_STOP
        bne @no
        lda barOn
        beq :+
        jsr GotoFirstMenu
        jmp BarOff
:       jmp BarOn
@no:    ldx barOn
        bne @r
        ldx state
        cpx #S_ASK
        bne :+
        jmp AskKey
:       cpx #S_LIVE
        beq LiveKey
        cpx #S_LIST
        beq @list
        jmp Leave
@list:  ora #$20                ; (capitals too)
        cmp #'c'
        bne :+
        jmp Ask
:       cmp #'q'
        bne :+
        jmp Quit
:       sec
        sbc #'1'
        tax
        cpx #9
        bcs @r
        jmp Choose
@r:     rts

; LiveKey: the key A as PETSCII to the board.
LiveKey:
        ldx ansi
        beq :+
        jmp PcKey
:
        cmp #' '
        bcc @other
        cmp #127
        bcs @graphics
        cmp #'_'
        beq @other
        jsr ToPet
        jmp TcpPut
@graphics:
        and #$7F                ; C= and a letter: the graphics on the keys' left
        cmp #'a'
        bcc @digit
        cmp #'z' + 1
        bcs @r
        tax
        lda Graphics - 'a',x
        jmp TcpPut
@digit: cmp #'1'                ; C= and 1 to 8: colours
        bcc @r
        cmp #'8' + 1
        bcs @r
        tax
        lda Colours - '1',x
        jmp TcpPut
@other: ldx #KEYS - 1
@one:   cmp KeyIs,x
        beq @put
        dex
        bpl @one
@r:     rts
@put:   lda KeyTo,x
        jmp TcpPut

; PcKey: the key A to a board in ANSI: ASCII; C= and a letter: Control; the others by PcKeys.
PcKey:  cmp #127
        bcs @control
        ldx #0
@one:   cmp PcKeys,x
        beq @text
@skip:  inx                     ; (behind its text's 0)
        ldy PcKeys,x
        bne @skip
        inx
        ldy PcKeys,x
        bne @one
        cmp #' '
        bcc @r
        jmp TcpPut
@text:  inx
        lda PcKeys,x
        beq @r
        stx at
        jsr TcpPut
        ldx at
        jmp @text
@control:
        and #$7F
        ora #$20
        cmp #'a'
        bcc @r
        cmp #'z' + 1
        bcs @r
        and #$1F
        jmp TcpPut
@r:     rts

; Press (otherPressVec): beside the menu: it goes. On a board's row: that board.
Press:  lda mouseData
        bmi PressR
        jsr NoteOff
        lda barOn
        beq :+
        jmp BarOff
:       lda state
        cmp #S_END
        beq @list
        cmp #S_LIST
        bne PressR
        lda mouseYPos
        lsr
        lsr
        lsr
        sec
        sbc #FIRST_ROW
        bcc PressR
        tax
        jmp Choose
@list:
; Leave: what was to be read is read: the list; or GUlliver, when its board is done.
Leave:  lda first
        beq :+
        jmp Quit
:       jmp List

; --- the menu

BarOn:  lda barOn
        ora xfer
        bne PressR
        jsr NoteOff
        inc barOn
        jsr CursorOff
        lda #0
        sta r0H
        lda barLast
        ldx #0
        ldy #BAR_ROWS - 1
        jsr BarColours
        LoadW r0, Menu
        lda #0
        jmp DoMenu
PressR: rts

BarOff: lda #0
        sta barOn
        lda mouseOn
        and #$FF - MENUON_BIT
        sta mouseOn
        lda #0                  ; (and the menus below it: all of them)
        ldx #MENU_ROWS
        jmp DrawRows

; Note: the text A/Y in the bar's place for some 3 seconds, or until a key or a click. NoteText: it
; stays.
Note:   jsr NoteText
        lda #NOTE_TURNS
        sta noted
        rts
NoteText:
        sta tp
        sty tp + 1
        jsr CursorOff
        lda #0
        sta r0H
        lda #COLS - 1
        ldx #0
        ldy #BAR_ROWS - 1
        jsr BarColours
        lda #0
        jsr SetPattern
        lda #0
        sta r2L
        sta r3L
        sta r3H
        lda #BAR_ROWS * 8 - 1
        sta r2H
        LoadW r4, 319
        bit wide
        bpl :+
        LoadW r4, 639
:
        jsr Rectangle
        jsr UseSystemFont
        lda #0
        sta currentMode
        lda tp
        sta r0L
        lda tp + 1
        sta r0H
        LoadW r11, 6
        lda #10
        sta r1H
        jmp PutString
NoteOff:
        lda noted
        beq NoteR
NoteGone:
        lda #0
        sta noted
        ldx #BAR_ROWS - 1
        jsr DrawRows
        jmp Flush
NoteR:  rts

; Recover (RecoverVector): what lay under a menu or a box: the lines r2L to r2H.
Recover:
        lda r2H
        lsr
        lsr
        lsr
        cmp #ROWS
        bcc :+
        lda #ROWS - 1
:       tax
        lda r2L
        lsr
        lsr
        lsr
        jsr DrawRows
        lda barOn
        beq @flush
        lda barLast             ; (the bar stays; a menu's top line is beside it)
        bit cols                ; (80: bit 6)
        bvc :+
        sec
        rol
:       clc
        adc #1
        jsr KeepLeft
@flush: jmp Flush

; Opens: a menu's colours; r0 = the menu.
OGeos:  lda #(14 + 14 * 2 + 1) / 8
        sta r0L
        lda #0
        sta r0H
        lda geosLast
        ldx #<GeosMenu
        ldy #>GeosMenu
        bne Opens
OBoard: ldx #<TKeepM            ; (kept already: said so)
        ldy #>TKeepM
        lda known
        beq :+
        ldx #<TKeptM
        ldy #>TKeptM
:       stx KeepItem
        sty KeepItem + 1
        ldx #<TWide             ; (the other one than now)
        ldy #>TWide
        lda boardCols
        cmp #COLS
        beq :+
        ldx #<TNarrow
        ldy #>TNarrow
:       stx WideItem
        sty WideItem + 1
        ldx #<TAnsi
        ldy #>TAnsi
        lda ansi
        beq :+
        ldx #<TPet
        ldy #>TPet
:       stx AnsiItem
        sty AnsiItem + 1
        lda BoardMenu + 1       ; (its last line)
        lsr
        lsr
        lsr
        sta r0L
        lda boardFirst
        sta r0H
        lda boardLast
        ldx #<BoardMenu
        ldy #>BoardMenu
Opens:  stx tp                  ; A, r0L = its last column and row of cells, r0H = its first column, X/Y
        sty tp + 1
        ldx #BAR_ROWS
        ldy r0L
        jsr BarColours
        lda tp
        sta r0L
        lda tp + 1
        sta r0H
        rts

.macro Item what                ; a menu's choice: the menu goes, then `what`
        jsr Chosen
        jmp what
.endmacro
Chosen: jsr GotoFirstMenu
        jmp BarOff

MAbout: jsr Chosen
        jsr HangUp
        lda #0
        sta first
        jsr Page
        Say TAbout
        jmp Ended
MQuit:  Item Quit
MCall:  jsr Chosen
        jsr HangUp
        jmp Ask
MList:  jsr Chosen
        jsr HangUp
        jmp List
MKeep:  jsr Chosen
        lda state               ; (a board only, and once)
        cmp #S_LIVE
        bne KeepR
        lda known
        bne KeepR
        jsr BoardKeep
        bcs BellOutJ            ; not done: the border lights
        inc known
        jmp BoardsLoad
BellOutJ:
        jmp BellOut
KeepR:  rts
MCopy:  Item ScreenCopy
MSave:  Item LogSave
MFile:  jsr Chosen
        lda state
        cmp #S_LIVE
        bne :+
        jmp XStart
:       rts
MPunter:
        jsr Chosen
        lda state
        cmp #S_LIVE
        bne :-
        jmp PStart
MAnsi:  jsr Chosen              ; ANSI, or PETSCII again: for a board that is not seen to be one
        lda state
        cmp #S_LIVE
        bne @r
        lda ansi
        bne @off
        jmp AnsiOn
@off:   jsr PageGone
        jsr AnsiOff
        lda boardCols
        jsr PetCols
        jmp PetInit
@r:     rts
MWide:  jsr Chosen
        lda #COLS ^ COLS_MAX
        eor boardCols
        sta boardCols
        lda state               ; (our own pages stay as they are)
        cmp #S_LIVE
        bne QuitR
        lda ansi                ; (that has 80 always)
        bne QuitR
        lda boardCols
        jmp PetWidth
MStop:  jsr Chosen
        lda state
        cmp #S_LIVE
        bne QuitR
        lda #3
        jmp TcpPut

HangUp          = TcpClose
Quit:   jsr TcpClose
        lda #1                  ; the setting's again
        jsr Keyboard
        lda from
        beq @desk
        ldx #3                  ; (its page stands at DIAL_BACK still)
@magic: lda Gulliver,x
        sta DIAL_AT,x
        dex
        bpl @magic
        LoadW r6, Gulliver
        lda #0
        sta r0L
        sta r10L
        jsr GetFile             ; (back only when it is not there)
@desk:  jmp EnterDeskTop
Gulliver:       .byte "GUlliver", 0
Keyboard:
        sta r2L
        lda #FE_KEYS
        jmp FileEngine
QuitR:  rts

        .segment "RODATA"

Processes:      .word Turn, BLINK
; barLast, geosLast, boardFirst, boardLast in 40 columns, in 80 (cells of 16 dots there).
Cells:          .byte MENU_X / 8, 90 / 8, BOARD_X / 8, 150 / 8
                .byte MENU_X80 / 16, GEOS_R80 / 16, BOARD_X80 / 16, BOARD_R80 / 16
; What else is in the menus in 80 columns: where, the byte (and one unused).
.macro At where, what
                .word where
                .byte what, 0
.endmacro
Menus80:        At Menu + 4, <MENU_X80
                At GeosMenu + 4, <GEOS_R80
                At BoardMenu + 2, <BOARD_X80
                At BoardMenu + 4, <BOARD_R80
                At BoardMenu + 1, MENU_BOTTOM
                At BoardMenu + 6, (ITEMS + 1) | VERTICAL
MENUS80         = * - Menus80
        .assert BOARD_R80 < 256, error, "guru.s: Menus80"

TTitle:         .byte SMALL, CR, CYAN, " GUru", GREY, " - boards on the Internet", CR, CR, 0
TList:          .byte WHITE, " Which one?", CR, CR, 0
        .assert FIRST_ROW = 5, error, "guru.s: TTitle and TList are five rows"
TGap:           .byte "  ", GREY, 0
TKeys:          .byte CR, YELLOW, " C", GREY, "  call another address", CR
                .byte YELLOW, " Q", GREY, "  ", 0
TQuitK:         .byte "quit", 0
TBackK:         .byte "back to GUlliver", 0
TKeys2:         .byte CR, CR
                .byte " RUN/STOP: the menu, also in a board", 0
TAsk:           .byte WHITE, " The board's address and port:", CR
                .byte GREY, " (such as bbs.somewhere.com:6400)", CR, CR, YELLOW, " ", 0
TCall:          .byte WHITE, " Calling ", 0
TDots:          .byte " ...", CR, CR, 0
TNoAnswer:      .byte YELLOW, " It does not answer.", CR, GREY, " Any key: back to the boards", 0
TGone:          .byte CR, YELLOW, "(The board has hung up. Any key: back)", 0
TGonePc:        .byte ESC, "[0;1;33m", CR, 10, "(The board has hung up. Any key: back)", 0
TAbout:         .byte WHITE, " A terminal for bulletin boards", CR, " in PETSCII and ANSI.", CR, CR
                .byte GREY, " Part of GeoUltra, made with AI", CR, " (Claude by Anthropic).", CR, CR
                .byte " The boards come from the favourites", CR, " that GUlliver keeps too: those with", CR
                .byte " telnet:// before them.", CR, CR, " Any key: back", 0

; The keys that are not letters, and their PETSCII.
KeyIs:          .byte 13, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_HOME, KEY_CLEAR, KEY_DELETE, KEY_INSERT
                .byte KEY_LARROW, KEY_UPARROW, KEY_BPS, '_', KEY_ENTER, KEY_ESC, KEY_TAB
                .byte KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F6, KEY_F7, KEY_F8
KEYS            = * - KeyIs
KeyTo:          .byte CR, $91, $11, $9D, $1D, $13, CLR, $14, $94
                .byte $5F, $5E, $5C, $A4, CR, $1B, $09
                .byte $85, $89, $86, $8A, $87, $8B, $88, $8C
        .assert * - KeyTo = KEYS, error, "guru.s: KeyTo"
; What the keys send to a board in ANSI: the key, its bytes, 0; 0 at the end.
PcKeys:         .byte KEY_UP, ESC, "[A", 0, KEY_DOWN, ESC, "[B", 0, KEY_RIGHT, ESC, "[C", 0, KEY_LEFT, ESC, "[D", 0
                .byte KEY_HOME, ESC, "[H", 0, KEY_CLEAR, 12, 0, KEY_DELETE, 8, 0, KEY_INSERT, ESC, "[@", 0
                .byte 13, CR, 0, KEY_ENTER, CR, 0, KEY_ESC, ESC, 0, KEY_TAB, 9, 0, KEY_LARROW, ESC, 0, KEY_UPARROW, "^", 0, KEY_BPS, "\", 0
                .byte KEY_F1, ESC, "OP", 0, KEY_F2, ESC, "OQ", 0, KEY_F3, ESC, "OR", 0, KEY_F4, ESC, "OS", 0
                .byte KEY_F5, ESC, "[15~", 0, KEY_F6, ESC, "[17~", 0, KEY_F7, ESC, "[18~", 0, KEY_F8, ESC, "[19~", 0, 0
; C= with A to Z, and with 1 to 8, as on the C64's keys.
Graphics:       .byte $B0, $BF, $BC, $AC, $B1, $BB, $A5, $B4, $A2, $B5, $A1, $B6, $A7
                .byte $AA, $B9, $AF, $AB, $B2, $AE, $A3, $B8, $BE, $B3, $BD, $B7, $AD
        .assert * - Graphics = 26, error, "guru.s: Graphics"
Colours:        .byte $81, $95, $96, $97, $98, $99, $9A, $9B

        .segment "DATA"

Menu:   .byte 0, 14
        .word 0, MENU_X
        .byte 2 | HORIZONTAL
        .word TGeosM
        .byte DYN_SUB_MENU
        .word OGeos
        .word TBoardM
        .byte DYN_SUB_MENU
        .word OBoard
GeosMenu:
        .byte 14, 14 + 14 * 2 + 1
        .word 0, 90
        .byte 2 | VERTICAL
        .word TAboutM
        .byte MENU_ACTION
        .word MAbout
QuitItem:
        .word TQuitM
        .byte MENU_ACTION
        .word MQuit
BoardMenu:
        .byte 14, 14 + 14 * ITEMS + 1
        .word BOARD_X, 150
        .byte ITEMS | VERTICAL
KeepItem:
        .word TKeepM
        .byte MENU_ACTION
        .word MKeep
        .word TCallM
        .byte MENU_ACTION
        .word MCall
        .word TListM
        .byte MENU_ACTION
        .word MList
        .word TCopyM
        .byte MENU_ACTION
        .word MCopy
        .word TSaveM
        .byte MENU_ACTION
        .word MSave
        .word TFileM
        .byte MENU_ACTION
        .word MFile
        .word TPunterM
        .byte MENU_ACTION
        .word MPunter
        .word TStopM
        .byte MENU_ACTION
        .word MStop
AnsiItem:
        .word TAnsi
        .byte MENU_ACTION
        .word MAnsi
WideItem:                       ; (the C128's 80-column screen only)
        .word TWide
        .byte MENU_ACTION
        .word MWide
TGeosM:         .byte "geos", 0
TBoardM:        .byte "board", 0
TAboutM:        .byte "about GUru", 0
TQuitM:         .byte "quit", 0
TBackM:         .byte "back to GUlliver", 0
TKeepM:         .byte "keep this board", 0
TKeptM:         .byte "kept in the favourites", 0
TCallM:         .byte "call another address", 0
TListM:         .byte "hang up, to the list", 0
TCopyM:         .byte "copy the screen", 0
TSaveM:         .byte "save the session", 0
TFileM:         .byte "receive with XMODEM", 0
TPunterM:       .byte "receive with Punter", 0
TStopM:         .byte "send RUN/STOP", 0
TWide:          .byte "boards in 80 columns", 0
TNarrow:        .byte "boards in 40 columns", 0
TAnsi:          .byte "this board in ANSI", 0
TPet:           .byte "this board in PETSCII", 0
