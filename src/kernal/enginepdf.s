; File engine: FE_PDFCOL, the colour of GU PDF's pages (modules 136, a
; band, and 137, a page's end;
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
; X = 0 or the error.

        .include "geos.inc"
        .include "hw.inc"
        .include "kcalls.inc"
        .include "engine.inc"

        .import OvlCall, SysRAMOp

PIECE           = 120           ; bytes per WRITE (as module 63)
COL_ROW         = 80            ; a band's colour bytes
COL_LEN         = 94 * COL_ROW  ; a page's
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
        beq Band
        jsr Print
        bne Ret
        jmp PageEnd             ; (module 137)

; A band: its ink colours into the REU at band x 80; the page's first makes
; gupdf.tmp.
Band:   lda argR0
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
        ldx #0
        lda argR4
        ora argR4+1
        bne Ret                 ; (X = 0)
        jsr Print
        bne Ret
        lda #UO_ALWAYS          ; the sign that a page is being written
        jsr OpenTmp
        bne Ret
        jmp Close
Ret:    rts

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

PageEnd:                        ; (r2H 1: module 137, then gupdf.tmp away;
        jsr End137              ; an error of the delete is dropped)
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

        .include "feult.inc"

; OvPageEnd (module 136, in the print folder already): the page's colour
; bytes written to the PDF from its end on, a piece at a time.
OvPageEnd:
        jsr Scan                ; (module 138: pCol)
        lda #0
        sta pDone
        sta pDone+1
        jsr OpenPdf
        beq @piece
        jmp Close               ; (a failed SEEK leaves it open: closed, the
                                ; first error kept)
@piece: jsr GetPiece
        beq @shut               ; (all of them: X = 0)
        lda #U_WRITE
        jsr UBegin
        lda pGot
        jsr UPut
        lda #0
        jsr UPut
        sta pIdx
@byte:  ldx pIdx
        lda diskBlkBuf,x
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
@put:   jsr UPut
        inc pIdx
        lda pIdx
        cmp pGot
        bne @byte
        jsr Exec
        bne @shut
        clc
        lda pDone
        adc pGot
        sta pDone
        bcc @piece
        inc pDone+1
        bcs @piece              ; (always)
@shut:  jmp Close

        .include "pdfpiece.inc"

; OpenPdf: the PDF (its path's last part, r1 at the call) opened for
; writing and set to its length + pDone (r0, r2L at the call). X = 0 or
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
        lda #U_SEEK             ; its length + pDone
        jsr UBegin
        clc
        lda argR0
        adc pDone
        jsr UPut
        lda argR0+1
        adc pDone+1
        jsr UPut
        lda argR2
        adc #0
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
