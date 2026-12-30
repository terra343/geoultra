; GUlliver: HTML read (docs/design/GULLIVER.md "The page as read"). The page
; comes a byte at a time, as the network brings it: RdStart, RdByte for each,
; RdEnd. What is shown goes out through DocOut as text and codes (doc.inc), the
; links' addresses through LinkOut, each with a 0 at its end; the page's title is
; in title. Nothing of the page is kept but the tag or word being read, so its
; length does not matter. No tag, however wrong, is an error: unknown ones are
; left out. tests/gulliver/webread.py is the same in Python, and
; tests/gulliver/read.py compares the two. Own code.

        .include "doc.inc"

        .import DocOut, LinkOut         ; (a byte in A; may destroy A, X, Y, not ptr)
        .export RdStart, RdByte, RdEnd, title
        .export RdLetter = Char         ; (A = a letter as the page has it)

NAME_MAX        = 10            ; of a tag's name, an attribute's, "&...;"

.enum                                   ; state: what the next byte belongs to
        S_TEXT
        S_OPEN                          ; after "<"
        S_NAME                          ; a tag's name
        S_ATTR                          ; between its attributes
        S_ANAME                         ; an attribute's name
        S_GAP                           ; after it: "=" may come
        S_VALUE0                        ; after "="
        S_VALUE
        S_BANG                          ; after "<!"
        S_COMMENT
        S_DECL                          ; up to ">", left out
        S_RAW                           ; a script or a style, up to its end
        S_ENT                           ; "&..."
        S_UTF                           ; more bytes of a letter
.endenum
        S_COUNT = S_UTF + 1

.enum                                   ; what a tag does (TagIds)
        T_NONE
        T_BLOCK                         ; a paragraph before and after
        T_BREAK
        T_RULE
        T_HEAD                          ; h1 ("1".."6" by its name)
        T_LIST
        T_ITEM
        T_BOLD
        T_ITALIC
        T_CELL
        T_CELLHEAD
        T_PRE
        T_LINK
        T_IMAGE
        T_TITLE
        T_RAW
.endenum

.enum                                   ; the attributes that count
        A_NONE
        A_HREF
        A_ALT
.endenum

        .segment "ZEROPAGE" : zeropage

ptr:    .res 2

        .segment "BSS"

state:          .res 1
byte:           .res 1          ; the one read
closing:        .res 1          ; a tag "</..."
nameLen:        .res 1
name:           .res NAME_MAX + 1
tag:            .res 1          ; T_* of the tag being read
level:          .res 1          ; a heading's; the low half of the name's second letter
attr:           .res 1          ; A_* of the attribute being read
quote:          .res 1          ; what ends its value, 0: a space or ">"
valLen:         .res 1
valBad:         .res 1          ; it was too long
hasVal:         .res 1          ; one that counts was there
dashes:         .res 1
rawAt:          .res 1          ; letters of the end tag found
rawEnd:         .res 1          ; which end tag: an offset in RawEnds
code:           .res 2          ; a letter's number
utfLeft:        .res 1
space:          .res 1          ; a space is to come before the next letter
start:          .res 1          ; nothing yet on this line
pre:            .res 1
inTitle:        .res 1
inLink:         .res 1
depth:          .res 1          ; lists in each other
last:           .res 1          ; the last code sent, $20 for text
titleLen:       .res 1
title:          .res TITLE_MAX + 1
CLEARED = * - state             ; (by RdStart)
val:            .res URL_MAX + 1        ; the attribute's value

        .segment "CODE"

RdStart:
        lda #0
        ldx #CLEARED
@clear: sta state - 1,x
        dex
        bne @clear
        .assert CLEARED < 256, error, "RdStart: X"
        inc start
        lda #DOC_PARA           ; (no paragraph before the first)
        sta last
        rts

; RdEnd: the page is over; what was being read still counts.
RdEnd:  lda state
        cmp #S_ENT
        bne :+
        jsr EntEnd
:       jsr LinkOff
        lda #DOC_END
        jmp DocOut

; RdByte: A = the page's next byte. Destroys A, X, Y, ptr.
RdByte: sta byte
Again:  ldx state
        lda StateHi,x
        pha
        lda StateLo,x
        pha
        lda byte
        rts

