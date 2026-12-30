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

        .import FileEngine, place, typed, title, docDrive, entry, OwnUrl, PageFlush, docAt, PicFind, selFrom, selUntil
        .import at, style, shown, inList, some, breaks, full, docMode, docOpen, oldDrive, picCells, picHigh
        .import Put, Style, TextRun, PicSize, IconRow
        .importzp cp, sp
        .export GwByte, GwOut

SaveFile        = $C1ED         ; GEOS jump table
OpenDisk        = $C2A1
OpenRecordFile  = $C274
AppendRecord    = $C289
WriteRecord     = $C28F
PointRecord     = $C280
GetCharWidth    = $C1C9
BUF             = $6000
NAME_MAX        = 16
RECORDS         = 127           ; geoWrite keeps them all
PAGES_MAX       = 61
PIC_REC         = 64            ; the first picture's record
PAGE_WIDTH      = 472           ; of 480 dots
LINES_MAX       = 64            ; of 11 dots, of the page's 752
LINE_HIGH       = 11
PAGE_BYTES      = 3600          ; a page ends at the next word or line then
O_ICON          = $05           ; a header block's places
O_TYPE          = $44
O_CLASS         = $4D
O_AUTHOR        = $61
O_PARENT        = $75
O_FIRST         = $89
O_HEIGHT        = $90
O_INFO          = $A0
INFO_MAX        = 95
month           = year + 1
day             = year + 2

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

Write:  lda curDrive
        sta oldDrive
        lda docDrive
        jsr SetDevice
        jsr OpenDisk
        txa
        bne @not
        LoadW r0, place         ; an empty file of that name (one that was there goes): its
        lda #FO_WRITE           ; folder is made the open one by it
        sta r2L
        lda #FE_OPEN
        jsr FileEngine
        cpx #0
        bne @not
        tay
        lda #FE_CLOSE
        jsr FileEngine
        txa
        bne @not
        LoadW r0, place
        LoadW r1, typed         ; (its name as GEOS has it)
        lda #FE_SELECT
        jsr FileEngine
        txa
        bne @not
        LoadW r0, typed
        jsr DeleteFile
        txa
        bne @not
        jsr Header
        LoadW r9, BUF
        lda #0
        sta r10L
        jsr SaveFile
        inc docOpen
        txa
        bne @not
        LoadW r0, typed
        jsr OpenRecordFile
        txa
        bne @not
        lda #RECORDS
        sta lines
@rec:   jsr AppendRecord
        txa
        bne @not
        dec lines
        bne @rec
        jmp Pages
@not:   lda #0                  ; (the message for all of these: copy.s)
        tay
        sec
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
        jmp Put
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

; Header: the file's header block in BUF.
Header: ldx #0
        txa
@clear: sta BUF,x
        inx
        bne @clear
        ldx #HEAD_N - 1
@head:  lda Head,x
        sta BUF,x
        dex
        bpl @head
        ldx #62                 ; the icon: a sheet with lines
@icon:  lda IconRow,x
        cpx #3
        bcc @edge
        cpx #60
        bcc :+
@edge:  lda #$FF
:       sta BUF + O_ICON,x
        dex
        bpl @icon
        ldx #ICON_LINES - 1
@line:  ldy IconLines,x
        lda #$9F
        sta BUF + O_ICON,y
        lda #$FF
        sta BUF + O_ICON + 1,y
        lda #$F9
        sta BUF + O_ICON + 2,y
        dex
        bpl @line
        ldx #TYPE_N - 1
@type:  lda Type,x
        sta BUF + O_TYPE,x
        dex
        bpl @type
        ldx #PARENT_N - 1
@parent:
        lda Parent,x
        sta BUF + O_PARENT,x
        dex
        bpl @parent
        ldx #AUTHOR_N - 1
@author:
        lda Author,x
        sta BUF + O_AUTHOR,x
        dex
        bpl @author
        inc BUF + O_FIRST       ; (the first page is 1)
        lda #<752
        sta BUF + O_HEIGHT
        lda #>752
        sta BUF + O_HEIGHT + 1
        jsr OwnUrl              ; its info: where it is from
        ldy #0
@info:  lda (sp),y
        beq @r
        sta BUF + O_INFO,y
        iny
        cpy #INFO_MAX
        bcc @info
@r:     rts

Head:           .word typed
                .byte 3, 21, $BF
HEAD_N          = * - Head
Type:           .byte $83, 7, 1                 ; USR; a program's data; VLIR
                .word 0, $FFFF, 0
                .assert * - Type = O_CLASS - O_TYPE, error, "save.s: Type"
                .byte "Write Image V2.0"
TYPE_N          = * - Type
Parent:         .byte "geoWrite    V2.1"
PARENT_N        = * - Parent
Author:         .byte "GUlliver"
AUTHOR_N        = * - Author
IconLines:      .byte 12, 21, 30, 39, 48
ICON_LINES      = * - IconLines
Ruler:          .byte ESC_RULER
                .word 0, 479
                .word 479, 479, 479, 479, 479, 479, 479, 479
                .word 0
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
