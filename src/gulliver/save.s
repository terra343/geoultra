; GUlliver: the page as a geoWrite 2.1 document (docs/design/GULLIVER.md "Copy and save"). It
; waits in the REU like copy.s, whose text and picture code makes the contents: copy.s fetches
; this below itself, in the end of its buffer (Doc), for the name's box and for the text's
; pages; the pictures follow when it is gone, for they need all of the buffer (DocPics).
; The format: docs/reference/FILE_FORMATS.md 2.8. The drive's open folder gets the file.
; Own code.

        .include "geos.inc"
        .include "web.inc"
        .include "doc.inc"
        .include "engine.inc"

        .import FromSel, SelOrder
        .export docSel
        .import FileEngine, place, typed, title, docDrive, entry, OwnUrl, PageFlush, docAt, PicFind, selFrom, selUntil
        .import at, style, shown, inList, some, breaks, full, docMode, docOpen, oldDrive, picCells, picHigh
        .import Put, Style, TextRun, PicSize, IconRow
        .importzp cp, sp
        .export GwByte, GwOut

WriteRecord     = $C28F
PointRecord     = $C280
GetCharWidth    = $C1C9
NAME_MAX        = 16
RECORDS         = 127           ; geoWrite keeps them all
PAGES_MAX       = 61
PIC_REC         = 64            ; the first picture's record
PAGE_WIDTH      = 472           ; of 480 dots
LINES_MAX       = 64            ; of 11 dots, of the page's 752
LINE_HIGH       = 11
PAGE_BYTES      = 3600          ; a page ends at the next word or line then
RUN_BYTES       = $0F00         ; and in the middle of a word; behind it a style still fits below DOCX ($7000)
month           = year + 1
day             = year + 2

        .segment "BSS"

docSel:         .res 1          ; not 0: only what is selected (gulliver.s)

        .segment "DOCX"

.macro Text at                  ; A/Y = a text
        lda #<(at)
        ldy #>(at)
.endmacro

; (copy.s.) `entry`: DOC_PREP: a name for it and, C set, A/Y = the place box's title (down.s
; has the box: `place`); DOC_WRITE: the file. C clear: the text is written, the file open; C
; set: what went wrong (A/Y).
        lda entry
        cmp #DOC_WRITE
        beq Write
        ldx #0                  ; the name: the title's start
        ldy #0
@name:  lda title,y
        beq @pad
        iny
        cmp #' '
        bcc @name
        cmp #127
        bcs @name
        cmp #'/'                ; (the place box would take it for a folder's end)
        bne :+
        txa
        beq @name               ; (none at the start)
        lda #'-'
:       sta typed,x
        inx
        cpx #NAME_MAX
        bcc @name
@pad:   lda #0
        sta typed,x
        dex
        bmi @drive
        lda typed,x
        cmp #' '
        beq @pad
@drive: Text TAsk
        sec
        rts

Write:  jsr DocFile
        bcc Pages
        rts

; Pages: the title, the address and the date, then the text, a record a page. C clear, or
; set: an error (A/Y = 0).
Pages:  ldx #STATE_N - 1
        lda #0
@clear: sta State,x
        dex
        bpl @clear
        jsr PageFlush
        lda currentMode
        sta oldMode
        jsr NewPage
        LoadW sp, title
        lda #SET_BOLD
        jsr Line
        jsr OwnUrl              ; (sp)
        lda #0
        jsr Line
        lda year
        ldx #DateY - TDate
        jsr Two
        lda month
        ldx #DateM - TDate
        jsr Two
        lda day
        ldx #DateD - TDate
        jsr Two
        LoadW sp, TDate
        lda #SET_ITALIC
        jsr Line
        lda #CR
        jsr GwOut
        lda #0                  ; all of the page
        sta selFrom
        sta selFrom + 1
        sta at
        sta at + 1
        sta style
        sta inList
        lda docAt
        sta selUntil
        lda docAt + 1
        sta selUntil + 1
        lda docSel              ; or what is selected
        beq :+
        jsr SelOrder
        jsr FromSel
:
        lda full
        bne @end
        jsr TextRun
@end:   lda oldMode
        sta currentMode
        lda error
        bne @bad
        lda full                ; (61 pages: the last one is written)
        bne @ok
        jsr Put
        jsr WordHere
        jsr WritePage
        lda error
        bne @bad
@ok:    clc
        rts
@bad:   lda #0
        tay
        sec
        rts

