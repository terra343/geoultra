; gush: aliases and the function keys (docs/design/GUSH.md, "Aliases";
; overlay 3, ovl.s; #82; geoShell has the idea, none of its code or texts is
; used). An alias is an entry of the table of variables (vars.s) whose name
; starts with ALIAS_MARK, which no typed name can hold: the table's room is
; shared, and set, $NAME and unset never meet one. A typed line's commands
; are looked up (flow.s RunPiped, through AliasExpand; not a script's, as in
; sh). An alias named F1 to F8 is that function key's line. Own code.

        .include "geos.inc"
        .include "gush.inc"

        .import argc, ArgR0, Fail, Gush, SayPhrase, PhWord, failed, Print
        .import ConPut, ConNewLine
        .import VarFind, VarSet, VarDel, VarNext, varName, vars, varsEnd
        .import IsNameChar, pipeSrc, srcAt, lineBuf, lineLen, linePos, InsCh
        .import aliasOn, Say
        .importzp varPtr
.if KEYLINE
        .import KeysChanged
.endif
        .export Ov_CmdAlias := CmdAlias
        .export Ov_CmdUnalias := CmdUnalias
        .export Ov_AliasExpand := AliasExpand
        .export Ov_FnKey := FnKey

ALIAS_MAX       = 15            ; a name's characters (vars.s NAME_MAX, less
                                ; the mark)

        .segment "ZEROPAGE"

ap:             .res 2          ; an alias's text

        .segment "OV3"                 ; (overlay 3, ovl.s)

; alias: every alias, as "alias NAME='text'" (a line that sets it again).
; alias NAME: that one. alias NAME=text: set. Several words: each.
CmdAlias:
.if KEYLINE
        jsr KeysChanged         ; (the line of function keys)
.endif
        lda argc
        cmp #2
        bcs @words
        jsr First
@list:  jsr More
        bcs @end
        ldy #0
        lda (varPtr),y
        cmp #ALIAS_MARK
        bne :+
        jsr ShowOne
:       jsr VarNext
        jmp @list
@end:   rts
@words: ldx #1
@each:  stx at
        jsr Name                ; varName; Y at its end
        bcs @bad
        lda (r0),y
        beq @show
        iny                     ; the text: after the "="
        tya
        clc
        adc r0L
        sta r0L
        bcc :+
        inc r0H
:       jsr VarSet
        bcs @full               ; (said: no room)
        lda #1
        sta aliasOn
        bne @next               ; (always)
@full:  inc failed
        bne @next
@show:  jsr VarFind
        bcs @none
        jsr ShowOne
        jmp @next
@none:  jsr NotThere
        jmp @next
@bad:   ldtext T_SH_ALIAS_NAME
        jsr About
@next:  ldx at
        inx
        cpx argc
        bcc @each
        rts

; unalias NAME...: those aliases off; unalias -a: all of them.
CmdUnalias:
.if KEYLINE
        jsr KeysChanged
.endif
        lda argc
        cmp #2
        bcs :+
        ldx #ERR_WORDS
        ldy #$FF
        jmp Fail
:       ldx #1
@each:  stx at
        jsr ArgR0
        ldy #0
        lda (r0),y
        cmp #'-'
        bne @name
        iny
        lda (r0),y
        cmp #'a'
        bne @name
        iny
        lda (r0),y
        beq @all
@name:  ldx at
        jsr Name
        bcs @none
        lda (r0),y              ; (a "=" in it: no name)
        bne @none
        jsr VarFind
        bcs @none
        jsr VarDel
        jmp @next
@none:  jsr NotThere
@next:  ldx at
        inx
        cpx argc
        bcc @each
        rts
@all:   jsr First               ; the first alias off, until there is none
@look:  jsr More
        bcs @next
        ldy #0
        lda (varPtr),y
        cmp #ALIAS_MARK
        beq @off
        jsr VarNext
        jmp @look
@off:   sta varName,y           ; (its name, with the mark)
        iny
        lda (varPtr),y
        bne @off
        sta varName,y
        jsr VarDel
        jmp @all

; Name: varName = ALIAS_MARK and word X's name, up to its "=" or end: Y
; there, r0 the word. C set: no name for an alias (empty, longer than
; ALIAS_MAX, or a character other than letters, digits, "_", "-" and ".").
; Destroys A, X.
Name:   jsr ArgR0
        lda #ALIAS_MARK
        sta varName
        ldy #0
@ch:    lda (r0),y
        beq @end
        cmp #'='
        beq @end
        cmp #'-'
        beq @ok
        cmp #'.'
        beq @ok
        jsr IsNameChar
        bcc @bad
@ok:    cpy #ALIAS_MAX
        bcs @bad
        sta varName + 1,y
        iny
        bne @ch                 ; (always)
@end:   lda #0
        sta varName + 1,y
        cpy #1                  ; (C clear for an empty one)
        bcc @bad
        clc
        rts
@bad:   sec
        rts

; NotThere: "gush: WORD: not found" about word at. About: the same with the
; text at A/Y (%1 the word). The line failed. Destroys A, X, Y, r0.
NotThere:
        ldtext T_SH_NOTFOUND
About:  sta text
        sty text + 1
        inc failed
        jsr Gush
        ldx at
        jsr PhWord
        lda text
        ldy text + 1
        jmp SayPhrase

; First: varPtr = the table's first entry. More: C set when varPtr is past
; the last. Destroy A.
First:  lda #<vars
        sta varPtr
        lda #>vars
        sta varPtr+1
        rts
More:   lda varPtr
        cmp varsEnd
        lda varPtr+1
        sbc varsEnd+1
        rts

