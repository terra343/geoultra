; lp: files, or the input (a pipe or a < file), printed as text with the
; printer driver chosen in GEOS; an external gush command in /e/bin
; (docs/reference/GUSH_COMMANDS.md). It draws the lines itself in gush's
; letters, 80 columns of 6 dots, and prints them as graphics: so every
; GEOS driver will do, also one without StartASCII (GU PDF), and through
; the print queue as from any program. Each file starts on a new page.
; A document (geoWrite) or text scrap: `cat NAME | lp`.
;
; Memory: a printer driver runs at $7900-$7F3F and wants a work buffer of
; 1920 bytes, and gush keeps its screen's text and its paths at
; $6000-$7F3F. So both live in the REU, in gush's bank 3 (prog.s
; HIGH_BANK, globs.s's list: neither at work while a command like this
; one runs), and Flip swaps them in for each call of the driver only.
; Between a Flip and the next nothing of gush's may be called.
; Own code, GeoUltra.

        .include "geos.inc"
        .include "gushapi.inc"

CHUNK           = 256
COLUMNS         = 80            ; letters on a line
LINE_CARDS      = COLUMNS * 6 / 8       ; its width on paper
PITCH           = 10            ; dots from line to line (letters are 8 high)
MARGIN          = 3             ; cards left empty at a page's top and bottom
ROW_CARDS       = 80            ; PrintBuffer's row
DRAWN_LEN       = 512           ; LINE_CARDS cards and more, whole pages
COUNT_EACH      = 8             ; lines from count to count (a power of 2)
TAB             = 9
FF              = 12

