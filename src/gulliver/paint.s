; GUlliver: a picture of the page as a geoPaint document (docs/design/GULLIVER.md "Copy and save"), at the
; left top of its page. It waits in the REU like save.s and runs in its place, below copy.s, which
; fetches it (Doc). The format: docs/reference/FILE_FORMATS.md 2.10.
; Own code.

        .include "geos.inc"
        .include "web.inc"
        .include "engine.inc"

        .import FileEngine, place, typed, docDrive, entry, OwnUrl, docOpen, oldDrive, IconRow
        .import selPic, PicFind, PicSize, picCells, picR, picW, picAtL, picAtH, Put, Half, char, wide, ReuDo
        .importzp cp, sp

WriteRecord     = $C28F         ; GEOS jump table
PointRecord     = $C280
FetchRAM        = $C2CB
NAME_MAX        = 16
RECORDS         = 45            ; two rows of cells each
CELLS           = 80            ; a row's
COLOUR          = $BF
LINES           = $6800         ; the picture's lines of a row, up to 8 * 75 bytes

        .segment "PAINT"

.macro Text at                  ; A/Y = a text
        lda #<(at)
        ldy #>(at)
.endmacro

; (copy.s Doc.) `entry`: PAINT_PREP: `typed`, the picture's words, made a name and, C set, A/Y = the place
; box's title; PAINT_WRITE: the file. C clear: it is written and open; C set: A/Y = 0, an error.
        lda entry
        cmp #PAINT_WRITE
        beq Write
        ldx #0
        ldy #0
@name:  lda typed,x
        beq @end
        inx
        cmp #'['                ; ("[a ship]")
        beq @name
        cmp #']'
        beq @name
        cmp #127
        bcs @name
        cmp #'/'                ; (a folder's end in the place box)
        bne :+
        lda #'-'
:       sta typed,y
        iny
        cpy #NAME_MAX
        bcc @name
@end:   lda #0
        sta typed,y
        dey
        bpl @title
        ldx #NoNameEnd - NoName - 1
@none:  lda NoName,x
        sta typed,x
        dex
        bpl @none
@title: Text TAsk
        sec
        rts

Write:  jsr DocFile
        bcs @r
        lda selPic
        ldx selPic + 1
        jsr PicFind
        stx pic
        bcs @bad
        jsr PicSize             ; (picCells)
        ldx pic
        lda picAtL,x
        sta from
        lda picAtH,x
        sta from + 1
        lda picR,x              ; its lines, 10 a row of text
        asl
        sta high
        asl
        asl
        adc high
        sta high
        lda #0
        sta record
@strip: lda record
        jsr PointRecord
        LoadW cp, BUF
        jsr Row
        jsr Row
        lda #$80 + 8            ; the gap
        jsr Put
        lda #0
        jsr Put
        jsr Colours
        jsr Colours
        lda #0                  ; the record's end
        jsr Put
        lda cp
        sta r2L
        lda cp + 1
        sec
        sbc #>BUF
        sta r2H
        LoadW r7, BUF
        jsr WriteRecord
        txa
        bne @bad
        inc record
        lda high
        bne @strip
        clc
@r:     rts
@bad:   lda #0
        tay
        sec
        rts

Colours:
        lda #$80 + CELLS
        jsr Put
        lda #COLOUR
        jmp Put

; Row: a row of cells: the picture's next 8 lines, cell by cell, then empty ones. geoPaint's packets: up to 63
; bytes as they are, 64 + n: a cell n times.
Row:    lda #0
        tay
@clear: sta LINES,y             ; (lines below the picture)
        sta LINES + $100,y
        sta LINES + $200,y
        iny
        bne @clear
        sty cell
        lda high
        bne :+
        jmp Empty
:       LoadW r0, LINES
        ldx pic
        ldy #8                  ; its lines, as many as there are
@line:  lda picW,x
        sty count
        pha
        lda from
        sta r1L
        lda from + 1
        sta r1H
        pla
        pha
        ldx #PIC_BANK
        jsr ReuDo
        jsr FetchRAM
        pla
        pha
        clc
        adc from
        sta from
        bcc :+
        inc from + 1
:       pla
        clc
        adc r0L
        sta r0L
        bcc :+
        inc r0H
:       ldx pic
        ldy count
        dec high
        beq @cells
        dey
        bne @line
@cells: lda #8
        jsr Put
        LoadW r0, LINES
        lda #8
        sta count
@byte:  ldy cell
        bit wide
        bmi @half
        lda (r0),y
        jmp @put
@half:  tya
        asl
        tay
        lda (r0),y
        sty keepY
        jsr Half
        ldy keepY
        iny
        lda (r0),y
        jsr Half
        lda char
@put:   jsr Put
        ldx pic
        lda picW,x
        clc
        adc r0L
        sta r0L
        bcc :+
        inc r0H
:       dec count
        bne @byte
        inc cell
        lda cell
        cmp picCells
        bcc @cells
Empty:  lda #CELLS              ; the cells to the right of it
        sec
        sbc cell
@more:  sta count
        cmp #64
        bcc :+
        lda #63
:       sta keepY
        ora #$40
        jsr Put
        ldx #8
@zero:  lda #0
        jsr Put
        dex
        bne @zero
        lda count
        sec
        sbc keepY
        bne @more
        rts

        .include "docfile.inc"

Head:           .word typed
                .byte 3, 21, $BF
HEAD_N          = * - Head
Type:           .byte $83, 7, 1                 ; USR; a program's data; VLIR
                .word 0, $FFFF, 0
                .assert * - Type = O_CLASS - O_TYPE, error, "paint.s: Type"
                .byte "Paint Image V1.1"
TYPE_N          = * - Type
Parent:         .byte "geoPaint    V2.0"
PARENT_N        = * - Parent
Author:         .byte "GUlliver"
AUTHOR_N        = * - Author
IconLines:      .byte 12, 30, 48
ICON_LINES      = * - IconLines
TAsk:           .byte "Save for geoPaint as", 0
NoName:         .byte "Picture", 0
NoNameEnd:

pic:            .res 1, 0       ; the picture's number
from:           .res 2, 0       ; its next line
high:           .res 1, 0       ; its lines to come
record:         .res 1, 0
cell:           .res 1, 0
count:          .res 1, 0
keepY:          .res 1, 0
lines:          .res 1, 0       ; (DocFile)
