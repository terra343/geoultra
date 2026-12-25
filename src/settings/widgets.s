; GeoUltra Settings: buttons inside a page (docs/design/SETTINGS.md): a framed
; box with its label centred by its measured width, and the test whether
; a click is on it. A page's overlay holds its buttons' records and
; hands them over (ButtonDraw, OnButton). Also the texts by number
; (docs/design/LOCALISATION.md) where PutString alone is not enough:
; measured (TextWidth), filled in (Phrase), broken into lines (Notes).
; Own design and code.
;
; A button's record: .word x; .byte top y, width; .addr label (BTN_*).
; A label wider than its button in some language: the button grows with
; it, to the right, or to the left at the page's edge (Box).

        .include "geos.inc"
        .include "settings.inc"
        .include "texts.inc"

        .export ButtonDraw, OnButton, TextWidth, Text, textBuf
        .export Phrase, phraseBuf, Arg, Notes

GU_TEXT         = $C0EB         ; the info block's guText (gettext.s)
TEXT_ROOM       = 192           ; textBuf: a note of three texts (63 bytes each,
                                ; mktexts.py), two spaces and a zero
PHRASE_LEN      = 62            ; phraseBuf: a text with its words filled in

BTN_X           = 0
BTN_Y           = 2
BTN_W           = 3
BTN_LABEL       = 4
BTN_H           = 12            ; its height
BTN_BASE        = 8             ; the label's baseline below its top (its
                                ; cells end above the frame's bottom line)
BTN_PAD         = 4             ; a button is at least this much wider
                                ; than its label
BTN_RIGHT       = SCREEN_RIGHT - 1 ; and ends here at the latest

.if COLS80
        .import UnitsUp, Pixels
        .export noteHi
.endif
        .segment "ZEROPAGE"

bp:             .res 2          ; the button's record
wp:             .res 2          ; Phrase: a word filled in; Notes: a line
np:             .res 2          ; Notes: the table

        .segment "CODE"

; ButtonDraw: A/X = a button's record: cleared, framed, its label in it.
ButtonDraw:
        jsr Box                 ; r2-r4 = its box, bw its width
        lda #0
        jsr SetPattern
        jsr Rectangle
        lda #$FF
        jsr FrameRectangle
        jsr Label               ; r0 = the label, A its width
        sta tw
        lda bw                  ; x = its x + (width - the label's) / 2
        sec
        sbc tw
        lsr a
        clc
        adc r3L
        sta r11L
        lda r3H
        adc #0
        sta r11H
        ldy #BTN_Y
        lda (bp),y
        clc
        adc #BTN_BASE
        sta r1H
        jmp PutString

; Label: r0 = the label of the button at bp, A = its width.
Label:  ldy #BTN_LABEL
        lda (bp),y
        sta r0L
        iny
        lda (bp),y
        sta r0H
        jmp TextWidth

; OnButton: A/X = a button's record: C clear when the pointer is on it.
OnButton:
        jsr Box
        lda mouseYPos
        cmp r2L
        bcc @no
        lda r2H
        cmp mouseYPos
        bcc @no
        lda mouseXPos+1         ; x >= r3
        cmp r3H
        bcc @no
        bne :+
        lda mouseXPos
        cmp r3L
        bcc @no
:       lda r4H                 ; x <= r4
        cmp mouseXPos+1
        bcc @no
        bne @yes
        lda r4L
        cmp mouseXPos
        bcc @no
@yes:   clc
        rts
@no:    sec
        rts

; Box: bp = A/X; r2-r4 = the button's box, bw its width (the record's, or
; more when its label needs it). Destroys A, X, Y, r0.
Box:    sta bp
        stx bp+1
        jsr Label
        clc
        adc #BTN_PAD
        ldy #BTN_W
        cmp (bp),y
        bcs :+
        lda (bp),y
