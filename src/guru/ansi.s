; GUru: a PC's screen of 80 x 25 with ANSI's codes (docs/design/GURU.md "ANSI"), into pet.s's
; tables: chars holds the PC's characters (code page 437), colours the ink (high) and the paper
; (low), in ANSI's order, 8 and up bright. It draws nothing; the caller hears what changed as
; from pet.s. tests/guru/ansi.py is the same in Python and compares the two. Own code, written
; from the control sequences' definition (ECMA-48) and the usual behaviour of ANSI.SYS: a row
; that is full goes on in the next one at once.

        .export AnsiInit, AnsiByte, AnsiColour

        .import PetInit, PetRow, Row, Blank, Down, Right, Clear, Cleared
        .import curX, curY, colour, last, reverse
        .importzp cp, kp
        .import CellOut, BellOut
        .import RowGone                 ; row 0 goes up off the screen now
        .import PageGone
        .import AnswerOut               ; A = a byte for the board

ROWS            = 25
PARAMS          = 16                    ; numbers in one sequence, the rest is left out
ESC             = $1B
GREY            = $70                   ; the colours at the start: light grey on black
BRIGHT          = 8

        .segment "BSS"

state:          .res 1                  ; 0: text, 1: after ESC, 2: in a sequence
params:         .res PARAMS
count:          .res 1                  ; the one that comes (0 up)
private:        .res 1                  ; not 0: "?" or the like in it: not for us
ink:            .res 1                  ; 0-7, 8-15 as chosen; the paper
paper:          .res 1
bold:           .res 1                  ; 8 or 0
turned:         .res 1                  ; not 0: ink and paper change places
savedX:         .res 1
savedY:         .res 1
n:              .res 1
at:             .res 1

        .segment "RODATA"

.macro Codes
        Code 'A', CursorUp
        Code 'B', CursorDown
        Code 'C', CursorRight
        Code 'D', CursorLeft
        Code 'E', NextLine
        Code 'F', LineBefore
        Code 'G', Column
        Code 'H', Place
        Code 'f', Place
        Code 'd', Line
        Code 'J', EraseScreen
        Code 'K', EraseRow
        Code 'X', EraseCells
        Code 'P', DeleteCells
        Code '@', InsertCells
        Code 'L', InsertRows
        Code 'M', DeleteRows
        Code 'S', ScrollUp
        Code 'm', Colours
        Code 's', Save
        Code 'u', Restore
        Code 'n', Report
.endmacro
.macro Code c, to
        .byte c
.endmacro
Finals: Codes
FINALS  = * - Finals
.delmacro Code
.macro Code c, to
        .byte <(to - 1)
.endmacro
ToLo:   Codes
.delmacro Code
.macro Code c, to
        .byte >(to - 1)
.endmacro
ToHi:   Codes

        .segment "CODE"