; Line: the text sp in the style A and a line's end; an empty one: nothing.
Line:   pha
        ldy #0
        lda (sp),y
        bne :+
        pla
        rts
:       pla
        sta shown
        jsr Style
        ldy #0
@c:     sty index
        lda (sp),y
        beq @end
        jsr GwOut
        ldy index
        iny
        bne @c
@end:   lda #CR
        jmp GwOut

; Two: A in two digits at TDate + X.
Two:    ldy #'0'
@ten:   cmp #10
        bcc @is
        sbc #10
        iny
        bne @ten
@is:    ora #'0'
        sta TDate + 1,x
        tya
        sta TDate,x
        rts

; GwOut: A = a letter, or CR, into the document (copy.s has written its style). The page's
; width and lines are counted as geoWrite lays them out, to end a page at a word.
GwOut: sta letter
        cmp #CR
        bne @letter
        ldx shown               ; (none at a page's top)
        inx                     ; ($FF: none yet)
        beq @r
        jsr Put
        lda #0
        sta wide
        sta wide + 1
        jsr WordHere
        jsr LineHere
        lda #1
@down:  clc
        adc lines
        sta lines
        cmp #LINES_MAX
        bcs @full
        lda cp                  ; or too many bytes
        cmp #<(BUF + PAGE_BYTES)
        lda cp + 1
        sbc #>(BUF + PAGE_BYTES)
        bcs @full
@r:     rts
@full:  jmp PageTop
@letter:
        lda shown
        sta currentMode
        lda letter
        jsr GetCharWidth
        sta width
        clc
        adc wide
        sta wide
        bcc :+
        inc wide + 1
:       lda letter
        cmp #' '
        beq @space
        lda wide
        cmp #<PAGE_WIDTH
        lda wide + 1
        sbc #>PAGE_WIDTH
        bcc @fits
        lda word                ; the word goes to the next line; one that is longer
        cmp lineAt              ; than a line is cut here
        bne :+
        lda word + 1
        cmp lineAt + 1
        bne :+
        jsr WordHere
:       lda word
        sta lineAt
        lda word + 1
        sta lineAt + 1
        lda wordWide
        clc
        adc width
        sta wide
        lda #0
        adc wordWide + 1
        sta wide + 1
        inc lines
        lda lines
        cmp #LINES_MAX
        bcc @fits
        jsr PageEnd
@fits:  lda wordWide
        clc
        adc width
        sta wordWide
        bcc :+
        inc wordWide + 1
:       lda letter
        jsr Put
        lda cp + 1              ; (a run of letters without an end: @down never sees it)
        cmp #>(BUF + RUN_BYTES)
        bcs @run
        rts
@run:   jsr WordHere            ; (WritePage writes up to the word)
        jmp PageTop
@space: jsr Put
        jsr WordHere
        lda #0
        jmp @down

; WordHere, LineHere: a word, a line begins at cp.
WordHere:
        lda cp
        sta word
        lda cp + 1
        sta word + 1
        lda shown
        sta wordStyle
        lda #0
        sta wordWide
        sta wordWide + 1
        rts
LineHere:
        lda cp
        sta lineAt
        lda cp + 1
        sta lineAt + 1
        rts

; PageTop: the page ends here, between two letters: the next one brings its style.
PageTop:
        jsr WritePage
        lda #$FF
        sta shown
; NewPage: the ruler at the buffer's start.
NewPage:
        LoadW cp, BUF
        ldx #0
@ruler: stx index
        lda Ruler,x
        jsr Put
        ldx index
        inx
        cpx #RULER_LEN
        bcc @ruler
        lda #0
        sta lines
        jsr WordHere
        jmp LineHere

; PageEnd: the page ends before the word, which goes to the next one.
PageEnd:
        lda cp
        sta tailEnd
        lda cp + 1
        sta tailEnd + 1
        lda word
        sta sp
        lda word + 1
        sta sp + 1
        lda wordStyle
        sta tailStyle
        lda wordWide
        pha
        lda wordWide + 1
        pha
        jsr WritePage           ; (keeps the word, but for the last page)
        jsr NewPage
        pla
        sta wordWide + 1
        pla
        sta wordWide
        jsr @end
        beq @style              ; (nothing of it yet: the style there is)
        ldy #0
        lda (sp),y
        cmp #NEWCARDSET
        beq @tail               ; (it brings its own: never two in a row)
        lda tailStyle
        jmp @put
@style: lda shown
@put:   jsr Style
@tail:  jsr @end
        beq @r
        ldy #0
        lda (sp),y
        jsr Put
        inc sp
        bne @tail
        inc sp + 1
        bne @tail
@end:   lda sp
        cmp tailEnd
        bne @r
        lda sp + 1
        cmp tailEnd + 1
@r:     rts

; WritePage: the buffer up to the word as the next page; `full` after the last one there can be.
WritePage:
        lda full
        bne @r
        lda page
        cmp #PAGES_MAX - 1
        bne :+
        lda word                ; (the document's end)
        sta r0L
        lda word + 1
        sta r0H
        ldy #0
        tya
        sta (r0),y
        inc word
        bne :+
        inc word + 1
:       lda page
        jsr PointRecord
        lda word
        sta r2L
        lda word + 1
        sec
        sbc #>BUF
        sta r2H
        LoadW r7, BUF
        jsr WriteRecord
        inc page
        txa
        sta error
        bne @full
        lda page
        cmp #PAGES_MAX
        bcc @r
@full:  lda #$FF
        sta full
@r:     rts
        .assert <BUF = 0, error, "save.s: WritePage"

; GwByte: a byte of the page (copy.s One): after a link that is a loaded picture, the picture.
; Keeps A.
GwByte:
        cmp #DOC_LINK
        bne :+
        inc link
        bne :+
        inc link + 1
:       cmp #DOC_LINKEND
        beq :+
        rts
:       lda link                ; (counted from 1, as PicFind has them)
        ldx link + 1
        jsr PicFind
        bcc :+
        jmp @not
:
        stx index
        jsr PicSize
        lda #CR
        jsr GwOut
        lda picHigh             ; its height in lines
        clc
        adc #LINE_HIGH - 1
        ldx #0
        sec
@div:   sbc #LINE_HIGH
        bcc @lines
        inx
        bne @div
@lines: stx width
        txa
        clc
        adc lines
        cmp #LINES_MAX
        bcc :+
        jsr PageTop
:       ldx shown               ; (a page begins with a style)
        inx                     ; ($FF: none yet)
        bne :+
        lda #0
        sta shown
        jsr Style
:       lda #ESC_GRAPHICS
        jsr Put
        lda picCells
        jsr Put
        lda picHigh
        jsr Put
        lda #0
        jsr Put
        lda index
        clc
        adc #PIC_REC
        jsr Put
        lda lines
        clc
        adc width
        sta lines
        lda #CR
        jsr GwOut
        lda #0                  ; the page's own line end is not needed
        sta breaks
        sta some
@not:   lda #DOC_LINKEND
@r:     rts

        .include "docfile.inc"

Head:           .word typed
                .byte 3, 21, $BF
HEAD_N          = * - Head
Type:           .byte $83, 7, 1                 ; USR; a program's data; VLIR
                .word 0, $FFFF, 0
                .assert * - Type = O_CLASS - O_TYPE, error, "save.s: Type"
                .byte "Write Image V2.1"      ; (V2.0: geoWrite 2.1 asks to convert it)
TYPE_N          = * - Type
Parent:         .byte "geoWrite    V2.1"
PARENT_N        = * - Parent
Author:         .byte "GUlliver"
AUTHOR_N        = * - Author
IconLines:      .byte 12, 21, 30, 39, 48
ICON_LINES      = * - IconLines
Ruler:          .byte ESC_RULER
                .word 80, 560           ; (V2.1: of a page 640 dots wide, an inch from its edge)
                .word 560, 560, 560, 560, 560, 560, 560, 560
                .word 80
                .byte $10, 0, 0, 0
RULER_LEN       = * - Ruler
                .assert RULER_LEN = 27, error, "save.s: Ruler"
TAsk:           .byte "Save for geoWrite as", 0
TDate:          .byte "Saved 20"
DateY:          .byte "00-"
DateM:          .byte "00-"
DateD:          .byte "00", 0

; Its variables, in memory only while it runs.
State:
link:           .res 2, 0       ; the page's links up to here
page:           .res 1, 0
error:          .res 1, 0
lines:          .res 1, 0       ; the page's
wide:           .res 2, 0       ; the line's dots
STATE_N         = * - State
width:          .res 1, 0       ; the letter's
letter:         .res 1, 0
word:           .res 2, 0       ; where the last word begins
wordStyle:      .res 1, 0
wordWide:       .res 2, 0       ; its dots
lineAt:         .res 2, 0       ; where the line begins
tailEnd:        .res 2, 0
tailStyle:      .res 1, 0
index:          .res 1, 0
oldMode:        .res 1, 0