:       sta bw
        ldy #BTN_Y
        lda (bp),y
        sta r2L
        clc
        adc #BTN_H - 1
        sta r2H
        ldy #BTN_X
        lda (bp),y
        sta r3L
        iny
        lda (bp),y
        sta r3H
        ldx bw                  ; r4 = x + width - 1
        dex
        txa
        clc
        adc r3L
        sta r4L
        lda r3H
        adc #0
        sta r4H
        lda #<BTN_RIGHT         ; past the edge: moved left
        cmp r4L
        lda #>BTN_RIGHT
        sbc r4H
        bcs @end
        lda #<BTN_RIGHT
        sta r4L
        lda #>BTN_RIGHT
        sta r4H
        txa                     ; r3 = r4 - (width - 1)
        eor #$FF
        sec
        adc r4L
        sta r3L
        lda r4H
        sbc #0
        sta r3H
@end:   rts

; --- texts by number

; Text: text number A/X (T_*) to textBuf (the kernal's gettext.s; cut at
; TEXT_ROOM); r0 = textBuf. Destroys A, X, Y; r2 kept.
Text:   ldy #<textBuf
        sty r0L
        ldy #>textBuf
        sty r0H
        ldy r2L
        sty keep
        ldy #TEXT_ROOM
        sty r2L
        jsr @get
        ldy keep
        sty r2L
        rts
@get:   jmp (GU_TEXT)

; TextWidth: A = the width of the text at r0 in the system font (at most
; 255): zero-ended, or a text number (TX_BASE + T_*, then textBuf holds
; it after). Bold, between BOLDON and PLAINTEXT, a pixel more a letter.
; Destroys X, Y.
TextWidth:
        lda r0L
        pha
        lda r0H
        pha
        and #$F8                ; (TX_BASE's eight pages: a number)
        cmp #>TX_BASE
        bne :+
        lda r0H
        and #7
        tax
        lda r0L
        jsr Text
:       lda #0
        sta tw
        sta bold
.if COLS80
        sta twH                 ; (pixels, 16 bits)
.endif
        tay
@ch:    lda (r0),y
        beq @end
        sty ty
        ldx #1
        cmp #BOLDON
        beq @style
        dex
        cmp #PLAINTEXT
        beq @style
        jsr GetCharWidth
        clc
        adc bold
        adc tw
        sta tw
.if COLS80
        bcc :+
        inc twH
:
.endif
@next:  ldy ty
        iny
        bne @ch
@style: stx bold
        jmp @next
@end:   pla
        sta r0H
        pla
        sta r0L
.if COLS80
        lda tw
        ldx twH
        jmp UnitsUp             ; (wide.s: its units, rounded up)
.else
        lda tw
        rts
.endif

; Arg: the zero-ended word at A/Y goes in for %1 (X = 0), %2 (2) or %3
; (4) of the next Phrase. Destroys A.
Arg:    sta phArg,x
        tya
        sta phArg + 1,x
        rts

; Phrase: text number A/X (T_*) to phraseBuf, the words set with Arg in
; place of its %1, %2, %3 (in any order, as the language wants them); cut
; at PHRASE_LEN. Returns r0 and A/X = phraseBuf. Destroys Y, textBuf.
Phrase: jsr Text
        ldx #0
        ldy #0
@ch:    lda textBuf,y
        beq @end
        iny
        cmp #'%'
        beq @word
        jsr @put
        jmp @ch
@word:  lda textBuf,y           ; its digit: 1-3
        iny
        sty ty
        and #3
        asl a
        tay
        lda phArg - 2,y
        sta wp
        lda phArg - 1,y
        sta wp+1
        ldy #0
@w:     lda (wp),y
        beq :+
        jsr @put
        iny
        bne @w
:       ldy ty
        jmp @ch
@end:   sta phraseBuf,x
        lda #<phraseBuf
        sta r0L
        ldx #>phraseBuf
        stx r0H
        rts
@put:   cpx #PHRASE_LEN - 1
        bcs :+
        sta phraseBuf,x
        inx
:       rts

; Notes: A/X = a table of notes, each broken into lines at its words:
;   .byte x, first line's baseline, line pitch, more space before each
;   further note; then per note .byte width; .word T_* (0: the one in
;   phraseBuf); a zero ends it.
; A sentence longer than a text may be (63 bytes, mktexts.py): .word
; NOTE_MORE | T_*, then .word of the next part: put together with a space
; before the lines are made, so a language divides it where it likes.
; For a page's notes and (DB_USR_ROUT) a dialogue box's text. Destroys A,
; X, Y, r0-r13, textBuf.
Notes:  sta np
        stx np+1
        ldy #1
        lda (np),y
        sta lineY
        ldy #4
