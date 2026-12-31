; GUru: a board's session as text (docs/design/GURU.md "The session as text"): a row that goes
; up off the screen, and all of a screen that is cleared, go to the REU as a line of ASCII;
; saved with the place box. The screen as a text scrap. Own code.

        .include "geos.inc"
        .include "engine.inc"
        .include "guru.inc"
        .include "placebox.inc"

        .import ansi, Pc, PcAscii, cols, PetRow, curY, lower, FileEngine, DrawAll, Flush, Note
        .importzp cp
        .exportzp pl, nm
        .export AskPlace
        .export LogStart, LogPage, LogSave, ScreenCopy, AddressCopy, LogShown, LogBack, RowText, Rows, Home, out, logEnd, RowGone, PageGone, logAt, logWrap, onScreen, place

StashRAM        = $C2C8         ; GEOS jump table
FetchRAM        = $C2CB
SaveFile        = $C1ED
BUF             = $6000         ; the background screen
PIECE           = $1000
header          = $7F00         ; (behind net.inc's DIAL_*)
SPACE           = $20
FONT            = 9             ; BSW, 9 points

        .segment "ZEROPAGE" : zeropage

pl:     .res 2                  ; AskPlace
nm:     .res 2

        .segment "BSS"

onScreen:       .res 1          ; not 0: a board's screen is shown (else a page of ours)
logAt:          .res 2          ; where the next line goes
logWrap:        .res 1          ; not 0: it was full; logEnd: where the older part ends
logEnd:         .res 2
keepAt:         .res 2          ; LogShown, LogBack
keepWrap:       .res 1
rowsLeft:       .res 1
rowNow:         .res 1
out:            .res COLS_MAX + 2
handle:         .res 1
block:          .res PB_LEN
title:          .res 2
place:          .res PB_SIZE    ; the last one stays

        .segment "CODE"

.macro Text at                  ; A/Y = a text
        lda #<(at)
        ldy #>(at)
.endmacro

; LogStart: a new session.
LogStart:
        lda #0
        sta logAt
        sta logAt + 1
        sta logWrap
        lda #1
        sta onScreen
        rts

; RowGone (pet.s): the first row goes up off the screen. Destroys A, X, Y, r0-r3, cp, kp.
RowGone:
        lda onScreen
        beq LogR
        ldx #0

; LogRow: row X as a line.
LogRow: jsr RowText
        lda #13
        sta out,y
        lda #10
        sta out + 1,y
        iny
        iny
        sty r2L
        lda #0
        sta r2H
        tya                     ; past the bank's end: from its start again
        clc
        adc logAt
        lda #0
        adc logAt + 1
        bcc :+
        lda logAt
        sta logEnd
        lda logAt + 1
        sta logEnd + 1
        lda #1
        sta logWrap
        lda #0
        sta logAt
        sta logAt + 1
:       LoadW r0, out
        lda logAt
        sta r1L
        lda logAt + 1
        sta r1H
        lda #LOG_BANK
        sta r3L
        jsr StashRAM
        lda r2L
        clc
        adc logAt
        sta logAt
        bcc LogR
        inc logAt + 1
LogR:   rts

; PageGone (pet.s): the board clears its screen. LogPage: a page of ours comes: the board's
; screen ends. Both: what is on it, to its last row with something, into the log. Destroys as RowGone.
LogPage:
        jsr PageGone
        lda #0
        sta onScreen
        rts
PageGone:
        lda onScreen
        beq LogR
        jsr Rows
        sta rowsLeft
        lda #0
        sta rowNow
@row:   lda rowNow
        cmp rowsLeft
        bcs LogR
        tax
        inc rowNow
        jsr LogRow
        jmp @row

; Rows: A = how many rows, up to the last one with something in it.
Rows:   ldx #ROWS - 1
@row:   stx rowsLeft
        jsr RowText
        ldx rowsLeft
        tya
        bne @is
        dex
        bpl @row
@is:    inx
        txa
        rts

; RowText: row X in ASCII at out, without the blanks at its end; Y = its length.
RowText:
        jsr PetRow
        ldy cols
@end:   dey
        bmi @none
        lda (cp),y
        ldx ansi
        bne @pc
        and #$7F
        cmp #SPACE
        beq @end
        cmp #SPACE + $40
        beq @end
@is:    iny
        tya
        pha
        dey
@ch:    lda (cp),y
        jsr Ascii
        sta out,y
        dey
        bpl @ch
        pla
        tay
        rts
@none:  iny
        rts
@pc:    cmp #SPACE              ; (0 and $FF look empty, too)
        beq @end
        tax
        beq @end
        cmp #$FF
        beq @end
        bne @is

; Ascii: the screen code A as a letter; of a PC's character the nearest. Keeps Y.
Ascii:  ldx ansi
        beq AsciiOf
        tax
        lda Pc,x                ; (mkcp437.py)
        bmi :+
        tax
        lda PcAscii,x
        rts
:       and #$7F                ; the ROM's second set, always
        cmp #$1C
        bne @ch
        lda #'L'                ; (the pound: no ASCII)
        rts
@ch:    cmp #$20
        bcs @r                  ; (as it is)
        cmp #27
        bcs @sign
        tax
        beq @at
        ora #$60
@r:     rts
@at:    lda #'@'
        rts
@sign:  ora #$40                ; "[", "]"
        rts
AsciiOf:
        and #$7F
        cmp #$20
        bcs @high
        tax
        beq @at
        cmp #27
        bcs @sign
        bit lower
        bmi :+
        ora #$40
        rts
:       ora #$60
        rts
@at:    lda #'@'
        rts
@sign:  lda Signs - 27,x
        rts
@high:  cmp #$40
        bcc @r
        bit lower
        bpl @graph
        cmp #'A'
        bcc @graph
        cmp #'Z' + 1
        bcc @r
@graph: tax
        lda Graphs - $40,x
@r:     rts

; Home: cp and kp for the cursor again (pet.s relies on them).
Home:   ldx curY
        jmp PetRow

; LogShown: what is on the board's screen goes into the log, for a while. LogBack: it is out again (when
; the bank's end came in between, it stays).
LogShown:
        lda logAt
        sta keepAt
        lda logAt + 1
        sta keepAt + 1
        lda logWrap
        sta keepWrap
        jsr PageGone
        jmp Home
LogBack:
        lda logWrap
        cmp keepWrap
        bne @r
        lda keepAt
        sta logAt
        lda keepAt + 1
        sta logAt + 1
@r:     rts

        .segment "TEXT"

; LogSave: the session as a file, with what is on the screen still. Notes what came of it.
LogSave:
        lda logAt
        ora logAt + 1
        ora logWrap
        ora onScreen
        bne :+
        Text TNothing
        jmp Note
:       LoadW pl, place
        LoadW nm, FileName
        Text TTitle
        jsr AskPlace
        bcc @write
        rts
@write: jsr LogShown            ; (what is on the screen, for the file only)
        jsr Write
        pha
        jsr LogBack
        pla
        bne @not
        Text TSaved
        jmp Note
@not:   Text TNotSaved
        jmp Note

        .segment "CODE"

; AskPlace: a folder and a name with the place box. pl = the buffer (empty: the home folder's device
; and the name nm), A/Y = the title. C clear: chosen.
AskPlace:
        sta title
        sty title + 1
        jsr Flush               ; (the menu is gone)
        ldy #0
        lda (pl),y
        bne @box
        lda pl
        sta r1L
        lda pl + 1
        sta r1H
        lda #FE_HOME
        jsr FileEngine
        ldy #0
@dev:   iny                     ; "/USB0/..."
        lda (pl),y
        beq @name
        cmp #'/'
        bne @dev
@name:  lda #'/'
        sta (pl),y
        tya                     ; r5: behind it
        sec
        adc pl
        sta r5L
        lda pl + 1
        adc #0
        sta r5H
        ldy #$FF
@n:     iny
        lda (nm),y
        sta (r5),y
        bne @n
@box:   ldx #PB_LEN - 1
@b:     lda Block,x
        sta block,x
        dex
        bpl @b
        lda title
        sta block + PB_TITLE
        lda title + 1
        sta block + PB_TITLE + 1
        lda pl
        sta block + PB_PATH
        lda pl + 1
        sta block + PB_PATH + 1
        LoadW r0, block
        jsr PlaceBox
        txa
        pha
        jsr DrawAll
        jsr Flush               ; (now: else over the note that follows)
        pla
        beq :+
        Text TNoBox
        jsr Note
        sec
        rts
:       lda block + PB_RESULT   ; (PB_NONE: 0)
        cmp #1
        lda #0
        rol
        eor #1
        lsr
        rts

        PlaceBoxCode

        .segment "TEXT"

; Write: the log to the file at `place`. A = 0, or the error.
Write:  LoadW r0, place
        lda #FO_WRITE
        sta r2L
        lda #FE_OPEN
        jsr FileEngine
        cpx #0
        beq :+
        txa
        rts
:       sta handle
        lda logWrap
        beq @new
        lda logAt               ; the older part: from its first whole line on
        sta r1L
        lda logAt + 1
        sta r1H
        LoadW r0, BUF
        LoadW r2, COLS_MAX + 2
        lda #LOG_BANK
        sta r3L
        jsr FetchRAM
        ldy #$FF
@lf:    iny
        cpy #COLS_MAX + 2
        bcs @from
        lda BUF,y
        cmp #10
        bne @lf
        iny
@from:  tya
        clc
        adc logAt
        sta r5L
        lda #0
        adc logAt + 1
        sta r5H
        bcs @new
        lda logEnd
        ldx logEnd + 1
        jsr Part
        bne @close
@new:   lda #0
        sta r5L
        sta r5H
        lda logAt
        ldx logAt + 1
        jsr Part
@close: pha
        ldy handle
        lda #FE_CLOSE
        jsr FileEngine
        pla
        bne :+
        txa
:       tax                     ; (flags)
        rts

; Part: r5 to X/A (behind the last) from the log to the file. A, Z = the error.
Part:   sta partEnd
        stx partEnd + 1
        lda r5L
        sta partAt
        lda r5H
        sta partAt + 1
@piece: lda partEnd             ; r2 = what is left, a piece at the most
        sec
        sbc partAt
        sta r2L
        lda partEnd + 1
        sbc partAt + 1
        sta r2H
        bcc @done
        ora r2L
        beq @done
        lda r2H
        cmp #>PIECE
        bcc :+
        LoadW r2, PIECE
:       lda partAt
        sta r1L
        clc
        adc r2L
        sta partAt
        lda partAt + 1
        sta r1H
        adc r2H
        sta partAt + 1
        LoadW r0, BUF
        lda #LOG_BANK
        sta r3L
        jsr FetchRAM
        LoadW r1, BUF
        ldy handle
        lda #FE_WRITE
        jsr FileEngine
        txa
        beq @piece
        rts
@done:  lda #0
        rts

; ScreenCopy: the screen as a text scrap on the clipboard. Notes what came of it.
ScreenCopy:
        LoadW r5, BUF + 6
        jsr Rows
        sta rowsLeft
        lda #0
        sta rowNow
@row:   lda rowNow
        cmp rowsLeft
        bcs @end
        tax
        inc rowNow
        jsr RowText
        lda #13
        sta out,y
        iny
        tya
        pha
@ch:    dey
        lda out,y
        sta (r5),y
        tya
        bne @ch
        pla
        clc
        adc r5L
        sta r5L
        bcc @row
        inc r5H
        bne @row                ; (always)
@end:   jsr Home
        jsr Scrap
        bne :+
        Text TCopied
        jmp Note
:       Text TNotCopied
        jmp Note

; AddressCopy: `out`, up to its 0, on the clipboard.
AddressCopy:
        LoadW r5, BUF + 6
        ldy #0
@ch:    lda out,y
        beq @end
        sta (r5),y
        iny
        bne @ch
@end:   tya
        clc
        adc r5L
        sta r5L
        jsr Scrap
        bne :+
        Text TAddress
        jmp Note
:       Text TNotCopied
        jmp Note

; Scrap: the text from BUF + 6 to r5 as a text scrap. A, Z = the error.
Scrap:  ldx #3                  ; its length, a style
@style: lda Style,x
        sta BUF + 2,x
        dex
        bpl @style
        lda r5L
        sec
        sbc #<(BUF + 2)
        sta BUF
        lda r5H
        sbc #>(BUF + 2)
        sta BUF + 1
        ldx #0
        txa
@clear: sta header,x
        inx
        bne @clear
        ldx #HeadEnd - Head - 1
@head:  lda Head,x
        sta header,x
        dex
        bpl @head
        ldx #TypeEnd - Type - 1
@type:  lda Type,x
        sta header + $44,x
        dex
        bpl @type
        lda r5L
        sta header + $49
        lda r5H
        sta header + $4A
        LoadW r0, ScrapName
        jsr DeleteFile          ; (the one before it; none: no matter)
        LoadW r9, header
        lda #0
        sta r10L
        jsr SaveFile
        txa
        rts

        .segment "BSS"

partAt:         .res 2
partEnd:        .res 2

        .segment "RODATA"

Signs:          .byte "[#]^<"
Graphs:         .byte "-*|---- ||*****************+*|**"        ; $40
        .assert * - Graphs = 32, error, "log.s: Graphs"
                .byte " **-_|*|**|+*+++_++++*||||***+**"        ; $60
        .assert * - Graphs = 64, error, "log.s: Graphs"
Block:          .byte 0                 ; (a name to save under, anywhere)
                .word 0, 0              ; (AskPlace puts the caller's)
                .byte PB_NONE, "PB"
        .assert * - Block = PB_LEN, error, "log.s: Block"
TNoBox:         .byte "Not saved: this GeoUltra has no GU Place Box.", 0

        .segment "TEXT"

FileName:       .byte "session.txt", 0
TTitle:         .byte "Save the session as", 0
TNothing:       .byte "There is no session to save yet.", 0
TSaved:         .byte "The session is saved.", 0
TNotSaved:      .byte "Not saved: the file could not be written.", 0
TCopied:        .byte "The screen is on the clipboard.", 0
TAddress:       .byte "The address is on the clipboard.", 0
TNotCopied:     .byte "The screen could not be copied.", 0
Style:          .byte NEWCARDSET, FONT, 0, 0
ScrapName:      .byte "Text  Scrap", 0
Head:           .word ScrapName
                .byte 3, 21, $BF
                .repeat 21, I
                .if I = 0 || I = 20
                .byte $FF, $FF, $FF
                .else
                .byte $80, 0, 1
                .endif
                .endrepeat
HeadEnd:
Type:           .byte $83, SYSTEM_DATA, 0
                .word BUF, 0, 0
                .byte "Text  Scrap V2.0", 0
TypeEnd:
SYSTEM_DATA     = 15            ; (as geoWrite gives its scraps)
