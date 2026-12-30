; GUlliver: a page laid out in lines (docs/design/GULLIVER.md "Laid out"): the
; stream read.s makes (doc.inc) comes a byte at a time, from the network or, for
; another width or font, from the REU again: LayStart, LayByte for each, DOC_END
; the last. Every line goes out through LineOut (`line`, LINE_LEN bytes) as soon
; as it is full, so a page shows while it comes. A line keeps where it begins and
; the style there: it can be drawn without those before it. Lines are all of one
; height; an empty one stands between paragraphs. Knows no screen: the caller
; sets layWidth (100 at least) and layStep (a list's indent), CharWidth gives the
; letters' widths. tests/gulliver/weblay.py is the same in Python, and
; tests/gulliver/lay.py compares the two. Own code.

        .include "doc.inc"

        .import CharWidth               ; A = a letter, X = its LS_*: A = its width; may destroy X, Y
        .import LineOut                 ; `line` is ready; may destroy A, X, Y
        .import PicRows                 ; A = the rows of the picture link layLink loads, 0: none; may destroy X, Y
        .export LayStart, LayByte, line, layWidth, layStep, layLink

COUNT_MAX       = 250           ; a line's bytes: LN_COUNT is one byte

        .segment "BSS"

layWidth:       .res 2          ; (set before LayStart)
layStep:        .res 1

line:           .res LINE_LEN
pos:            .res 3          ; where the next byte is
style:          .res 1          ; there
link:           .res 2
sPos:           .res 3          ; the line's start: position, style, links
sStyle:         .res 1
sLink:          .res 2
bPos:           .res 3          ; after its last space, where it can be broken
bStyle:         .res 1
bLink:          .res 2
hasBreak:       .res 1
lineW:          .res 2          ; the line's width so far
wordW:          .res 2          ; its last word's
charW:          .res 1
char:           .res 1
indent:         .res 1
item:           .res 1          ; LS_ITEM: a bullet is to come
has:            .res 1          ; there is something on the line
gap:            .res 1          ; an empty line before what comes next
out:            .res 1          ; that is no longer in the list
any:            .res 1          ; a line was made
arg:            .res 1          ; the code whose byte comes next
drew:           .res 1          ; a picture was just made: no space begins the line after it
rows:           .res 1          ; its rows to come
CLEARED         = * - pos
layLink         = link

STATE           = 6             ; pos, style, link: copied together
        .assert sPos = pos + STATE && bPos = sPos + STATE, error, "lay.s: Restart, Mark, Wrap copy them"

        .segment "RODATA"

StyleBit:       .byte LS_BOLD, LS_ITALIC        ; (from DOC_BOLD: each and its end)
        .assert DOC_ITALIC = DOC_BOLD + 2 && DOC_BOLDEND = DOC_BOLD + 1, error, "lay.s: StyleBit"

        .segment "CODE"

; LayStart: a new page. Destroys A, X.
LayStart:
        ldx #CLEARED - 1
        lda #0
@clear: sta pos,x
        dex
        bpl @clear
        rts                     ; (the line's start is 0, style 0, too)
        .assert CLEARED < 129, error, "lay.s: LayStart"

; LayByte: A = the page's next byte. Destroys A, X, Y.
LayByte:
        ldx arg
        bne Arg
        cmp #$20
        bcc Code
        jsr Char
        jmp Long

; Arg: the byte after a DOC_HEAD (its level: all look the same) or DOC_ITEM.
Arg:    cpx #DOC_ITEM
        bne @r
        cmp #8                  ; (depth 1-7; 0, an item without a list, as 1)
        bcc :+
        lda #7
:       tax
        bne :+
        inx
:        lda #0
@in:    clc
        adc layStep
        dex
        bne @in
        sta indent
        lda #LS_ITEM
        sta item
        lda #0
        sta out
@r:     lda #0
        sta arg
        jsr Next
        jmp Restart

; Code: A = a DOC_* code.
Code:   cmp #DOC_END
        beq @end
        cmp #DOC_BREAK
        beq @break
        cmp #DOC_LINK
        beq @link
        cmp #DOC_LINKEND
        beq @linkend
        cmp #DOC_BOLD
        bcc @block              ; DOC_PARA, DOC_HEAD, DOC_HEADEND
        cmp #DOC_ITALICEND + 1
        bcc @style
        cmp #DOC_PREEND + 1
        bcs @next               ; (none we know)
@block: jmp Block
@end:   lda has
        beq :+
        jmp EndLine
:       rts
@break: jsr Finish
        bcs @new
        lda any                 ; an empty one: none at the top, after a gap,
        beq @new                ; or beside a bullet
        lda gap
        ora item
        bne @new
        lda style
        and #LS_PRE
        beq :+
        jsr Blank
        jmp @new
:       inc gap
@new:   jmp NewLine
@link:  inc link
        bne :+
        inc link + 1
:       lda style
        ora #LS_LINK
        bne @set
@linkend:
        lda style
        and #<~LS_LINK
        sta style
        jsr Next
        jsr PicRows
        cmp #0
        beq :+
        jmp Picture
:       jmp Long
@set:   sta style
@next:  jsr Next
        jmp Long
@style: sec
        sbc #DOC_BOLD
        lsr
        tax
        lda StyleBit,x
        bcc @on
        eor #$FF
        and style
        bcs @set
@on:    ora style
        bcc @set
; Block: A = a code that begins a new line (DOC_BREAK is above).
Block:  pha
        jsr Finish
        pla
        cmp #DOC_RULE
        beq @rule
        cmp #DOC_ITEM
        beq @item
        ldx item                ; (<li><p>: beside its bullet)
        bne :+
        ldx #1
        stx gap
        stx out
:       ldx style
        cmp #DOC_HEAD
        beq @head
        cmp #DOC_HEADEND
        beq @headend
        cmp #DOC_PRE
        beq @pre
        cmp #DOC_PREEND
        bne NewLine
        txa
        and #<~LS_PRE
        bcs @set
@head:  sta arg                 ; (its level comes)
        txa
        ora #LS_HEAD
        bne @set
@headend:
        txa
        and #<~LS_HEAD
        bcs @set
@pre:   txa
        ora #LS_PRE
@set:   sta style
        jmp NewLine
@rule:  lda #0
        sta gap
        sta indent
        sta item
        lda #LS_RULE
        jsr Empty
        jmp NewLine
@item:  sta arg
        lda indent              ; (a list in a list, or the next item: no gap)
        beq :+
        lda #0
        sta gap
:       jmp Next                ; (its depth comes)

; NewLine: this byte is the last before a new line.
NewLine:
        jsr Next
        jmp Restart

; Next: pos one on. Keeps A, X, Y.
Next:   inc pos
        bne :+
        inc pos + 1
        bne :+
        inc pos + 2
:       rts

; Restart: the line begins at pos, empty.
Restart:
        ldx #STATE - 1
@copy:  lda pos,x
        sta sPos,x
        dex
        bpl @copy
        lda #0
        sta lineW
        sta lineW + 1
        sta wordW
        sta wordW + 1
        sta hasBreak
        sta has
        rts

; Finish: the line ended at pos, when there is something on it (C set).
Finish: lda has
        cmp #1
        bcc :+
        jsr EndLine
        sec
:       rts

; Char: A = a letter or a space.
Char:   sta char
        lda drew
        beq :+
        lda #0
        sta drew
        lda char
        cmp #' '
        bne :+
        jmp NewLine
:       lda has
        bne @on
        inc has
        lda out
        beq :+
        lda #0
        sta out
        sta indent
:       lda gap
        beq @on
        lda #0
        sta gap
        lda any
        beq @on
        jsr Blank
@on:    lda char
        ldx style
        jsr CharWidth
        sta charW
        clc
        adc lineW
        sta lineW
        bcc :+
        inc lineW + 1
:       lda char
        cmp #' '
        bne @word
        jsr Next                ; a space: here it can be broken; it may stand
        ldx #STATE - 1          ; past the edge itself
@mark:  lda pos,x
        sta bPos,x
        dex
        bpl @mark
        lda #1
        sta hasBreak
        lda #0
        sta wordW
        sta wordW + 1
        rts
@word:  lda charW
        clc
        adc wordW
        sta wordW
        bcc @fits
        inc wordW + 1
@fits:  lda layWidth            ; indent + lineW <= layWidth?
        sec
        sbc indent
        tax
        lda layWidth + 1
        sbc #0
        tay
        cpx lineW
        sbc lineW + 1
        bcs @r
        lda hasBreak
        beq @cut
        jsr Wrap
        jmp @fits               ; (the word alone may be too long)
@cut:   jsr EndLine             ; before this letter
        jsr Restart
        inc has
        lda charW
        sta lineW
        sta wordW
@r:     jmp Next

; Wrap: the line ends after its last space, what follows begins the next.
Wrap:   ldx #2
@swap:  lda pos,x               ; (EndLine ends it at pos)
        pha
        lda bPos,x
        sta pos,x
        dex
        bpl @swap
        jsr EndLine
        ldx #0
@back:  pla
        sta pos,x
        inx
        cpx #3
        bcc @back
        ldx #STATE - 1
@copy:  lda bPos,x
        sta sPos,x
        dex
        bpl @copy
        lda #0
        sta hasBreak
        lda wordW
        sta lineW
        lda wordW + 1
        sta lineW + 1
        ora lineW
        beq :+
        lda #1
:       sta has
        rts

; Long: a line of COUNT_MAX bytes is ended, however short (LN_COUNT).
Long:   lda pos
        sec
        sbc sPos
        cmp #COUNT_MAX
        bcc @r
        lda has
        beq @new                ; (only codes)
        lda hasBreak
        bne Wrap
        jsr EndLine
@new:   jmp Restart
@r:     rts

; Picture: a picture of A rows, from here.
Picture:
        sta rows
        jsr Finish
        jsr Restart
        lda indent
        pha
        lda #0                  ; (LN_X: the row)
        sta indent
@row:   lda #LS_PICTURE
        jsr Empty
        inc indent
        dec rows
        bne @row
        pla
        sta indent
        inc drew
        rts

; Blank: an empty line. Empty: A = LS_BLANK or LS_RULE.
Blank:  lda #LS_BLANK
Empty:  sta line + LN_STYLE
        lda #0
        sta line + LN_COUNT
        beq Out

; EndLine: the line from sPos to pos out.
EndLine:
        lda pos
        sec
        sbc sPos
        sta line + LN_COUNT
        lda sStyle
        ora item
        sta line + LN_STYLE
        lda #0
        sta item
Out:    ldx #2
@pos:   lda sPos,x
        sta line + LN_POS,x
        dex
        bpl @pos
        lda sLink
        sta line + LN_LINK
        lda sLink + 1
        sta line + LN_LINK + 1
        lda indent
        sta line + LN_X
        lda #1
        sta any
        jmp LineOut