@note:  lda (np),y
        bne :+
        rts
:       sta noteW
.if COLS80
        tya
        pha
        lda noteW               ; (its pixels)
        ldx #0
        jsr Pixels
        sta noteW
        stx noteWH
        pla
        tay
.endif
        iny
        ldx #0                  ; the note to textBuf, part by part
@part:  stx lastSp                 ; (this part's place in it)
        lda (np),y
        pha
        iny
        lda (np),y
        sta more                ; (bit 7: NOTE_MORE)
        iny
        sty noteAt
        and #>(NOTE_MORE - 1)
        tax
        pla
        jsr @fetch
        bit more
        bpl @all
        lda #' '
        sta textBuf,x
        inx
        ldy noteAt
        bne @part
@all:   lda #<textBuf
        sta wp
        lda #>textBuf
        sta wp+1
@line:  ldy #0                  ; a line: to the last space that fits
        sty tw
.if COLS80
        sty twH
.endif
        sty lastSp
@ch:    lda (wp),y
        beq @last
        cmp #' '
        bne :+
        sty lastSp
:       sty ty
        jsr GetCharWidth
        ldy ty
.if COLS80
        clc
        adc tw
        sta tw
        bcc :+
        inc twH
:       lda noteW
        cmp tw
        lda noteWH
        sbc twH
        bcc @break
.else
        clc
        adc tw
        bcs @break
        sta tw
        cmp noteW
        beq @more
        bcs @break
.endif
@more:  iny
        bne @ch
@break: ldy lastSp                 ; (a word wider than the line: goes on)
        beq @more1
        lda #0
        sta (wp),y
        iny
        sty ty
        jsr @draw
        lda wp                  ; the next line after the space
        clc
        adc ty
        sta wp
        bcc @line
        inc wp+1
        bne @line
@more1: ldy ty
        jmp @more
@last:  jsr @draw
        ldy #3                  ; the space before the next note
        lda lineY
        clc
        adc (np),y
        sta lineY
        ldy noteAt
        jmp @note
@fetch: cpx #0                  ; text number A/X (0: phraseBuf) to textBuf
        beq @made               ; + lastSp; X = its end there
        pha
        lda lastSp
        clc
        adc #<textBuf
        sta r0L
        lda #0
        adc #>textBuf
        sta r0H
        lda #TEXT_ROOM
        sec
        sbc lastSp
        sta r2L
        pla
        jsr @get
        ldx lastSp
:       lda textBuf,x
        beq @got
        inx
        bne :-
@made:  ldx lastSp
        tay                     ; (A 0 too)
:       lda phraseBuf,y
        sta textBuf,x
        beq @got
        inx
        iny
        bne :-
@got:   rts
@get:   jmp (GU_TEXT)
@draw:  lda wp                  ; the line at wp, the next baseline
        sta r0L
        lda wp+1
        sta r0H
        ldy #0
        lda (np),y
        sta r11L
.if COLS80
        lda noteHi              ; (the help panel's x are beyond 255)
        sta r11H
.else
        sty r11H
.endif
        lda lineY
        sta r1H
        ldy #2
        clc
        adc (np),y
        sta lineY
        jmp PutString

        .segment "BSS"

.if COLS80
twH:            .res 1
noteWH:         .res 1
noteHi:         .res 1          ; Notes: the x's high byte (0 but in help.s)
.endif
tw:             .res 1          ; TextWidth, Notes: the width so far
ty:             .res 1
bw:             .res 1          ; Box: the button's width
bold:           .res 1          ; TextWidth: 1 between BOLDON and PLAINTEXT
keep:           .res 1          ; Text: r2L
noteW:          .res 1          ; Notes: a note's width,
noteAt:         .res 1          ; the next one's place in the table,
lineY:          .res 1          ; the next line's baseline,
lastSp:         .res 1          ; the last space's place in the line
more:           .res 1          ; bit 7: the note goes on (NOTE_MORE)
phArg:          .res 6          ; Phrase: where its words are (Arg)
phraseBuf:      .res PHRASE_LEN

        .segment "SPARE"        ; ($7F40-$7FFF, settings.cfg)

textBuf:        .res TEXT_ROOM  ; a text by its number (Text)
