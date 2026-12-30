; GeoUltra Desktop: no home folder at the start (overlay 9; docs/design/
; PHASES.md, "Sticks coming and going", part 3). Own code.

        .include "geos.inc"
        .include "desktop.inc"
        .include "texts.inc"

        .import Dialog, Arrow, FileEngine
        .export Ov_HomeNote

GU_NO_HOME      = $C0E9         ; (info.s guNoHome: 1 when a device was
                                ; there without a GEOULTRA folder)
C128_FLAG       = $C013         ; (info.s c128Flag; GEOS's own)

        .segment "OV9"

; Ov_HomeNote (Start, before StartNote: the kernal found a stick or the SD card, but no
; GEOULTRA folder on it; mount.s FindHome, the user's decision of
; 2026-12-17): "Make a new one?" Yes: made on the first device that
; takes it (the Ultimate's as the engine lists them, the SD card last, as
; FindHome looks; one there by now, the stick put in meanwhile, counts
; too), then a fresh start,
; which finds it. No: GeoUltra carries on without one (no settings,
; no mounted images); put the stick in and reboot.
Ov_HomeNote:
        lda GU_NO_HOME
        bne :+
        rts
:       jsr Arrow
        lda #0
        sta GU_NO_HOME          ; (asked once)
        lda #<homeDlg
        sta r0L
        lda #>homeDlg
        sta r0H
        jsr Dialog
        lda r0L
        cmp #YES
        beq :+
        rts
:
        bit C128_FLAG           ; (bit 7: a C128)
        bmi :+
        lda #0
        sta Home128
:       lda #<Root
        sta r0L
        lda #>Root
        sta r0H
        lda #FE_OPENDIR
        jsr FileEngine
        sta handle
        txa
        bne @end
@dev:   lda #<info              ; the next device: "/usb0", "/usb12", "/sd"
        sta r1L
        lda #>info
        sta r1H
        lda #<(path + 1)
        sta r2L
        lda #>(path + 1)
        sta r2H
        lda #0
        sta r3L
        sta r3H
        ldy handle
        lda #FE_READDIR
        jsr FileEngine
        txa
        bne @none
        lda info                ; (FI_KIND)
        cmp #K_UDIR
        bne @dev
        lda #'/'
        sta path
        ldy #$FF                ; and the folder's name
@name:  iny
        lda path,y
        bne @name
        tax
@add:   lda Folder,x
        sta path,y
        beq @make
        iny
        inx
        bne @add
@make:  lda #<path
        sta r0L
        lda #>path
        sta r0H
        lda #FE_MKDIR
        jsr FileEngine
        txa
        beq @made
        cpx #FILE_EXISTS
        bne @dev
@made:  ldy #0                  ; a fresh start (FE_REBOOT Y = 0)
        lda #FE_REBOOT
        jmp FileEngine
@none:  ldy handle              ; (no device took it: as with No)
        lda #FE_CLOSE
        jmp FileEngine
@end:   rts

homeDlg:
        .byte DEF_DB_POS | 1
        .byte DBTXTSTR, TXT_LN_X, TXT_LN_1_Y + 6
        .word TX_BASE + T_HOME_1
        .byte DBTXTSTR, TXT_LN_X, TXT_LN_2_Y + 6
        .word TX_BASE + T_HOME_2
        .byte DBTXTSTR, TXT_LN_X, TXT_LN_3_Y + 6
        .word TX_BASE + T_HOME_3
        .byte YES, DBI_X_0, DBI_Y_2
        .byte NO, DBI_X_2, DBI_Y_2
        .byte 0
; The C128's folder: this program runs on both (the C64's desktop is the
; C128's in 40 columns), so its own MACHINE does not say which; on the C64
; the name ends before the "128" (Ov_HomeNote).
Folder:         .byte "/GEOULTRA"
Home128:        .byte "128", 0
Root:           .byte "/", 0
handle:         .byte 0
info:           .res 16
path:           .res 1 + 64 + 13        ; (FE_READDIR's name, the folder's)
