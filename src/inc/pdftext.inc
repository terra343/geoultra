; pdftext.inc (included in time.s, module 94, entry 3, which has the room): the
; text pages of GU PDF (draft and near letter quality; enginepdf.s module 136
; has the calls). The page's text waits in the REU at PDFSTRIP_AT, as the lines of
; a PDF content stream, "(text) Tj T*"; the script before it (pdfdata.s)
; has the font and the place. TEXT_LEN in the REU: its length so far.
;   argR2H = PDF_START: a page begun
;            PDF_LINE:  the string at argR0 added; CR ends a line, other codes
;                       below 32 are left out. German programs' letters
;                       (nationality 1) as WinAnsi has them.
;            PDF_TEXT:  the page's end: pDone = its bytes at PDFSTRIP_AT
;            PDF_LEN:   that length in decimal there, pDone = its digits
; X = 0. PDF_TEXT and PDF_LEN leave TEXT_LEN as it is: the print queue may ask again.
; Written from Adobe's PDF Reference 1.4 (text operators, literal strings).

pDone           = feInfo + 3    ; as enginepdf.s: bytes in the REU (word)
pGot            = feInfo + 5    ; bytes in diskBlkBuf
pIdx            = feInfo + 6    ; the string's index
TEXT_LEN        = PDFCOL_AT + 94 * 80   ; (behind the colour bytes)
        .assert TEXT_LEN + 2 <= PDFSTRIP_AT, error, "pdftext.inc: TEXT_LEN"
LONGEST         = 256 * (NextLineEnd - NextLine)        ; 256 CRs in a string
TEXT_MAX        = PDFSTRIP_LEN - LONGEST - 256  ; past it, strings are left out (a
                                ; page of 66 lines by 80 has some 6 KB)

PdfText:
        ldx #0
        stx pGot
        lda argR2+1
        cmp #PDF_START
        bne @on
        stx pDone
        stx pDone+1
        lda #'('
        jsr PutByte
        jmp KeepLen
@on:    ldy #REU_FETCH
        jsr LenOp
        lda argR2+1
        cmp #PDF_LINE
        beq Line
        cmp #PDF_LEN
        bne :+
        jmp Length
:       ldx #Tail - Texts
        jsr PutTexts
        jmp Flush

; Line: the string's bytes.
Line:   lda pDone+1
        cmp #>TEXT_MAX
        bcs @full               ; (no room: no page looks like this)
        lda argR0
        sta r5L
        lda argR0+1
        sta r5H
        ldy #0
@byte:  sty pIdx
        lda (r5),y
        beq KeepLen
        cmp #CR
        beq @line
        cmp #' '
        bcc @next
        ldx nationality
        dex
        bne @plain
        ldx #GerEnd - German - 1
:       cmp German,x
        beq @german
        dex
        bpl :-
@plain: cmp #'('
        beq @quote
        cmp #')'
        beq @quote
        cmp #$5C                ; (a backslash)
        bne @put
@quote: pha
        lda #$5C
        jsr PutByte
        pla
@put:   jsr PutByte
@next:  lda pGot
        cmp #240                ; (room for the longest of one byte)
        bcc :+
        jsr Flush
:       ldy pIdx
        iny
        bne @byte
        jsr Flush               ; 256 characters done (outside the queue:
        lda pDone+1             ; spool.s passes at most 254): the next, if
        cmp #>TEXT_MAX          ; there is room for as many
        bcs KeepLen
        inc r5H
        ldy #0
        beq @byte               ; (always)
@full:  ldx #0
        rts
@german:
        lda WinAnsi,x
        bne @put                ; (always)
@line:  ldx #NextLine - Texts
        jsr PutTexts
        jmp @next

KeepLen:
        jsr Flush
        ldy #REU_STASH
; LenOp: pDone from or to TEXT_LEN (Y the REU's operation).
LenOp:  lda #<pDone
        sta r0L
        lda #>pDone
        sta r0H
        lda #<TEXT_LEN
        sta r1L
        lda #>TEXT_LEN
        sta r1H
        lda #2
Op:     sta r2L
        lda #0
        sta r2H
        lda #PDFCOL_BANK
        sta r3L
        jsr SysRAMOp
Done:   ldx #0
        rts

; Length: pDone + the tail's bytes in decimal.
Length: clc
        lda pDone
        adc #TailEnd - Tail - 1
        sta r5L
        lda pDone+1
        adc #0
        sta r5H
        lda #0
        sta pDone
        sta pDone+1
        ldx #4                  ; ten thousands first
@digit: lda #'0'
        sta r6L
@sub:   lda r5L
        sec
        sbc TenLo,x
        tay
        lda r5H
        sbc TenHi,x
        bcc @got
        sta r5H
        sty r5L
        inc r6L
        bne @sub                ; (always)
@got:   lda r6L                 ; (zeros in front: a number all the same)
        jsr PutByte
        dex
        bpl @digit
        ; (falls into Flush)

; Flush: diskBlkBuf's pGot bytes to the REU at pDone, counted. X = 0.
Flush:  lda #<diskBlkBuf
        sta r0L
        lda #>diskBlkBuf
        sta r0H
        lda pDone
        sta r1L
        clc
        lda pDone+1
        adc #>PDFSTRIP_AT
        sta r1H
        lda pGot
        beq Done                ; (a length of 0 would be 64 KB)
        pha
        ldy #REU_STASH
        jsr Op
        pla
        clc
        adc pDone
        sta pDone
        bcc :+
        inc pDone+1
:       stx pGot                ; (X = 0)
        rts

; PutTexts: Texts + X, zero-ended. PutByte: A. Both into diskBlkBuf; PutByte
; keeps X.
PutTexts:
        lda Texts,x
        beq :+
        jsr PutByte
        inx
        bne PutTexts            ; (always)
PutByte:
        ldy pGot
        sta diskBlkBuf,y
        inc pGot
:       rts

TenLo:  .byte <1, <10, <100, <1000, <10000
TenHi:  .byte >1, >10, >100, >1000, >10000
German: .byte $5B, $5C, $5D, $7B, $7C, $7D, $7E, $40    ; Ae Oe Ue ae oe ue ss, paragraph sign
GerEnd:
WinAnsi:.byte $C4, $D6, $DC, $E4, $F6, $FC, $DF, $A7
Texts:
NextLine:
        .byte ") Tj T*", 10, "("
NextLineEnd:
        .byte 0
Tail:   .byte ") Tj ET", 0
TailEnd:
