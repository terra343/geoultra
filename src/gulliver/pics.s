; GUlliver: the pictures of a page (docs/design/GULLIVER.md "Pictures"). The Companion's
; gateway gives each as a link, "/pic?a=..."; a click on it, or `picsOn` for all of a page,
; fetches it in black and white and as wide as the page (webgate.py picture()): "GP",
; its bytes a line, its height in rows of text, the dots. They go into a bank of their own,
; the page is laid out again, and lay.s leaves the rows free after the link (PicRows).
; Own code.

        .include "geos.inc"
        .include "web.inc"
        .include "doc.inc"

        .import textBuf, inLine, lines, links, total, note, url, top, drawn, wide, rowY
        .import LinkGet, LineGet, PageFlush, PageAgain, ReuDo, UrlJoin, HttpStart, HttpStep, HttpStop
        .import ByGate, Status, ShowPage, PutDots, layLink
        .export PicIs, PicsNew, PicClick, PicTick, PicStop, PicByte, PicRows, PicRow, picking, picsOn, picLink, picNext
        .export PicFind, picCount, picL, picH, picAtL, picAtH, picW, picR
PicFind         = Find

StashRAM        = $C2C8         ; GEOS jump table
FetchRAM        = $C2CB
PIC_MAX         = 24
WIDE_MAX        = 75            ; bytes a line; 37 in 40 columns
ROWS_MAX        = 15
HEAD            = 4             ; what stands before the dots

        .segment "BSS"