DRIVER          = $7900         ; HG2G "Printer drivers": the entries
InitForPrint    = DRIVER
StartPrint      = DRIVER + 3
PrintBuffer     = DRIVER + 6
StopPrint       = DRIVER + 9
GetDimensions   = DRIVER + 12
WORK_LEN        = 1920
WORK            = DRIVER - WORK_LEN
FLIP_LEN        = $7F40 - WORK
FLIP_BANK       = 3             ; (gush's prog.s HIGH_BANK)

guLang          = $C0ED         ; the info block: the language's bank
REU_TEXTS_EN    = 12            ; (reumap.inc REU_TEXTS)
COLS80          = 0             ; (gushletters.inc: 6 pixels a letter)

GetFile         = $C208         ; GEOS jump table
OpenDisk        = $C2A1
SwapRAM         = $C2CE

        .segment "ZEROPAGE"

src:            .res 2
dst:            .res 2
glyph:          .res 2
bits:           .res 2

        .segment "CODE"

        .byte "GCMD", GU_API_VERSION
        jmp Main

; Main: each file named, else the input. C as the last error left it.
Main:   lda #0
        sta state
        sta pages
        sta pages+1
        sta lines
        sta lines+1
        sta length
        sta wasCr
        jsr Letters             ; (the language's, in the font)
        jsr GU_ARGC
        sta argc
        cmp #2
        bcs @files
        jsr Input
        jmp @ended
@files: lda #1
        sta word
@file:  jsr File
        bcs @ended
        jsr EndPage             ; (the next file: a new page)
        bcs @ended
        inc word
        lda word
        cmp argc
        bcc @file
        clc
@ended: php                     ; (after an error too: what is printed
        jsr EndPage             ; stays a whole page)
        bcc :+
        plp
        sec
        rts
:       plp
        bcc Report
        rts

; Report: "N pages". C clear.
Report: lda lines               ; (over the count of lines)
        cmp #COUNT_EACH
        lda lines+1
        sbc #0
        bcc :+
        lda #0
        jsr GU_COLUMN
:       lda pages
        cmp #1
        bne @many
        lda pages+1
        bne @many
        lda #<(TX_BASE + T_SH_LP_PAGE)
        ldy #>(TX_BASE + T_SH_LP_PAGE)
        bne @say                ; (always)
@many:  lda #<(TX_BASE + T_SH_LP_PAGES)
        ldy #>(TX_BASE + T_SH_LP_PAGES)
@say:   jsr Out
        lda pages
        sta r0L
        lda pages+1
        sta r0H
        lda #0
        sta r1L
        sta r1H
        lda #1
        jsr GU_DECIMAL
        jsr Tail
        ldy #3                  ; (what is left of a longer count)
@blank: sty at
        lda #' '
        jsr GU_PUTC
        ldy at
        dey
        bne @blank
        jsr GU_NEWLINE
        clc
        rts

; Count: another line printed; each COUNT_EACH: "N lines", over the one
; before. Destroys A, X, Y, r0, r1.
Count:  inc lines
        bne :+
        inc lines+1
:       lda lines
        and #COUNT_EACH - 1
        bne @end
        jsr GU_COLUMN           ; (A 0)
        lda #<(TX_BASE + T_SH_LP_LINES)
        ldy #>(TX_BASE + T_SH_LP_LINES)
        jsr Out
        lda lines
        sta r0L
        lda lines+1
        sta r0H
        lda #0
        sta r1L
        sta r1H
        lda #1
        jsr GU_DECIMAL
        jmp Tail
@end:   rts

; Input: the input printed. C set: none given, or an error (said).
Input:  jsr Chunk
        jsr GU_READIN
        bcs @none
        txa
        bne @err
        jsr Lines
        bcs @bad
        lda more
        bne Input
        rts                     ; (C clear)
@none:  lda #<(TX_BASE + T_SH_LP_NOINPUT)
        ldy #>(TX_BASE + T_SH_LP_NOINPUT)
        jsr Say
@bad:   sec
        rts
@err:   ldy #$FF
        jsr GU_FAIL
        sec
        rts

; Chunk: r1/r2 for a read of CHUNK bytes into buf.
Chunk:  lda #<buf
        sta r1L
        lda #>buf
        sta r1H
        lda #<CHUNK
        sta r2L
        lda #>CHUNK
        sta r2H
        rts

; File: word `word` opened and printed. C set: an error (said).
File:   ldx word
        jsr GU_ARG              ; r0: the path
        lda #FO_READ
        sta r2L
        lda #FE_OPEN
        jsr GU_FILEENGINE
        sta handle
        txa
        bne @err
@read:  jsr Chunk
        ldy handle
        lda #FE_READ
        jsr GU_FILEENGINE
        txa
        bne @failed
        jsr Lines
        bcs @bad                ; (said)
        lda more
        bne @read
        jsr @close
        clc
        rts
@bad:   jsr @close
        sec
        rts
@failed:
        stx error
        jsr @close
        ldx error
@err:   cpx #STRUCT_MISMAT      ; (a VLIR file: no stream)
        beq @doc
        ldy word
        jsr GU_FAIL
        sec
        rts
@doc:   lda #<(TX_BASE + T_SH_LP_DOC)
        ldy #>(TX_BASE + T_SH_LP_DOC)
        jsr Out
        ldx word
        jsr GU_ARG
        lda r0L
        ldy r0H
        jsr GU_PRINT
        jsr Tail
        jsr GU_NEWLINE
        sec
        rts
@close: ldy handle
        lda #FE_CLOSE
        jmp GU_FILEENGINE

; Lines: the r2 bytes in buf printed; more = 0 at the end (r2 = 0; the
; last line then printed without its CR). C set: an error (said).
Lines:  lda r2L
        ora r2H
        sta more
        beq @last
        lda r2L                 ; (256: 0, the loop's end)
        sta bufEnd
        lda #0
        sta bufAt
@byte:  ldx bufAt
        lda buf,x
        jsr Char
        bcs @end
        inc bufAt
        lda bufAt
        cmp bufEnd
        bne @byte
        clc
@end:   rts
@last:  lda length
        beq @none
        jmp EndLine
@none:  clc
        rts

; Char: A added to the line; CR, LF and CR LF end one, FF the page. C set:
; an error (said).
Char:   cmp #' '
        bcs @sign
        cmp #CR
        beq @cr
        cmp #LF
        beq @lf
        ldy #0
        sty wasCr
        cmp #TAB
        beq @tab
        cmp #FF
        beq @ff
@skip:  clc                     ; (other control codes: nothing)
        rts
@cr:    sta wasCr
        jmp EndLine
@lf:    lda wasCr               ; (CR LF: one end)
        bne @was
        jmp EndLine
@was:   lda #0
        sta wasCr
        clc
        rts
@ff:    lda length
        beq :+
        jsr EndLine
        bcs @out
:       jmp EndPage
@tab:   lda #' '                ; to the next column of 8
        jsr @sign
        bcs @out
        lda length
        and #7
        bne @tab
        clc
@out:   rts
@sign:  ldy #0
        sty wasCr
        ldx length
        cpx #COLUMNS
        bcc @put
        jsr Wrap                ; (A kept)
        bcs @out
        cmp #' '                ; (the space at the break goes)
        bne :+
        lda length
        beq @skip
        lda #' '
:       ldx length
@put:   sta line,x
        inc length
        clc
        rts

; Wrap: the full line printed up to its last space (A, the next letter, a
; space: all of it), the rest the next one's start. A line without a
; space is cut. A kept. C set: an error (said).
Wrap:   sta next
        ldx #COLUMNS
        cmp #' '
        beq @whole
@back:  dex
        beq @whole              ; (one at the very start does not count)
        lda line,x
        cmp #' '
        bne @back
        stx length              ; the line without the space
        inx
        ldy #0
@rest:  cpx #COLUMNS
        beq :+
        lda line,x
        sta kept,y
        inx
        iny
        bne @rest               ; (always)
:       sty keptLen
        jsr EndLine
        bcs @bad
        ldy keptLen
        sty length
        beq @done
@copy:  lda kept-1,y
        sta line-1,y
        dey
        bne @copy
@done:  lda next
        clc
        rts
@whole: ldx #COLUMNS
        stx length
        jsr EndLine
        lda next
@bad:   rts

; EndLine: the line's `length` letters on paper and length = 0; a page is
; started first when there is none, and ended when it is full. C set: an
; error (said).
EndLine:
        lda state
        cmp #2
        beq :+
        jsr NewPage
        bcs @bad
:       jsr Draw
        lda #0
        sta length
        sta scan
@scan:  jsr Scan                ; its PITCH rows of dots
        bcs @bad
        inc scan
        lda scan
        cmp #PITCH
        bcc @scan
        jsr Count
        dec linesLeft
        bne @ok
        jmp EndPage
@ok:    clc
@bad:   rts

; Draw: the line's letters as LINE_CARDS cards in `drawn`.
Draw:   lda #<drawn
        sta dst
        lda #>drawn
        sta dst+1
        ldx #>DRAWN_LEN
        ldy #0
        tya
@clear: sta (dst),y
        iny
        bne @clear
        inc dst+1
        dex
        bne @clear
        lda #>drawn
        sta dst+1
        stx at                  ; (X 0)
        stx shift
@letter:
        ldx at
        cpx length
        beq @end
        lda line,x
        jsr Glyph
        beq @next               ; (a space)
        ldy #7
@row:   lda (glyph),y
        sta bits
        lda #0
        sta bits+1
        ldx shift
        beq @put
@sh:    lsr bits
        ror bits+1
        dex
        bne @sh
@put:   lda (dst),y
        ora bits
        sta (dst),y
        lda bits+1
        beq @no
        sty row
        tya                     ; the next card's
        ora #8
        tay
        lda (dst),y
        ora bits+1
        sta (dst),y
        ldy row
@no:    dey
        bpl @row
@next:  inc at
        lda shift               ; six dots on
        clc
        adc #6
        cmp #8
        bcc :+
        sbc #8
        pha
        lda dst
        clc
        adc #8
        sta dst
        bcc @same
        inc dst+1
@same:  pla
:       sta shift
        jmp @letter
@end:   rts

; Glyph: glyph = letter A's 8 rows; Z set: a space. One the font has not:
; "?". Destroys A, X.
Glyph:  cmp #' '
        beq @end
        cmp #127                ; (127: the font's cursor)
        beq @not
        cmp lettersEnd
        bcc @has
@not:   lda #'?'
@has:   sec
        sbc #' '
        ldx #0
        stx glyph+1
        .repeat 3
        asl a
        rol glyph+1
        .endrepeat
        clc
        adc #<Font
        sta glyph
        lda glyph+1
        adc #>Font
        sta glyph+1             ; (never 0: Z clear)
@end:   rts

; Scan: the drawn line's row of dots `scan` (8 up: empty) as the paper's
; next one; the eighth of a card row prints it. C set: an error (said).
Scan:   lda scan
        cmp #8
        bcs @done
        adc #<drawn             ; (C clear)
        sta src
        lda #>drawn
        adc #0
        sta src+1
        lda leftLo
        clc
        adc paperRow
        sta dst
        lda leftHi
        adc #0
        sta dst+1
        ldx #LINE_CARDS
        ldy #0
@card:  lda (src),y
        sta (dst),y
        tya
        clc
        adc #8
        tay
        bcc :+
        inc src+1
        inc dst+1
:       dex
        bne @card
@done:  inc paperRow
        lda paperRow
        cmp #8
        bcs PutRow
        rts                     ; (C clear)

; PutRow: `paper`, a row of cards, to the driver, and empty again. C set:
; an error (never: PrintBuffer gives none).
PutRow: jsr Flip
        jsr Rows
        lda #0
        sta r2L                 ; (no colours)
        sta r2H
        jsr PrintBuffer
        jsr Flip
; NoRow: `paper` empty, paperRow 0. C clear.
NoRow:  lda #<paper
        sta dst
        lda #>paper
        sta dst+1
        ldx #>(ROW_CARDS * 8)   ; 2 pages and a half
        ldy #0
        sty paperRow
        tya
@page:  sta (dst),y
        iny
        bne @page
        inc dst+1
        dex
        bne @page
@rest:  sta (dst),y
        iny
        cpy #<(ROW_CARDS * 8)
        bne @rest
        clc
        rts

; Rows: r0 = `paper`, r1 = the driver's work buffer.
Rows:   lda #<paper
        sta r0L
        lda #>paper
        sta r0H
        lda #<WORK
        sta r1L
        lda #>WORK
        sta r1H
        rts

; NewPage: the driver loaded for the first one; the page started, its top
; margin. C set: an error (said).
NewPage:
        lda state
        bne @page
        jsr Load
        bcs @bad
        inc state               ; 1: the driver is there
@page:  jsr NoRow
        jsr Flip
        jsr Rows
        jsr StartPrint
        stx error
        jsr Flip
        ldx error
        bne @err
        inc state               ; 2: a page begun
        inc pages
        bne :+
        inc pages+1
:       lda perPage
        sta linesLeft
        lda #MARGIN
        sta count
@top:   jsr PutRow
        dec count
        bne @top
        clc
        rts
@err:   jsr PrintErr
@bad:   sec
        rts

; PrintErr: the driver's error X said.
PrintErr:
        cpx #DEV_NOT_FOUND
        bne @other
        lda #<(TX_BASE + T_SH_LP_ANSWER)
        ldy #>(TX_BASE + T_SH_LP_ANSWER)
        jmp Say
@other: ldy #$FF
        jmp GU_FAIL

; EndPage: the page ended, when one is begun. C set: an error (said).
EndPage:
        lda state
        cmp #2
        bne @none
        dec state
        lda paperRow
        beq :+
        jsr PutRow
:       jsr Flip
        jsr Rows
        jsr StopPrint
        stx error
        jsr Flip
        ldx error
        beq @none
        jsr PrintErr
        sec
        rts
@none:  clc
        rts

; Load: the driver PrntFilename names, from the current drive or drive E
; (FindFile), and the page's size: perPage lines, the paper's column for
; the first letter (leftLo/Hi). C set: no driver (said).
Load:   jsr Flip
        jsr OpenDisk            ; (GetFile reads its directory; no disk
        lda #0                  ; there: drive E's driver)
        sta r0L
        lda #<PrntFilename
        sta r6L
        lda #>PrntFilename
        sta r6H
        jsr GetFile
        stx error
        txa
        bne @flip
        jsr InitForPrint
        jsr GetDimensions       ; X, Y: the paper in cards
        stx wide
        sty high
@flip:  jsr Flip
        lda error
        beq :+
        lda #<(TX_BASE + T_SH_LP_DRIVER)
        ldy #>(TX_BASE + T_SH_LP_DRIVER)
        jsr Say
        sec
        rts
:       ldx #0                  ; the lines: (high - 2 * MARGIN) * 8 / PITCH
        stx dst+1
        lda high
        sec
        sbc #2 * MARGIN
        .repeat 3
        asl a
        rol dst+1
        .endrepeat
@line:  sec
        sbc #PITCH
        bcs @one
        dec dst+1
        bmi @paper
@one:   inx
        bne @line               ; (always)
@paper: stx perPage
        ldx #0                  ; the letters in its middle
        stx dst+1
        lda wide
        sec
        sbc #LINE_CARDS
        bcs :+
        lda #0                  ; (a narrower one: at its left edge)
:       lsr a
        .repeat 3
        asl a
        rol dst+1
        .endrepeat
        clc
        adc #<paper
        sta leftLo
        lda dst+1
        adc #>paper
        sta leftHi
        clc
        rts

; Flip: gush's memory from WORK up and the driver with its work buffer,
; swapped with the REU. Destroys A, X, Y, r0-r3.
Flip:   lda #<WORK
        sta r0L
        sta r1L
        lda #>WORK
        sta r0H
        sta r1H
        lda #<FLIP_LEN
        sta r2L
        lda #>FLIP_LEN
        sta r2H
        lda #FLIP_BANK
        sta r3L
        jmp SwapRAM

        .include "gushtext.inc"

Font:
        .include "gushfont.inc"
        .include "gushletters.inc"
        .segment "BSS"

argc:           .res 1
lettersEnd:     .res 1          ; the code after the language's last letter
word:           .res 1
handle:         .res 1
error:          .res 1
more:           .res 1          ; 0: the input's end
bufAt:          .res 1
bufEnd:         .res 1
state:          .res 1          ; 0: no driver yet, 1: loaded, 2: a page begun
pages:          .res 2
lines:          .res 2          ; printed, for the count
length:         .res 1          ; the letters in `line`
wasCr:          .res 1          ; not 0: the byte before was a CR
next:           .res 1          ; Wrap's
keptLen:        .res 1
at:             .res 1          ; Draw's
shift:          .res 1
row:            .res 1
scan:           .res 1          ; the line's row of dots, 0 to PITCH - 1
paperRow:       .res 1          ; the next one in `paper`, 0-7
linesLeft:      .res 1          ; on this page
perPage:        .res 1
count:          .res 1
wide:           .res 1          ; the paper in cards
high:           .res 1
leftLo:         .res 1
leftHi:         .res 1
line:           .res COLUMNS
kept:           .res COLUMNS
buf:            .res CHUNK
drawn:          .res DRAWN_LEN
paper:          .res ROW_CARDS * 8
