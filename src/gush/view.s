; gush: cat and more (docs/design/GUSH.md, "Commands"; overlay 5, ovl.s;
; until 2026-12-24 in files.s). Files are read as streams through the file
; engine (or redir.s, for the input). A geoWrite document (class "Write
; Image") is a VLIR file, which the engine's streams refuse: its pages are
; read block by block here; its text and a text scrap's are shown without
; their rulers, font and picture escapes, wrapped at words on the screen
; (#84; geoShell has the idea of such viewers, none of its code or texts is
; used). The formats: docs/reference/GEOS_REFERENCE.md "geoWrite documents",
; and tools/gwtool.py for 1.x documents. Own code.

        .include "geos.inc"
        .include "gush.inc"

        .import ConPut, ConNewLine, conCol, sinkOn
        .import FileEngine, argc, ArgR0, Print, Fail
        .import inHandle, ReadIn
        .export Ov_CmdCat := CmdCat
        .export Ov_CmdMore := CmdMore

GetNextChar     = $C2A7         ; GEOS jump table
GetBlock        = $C1E4
FindFile        = $C20B
SetDevice       = $C2B0
OpenDisk        = $C2A1
MORE_ROWS       = ROWS_TEXT - 1 ; more: a page, then the question
CLASS_LEN       = 12            ; a class without its version
VER_AT          = O_GHFNAME + CLASS_LEN + 1     ; the version's digit
WRITE_PAGES     = 61            ; geoWrite: records 0-60 are its pages
V1_RULER        = 20            ; 1.x: a ruler's bytes, without an escape at
                                ; a page's start
SCRAP_HEAD      = 2             ; a text scrap: its length first
ESC_NEWCARDSET  = NEWCARDSET    ; geoWrite's escapes: this, ESC_GRAPHICS, ESC_RULER
PAGE_BREAK      = 12
.if SCREENS
WORD_MAX        = 80            ; (the wider screen's)
.else
WORD_MAX        = COLS          ; a word kept for the wrapping
.endif

        .segment "OV5"                 ; (overlay 5, ovl.s)

; cat path...; more path... (a page at a time: SPACE a page, RETURN a
; line, q stops; not when the output goes to a file). Without a path:
; the input file (< file), if any.
CmdMore:
        lda #1
        bit sinkOn
        bpl Show
CmdCat: lda #0
Show:   sta paging
        lda #0
        sta pageRows
        jsr Plain
        lda argc
        cmp #2
        bcs @paths
        lda inHandle            ; no path: the input (none: nothing)
        cmp #$FF
        beq @end
        sta handle
        jsr ShowHandle
        txa
        beq @end
        ldy #$FF
        jsr Fail
        jmp @end
@paths: ldx #1
@each:  cpx argc
        bcs @end
        stx srcAt
        jsr Kind                ; how it is to be shown
        bcc @stream
        jsr ShowWrite           ; (a geoWrite document)
        jmp @said
@stream:
        ldx srcAt
        jsr ArgR0
        lda #FO_READ
        sta r2L
        lda #FE_OPEN
        jsr FileEngine
        sta handle
        txa
        bne @fail
        jsr ShowHandle
        stx error
        jsr LastWord
        ldy handle
        lda #FE_CLOSE
        jsr FileEngine
        ldx error
@said:  txa
        beq @next
@fail:  ldy srcAt
        jsr Fail
@next:  ldx srcAt
        inx
        bne @each
@end:   lda conCol
        beq :+
        jmp ConNewLine
:       rts

; Plain: the bytes that come are plain text (Bytes). Destroys A.
Plain:  lda #0
        sta rich
        sta skip
        sta wordLen
        sta wrapped
        sta from
        rts

; Kind: word srcAt looked at: C set: a geoWrite document (firstSkip its
; pages' bytes before their text); C clear: a stream, rich and skip set for a
; text scrap. (Not there: a stream, whose FE_OPEN says so.) Destroys A, X,
; Y, r0-r2.
Kind:   jsr Plain
        ldx srcAt
        jsr ArgR0
        lda #<info
        sta r1L
        lda #>info
        sta r1H
        lda #0
        sta r2L
        sta r2H
        lda #FE_STAT
        jsr FileEngine
        txa
        bne @stream
        lda info + FI_KIND
        cmp #K_GEOS
        bne @stream
        ldx #ScrapClass - Classes
        jsr IsClass
        bne @write
        inc rich
        lda #SCRAP_HEAD
        sta skip
@stream:
        clc
        rts
@write: ldx #0
        jsr IsClass
        bne @stream
        lda info + FI_STRUCT
        cmp #VLIR
        bne @stream
        inc rich
        lda #0                  ; (2.x: a ruler escape first, as in text)
        ldx fileHeader + VER_AT
        cpx #'1'
        bne :+
        lda #V1_RULER
:       sta firstSkip
        sec
        rts

; IsClass: Z set when fileHeader's class is the one at Classes + X.
; Destroys A, X, Y.
IsClass:
        ldy #0
@ch:    lda fileHeader + O_GHFNAME,y
        cmp Classes,x
        bne @end
        inx
        iny
        cpy #CLASS_LEN
        bne @ch
@end:   rts
Classes:        .byte "Write Image "
ScrapClass:     .byte "Text  Scrap "

; ShowHandle: the open file `handle` shown to its end (or q). X = 0 or the
; read's error. Destroys A, Y, r0-r4.
ShowHandle:
@read:  lda #<readBuf
        sta r1L
        lda #>readBuf
        sta r1H
        lda #0
        sta r2L
        lda #1
        sta r2H
        ldy handle              ; (a file, or a pipe: redir.s)
        jsr ReadIn
        txa
        bne @end
        lda r2L                 ; the bytes read, at most 256
        sta count               ; (256: 0, all of the buffer)
        ora r2H
        beq @ok                 ; nothing more
        lda r2H
        sta whole
        jsr Bytes
        bcs @ok                 ; (q)
        lda whole               ; (fewer than 256: the end)
        bne @read
@ok:    ldx #0
@end:   rts

; ShowWrite: the geoWrite document of word srcAt: its pages' text. X = 0 or
; the error. FE_SELECT makes its drive and folder current for GetBlock;
; the current drive is put back at the end (that drive's current folder
; stays the document's, as after a program that did not start). The index
; block is read anew for each page: a > file's writes use diskBlkBuf.
; Destroys A, Y, r0-r15.
ShowWrite:
        lda curDrive
        sta backDrive
        ldx srcAt
        jsr ArgR0
        lda #<shortName
        sta r1L
        lda #>shortName
        sta r1H
        lda #FE_SELECT
        jsr FileEngine
        txa
        beq :+                  ; (inside a disk image: not supported)
        rts
:       lda #<shortName
        sta r6L
        lda #>shortName
        sta r6H
        jsr FindFile
        txa
        beq :+
        jmp @back
:       lda dirEntryBuf + OFF_DE_TR_SC
        sta indexTS
        lda dirEntryBuf + OFF_DE_TR_SC + 1
        sta indexTS + 1
        lda #0
        sta pageNo
@page:  ldx #1                  ; its index entry
@ts:    lda indexTS,x
        sta nextTS,x
        dex
        bpl @ts
        lda #<diskBlkBuf
        ldy #>diskBlkBuf
        jsr Block
        bne @back
        lda pageNo
        asl a
        tax
        lda diskBlkBuf + 2,x
        sta nextTS
        lda diskBlkBuf + 3,x
        sta nextTS + 1
        ora nextTS              ; (0, 0: no more records)
        beq @ok
        lda firstSkip
        sta skip
@block: lda nextTS              ; (0, $FF: an empty page)
        beq @next
        lda #<readBuf
        ldy #>readBuf
        jsr Block
        bne @back
        lda readBuf + 1         ; the next block, or 0 and the last byte's
        sta nextTS + 1          ; place in this one
        ldx readBuf
        stx nextTS
        beq :+
        lda #$FF
:       cmp #2                  ; (no byte in it)
        bcc @next
        adc #0                  ; (C set: + 1; 256: 0)
        sta count
        lda #2
        sta from
        jsr Bytes
        bcc @block
        bcs @ok                 ; (q)
@next:  inc pageNo
        lda pageNo
        cmp #WRITE_PAGES
        bcc @page
@ok:    jsr LastWord
        ldx #0
@back:  stx error
        lda backDrive           ; the drive as it was
        cmp curDrive
        beq :+
        jsr SetDevice
        jsr OpenDisk
:       ldx error
        rts

; Block: the block at nextTS read to A/Y. X = its error, Z set for none.
; Destroys A, Y, r1, r4.
Block:  sta r4L
        sty r4H
        lda nextTS
        sta r1L
        lda nextTS + 1
        sta r1H
        jsr GetBlock
        txa
        rts

; Bytes: readBuf from its byte `from` up to `count` (0: 256) shown: CR a new
; line, LF and other control characters left out, TAB a space, beyond ASCII
; a dot. rich: geoWrite's escapes and what follows them left out (skip:
; bytes still to pass over, also into the next block), a page break a new
; line, wrapped at words. C set: stop (more: q). Destroys A, X, Y.
Bytes:  ldy from
@byte:  sty pos
        lda rich
        beq @plain
        lda skip
        beq @code
        dec skip
        jmp @next
@code:  lda readBuf,y
        ldx #EscLens - EscCodes - 1
@esc:   cmp EscCodes,x
        beq @isesc
        dex
        bpl @esc
        cmp #PAGE_BREAK
        beq @nl
@plain: lda readBuf,y
        cmp #CR
        beq @nl
        cmp #9
        bne :+
        lda #' '
:       cmp #' '
        bcc @next
        cmp #127
        bcc @put
        beq @dot
        cmp #129 + 7            ; a language's letters (129 up, its own
        bcs @dot                ; output in a file among them): shown when
        ldx guLang              ; that language is in use
        cpx #REU_TEXTS_EN
        bne @put
@dot:   lda #'.'
@put:   jsr Letter
        bcs @end
        bcc @next
@isesc: lda EscLens,x
        sta skip
        bne @next               ; (always)
@nl:    jsr LastWord
        bcs @end
        jsr NewLine
        bcs @end
        lda #0                  ; (a space after this one is the text's)
        sta wrapped
@next:  ldy pos
        iny
        cpy count
        bne @byte
        clc
@end:   rts

EscCodes:       .byte ESC_GRAPHICS, ESC_RULER, ESC_NEWCARDSET
EscLens:        .byte 4, 26, 3  ; the bytes after each

; Letter: character A shown; rich, on the screen: letters wait in wordBuf
; until their word ends. C set: stop. Destroys A, X, Y.
Letter: ldx rich
        beq Out
        bit sinkOn              ; (into a file: the paragraphs whole)
        bmi Out
        cmp #' '
        beq @space
        ldx wordLen
        Wide cpx, WORD_MAX, scCols           ; (longer than a line: shown as it comes)
        bcc @keep
        pha
        jsr LastWord
        pla
        bcs @end                ; (pla keeps C)
        ldx #0
@keep:  sta wordBuf,x
        inc wordLen
        clc
@end:   rts
@space: jsr LastWord
        bcs @end
        lda conCol              ; (no space at a wrapped line's start)
        bne :+
        lda wrapped
        beq :+
        clc
        rts
:       lda #' '
; Out: character A put; a full row counts as a line. C set: stop.
Out:    ldx conCol
        Wide cpx, COLS - 1, scColsM1
        bcs @last
        jsr ConPut
        clc
        rts
@last:  jsr ConPut
        lda #1
        sta wrapped
        jmp Page

; NewLine: a new line, counted. C set: stop.
NewLine:
        jsr ConNewLine
        jmp Page

; LastWord: the word in wordBuf shown, on the next line when it does not
; fit on this one. C set: stop. Destroys A, X, Y.
LastWord:
        lda wordLen
        beq @none
        clc
        adc conCol
        Wide cmp, COLS + 1, scColsP1
        bcc @put
        jsr NewLine
        bcs @drop
        lda #1
        sta wrapped
@put:   lda #0
        sta at
@ch:    ldx at
        lda wordBuf,x
        jsr Out
        bcs @drop
        inc at
        lda at
        cmp wordLen
        bcc @ch
@none:  clc
@drop:  lda #0                  ; (C kept)
        sta wordLen
        rts

; Page: more: after MORE_ROWS lines the question; C set for q.
Page:   lda paging
        beq @go
        inc pageRows
        lda pageRows
        Wide cmp, MORE_ROWS, scMore
        bcc @go
        ldtext T_SH_MORE
        jsr Print
        lda conCol              ; (its columns, to wipe it)
        sta moreLen
@key:   jsr GetNextChar
        cmp #' '
        beq @page
        cmp #CR
        beq @line
        cmp #'q'
        beq @quit
        cmp #KEY_STOP
        beq @quit
        bne @key
@page:  lda #0
        sta pageRows
        beq @clear
@line:  Wide lda, MORE_ROWS - 1, scMoreM1
        sta pageRows
@clear: lda #0                  ; the question off its line
        sta conCol
        ldx moreLen
@sp:    lda #' '
        stx pos2
        jsr ConPut
        ldx pos2
        dex
        bne @sp
        lda #0
        sta conCol
@go:    clc
        rts
@quit:  jsr ConNewLine
        sec
        rts

; Variables (Show, Plain and ShowWrite set them before they are read; an
; overlay's data stays from the last command while the overlay does).
paging:         .byte 0         ; more: the question after a page
pageRows:       .byte 0         ; lines since then
srcAt:          .byte 0         ; the word being shown
handle:         .byte 0
error:          .byte 0
count:          .byte 0         ; Bytes: readBuf's end (0: 256),
from:           .byte 0         ; its start, the byte at hand
pos:            .byte 0
whole:          .byte 0         ; ShowHandle: 256 bytes read
pos2:           .byte 0
moreLen:        .byte 0         ; (the question's columns)
rich:           .byte 0         ; geoWrite text
skip:           .byte 0         ; its bytes to pass over
firstSkip:      .byte 0         ; the same at a page's start
wrapped:        .byte 0         ; the line began by wrapping
wordLen:        .byte 0
at:             .byte 0
pageNo:         .byte 0         ; the document's record
indexTS:        .byte 0, 0      ; its index block, the block read next
nextTS:         .byte 0, 0
backDrive:      .byte 0         ; the drive current before it
wordBuf:        .res WORD_MAX
info:           .res 16
shortName:      .res 17
readBuf:        .res 256
