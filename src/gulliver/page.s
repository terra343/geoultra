; GUlliver: the page in the REU (docs/design/GULLIVER.md "The program"): what
; read.s gives goes there as it comes, and through lay.s, whose lines go there too.
; Banks of the application's own (0 is MoveData's):
;   1  the text with its codes, 64 KB; the rest of a longer page is left out (cut)
;   2  the links' addresses, each with its 0
;   3  the lines, LINE_LEN bytes each, 8191 at most
;   4  where each link's address begins in bank 2, 2 bytes each
;   5  the history's addresses (gulliver.s); from $8000 the part of the background
;      screen that marks.s borrows, from $A000 the last places saved at (down.s Last)
;   6  GUlliver's own pages (gulliver.s, TEXTS) and the parts that marks.s Overlay fetches,
;      each at the address it was loaded at
;   7  the pictures (pics.s)
; Own code.

        .include "geos.inc"
        .include "web.inc"
        .include "doc.inc"

        .import LayStart, LayByte, line, PicsNew, SelNone
        .export PageNew, PageAgain, DocOut, LinkOut, LineOut
        .export docAt, LineOf, PageFlush, LineGet, LinkGet, ReuDo
        .export lines, links, cut, textBuf, inLine

StashRAM        = $C2C8         ; GEOS jump table
FetchRAM        = $C2CB
DOC_BANK        = 1
LINK_BANK       = 2
LINE_BANK       = 3
INDEX_BANK      = 4
LINES_MAX       = $1FFF

        .segment "LOW"                  ; (as PAGES)

again:          .res 2          ; PageAgain's place

        .segment "PAGES"                ; (on a page; not cleared at the start)

docBuf:         .res 256        ; the text's last, unfinished 256 bytes
linkBuf:        .res 256        ; the addresses'
textBuf:        .res 256        ; a line's bytes (LineGet), an address (LinkGet)

        .segment "BSS"

docAt:          .res 2          ; where the next byte goes
linkAt:         .res 2
links:          .res 2          ; begun
lines:          .res 2
cut:            .res 1          ; the page was too long
seek:           .res 2          ; (LineOf)
newLink:        .res 1          ; the next byte of LinkOut begins an address
inLine:         .res LINE_LEN   ; the line LineGet got

        .segment "CODE"

; PageNew: no page. Destroys A, X.
PageNew:
        lda #0
        sta docAt
        sta docAt + 1
        sta linkAt
        sta linkAt + 1
        sta links
        sta links + 1
        sta cut
        lda #1
        sta newLink
        jsr PicsNew
        jsr SelNone
NoLines:
        lda #0
        sta lines
        sta lines + 1
        jmp LayStart

; PageAgain: the page that is there laid out again (another width).
; Destroys A, X, Y, r0-r3.
PageAgain:
        jsr PageFlush
        jsr NoLines
        lda #0
        sta again
        sta again + 1
@page:  lda #DOC_BANK
        ldx again + 1
        ldy #>docBuf
        jsr Whole
        jsr FetchRAM
@byte:  lda again
        cmp docAt
        lda again + 1
        sbc docAt + 1
        bcs @end
        ldx again
        lda docBuf,x
        jsr LayByte
        inc again
        bne @byte
        inc again + 1
        bne @page
@end:   lda cut                 ; (docBuf holds the last piece again)
        beq :+
        lda #DOC_END            ; (a page that was too long has none)
        jmp LayByte
:       rts

; DocOut (from read.s): A = the text's next byte. Destroys A, X, Y, r0-r3.
DocOut: ldx cut
        beq @in
        cmp #DOC_END
        beq @lay                ; (it still ends the last line)
        rts
@in:    ldx docAt
        sta docBuf,x
        pha
        inc docAt
        bne @got
        lda #DOC_BANK           ; 256 are full
        ldx docAt + 1
        ldy #>docBuf
        jsr Whole
        jsr StashRAM
        inc docAt + 1
        lda docAt + 1
        cmp #$FF                ; (the last 256 bytes stay free: 16 bits do)
        bne @got
        inc cut
@got:   pla
@lay:   jmp LayByte

