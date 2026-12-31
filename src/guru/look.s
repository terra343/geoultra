; GUru: what has gone by, looked at again (docs/design/GURU.md "Looking back"): log.s's text from the REU
; over the board's screen, whose tables wait there meanwhile. A text pasted: what is on the clipboard
; goes to the board as if it were typed. A part (far.s): it has no variables of its own.
; Own code.

        .include "geos.inc"
        .include "guru.inc"

        .import ansi, cols, last, chars, colours, rowAt, lower, curY, PetRow, DrawRows, DrawAll, Flush, Blink, Note, NoteText
        .import logAt, logWrap, logEnd, LogShown, LogBack, state, pasting
        .importzp cp, kp, pp
        .export LookStart, LookKey, LookEnd, PasteLoad, lookAt

StashRAM        = $C2C8         ; GEOS jump table
FetchRAM        = $C2CB
FindFile        = $C20B
ReadFile        = $C1FF
BUF             = $6000
BUF_MAX         = $0FF0         ; the longest scrap: more of it is left out
LINE            = COLS_MAX + 2  ; the longest line of the log, with its end
TOP             = 2             ; the first row: the bar is above it
SHOWN           = ROWS - TOP
STEP            = 4             ; lines for a key or a click of the wheel
TABLES          = cols          ; pet.s's tables and its variables, up to the end of rowAt
TABLES_LEN      = rowAt + ROWS - cols
ESC_RULER_LEN   = 26            ; behind the code
NEWCARDSET_LEN  = 3
ESC_GRAPHICS_LEN = 4

        .segment "BSS"

lookAt:         .res 2          ; the line at the top, a place in the log
lookFrom:       .res 1          ; the state before
line:           .res 2
many:           .res 1

        .segment "TEXT"

; LookStart: the last lines, the board waits. Nothing there: a note.
LookStart:
        lda logAt
        ora logAt + 1
        ora logWrap
        bne :+
        LoadA TNothing
        jmp Note
