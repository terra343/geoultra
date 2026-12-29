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
; A label and an option's text may be numbers (TX_BASE + T_*, docs/design/
; LOCALISATION.md); a value never is. The options' x are where they are
; when the texts leave room: Layout moves them where a longer language
; needs it, the boxes at one x in the table still one under another.

        .include "geos.inc"
        .include "settings.inc"
        .include "texts.inc"

        .import IniFind, IniSet, IniDel, dirty, NoRoom, DrawPage, TextWidth
        .export Choose, choiceRow := row ; (ptheme.s exports a `row` of its own)
        .export ChoiceDraw, ChoicePress, ChoiceHit, sel
.if COLS80
        .export openRow, choiceRows := rows, RowHit, ChoiceLabel
.endif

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
OPTS_MAX        = 5             ; options a row has, at most (Layout; a
                                ; list may have more: all at the first one's x)
OPT_GAP         = 3             ; at least this between a text and the next
                                ; option, and between label and options
LABEL_X         = PAGE_LEFT + 2
BOX             = 7             ; a box: 7 x 7 pixels, its bottom on the
TEXT_DX         = 11            ; baseline; the option's text after it


; Layout's tables, made anew by each ChoiceDraw, ChoicePress and ChoiceHit
; and used only until these return: in the disk routines' buffer, for the
; core has no room (no disk is read or written in between; #76's rule).
freeLo          = fileTrScTab           ; each row's next free x,
freeHi          = freeLo + ROWS_MAX
tabXLo          = freeHi + ROWS_MAX     ; and its option's x in the table
tabXHi          = tabXLo + ROWS_MAX     ; ($FF..: none)
optXLo          = tabXHi + ROWS_MAX     ; the options' x (ROWS_MAX * OPTS_MAX)
optXHi          = optXLo + ROWS_MAX * OPTS_MAX
optW            = optXHi + ROWS_MAX * OPTS_MAX ; and widths, with box and gap
        .assert optW + ROWS_MAX * OPTS_MAX <= fileTrScTab + 256, error, "choice.s: Layout's tables"

        .segment "ZEROPAGE"

tp:             .res 2          ; the row (RowAt)
op:             .res 2          ; an option (OptAt)

        .segment "ZEROPAGE": zeropage ; (before the code: shorter instructions)

tbl:            .res 2          ; the table
opt:            .res 1          ; the option at hand
hit:            .res 1          ; ChoicePress: the option clicked
opAt:           .res 1          ; OptAt's option
labelR:         .res 1          ; Table: the x after the widest label
other:          .res 1          ; Layout: another row
len:            .res 1          ; Current: the value's length
liney:          .res 1          ; ListDraw: the arrow's line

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
:       jsr RowHit
        bcs @end
        jsr IsList
        bpl :+
        jmp ListOpen
:       jsr OptHit
        bcc Pick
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

; ChoiceHit: A/X = a table: C clear when the pointer is on an option: X =
; its row, A = the option (a page that does more for some of them than
; setting a key: pser.s). Destroys Y, r0, r11.
ChoiceHit:
        jsr Table
        jsr RowHit
        bcs @end
        jsr OptHit
        ldx row
        lda hit
@end:   rts

; RowHit: C clear when the pointer is in a row's band (baseline - 9 to
; + 2): `row` and tp set.
RowHit: lda #0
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
        clc
        rts
@next:  inc row
        bne @row
@end:   rts                     ; (C set)

; OptHit: C clear when the pointer is on an option of the row at tp: hit
; = the last one whose x is left of the pointer. C set: left of them all.
OptHit: ldy #ROW_N
        lda (tp),y
        sta opt
@opt:   dec opt
        bmi @no
        lda opt
        jsr OptAt
        jsr OptX
        lda mouseXPos           ; its x <= the pointer's?
        cmp r11L
        lda mouseXPos+1
        sbc r11H
        bcc @opt
        ldx opt
        stx hit
        clc
        rts
@no:    sec
        rts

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

.if COLS80
; ChoiceLabel: A/X = the label of the row at tp (help.s). Destroys Y.
ChoiceLabel:
        ldy #ROW_LABEL + 1
        lda (tp),y
        tax
        dey
        lda (tp),y
        rts
.endif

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
        lda #ST_WR_FORE         ; the list on the front screen only: what is
        sta dispBufferOn        ; under it stays on the background one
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
        jsr InvertRectangle
        lda #ST_WR_FORE | ST_WR_BACK
        sta dispBufferOn
        rts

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
; set; closed in any case: what was under it back from the background
; screen, the page drawn again only when another option was set.
ListPress:
        lda openRow
        sta row
        lda #$FF
        sta openRow
        jsr RowAt
        jsr ListBelow
        jsr RecoverRectangle
        jsr ListBelow
        inc r2L                 ; (inside the frame)
        dec r2H
        jsr IsMseInRegion
        beq @end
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
        ldx row
        lda sel,x
        pha
        jsr Pick                ; (Choose: row may be another afterwards)
        pla
        cmp hit
        beq @end
        jmp DrawPage
@end:   rts

; Table: A/X = the table: tbl, rows, labelR = the x after its widest
; label; its options' places (Layout). Destroys A, X, Y, r0, r11, tp, op,
; row, opt.
Table:  sta tbl
        stx tbl+1
        sta tp
        stx tp+1
        ldy #0
        sty labelR
        lda (tp),y
        cmp #ROWS_MAX + 1
        bcc :+
        lda #ROWS_MAX
:       sta rows
        sta row
@row:   dec row
        bmi @end
        jsr RowAt
        ldy #ROW_LABEL + 1      ; (0: none)
        lda (tp),y
        beq @row
        sta r0H
        dey
        lda (tp),y
        sta r0L
        jsr TextWidth
        clc
        adc #LABEL_X + OPT_GAP
        cmp labelR
        bcc @row
        sta labelR
        bcs @row
@end:                           ; (falls into Layout)

; Layout: every option's x (optXLo/Hi, OPTS_MAX a row): the table's, or
; further right where the labels or the text before it need the room; the
; options at one x in the table stay at one x. A row that then passes
; the page's edge: its last options moved left as far as they must.
; Option by option over all the rows, as a column's place depends on all
; the texts before it.
Layout: ldx rows
        lda #0
@free:  sta freeHi - 1,x        ; each row's first x that is free
        dex
        bne @free
        ldx rows
        lda labelR
@free2: sta freeLo - 1,x
        dex
        bne @free2
        stx opt
@opt:   lda #0                  ; 1: the table's x, or the free one
        sta row
@place: jsr RowOpt
        bcs @none
        jsr OptTabX
        ldx row
        lda r11L
        sta tabXLo,x
        cmp freeLo,x
        lda r11H
        sta tabXHi,x
        sbc freeHi,x
        bcs :+
        lda freeLo,x
        sta r11L
        lda freeHi,x
        sta r11H
:       jsr SetX
        jmp @placed
@none:  ldx row                 ; (no such option in this row)
        lda #$FF
        sta tabXHi,x
@placed:
        jsr NextRow
        bcc @place
@align: jsr RowOpt              ; 2: none left of another one that is at
        bcs @aligned            ; the same x in the table
        jsr OptX
        ldy rows
@other: dey
        bmi @aligned
        ldx row
        lda tabXLo,x
        cmp tabXLo,y
        bne @other
        lda tabXHi,x
        cmp tabXHi,y
        bne @other
        sty other
        tya
        jsr Index               ; (Y: the other row's option)
        lda r11L
        cmp optXLo,y
        lda r11H
        sbc optXHi,y
        bcs :+
        lda optXLo,y
        sta r11L
        lda optXHi,y
        sta r11H
        jsr SetX
:       ldy other
        jmp @other
@aligned:
        jsr NextRow
        bcc @align
@after: jsr RowOpt              ; 3: its width, the next free x (a list:
        bcs @done               ; all its options at one)
        ldy #OPT_TEXT
        lda (op),y
        sta r0L
        iny
        lda (op),y
        sta r0H
        jsr TextWidth
        clc
        adc #TEXT_DX + OPT_GAP
        pha
        lda row
        jsr Index
        pla
        sta optW,y
        jsr IsList
        bmi @done
        lda row
        jsr Index
        ldx row
        lda optXLo,y
        clc                     ; (no text is wider than 240)
        adc optW,y
        sta freeLo,x
        lda optXHi,y
        adc #0
        sta freeHi,x
@done:  jsr NextRow
        bcc @after
        inc opt
        lda opt
        cmp #OPTS_MAX
        bcs @edge
        jmp @opt
@edge:  jsr RowAt               ; each row from its last option back: none
        jsr IsList              ; past the page's edge, or into the one
        bmi @fits               ; after it
        lda #<(SCREEN_RIGHT - 1 + OPT_GAP) ; (a clear column before
        sta r0L                 ; the screen's frame)
        lda #>(SCREEN_RIGHT - 1 + OPT_GAP)
        sta r0H
        ldy #ROW_N
        lda (tp),y
        sta opt
@back:  dec opt
        bmi @fits
        lda row
        jsr Index
        lda r0L                 ; its x at most: r0 - its width
        sec
        sbc optW,y
        sta r0L
        bcs :+
        dec r0H
:       lda r0L
        cmp optXLo,y
        lda r0H
        sbc optXHi,y
        bcs @fits               ; (it has room, so have those before it)
        lda r0L
        sta optXLo,y
        lda r0H
        sta optXHi,y
        jmp @back
@fits:  jsr NextRow
        bcc @edge
        rts

; RowOpt: tp = row `row`, op = its option `opt`; C set when it has none.
RowOpt: jsr RowAt
        lda opt
        jmp OptAt

; NextRow: row + 1, C clear; past the last one: row 0, C set.
NextRow:
        inc row
        lda row
        cmp rows
        bcc @end
        lda #0
        sta row
@end:   rts

; Index: Y = the place of row A's option `opt` in optXLo, optXHi and optW.
Index:  sta tmp
        asl a
        asl a
        adc tmp                 ; (* OPTS_MAX)
        adc opt
        tay
        rts
        .assert OPTS_MAX = 5, error, "choice.s: Index multiplies by 5"

; SetX: the x of row `row`'s option `opt` = r11. Destroys A, Y.
SetX:   lda row
        jsr Index
        lda r11L
        sta optXLo,y
        lda r11H
        sta optXHi,y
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
        sta opAt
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

; OptTabX: r11 = the option at op's x in the table.
OptTabX:
        ldy #OPT_X
        lda (op),y
        sta r11L
        iny
        lda (op),y
        sta r11H
        rts

; OptX: r11 = the x of row `row`'s option that OptAt found last (Layout's).
; Destroys A, Y.
OptX:   lda opt
        pha
        jsr IsList
        asl a                   ; (C: a list, the first option's place)
        lda opAt
        bcc :+
        lda #0
:       sta opt
        lda row
        jsr Index
        pla
        sta opt
        lda optXLo,y
        sta r11L
        lda optXHi,y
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

rows:           .res 1          ; its rows
row:            .res 1          ; the row at hand
tmp:            .res 1
openRow:        .res 1          ; the list open ($FF: none; ChoiceDraw)
sel:            .res ROWS_MAX   ; each row's option in force
