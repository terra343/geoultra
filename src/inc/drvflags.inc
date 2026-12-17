; Shared GeoUltra system constants (one place for values that several
; source files use).

; Drive flags (drvFlags, one byte per drive; mount.s sets them at boot,
; the driver and the write-back keep them; docs/reference/ARCHITECTURE.md).
F_DIRTY         = $01           ; changed since the last write-back
F_READONLY      = $02           ; the image file is read-only
F_BACKUP        = $04           ; writeback.s: a backup copy was made
F_RESIZED       = $08           ; a native drive of another size than its file
F_NOLONG        = $10           ; long names off: no new GU.LONGNAMES records
                                ; (MOUNTS.INI ",longnames=off"; the user,
                                ; 2026-11-14, Settings' Drives page)
F_WBFAIL        = $20           ; the last write-back did not finish (a
                                ; stick taken out): set before each try
                                ; (busy.s DrivePrep), cleared with F_DIRTY
                                ; when it worked (writeback.s); the
                                ; desktop's status line warns (spool.s)
F_KNOWN         = F_DIRTY | F_READONLY | F_BACKUP | F_RESIZED | F_NOLONG | F_WBFAIL

; REU bank 3, $FF00: the list of applications that run at 1 MHz
; (SETTINGS.INI [system] slow=; mount.s writes it, speed.s reads it).
SLOW_BANK       = 3

; The backup copy (writeback.s) by default only for images up to this
; many tracks: every D64, D71 and D81, a DNP up to 2 MB (32 tracks of
; 64 KB, a copy of about 3 s); larger ones get none unless backup=all (the
; user's decision of 2026-12-11; mount.s Enter and enginesize.s Then
; mark them F_BACKUP at the mount). A DNP's track count 0 means 256.
BACKUP_TRACKS   = 32

; BACKUP_LARGE type, tracks: A | F_BACKUP when the image is a DNP (type
; DRV_NATIVE) of more than BACKUP_TRACKS tracks (0: 256) and backupAll
; (busy.s) is not set: no backup copy for it. Destroys Y; X kept. The
; three ways an image is mounted use it: mount.s Large (the cold start),
; enginesize.s Then (FE_MOUNT), engineimg.s Show (an image gone into like
; a folder).
.macro BACKUP_LARGE typ, trk
        .local done
        bit backupAll
        bmi done
        ldy typ
        cpy #DRV_NATIVE
        bne done
        ldy trk
        dey
        cpy #BACKUP_TRACKS
        bcc done
        ora #F_BACKUP
done:
.endmacro