:       lda state
        sta lookFrom
        lda #S_LOOK
        sta state
        lda #0
        jsr Blink
        jsr LogShown            ; (its last lines are the board's screen)
        jsr Tables
        jsr StashRAM
        ldx #ROWS - 1
@at:    txa
        sta rowAt,x
        dex
        bpl @at
        lda #$80
        sta lower
        LoadA TLook
        jsr NoteText
Newest: lda logAt
        sta lookAt
        lda logAt + 1
        sta lookAt + 1
        lda #SHOWN
Up:     sta many
@one:   jsr Before
        bcs Show
        dec many
        bne @one

; Show: the lines from lookAt on.
Show:   lda lookAt
        sta line
        lda lookAt + 1
        sta line + 1
        ldx #TOP
@row:   stx curY
        jsr PetRow
        ldy last
@blank: lda #' '
        sta (cp),y
        lda #GREY_PET
        ldx ansi
        beq :+
        lda #GREY_PC
:       sta (kp),y
        dey
        bpl @blank
        jsr Get                 ; BUF = the line, C set: no more
        bcs @next
        ldy #0
@ch:    lda BUF,y
        cmp #' '
        bcc @end
        jsr Cell
        sta (cp),y
        cpy last
        iny
        bcc @ch
@end:   jsr After
@next:  ldx curY
        inx
        cpx #ROWS
        bcc @row
        dex
        stx curY
        lda #TOP
        jsr DrawRows
        jmp Flush
GREY_PET        = 15
GREY_PC         = $70

; Cell: the ASCII letter A as it stands in chars. Keeps Y.
Cell:   ldx ansi
        bne @r
        cmp #'@'
        bcc @r
        beq @low
        cmp #'Z' + 1
        bcc @r
        cmp #'a'
        bcc @low
        cmp #'z' + 1
        bcs @none
@low:   and #$1F
@r:     rts
@none:  lda #'-'                ; (a brace and the like: a Commodore has none)
        rts

; Tables: r0-r3 for pet.s's tables and their place in the REU.
Tables: LoadW r0, TABLES
        LoadW r1, KEPT_AT
        LoadW r2, TABLES_LEN
        lda #PART_BANK
        sta r3L
        rts

; LookEnd: the board's screen again.
LookEnd:
        jsr Tables
        jsr FetchRAM
        jsr LogBack
        lda lookFrom
        sta state
        jsr DrawAll
        jmp Flush

; LookKey: the key A meanwhile.
LookKey:
        cmp #KEY_UP
        beq @up
        cmp #KEY_WHEEL_UP
        beq @up
        cmp #KEY_DOWN
        beq @down
        cmp #KEY_WHEEL_DOWN
        beq @down
        cmp #KEY_LEFT
        beq @pageUp
        cmp #KEY_RIGHT
        beq @pageDown
        cmp #KEY_HOME
        beq @oldest
        cmp #KEY_CLEAR
        beq @newest
        cmp #KEY_STOP
        beq LookEnd
        cmp #13
        beq LookEnd
        rts
@up:    lda #STEP
        jmp Up
@pageUp:
        lda #SHOWN - 1
        jmp Up
@down:  lda #STEP
        bne :+
@pageDown:
        lda #SHOWN - 1
:       sta many
        jmp Down
@newest:
        jmp Newest
@oldest:
        jsr Before              ; (some hundred lines, at most three thousand)
        bcc @oldest
        jmp Show

; Down: `many` lines on, as long as the screen stays full.
Down:   lda lookAt              ; line = the first one below the screen
        sta line
        lda lookAt + 1
        sta line + 1
        lda #SHOWN
        sta curY
@below: jsr Get
        bcs @show
        jsr After
        dec curY
        bne @below
@one:   jsr Get
        bcs @show
        jsr After
        lda line                ; lookAt one on, by way of `line`
        pha
        lda line + 1
        pha
        lda lookAt
        sta line
        lda lookAt + 1
        sta line + 1
        jsr Get
        jsr After
        lda line
        sta lookAt
        lda line + 1
        sta lookAt + 1
        pla
        sta line + 1
        pla
        sta line
        dec many
        bne @one
@show:  jmp Show

; Get: BUF = the text from `line` on. C set: that is the log's end.
Get:    lda line
        cmp logAt
        bne :+
        lda line + 1
        cmp logAt + 1
        beq @r                  ; (C is set)
:       lda line
        ldx line + 1
        jsr Fetch
        clc
@r:     rts

; Fetch: LINE bytes from A/X on at BUF.
Fetch:  sta r1L
        stx r1H
        LoadW r0, BUF
        LoadW r2, LINE
        lda #LOG_BANK
        sta r3L
        jmp FetchRAM

; After: `line` = the line behind the one at BUF.
After:  ldy #$FF
@lf:    iny
        cpy #LINE - 1
        bcs @is
        lda BUF,y
        cmp #10
        bne @lf
@is:    lda logAt               ; in the older part, whose end is logEnd?
        cmp line
        lda logAt + 1
        sbc line + 1
        php                     ; (C clear: yes)
        tya
        sec
        adc line
        sta line
        bcc :+
        inc line + 1
:       plp
        bcs @r
        lda line
        cmp logEnd
        bne @r
        lda line + 1
        cmp logEnd + 1
        bne @r
        lda #0
        sta line
        sta line + 1
@r:     rts

; Before: lookAt = the line before it. C set: there is none.
Before: lda lookAt
        sta line
        lda lookAt + 1
        sta line + 1
        ora line
        bne @from
        lda logWrap             ; at the bank's start: the older part's last one
        beq @no
        lda logEnd
        sta line
        lda logEnd + 1
        sta line + 1
@from:  lda line                ; the older part?
        sec                     ; r1 = LINE bytes before it, or the bank's start
        sbc #LINE
        tay
        lda line + 1
        sbc #0
        tax
        tya
        bcs :+
        lda #0
        tax
:       jsr Fetch               ; (r1 stays)
        lda line                ; Y = the bytes up to it, without its own end
        sec
        sbc r1L
        tay
        dey
        dey
@back:  dey
        bmi @found
        lda BUF,y
        cmp #10
        bne @back
@found: iny
        tya
        clc
        adc r1L
        tay
        lda r1H
        adc #0
        tax
        lda logWrap             ; the older part begins behind logAt, with a line that is cut
        beq @ok
        lda logAt
        cmp line
        lda logAt + 1
        sbc line + 1
        bcs @ok                 ; (in the new one)
        cpy logAt
        txa
        sbc logAt + 1
        bcc @no
        cpy logAt
        bne @ok
        cpx logAt + 1
        beq @no
@ok:    sty lookAt
        stx lookAt + 1
        clc
        rts
@no:    sec
        rts

; PasteLoad: the text on the clipboard, made letters and RETURNs at BUF with a 0 behind it; `pasting` set:
; guru.s PasteTurn sends it.
PasteLoad:
        LoadW r6, ScrapName
        jsr FindFile
        txa
        beq :+
        jmp @none
:       lda dirEntryBuf + 1
        sta r1L
        lda dirEntryBuf + 2
        sta r1H
        LoadW r7, BUF
        LoadW r2, BUF_MAX
        jsr ReadFile            ; (a longer one: as far as it goes)
        ldy #0
        tya
        sta (r7),y
        LoadW r0, BUF + 2       ; (its length)
        LoadW pp, BUF
@ch:    lda r0L                 ; behind the end?
        cmp r7L
        lda r0H
        sbc r7H
        bcs @end
        ldy #0
        lda (r0),y
        ldx #ESC_RULER_LEN + 1
        cmp #ESC_RULER
        beq @skip
        ldx #NEWCARDSET_LEN + 1
        cmp #NEWCARDSET
        beq @skip
        ldx #ESC_GRAPHICS_LEN + 1
        cmp #ESC_GRAPHICS
        beq @skip
        ldx #1
        cmp #13
        beq @put
        cmp #9
        beq @blank
        cmp #' '
        bcc @skip
        cmp #127
        bcs @skip
@put:   sta (pp),y              ; (never past the place it is read from)
        inc pp
        bne @skip
        inc pp + 1
@skip:  txa
        clc
        adc r0L
        sta r0L
        bcc @ch
        inc r0H
        bne @ch                 ; (always)
@blank: lda #' '
        bne @put
@end:   lda #0
        tay
        sta (pp),y
        lda BUF
        beq @none
        LoadW pp, BUF
        lda #1
        sta pasting
        rts
@none:  LoadA TNoText
        jmp Note

ScrapName:      .byte "Text  Scrap", 0
TNothing:       .byte "Nothing has gone by yet.", 0
TLook:          .byte "Cursor keys, wheel: look back. RUN/STOP: the board", 0
TNoText:        .byte "There is no text on the clipboard.", 0
