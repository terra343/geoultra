; GUru: a PETSCII screen of 40 x 25 (or 80 x 25: cols) (docs/design/GURU.md "The PETSCII screen"):
; what a bulletin board sends, a byte at a time, as characters and colours in two
; tables, the way the C64's own screen editor would show it. It draws nothing: the
; caller is told what changed (CellOut, ScrollOut, ClearOut, CaseOut, BellOut).
; tests/guru/pet.py is the same in Python and compares the two. Own code, written from
; the documented control codes and the behaviour of the C64's screen.

        .export PetInit, PetCols, PetWidth, cols, last, PetByte, PetRow, cp, kp, chars, colours, rowAt, curX, curY, colour, reverse, lower

        .export Row, Blank, Down, Right, Clear, Cleared        ; ansi.s

        .import CellOut                 ; the cell at curY, column Y changed
        .import ScrollOut               ; all one row up, the last one empty
        .import ClearOut                ; all empty
        .import CaseOut                 ; `lower` changed: other letters
        .import BellOut                 ; (each may destroy A, X, Y)
        .import RowGone                 ; row 0 goes up off the screen now
        .import PageGone                ; the board clears the screen now (both: before it happens;
                                        ; they may destroy cp and kp, too)

STRIDE          = 80                    ; a stored row, whatever `cols` is
ROWS            = 25
SPACE           = $20                   ; as a screen code

        .segment "ZEROPAGE" : zeropage

cp:     .res 2                          ; curY's row in chars
kp:     .res 2                          ; and in colours

        .segment "BSS"

cols:           .res 1                  ; 40, or 80
last:           .res 1                  ; cols - 1
chars:          .res STRIDE * ROWS        ; screen codes, bit 7: reversed
colours:        .res STRIDE * ROWS        ; 0-15 (both by stored rows: rowAt)
curX:           .res 1
curY:           .res 1
colour:         .res 1
reverse:        .res 1                  ; $80: on
lower:          .res 1                  ; $80: the character set with small letters
rowAt:          .res ROWS               ; the screen's rows, which of the stored ones each is: a
                                        ; scroll turns this list and moves no characters

        .segment "RODATA"

RowLo:  .repeat ROWS, I
        .byte <(STRIDE * I)
        .endrepeat
RowHi:  .repeat ROWS, I
        .byte >(STRIDE * I)
        .endrepeat

; The codes of the colours 0-15, then the others with their routines.
Colours:        .byte $90, $05, $1C, $9F, $9C, $1E, $1F, $9E, $81, $95, $96, $97, $98, $99, $9A, $9B
.macro Codes
        Code $0D, Return
        Code $8D, Return
        Code $11, Down
        Code $91, Up
        Code $1D, Right
        Code $9D, Left
        Code $13, Home
        Code $93, Cleared
        Code $14, Delete
        Code $94, Insert
        Code $12, RevOn
        Code $92, RevOff
        Code $0E, Small
        Code $8E, Capitals
        Code $07, BellOut
.endmacro
.macro Code n, to
        .byte n
.endmacro
Others: Codes
OTHERS  = * - Others
.delmacro Code
.macro Code n, to
        .byte <(to - 1)
.endmacro
ToLo:   Codes
.delmacro Code
.macro Code n, to
        .byte >(to - 1)
.endmacro
ToHi:   Codes

        .segment "CODE"

; PetCols: A = 40 or 80 columns from now on; PetInit has to follow.
PetCols:                                ; (A = the last one)
        sta cols
        sta last
        dec last
        lda last
        rts

; PetWidth: A = 40 or 80 columns, what stands there stays: the columns from 40 on begin empty.
; Destroys A, X, Y.
PetWidth:
        jsr PetCols
        cmp #STRIDE - 1
        bne @cut
        ldx #ROWS - 1
@row:   txa
        pha
        jsr PetRow
        ldy #STRIDE - 1
@cell:  lda #SPACE
        sta (cp),y
        lda colour
        sta (kp),y
        dey
        cpy #STRIDE / 2
        bcs @cell
        pla
        tax
        dex
        bpl @row
@cut:   lda last
        cmp curX
        bcs :+
        sta curX
:       jsr Row
        jmp CaseOut                     ; (all of it to be drawn)

; PetInit: an empty screen, light blue as after a C64's start, capitals and
; graphics. Destroys A, X, Y.
PetInit:
        lda #14
        sta colour
        lda #0
        sta reverse
        sta lower
        ldx #ROWS - 1
@at:    txa
        sta rowAt,x
        dex
        bpl @at
        bmi Clear
Cleared:
        jsr PageGone
; Clear: all empty, the cursor at the top left.
Clear:  ldx #ROWS - 1
@row:   stx curY
        jsr Row
        jsr Blank
        ldx curY
        dex
        bpl @row
        jsr ClearOut
