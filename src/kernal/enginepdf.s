; File engine: FE_PDFCOL, the image and the colour of GU PDF's pages (modules
; 136, the calls, 137, the writing, 138, a band or a strip kept, colour or not;
; docs/design/DESIGN.md "Colour in GU PDF", the user's decisions of
; 2026-12-02). GU PDF (src/printer/pdf.s) writes a page as a 640 x 752
; image mask; with colour it also needs the 80 x 94 cards' ink colours,
; one byte a card, as an image the mask stencils (PDF 1.3 explicit
; masking). They come a band at a time with PrintBuffer, but the image
; can only be written when the page is done, and the driver has no room
; for 7520 bytes: so each band's 80 bytes go to the print queue's REU bank
; (PDFCOL_AT; the driver also sends a band without colour for each blank band
; it adds, so all 94 are there), and at the page's end they are written to the
; end of the PDF (which the driver has closed meanwhile; its length from the
; driver: the Ultimate's "open always" does not move to the end). Until
; 2026-12-26 they went through the file gupdf.tmp, opened and closed for every
; band and every 120 bytes: about 250 openings a page more, and minutes on a real
; stick (the user's C128). An empty gupdf.tmp is still there from a page's
; first band to its end: the sign that the PDF is not whole yet (GeoUltra
; Companion, the manual). Own code.
;
; The image's rows wait in the REU too (PDFSTRIP_AT): 32 strips of 8 rows
; go into the file with one command, and so do the paper and the ink; until
; then the driver opened the file for every strip and wrote pieces of 120 bytes.
;
; Calls (A = FE_PDFCOL):
;   r2H = 0, a band: r0 = PrintBuffer's 80 colour bytes (0: none, black
;     ink on white paper: $01; the blank bands at a page's end too),
;     r1 = the PDF's path, r4 = the rows written before the band (a
;     multiple of 8; 0: gupdf.tmp made). Each card's colour byte at
;     r4 x 10 (the band x 80) from PDFCOL_AT.
;   r2H = 1 or 2, the page's end: r1 = the PDF's path, r0 and r2L its
;     length (bytes 0-1, 2). The colour bytes written at that place: 1
;     their low nibbles (the cards' paper), 2 their high nibbles (the ink;
;     gupdf.tmp deleted after it). r0, r2L = the PDF's new length.
;   r2H = 3, a strip: r0 = PrintBuffer's 80 cards (0: blank), r1 = the PDF's
;     path, r4 = the rows before it (0 to 744), r3 and r2L = the PDF's length
;     without it (bytes 0-1, 2; with those waiting). Every 32nd and the last
;     one write those waiting.
;   r2H = PDF_START, PDF_LINE, PDF_TEXT, PDF_LEN: a text page (since
;     2026-12-29; geoWrite's draft and near letter quality): begun (gupdf.tmp
;     made), a string at r0 added, and at the page's end its text and then that
;     text's length in decimal written, with r0, r1, r2L as for 1 and 2 (after
;     the length gupdf.tmp is deleted). The text itself: pdftext.inc, module 94.
; X = 0 or the error.

        .include "geos.inc"
        .include "hw.inc"
        .include "kcalls.inc"
        .include "engine.inc"

        .import OvlCall, SysRAMOp

PIECE           = 120           ; colour bytes turned at a time
COL_ROW         = 80            ; a band's colour bytes
COL_LEN         = 94 * COL_ROW  ; a page's
        .assert PDF_TEXT = PDF_START + 1 && PDF_LEN = PDF_START + 2, error, "pdf.s passes 4 + the pass"
        .assert COL_LEN <= PDFCOL_LEN, error, "enginepdf.s: the page's colours"