; ShowOne: the alias at varPtr as "alias NAME='text'", a ' in the text as
; '\'' (sh's way, which gush reads back too). varPtr kept. Destroys A, X,
; Y, r0.
ShowOne:
        lda #<AliasWord
        ldy #>AliasWord
        jsr Print
        lda varPtr
        sta ap
        lda varPtr+1
        sta ap+1
        jsr Next                ; (past the mark)
@name:  jsr Next
        beq @text
        jsr ConPut
        jmp @name
@text:  lda #'='
        jsr ConPut
        lda #QUOTE
        jsr ConPut
@ch:    jsr Next
        beq @end
        cmp #QUOTE
        beq @quote
        jsr ConPut
        jmp @ch
@quote: lda #<Quoted
        ldy #>Quoted
        jsr Print
        jmp @ch
@end:   lda #QUOTE
        jsr ConPut
        jmp ConNewLine

; Next: A = the character at ap, Z set for a zero, ap on. Destroys Y.
Next:   ldy #0
        lda (ap),y
        inc ap
        bne :+
        inc ap+1
:       cmp #0
        rts

QUOTE           = $27
AliasWord:      .byte "alias ", 0
Quoted:         .byte QUOTE, "\", QUOTE, QUOTE, 0

; AliasExpand (flow.s RunPiped, about a stage of a typed line at srcAt of
; pipeSrc): its first word replaced by its text while it is an alias; one
; already used is not used again (ALIAS_BUSY), so ls='ls -l' works. The word
; ends at a space, "|", "<" or ">" (typed with a quote or \ it is no
; alias). lineBuf is scratch here: Segment fills it afterwards. C set: longer
; than a line then (said, failed). Destroys A, X, Y, r0-r2.
AliasExpand:
        ldy srcAt
@sp:    lda pipeSrc,y           ; past the spaces
        cmp #' '
        bne @word
        iny
        bne @sp
@word:  sty start
        lda #ALIAS_MARK
        sta varName
        ldx #0
@ch:    lda pipeSrc,y
        beq @look
        cmp #' '
        beq @look
        cmp #'|'
        beq @look
        cmp #'<'
        beq @look
        cmp #'>'
        beq @look
        cpx #ALIAS_MAX
        bcs @done               ; (longer than any alias)
        sta varName + 1,x
        inx
        iny
        bne @ch                 ; (always)
@look:  lda #0
        sta varName + 1,x
        cpx #0
        beq @done
        sty tail                ; (what follows the word)
        jsr VarFind             ; r1: its text
        bcs @done
        ldy #0
        lda #ALIAS_BUSY
        sta (varPtr),y
        ldx #$FF                ; the rest of the line to lineBuf
        ldy tail
        dey
@keep:  iny
        inx
        lda pipeSrc,y
        sta lineBuf,x
        bne @keep
        stx rest                ; its length
        ldx start               ; the text in the word's place
        ldy #0
@text:  lda (r1),y
        beq @fits
        cpx #LINE_MAX
        bcs @long
        sta pipeSrc,x
        inx
        iny
        bne @text               ; (always: at most 250)
@fits:  txa
        clc
        adc rest
        bcs @long
        cmp #LINE_MAX + 1
        bcs @long
        ldy #$FF                ; and the rest after it, with its zero
@back:  iny
        lda lineBuf,y
        sta pipeSrc,x
        inx
        cmp #0
        bne @back
        jmp AliasExpand
@done:  jsr Unbusy
        clc
        rts
@long:  jsr Unbusy
        inc failed
        jsr Gush
        ldtext T_SH_ALIAS_LONG
        jsr Say
        sec
        rts

; Unbusy: every ALIAS_BUSY entry an alias again. Destroys A, Y, varPtr.
Unbusy: jsr First
@entry: jsr More
        bcs @end
        ldy #0
        lda (varPtr),y
        cmp #ALIAS_BUSY
        bne :+
        lda #ALIAS_MARK
        sta (varPtr),y
:       jsr VarNext
        jmp @entry
@end:   rts

; FnKey (edit.s, a key the editor has no use for in keyData): the function
; keys F1-F8: the text of the alias of that name. C set: it is the line now,
; to be run; C clear: put in at the cursor (a text that ends with a space:
; to be typed on), or nothing (no function key, or no alias for it).
; Destroys A, X, Y, r1.
FnKey:  lda keyData
        ldx #FnKeysEnd - FnKeys - 1
@key:   cmp FnKeys,x
        beq @found
        dex
        bpl @key
@no:    clc
        rts
@found: txa
        clc
        adc #'1'
        sta varName + 2
        lda #'F'
        sta varName + 1
        lda #ALIAS_MARK
        sta varName
        lda #0
        sta varName + 3
        jsr VarFind
        bcs @no
        ldy #$FF                ; its last character
@end:   iny
        lda (r1),y
        bne @end
        tya
        beq @no                 ; (an empty text)
        dey
        lda (r1),y
        eor #' '
        sta run                 ; (0: not run)
        beq @put
        lda #0                  ; the line typed so far gives way
        sta lineLen
        sta linePos
@put:   ldy #0
@ch:    lda (r1),y
        beq @done
        sty at
        jsr InsCh
        bcs @done               ; (the line is full)
        ldy at
        iny
        bne @ch                 ; (always)
@done:  lda #0                  ; (C set for a text to run)
        cmp run
        beq @no
        sec
        rts
FnKeys:         .byte KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F6, KEY_F7, KEY_F8
FnKeysEnd:

; Variables (each set before it is read).
at:             .byte 0         ; the word, or FnKey's place in the text
text:           .word 0
start:          .byte 0         ; AliasExpand: the word's place, what follows
tail:           .byte 0         ; it, and that part's length
rest:           .byte 0
run:            .byte 0         ; FnKey: nonzero: run it
