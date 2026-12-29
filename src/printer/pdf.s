; GU PDF A4, GU PDF Letter: GeoUltra's printer drivers that print into
; PDF files on the Ultimate (docs/design/DESIGN.md "Printing", the user's
; decisions of 2026-11-16: a folder "print" in GEOULTRA, a file per
; document named after the program that printed and the date and time,
; A4 with a Letter choice). One source: assembled with LETTER defined,
; the driver reads the Letter scripts ("GU PDF Ltr data") instead of
; "GU PDF A4 data". Loaded at PRINTBASE
; ($7900, up to $7F3F) with the GEOS 2.0 printer driver interface (HG2G
; chapter 11). Own code, written from Adobe's PDF Reference (1.4: the
; file structure, image masks, incremental updates); no code taken from
; anywhere.
;
; A page is one image mask, 640 x 752 dots (GetDimensions: 80 x 94
; cards, as the Epson drivers), its rows as they are (60160 bytes, the
; length known before; no filter: a coder did not fit the 1600 bytes),
; drawn 8" x 9.4" centred on the paper (the scripts'). The file is a whole PDF after every
; page: the first page writes the header, the catalog (object 1), the
; image, the page's content and the page, the page tree (object 2), an
; xref and a trailer; each further page is an incremental update (its
; three objects and the page tree again, an xref for them, a trailer
; with /Prev). GEOS gives a printer driver no "end of document", so
; nothing is left to finish. Objects: 1 catalog, 2 page tree, per page k
; from 0: 3 + 3k the image, 4 + 3k the content, 5 + 3k the page.
;
; The PDF's text is written by Emit from scripts (pdfdata.s, the file
; "GU PDF A4 data" or "GU PDF Ltr data" on drive E, read for StartPrint and StopPrint):
; text with codes (C_*) for the numbers and offsets. Files through GeoUltra's file engine
; (guExtTable + FE_ENTRY): opened at a page's start and end (FO_WRITE for the
; first page, else FO_APPEND), written through a buffer in the work area (r1),
; closed again; the image's rows go to FE_PDFCOL a strip at a time, which writes
; 32 strips at once (2026-12-26: on a real stick each opening took long). So no Ultimate file stays open while other programs run.
; The program's name from FE_SPOOL 5 (the job's when the spooler plays
; it), the time from GEOS's clock. The driver's own variables last through a
; job (GEOS keeps a driver loaded; the spooler puts it back into its
; slot after each call).
;
; Text pages (StartASCII, PrintASCII; since 2026-12-29, #165) are real text in
; Courier 12, 66 lines of 80, that a PDF reader can search and copy. SetNLQ
; changes nothing. A text page has five objects too: 3 + 5k the text, + 1 its
; length, + 2 the font and place, + 3 the font, + 4 the page; its scripts are the
; data file's second part. The kernal keeps the text in the REU
; (FE_PDFCOL 4 and 7) and writes it at the page's end (5 and 6: the
; passes 1 and 2 of a page of dots, plus TEXT).

        .include "geos.inc"

guExtTable      = $C0E4         ; GeoUltra: the extension table
FE_ENTRY        = 30            ; its file engine entry
FE_CLOSE        = 4
FE_MKDIR        = 8
FE_OPEN         = 13
FE_READ         = 14
FE_WRITE        = 15
FE_HOME         = 26
FE_SPOOL        = 33
FE_PDFCOL       = 37            ; the colour image (enginepdf.s)
COL_LEN         = 80 * 94       ; its bytes
FO_READ         = 0
FO_WRITE        = 1
FO_APPEND       = 2
CLOCK           = $8516         ; GEOS's year (two digits), month, day,
                                ; hour, minutes, seconds

CARDS           = 80            ; GetDimensions
ROWS            = 94
LINES           = ROWS * 8      ; the image's rows (752)
ROW_BYTES       = CARDS         ; 640 dots
FLUSH_AT        = 760           ; the buffer written from here; the
DATA_AT         = 770           ; scripts read to here (r1: 1920; pdfdata.cfg)
DATA_MAX        = 1920 - DATA_AT
TEXT            = 4             ; mode; FE_PDFCOL's calls for a text page: + 0-3
NAME_LEN        = 13            ; FE_SPOOL 5's name
; the longest: "/USB123L1/" (mount.s DEV_NAME), HOME_NAME, "/print/", 12,
; "-20YYMMDD-HHMMSS.pdf" and a zero: 58 on the C64, 61 on the C128.
PATH_MAX        = 50 + .strlen(HOME_NAME)

