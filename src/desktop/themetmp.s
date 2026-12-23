; GeoUltra Desktop: theme files whose last save was cut short (overlay 7,
; which had the room; issue #94). A theme is saved (Settings, inifile.inc
; IniSave) as THEMES/<name>.tmp, which then takes <name>.ini's place: the
; old file deleted, the new one renamed. With the power gone just between
; the two only the .tmp is left, whole, and the theme was missing from the
; list. Own code.

        .include "geos.inc"
        .include "desktop.inc"

        .import FileEngine
        .export Ov_ThemeTmp

HOME_LEN        = 32            ; (FE_HOME)
LONG_LEN        = 64            ; FE_READDIR's names
TRIES_MAX       = 32            ; .tmp files looked at, at most

        .segment "OV7"

; Ov_ThemeTmp (SideLoad, before ThemeFiles lists the themes and writes a
; built-in one that is missing): each THEMES/<name>.tmp without a
; <name>.ini renamed to it. With the .ini there FE_RENAME refuses
; (FILE_EXISTS): that one is the whole file, the .tmp a save that did not
; get to its end, and stays. An empty .tmp too. Without a home folder
; nothing happens. Destroys A, X, Y, r0-r15.
Ov_ThemeTmp:
        lda #0
        sta skip
        sta tries
        sta path
        lda #<path              ; path = the home folder and "THEMES"
        sta r1L
        lda #>path
        sta r1H
        lda #FE_HOME
        jsr FileEngine
        txa
        bne @end
        lda path
        cmp #'/'
        bne @end
        ldx #$FF
@home:  inx
        lda path,x
        bne @home
        tay
@dir:   lda ThemesDir,y
        sta path,x
        beq @next
        inx
        iny
        bne @dir
@next:  stx dirEnd              ; (one round a file: a rename changes the
        jsr NextTmp             ; folder being read)
        bcs @end
        jsr NewName
        jsr Empty
        beq @stays
        lda #<path
        sta r0L
        lda #>path
        sta r0H
        lda #<name
        sta r1L
        lda #>name
        sta r1H
        lda #FE_RENAME
        jsr FileEngine
        txa
        beq @done
@stays: inc skip                ; (passed over from now on)
@done:  inc tries
        ldx dirEnd
        lda #0                  ; (the folder's path again)
        sta path,x
        lda tries
        cmp #TRIES_MAX
        bcc @next
@end:   rts

; NextTmp: name = the THEMES folder's .tmp file after the first `skip`
; ones, its extension cut off, nameEnd = its length. C set when there is
; none. Destroys A, X, Y, r0-r15.
NextTmp:
        lda skip
        sta left
        lda #<path
        sta r0L
        lda #>path
        sta r0H
        lda #FE_OPENDIR
        jsr FileEngine
        sta handle              ; (A: the handle; txa would lose it)
        txa
        beq @entry
        sec
        rts
@entry: lda #<info
        sta r1L
        lda #>info
        sta r1H
        lda #<name
        sta r2L
        lda #>name
        sta r2H
        lda #0
        sta r3L
        sta r3H
        ldy handle
        lda #FE_READDIR
        jsr FileEngine
        txa
        bne @none               ; (the end, or an error: no more)
        jsr IsTmp
        bcs @entry
        dec left
        bpl @entry
        clc
        .byte $24               ; (bit zp: skips the sec)
@none:  sec
        php
        ldy handle
        lda #FE_CLOSE
        jsr FileEngine
        plp
        rts

; Empty: Z set when the file at path has no bytes, or cannot be looked at.
; Asked file by file: an Ultimate's listing (FE_READDIR) gives no sizes, 0
; there is "unknown". Destroys A, X, Y, r0-r15.
Empty:  lda #<path
        sta r0L
        lda #>path
        sta r0H
        lda #<info
        sta r1L
        lda #>info
        sta r1H
        lda #0                  ; (no names wanted)
        sta r2L
        sta r2H
        lda #FE_STAT
        jsr FileEngine
        txa
        beq @size
        lda #0
        rts
@size:  lda info + FI_SIZE
        ora info + FI_SIZE + 1
        ora info + FI_SIZE + 2
        ora info + FI_SIZE + 3
        rts

; IsTmp: C clear when name ends in ".tmp" (any case) after at least one
; character: cut off there, nameEnd its length. Destroys A, X, Y.
IsTmp:  ldy #$FF
@len:   iny
        lda name,y
        bne @len
        cpy #TMP_LEN + 1
        bcc @no
        ldx #TMP_LEN - 1
@cmp:   dey
        lda name,y
        ora #$20                ; ("." has that bit set)
        cmp TmpExt,x
        bne @no
        dex
        bpl @cmp
        lda #0
        sta name,y
        sty nameEnd
        clc
        rts
@no:    sec
        rts

; NewName: path = the folder's path, "/", name and ".tmp"; name = name
; and ".ini". Destroys A, X, Y.
NewName:
        ldx dirEnd
        lda #'/'
        sta path,x
        ldy #$FF
@name:  inx
        iny
        lda name,y
        sta path,x
        bne @name
        ldy #0
@tmp:   lda TmpExt,y
        sta path,x
        beq @ini
        inx
        iny
        bne @tmp
@ini:   ldx nameEnd
        ldy #0
@ext:   lda IniExt,y
        sta name,x
        beq @end
        inx
        iny
        bne @ext
@end:   rts

ThemesDir:      .byte "THEMES", 0
TmpExt:         .byte ".tmp", 0
TMP_LEN         = * - TmpExt - 1
IniExt:         .byte ".ini", 0

skip:           .res 1          ; .tmp files that stay, passed over
tries:          .res 1
left:           .res 1
handle:         .res 1
dirEnd:         .res 1          ; the folder's path's length
nameEnd:        .res 1
info:           .res INFO_LEN
name:           .res LONG_LEN + 4
path:           .res HOME_LEN + 8 + LONG_LEN + 4
