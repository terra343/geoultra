; gush: cp -u and mv -u, a file only when it is newer than the one there
; (docs/design/GUSH.md, "Commands"; overlay 1, ovl.s; #84; geoShell has the
; idea, none of its code or texts is used). Own code.

        .include "geos.inc"
        .include "gush.inc"

        .import FileEngine, pwdBuf
        .export Newer

PATH_ROOM       = 256           ; pwdBuf's size
EXT_LEN         = 4             ; ".cvt"
S_KIND          = 0             ; srcInfo: the source's kind, its date
S_DATE          = 1

        .segment "ZEROPAGE"

np:             .res 2          ; a path given

        .segment "OV1"                 ; (overlay 1, ovl.s)

; Newer: C clear: the file at r0 is to be copied to r1 (a folder, or its new
; name): nothing is there, it is newer, or one of the two dates cannot be
; told; C set: the one there is as new. A copy between a GEOS drive and the
; Ultimate gets or loses an extension (".cvt" ...): looked for too. The path
; is made in pwdBuf (the status line's, made anew each time). Destroys A, X,
; Y, r0-r4.
Newer:  lda r1L                 ; the target's path first
        pha
        lda r1H
        pha
        lda r0L
        sta np
        lda r0H
        sta np+1
        jsr Stat
        ldx #5                  ; (the source's kind and date)
@src:   ldy Kept,x
        lda info,y
        sta srcInfo,x
        dex
        bpl @src
        pla
        sta r0H
        pla
        sta r0L
        bcs @copy               ; (no such source: the copy says so)
        lda srcInfo + S_KIND    ; (a folder: the copy's, too)
        cmp #K_GEOS
        bcc @copy
        cmp #K_UDIR
        beq @copy
        ldy #$FF
@dst:   iny
        lda (r0),y
        sta pwdBuf,y
        bne @dst
        sty len
        jsr There
        bcs @copy               ; (nothing there)
        lda info + FI_KIND
        cmp #K_UDIR
        beq @folder
        cmp #K_GEOS
        bcs @compare
@folder:
        jsr AddName             ; a folder: the source's name in it
        bcs @copy
        jsr There
        bcc @compare
        jsr OtherName
        bcs @copy
        jsr There
        bcs @copy
@compare:
        lda info + FI_DATE + 1  ; (no month: no date)
        beq @copy
        lda srcInfo + S_DATE + 1
        beq @copy
        lda info + FI_DATE      ; the years from 1980 on
        jsr Since80
        sta info + FI_DATE
        lda srcInfo + S_DATE
        jsr Since80
        sta srcInfo + S_DATE
        ldx #0
@part:  lda info + FI_DATE,x    ; year, month, day, hour, minute
        cmp srcInfo + S_DATE,x
        bcc @copy               ; (the source is newer)
        bne @skip
        inx
        cpx #5
        bne @part
@skip:  sec
        rts
@copy:  clc
        rts

; What is kept of the source's info block in srcInfo (S_KIND, S_DATE).
Kept:           .byte FI_KIND, FI_DATE, FI_DATE + 1, FI_DATE + 2, FI_DATE + 3, FI_DATE + 4

; Since80: A = a GEOS year (0-99) as the years since 1980. Keeps X, Y.
Since80:
        sec
        sbc #80
        bcs :+
        adc #100
:       rts

; There: Stat of pwdBuf's path. Stat: info = the path at r0's; C set: not
; there. Destroy A, X, Y, r0-r4.
There:  lda #<pwdBuf
        sta r0L
        lda #>pwdBuf
        sta r0H
Stat:   lda #<info
        sta r1L
        lda #>info
        sta r1H
        lda #0
        sta r2L
        sta r2H
        lda #FE_STAT
        jsr FileEngine
        cpx #1                  ; (C set for an error)
        rts

; AddName: "/" (when the folder's path does not end in one) and the last
; part of the path at np added to pwdBuf. C set: too long. Destroys A, X, Y.
AddName:
        ldy #0
        sty part                ; the part after the last "/"
@last:  lda (np),y
        beq @add
        iny
        cmp #'/'
        bne @last
        sty part
        beq @last               ; (always: Z is still cmp's)
@add:   ldx len
        beq @name
        lda pwdBuf - 1,x
        cmp #'/'
        beq @name
        lda #'/'
        sta pwdBuf,x
        inx
        beq @long
@name:  ldy part
@ch:    lda (np),y
        sta pwdBuf,x
        beq @end
        iny
        inx
        bne @ch
@long:  sec
        rts
@end:   stx len
        clc
        rts

; OtherName: pwdBuf's file as a copy between a GEOS drive and the Ultimate
; names it: from the Ultimate without its extension,
; else with ".cvt" for a GEOS file (a plain file's ".seq" and so on is
; not looked for: it has no date). C set: no other name. Destroys A, X, Y.
OtherName:
        ldx len
        lda srcInfo + S_KIND
        cmp #K_UFILE
        beq @cut
        cmp #K_GEOS
        bne @no
        cpx #PATH_ROOM - EXT_LEN - 1
        bcs @no
        ldy #0
@ext:   lda Cvt,y
        sta pwdBuf,x
        beq @yes
        inx
        iny
        bne @ext                ; (always)
@cut:   cpx #EXT_LEN + 1
        bcc @no
        lda pwdBuf - EXT_LEN,x
        cmp #'.'
        bne @no
        lda #0
        sta pwdBuf - EXT_LEN,x
@yes:   clc
        rts
@no:    sec
        rts

Cvt:            .byte ".cvt", 0

len:            .byte 0         ; pwdBuf's path
part:           .byte 0         ; the source's last part in it
srcInfo:        .res 6          ; the source: its kind, its date
info:           .res 16