; zero page (every entry may destroy r0-r15; kept over the file engine)
wb              = r3            ; the buffer's next byte
dat             = r4            ; the row's cards
sp              = r5            ; the script being written
tp              = r6            ; a text being written
ZP_FIRST        = r3
ZP_N            = 8

        .include "pdfscript.inc"

        .segment "CODE"

        jmp InitForPrint
        jmp StartPrint
        jmp PrintBuffer
        jmp StopPrint
        jmp GetDimensions
        jmp PrintASCII
        jmp StartASCII
        jmp SetNLQ

; GetDimensions: X cards across, Y card rows, A 0. Destroys nothing else.
GetDimensions:
        ldx #CARDS
        ldy #ROWS
        lda #0
        rts

; InitForPrint: a new document (its first StartPrint makes the file).
InitForPrint:
        lda #0
        ldx #VALS - 1
:       sta vals,x
        dex
        bpl :-
SetNLQ:
        rts

; PrintASCII (r0 the string, zero-ended; r1 the work area): to the kernal.
PrintASCII:
        jsr Begin
        lda #TEXT + 3
        jmp PdfCol

; StartASCII: as StartPrint, for a page of text.
StartASCII:
        lda #TEXT
        bne Start               ; (always)
; StartPrint (r1 the work area): the file made (the first page) or
; opened at its end; the page's image begun. X = 0, or the file engine's
; error with carry set.
StartPrint:
        lda #0
Start:  sta mode
        jsr Begin
        jsr Scripts
        bcs @err
        lda pages
        bne @more
        jsr MakeName
        lda #0
        ldx #3
:       sta pos,x
        dex
        bpl :-
        lda #FO_WRITE
        jsr Open
        bcs @err
        lda #0                  ; SFirst
        beq @go                 ; (always)
@more:  jsr OpenAdd
        bcs @err
        lda #1                  ; SImage
@go:    jsr Script
        lda #0
        sta lines
        sta lines+1
        jsr End
        bcs @err
        lda mode                ; (0: a page of dots: X = 0, carry clear)
        beq @err
        jsr PdfCol
        cpx #1
@err:   rts

; PrintBuffer (r0 the cards, r1 the work area, r2 the colours): the 8 rows (as many as
; the page still takes).
PrintBuffer:
        jsr Begin
        jsr Full                ; (past the page: nothing)
        bcc Strip
        ldx #0
        clc
        rts