; In the work area (they survive UExec's overlay calls), over feInfo as
; FE_MOUNT's: FE_PDFCOL is no copy or mount.
pDone           = feInfo + 3    ; the page's colour bytes done (2)
pGot            = feInfo + 5    ; this piece's bytes
pIdx            = feInfo + 6    ; a loop's index (UPut destroys Y)
pCol            = feInfo + 7    ; $80: the page has colour (module 138)

        .segment "OVL136"
        .scope Mod136

        jmp OvPdfCol            ; entry 0

        .include "fereu.inc"
        .include "feult.inc"
        .include "fehome.inc"

OvPdfCol:
        lda argR2+1
        bne :+
        jmp Band
:       cmp #3
        bcc @end
        bne Text
        jmp Strip
@end:   jsr Print
        bne @ret
        jsr End137
        jmp PageEnd
@ret:   rts

; A text page's calls.
Text:   cmp #PDF_LINE
        beq ToText
        cmp #PDF_START
        beq @start
        jsr Print
        bne @ret
        jsr ToText
        jsr Save137
        jmp PageEnd
@ret:   rts
@start: jsr ToText
        jmp MakeTmp
ToText: jsr OvlCall
        .byte 94, 3
Save137:jsr OvlCall
        .byte 137, 6

; A band: its colours into the REU (module 138); the page's first makes
; gupdf.tmp.
Band:   jsr Keep138
        ldx #0
        lda argR4
        ora argR4+1
        bne Ret                 ; (X = 0)
MakeTmp:jsr Print
        bne Ret
        lda #UO_ALWAYS          ; the sign that a page is being written
        jsr OpenTmp
        bne Ret
        jmp Close
Ret:    rts

; A strip: into the REU; the waiting ones written when it is time.
Strip:  jsr Stash
        txa
        bpl Ret                 ; (X = 0: not yet)
        jsr Print
        bne Ret
Write:  jsr OvlCall
        .byte 137, 3
Stash:  jsr OvlCall
        .byte 138, 3
Keep138:jsr OvlCall
        .byte 138, 6

; Print: into the home folder, then "print". X = 0 or the error, Z set when
; none.
Print:  jsr Home
        txa
        bne Ret
        lda #U_CD
        jsr UBegin
        ldx #PrintDir - Names
        jsr PutName
        jmp Exec

; PageEnd: a pass written (X its error): the new length, after the second
; one gupdf.tmp away (an error of the delete is dropped).
PageEnd:
        txa
        bne @end
        clc                     ; r0, r2L = the PDF's new length
        lda argR0
        adc pDone
        sta argR0
        lda argR0+1
        adc pDone+1
        sta argR0+1
        bcc :+
        inc argR2
:       lda argR2+1             ; (after the ink, the second pass)
        and #3                  ; (PDF_LEN: 4 + 2)
        cmp #2
        bne @end
        lda #U_DELETE
        jsr UBegin
        ldx #TmpName - Names
        jsr PutName
        jsr Exec
        ldx #0
@end:   rts
End137: jsr OvlCall
        .byte 137, 0

; OpenTmp: gupdf.tmp opened with attribute A. X = 0 or the error, Z set
; when none.
OpenTmp:
        pha
        lda #U_OPEN
        jsr UBegin
        pla
        jsr UPut
        ldx #TmpName - Names
        jsr PutName
        ; (falls into Exec)

; Exec: uCmd sent, no data back. X = 0 or the error, Z set when none.
Exec:   jsr UNoData
        jsr UExec
        txa
        rts

; Close: the open file closed; X = the first error (X at the call, else
; the close's), Z set when there was none.
Close:  stx feMN
        lda #U_CLOSE
        jsr UBegin
        jsr Exec
        lda feMN
        beq :+
        tax
:       txa
        rts

; PutName: Names + X (zero-ended) to uCmd. Destroys A, X, Y.
PutName:
        lda Names,x
        beq :+
        jsr UPut
        inx
        bne PutName
:       rts

Names:
PrintDir:       .byte "print", 0
TmpName:        .byte "gupdf.tmp", 0

        .endscope

        .segment "OVL137"
        .scope Mod137

        jmp OvPageEnd           ; entry 0
        jmp OvStrips            ; entry 3
        jmp Save                ; entry 6: a text page's text or length

        .include "feult.inc"

; OvPageEnd (module 136, in the print folder already): the page's colour
; bytes, a piece at a time turned into the image's, to PDFSTRIP_AT (no strip
; waits there now), then written to the PDF's end.
OvPageEnd:
        jsr Scan                ; (module 138: pCol)
        lda #0
        sta pDone
        sta pDone+1
@piece: jsr GetPiece
        bne @turn
        jmp Save                ; (all of them: pDone bytes)
@turn:  ldx #0
@byte:  lda diskBlkBuf,x
        bit pCol                ; a page without colour: every card black
        bmi :+                  ; on white
        lda #$01
:       ldy argR2+1             ; pass 1: the paper (low nibble), 2: the
        dey                     ; ink (high nibble)
        bne @ink
        and #$0F
        bpl @put                ; (always)
@ink:   lsr a
        lsr a
        lsr a
        lsr a
@put:   sta diskBlkBuf,x
        inx
        cpx pGot
        bne @byte
        lda #<diskBlkBuf        ; (r2: GetPiece's)
        sta r0L
        lda #>diskBlkBuf
        sta r0H
        lda pGot
        sta r2L
        lda pDone
        sta r1L
        lda pDone+1
        adc #>PDFSTRIP_AT - 1   ; (C set)
        sta r1H
        ldy #REU_STASH
        jsr SysRAMOp
        clc
        lda pDone
        adc pGot
        sta pDone
        bcc @piece
        inc pDone+1
        bcs @piece              ; (always)

; OvStrips (module 136, in the print folder): the strips waiting (r4: the rows
; before the last one) to the PDF, whose length counts all but that one (r3, r2L).
OvStrips:
        lda argR4+1             ; the strips but the last: rows / 8 modulo 32
        lsr a
        lda argR4
        ror a
        lsr a
        lsr a
        and #PDFSTRIPS - 1
        sta pIdx
        lsr a                   ; x 640: x 2.5 pages
        sta pDone+1
        lda #0
        ror a
        sta pDone
        lda pIdx
        asl a
        adc pDone+1             ; (C clear)
        sta pDone+1
        sec                     ; the length without them
        lda argR3
        sbc pDone
        sta argR0
        lda argR3+1
        sbc pDone+1
        sta argR0+1
        bcs :+
        dec argR2
:       clc                     ; and the last one
        lda pDone
        adc #<640
        sta pDone
        lda pDone+1
        adc #>640
        sta pDone+1

; Save: pDone bytes from PDFSTRIP_AT to the PDF at its length (r0, r2L at the
; call). X = 0 or the error.
Save:   jsr OpenPdf
        bne @shut               ; (a failed SEEK leaves it open: closed, the
        lda #U_SAVE_REU         ; first error kept)
        jsr UBegin
        ldx #0                  ; address and length, 4 bytes each
@arg:   lda @from,x
        jsr UPut
        inx
        cpx #4
        bne @arg
        lda pDone
        jsr UPut
        lda pDone+1
        jsr UPut
        lda #0
        jsr UPut
        jsr UPut
        jsr Exec
@shut:  jmp Close
@from:  .dword PDFCOL_BANK << 16 | PDFSTRIP_AT

        .include "pdfpiece.inc"

; OpenPdf: the PDF (its path's last part, r1 at the call) opened for
; writing and set to its length (r0, r2L at the call). X = 0 or
; the error, Z set when none; with an error the caller closes (the open
; may have worked and the SEEK failed).
OpenPdf:
        lda #U_OPEN
        jsr UBegin
        lda #UO_WRITE
        jsr UPut
        lda argR1               ; after its last "/"
        sta r5L
        lda argR1+1
        sta r5H
        ldy #$FF
        ldx #0
@find:  iny
        lda (r5),y
        beq @name
        cmp #'/'
        bne @find
        iny
        tya
        tax                     ; (the part's start)
        dey
        jmp @find
@name:  stx pIdx
@ch:    ldy pIdx
        lda (r5),y
        beq @open
        jsr UPut
        inc pIdx
        bne @ch                 ; (always)
@open:  jsr Exec
        bne @end
        lda #U_SEEK
        jsr UBegin
        lda argR0
        jsr UPut
        lda argR0+1
        jsr UPut
        lda argR2
        jsr UPut
        lda #0
        jsr UPut
        jmp Exec
@end:   rts

; Exec: uCmd sent, no data back. X = 0 or the error, Z set when none.
Exec:   jsr UNoData
        jsr UExec
        txa
        rts

; Close: the open file closed; X = the first error (X at the call, else
; the close's), Z set when there was none.
Close:  stx feMN
        lda #U_CLOSE
        jsr UBegin
        jsr Exec
        lda feMN
        beq :+
        tax
:       txa
        rts

Scan:   jsr OvlCall             ; (module 138)
        .byte 138, 0


        .endscope

        .segment "OVL138"
        .scope Mod138

        jmp OvScan              ; entry 0

        jmp OvStash             ; entry 3
        ; (falls into OvBand: entry 6)

; OvBand (entry 6, module 136): a band's colours into the REU at band x 80.
OvBand: lda argR0
        sta r0L
        lda argR0+1
        sta r0H
        ora r0L
        bne :+
        lda #<diskBlkBuf        ; (0: none: black ink on white, $01; the whole
        sta r0L                 ; byte: ink and paper; a page without colour:
        lda #>diskBlkBuf        ; module 138 decides)
        sta r0H
        ldx #COL_ROW - 1
        lda #$01
@none:  sta diskBlkBuf,x
        dex
        bpl @none
:       lda argR4               ; r1 = rows x 10 (x 2, + x 8)
        asl a
        sta r1L
        sta r2L
        lda argR4+1
        rol a
        sta r1H
        sta r2H
        asl r1L
        rol r1H
        asl r1L
        rol r1H
        clc
        lda r1L
        adc r2L
        sta r1L
        lda r1H
        adc r2H
        adc #>PDFCOL_AT         ; (C clear: under 7520)
        sta r1H
        .assert <PDFCOL_AT = 0, error, "enginepdf.s: PDFCOL_AT"
        lda #COL_ROW
        sta r2L
        lda #0
        sta r2H
        lda #PDFCOL_BANK
        sta r3L
        ldy #REU_STASH
        jsr SysRAMOp
        rts

; OvStash (entry 3, module 136): the strip of 80 cards at r0 (0: blank; r4 = the
; rows before it) as 8 rows of 80 bytes into the REU at PDFSTRIP_AT + 640 x its
; number modulo 32. X = $80 when those waiting are to be written: the 32nd, or
; the page's last; else 0.
OvStash:
        lda argR4+1             ; its number: rows / 8 modulo 32
        lsr a
        lda argR4
        ror a
        lsr a
        lsr a
        and #PDFSTRIPS - 1
        sta pIdx
        lsr a                   ; x 640: x 2.5 pages; pDone = its place
        sta pDone+1
        lda #0
        ror a
        sta pDone
        lda pIdx
        asl a
        adc pDone+1             ; (C clear)
        adc #>PDFSTRIP_AT
        sta pDone+1
        ldy #0                  ; the row
@row:   sty pGot
        ldx #0
        lda argR0
        sta r5L
        ora argR0+1
        beq @put                ; (blank: A = 0)
        lda argR0+1
        sta r5H
@card:  lda (r5),y
        sta diskBlkBuf,x
        lda r5L
        clc
        adc #8
        sta r5L
        bcc :+
        inc r5H
:       inx
        cpx #80
        bne @card
        beq @stash              ; (always)
@put:   sta diskBlkBuf,x
        inx
        cpx #80
        bne @put
@stash: stx r2L
        lda #0
        sta r2H
        lda #<diskBlkBuf
        sta r0L
        lda #>diskBlkBuf
        sta r0H
        lda pDone
        sta r1L
        lda pDone+1
        sta r1H
        lda #PDFCOL_BANK
        sta r3L
        ldy #REU_STASH
        jsr SysRAMOp
        clc
        lda pDone
        adc #80
        sta pDone
        bcc :+
        inc pDone+1
:       ldy pGot
        iny
        cpy #8
        bne @row
        ldx #$80
        lda pIdx
        cmp #PDFSTRIPS - 1
        beq @end
        lda argR4+1
        cmp #>(93 * 8)
        bne @no
        lda argR4
        cmp #<(93 * 8)
        beq @end
@no:    ldx #0
@end:   rts

; OvScan (module 137): pCol = $80 when a card of the page (its colour bytes
; at PDFCOL_AT) has colour, else 0. No colour means every
; card has the system's paper colour (screencolors' low nibble) with
; black or the system's ink, or is $01 (black on white: the bands without
; colour): geoPaint outside its colour mode passes screencolors for empty
; cards and black on the system's paper for cards with drawing (the
; user's print, 2026-12-04: 7200 $BF, 430 $0F, 320 $01). A page with colour
; prints every card as it came, also those in the system's colours (the
; user's choice, 2026-12-04: a colour picture may use them on purpose;
; the theme in use must not change a colour print).
OvScan: lda screencolors        ; r4L: the system's paper, r4H: its ink
        and #$0F
        sta r4L
        lda screencolors
        and #$F0
        sta r4H
        lda #0
        sta pCol
        sta pDone
        sta pDone+1
@piece: jsr GetPiece
        beq @ret                ; (all of them: no colour)
        ldx #0
@byte:  lda diskBlkBuf,x
        inx
        cmp #$01
        beq @on
        tay
        and #$0F                ; the system's paper?
        cmp r4L
        bne @col
        tya
        and #$F0                ; and black or the system's ink?
        beq @on
        cmp r4H
        bne @col
@on:    cpx pGot
        bne @byte
        clc                     ; the next piece
        lda pDone
        adc pGot
        sta pDone
        bcc @piece
        inc pDone+1
        bcs @piece              ; (always)
@col:   lda #$80                ; colour: done
        sta pCol
@ret:   rts

        .include "pdfpiece.inc"

        .endscope