Home:   lda #0
        sta curX
        sta curY
; Row: cp, kp = row curY; PetRow: row X. Destroys A, X.
Row:    ldx curY
PetRow: lda rowAt,x
        tax
        lda RowLo,x
        clc
        adc #<chars
        sta cp
        lda RowHi,x
        adc #>chars
        sta cp + 1
        lda RowLo,x
        clc
        adc #<colours
        sta kp
        lda RowHi,x
        adc #>colours
        sta kp + 1
        rts

; Blank: the row at cp, kp empty. Destroys A, Y.
Blank:  ldy last
@cell:  lda #SPACE
        sta (cp),y
        lda colour
        sta (kp),y
        dey
        bpl @cell
        rts

; PetByte: A = the next byte. Destroys A, X, Y.
PetByte:
        cmp #$20
        bcc @code
        cmp #$80
        bcc @char
        cmp #$A0
        bcs @char
@code:  ldx #15
@col:   cmp Colours,x
        beq @isCol
        dex
        bpl @col
        ldx #OTHERS - 1
@other: cmp Others,x
        beq @do
        dex
        bpl @other
        rts                             ; (none a screen knows)
@isCol: stx colour
        rts
@do:    lda ToHi,x
        pha
        lda ToLo,x
        pha
        rts

@char:  jsr ScreenCode
        ora reverse
        ldy curX
        sta (cp),y
        lda colour
        sta (kp),y
        jsr CellOut

; Right: the cursor one on, at the edge to the next row.
Right:  inc curX
        lda curX
        cmp cols
        bcc Done
NewRow: lda #0
        sta curX
; Down: a row down, at the last one the screen goes up.
Down:   lda curY
        cmp #ROWS - 1
        bcs Scroll
        inc curY
        jmp Row
Done:   rts

; Return: the next row's start; reversed is off then.
Return: lda #0
        sta reverse
        beq NewRow

Up:     lda curY
        beq Done
        dec curY
        jmp Row

; Left: one back, from a row's start to the end of the one above.
Left:   lda curX
        beq @above
        dec curX
        rts
@above: lda curY
        beq Done
        lda last
        sta curX
        bne Up

RevOn:  lda #$80
        sta reverse
        rts
RevOff: lda #0
        sta reverse
        rts

Small:  lda #$80
        bne Case
Capitals:
        lda #0
Case:   cmp lower
        beq Done
        sta lower
        jmp CaseOut

; Scroll: rows 1 to 24 one up, the last one empty; the cursor stays there.
Scroll: jsr RowGone
        lda rowAt                       ; (the first one is the new last)
        pha
        ldx #0
@row:   lda rowAt + 1,x
        sta rowAt,x
        inx
        cpx #ROWS - 1
        bne @row
        pla
        sta rowAt + ROWS - 1
        jsr Row                         ; (curY is the last)
        jsr Blank
        jmp ScrollOut

; Delete: the character before the cursor goes, the rest of the row moves up to it;
; at a row's start the last one of the row above is made empty.
Delete: lda curX
        bne @in
        lda curY
        beq @r
        jsr Left
        ldy curX
        jmp @blank
@in:    dec curX
        ldy curX
@move:  cpy last
        bcs @blank
        iny
        lda (cp),y
        tax
        lda (kp),y
        dey
        sta (kp),y
        txa
        sta (cp),y
        tya
        pha
        jsr CellOut
        pla
        tay
        iny
        bne @move
@blank: lda #SPACE
        sta (cp),y
        lda colour
        sta (kp),y
        jmp CellOut
@r:     rts

; Insert: room at the cursor, when the row's last cell is empty.
Insert: ldy last
        lda (cp),y
        cmp #SPACE
        bne @r
@move:  cpy curX
        beq @room
        dey
        lda (cp),y
        tax
        lda (kp),y
        iny
        sta (kp),y
        txa
        sta (cp),y
        tya
        pha
        jsr CellOut
        pla
        tay
        dey
        bpl @move                       ; (always)
@room:  lda #SPACE
        sta (cp),y
        lda colour
        sta (kp),y
        jmp CellOut
@r:     rts

; ScreenCode: A = a character's code ($20-$7F, $A0-$FF): its screen code. Keeps X, Y.
ScreenCode:
        cmp #$FF                        ; pi
        beq @pi
        cmp #$C0
        bcs @c0
        cmp #$80
        bcs @a0
        cmp #$60
        bcs @60
        cmp #$40
        bcc @r
        and #$1F                        ; $40-$5F: 0-$1F
@r:     rts
@60:    and #$DF                        ; $60-$7F: $40-$5F
        rts
@a0:    and #$7F                        ; $A0-$BF: $60-$7F
        ora #$40
        rts
@c0:    and #$7F                        ; $C0-$FE: $40-$7E
        rts
@pi:    lda #$5E
        rts