.define STATES Text-1, Open-1, Name-1, Attr-1, AName-1, Gap-1, Value0-1, Value-1, Bang-1, Comment-1, Decl-1, Raw-1, Ent-1, Utf-1
StateLo:        .lobytes STATES
StateHi:        .hibytes STATES
        .assert * - StateHi = S_COUNT, error, "StateHi: one of each"

SetText:
        lda #S_TEXT
Set:    sta state
        rts

; --- text -------------------------------------------------------------------

Text:   cmp #'<'
        beq @open
        cmp #'&'
        beq @ent
        cmp #$80
        bcs UtfStart
        jmp Char
@open:  lda #0
        sta nameLen
        sta closing
        lda #S_OPEN
        bne Set
@ent:   lda #0
        sta nameLen
        lda #S_ENT
        bne Set

; A letter of more bytes: $C0-$DF one more, $E0-$EF two, $F0-$F7 three.
UtfStart:
        ldx #0
        stx code + 1
        cmp #$C0
        bcc @bad
        cmp #$E0
        bcc @two
        cmp #$F0
        bcc @three
        cmp #$F8
        bcs @bad
        ldx #3
        and #$07
        bpl @set
@two:   ldx #1
        and #$1F
        bpl @set
@three: ldx #2
        and #$0F
@set:   sta code
        stx utfLeft
        lda #S_UTF
        bne Set
@bad:   lda #'?'
        jmp Char

Utf:    and #$C0
        cmp #$80
        beq @more
        jsr SetText             ; (cut short: "?", and the byte again)
        lda #'?'
        jsr Char
        jmp Again
@more:  ldx #6                  ; code * 64 + the byte's six bits
@shift: asl code
        rol code + 1
        dex
        bne @shift
        lda byte
        and #$3F
        ora code
        sta code
        dec utfLeft
        bne @r
        jsr SetText
        jmp Code
@r:     rts

; Code: the letter with the number code, as the fonts have it.
Code:   lda code + 1
        bne @far
        lda code
        cmp #$80
        bcs :+
        jmp Char
:       cmp #$A0
        bcc @none
        sbc #$A0                ; Latin-1: a word each
        tax
        lda LatinLo,x
        ldy LatinHi,x
        bne Word                ; (always)
@far:   ldx #FarCount - 1
@find:  lda FarLo,x
        cmp code
        bne :+
        lda FarHi,x
        cmp code + 1
        beq @found
:       dex
        bpl @find
@none:  lda #'?'
        jmp Char
@found: lda FarText,x
        clc
        adc #<Words
        ldy #>Words
        bcc Word
        iny
; Word: the text at A/Y, a 0 at its end, as if the page had it.
Word:   sta ptr
        sty ptr + 1
        ldy #0
@ch:    lda (ptr),y
        beq @end
        sty nameLen             ; (free here)
        jsr Char
        ldy nameLen
        iny
        bne @ch
@end:   rts

; Char: a letter of the text (below $80). Spaces in a row are one, none at a
; line's start; in <pre> all count.
Char:   bit inTitle
        bmi TitleChar
        cmp #' ' + 1
        bcc @space
        cmp #$7F
        beq @r
        pha
        jsr SpaceOut
        lda #0
        sta start
        pla
        jmp Emit
@space: bit pre
        bmi @pre
        ldx start
        bne @r
        inc space
        bne @r
        dec space
@r:     rts
@pre:   cmp #13
        beq @r
        cmp #10
        beq @line
        cmp #9
        beq @tab
        lda #' '
        jmp Emit
@line:  lda #DOC_BREAK
        jmp Send
@tab:   lda #4
        sta nameLen             ; (free here)
@t:     lda #' '
        jsr Emit
        dec nameLen
        bne @t
        rts

; Emit: the letter A; last = text.
Emit:   ldx #' '
        stx last
        jmp DocOut

; SpaceOut: the space that is to come.
SpaceOut:
        lda space
        beq @r
        lda #0
        sta space
        lda #' '
        jmp Emit
@r:     rts

TitleChar:
        ldx titleLen
        cmp #' ' + 1
        bcs @ch
        lda #' '
        cpx #0
        beq @r
        cmp title - 1,x
        beq @r
@ch:    cpx #TITLE_MAX
        bcs @r
        sta title,x
        inc titleLen
@r:     rts

; Send: the code A; last = it.
Send:   sta last
        jmp DocOut

