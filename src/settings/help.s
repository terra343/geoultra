; GeoUltra Settings in 80 columns: the panel at the right that explains the
; setting under the pointer (the user's choice, 2026-12-25; docs/design/
; SETTINGS.md, "80 columns"). It starts with the page's own text; half a
; second on a setting's row brings that row's, which stays until another. The
; Theme and REU pages take the panel's room themselves (wide.s SCALE_CELLS).
; The texts: T_HLP_* (lang/texts.txt), one to three parts each. Own code.

        .include "geos.inc"
        .include "settings.inc"
        .include "texts.inc"
.if COLS80
        .export HelpPage, HelpTick
        .import page, NameLo, NameHi
        .import scale, MouseUnits, noteHi, Notes, LLang, curOvl
        .import openRow, choiceRow, choiceRows, RowHit, ChoiceLabel

Sleep           = $C199
MODE_BOLD       = $40
HELP_L          = SCREEN_RIGHT + 3      ; the panel, in units (3 pixels for 2)
HELP_R          = FULL_RIGHT - 5
HELP_T          = PAGE_TOP + 4
HELP_B          = BUTTON_LINE - 5
HELP_X          = HELP_L + 5
HELP_W          = HELP_R - HELP_X - 3
HELP_TITLE      = HELP_T + 11           ; the title's baseline, its line,
HELP_RULE       = HELP_T + 15
HELP_Y          = HELP_T + 27           ; the text's first baseline
HELP_DY         = 11
HELP_DELAY      = 25                    ; jiffies
NONE            = $FF

.macro Help first, parts
        .word first
        .byte parts
.endmacro

        .segment "CODE"