; AnsiInit: an empty screen (the caller has set 80 columns). Destroys A, X, Y.
AnsiInit:
        jsr PageGone                    ; (what stood there, into the session's text)
        jsr PetInit
        lda #0
        sta state
        sta savedX
        sta savedY
        jsr Plain
        jmp Clear

; AnsiColour: colour = ink and paper as they are now.
AnsiColour:
        lda ink
        ora bold
        ldx paper
        ldy turned
        beq :+
        tax                             ; (the paper gets no bold)
        and #BRIGHT
        sta n
        txa
        and #7
        tax
        lda paper
        ora n
:       asl
        asl
        asl
        asl
        sta colour
        txa
        ora colour
        sta colour
        rts

; AnsiByte: A = the next byte. Destroys A, X, Y.
AnsiByte:
        ldx state
        beq @text
        dex
        beq @esc
        jmp Sequence
@esc:   ldx #0
        stx state
        cmp #'['
        bne @r                          ; (another one: the letter after ESC is left out)
        ldx #PARAMS - 1
        lda #0
@clear: sta params,x
        dex
        bpl @clear
        sta count
        sta private
        lda #2
        sta state
@r:     rts
@text:  cmp #' '
        bcs @char
        tax
        lda Controls,x
        beq @r
        bmi @glyph
        cmp #1
        bne :+
        lda #1
        sta state
        rts
:       cmp #2
        bne :+
        lda #0                          ; CR
        sta curX
        rts
:       cmp #3
        bne :+
        jmp Down                        ; LF
:       cmp #4
        bne :+
        lda curX                        ; BS
        beq @r
        dec curX
        rts
:       cmp #5
        bne :+
        lda curX                        ; TAB
        ora #7
        cmp last
        bcs @edge
        adc #1
        sta curX
        rts
@edge:  lda last
        sta curX
        rts
:       cmp #6
        bne :+
        jmp Cleared                     ; FF
:       jmp BellOut
@glyph: txa
@char:  ldy curX
        sta (cp),y
        lda colour
        sta (kp),y
        jsr CellOut
        jmp Right                       ; (at the edge the next row)
; What the bytes below " " do; $80: they are characters.
Controls:       .byte 0, $80, $80, $80, $80, $80, $80, 7, 4, 5, 3, $80, 6, 2, $80, $80
                .byte $80, $80, $80, $80, $80, $80, $80, $80, $80, $80, $80, 1, $80, $80, $80, $80

; Sequence: the byte A after "ESC [".
Sequence:
        cmp #'0'
        bcc @other
        cmp #'9' + 1
        bcc @digit
        cmp #';'
        beq @next
        cmp #'@'
        bcs @final
        inc private                     ; "?", "=", ">", "<", ":"
        rts
@other: cmp #' '
        bcs :+
        cmp #ESC                        ; (a new one; the other codes are lost in it)
        bne @r
        lda #1
        sta state
        rts
:       inc private                     ; a space, "!" ...
@r:     rts
@next:  ldx count
        cpx #PARAMS
        bcs @r
        inc count
        rts
@digit: and #$0F
        sta n
        ldx count
        cpx #PARAMS
        bcs @r
        lda params,x                    ; * 10, 255 at most
        cmp #26
        bcs @most
        asl
        asl
        adc params,x
        asl
        adc n
        bcc :+
@most:  lda #255
:       sta params,x
        rts
@final: ldx #0
        stx state
        ldx private
        bne @r
        ldx #FINALS - 1
@one:   cmp Finals,x
        beq @do
        dex
        bpl @one
        rts
@do:    lda ToHi,x
        pha
        lda ToLo,x
        pha
        rts

; One: A = the first number, 1 for none or 0.
One:    lda params
        bne :+
        lda #1
:       rts

; --- the cursor (it never leaves the screen, and nothing goes up)

CursorUp:
        jsr One
        sta n
        lda curY
        sec
        sbc n
        bcs SetY
        lda #0
SetY:   cmp #ROWS
        bcc :+
        lda #ROWS - 1
:       sta curY
        jmp Row
NextLine:
        lda #0
        sta curX
CursorDown:
        jsr One
        clc
        adc curY
        bcc SetY
        lda #ROWS - 1
        bne SetY
LineBefore:
        lda #0
        sta curX
        beq CursorUp
CursorRight:
        jsr One
        clc
        adc curX
        bcc SetX
        lda last
SetX:   cmp last
        bcc :+
        lda last
:       sta curX
        rts
CursorLeft:
        jsr One
        sta n
        lda curX
        sec
        sbc n
        bcs SetX
        lda #0
        beq SetX
Column: ldx #0
ColumnAt:
        lda params,x                    ; (from 1; 0 is 1)
        beq SetX
        sec
        sbc #1
        jmp SetX
Place:  ldx #1
        jsr ColumnAt
Line:   lda params
        beq SetY
        sec
        sbc #1
        jmp SetY
Save:   lda curX
        sta savedX
        lda curY
        sta savedY
        rts
Restore:
        lda savedX
        sta curX
        lda savedY
        jmp SetY

; Report: 5: "all is well"; 6: where the cursor is.
Report: lda params
        cmp #5
        beq @well
        cmp #6
        bne @r
        jsr @start
        ldx curY
        inx
        txa
        jsr Number
        lda #';'
        jsr AnswerOut
        ldx curX
        inx
        txa
        jsr Number
        lda #'R'
        jmp AnswerOut
@well:  jsr @start
        lda #'0'
        jsr AnswerOut
        lda #'n'
        jmp AnswerOut
@start: lda #ESC
        jsr AnswerOut
        lda #'['
        jmp AnswerOut
@r:     rts
; Number: A (1 to 99) in digits to the board.
Number: ldx #'0'
@ten:   cmp #10
        bcc @last
        sbc #10
        inx
        bne @ten
@last:  ora #'0'
        pha
        cpx #'0'
        beq :+
        txa
        jsr AnswerOut
:       pla
        jmp AnswerOut

; --- erasing: with the colours of now

; Cells: the cells Y to `last` of curY's row empty. CellsTo: up to n.
Cells:  lda last
        sta n
CellsTo:
        lda #' '
        sta (cp),y
        lda colour
        sta (kp),y
        tya
        pha
        jsr CellOut
        pla
        tay
        cpy n
        iny
        bcc CellsTo
        rts

EraseRow:
        lda params
        beq @right
        cmp #2
        beq @all
        bcs EraseR
        lda curX                        ; 1: up to the cursor
        sta n
        ldy #0
        beq CellsTo
@all:   ldy #0
        beq Cells
@right: ldy curX
        jmp Cells
EraseR: rts

EraseScreen:
        lda params
        beq @below
        cmp #2
        bne :+
        jmp Cleared                     ; (and the cursor at the top left, as ANSI.SYS does)
:       bcs EraseR
        jsr EraseRow                    ; 1: up to the cursor
        lda curY
        sta at
        beq EraseR
@above: dec curY
        jsr Row
        ldy #0
        jsr Cells
        lda curY
        bne @above
        beq @back
@below: jsr EraseRow
        lda curY
        sta at
@next:  lda curY
        cmp #ROWS - 1
        bcs @back
        inc curY
        jsr Row
        ldy #0
        jsr Cells
        jmp @next
@back:  lda at
        jmp SetY

EraseCells:
        jsr One
        clc
        adc curX
        bcs @all
        sbc #0                          ; (C is clear: one less)
        cmp last
        bcs @all
        sta n
        ldy curX
        jmp CellsTo
@all:   ldy curX
        jmp Cells

; DeleteCells: the row's rest moves to the cursor, blanks come at its end.
DeleteCells:
        jsr One
        clc
        adc curX
        bcs @all
        cmp last
        beq :+
        bcs @all
:       tax                             ; from
        ldy curX                        ; to
@move:  sty at
        txa
        tay
        lda (cp),y
        pha
        lda (kp),y
        ldy at
        sta (kp),y
        pla
        sta (cp),y
        txa
        pha
        jsr CellOut
        pla
        tax
        ldy at
        iny
        cpx last
        inx
        bcc @move
        jmp Cells
@all:   ldy curX
        jmp Cells

; InsertCells: blanks at the cursor, the rest moves on, off the edge.
InsertCells:
        jsr One
        sta n
        lda last
        sec
        sbc n
        bcc @all                        ; the last one that stays
        cmp curX
        bcc @all
        tax
        ldy last
@move:  sty at
        txa
        tay
        lda (cp),y
        pha
        lda (kp),y
        ldy at
        sta (kp),y
        pla
        sta (cp),y
        txa
        pha
        jsr CellOut
        pla
        tax
        ldy at
        dey
        cpx curX
        beq @blank
        dex
        jmp @move
@blank: sty n
        ldy curX
        jmp CellsTo
@all:   ldy curX
        jmp Cells

; --- whole rows: their numbers in rowAt turn, as when the screen goes up

        .import rowAt

; DeleteRows: the cursor's row goes, those below it move up; ScrollUp: the first row (it goes
; into the session's text).
ScrollUp:
        jsr One
        jsr Rows
@one:   jsr RowGone
        ldx #0
        jsr RowOut
        dec at
        bne @one
        jmp Row
DeleteRows:
        lda #0
        sta curX
        jsr One
        jsr Rows
@one:   ldx curY
        jsr RowOut
        dec at
        bne @one
        jmp Row
; Rows: at = A, ROWS at most.
Rows:   cmp #ROWS
        bcc :+
        lda #ROWS
:       sta at
        rts

; RowOut: row X out, an empty one last; the rows from X on are new.
RowOut: stx n
        lda rowAt,x
        pha
@row:   cpx #ROWS - 1
        bcs @last
        lda rowAt + 1,x
        sta rowAt,x
        inx
        bne @row
@last:  pla
        sta rowAt,x
        txa
        jmp EmptyRow
; InsertRows: an empty row at the cursor, the last one goes.
InsertRows:
        lda #0
        sta curX
        jsr One
        jsr Rows
@one:   lda curY
        sta n
        lda rowAt + ROWS - 1
        pha
        ldx #ROWS - 1
@row:   cpx curY
        beq @is
        lda rowAt - 1,x
        sta rowAt,x
        dex
        bpl @row
@is:    pla
        sta rowAt,x
        txa
        jsr EmptyRow
        dec at
        bne @one
        jmp Row

; EmptyRow: row A empty, and the rows from n on to be drawn anew. Keeps curY.
EmptyRow:
        tax
        jsr PetRow
        jsr Blank
        lda curY
        pha
        lda n
@row:   sta curY
        ldy #0
        jsr CellOut                     ; (its first cell and its last: all between them)
        ldy last
        jsr CellOut
        ldx curY
        inx
        txa
        cmp #ROWS
        bcc @row
        pla
        sta curY
        rts

; --- colours

Plain:  lda #0
        sta bold
        sta turned
        sta paper
        lda #GREY >> 4
        sta ink
        jmp AnsiColour

Colours:
        ldx #0
@one:   stx at
        lda params,x
        jsr @is
        ldx at
        inx
        cpx #PARAMS
        bcs @end
        cpx count
        bcc @one
        beq @one
@end:   jmp AnsiColour
@is:    beq Plain
        cmp #1
        beq @bold
        cmp #7
        beq @turn
        cmp #30
        bcc @not
        cmp #38
        bcc @ink
        beq @more
        cmp #40
        bcc @normal                     ; 39
        cmp #48
        bcc @paper
        beq @more
        cmp #50
        bcc @black                      ; 49
        cmp #90
        bcc @r
        cmp #98
        bcc @brightInk
        cmp #100
        bcc @r
        cmp #108
        bcs @r
        sbc #100 - BRIGHT - 1           ; (C is clear: one more)
        sta paper
        rts
@brightInk:
        sbc #90 - BRIGHT - 1
        sta ink
        rts
@ink:   sbc #30 - 1
        sta ink
        rts
@paper: sbc #40 - 1
        sta paper
        rts
@normal:
        lda #GREY >> 4
        sta ink
        rts
@black: lda #0
        sta paper
        rts
@bold:  lda #BRIGHT
        sta bold
        rts
@turn:  sta turned
        rts
@not:   cmp #2
        beq @thin
        cmp #22
        beq @thin
        cmp #27
        bne @r
        lda #0
        sta turned
        rts
@thin:  lda #0
        sta bold
@r:     rts
; 38 or 48: "5;n": one of 256; "2;r;g;b": the nearest of sixteen.
@more:  pha
        ldx at
        inx
        cpx #PARAMS - 1
        bcs @none
        lda params,x
        inx
        cmp #5
        beq @256
        cmp #2
        bne @none
        cpx #PARAMS - 2
        bcs @none
        lda params + 2,x                ; blue
        jsr OneOf3
        lda params + 1,x
        jsr OneOf3
        lda params,x
        jsr OneOf3
        lda params,x                    ; bright: one of them well over half
        ora params + 1,x
        ora params + 2,x
        inx
        inx
        stx at
        cmp #$C0
        lda n
        and #7
        bcc :+
        ora #BRIGHT
:       jmp @set
@256:   stx at
        lda params,x
        jsr Of256
@set:   tax
        pla
        cmp #48
        beq :+
        stx ink
        rts
:       stx paper
        rts
@none:  pla
        lda #PARAMS                     ; (what follows belongs to it)
        sta at
        rts
; OneOf3: a colour's part A, more than a third of it: a 1 into n from the right.
OneOf3: cmp #$60
        rol n
        rts

; Of256: A = the nearest of the sixteen for one of 256: 0-15 themselves, a cube of 6 x 6 x 6
; (red, green, blue), 24 greys.
Of256:  cmp #16
        bcc @r
        cmp #232
        bcs @grey
        sbc #16 - 1                     ; (C is clear)
        ldx #0
@red:   cmp #36
        bcc :+
        sbc #36
        inx
        bne @red
:       stx redPart
        ldx #0
@green: cmp #6
        bcc :+
        sbc #6
        inx
        bne @green
:       stx greenPart
        sta bluePart
        cmp #2                          ; (of 5)
        rol n
        lda greenPart
        cmp #2
        rol n
        lda redPart
        cmp #2
        rol n
        lda n
        and #7
        ldx #2
@bright:
        ldy redPart,x
        cpy #4
        bcs @is
        dex
        bpl @bright
        rts
@is:    ora #BRIGHT
@r:     rts
@grey:  cmp #232 + 6
        bcc @black
        cmp #232 + 12
        bcc @dark
        cmp #232 + 20
        bcc @light
        lda #15
        rts
@black: lda #0
        rts
@dark:  lda #8
        rts
@light: lda #7
        rts

        .segment "BSS"

redPart:           .res 1
greenPart:         .res 1
bluePart:          .res 1
