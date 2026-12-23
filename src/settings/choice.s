; GeoUltra Settings: choice rows (docs/design/SETTINGS.md), the widget most
; pages are made of. A row is a label and two or more options, each
; with a box in front; the box of the option in force is filled. The
; option in force comes from the INI text (a section's key; a value not
; known or missing: the row's default); a click on an option sets the
; key in the text (ini.inc IniSet) and marks the settings changed. A
; page's overlay holds its table and hands it over (ChoiceDraw,
; ChoicePress); the table is read while that overlay is in place. Own
; design and code.
;
; Table: .byte rows, then per row (ROW_* offsets):
;   .byte baseline y; .addr label (0: none), section, key; .byte options,
;   default
;   then per option: .word x; .addr text, value (zero-ended; 0: no
;   value, the key taken out: an option meaning "as without the key",
;   which is the row's default then).
; ROW_LIST in the default: the row is a list instead of boxes (the user,
; 2026-12-23: languages, more with the packs; also options too long for a
; line): a field with the option in force and an arrow, all its options at
; the field's x; a click opens the options below it, the next click takes
; one or closes it, and the page is drawn again.

        .include "geos.inc"
        .include "settings.inc"

        .import IniFind, IniSet, IniDel, dirty, NoRoom, DrawPage
        .export ChoiceDraw, ChoicePress, sel

ROW_Y           = 0
ROW_LABEL       = 1
ROW_SECT        = 3
ROW_KEY         = 5
ROW_N           = 7
ROW_DEF         = 8
ROW_OPTS        = 9             ; the options from here, OPT_LEN each
OPT_X           = 0
OPT_TEXT        = 2
OPT_VAL         = 4
OPT_LEN         = 6
ROW_LIST        = $80           ; ROW_DEF: a list
LIST_W          = 100           ; its field: width, height, the text's place
LIST_H          = 13
LIST_DX         = 5
LIST_BELOW      = 3             ; its bottom under the baseline
ITEM_H          = 12            ; an open list's line
ITEM_BASE       = 9             ; its baseline
ROWS_MAX        = 8             ; rows a page has, at most
LABEL_X         = PAGE_LEFT + 2
BOX             = 7             ; a box: 7 x 7 pixels, its bottom on the
TEXT_DX         = 11            ; baseline; the option's text after it

        .segment "ZEROPAGE"

tp:             .res 2          ; the row (RowAt)
op:             .res 2          ; an option (OptAt)

        .segment "CODE"

; ChoiceDraw: A/X = a table: each row's option in force found in the
; INI text, the rows drawn (labels, boxes, texts).
ChoiceDraw:
        jsr Table
        lda #$FF                ; (no list open: the page drawn anew)
        sta openRow
        lda #0
        sta row
@row:   lda row
        cmp rows
        bcs @end
        jsr Current
        jsr RowAt
        ldy #ROW_LABEL          ; the label (0: none)
        lda (tp),y
        sta r0L
        iny
        lda (tp),y
        sta r0H
        beq @texts
        lda #<LABEL_X
        sta r11L
        lda #>LABEL_X
        sta r11H
        jsr Base
        jsr PutString
@texts: jsr IsList
        bpl @plain
        jsr ListDraw
        jmp @next
@plain: lda #0                  ; the options' texts
        sta opt
@text:  lda opt
        jsr OptAt
        bcs @boxes
        ldy #OPT_TEXT
        lda (op),y
        sta r0L
        iny
        lda (op),y
        sta r0H
        jsr OptX                ; r11 = its x + TEXT_DX
        lda r11L
        clc
        adc #TEXT_DX
        sta r11L
        bcc :+
        inc r11H
:       jsr Base
        jsr PutString
        inc opt
        bne @text
@boxes: jsr Boxes
@next:  inc row
        bne @row
@end:   rts

; ChoicePress: A/X = the table; the click at the pointer: on an option
; of a row, that option set (the key in the INI text, the row's boxes
; drawn again). A list: opened; an open one: the option taken, or
; closed. Nothing elsewhere.
ChoicePress:
        jsr Table
        lda openRow
        bmi :+
        jmp ListPress
:       lda #0
        sta row
@row:   lda row
        cmp rows
        bcs @end
        jsr RowAt
        ldy #ROW_Y              ; the row's band: baseline - 9 to + 2
        lda (tp),y
        clc
        adc #2
        cmp mouseYPos
        bcc @next
        sbc #11
        cmp mouseYPos
        bcs @next
        jsr IsList
        bpl :+
        jmp ListOpen
:       lda #0                  ; the option: the last whose x is left of
        sta opt                 ; the pointer
        lda #$FF
        sta hit
@opt:   lda opt
        jsr OptAt
        bcs @set
        ldy #OPT_X + 1          ; its x <= the pointer's?
        lda mouseXPos+1
        cmp (op),y
        bcc @set
        bne :+
        dey
        lda mouseXPos
        cmp (op),y
        bcc @set
:       lda opt
        sta hit
        inc opt
        bne @opt
@set:   lda hit
        bmi @end                ; (left of the first option)
        jmp Pick
@next:  inc row
        bne @row
@end:   rts

; Pick: option `hit` of row `row` (tp) set, unless in force already.
Pick:   lda hit
        ldx row
        cmp sel,x
        bne @choose
        jsr Keys                ; shown already: in force only when its key
        jsr IniFind             ; is in the text (none shows the default,
        bcc @end                ; and Start's Home "first" on the other
@choose:lda hit                 ; device must still be written)
        jmp Choose
@end:   rts

; Choose: option A of row `row` set: the key in the INI text, the boxes
; drawn again, the settings marked changed. A text too long for its
; buffer: NoRoom (settings.s) says so, nothing changes.
Choose: sta opt
        jsr RowAt
        jsr Keys                ; r0 = the section, r1 = the key
        lda opt
        jsr OptAt
        ldy #OPT_VAL
        lda (op),y
        sta r2L
        iny
        lda (op),y
        sta r2H
        bne @set
        jsr IniDel              ; (no value: the key out; none there: fine)
        jmp @done
@set:   jsr IniSet
        bcc @done
        jmp NoRoom
@done:  ldx row
        lda opt
        sta sel,x
        lda #1
        sta dirty
        jsr RowAt
        jsr IsList              ; (a list: its page drawn after the click)
        bpl Boxes1
        rts
Boxes1: jmp Boxes

; IsList: N set when the row at tp is a list. Destroys A, Y.
IsList: ldy #ROW_DEF
        lda (tp),y
        rts

; ListAt: r2-r4 = the field of the list at tp.
ListAt: lda #0
        jsr OptAt
        jsr OptX
        lda r11L
        sta r3L
        clc
        adc #LIST_W - 1
        sta r4L
        lda r11H
        sta r3H
        adc #0
        sta r4H
        jsr Base
        lda r1H
        clc
        adc #LIST_BELOW
        sta r2H
        sec
        sbc #LIST_H - 1
        sta r2L
        rts

; ListDraw: the list of row `row` (tp), closed: its field, the option in
; force, the arrow.
ListDraw:
        jsr ListAt
        jsr Framed
        lda r4L                 ; the arrow: four lines, each two shorter
        sec
        sbc #11
        sta r3L
        lda r4H
        sbc #0
        sta r3H
        lda r3L
        clc
        adc #6
        sta r4L
        lda r3H
        adc #0
        sta r4H
        lda r2L
        clc
        adc #5
        sta liney
@line:  lda liney
        sta r11L
        lda #$FF
        jsr HorizontalLine      ; (r11 lost)
        inc liney
        inc r3L                 ; (x 172 and up: r4 crosses 256, r3 may)
        bne :+
        inc r3H
:       lda r4L
        bne :+
        dec r4H
:       dec r4L
        lda r4L                 ; until they have crossed
        cmp r3L
        lda r4H
        sbc r3H
        bcs @line
        jsr Base
        ldx row
        lda sel,x

; ItemText: option A of the row at tp, its text in the list at baseline r1H.
ItemText:
        jsr OptAt
        ldy #OPT_TEXT
        lda (op),y
        sta r0L
        iny
        lda (op),y
        sta r0H
        jsr OptX
        lda r11L
        clc
        adc #LIST_DX
        sta r11L
        bcc :+
        inc r11H
:       jmp PutString

; Framed: the box r2-r4 cleared, with a frame.
Framed: lda #0
        jsr SetPattern
        jsr Rectangle
        lda #$FF
        jmp FrameRectangle

; ListBelow: r2-r4 = the open list of the row at tp: under its field, a
; line per option.
ListBelow:
        jsr ListAt
        lda r2H
        sta r2L                 ; (the field's bottom line is its top)
        ldy #ROW_N
        lda (tp),y
        tax
        lda r2L
        clc
@item:  adc #ITEM_H
        dex
        bne @item
        adc #1
        sta r2H
        rts

; ListOpen: the options of row `row` (tp) under its field, the one in
; force inverted.
ListOpen:
        lda row
        sta openRow
        jsr ListBelow
        jsr Framed
        lda #0
        sta opt
@item:  lda opt
        jsr OptAt
        bcs @mark
        jsr ItemTop
        clc
        adc #ITEM_BASE
        sta r1H
        lda opt
        jsr ItemText
        inc opt
        bne @item
@mark:  ldx row
        lda sel,x
        sta opt
        jsr ListAt              ; the line of the one in force, inside the
        jsr ItemTop             ; frame
        sta r2L
        clc
        adc #ITEM_H - 1
        sta r2H
        inc r3L
        bne :+
        inc r3H
:       lda r4L
        bne :+
        dec r4H
:       dec r4L
        jmp InvertRectangle

; ItemTop: A = the top of option `opt`'s line in the open list at tp.
; Destroys r1H, X, Y.
ItemTop:
        jsr Base
        lda r1H
        clc
        adc #LIST_BELOW + 1
        ldx opt
        beq @end
@item:  clc
        adc #ITEM_H
        dex
        bne @item
@end:   rts

; ListPress: the click with a list open: the option under the pointer
; set; closed in any case (the page drawn again).
ListPress:
        lda openRow
        sta row
        lda #$FF
        sta openRow
        jsr RowAt
        jsr ListBelow
        inc r2L                 ; (inside the frame)
        dec r2H
        jsr IsMseInRegion
        beq @close
        ldx #0
        lda mouseYPos
        sec
        sbc r2L
@which: cmp #ITEM_H
        bcc @got
        sbc #ITEM_H
        inx
        bne @which
@got:   stx hit
        jsr Pick
@close: jmp DrawPage

; Table: A/X = the table: tbl, rows.
Table:  sta tbl
        stx tbl+1
        sta tp
        stx tp+1
        ldy #0
        lda (tp),y
        cmp #ROWS_MAX + 1
        bcc :+
        lda #ROWS_MAX
:       sta rows
        rts

; RowAt: tp = row `row` (past the ones before it: ROW_OPTS + options
; * OPT_LEN bytes each).
RowAt:  lda tbl
        clc
        adc #1
        sta tp
        lda tbl+1
        adc #0
        sta tp+1
        ldx row
@skip:  dex
        bmi @end
        ldy #ROW_N
        lda (tp),y
        asl a                   ; * OPT_LEN (6): * 2 + * 4
        sta tmp
        asl a
        clc
        adc tmp
        adc #ROW_OPTS
        clc
        adc tp
        sta tp
        bcc @skip
        inc tp+1
        bne @skip
@end:   rts

; OptAt: op = option A of the row at tp; C set when the row has no
; option A.
OptAt:  ldy #ROW_N
        cmp (tp),y
        bcs @end
        sta tmp                 ; op = tp + ROW_OPTS + A * 6
        asl a
        clc
        adc tmp
        asl a
        adc #ROW_OPTS
        clc
        adc tp
        sta op
        lda tp+1
        adc #0
        sta op+1
        clc
@end:   rts

; OptX: r11 = the option at op's x.
OptX:   ldy #OPT_X
        lda (op),y
        sta r11L
        iny
        lda (op),y
        sta r11H
        rts

; Base: r1H = the row at tp's baseline.
Base:   ldy #ROW_Y
        lda (tp),y
        sta r1H
        rts

; Keys: r0 = the row at tp's section, r1 = its key.
Keys:   ldy #ROW_SECT
        lda (tp),y
        sta r0L
        iny
        lda (tp),y
        sta r0H
        ldy #ROW_KEY
        lda (tp),y
        sta r1L
        iny
        lda (tp),y
        sta r1H
        rts

; Current: sel for row `row`: the option whose value the INI text holds
; for its key (any case, a "-" in front left out), else the row's
; default.
Current:
        jsr RowAt
        ldy #ROW_DEF
        lda (tp),y
        and #<~ROW_LIST
        ldx row
        sta sel,x
        jsr Keys
        jsr IniFind             ; (r2 the value, A its length)
        bcs @end
        sta len
        ldy #0                  ; a "-" in front: the same option (the
        lda (r2),y              ; desktop's sort=-date, reversed; a click
        cmp #'-'                ; writes it plain again)
        bne :+
        dec len
        inc r2L
        bne :+
        inc r2H
:       lda #0
        sta opt
@opt:   jsr RowAt               ; (IniFind leaves tp alone; op moves)
        lda opt
        jsr OptAt
        bcs @end
        ldy #OPT_VAL
        lda (op),y
        sta r3L
        iny
        lda (op),y
        sta r3H
        beq @other              ; (no value: never the one in the text)
        jsr Equal
        bcc @found
@other: inc opt
        bne @opt
@found: lda opt
        ldx row
        sta sel,x
@end:   rts

; Equal: C clear when the value at r3 (zero-ended) is the len bytes at
; r2 (any case).
Equal:  ldy #0
@ch:    cpy len
        beq @last
        lda (r3),y
        beq @no                 ; (shorter)
        jsr Lower
        sta tmp
        lda (r2),y
        jsr Lower
        cmp tmp
        bne @no
        iny
        bne @ch
@last:  lda (r3),y              ; (the value must end here too)
        bne @no
        clc
        rts
@no:    sec
        rts

; Lower: A in lower case (ASCII A-Z).
Lower:  cmp #'A'
        bcc :+
        cmp #'Z' + 1
        bcs :+
        ora #$20
:       rts

; Boxes: the row at tp's boxes: each framed, the one in force filled.
Boxes:  lda #0
        sta opt
@opt:   lda opt
        jsr OptAt
        bcs @end
        jsr OptX                ; r3 = x, r4 = x + BOX - 1
        lda r11L
        sta r3L
        clc
        adc #BOX - 1
        sta r4L
        lda r11H
        sta r3H
        adc #0
        sta r4H
        jsr Base                ; r2 = the baseline - BOX + 1 to it
        lda r1H
        sta r2H
        sec
        sbc #BOX - 1
        sta r2L
        lda #0                  ; cleared, framed
        jsr SetPattern
        jsr Rectangle
        lda #$FF
        jsr FrameRectangle
        ldx row                 ; the one in force: filled inside
        lda sel,x
        cmp opt
        bne @next
        inc r2L
        inc r2L
        dec r2H
        dec r2H
        lda r3L                 ; x: + 2 and - 2 (words)
        clc
        adc #2
        sta r3L
        bcc :+
        inc r3H
:       lda r4L
        sec
        sbc #2
        sta r4L
        bcs :+
        dec r4H
:       lda #1
        jsr SetPattern
        jsr Rectangle
@next:  jsr RowAt               ; (Rectangle leaves tp; op again)
        inc opt
        bne @opt
@end:   rts

        .segment "BSS"

tbl:            .res 2          ; the table
rows:           .res 1          ; its rows
row:            .res 1          ; the row at hand
opt:            .res 1          ; the option at hand
hit:            .res 1          ; ChoicePress: the option clicked
len:            .res 1          ; Current: the value's length
tmp:            .res 1
openRow:        .res 1          ; the list open ($FF: none; ChoiceDraw)
liney:          .res 1          ; ListDraw: the arrow's line
sel:            .res ROWS_MAX   ; each row's option in force
