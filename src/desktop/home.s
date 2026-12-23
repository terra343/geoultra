; GeoUltra Desktop: no home folder at the start (overlay 9; docs/design/
; PHASES.md, "Sticks coming and going", part 3). Own code.

        .include "geos.inc"
        .include "desktop.inc"

        .import Dialog, Arrow, FileEngine
        .export Ov_HomeNote

GU_NO_HOME      = $C0E9         ; (info.s guNoHome: 1 when a device was
                                ; there without a GEOULTRA folder)

        .segment "OV9"

; Ov_HomeNote (Start, before StartNote: the kernal found a stick or the SD card, but no
; GEOULTRA folder on it; mount.s FindHome, the user's decision of
; 2026-12-17): "Make a new one?" Yes: made on the first device that
; takes it (/usb0, /usb1, /usb2, /sd: FindHome's order; one there by
; now, the stick put in meanwhile, counts too), then a fresh start,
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
        bne @end
        ldx #0
@dev:   stx homeDev
        cpx #3
        beq @sd
        txa
        ora #'0'                ; "/usb0" to "/usb2"
        sta UsbHome + 4
        lda #<UsbHome
        ldx #>UsbHome
        bne @make
@sd:    lda #<SdHome
        ldx #>SdHome
@make:  sta r0L
        stx r0H
        lda #FE_MKDIR
        jsr FileEngine
        txa
        beq @made
        cpx #FILE_EXISTS
        beq @made
        ldx homeDev
        inx
        cpx #4
        bne @dev
@end:   rts                     ; (no device took it: as with No)
@made:  ldy #0                  ; a fresh start (FE_REBOOT Y = 0)
        lda #FE_REBOOT
        jmp FileEngine

homeDlg:
        .byte DEF_DB_POS | 1
        .byte DBTXTSTR, TXT_LN_X, TXT_LN_1_Y + 6
        .word Home1
        .byte DBTXTSTR, TXT_LN_X, TXT_LN_2_Y + 6
        .word Home2
        .byte DBTXTSTR, TXT_LN_X, TXT_LN_3_Y + 6
        .word Home3
        .byte YES, DBI_X_0, DBI_Y_2
        .byte NO, DBI_X_2, DBI_Y_2
        .byte 0
Home1:          .byte BOLDON, "No ", HOME_NAME, " folder found.", PLAINTEXT, 0
Home2:          .byte "Make a new one?", 0
Home3:          .byte "No: put the stick in, reboot.", 0
UsbHome:        .byte "/usb0/", HOME_NAME, 0
SdHome:         .byte "/sd/", HOME_NAME, 0
homeDev:        .byte 0

