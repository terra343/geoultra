; File engine: helpers for the Ultimate-to-Ultimate modules 83 to 85
; (engineuu.s), assembled into each (feult.inc and fecd.inc first). The
; source's path is kept in diskBlkBuf (cSrcFT: the "/" before its last
; part), the target's in fePath (fePos: the "/" before its last part).
; (Volume: module 83's own.) Module 85, which only copies through the
; temporary folder, sets FEUU_VIA first and gets PutChk, CdSrc and
; LastDot alone (its room). Own code.

.ifndef FEUU_VIA
; SaveSrc: fePath (the source, resolved) to diskBlkBuf; cSrcFT = fePos.
SaveSrc:
        ldx #0
@ch:    lda fePath,x
        sta diskBlkBuf,x
        beq @end
        inx
        bne @ch
@end:   lda fePos
        sta cSrcFT
        rts

; IntoFolder: when the target names an existing folder, the source's
; last part added to it (fePos at the new "/", feName set: the path has
; a last part now, also when the folder was a top such as /usb0, whose
; feName was 0; without it UCd went into the whole path: "Not found"
; for every copy into a device's root, the user's drop, 2026-12-04).
; C set: too long.
IntoFolder:
        jsr UCdAll              ; (a folder: entered)
        txa
        bne @end                ; (not a folder: the target named; C clear)
        jsr EndOf
        sty fePos
        inc feName              ; (0 or 1 before: nonzero after)
        lda #'/'
        sta fePath,y
        ldx cSrcFT
@add:   inx
        iny
        beq @long
        lda diskBlkBuf,x
        sta fePath,y
        bne @add
@end:   clc
        rts
@long:  sec
        rts

; Same: Z set when the target's path is the source's.
Same:   ldx #$FF
@ch:    inx
        lda fePath,x
        cmp diskBlkBuf,x
        bne @end
        cmp #0
        bne @ch
@end:   rts
.endif

; PutChk: A to uCmd (UPut) when there is room; C set when not. Keeps A,
; X.
PutChk: ldy uLen
        cpy #U_CMD_MAX
        bcs @end
        sta uCmd,y
        inc uLen
        clc
@end:   rts

.ifndef FEUU_VIA
; EndOf: Y = fePath's length.
EndOf:  ldy #$FF
@ch:    iny
        lda fePath,y
        bne @ch
        rts
.endif

; CdSrc: into the source's folder (diskBlkBuf's first cSrcFT
; characters). X = 0 or the error.
CdSrc:  lda #U_CD
        jsr UBegin
        ldx #$FF
@ch:    inx
        cpx cSrcFT
        beq @send
        lda diskBlkBuf,x
        jsr PutChk
        bcc @ch
        ldx #FE_BAD_PATH
        rts
@send:  jsr UNoData
        jmp UExec

; LastDot: r4L = the position in diskBlkBuf of the source name's last
; "." (its last part, after cSrcFT), 0 when it has none. Destroys A, X.
LastDot:
        ldx cSrcFT
        lda #0
        sta r4L
@ch:    inx
        lda diskBlkBuf,x
        beq @end
        cmp #'.'
        bne @ch
        stx r4L
        beq @ch                 ; (always: Z from the cmp)
@end:   rts