picking:        .res 1          ; one is being fetched
picsOn:         .res 1          ; $80: all of a page's, without a click (marks.s)
picLink:        .res 2          ; its link, from 0 (gulliver.s Press sets it for PicClick)
want:           .res 2          ; the one clicked, to be fetched; high byte $FF: none
picNext:        .res 2          ; picsOn: the link to look at next
clicked:        .res 1          ; $80: it was asked for with a click
bad:            .res 1          ; what comes is no picture, or there is no room
got:            .res 1          ; bytes of its head
todo:           .res 2          ; bytes still to come
to:             .res 2          ; where the next goes
free:           .res 2          ; the bank's first free byte
picCount:       .res 1          ; the pictures there are:
picL:           .res PIC_MAX    ; the links begun with it (LN_LINK)
picH:           .res PIC_MAX
picAtL:         .res PIC_MAX
picAtH:         .res PIC_MAX
picW:           .res PIC_MAX
picR:           .res PIC_MAX    ; (the new one's from its head on, before it counts)
line:           .res 2          ; the page's line where the last one stands
kept:           .res 3          ; total, the page's
oldLine:        .res LINE_LEN   ; the line at the top
oldTop:         .res 2
char:           .res 1
dots:           .res 1

        .segment "RODATA"

Path:           .byte "/pic?", 0
Wide40:         .byte "&w=37", 0
Wide80:         .byte "&w=75", 0
        .assert Wide80 - Wide40 = 6, error, "pics.s: Begin"
TPicture:       .byte "Loading the picture ...", 0
TNoPicture:     .byte "This picture could not be loaded.", 0

        .segment "CODE"

; PicsNew: a new page: no pictures. Destroys A.
PicsNew:
        lda #0
        sta picNext
        sta picNext + 1
        lda #$FF
        sta want + 1
Forget: lda #0
        sta picCount
        sta free
        sta free + 1
        rts

; PicIs: is the address in textBuf (a link of this page) one of the gateway's pictures?
; C clear: yes. Destroys A, X, Y.
PicIs:  ldx #0
@c:     lda Path,x
        beq @gate
        cmp textBuf,x
        bne @no
        inx
        bne @c
@gate:  jmp ByGate
@no:    sec
        rts

; PicClick: link picLink, its address in textBuf, was clicked. C set: it is no picture.
; Else it will be fetched, unless it is there.
PicClick:
        jsr PicIs
        bcs @r
        jsr FindLink
        bcc @r
        lda picLink
        sta want
        lda picLink + 1
        sta want + 1
        lda #<TPicture
        ldy #>TPicture
        jsr Tell
        clc
@r:     rts

; Tell: A/Y = a message in the status line; A/Y = 0: none any more.
Tell:   sta note
        sty note + 1
        jmp Status

; FindLink: the picture of link picLink; Find: of link number A/X as lines have it
; (LN_LINK, from 1). X = its place; C set: not there. Destroys A, Y.
FindLink:
        lda picLink
        ldx picLink + 1
        clc
        adc #1
        bcc Find
        inx
Find:   sta char
        stx dots
        ldx picCount
@one:   dex
        bmi @no
        lda picL,x
        cmp char
        bne @one
        lda picH,x
        cmp dots
        bne @one
        clc
        rts
@no:    sec
        rts

; PicStop: no more of the picture that comes, nor of those after it.
PicStop:
        lda picking
        beq :+
        jsr HttpStop
        jsr Over
:       lda #$FF
        sta want + 1
Enough: lda #$FF                ; (more than there can be links)
        sta picNext + 1
        rts

; Over: the connection is the page's again.
Over:   lda #0
        sta picking
        ldx #2
@t:     lda kept,x
        sta total,x
        dex
        bpl @t
        rts

; PicTick: with nothing of the page to come: what there is to do for the pictures.
PicTick:
        lda picking
        beq :+
        jmp Step
:       lda want + 1
        cmp #$FF
        beq :+
        jmp Wanted
:       lda picsOn
        bpl @r
        lda picNext                ; one link a time
        ldx picNext + 1
        cmp links
        txa
        sbc links + 1
        bcs @r
        stx picLink + 1
        lda picNext
        sta picLink
        ora picNext + 1
        bne :+
        jsr PageFlush           ; (LinkGet's)
:       inc picNext
        bne :+
        inc picNext + 1
:       jsr Address
        bcs @r
        jsr PicIs
        bcs @r
        jsr FindLink
        bcc @r
        lda #0
        beq Begin
@r:     rts
Wanted: sta picLink + 1
        lda want
        sta picLink
        lda #$FF
        sta want + 1
        jsr Address
        lda #$80
        bne Begin
Address:
        lda picLink
        ldx picLink + 1
        jmp LinkGet

; Begin: the picture at textBuf's address asked for; A = clicked.
Begin:  sta clicked
        ldx #2
@t:     lda total,x
        sta kept,x
        dex
        bpl @t
        lda picCount
        cmp #PIC_MAX
        bcc @room
        lda clicked             ; no place in the list: the others go
        bmi :+
        jmp Enough
:       jsr Forget
@room:  lda #<textBuf
        ldy #>textBuf
        jsr UrlJoin
        bcs @no
        ldx #$FF
@end:   inx
        lda url,x
        bne @end
        cpx #URL_SIZE - 6
        bcs @no
        ldy #0
        bit wide
        bpl @w
        ldy #Wide80 - Wide40
@w:     lda Wide40,y
        sta url,x
        beq @go
        iny
        inx
        bne @w
@go:    sta got                 ; (0)
        sta bad
        lda #1                  ; (BodyStart's: HttpStep's too)
        sta picking
        jsr HttpStart
        txa
        beq @r
        jsr Over                ; (the gateway does not answer: no more of them)
        jsr Enough
@no:    lda clicked
        bpl @r
        lda #<TNoPicture
        ldy #>TNoPicture
        jmp Tell
@r:     rts

; Step: what has come of it.
Step:   jsr HttpStep
        cmp #HS_WAIT
        beq @r
        cmp #HS_MORE
        beq @r
        pha
        jsr Over
        pla
        cmp #HS_DONE
        bne @no
        lda bad
        ora todo
        ora todo + 1
        bne @no
        lda got
        cmp #HEAD
        bcs @there
@no:    lda clicked
        bpl @r
        lda #<TNoPicture
        ldy #>TNoPicture
        jmp Tell
@r:     rts
@there: ldx picCount
        lda free
        sta picAtL,x
        lda free + 1
        sta picAtH,x
        lda to
        sta free
        lda to + 1
        sta free + 1
        lda picLink
        clc
        adc #1
        sta picL,x
        lda picLink + 1
        adc #0
        sta picH,x
        inc picCount
        lda #0
        tay
        jsr Tell

; Again: the page laid out with it. What was at the top stays there, and nothing is
; drawn when the picture is not on the screen.
Again:  lda top
        ldx top + 1
        jsr LineGet
        ldx #LINE_LEN - 1
@old:   lda inLine,x
        sta oldLine,x
        dex
        bpl @old
        jsr PageAgain
        lda #0                  ; the same line, or the last that begins no later
        sta top
        sta top + 1
        sta oldTop
        sta oldTop + 1
@find:  lda oldTop
        cmp lines
        lda oldTop + 1
        sbc lines + 1
        bcs @draw
        lda oldTop
        ldx oldTop + 1
        jsr LineGet
        lda oldLine + LN_POS
        cmp inLine + LN_POS
        lda oldLine + LN_POS + 1
        sbc inLine + LN_POS + 1
        bcc @draw               ; (it begins later)
        lda oldTop
        sta top
        lda oldTop + 1
        sta top + 1
        ldx #LINE_LEN - 1
@same:  lda inLine,x
        cmp oldLine,x
        bne @next
        dex
        bpl @same
        ldx picCount               ; the very same: is the picture on the screen?
        lda line                ; (the line before it may be shorter now)
        clc
        adc picR - 1,x
        tay
        lda line + 1
        adc #0
        tax
        tya
        cmp top
        txa
        sbc top + 1
        bcc @r                  ; (it ends above)
        lda top
        adc #ROWS - 1           ; (C is set)
        tay
        lda top + 1
        adc #0
        tax
        tya
        cmp line
        txa
        sbc line + 1
        bcs @draw
@r:     rts
@next:  inc oldTop
        bne @find
        inc oldTop + 1
        bne @find
@draw:  jmp ShowPage

; PicByte (BodyByte): A = the picture's next byte. Destroys A, X, Y, r0-r3.
PicByte:
        ldx bad
        bne @r
        ldx got
        cpx #HEAD
        bcs @dot
        inc got
        ldy picCount
        dex
        bmi @g
        beq @p
        dex
        beq @wide
        cmp #ROWS_MAX + 1       ; the rows: the last of its head
        bcs @bad
        sta picR,y
        jmp Room
@g:     cmp #'G'
        bne @bad
        rts
@p:     cmp #'P'
        bne @bad
        rts
@wide:  bit wide                ; (40 columns: half as many)
        bmi :+
        cmp #WIDE_MAX / 2 + 1
        bcs @bad
:       cmp #WIDE_MAX + 1
        bcs @bad
        sta picW,y
        rts
@bad:   lda #1
        sta bad
@r:     rts
@dot:   sta char
        lda todo
        ora todo + 1
        beq @bad                ; (longer than it said)
        lda todo
        bne :+
        dec todo + 1
:       dec todo
        LoadW r0, char
        lda to
        sta r1L
        lda to + 1
        sta r1H
        inc to
        bne :+
        inc to + 1
:       lda #1
        ldx #PIC_BANK
        jsr ReuDo
        jmp StashRAM

; Room: todo and `to` for the new one, Y = picCount. Without room for it a clicked one
; takes the place of all the others.
Room:   lda #0
        sta todo
        sta todo + 1
        lda picR,y              ; rows * 10 lines of W bytes
        beq @bad
        jsr Ten
        tax
@line:  lda todo
        clc
        adc picW,y
        sta todo
        bcc :+
        inc todo + 1
:       dex
        bne @line
        lda todo
        ora todo + 1
        beq @bad
@place: lda free
        sta to
        lda free + 1
        sta to + 1
        lda free
        clc
        adc todo
        lda free + 1
        adc todo + 1
        bcc @r
        bit clicked
        bpl @full
        lda picW,y              ; the first of the list then
        sta picW
        lda picR,y
        sta picR
        jsr Forget
        beq @place
@full:  jsr Enough
@bad:   lda #1
        sta bad
@r:     rts

; Ten: A (up to 15) * 10; keeps X, Y.
Ten:    asl
        sta char
        asl
        asl
        adc char
        rts

; PicRows (from lay.s): A = the rows of the picture that the link loads which ends here
; (layLink); 0: none. Destroys X, Y.
PicRows:
        lda layLink
        ldx layLink + 1
        jsr Find
        lda #0
        bcs @r
        txa
        tay
        iny
        cpy picCount               ; the last one: where it comes
        bne :+
        lda lines
        sta line
        lda lines + 1
        sta line + 1
:       lda picR,x
@r:     rts

; PicRow (from show.s): the line inLine, a row of a picture, at rowY.
PicRow: lda inLine + LN_LINK
        ldx inLine + LN_LINK + 1
        jsr Find
        bcs @r
        lda picAtL,x            ; its first line: LN_X * 10 lines on
        sta to
        lda picAtH,x
        sta to + 1
        lda picW,x
        sta got
        lda inLine + LN_X
        jsr Ten
        tax
        beq @draw
@on:    jsr OneOn
        dex
        bne @on
@draw:  lda #0
        sta dots
@line:  LoadW r0, textBuf
        lda to
        sta r1L
        lda to + 1
        sta r1H
        lda got
        ldx #PIC_BANK
        jsr ReuDo
        jsr FetchRAM
        lda rowY
        clc
        adc dots
        ldx got
        jsr PutDots
        jsr OneOn
        inc dots
        lda dots
        cmp #10
        bcc @line
@r:     rts
OneOn:  lda to
        clc
        adc got
        sta to
        bcc :+
        inc to + 1
:       rts
