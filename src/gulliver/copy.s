; GUlliver: what is selected to GeoUltra's clipboard (docs/design/GULLIVER.md "Copy and
; save"): text as a text scrap with its styles, a picture as a photo scrap, else the page's
; address. The code waits in the REU and runs in the background screen, the scrap being
; made below it (marks.s Overlay). The formats: docs/reference/FILE_FORMATS.md. Own code.

        .include "geos.inc"
        .include "web.inc"
        .include "doc.inc"

        .import selOn, selPic, SelOrder, selFrom, selUntil, PageFlush, LineOf, ReuDo, inLine, textBuf, wide
        .import PicFind, picAtL, picAtH, picW, picR, OwnUrl
        .importzp sp

FetchRAM        = $C2CB         ; GEOS jump table
SaveFile        = $C1ED
DeleteFile      = $C238
DOC_BANK        = 1             ; (page.s has the banks)
PIC_BANK        = 7
BUF             = $6000         ; the scrap
BUF_END         = $77F0
FONT            = 9             ; BSW, 9 points
PIC_HIGH        = 144           ; geoWrite takes no more
COLOUR          = $BF
header          = $7E00         ; (not fileHeader: the scrap store wants the name after it changed that)
O_TYPE          = $44           ; a header block's places
O_LOAD          = $47
O_END           = $49
O_CLASS         = $4D
SYSTEM_TYPE     = 15            ; (as geoWrite gives its scraps)

        .segment "ZEROPAGE" : zeropage

cp:     .res 2                  ; where the scrap's next byte goes

        .segment "COPY"

.macro Text at                  ; A/Y = a text
        lda #<(at)
        ldy #>(at)
.endmacro