; Strip: 8 rows more: r0 the cards (0: blank), r2 their colours (0: none).
; They wait in the REU (FE_PDFCOL; the kernal puts the cards' bytes in rows),
; 32 strips are written at once. X = 0, or the error with carry set.
Strip:  lda r0L
        pha
        lda r0H
        pha
        lda r2L                 ; the colours (an error: the page end's)
        sta r0L
        lda r2H
        sta r0H
        lda #0
        jsr PdfCol
        pla
        sta r0H
        pla
        sta r0L
        lda pos                 ; the file's length without them
        sta r3L
        lda pos+1
        sta r3H
        lda pos+2
        sta r2L
        lda #3
        jsr PdfCol
        stx error
        jsr Wb                  ; (r3 is wb: the buffer's start again)
        clc
        lda lines
        adc #8
        sta lines
        bcc :+
        inc lines+1
:       clc
        lda pos
        adc #<(8 * ROW_BYTES)
        sta pos
        lda pos+1
        adc #>(8 * ROW_BYTES)
        sta pos+1
        bcc :+
        inc pos+2
:       ldx error
        cpx #1
        rts

; StopPrint (r1 the work area): the page's rows to its height (paper),
; the stream ended, the content, the page, the page tree, the xref and
; the trailer. X as StartPrint.
StopPrint:
        jsr Begin
        jsr Scripts
        bcs @err
        lda mode
        bne @text
@blank: jsr Full
        bcs @text
        lda #0                  ; a blank strip, no colour (FE_PDFCOL gets
        sta r0L                 ; all 94)
        sta r0H
        sta r2L
        sta r2H
        jsr Strip
        bcc @blank
        rts
@text:  jsr OpenAdd
        bcc :+
@err:   rts
:       lda #1                  ; the paper, then the ink (FE_PDFCOL 1, 2)
        sta pass
@pass:  lda pass                ; SStop, SStop2: an image ended, the next
        clc                     ; begun; SStop3 (pass 3): the page's rest
        adc #W_STOP - 1
        jsr Script
        lda pass
        cmp #3
        beq @done
        jsr End                 ; (closed: the kernal appends its bytes)
        bcs @err2
        lda pos                 ; at the file's end (r0, r2L)
        sta r0L
        lda pos+1
        sta r0H
        lda pos+2
        sta r2L
        lda pass
        ora mode
        jsr PdfCol
        stx error
        cpx #1
        bcs @err2
        lda r0L                 ; pos = the file's new length (the kernal's)
        sta pos
        lda r0H
        sta pos+1
        lda r2L
        sta pos+2
        jsr OpenAdd
        bcs @err2
        inc pass
        bne @pass               ; (always)
@done:
        ldx #3                  ; the next update's /Prev
:       lda vals + V_XREF,x
        sta vals + V_PREV,x
        dex
        bpl :-
        jmp End
@err2:  rts

; Full: C set when the page has all its rows.
Full:   lda lines+1
        cmp #>LINES
        bne :+
        lda lines
        cmp #<LINES
:       rts

; End: the buffer written, the file closed. X = 0 or the error (the
; first one; a failed close counts too: the file not complete), carry
; set with an error.
End:    jsr Flush
        ldy handle
        lda #FE_CLOSE
        jsr Fe
        lda error
        bne :+
        stx error
:       ldx error
        cpx #1
        rts

; Begin: the buffer at r1 (empty), no error, the file engine's entry.
Begin:  lda r1L
        sta wb0
        lda r1H
        sta wb0+1
        lda #0
        sta used
        sta used+1
        sta error
        sta inPage
        lda guExtTable
        clc
        adc #FE_ENTRY
        sta feVec
        lda guExtTable+1
        adc #0
        sta feVec+1
Wb:     lda wb0
        sta wb
        lda wb0+1
        sta wb+1
        rts

; Scripts: the file pdfdata on drive E read into the work area (DATA_AT).
; For a text page the file's second part (DATA_MAX bytes on), read over the first.
; Carry set and X the error when it cannot be read.
Scripts:
        lda #<DataPath
        sta r0L
        lda #>DataPath
        sta r0H
        lda #FO_READ
        sta r2L
        lda #FE_OPEN
        jsr Fe
        stx error
        cpx #1
        bcs @end
        sta handle
        lda mode
        sta pass                ; (parts to read before the right one: 0 or not)
@part:  jsr Data
        sta r1L
        stx r1H
        lda #<DATA_MAX
        sta r2L
        lda #>DATA_MAX
        sta r2H
        ldy handle
        lda #FE_READ
        jsr Fe
        stx error
        lda pass
        beq @read
        lda #0
        sta pass
        beq @part               ; (always)
@read:  ldy handle
        lda #FE_CLOSE
        jsr Fe
        ldx error
        cpx #1
@end:   rts

; Data: A/X = the scripts in the work area.
Data:   lda wb0
        clc
        adc #<DATA_AT
        pha
        lda wb0+1
        adc #>DATA_AT
        tax
        pla
        rts

; Script: script A (W_*: SFirst, SImage, SStop, SStop2) written.
Script: jsr At
        jmp Emit

; At: A/X = where the data file's script or text A (W_*, its word in the
; file's table) is in the work area.
At:     asl a
        tay
        jsr Data                ; (keeps Y)
        sta tp
        stx tp+1
        lda (tp),y
        pha
        iny
        lda (tp),y
        tax
        pla
        clc
        adc tp
        pha
        txa
        adc tp+1
        tax
        pla
        rts

; Fe: the file engine (A function, Y handle, r0-r2), the driver's zero
; page kept. X = its error, A its A (FE_OPEN: the handle). The engine
; uses GEOS's buffers $8100-$84FF as scratch, where the program keeps
; its open file's state: the spooler's playback, through which every
; StartPrint, PrintBuffer and StopPrint comes, keeps them around the
; driver's call (spool.s module 111 Keep).
Fe:     pha
        ldx #ZP_N - 1
:       lda ZP_FIRST,x
        sta zpKeep,x
        dex
        bpl :-
        pla
        jsr @go
        stx feX
        sta feA
        ldx #ZP_N - 1
:       lda zpKeep,x
        sta ZP_FIRST,x
        dex
        bpl :-
        ldx feX
        lda feA
        rts
@go:    jmp (feVec)

; PdfCol: FE_PDFCOL's call A, r4 = the rows before it.
PdfCol: sta r2H
        jsr PathR1
        lda lines
        sta r4L
        lda lines+1
        sta r4H
        lda #FE_PDFCOL
        jmp Fe

; PathR1: r1 = path. OpenAdd: path opened to write at its end. Open: path
; opened, A the mode. Carry set and X the error.
PathR1: lda #<path
        sta r1L
        lda #>path
        sta r1H
        rts
OpenAdd:lda #FO_APPEND
Open:   sta r2L
        lda #<path
        sta r0L
        lda #>path
        sta r0H
        lda #FE_OPEN
        jsr Fe
        sta handle
        stx error
        cpx #1
        rts

; Flush: the buffer written (an error kept; nothing written after one).
Flush:  lda used
        ora used+1
        beq Empty               ; (nothing: as it is)
        lda error
        bne @none
        lda wb0
        sta r1L
        lda wb0+1
        sta r1H
        lda used
        sta r2L
        lda used+1
        sta r2H
        ldy handle
        lda #FE_WRITE
        jsr Fe
        stx error
@none:
Empty:  lda #0
        sta used
        sta used+1
        jmp Wb

; Put: A into the buffer, pos counted, written out when full. A, X, Y
; kept.
Put:    sty putY
        ldy #0
        sta (wb),y
        inc wb
        bne :+
        inc wb+1
:       inc pos
        bne :+
        inc pos+1
        bne :+
        inc pos+2
        bne :+
        inc pos+3
:       inc used
        bne :+
        inc used+1
:       ldy used+1
        cpy #>FLUSH_AT
        bcc @ok
        ldy used
        cpy #<FLUSH_AT
        bcc @ok
        pha
        txa
        pha
        jsr Flush
        pla
        tax
        pla
@ok:    ldy putY
        rts

; ----------------------------------------------------------------------
; Emit: the script at A/X: text as it is (a byte of 10 or from 32 on),
; codes (C_*, each with one argument byte) for what is computed, 0 at
; its end. A code's routine gets its argument in A and goes on with
; EmitNext (sp past the code).
Emit:   sta sp
        stx sp+1
EmitNext:
        ldy #0
        lda (sp),y
        beq @end
        tax
        cpx #10
        beq @text
        cpx #32
        bcs @text
        iny
        lda (sp),y              ; the argument
        pha
        lda sp                  ; past the code and its argument
        clc
        adc #2
        sta sp
        bcc :+
        inc sp+1
:       lda CodeHi-1,x
        sta vec+1
        lda CodeLo-1,x
        sta vec
        pla
        jmp (vec)
@text:  txa
        jsr Put
        inc sp
        bne EmitNext
        inc sp+1
        bne EmitNext            ; (always)
@end:   rts
CodeLo: .byte <CObj, <CRef, <COnum, <CAt, <CEntry, <CNum, <CKids, <CSub, <CPage
CodeHi: .byte >CObj, >CRef, >COnum, >CAt, >CEntry, >CNum, >CKids, >CSub, >CPage

CObj:   jsr Obj
        jsr Num0
        lda #W_OBJ
        bne Text                ; (always)
CRef:   jsr Obj
        jsr Num0
        lda #W_REF
Text:   jsr PutText
        jmp EmitNext
COnum:  jsr Obj
        jsr Num0
        jmp EmitNext
CAt:    tax                     ; vals + A = pos
        ldy #0
:       lda pos,y
        sta vals,x
        inx
        iny
        cpy #4
        bne :-
        jmp EmitNext
CEntry: jsr Val                 ; vals + A as 10 digits, " 00000 n "
        lda #10
        jsr Num
        lda #W_INUSE
        bne Text                ; (always)
CNum:   jsr Val
        jsr Num0
        jmp EmitNext
CKids:  lda #0                  ; "7 0 R 12 0 R ..." (7 + 5k)
        sta kid
@k:     lda kid
        asl a
        asl a
        adc kid
        adc #7
        jsr Small
        jsr Num0
        lda #W_REF
        jsr PutText
        inc kid
        lda kid
        cmp pages
        bcc @k
        jmp EmitNext
CSub:   ldx pages               ; the data file's text A (W_*), the next one
        cpx #2                  ; for an update (the second page on)
        bcc :+
        adc #0                  ; (C set: + 1)
:       tax
        lda sp
        pha
        lda sp+1
        pha
        txa
        jsr At
        jsr Emit
        pla
        sta sp+1
        pla
        sta sp
        jmp EmitNext
CPage:  inc pages               ; the page counted (Obj: one less)
        inc inPage
        jmp EmitNext

; Val: num = vals + A.
Val:    tax
        ldy #0
:       lda vals,x
        sta num,y
        inx
        iny
        cpy #4
        bne :-
        rts

; PutText: the data file's text A (W_*), zero-ended.
PutText:
        jsr At
        sta tp
        stx tp+1
        ldy #0
:       lda (tp),y
        beq :+
        jsr Put
        iny
        bne :-
:       rts

; Obj: num = the page's object A: 3 + 5 x (the pages before) + A.
Obj:    sta arg
        lda pages
        sec
        sbc inPage
        sta num
        asl a
        asl a
        adc num
        adc #3
        adc arg
Small:  sta num                 ; num = A
        lda #0
        sta num+1
        sta num+2
        sta num+3
        rts

; Num0: num in decimal. Num: with A digits at least (zeros in front).
; Digits: num's digits into digs, the last first, A at least; X their
; count. All destroy num, Y.
Num0:   lda #0
Num:    jsr Digits
:       lda digs-1,x
        jsr Put
        dex
        bne :-
        rts
Digits: sta width
        ldx #0
@d:     lda #0                  ; num / 10, A the rest
        ldy #32
@b:     asl num
        rol num+1
        rol num+2
        rol num+3
        rol a
        cmp #10
        bcc :+
        sbc #10
        inc num
:       dey
        bne @b
        ora #'0'
        sta digs,x
        inx
        lda num
        ora num+1
        ora num+2
        ora num+3
        bne @d
@w:     cpx width
        bcs :+
        lda #'0'
        sta digs,x
        inx
        bne @w
:       rts

; ----------------------------------------------------------------------
; MakeName: path = the home folder, "print" (made when not there), "/",
; the program's letters and digits ("print" when none), then
; "-20YYMMDD-HHMMSS.pdf" from GEOS's clock.
MakeName:
        jsr PathR1
        lda #FE_HOME            ; ("/USB0/GEOULTRA/")
        jsr Fe
        ldx #$FF
:       inx
        lda path,x
        bne :-
        stx at
        lda #W_FOLDER
        jsr Add
        lda #<path              ; (there already: an error, not minded)
        sta r0L
        lda #>path
        sta r0H
        lda #0
        sta r2L
        lda #FE_MKDIR
        jsr Fe
        lda #'/'
        jsr Char
        lda #0                  ; the program's name
        sta prog
        lda #<prog
        sta r0L
        lda #>prog
        sta r0H
        ldy #5
        lda #FE_SPOOL
        jsr Fe
        lda at
        sta mark
        ldy #0
@ch:    lda prog,y
        beq @named
        cmp #'0'
        bcc @skip
        cmp #'9' + 1
        bcc @keep
        ora #$20
        cmp #'a'
        bcc @skip
        cmp #'z' + 1
        bcs @skip
        lda prog,y              ; (its own case)
@keep:  jsr Char
@skip:  iny
        cpy #NAME_LEN - 1
        bcc @ch
@named: lda at
        cmp mark
        bne :+
        lda #W_FOLDER           ; none: "print"
        jsr Add
:       lda #W_STAMP
        jsr Add                 ; "-20"
        ldy #0
@t:     cpy #3
        bne :+
        lda #'-'
        jsr Char
:       sty mark
        lda CLOCK,y
        jsr Small
        lda #2
        jsr Digits
        lda digs+1
        jsr Char
        lda digs
        jsr Char
        ldy mark
        iny
        cpy #6
        bcc @t
        lda #W_EXT
; Add: the data file's text A (W_*), zero-ended, added to path (its zero too, not
; counted). Char: A added to path. Both keep Y.
Add:    sty addY
        jsr At
        sta tp
        stx tp+1
        ldy #0
