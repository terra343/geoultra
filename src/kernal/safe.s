; Safe start (overlay module 139; issue #24, the user's decision of
; 2026-12-05): CTRL held at the cold start gives a session with the
; defaults, so that a setting or a leftover that keeps GeoUltra from
; starting can be repaired in Settings. guSafe (info.s, $C0FE) bit 7
; tells the others: the hibernated session is not resumed (hibresume.s),
; no auto-execs (autoexec.s), the desktop's own settings and theme not
; read and nothing written (inifile.s), and the desktop says so once
; (note.s). Here: the [system] settings that change how GeoUltra runs,
; read by MountAll just before, back to their defaults. The mounts and
; the serial numbers stay. Nothing on the stick is changed. Own code.

        .include "geos.inc"
        .include "hw.inc"

        .import guSafe, startGush, turboOff, turboStep, hibLimit
        .import serialSet, sdWalk, sdDrive, serialNumber, SetDevice, FindFile, GetFHdrInfo
        .include "kcalls.inc"
.if MACHINE = 128
        .include "startpic.inc"
        .import StartState
.endif
.ifdef BYPASS
        .import bypassOn        ; (the serial bypass module: BYPASS=1 only)
.endif

        .segment "OVL139"
        .scope Mod139

        jmp SafeStart           ; entry 0 (init.s, after MountAll)
        jmp OvSerialFromDisk    ; entry 3 (mount.s SerialFromDisk)

; SafeStart (the cold start, $01 = $35): CTRL (column 7, row bit 2)
; held: guSafe set, the settings back. Destroys A, X.
SafeStart:
        lda #$7F
        sta $DC00
        lda $DC01
        ldx #$FF
        stx $DC00
        and #$04
        bne @end
.if ::MACHINE = 128
        lda StartState          ; columns=: the display key's screen
        and #<~PIC_WISH
        sta StartState
.endif
        lda #$80
        sta guSafe
        lda #0
.ifdef BYPASS
        sta bypassOn            ; protection=bypass: off
.endif
        sta startGush           ; start=gush: the desktop
        sta turboOff            ; turbo=: full speed
        sta hibLimit            ; hibernate=: no automatic saves
        stx turboStep           ; ($FF: full speed)
@end:   rts

; (moved from mount.s, 2026-12-13: room in INIT)
; SerialFromDisk (cold start, after DiskInit, $01 = $30): when SETTINGS.INI
; gave no serial, the first mounted drive with GEOS 2.0's GEOBOOT
; (permanent name "GeoBoot     V1.0") gives it: file block 82, offset
; 183, as found on the user's GEOS 2.0 disks (D64 and D81). GeoUltra128
; tries GEOS 128's GEOBOOT128 ("GeoBoot_128 V1.0", block 84, offset 231:
; the user's English and German disks, 2026-12-25, issue #126) first on each
; drive (sdDrive bit 7: its GEOBOOT's turn). Drive A is current and open
; again afterwards.
OvSerialFromDisk:
        lda serialSet
        beq @start
        rts
@start:
        ldx #8
@drive: stx sdDrive
        lda driveType-8,x
        bne :+
        jmp @next
:
        txa
        jsr SetDevice
        jsr OpenDisk
        txa
        beq @file
        jmp @next
@file:  ldx #0                  ; which file: 0, or BOOT_ROW GEOBOOT
.if ::MACHINE = 128
        bit sdDrive
        bpl :+
        ldx #BOOT_ROW
:
.endif
        txa
        clc
        adc #<bootName
        sta r6L
        lda #>bootName
        adc #0
        sta r6H
        jsr FindFile
        txa
        bne @skip
        lda #<dirEntryBuf       ; the header: GEOS 2.0's GEOBOOT?
        sta r9L
        lda #>dirEntryBuf
        sta r9H
        jsr GetFHdrInfo
        txa
        bne @skip
        jsr Row
        ldy #0
@perm:  lda fileHeader + O_GHFNAME,y
        cmp bootPerm,x
        bne @skip
        inx
        iny
        cpy #16
        bne @perm
        lda bootPerm,x          ; (behind it: the block)
        sta sdWalk              ; r1 = the first data block (GetFHdrInfo)
@block: lda #<diskBlkBuf
        sta r4L
        lda #>diskBlkBuf
        sta r4H
        jsr GetBlock
        txa
        bne @skip
        lda sdWalk
        beq @found
        dec sdWalk
        lda diskBlkBuf
        beq @skip               ; shorter than expected: not this one
        sta r1L
        lda diskBlkBuf+1
        sta r1H
        jmp @block
@found: jsr Row
        ldy bootPerm + 17,x     ; the place in the block
        lda diskBlkBuf,y
        ora diskBlkBuf+1,y
        beq @skip
        lda diskBlkBuf,y
        sta serialNumber
        lda diskBlkBuf+1,y
        sta serialNumber+1
        jmp @back
@skip:
.if ::MACHINE = 128
        lda sdDrive             ; GEOBOOT, if that was GEOBOOT128
        eor #$80
        sta sdDrive
        bpl @next
        jmp @file
.endif
@next:  ldx sdDrive
        inx
        cpx #12
        beq @back
        jmp @drive
@back:  lda #8
        jsr SetDevice
        jmp OpenDisk

; Row: X = the file's row. Destroys A.
Row:    ldx #0
.if ::MACHINE = 128
        lda sdDrive
        bpl :+
        ldx #BOOT_ROW
:
.endif
        rts

; Rows of 11 + 16 + 2 bytes: the name, the permanent name, the data block and
; the place in it.
BOOT_NAME       = 11
BOOT_ROW        = BOOT_NAME + 16 + 2
bootName:
bootPerm        = bootName + BOOT_NAME
.if ::MACHINE = 128
        .byte "GEOBOOT128", 0, "GeoBoot_128 V1.0", 84, 231
.endif
        .byte "GEOBOOT", 0, 0, 0, 0, "GeoBoot     V1.0", 82, 183

        .endscope