; HelpPage (settings.s DrawPage, after the page's own drawing): the panel for
; the page; for the same page drawn again (a list closed) as it was. Destroys
; all.
HelpPage:
        lda curOvl              ; (choice.s's table is in this overlay)
        sta helpOvl
        ldx page
        cpx helpFor
        beq HelpDraw
        stx helpFor
        lda #NONE
        sta shown
        sta hover

; HelpDraw: the panel with the text of row `shown` (NONE: of the page).
HelpDraw:
        lda #0
        sta helpDue
        lda scale               ; (Theme, REU: no room)
        beq :+
        rts
:       jsr SetPattern
        jsr Panel
        jsr Rectangle
        lda #$FF
        jsr FrameRectangle
        lda #HELP_RULE
        sta r11L
        lda #$FF
        jsr HorizontalLine
        lda shown               ; the title: the tab's or the row's
        cmp #NONE
        bne @row
        ldx page
        lda NameLo,x
        sta r0L
        lda NameHi,x
        sta r0H
        txa
        ldx #<PageHelp
        ldy #>PageHelp
        jsr Three
        ldy #0
        beq @title              ; (always)
@row:   ldx #<RowHelp           ; (5 bytes a row: shown * 5)
        ldy #>RowHelp
        stx hp
        sty hp+1
        asl a
        asl a
        clc
        adc shown
        adc hp
        sta hp
        bcc :+
        inc hp+1
:       ldy #0
        lda (hp),y
        sta r0L
        iny
        lda (hp),y
        sta r0H
        iny
@title: lda (hp),y              ; the text: Notes' table made for it
        sta first
        iny
        lda (hp),y
        sta first+1
        iny
        lda (hp),y
        sta parts
        lda #MODE_BOLD
        sta currentMode
        lda #<HELP_X
        sta r11L
        lda #>HELP_X
        sta r11H
        lda #HELP_TITLE
        sta r1H
        jsr PutString
        lda #0
        sta currentMode
        ldx #HELP_HEAD - 1
:       lda Head,x
        sta table,x
        dex
        bpl :-
        ldx #HELP_HEAD
@part:  lda first
        sta table,x
        inx
        lda first+1
        ldy parts
        cpy #2
        bcc :+                  ; (the last one)
        ora #>NOTE_MORE
:       sta table,x
        inx
        inc first
        bne :+
        inc first+1
:       dec parts
        bne @part
        lda #0
        sta table,x
        lda #>HELP_X
        sta noteHi
        lda #<table
        ldx #>table
        jsr Notes
        lda #0
        sta noteHi
@end:   rts

; Panel: r2-r4 = the panel.
Panel:  ldx #5
:       lda Box,x
        sta r2L,x
        dex
        bpl :-
        rts

; Three: hp = X/Y + 3 * A. Destroys A.
Three:  stx hp
        sty hp+1
        sta first
        asl a
        adc first
        adc hp
        sta hp
        bcc :+
        inc hp+1
:       rts

; HelpTick (appMain, each MainLoop; not while a dialogue is open): which row
; the pointer is on, and the panel drawn anew once it has been there for
; HELP_DELAY. Sleep only looks and marks: it may wake in a dialogue.
HelpTick:
        lda helpDue
        beq :+
        lda hover               ; (still on a row?)
        cmp #NONE
        beq @off
        sta shown
        jmp HelpDraw
@off:   lda #0
        sta helpDue
:       jsr Hover
        lda helpWait            ; (one Sleep at a time)
        bne @end
        jsr New
        beq @end
        inc helpWait
@sleep: lda hover
        sta seen
        lda #HELP_DELAY
        sta r0L
        lda #0
        sta r0H
        jsr Sleep               ; (back to the caller; from here later)
        lda hover
        cmp seen
        bne @sleep              ; (moved on: the same again)
        lsr helpWait            ; (1: 0)
        jsr New
        beq @end
        inc helpDue
@end:   rts

; New: Z clear: the pointer is on a row whose text is not shown.
New:    lda hover
        cmp #NONE
        beq :+
        cmp shown
:       rts

; Hover: hover = the setting under the pointer (its place in RowHelp) or NONE.
; Destroys A, X, Y, r0.
Hover:  lda #NONE
        sta hover
        lda scale
        bne @end
        lda openRow             ; (a list is open over the rows)
        bpl @end
        lda choiceRows          ; (a page without rows: DrawPage)
        beq @end
        lda helpOvl
        cmp curOvl              ; (another page's overlay for the moment)
        bne @end
        jsr MouseUnits
        lda mouseXPos           ; in the page's part?
        cmp #<PAGE_LEFT
        lda mouseXPos+1
        sbc #>PAGE_LEFT
        bcc @end
        lda mouseXPos
        cmp #<SCREEN_RIGHT
        lda mouseXPos+1
        sbc #>SCREEN_RIGHT
        bcs @end
        lda choiceRow           ; (kept: the page may go by it)
        pha
        jsr RowHit
        bcs @back
        jsr ChoiceLabel         ; A/X = the row's label
        sta r0L
        stx r0H
        lda #<RowHelp
        sta hp
        lda #>RowHelp
        sta hp+1
        ldx #0
@find:  ldy #0
        lda (hp),y
        cmp r0L
        bne @next
        iny
        lda (hp),y
        cmp r0H
        beq @found
@next:  lda hp
        clc
        adc #5
        sta hp
        bcc :+
        inc hp+1
:       inx
        cpx #ROWS_N
        bcc @find
        bcs @back               ; (a row without a text of its own)
@found: stx hover
@back:  pla
        sta choiceRow
@end:   rts

        .segment "DATA"

Box:    .byte HELP_T, HELP_B
        .word HELP_L, HELP_R
Head:   .byte <HELP_X, HELP_Y, HELP_DY, 0, HELP_W ; (Notes: x, baseline, pitch, gap; width)
HELP_HEAD       = * - Head

        .include "helptab.inc"

helpFor:        .byte NONE      ; the page the panel is for
shown:          .byte NONE      ; its row in RowHelp, NONE: the page's text
hover:          .byte NONE      ; the row under the pointer
seen:           .byte 0         ; HelpTick: hover before its Sleep
helpWait:       .byte 0         ; HelpTick: its Sleep is running
helpDue:        .byte 0         ; HelpTick: draw the panel for `hover`
helpOvl:        .byte 0         ; the page's overlay

        .segment "ZEROPAGE"
hp:             .res 2

        .segment "BSS"
first:          .res 2          ; HelpDraw: a text's number,
parts:          .res 1          ; the parts left
table:          .res HELP_HEAD + 3 * 2 + 1
.endif