:       ldx at
        lda (tp),y              ; (Z: its zero, after ldx)
        sta path,x
        beq :+
        inc at
        iny
        bne :-
:       ldy addY
        rts
Char:   ldx at
        sta path,x
        inc at
        rts

; ----------------------------------------------------------------------
; The texts (the scripts and the PDF's own texts: pdfdata.s).
DataPath:
.ifdef LETTER
        .byte "/e/GU PDF Ltr data", 0
.else
        .byte "/e/GU PDF A4 data", 0
.endif

; ----------------------------------------------------------------------
        .segment "BSS"
vals:   .res VALS               ; (V_*)
pages = vals + V_PAGES          ; (its low byte)
pos:    .res 4                  ; bytes in the file
num:    .res 4
digs:   .res 10
lines:  .res 2                  ; the page's rows written
handle: .res 1
error:  .res 1
feVec:  .res 2
feX:    .res 1
feA:    .res 1
vec:    .res 2
wb0:    .res 2
used:   .res 2
mode:   .res 1                  ; TEXT: this page is text, else 0
pass:   .res 1                  ; StopPrint: 1 the paper, 2 the ink
at:     .res 1
mark:   .res 1
kid:    .res 1
arg:    .res 1
width:  .res 1
inPage: .res 1
putY:   .res 1
addY:   .res 1
zpKeep: .res ZP_N
prog:   .res NAME_LEN
path:   .res PATH_MAX
