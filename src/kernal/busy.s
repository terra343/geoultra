; The system busy (#17): while the write-back writes a changed drive into
; its image (writeback.s, module 1), with its first backup copy (about 10
; s for an 8 MB image), and while the session is saved (hibernate.s),
; the mouse pointer is an hourglass: KGlass puts it into sprite 0's
; picture. The kernal's MainLoop copies the program's pointer (msePicPtr)
; there every frame (irq.s PtrPic), so it comes back by itself when the
; work is done and MainLoop runs again. Resident in DRVEXT (after the
; disk driver, before KEXT). Own code.

        .include "geos.inc"
.if MACHINE = 128
        .include "hw.inc"
.endif
        .include "drvflags.inc"

        .export KGlass, DrivePrep, backupOff, backupAll
        .import drvFlags

        .segment "DRVEXT"

; DrivePrep (writeback.s, before a changed drive X is written): the
; hourglass; F_WBFAIL set (cleared again when the write works); with
; SETTINGS.INI [system] backup=off, the drive counts as backed up
; (F_BACKUP), so no backup copy is made. Both through backupOff (KDRV
; is full). Keeps X, Y.
DrivePrep:
        lda drvFlags,x
        ora backupOff
        sta drvFlags,x
        ; fall through

; KGlass: the hourglass in sprite 0's picture. Keeps X, Y.
KGlass: txa
        pha
        ldx #62
@copy:  lda #0                  ; (below the hourglass: empty)
        cpx #HOURGLASS_LEN
        bcs :+
        lda Hourglass,x
:       sta SPRITE_PICS,x
        dex
        bpl @copy
.if MACHINE = 128               ; the soft pointer too, until MainLoop runs
        .import Pointer80, glassTill    ; again (irq.s Sprites80)
        tya
        pha
        lda #VP_GLASS
        sta glassTill           ; (1)
        jsr Pointer80
        pla
        tay
.endif
        pla
        tax
        rts

backupOff:      .byte F_WBFAIL  ; | F_BACKUP: backup=off (mount.s)
backupAll:      .byte 0         ; $80: backup=all, large images too (the
                                ; user, 2026-12-11; mount.s, enginesize.s)

Hourglass:
        .include "hourglass.inc"