; (Overlay's entry.) A/Y = a message.
Copy:   LoadW cp, BUF
        lda #0
        sta full
        lda selOn
        bne CopyText
        lda selPic
        ora selPic + 1
        beq :+
        jmp CopyPic
:       jsr Start               ; the address
        lda #0
        jsr Style
        jsr OwnUrl
        ldy #0
@c:     lda (sp),y
        beq @end
        sty at
        jsr Put
        ldy at
        iny
        bne @c
@end:   jsr SaveText
        bne Failed
        Text TAddress
        rts
Failed: Text TNo
        rts

CopyText:
        jsr PageFlush
        jsr Start
        jsr SelOrder
        lda selFrom
        ldx selFrom + 1
        jsr LineOf              ; (inLine = the line)
        lda inLine + LN_POS
        sta at
        lda inLine + LN_POS + 1
        sta at + 1
        lda inLine + LN_X
        sta inList
        ldx #0
        lda inLine + LN_STYLE
        sta style
        and #LS_PICTURE
        beq :+
        stx style               ; (a picture's row, a rule, an empty line: not known)
:       stx breaks
        stx bullet
        stx leave
        stx skip
        stx some
        dex                     ; ($FF: no style written yet)
        stx shown
@byte:  lda at
        cmp selUntil
        lda at + 1
        sbc selUntil + 1
        bcs @end
        LoadW r0, char
        lda at
        sta r1L
        lda at + 1
        sta r1H
        lda #1
        ldx #DOC_BANK
        jsr ReuDo
        jsr FetchRAM
        inc at
        bne :+
        inc at + 1
:       lda skip
        beq :+
        dec skip
        jmp @byte
:       lda char
        beq @end
        jsr One
        lda full
        bne @end
        jmp @byte
@end:   lda cp                  ; (anything?)
        cmp #<(BUF + 2)
        bne :+
        lda cp + 1
        cmp #>(BUF + 2)
        beq @none
:       jsr SaveText
        beq :+
        jmp Failed
:       lda full
        bne @cut
        Text TText
        rts
@cut:   Text TCut
        rts
@none:  Text TNone
        rts

; One: A = the page's byte before `at`.
One:    cmp #' '
        bcc :+
        jmp Letter
:       cmp #DOC_BOLD
        bcc @break
        cmp #DOC_ITALICEND + 1
        bcs @more
        sec                     ; bold, italic: each and its end
        sbc #DOC_BOLD
        lsr
        tax
        lda Bits,x
        bcs @off
@on:    ora style
        bne @set
@off:   eor #$FF
        and style
@set:   sta style
@r:     rts
@more:  ldx #LS_LINK
        cmp #DOC_LINK
        beq @onX
        cmp #DOC_LINKEND
        beq @offX
        ldx #LS_PRE
        cmp #DOC_PRE
        beq @paraOn
        cmp #DOC_PREEND
        beq @paraOff
        cmp #DOC_ITEM
        beq @item
        jmp Para                ; (DOC_RULE)
@onX:   txa
        jmp @on
@offX:  txa
        jmp @off
@paraOn:
        jsr ParaX
        jmp @onX
@paraOff:
        jsr ParaX
        jmp @offX
@break: ldx #LS_HEAD
        cmp #DOC_HEAD
        bcc @line
        beq @head
        bne @paraOff            ; (DOC_HEADEND)
@head:  inc skip
        jmp @paraOn
@line:  cmp #DOC_PARA
        beq Para
        lda breaks              ; DOC_BREAK: a line's end, two at most
        cmp #2
        bcs @r
        inc breaks
        rts
@item:  inc skip
        ldx #1
        lda inList
        bne :+
        cpx breaks
        bcs :+
        ldx breaks
:       stx breaks
        lda #1
        sta inList
        sta bullet
        lsr leave
        rts
ParaX:  txa
        pha
        jsr Para
        pla
        tax
        rts
Para:   lda bullet              ; (<li><p>: beside its bullet)
        bne :+
        lda #2
        sta breaks
        sta leave
:       rts
Bits:   .byte LS_BOLD, LS_ITALIC

; Letter: A = a letter. Those before the selection only count for the style.
Letter: lda selFrom
        cmp at
        lda selFrom + 1
        sbc at + 1
        bcc :+
        lda #0
        sta breaks
        sta bullet
        rts
:       lda leave
        beq :+
        lda #0
        sta leave
        sta inList
:       lda some
        beq @first
@cr:    lda breaks
        beq @done
        dec breaks
        lda #CR
        jsr Put
        lda #0                  ; (a space at a line's start: none)
        sta some
        beq @cr
@done:  lda some
        bne @bullet
@first: lda char
        cmp #' '
        bne :+
        lda style
        and #LS_PRE
        bne :+
        rts
:       lda #0
        sta breaks
@bullet:
        lda bullet
        beq @style
        dec bullet
        bit shown               ; (a scrap begins with a style)
        bpl :+
        lda #0
        sta shown
        jsr Style
:       lda #'-'
        jsr Put
        lda #' '
        jsr Put
@style: inc some
        lda some
        bne :+
        inc some
:       ldx #0                  ; GEOS's bits
        lda style
        and #LS_BOLD | LS_HEAD
        beq :+
        ldx #SET_BOLD
:       txa
        tay
        lda style
        and #LS_ITALIC
        beq :+
        tya
        ora #SET_ITALIC
        tay
:       lda style
        and #LS_LINK
        beq :+
        tya
        ora #SET_UNDERLINE
        tay
:       tya
        cmp shown
        beq :+
        sta shown
        jsr Style
        lda full
        bne StyleR
:       lda char

; Put: A into the scrap; when there is no room, `full`.
Put:    ldy cp + 1
        cpy #>BUF_END
        bcc @is
        ldy cp
        cpy #<BUF_END
        bcs @full
@is:    ldy #0
        sta (cp),y
        inc cp
        bne :+
        inc cp + 1
:       rts
@full:  sty full
        rts

; Start: a text scrap: its length (SaveText), then a style, the letters.
Start:  LoadW cp, BUF + 2
        rts

; Style: A = GEOS's style bits, into the scrap; `full` when it and a letter do not fit (never a
; part of one). Never two without a letter between them: geoWrite 2.1 steps over a scrap's style
; and the letter after it (5 bytes), would land on the second one's zero byte, and hang.
Style:  tax
        lda cp
        cmp #<(BUF_END - 4)
        lda cp + 1
        sbc #>(BUF_END - 4)
        bcc :+
        sta full                ; (its high byte's difference may be 0:)
        inc full
StyleR: rts
:       txa
        pha
        lda #NEWCARDSET
        jsr Put
        lda #FONT
        jsr Put
        lda #0
        jsr Put
        pla
        jmp Put

; SaveText: the text scrap saved. X, Z: the error.
SaveText:
        lda cp
        sec
        sbc #<(BUF + 2)
        sta BUF
        lda cp + 1
        sbc #>(BUF + 2)
        sta BUF + 1
        ldx #0
        beq Save
SavePic:
        ldx #PhotoName - TextName
; Save: the scrap BUF to cp saved under the name at TextName + X.
Save:   txa
        clc
        adc #<TextName
        pha
        lda #>TextName
        adc #0
        pha
        ldx #0
        txa
@clear: sta header,x
        inx
        bne @clear
        ldx #HeadEnd - Head - 1
@head:  lda Head,x
        sta header + 2,x
        dex
        bpl @head
        ldx #62                 ; the icon: a frame
@icon:  ldy #$FF
        cpx #3
        bcc @i
        cpx #60
        bcs @i
        lda IconRow,x
        tay
@i:     tya
        sta header + 5,x
        dex
        bpl @icon
        ldx #TypeEnd - Type - 1
@type:  lda Type,x
        sta header + O_TYPE,x
        dex
        bpl @type
        lda cp
        sta header + O_END
        lda cp + 1
        sta header + O_END + 1
        pla
        sta header + 1
        sta r0H
        pla
        sta header
        sta r0L
        ldy #0                  ; the class: the name and its version
@class: lda (r0),y
        beq @version
        sta header + O_CLASS,y
        iny
        bne @class
@version:
        ldx #0
@v:     lda Version,x
        sta header + O_CLASS,y
        iny
        inx
        cpx #VersionEnd - Version
        bcc @v
        jsr DeleteFile          ; (the one before it; none: no matter)
        LoadW r9, header
        lda #0
        sta r10L
        jsr SaveFile
        txa
        rts

; CopyPic: the picture selPic: its width in cells, its height, the dots compacted as runs
; of single bytes, a line each, then the colours. 80 columns' dots are half as wide: every
; second one is left out.
CopyPic:
        lda selPic
        ldx selPic + 1
        jsr PicFind
        bcc :+
        jmp Failed
:       lda picAtL,x
        sta at
        lda picAtH,x
        sta at + 1
        lda picW,x
        sta bytes
        lda picR,x              ; its height
        asl
        sta high
        asl
        asl
        adc high
        cmp #PIC_HIGH + 1
        bcc :+
        lda #PIC_HIGH
:       sta high
        lda bytes
        bit wide
        bpl :+
        lsr
        bne :+
        lda #1
:       sta some                ; (the cells)
        jsr Put
        lda high
        jsr Put
        lda #0
        jsr Put
        lda high
        sta breaks              ; (the lines to come)
@line:  LoadW r0, textBuf
        lda at
        sta r1L
        lda at + 1
        sta r1H
        lda bytes
        ldx #PIC_BANK
        jsr ReuDo
        jsr FetchRAM
        lda at
        clc
        adc bytes
        sta at
        bcc :+
        inc at + 1
:       lda some
        ora #$80
        jsr Put
        lda #0
        sta skip                ; (the cell)
@cell:  ldx skip
        bit wide
        bmi @half
        lda textBuf,x
        jmp @put
@half:  txa
        asl
        tax
        lda textBuf,x
        jsr Half
        lda textBuf + 1,x
        jsr Half
        lda char
@put:   jsr Put
        inc skip
        lda skip
        cmp some
        bcc @cell
        dec breaks
        bne @line
        lda high                ; the colours: a byte a cell
        clc
        adc #7
        lsr
        lsr
        lsr
        tax
        lda #0
        sta many
        sta many + 1
@mul:   lda many
        clc
        adc some
        sta many
        bcc :+
        inc many + 1
:       dex
        bne @mul
@run:   ldx #127                ; (127 at most in one run)
        lda many + 1
        bne :+
        lda many
        beq @save
        cmp #127
        bcs :+
        tax
:       stx char
        txa
        jsr Put
        lda #COLOUR
        jsr Put
        lda many
        sec
        sbc char
        sta many
        bcs @run
        dec many + 1
        jmp @run
@save:  jsr SavePic
        beq :+
        jmp Failed
:       Text TPicture
        rts

; Half: every second dot of A into `char` from the right. Keeps X.
Half:   ldy #4
@bit:   asl
        rol char
        asl
        dey
        bne @bit
        rts

IconRow:
        .repeat 21
        .byte $80, 0, 1
        .endrepeat
TextName:       .byte "Text  Scrap", 0
PhotoName:      .byte "Photo Scrap", 0
Version:        .byte " V2.0", 0
VersionEnd:
Head:           .byte 3, 21, $BF
HeadEnd:
Type:           .byte $83, SYSTEM_TYPE, 0, <BUF, >BUF
TypeEnd:
TText:          .byte "The text is on the clipboard.", 0
TAddress:       .byte "The page's address is on the clipboard.", 0
TPicture:       .byte "The picture is on the clipboard.", 0
TCut:           .byte "On the clipboard: only the first 6 KB, the rest did not fit.", 0
TNone:          .byte "No text is selected.", 0
TNo:            .byte "The clipboard could not take it.", 0

; Its variables, in memory only while it runs.
at:             .res 2, 0          ; the page's next byte
style:          .res 1, 0          ; LS_* there
shown:          .res 1, 0          ; the style the scrap has now
breaks:         .res 1, 0          ; line ends to come before the next letter
bullet:         .res 1, 0          ; and a "- "
inList:         .res 1, 0
leave:          .res 1, 0          ; a paragraph that ends the list
skip:           .res 1, 0          ; the code's second byte comes
some:           .res 1, 0          ; letters are there
full:           .res 1, 0
char:           .res 1, 0
high:           .res 1, 0
bytes:          .res 1, 0
many:           .res 2, 0
