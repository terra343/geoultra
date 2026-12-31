; GUru: the PETSCII screen (pet.s) drawn into the bitmap of 40 columns (draw80.s: the
; C128's 80-column screen), in the machine's
; own characters, read from its ROM at the start (docs/design/GURU.md "Drawing").
; What a board sends changes pet.s's tables only; here is kept which cells changed, and
; Flush brings all of it on the screen at once: many rows that went up are one move.
; Own code.

        .include "geos.inc"
        .include "guru.inc"

        .import PetRow, curX, curY, lower, last
        .import ansi, Pet80, fPc80, fFont48, Row48
        .exportzp bp, vp
        .export FontPet, FontPc
        .import Init80, Row80, MoveUp80, Turn80, Bar80, Border80
        .export RomToSrc, wide, font, shownX, shownY, shown
        .importzp cp, kp
        .export DrawInit, DrawAll, DrawRows, KeepLeft, BarColours, Flush, CursorOff, Blink, Border
        .export CellOut, ScrollOut, ClearOut, CaseOut

BITMAP          = $A000
CARDS           = $8C00         ; a colour byte for each cell
BORDER          = $D020
MoveData        = $C17E         ; GEOS jump table
graphMode       = $3F           ; GEOS 128
CHAR_ROM        = $D000         ; the capitals' characters; the small letters' 2 KB on
CHAR_IN         = $33           ; the processor port: with the character ROM (C64)
CHAR_IN128      = $4F           ; the MMU: bank 1, the character ROM at $D000
SRC             = $6000         ; draw80.s
CLEAN           = $FF           ; dirtyL: nothing changed in the row
PAPER           = 0             ; black
BAR             = $0F           ; the menus: black on light grey

        .segment "ZEROPAGE" : zeropage

bp:     .res 2                  ; in the bitmap
fp:     .res 2                  ; a character's dots
vp:     .res 2                  ; the row's colour bytes
mask:   .res 1                  ; $FF: reversed

        .segment "BSS"

wide:           .res 1          ; $80: the C128's 80-column screen
        .segment "FONT"

font:           .res 2 * 128 * 8        ; (80 columns: by dot lines)

        .segment "BSS"

dirtyL:         .res ROWS       ; the cells that changed: the first and
dirtyR:         .res ROWS       ; the last of each row
scrolls:        .res 1          ; rows gone up since the last Flush
shown:          .res 1          ; not 0: the cursor is on the screen, at
shownX:         .res 1
shownY:         .res 1
blinkOn:        .res 1          ; not 0: it is to be
row:            .res 1
col:            .res 1

        .segment "RODATA"

RowLo:  .repeat ROWS, I
        .byte <(BITMAP + 320 * I)
        .endrepeat
RowHi:  .repeat ROWS, I
        .byte >(BITMAP + 320 * I)
        .endrepeat
CardLo: .repeat ROWS + 1, I
        .byte <(CARDS + COLS * I)
        .endrepeat
CardHi: .repeat ROWS + 1, I
        .byte >(CARDS + COLS * I)
        .endrepeat

        .segment "CODE"

; DrawInit: the characters from the ROM.
DrawInit:
        lda #0
        sta scrolls
        sta shown
        sta blinkOn
        sta ansi
        lda graphMode
        and C128_KIND
        and #$80
        sta wide
        LoadW bp, CHAR_ROM
        LoadW fp, font
        lda wide
        beq RomTo
        jsr RomToSrc
        jmp Init80

; RomToSrc: the machine's characters at SRC. RomTo: at fp.
RomToSrc:
        LoadW bp, CHAR_ROM
        LoadW fp, SRC
RomTo:  ldx #4                  ; the first 1 KB of each set: the other half is the same
        jsr @some               ; reversed
        LoadW bp, CHAR_ROM + $800
        ldx #4
@some:  php
        sei
        bit C128_KIND
        bpl @c64
        lda MMU_CONFIG
        pha
        lda #CHAR_IN128
        sta MMU_CONFIG
        jsr @copy
        pla
        sta MMU_CONFIG
        plp
        rts
@c64:   lda CPU_PORT
        pha
        lda #CHAR_IN
        sta CPU_PORT
        jsr @copy
        pla
        sta CPU_PORT
        plp
        rts
@copy:  ldy #0
@byte:  lda (bp),y
        sta (fp),y
        iny
        bne @byte
        inc bp + 1
        inc fp + 1
        dex
        bne @byte
        rts

; FontPet: the machine's characters again. FontPc: the PC's. SRC is used, so the address book's text there
; is gone. Destroy A, X, Y.
FontPet:
        lda #0
        sta ansi
        bit wide
        bpl :+
        jmp Pet80
:       LoadW bp, CHAR_ROM
        LoadW fp, font
        jmp RomTo
FontPc: lda #1
        sta ansi
        bit wide
        bpl :+
        jmp fPc80
:       jmp fFont48

; Border: the border's colour A. Keeps X, Y in 40 columns.
Border: bit wide
        bpl :+
        jmp Border80
:       php
        sei
        bit C128_KIND
        bpl @c64
        pha
        lda MMU_CONFIG
        sta mask
        and #$FE
        sta MMU_CONFIG
        pla
        sta BORDER
        lda mask
        sta MMU_CONFIG
        plp
        rts
@c64:   pha
        lda CPU_PORT
        sta mask
        lda #RAM_IO
        sta CPU_PORT
        pla
        sta BORDER
        lda mask
        sta CPU_PORT
        plp
        rts

; --- what pet.s says

; CellOut: the cell Y of row curY. Destroys A, X.
CellOut:
        ldx curY
        lda dirtyL,x
        cmp #CLEAN
        beq @first
        tya
        cmp dirtyL,x
        bcs :+
        sta dirtyL,x
:       cmp dirtyR,x
        bcc @r
        sta dirtyR,x
@r:     rts
@first: tya
        sta dirtyL,x
        sta dirtyR,x
        rts

; ScrollOut: a row up.
ScrollOut:
        ldx #0
@row:   lda dirtyL + 1,x
        sta dirtyL,x
        lda dirtyR + 1,x
        sta dirtyR,x
        inx
        cpx #ROWS - 1
        bcc @row
        lda #0
        sta dirtyL + ROWS - 1
        lda last
        sta dirtyR + ROWS - 1
        lda scrolls
        cmp #ROWS               ; (all are new then)
        bcs :+
        inc scrolls
:       rts

; ClearOut, CaseOut: all of it. DrawAll: too, and whatever lies over it.
DrawAll:
        lda #0
        sta shown
ClearOut:
CaseOut:
        ldx #ROWS - 1
@row:   lda #0
        sta dirtyL,x
        lda last
        sta dirtyR,x
        dex
        bpl @row
        lda #ROWS
        sta scrolls
        rts

; DrawRows: the rows A to X, for something lay over them (24 at most).
DrawRows:
        stx row
        tax
@row:   lda #0
        sta dirtyL,x
        lda last
        sta dirtyR,x
        inx
        cpx row
        bcc @row
        beq @row
        rts

; KeepLeft: in the bar's rows only what is from cell A on.
KeepLeft:
        ldx #1
@row:   cmp dirtyL,x            ; (a row without changes stays so: CLEAN is more)
        bcc :+
        sta dirtyL,x
:       dex
        bpl @row
        rts

; BarColours: the menus' colours in the cells r0H to A of the rows X to Y.
BarColours:
        bit wide
        bpl :+
        jmp Bar80
:
        sta col
        sty row
@row:   lda CardLo,x
        sta vp
        lda CardHi,x
        sta vp + 1
        ldy col
        lda #BAR
@cell:  sta (vp),y
        dey
        bmi :+
        cpy r0H
        bcs @cell
:
        inx
        cpx row
        bcc @row
        beq @row
        rts

; --- on the screen

; Blink: the cursor on or off, by turns. A = 0: off from now on.
Blink:  tax
        beq @set
        lda blinkOn
        eor #1
@set:   sta blinkOn
        rts

; CursorOff: the cursor taken off the screen. CursorOn: put there.
CursorOff:
        lda shown
        beq CursorR
        lda #0
        sta shown
        beq Turn
CursorOn:
        lda curX
        sta shownX
        lda curY
        sta shownY
        inc shown
Turn:   bit wide
        bpl :+
        jmp Turn80
:       ldy #$FF                ; its cell's dots turned
        lda shownX
        ldx ansi
        beq @at
        ldy #$F0                ; (half a cell)
        lsr
        bcc @at
        ldy #$0F
@at:    sty mask
        ldx shownY
        jsr CellAt
        ldy #7
@dot:   lda (bp),y
        eor mask
        sta (bp),y
        dey
        bpl @dot
CursorR:
        rts

; CellAt: bp = cell A of row X.
CellAt: sta bp
        lda #0
        sta bp + 1
        asl bp                  ; (39 * 8: more than a byte)
        asl bp
        asl bp
        rol bp + 1
        lda bp
        clc
        adc RowLo,x
        sta bp
        lda bp + 1
        adc RowHi,x
        sta bp + 1
        rts

; Flush: all that changed on the screen, and the cursor. Destroys r0-r2.
Flush:  lda shown               ; nothing new?
        cmp blinkOn
        bne @go
        lda scrolls
        bne @go
        ldx #ROWS - 1
@any:   lda dirtyL,x
        cmp #CLEAN
        bne @go
        dex
        bpl @any
        lda shown
        beq CursorR
        lda curX
        cmp shownX
        bne @go
        lda curY
        cmp shownY
        beq CursorR
@go:    jsr CursorOff
        ldx scrolls
        beq @rows
        lda #0
        sta scrolls
        cpx #ROWS
        bcs @rows
        jsr MoveUp
@rows:  ldx #0
@row:   stx row
        lda dirtyL,x
        cmp #CLEAN
        beq @next
        jsr DrawRow
        ldx row
        lda #CLEAN
        sta dirtyL,x
@next:  inx
        cpx #ROWS
        bcc @row
        ldx curY                ; (pet.s keeps its row in cp, kp)
        jsr PetRow
        lda blinkOn
        beq :+
        jmp CursorOn
:       rts

; MoveUp: the picture X rows up: the dots, then the colours.
MoveUp: bit wide
        bpl :+
        jmp MoveUp80
:       stx row
        lda RowLo,x
        sta r0L
        lda RowHi,x
        sta r0H
        LoadW r1, BITMAP
        lda #ROWS
        sec
        sbc row
        tax                     ; the rows that stay
        lda RowLo,x
        sec
        sbc #<BITMAP
        sta r2L
        lda RowHi,x
        sbc #>BITMAP
        sta r2H
        jsr MoveData
        ldx row
        lda CardLo,x
        sta r0L
        lda CardHi,x
        sta r0H
        LoadW r1, CARDS
        lda #ROWS
        sec
        sbc row
        tax
        lda CardLo,x
        sec
        sbc #<CARDS
        sta r2L
        lda CardHi,x
        sbc #>CARDS
        sta r2H
        jmp MoveData

; DrawRow: the changed cells of row X.
DrawRow:
        bit wide
        bpl :+
        lda dirtyR,x
        tay
        lda dirtyL,x
        jmp Row80
:       lda CardLo,x
        sta vp
        lda CardHi,x
        sta vp + 1
        lda ansi
        bne @pc
        lda dirtyR,x
        sta @last + 1
        lda dirtyL,x
        sta col
        jsr CellAt
        ldx row
        jsr PetRow              ; cp, kp
@cell:  ldy col
        lda (kp),y
        asl
        asl
        asl
        asl
        ora #PAPER
        sta (vp),y
        lda (cp),y
        ldx #0
        cmp #$80
        bcc :+
        dex
        and #$7F
:       stx mask
        ldx #0                  ; font + 8 * the character, + 1 KB for the small letters
        stx fp + 1
        asl
        asl
        rol fp + 1
        asl
        rol fp + 1
        clc
        adc #<font
        sta fp
        lda fp + 1
        adc #>font
        bit lower
        bpl :+
        clc
        adc #4
:       sta fp + 1
        ldy #7
@dot:   lda (fp),y
        eor mask
        sta (bp),y
        dey
        bpl @dot
        lda bp
        clc
        adc #8
        sta bp
        bcc :+
        inc bp + 1
:       lda col
        inc col
@last:  cmp #0                  ; (its last changed cell)
        bcc @cell
        rts
@pc:    lda RowLo,x             ; 80 letters of 4 dots
        sta bp
        lda RowHi,x
        sta bp + 1
        txa
        pha
        jsr PetRow
        pla
        tax
        lda dirtyR,x
        tay
        lda dirtyL,x
        jmp Row48
