; GUru: a board's 80 columns in ANSI on a bitmap of 320 dots (docs/design/GURU.md "ANSI"): letters of
; 4 x 8 dots, two in a cell of 8 x 8, which has one colour for ink and one for paper. What a
; letter really shows decides: a blank only its paper, a full block only its ink. So two of
; them, or one of them beside a letter, mostly come out right, by turning dots round; when both
; need two colours and other ones, the left one's count. Own code.

        .include "geos.inc"
        .include "guru.inc"

        .import PetRow, PcNarrow, font
        .importzp bp, vp, cp, kp
        .export Font48, Row48

BLOCK           = $DB

        .segment "ZEROPAGE" : zeropage

lc:     .res 1                  ; the left letter, the right one
rc:     .res 1
lk:     .res 1                  ; their colours: ink, paper
rk:     .res 1
landm:  .res 1                  ; what stays of the left one's dots ($F0 or 0), what is turned
lturn:  .res 1
randm:  .res 1                  ; the right one's ($0F or 0)
rturn:  .res 1
dots:   .res 1
np:     .res 2

        .segment "BSS"

cell:           .res 1
lastCell:       .res 1
n:              .res 1

        .segment "RODATA"

; ANSI's sixteen as the VIC's nearest, as paper. (Cyan is light blue here, so that bright
; cyan on it shows.)
Papers: .byte 0, 2, 5, 9, 6, 4, 14, 15, 12, 10, 13, 7, 14, 10, 3, 1
Inks48: .byte $00, $20, $50, $90, $60, $40, $E0, $F0, $C0, $A0, $D0, $70, $E0, $A0, $30, $10

        .segment "CODE"

; Font48: `font` = the PC's characters at 4 x 8: the first dot rows of all 256, then the second ones;
; each row twice in its byte. Destroys A, X, Y.
Font48: LoadW np, PcNarrow
        ldx #0
@ch:    ldy #0
        .repeat 4, I
        lda (np),y
        jsr Both
        sta font + $200 * I,x
        lda (np),y
        asl
        asl
        asl
        asl
        jsr Both
        sta font + $200 * I + $100,x
        iny
        .endrepeat
        lda np
        clc
        adc #4
        sta np
        bcc :+
        inc np + 1
:       inx
        bne @ch
        rts
; Both: A's high half in both halves.
Both:   and #$F0
        sta dots
        lsr
        lsr
        lsr
        lsr
        ora dots
        rts

; Shows: Y = a cell of 80: A = its colours as far as they show: twice the same for a blank or a block;
; X = its letter.
Shows:  lda (cp),y
        tax
        beq @blank
        cmp #' '
        beq @blank
        cmp #$FF
        beq @blank
        cmp #BLOCK
        beq @block
        lda (kp),y
        rts
@blank: lda (kp),y
        and #$0F
        sta dots
        asl
        asl
        asl
        asl
        ora dots
        rts
@block: lda (kp),y
        and #$F0
        jmp Both

; Row48: the cells A to Y (of 80) of the row that bp and vp (its start) and cp, kp belong to.
Row48:  lsr
        sta cell
        tya
        lsr
        sta lastCell
        lda cell                ; bp + 8 * cell
        asl
        asl
        asl
        bcc :+
        inc bp + 1
        clc
:       adc bp
        sta bp
        bcc @cell
        inc bp + 1
@cell:  lda cell
        asl
        tay
        jsr Shows
        stx lc
        sta lk
        iny
        jsr Shows
        stx rc
        sta rk
        lda #$F0
        sta landm
        lda #$0F
        sta randm
        lda #0
        sta lturn
        sta rturn
        lda lk
        cmp rk
        beq @colour             ; (the same: most of them)
        jsr One
        beq @left
        lda rk                  ; the left one needs two: does the right one fit?
        jsr One
        beq @rightOne
        lda lk                  ; both need two: turned round, if that is right
        and #$0F
        sta n
        lda rk
        lsr
        lsr
        lsr
        lsr
        cmp n                   ; its ink is the left one's paper, or the other way round
        beq @turn
        lda lk
        lsr
        lsr
        lsr
        lsr
        sta n
        lda rk
        and #$0F
        cmp n
        bne @lk
@turn:  lda #$0F
        sta rturn
@lk:    lda lk
        jmp @colour
@rightOne:
        lda #0                  ; one colour: all ink, or all paper
        sta randm
        lda rk
        eor lk
        and #$F0
        bne @lk
        lda #$0F
        sta rturn
        bne @lk                 ; (always)
@left:  lda #0
        sta landm
        lda rk
        jsr One
        beq @two
        eor lk                  ; (A = rk)
        and #$F0
        bne @rk
        lda #$F0
        sta lturn
@rk:    lda rk
        jmp @colour
@two:   lda #0                  ; one and one: the left paper, the right ink
        sta randm
        lda #$0F
        sta rturn
        lda lk
        and #$0F
        sta n
        lda rk
        and #$F0
        ora n
@colour:
        sta n
        and #$0F
        tax
        lda Papers,x
        sta dots
        lda n
        lsr
        lsr
        lsr
        lsr
        tax
        lda Inks48,x
        ora dots
        ldy cell
        sta (vp),y
        ldy #0
        .repeat 8, I
        ldx lc
        lda font + $100 * I,x
        and landm
        eor lturn
        sta dots
        ldx rc
        lda font + $100 * I,x
        and randm
        eor rturn
        ora dots
        sta (bp),y
    .if I < 7
        iny
    .endif
        .endrepeat
        lda bp
        clc
        adc #8
        sta bp
        bcc :+
        inc bp + 1
:       lda cell
        inc cell
        cmp lastCell
        bcs :+
        jmp @cell
:       rts

; One: A = two colours: Z set: they are one and the same. Keeps A.
One:    pha
        lsr
        lsr
        lsr
        lsr
        sta n
        pla
        pha
        and #$0F
        eor n
        tax
        pla
        cpx #0
        rts