; Line: the code A, which begins a line.
Line:   ldx #0
        stx space
        inx
        stx start
        bne Send                ; (always)

; Para: a new paragraph; one after the other is one.
Para:   lda last
        cmp #DOC_PARA
        beq @r
        lda #DOC_PARA
        jmp Line
@r:     rts

; --- "&...;" ----------------------------------------------------------------

Ent:    cmp #';'
        beq EntEnd
        jsr Alnum
        bcs @in
        cmp #'#'
        beq @in
@out:   jsr EntEnd              ; (none follows: the byte is text again)
        jmp Again
@in:    ldx nameLen
        cpx #NAME_MAX
        bcs @out
        sta name,x
        inc nameLen
        rts

; EntEnd: the name read: its letter, or as it stands when it is none.
EntEnd: jsr SetText
        ldx nameLen
        lda #0
        sta name,x
        sta code
        sta code + 1
        lda name
        cmp #'#'
        beq @number
        lda #<Entities
        sta ptr
        lda #>Entities
        sta ptr + 1
@entry: ldy #0
        lda (ptr),y             ; (its length with the 0; 0: the table's end)
        beq @plain
@ch:    lda name,y
        iny
        cmp (ptr),y
        bne @next
        cmp #0
        bne @ch
        iny
        lda (ptr),y
        sta code
        iny
        lda (ptr),y
        sta code + 1
        jmp Code
@next:  ldy #0
        lda (ptr),y
        clc
        adc #3                  ; (the length's own byte and the number)
        adc ptr
        sta ptr
        bcc @entry
        inc ptr + 1
        bne @entry
@plain: lda #'&'
        jsr Char
        ldx #0
@p:     lda name,x
        beq @r
        stx nameLen
        jsr Char
        ldx nameLen
        inx
        bne @p
@r:     rts
@number:
        ldy #1
        lda name + 1
        ora #$20
        cmp #'x'
        beq @hex
@dec:   lda name,y
        beq @done
        sec
        sbc #'0'
        cmp #10
        bcs @bad
        pha
        jsr Times10
        pla
        jsr Add
        iny
        bne @dec
@hex:   iny
@h:     lda name,y
        beq @done
        jsr Digit
        bcs @bad
        pha
        ldx #4
@s:     asl code
        rol code + 1
        dex
        bne @s
        pla
        jsr Add
        iny
        bne @h
@bad:   lda #0
        sta code
        sta code + 1
@done:  lda code                ; (none, or 0)
        ora code + 1
        bne :+
        lda #'?'
        jmp Char
:       jmp Code

Add:    clc
        adc code
        sta code
        bcc @r
        inc code + 1
@r:     rts

Times10:
        lda code + 1
        pha
        lda code
        asl code
        rol code + 1
        asl code
        rol code + 1
        clc
        adc code
        sta code
        pla
        adc code + 1
        sta code + 1
        asl code
        rol code + 1
        rts

; Digit: the hex digit A as a number; C set when it is none.
Digit:  cmp #'0'
        bcc @no
        cmp #'9' + 1
        bcc @num
        ora #$20
        cmp #'a'
        bcc @no
        cmp #'f' + 1
        bcs @no
        sbc #'a' - 10 - 1       ; (C is clear)
        clc
        rts
@num:   and #$0F
        clc
        rts
@no:    sec
        rts

; Alnum: C set when A is a letter or a digit; A stays.
Alnum:  cmp #'0'
        bcc @no
        cmp #'9' + 1
        bcc @yes
        cmp #'A'
        bcc @no
        cmp #'Z' + 1
        bcc @yes
        cmp #'a'
        bcc @no
        cmp #'z' + 1
        bcs @no
@yes:   sec
        rts
@no:    clc
        rts

; --- tags -------------------------------------------------------------------

Open:   cmp #'/'
        beq @close
        cmp #'!'
        beq @bang
        cmp #'?'
        beq @decl
        jsr Alnum
        bcc @text
        cmp #'9' + 1
        bcs Name1
@text:  lda closing
        bne @decl               ; ("</ >": nothing)
        jsr SetText             ; (a "<" by itself)
        lda #'<'
        jsr Char
        jmp Again
@close: lda #$80
        sta closing
        rts
@bang:  lda #0
        sta dashes
        lda #S_BANG
        jmp Set
@decl:  lda #S_DECL
        jmp Set

Name1:  ldx #S_NAME
        stx state
Name:   jsr Alnum
        bcc @end
        ldx nameLen
        cpx #NAME_MAX
        bcs @r                  ; (longer than any that is known: kept at MAX)
        ora #$20
        sta name,x
        inc nameLen
@r:     rts
@end:   jsr NameEnd
        lda #S_ATTR
        sta state
        jmp Again

; NameEnd: tag = what the tag named does; no attribute yet.
NameEnd:
        ldx nameLen
        lda #0
        sta name,x
        sta tag
        sta valLen
        sta valBad
        sta hasVal
        ldx #0                  ; x: in TagNames
@entry: lda TagNames,x
        beq @r
        ldy #0
@ch:    lda name,y
        cmp TagNames,x
        bne @next
        inx
        iny
        cmp #0
        bne @ch
        lda TagNames,x
        sta tag
        lda name + 1
        and #$0F
        sta level
@r:     rts
@next:  lda TagNames,x          ; past its 0 and its T_*
        beq :+
        inx
        bne @next
:       inx
        inx
        bne @entry
        .assert TagNamesEnd - TagNames <= 256, error, "NameEnd: X"

Attr:   cmp #'>'
        bne :+
        jmp TagDone
:       cmp #' ' + 1
        bcc @r
        cmp #'/'
        bne @name
@r:     rts
@name:
        lda #0
        sta nameLen
        lda #S_ANAME
        sta state
        lda byte
AName:  cmp #'='
        beq @value
        cmp #'>'
        beq @end
        cmp #' ' + 1
        bcc @gap
        ldx nameLen
        cpx #NAME_MAX
        bcs @r
        ora #$20
        sta name,x
        inc nameLen
@r:     rts
@value: jsr AttrName
        lda #S_VALUE0
        jmp Set
@gap:   jsr AttrName
        lda #S_GAP
        jmp Set
@end:                           ; (fall through)
TagDone:
        jsr SetText
        jmp Tag

Gap:    cmp #' ' + 1
        bcc @r
        cmp #'='
        beq @value
        lda #S_ATTR             ; (it had no value: the next one)
        sta state
        jmp Again
@value: lda #S_VALUE0
        jmp Set
@r:     rts

; AttrName: attr = the attribute named, when this tag wants it.
AttrName:
        ldx nameLen
        lda #0
        sta name,x
        sta attr
        sta quote
        lda tag
        ldx #A_HREF
        ldy #0
        cmp #T_LINK
        beq @is
        ldx #A_ALT
        ldy #AltName - HrefName
        cmp #T_IMAGE
        bne @r
@is:    stx attr
        ldx #0
@ch:    lda name,x
        cmp HrefName,y
        bne @no
        iny
        inx
        cmp #0
        bne @ch
        lda hasVal              ; (given twice: the first counts)
        bne @no
        sta valLen
        inc hasVal
        rts
@no:    lda #0
        sta attr
@r:     rts

Value0: cmp #' ' + 1
        bcc @r
        cmp #'>'
        beq TagDone
        ldx #S_VALUE
        stx state
        cmp #'"'
        beq @quote
        cmp #39                 ; "'"
        bne Value
@quote: sta quote
@r:     rts

Value:  ldx quote
        beq @bare
        cmp quote
        bne @in
@end:   lda #S_ATTR
        jmp Set
@bare:  cmp #'>'
        bne :+
        jmp TagDone
:
        cmp #' ' + 1
        bcc @end
@in:    ldx attr
        beq @r
        ldx valLen
        cpx #URL_MAX
        bcs @long
        cmp #10                 ; (a line's end in it is none)
        beq @r
        cmp #13
        beq @r
        sta val,x
        inc valLen
        cmp #';'
        bne @r
        ldy #4                  ; "&amp;" is "&"
@amp:   dex
        cpx #$FF
        beq @r
        dey
        lda val,x
        cmp Amp,y
        bne @r
        tya
        bne @amp
        inx
        stx valLen
@r:     rts
@long:  sta valBad
        rts

Amp:            .byte "&amp"
HrefName:       .byte "href", 0
AltName:        .byte "alt", 0

; --- "<!...", scripts and styles --------------------------------------------

Bang:   cmp #'-'
        bne @decl
        inc dashes
        lda dashes
        cmp #2
        bcc @r
        lda #S_COMMENT          ; (dashes 2: "<!-->" is over at once)
        jmp Set
@decl:  lda #S_DECL
        sta state
        jmp Again
@r:     rts

Comment:
        cmp #'-'
        beq @dash
        cmp #'>'
        bne @no
        lda dashes
        cmp #2
        bcc @no
        jmp SetText
@dash:  lda dashes
        cmp #2
        bcs @r
        inc dashes
@r:     rts
@no:    lda #0
        sta dashes
        rts

Decl:   cmp #'>'
        bne :+
        jmp SetText
:       rts

Raw:    cmp #'A'
        bcc :+
        cmp #'Z' + 1
        bcs :+
        ora #$20
:       ldx rawAt
        cmp RawEnds,x
        bne @no
        inx
        stx rawAt
        lda RawEnds,x
        bne @r
        lda #S_DECL             ; (its end tag, up to ">")
        jmp Set
@no:    ldx rawEnd
        stx rawAt
        cmp #'<'
        bne @r
        inc rawAt
@r:     rts

RawEnds:        .byte "</script", 0
StyleEnd:       .byte "</style", 0

; --- what a tag does --------------------------------------------------------

Tag:    ldx tag
        lda TagHi,x
        pha
        lda TagLo,x
        pha
        lda closing             ; (N set: an end tag)
        rts

.define TAGS Nothing-1, Para-1, DoBreak-1, DoRule-1, DoHead-1, DoList-1, DoItem-1, DoBold-1, DoItalic-1, DoCell-1, DoCellHead-1, DoPre-1, DoLink-1, DoImage-1, DoTitle-1, DoRaw-1
TagLo:  .lobytes TAGS
TagHi:  .hibytes TAGS
        .assert * - TagHi = T_RAW + 1, error, "TagHi: one of each"

DoBreak:
        lda #DOC_BREAK
        jmp Line

DoRule: lda #DOC_RULE
        jmp Line

DoHead: bmi @end
        lda #DOC_HEAD
        jsr Line
        lda level
        jmp DocOut
@end:   lda #DOC_HEADEND
        jmp Line

DoList: bmi @end
        lda depth
        cmp #7
        bcs @p
        inc depth
@p:     jmp Para
@end:   lda depth
        beq @p
        dec depth
        jmp Para

DoItem: bmi Nothing
        lda #DOC_ITEM
        jsr Line
        lda depth
        jmp DocOut

DoBold: ldx #DOC_BOLD
        bne Style
DoItalic:
        ldx #DOC_ITALIC
Style:  bit closing
        bpl @on
        inx                     ; (its end)
@on:    txa
        pha
        jsr SpaceOut
        pla
        jmp Send

DoCellHead:
        jsr DoBold
DoCell: lda #0                  ; a space between two cells
        ldx start
        bne :+
        lda #1
:       sta space
Nothing:
        rts

DoPre:  bmi @end
        lda #$80
        sta pre
        lda #DOC_PRE
        jmp Line
@end:   lda #0
        sta pre
        lda #DOC_PREEND
        jmp Line

DoTitle:
        eor #$80
        ldx titleLen            ; (the first alone; one in a picture's drawing is
        beq :+                  ; none of the page's)
        lda #0
:       sta inTitle
        rts

DoRaw:  bmi Nothing
        ldx #0
        lda level               ; "sTyle" or "sCript" (name has its last attribute)
        cmp #'t' & $0F
        bne :+
        ldx #StyleEnd - RawEnds
:       stx rawEnd
        stx rawAt
        lda #S_RAW
        jmp Set

; A link: its address goes out when the text begins. One to a place in the page
; itself, and one that is too long, is text.
DoLink: bmi LinkOff
        jsr LinkOff
        lda valBad
        ora inTitle
        bne @r
        ldx valLen
        beq @r
        lda val
        cmp #'#'
        beq @r
        lda #0
        sta val,x
        sta nameLen             ; (free here)
@url:   ldx nameLen
        lda val,x
        pha
        jsr LinkOut
        inc nameLen
        pla
        bne @url
        jsr SpaceOut
        lda #1
        sta inLink
        lda #DOC_LINK
        jmp Send
@r:     rts

LinkOff:
        lda inLink
        beq @r
        lda #0
        sta inLink
        lda #DOC_LINKEND
        jmp Send
@r:     rts

; A picture: its text in "[ ]".
DoImage:
        ldx valLen
        beq @r
        lda #0
        sta val,x
        sta nameLen             ; (free here)
        lda #'['
        jsr Char
@ch:    ldx nameLen
        lda val,x
        beq @end
        bpl :+
        lda #'?'                ; (letters of more bytes: later)
:       jsr Char
        inc nameLen
        bne @ch
@end:   lda #']'
        jmp Char
@r:     rts

        .segment "RODATA"

.macro TagName text, does
        .byte text, 0, does
.endmacro
TagNames:
        TagName "p", T_BLOCK
        TagName "a", T_LINK
        TagName "br", T_BREAK
        TagName "li", T_ITEM
        TagName "b", T_BOLD
        TagName "i", T_ITALIC
        TagName "td", T_CELL
        TagName "tr", T_BLOCK
        TagName "div", T_BLOCK
        TagName "img", T_IMAGE
        TagName "ul", T_LIST
        TagName "ol", T_LIST
        TagName "h1", T_HEAD
        TagName "h2", T_HEAD
        TagName "h3", T_HEAD
        TagName "h4", T_HEAD
        TagName "h5", T_HEAD
        TagName "h6", T_HEAD
        TagName "th", T_CELLHEAD
        TagName "em", T_ITALIC
        TagName "strong", T_BOLD
        TagName "cite", T_ITALIC
        TagName "hr", T_RULE
        TagName "pre", T_PRE
        TagName "script", T_RAW
        TagName "style", T_RAW
        TagName "title", T_TITLE
        TagName "dl", T_BLOCK
        TagName "dt", T_BLOCK
        TagName "dd", T_BLOCK
        TagName "table", T_BLOCK
        TagName "center", T_BLOCK
        TagName "form", T_BLOCK
        TagName "blockquote", T_BLOCK
        TagName "address", T_BLOCK
        .byte 0
TagNamesEnd:

.macro Entity text, number
        .byte .strlen(text) + 1, text, 0
        .word number
.endmacro
Entities:
        Entity "amp", '&'
        Entity "lt", '<'
        Entity "gt", '>'
        Entity "quot", '"'
        Entity "apos", 39
        Entity "nbsp", $A0
        Entity "copy", $A9
        Entity "reg", $AE
        Entity "laquo", $AB
        Entity "raquo", $BB
        Entity "middot", $B7
        Entity "deg", $B0
        Entity "pound", $A3
        Entity "euro", $20AC
        Entity "hellip", $2026
        Entity "mdash", $2014
        Entity "ndash", $2013
        Entity "lsquo", $2018
        Entity "rsquo", $2019
        Entity "ldquo", $201C
        Entity "rdquo", $201D
        Entity "bull", $2022
        Entity "auml", $E4
        Entity "ouml", $F6
        Entity "uuml", $FC
        Entity "Auml", $C4
        Entity "Ouml", $D6
        Entity "Uuml", $DC
        Entity "szlig", $DF
        Entity "eacute", $E9
        Entity "egrave", $E8
        Entity "agrave", $E0
        Entity "ccedil", $E7
        .byte 0

; Letters beyond Latin-1: their numbers and texts.
.define FARS $2013, $2014, $2010, $2011, $2212, $2018, $2019, $201A, $201C, $201D, $201E, $2026, $2022, $20AC, $2122, $2190, $2192, $2009, $202F, $200B, $FEFF
FarLo:          .lobytes FARS
FarHi:          .hibytes FARS
FarCount = FarHi - FarLo
FarText:        .byte WDash - Words, WDash - Words, WDash - Words, WDash - Words, WDash - Words
                .byte WTick - Words, WTick - Words, WTick - Words, WQuote - Words, WQuote - Words, WQuote - Words
                .byte WDots - Words, WStar - Words, WEur - Words, WTm - Words, WLeft - Words, WRight - Words
                .byte WSpace - Words, WSpace - Words, WNone - Words, WNone - Words
        .assert * - FarText = FarCount, error, "FarText: one of each"

LatinLo:        .lobytes WSpace, WBang, WCent, WPound, WCur, WYen, WBar, WPar, WNone, WCopy, WLowA, WAngL, WNot, WNone, WReg, WDash
                .lobytes WDeg, WPm, W2, W3, WTick, WMu, WPar, WDot, WNone, W1, WLowO, WAngR, WQ1, WQ2, WQ3, WAsk
                .lobytes WA, WA, WA, WA, WAe, WA, WAe, WC, WE, WE, WE, WE, WI, WI, WI, WI
                .lobytes WD, WN, WO, WO, WO, WO, WOe, WX, WO, WU, WU, WU, WUe, WY, WTh, WSs
                .lobytes Wa, Wa, Wa, Wa, Wae, Wa, Wae, Wc, We, We, We, We, Wi, Wi, Wi, Wi
                .lobytes Wd, Wn, Wo, Wo, Wo, Wo, Woe, WSlash, Wo, Wu, Wu, Wu, Wue, Wy, Wth, Wy
LatinHi:        .hibytes WSpace, WBang, WCent, WPound, WCur, WYen, WBar, WPar, WNone, WCopy, WLowA, WAngL, WNot, WNone, WReg, WDash
                .hibytes WDeg, WPm, W2, W3, WTick, WMu, WPar, WDot, WNone, W1, WLowO, WAngR, WQ1, WQ2, WQ3, WAsk
                .hibytes WA, WA, WA, WA, WAe, WA, WAe, WC, WE, WE, WE, WE, WI, WI, WI, WI
                .hibytes WD, WN, WO, WO, WO, WO, WOe, WX, WO, WU, WU, WU, WUe, WY, WTh, WSs
                .hibytes Wa, Wa, Wa, Wa, Wae, Wa, Wae, Wc, We, We, We, We, Wi, Wi, Wi, Wi
                .hibytes Wd, Wn, Wo, Wo, Wo, Wo, Woe, WSlash, Wo, Wu, Wu, Wu, Wue, Wy, Wth, Wy
        .assert * - LatinHi = 96, error, "LatinHi: 96"

Words:
WDash:  .byte "-", 0
WTick:  .byte "'", 0
WQuote: .byte '"', 0
WDots:  .byte "...", 0
WStar:  .byte "*", 0
WEur:   .byte "EUR", 0
WTm:    .byte "(TM)", 0
WLeft:  .byte "<-", 0
WRight: .byte "->", 0
WSpace: .byte " ", 0
WNone:  .byte 0
WBang:  .byte "!", 0
WAsk:   .byte "?", 0
WCent:  .byte "c", 0
WPound: .byte "GBP", 0
WCur:   .byte "*", 0
WYen:   .byte "JPY", 0
WBar:   .byte "|", 0
WPar:   .byte "#", 0
WCopy:  .byte "(C)", 0
WLowA:  .byte "a", 0
WLowO:  .byte "o", 0
WAngL:  .byte "<<", 0
WAngR:  .byte ">>", 0
WNot:   .byte "-", 0
WReg:   .byte "(R)", 0
WDeg:   .byte "o", 0
WPm:    .byte "+/-", 0
W1:     .byte "1", 0
W2:     .byte "2", 0
W3:     .byte "3", 0
WMu:    .byte "u", 0
WDot:   .byte ".", 0
WQ1:    .byte "1/4", 0
WQ2:    .byte "1/2", 0
WQ3:    .byte "3/4", 0
WA:     .byte "A", 0
WAe:    .byte "Ae", 0
WC:     .byte "C", 0
WE:     .byte "E", 0
WI:     .byte "I", 0
WD:     .byte "D", 0
WN:     .byte "N", 0
WO:     .byte "O", 0
WOe:    .byte "Oe", 0
WX:     .byte "x", 0
WU:     .byte "U", 0
WUe:    .byte "Ue", 0
WY:     .byte "Y", 0
WTh:    .byte "Th", 0
WSs:    .byte "ss", 0
Wa:     .byte "a", 0
Wae:    .byte "ae", 0
Wc:     .byte "c", 0
We:     .byte "e", 0
Wi:     .byte "i", 0
Wd:     .byte "d", 0
Wn:     .byte "n", 0
Wo:     .byte "o", 0
Woe:    .byte "oe", 0
WSlash: .byte "/", 0
Wu:     .byte "u", 0
Wue:    .byte "ue", 0
Wy:     .byte "y", 0
Wth:    .byte "th", 0
