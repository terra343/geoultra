; Files of the home folder read at the cold start (autoexec.s, inputset.s): included in a
; module's scope. The includer defines Names (texts by their offset), handle and error (kept
; outside the module: the file engine's calls fetch it anew). Taken out of autoexec.s.

; Home: the home folder's path at page A; r0 = there, Y at its end. C set:
; none.
Home:   sta r1H
        pha
        ldy #0
        sty r1L
        tya
        sta (r1),y
        lda #FE_HOME
        jsr FileEngine
        pla
        sta r0H
        lda #0
        sta r0L
        cpx #1                  ; (C set: an error)
        bcs @end
        ldy #$FF
@e:     iny
        lda (r0),y
        bne @e
        clc
@end:   rts

; Add: Names + X and its zero to r0 + Y; Y at the zero.
Add:    lda Names,x
        sta (r0),y
        beq @end
        inx
        iny
        bne Add
@end:   rts

; Match: C clear when the line at r0 starts with Names + X (any case), Y
; after it.
Match:  ldy #0
@c:     lda Names,x
        beq @yes
        lda (r0),y
        cmp #'A'
        bcc :+
        cmp #'Z' + 1
        bcs :+
        ora #$20
:       cmp Names,x
        bne @no
        inx
        iny
        bne @c
@yes:   clc
        rts
@no:    sec
        rts

; ReadFile: the file named at page A read over its name, at most X pages
; less a byte, zero-ended. C set: not read.
ReadFile:
        sta r0H
        pha
        txa
        pha
        lda #0
        sta r0L
        lda #FO_READ
        sta r2L
        lda #FE_OPEN
        jsr FileEngine
        sta handle
        pla
        tay
        dey                     ; (r2 = X pages less a byte)
        sty r2H
        pla
        cpx #1
        bcs @end
        sta r1H
        pha
        lda #$FF
        sta r2L
        lda #0
        sta r1L
        ldy handle
        lda #FE_READ
        jsr FileEngine
        stx error
        pla                     ; the end: zero
        clc
        adc r2H
        sta r0H
        lda #0
        sta r0L
        ldy r2L
        sta (r0),y
        ldy handle
        lda #FE_CLOSE
        jsr FileEngine
        lda error
        cmp #1
@end:   rts