; LinkOut (from read.s): A = the addresses' next byte.
LinkOut:
        ldx linkAt + 1
        cpx #$FF                ; (full: links without an address do nothing)
        beq @r
        pha
        lda newLink
        beq @on
        LoadW r0, linkAt        ; an address begins: its place
        lda links
        asl
        sta r1L
        lda links + 1
        rol
        sta r1H
        lda #2
        ldx #INDEX_BANK
        jsr ReuDo
        jsr StashRAM
        inc links
        bne @on
        inc links + 1
@on:    pla
        ldx linkAt
        sta linkBuf,x
        ldx #0
        cmp #0
        bne :+
        inx
:       stx newLink
        inc linkAt
        bne @r
        lda #LINK_BANK
        ldx linkAt + 1
        ldy #>linkBuf
        jsr Whole
        jsr StashRAM
        inc linkAt + 1
@r:     rts

; LineOut (from lay.s): `line` is ready.
LineOut:
        lda lines + 1
        cmp #>LINES_MAX
        bcs @r
        LoadW r0, line
        lda lines
        ldx lines + 1
        jsr LineAt
        jsr StashRAM
        inc lines
        bne @r
        inc lines + 1
@r:     rts

; LineAt: r1-r3 for line A/X (low, high).
LineAt: sta r1L
        stx r1H
        ldx #3
@mul:   asl r1L
        rol r1H
        dex
        bne @mul
        .assert LINE_LEN = 8, error, "page.s: LineAt"
        lda #LINE_LEN
        ldx #LINE_BANK

; ReuDo: r2, r3L for A bytes (1-255) in bank X.
ReuDo:  sta r2L
        lda #0
        sta r2H
        stx r3L
        rts

; Whole: r0-r3 for 256 bytes: buffer Y (its page), bank A, there at X * 256.
Whole:  sta r3L
        stx r1H
        sty r0H
        lda #0
        sta r0L
        sta r1L
        sta r2L
        lda #1
        sta r2H
        rts

; PageFlush: the unfinished pieces to the REU as well, for LineGet and LinkGet
; while the page still comes. Destroys A, X, Y, r0-r3.
PageFlush:
        lda #DOC_BANK
        ldx docAt + 1
        ldy #>docBuf
        jsr Whole
        jsr StashRAM
        lda #LINK_BANK
        ldx linkAt + 1
        ldy #>linkBuf
        jsr Whole
        jmp StashRAM

; LineGet: line A/X in inLine, its bytes in textBuf (after PageFlush).
; Destroys A, X, Y, r0-r3.
LineGet:
        jsr LineAt
        LoadW r0, inLine
        jsr FetchRAM
        lda inLine + LN_COUNT
        beq @r
        LoadW r0, textBuf
        lda inLine + LN_POS
        sta r1L
        lda inLine + LN_POS + 1
        sta r1H
        lda inLine + LN_COUNT
        ldx #DOC_BANK
        jsr ReuDo
        jsr FetchRAM
@r:     rts

; LineOf: A/X = the last line that begins at or before place A/X of the text (0: none).
; Destroys Y, r0-r3, again.
LineOf: sta again
        stx again + 1
        lda lines
        sta seek
        lda lines + 1
        sta seek + 1
@one:   lda seek                ; from the last one back
        ora seek + 1
        beq @end
        lda seek
        bne :+
        dec seek + 1
:       dec seek
        lda seek
        ldx seek + 1
        jsr LineAt
        LoadW r0, inLine
        jsr FetchRAM
        lda again
        cmp inLine + LN_POS
        lda again + 1
        sbc inLine + LN_POS + 1
        bcc @one
@end:   lda seek
        ldx seek + 1
        rts

; LinkGet: the address of link A/X (from 0) in textBuf. C set: there is none.
LinkGet:
        cpx links + 1
        bcc @is
        bne @no
        cmp links
        bcs @no
@is:    asl
        sta r1L
        txa
        rol
        sta r1H
        LoadW r0, again
        lda #2
        ldx #INDEX_BANK
        jsr ReuDo
        jsr FetchRAM
        LoadW r0, textBuf
        lda again
        sta r1L
        lda again + 1
        sta r1H
        lda #URL_MAX + 1
        ldx #LINK_BANK
        jsr ReuDo
        jsr FetchRAM
        clc
        rts
@no:    sec
        rts
