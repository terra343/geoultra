; Boot mounts through the Ultimate Command Interface (cold start only,
; segment INIT): find the home folder (HOME_NAME; its device
; waited for), read MOUNTS.INI and load
; each listed disk image whole into the REU, then write the mount table
; that DiskInit reads (docs/design/DESIGN.md, "Mount list", "Drives A-D").
;
; MOUNTS.INI:   [drives]
;               A=/USB0/Geos/GEOS64.D81
;               B=/USB0/Geos/neos-mouse-driver-for-geos.d64
;
; The UCI handshake follows the corrected one in the ultimate-uci-oscar64
; library (ultimate_common_lib.c, uii_sendcommand: wait for idle and
; release an old reply, push, clear an error and push again, wait until
; the command is taken); own code. Without a UCI (VICE) nothing changes:
; the mount table already in the REU stays. When the REU's table shows a
; drive with unsaved changes (a reset), it is kept as well, until the
; write-back exists.
;
; Diagnostics for the hardware loop (C64 RAM, valid until an application
; overwrites it): $4E00 "GUMN", $4E04 home folder status (2 characters),
; $4E10 + 16 * drive: the drive letter, then the status of the open and
; of LOAD_REU (2 characters each), the type and the first bank.

        .include "geos.inc"
        .include "hw.inc"
        .include "drvflags.inc"
        .include "kcalls.inc"
        .include "startpic.inc"
        .import StartSay
        .include "sysdrive.inc"
        .include "filebox.inc"

        .export MountAll, SerialFromDisk, TurboInit, PointerInit
        .export serialSet, sdWalk, sdDrive
        .export startGush, turboOff, turboStep
        .import turboWant, turboNow, OvlCall, boxOpts
.ifdef BYPASS
        .import bypassOn        ; (the serial bypass module: BYPASS=1 only)
.endif
        .import guLang, guDates, guDecimal, guHours
        .import y2kOff, nationality, backupOff, backupAll, legacyFirst, legacyBase
        .import ownBanks, maxBanks
        .import guNoHome
        .import SetPattern, i_Rectangle, FrameRectangle, UseSystemFont, StringWidth
        .import PutString, Numbered     ; (Waiting)
        .import uciPresent, wbPending, serialNumber, hibLimit, SetDevice, FindFile
        .import GetFHdrInfo, fontsOn, guPrnFast

UCI_ID          = $C9
TARGET_DOS      = $01
TARGET_CTRL     = $04
DOS_OPEN        = $02
DOS_CLOSE       = $03
DOS_READ        = $04
DOS_WRITE       = $05
DOS_INFO        = $07
DOS_CD          = $11
DOS_OPENDIR     = $13
DOS_READDIR     = $14
DOS_MKDIR       = $16
DOS_LOAD_REU    = $21

TEXT            = $4000         ; MOUNTS.INI (up to TEXT_MAX bytes)
TEXT_MAX        = $0C00
SCRATCH         = $4C00         ; data replies we do not need
TABLE           = $4D00         ; the mount table being built ($A0 bytes)
LOG             = $4E00
DEVS            = $4DA0         ; the devices looked at (Mod171), to $4DFF:
DEV_LEN         = 12            ; "/USB0/" and a zero each
DEV_N           = 8             ; usb0-usb2, four more, the SD card
DEV_SD          = DEV_N - 1
DEV_FREE        = '-'           ; at DEVS + 4: a place without a device yet
        .assert TABLE + $A0 <= DEVS && DEVS + DEV_N * DEV_LEN <= LOG, error, "mount.s: DEVS"
        .include "reumap.inc"
        .include "packs.inc"
FIRST_BANK      = REU_DRIVES_FIRST ; drives (reumap.inc), to legacyFirst - 1
SYS_BANK        = 1

        .segment "INIT"

cmdBuf:         .res 112        ; (ApplyCfg: 4 + 93 bytes)
cmdLen:         .byte 0
dataEnd:        .word 0         ; UciData: the first address it may not write
statBuf:        .res 32
path:           .res 64
pathLen:        .byte 0
slashPos:       .byte 0
drive:
mntDrive:       .byte 0         ; (enginemount.s, Clean)
        .export mntDrive
nextBank:       .byte 0
keyAt:          .word 0         ; ReadSettings: a key's start
startGush:      .byte 0         ; $80: [system] start=gush (init.s)
ptrDesign:      .byte 0         ; [system] pointer=N (PointerInit)
ptrColour:      .byte $FF       ; [system] pointercolour=N ($FF: none)
inDrives:       .byte 0
type:           .byte 0
banks:          .byte 0
tracks:         .byte 0
textEnd:        .word 0
serialSet:      .byte 0         ; SETTINGS.INI gave serial=
sdWalk:         .byte 0         ; (SerialFromDisk, module 139)
sdDrive:        .byte 0

; MountAll (cold start, I/O on). Destroys A, X, Y, r0-r3.
MountAll:
        lda uciCmd
        cmp #UCI_ID
        beq @uci
.if MACHINE = 64                ; (the C128 cartridge requires the
                                ; interface: always mapped)
        lda #$AB                ; firmware 3.15: map the interface
        sta $D038               ; (only when it is not mapped yet)
        lda #$CD
        sta $D036
.endif
        ldy #100                ; and wait for it, up to about 2 s (as the
@wait:  lda uciCmd              ; Ultimate library's uii_wait_for_uci; one
        cmp #UCI_ID             ; check right after the unlock found no
        beq @uci                ; interface on the U64 once, 2026-11-04)
@frame: lda $D012
        cmp #248
        bne @frame
@past:  lda $D012
        cmp #248
        beq @past
        dey
        bne @wait
        jsr NoUci               ; (no Ultimate: the home path checked, and
        jmp @none               ; still no stale note)
@uci:   lda #$04                ; abort whatever an earlier run left
        sta uciCtrl
        lda #1                  ; the write-back can run
        sta uciPresent
        lda #'G'
        sta LOG
        lda #'U'
        sta LOG+1
        lda #'M'
        sta LOG+2
        lda #'N'
        sta LOG+3
        jsr FindHome            ; always: the write-back needs the home path
        bcs @nohome
        jsr ReadSettings        ; (in the home folder)
        jsr HomeSwitch          ; (home= another device: its folder)
        jsr LangPack            ; (language= one on the stick; TEXT still it)
        jsr LoadFonts           ; (there too; TEXT free until ReadList)
        jsr KeepDirty
        bcs @kept
        lda #STEP_MOUNT
        jsr StartSay
        jsr ReadList
        php                     ; (no list: no drives, as after a power-on;
        jsr ClearTable          ; the table of before a restart stayed, with
        plp                     ; images that may have been replaced since)
        bcs :+
        jsr ParseList
:       jsr StoreTable
@end:   rts
@nohome:
        jsr NoHome              ; (its path and the table: none, not noise)
@none:  jsr OvlCall             ; no home folder (a fresh install) or no
        .byte 122, 6            ; Ultimate: Keep never runs, so the REU's
        rts                     ; power-on bytes are no refusal (module 122)
@kept:  lda #1                  ; write the kept changes back soon
        sta wbPending
        rts

; The system fonts' buffers and variables in TEXT (free until ReadList).
DBUF            = TEXT          ; a directory block
IBUF            = TEXT + $100   ; a VLIR index
CBUF            = TEXT + $200   ; a chain's block
FV              = TEXT + $300
fdCmd           = FV            ; (fontblk.inc)
fTracks         = FV + 1        ; FONTS.DNP's tracks
fKeep           = FV + 2
ft              = FV + 3
fs              = FV + 4
ct              = FV + 5
cs              = FV + 6
cnt             = FV + 7        ; (2 bytes)
ent             = FV + 9
rec             = FV + 10
dirT            = FV + 11
dirS            = FV + 12
nextT           = FV + 13
nextS           = FV + 14
bordT           = FV + 15
bordS           = FV + 16

; LoadFonts: GEOULTRA/FONTS.DNP into the REU (module 121, below).
LoadFonts:
        jsr OvlCall
        .byte 121, 0

; HomeSwitch: module 166 (home= another device: its folder). Its own stub:
; written inline in MountAll (ab3fdbd, #74), OvlCall returned from MountAll
; itself, and the fonts, Keep (the refusal note cleared, [serials]) and the
; mount table were skipped at every start on an Ultimate (#87, Bruce
; Thomas's and Werner Weicht's garbled "refused to run" after a power-on).
HomeSwitch:
        jsr OvlCall
        .byte 166, 0
Quarter:
        jsr OvlCall
        .byte 166, 6
LangPack:                       ; (a language pack, below)
        jsr OvlCall
        .byte 172, 3
NoHome: jsr OvlCall             ; (no home folder found; there too)
        .byte 166, 3
NoUci:  jsr OvlCall             ; (no Ultimate interface; there too)
        .byte 166, 9

; --- The REU mount table --------------------------------------------------

; KeepDirty: C set when the REU's table is valid and a drive has unsaved
; changes (then it is kept). Valid: signature, version 1, each entry a
; known type with a bank in the drive range or empty, no unknown flags.
; The U64 keeps the REU on the board: after a short power-off the old
; table was found with the signature intact and noise elsewhere, one
; noise bit as "unsaved changes", and kept on every boot (no drives).
KeepDirty:
        ldy #REU_FETCH
        jsr TableDma
        ldx #3
@sig:   lda TABLE,x
        cmp mountSig,x
        bne @no
        dex
        bpl @sig
        lda TABLE+4
        cmp #1
        bne @no
        ldy #0                  ; drives with changes
        ldx #0
@entry: lda TABLE+$23,x         ; flags
        and #$FF ^ F_KNOWN      ; (F_BACKUP was missing until 2026-11-04:
                                ; a written drive's unsaved changes were
                                ; dropped at the next reset)
        bne @no
        lda TABLE+$20,x         ; type
        bne @used
        lda TABLE+$23,x         ; an empty entry has no flags
        bne @no
        beq @next
@used:  cmp #DRV_NATIVE + 1
        bcs @no
        lda TABLE+$21,x         ; first bank
        cmp #FIRST_BANK
        bcc @no
        cmp legacyFirst         ; (reu=: the drives end below it)
        bcs @no
        lda TABLE+$23,x
        and #F_DIRTY
        beq @next
        iny
@next:  txa
        clc
        adc #32
        tax
        cpx #$80
        bne @entry
        tya
        beq @no
        sec
        rts
@no:    clc
        rts

; ClearTable: signature, version, no drives; the paths in REU
; $01:0200-$02FF zeroed too (unused slots keep nothing from before: the
; U64's REU holds noise after a power-off, which made a hibernated
; session's mounts look different from the same mounts after the boot).
ClearTable:
        ldx #0
        txa
@clear: sta SCRATCH,x
        cpx #$A0
        bcs @rest
        sta TABLE,x
@rest:  inx
        bne @clear
        lda #<SCRATCH           ; 256 zeros to the paths
        sta reuC64
        lda #>SCRATCH
        sta reuC64+1
        lda #0
        sta reuAddr
        sta reuLen
        sta reuCtrl
        lda #2
        sta reuAddr+1
        lda #SYS_BANK
        sta reuAddr+2
        lda #1
        sta reuLen+1
        lda #REU_STASH
        REU_RUN
        ldx #3
@sig:   lda mountSig,x
        sta TABLE,x
        dex
        bpl @sig
        lda #1
        sta TABLE+4
        lda #FIRST_BANK
        sta nextBank
        rts

StoreTable:
        ldy #REU_STASH

; TableDma: Y = REU command; TABLE <-> REU $01:0100, $A0 bytes.
TableDma:
        lda #<TABLE
        sta reuC64
        lda #>TABLE
        sta reuC64+1
        lda #$00
        sta reuAddr
        lda #$01
        sta reuAddr+1
        lda #SYS_BANK
        sta reuAddr+2
        lda #$A0
        sta reuLen
        lda #0
        sta reuLen+1
        sta reuCtrl
        REU_RUN_Y
        rts

mountSig:       .byte "GUMT"
HOME_TRIES      = 40            ; FindHome: 10 s for the devices to appear
homeTries:      .byte 0
homeFirst:      .byte 0         ; (module 166's: the device found first)

; --- Home folder ------------------------------------------------------------

; FindHome: the current directory becomes the GEOULTRA folder on /USB0,
; /USB1, /USB2, another USB device the Ultimate lists or /SD (the first
; found; the Ultimate names a USB drive by its port, so a stick in the
; U64's third port is /USB2: a tester on Discord, 2026-12-03; behind a
; hub /USB12, in a card reader /USB0L1, #14). C set when there is none: GeoUltra starts
; without one, and when one of the devices is there guNoHome = 1, so
; the desktop asks before it makes one (note.s; until 2026-12-17 an
; empty one was made here at once, and with the stick not yet in, the
; settings seemed lost: Bruce Thomas, 2026-11-29).
; At power-on the Ultimate's USB stick appears seconds after the C64
; starts (tested on the U64: the SD card was there, /USB0 not yet, and a
; second, empty home was made on SD), so the search is repeated for up to
; HOME_TRIES quarter seconds before one is created.
FindHome:
        lda #HOME_TRIES
        sta homeTries
        jsr DevFirst
@round: jsr DevList             ; (what is there by now)
        ldx #0
@try:   stx drive
        jsr HomePath            ; "/USB0/GEOULTRA" etc.
        jsr ChangeDir
        php
        jsr LogHome
        plp
        beq @found
        ldx drive
        inx
        cpx #DEV_N
        bne @try
        dec homeTries
        beq @none
        jsr Quarter             ; about a quarter second
        jmp @round
@none:  ldx #0                  ; none: is any device there?
@dev:   stx drive
        jsr DevicePath          ; "/USB0/" etc.
        jsr ChangeDir
        beq @ask
        ldx drive
        inx
        cpx #DEV_N
        bne @dev
        sec
        rts
@ask:   lda #1                  ; (the desktop asks, note.s)
        sta guNoHome
        sec
        rts
@found: jsr StashHome
        clc
        rts

; DevFirst, DevList: DEVS made; what the Ultimate lists added. HomeDev
; ([system] home=, r1 at its value): homeWant. All in module 171.
DevFirst:
        jsr OvlCall
        .byte 171, 3
DevList:
        jsr OvlCall
        .byte 171, 6
HomeDev:
        jsr OvlCall
        .byte 171, 9
HOME_FIRST      = $FE
homeWant:       .byte $FF       ; HomeDev: [system] home=, $FF none

; HomePath / DevicePath: X = 0 to DEV_N - 1 -> path = "/USB0/GEOULTRA"
; or "/USB0/" (DEVS; a place without a device: "/USB-/", which is nowhere).
HomePath:
        jsr DevicePath
        ldy #0
@add:   lda homeName,y
        sta path,x
        beq @end
        inx
        iny
        bne @add
@end:   stx pathLen
        rts
DevicePath:
        txa
        asl a
        asl a
        sta pathLen
        asl a
        adc pathLen             ; (DEV_LEN times; C clear)
        .assert DEV_LEN = 12, error, "DevicePath: DEV_LEN"
        tay
        ldx #0
@copy:  lda DEVS,y
        sta path,x
        beq @end
        inx
        iny
        bne @copy
@end:   stx pathLen
        rts

listName:       .byte "MOUNTS.INI", 0

LogHome:
        lda statBuf
        sta LOG+4
        lda statBuf+1
        sta LOG+5
        rts

; ChangeDir: to path. Z set when it worked.
ChangeDir:
        lda #DOS_CD
        jmp PathCmd

ListName:
        ldy #0
@copy:  lda listName,y
        sta path,y
        beq @end
        iny
        bne @copy
@end:   sty pathLen
        rts

; --- MOUNTS.INI -------------------------------------------------------------

; ReadSettings: SETTINGS.INI from the home folder; [system] serial=XXXX
; (hex) sets the serial number. Missing file or key: nothing changes.
ReadSettings:
        ldy #0
@name:  lda settingsName,y
        sta path,y
        beq @named
        iny
        bne @name
@named: sty pathLen
        jsr ReadText
        bcc :+
        rts
:
        lda #<TEXT
        sta r1L
        lda #>TEXT
        sta r1H
        lda #0
        sta inDrives            ; here: inside [system]
@line:  jsr AtEnd
        bcc :+
        rts
:
        jsr GetChar
        cmp #'['
        bne :+
        jmp @section
:
        cmp #13                 ; (SkipLine stops at CR: LF still to come)
        beq @line
        cmp #10
        beq @line
        ldx inDrives
        bne :+
        jmp @skip
:
        and #$DF
        cmp #'P'
        bne @serial
.ifdef BYPASS
        ldx #protKey - keys     ; "ROTECTION=BYPASS"
        jsr Match
        bne :+
        lda #$80
        sta bypassOn
        jmp @skip
:       jsr KeyBack
.endif
        ldx #ptrKey - keys      ; "OINTER=" a design (pointer.s, module 86)
        jsr Match
        bne :+
        jsr Decimal
        sta ptrDesign           ; (PointerInit checks it)
        jmp @skip
:       jsr KeyBack
        ldx #pcolKey - keys     ; "OINTERCOLOUR=" its colour
        jsr Match
        bne @skipP
        jsr Decimal
        sta ptrColour
@skipP: jmp @skip
@serial:                        ; (desktop= is no longer read: GeoUltra's
@hib:   cmp #'H'                ; desktop always; the user, 2026-11-13)
        bne @serial2
        ldx #hibKey - keys      ; "IBERNATE=" seconds after a change (0:
        jsr Match               ; off), in steps of 256 frames (about 5 s)
        beq :+
        jsr KeyBack
        ldx #homeKey - keys     ; "OME=" the home folder's device (HomeDev)
        jsr Match
        beq @home
        jsr KeyBack             ; "OURS=": module 171
        lda #'H'
        jmp @sys
@home:  jsr HomeDev
        jmp @skip
:
        jsr Decimal
        ldx #0
@five:  cmp #5
        bcc @round
        sbc #5
        inx
        bne @five
@round: cmp #3                  ; (rounded)
        bcc @limit
        inx
@limit: stx hibLimit
        jmp @skip
@serial2:
        cmp #'T'
        bne @serial3
        ldx #turboKey - keys    ; "URBO=": a speed step 0-15, else off
        jsr Match
        bne @skip0
        ldy #0
        lda (r1),y
        sec
        sbc #'0'
        cmp #10
        bcc @step
        lda #$80
        sta turboOff
@skip0: jmp @skip
@step:  jsr Decimal
        cmp #16
        bcs @skip0
        sta turboStep
        jmp @skip
@serial3:
        cmp #'L'                ; "EGACY=" the REU applications see (KB:
        bne @serial4            ; 512, 1024, 2048, 4096 by the first digit;
        ldx #legacyKey - keys   ; the user, 2026-11-14: Settings' REU page,
        jsr Match               ; within the legacy area, reumap.inc)
        beq @isLeg
        jsr KeyBack             ; (or "ANGUAGE=": module 171)
        lda #'L'
        jmp @sys
@isLeg:
        ldy #0
        lda (r1),y
        ldx #3
@leg:   cmp LegacyDigit,x
        beq @legSet
        dex
        bpl @leg
        bmi @skip0              ; (another value: 512 KB stays)
@legSet:
        lda LegacyBanks,x
        sta ramExpSize
        sta ownBanks            ; (lend.s: each slot's own)
        jmp @skip
@serial4:                       ; (Y2K=, CHARSET=: module 171's table)
        cmp #'B'                ; "ACKUP=OFF": no backup copy before an
        bne @serial6            ; image's first write-back (busy.s, #17;
        ldx #backupKey - keys   ; on without the key, for images up to
        jsr Match               ; BACKUP_TRACKS; "ACKUP=ALL": all)
        bne @ball
        lda #F_BACKUP | F_WBFAIL ; (busy.s: F_WBFAIL always)
        sta backupOff
        jmp @skip
@ball:  jsr KeyBack
        ldx #backupAllKey - keys
        jsr Match
        bne @skip0
        lda #$80
        sta backupAll
@skip2: jmp @skip               ; (a stepping stone for the branches below)
@serial6:
        cmp #'R'                ; "EU=n": the area for programs' own REU and
        bne @serial8            ; the print queue, n MB (reumap.inc: 4-8;
        ldx #reuKey - keys      ; the user, 2026-12-13), the drives below it
        jsr Match
        bne @reuMax
        ldy #0
        lda (r1),y
        sec
        sbc #'0'
        cmp #REU_AREA_MIN
        bcc @skip2
        cmp #REU_AREA_MAX + 1
        bcs @skip2
        asl                     ; n * 16 banks, from bank 256 down
        asl
        asl
        asl
        eor #$FF
        clc
        adc #1
        sta legacyFirst
        sta legacyBase          ; (task 0's own area: the first)
        jmp @skip
@reuMax:                        ; "EUMAX=" a program's REU at most with
        jsr KeyBack             ; what it borrows (lend.s): KB 512, 1024,
        ldx #reuMaxKey - keys   ; 2048, 4096 by the first digit
        jsr Match
        bne @skip2
        ldy #0
        lda (r1),y
        ldx #3
@rm:    cmp LegacyDigit,x
        beq @rmSet
        dex
        bpl @rm
        bmi @skip2
@rmSet: lda LegacyBanks,x
        sta maxBanks
        jmp @skip
@serial8:
        cmp #'S'
        beq @serialS
@sys:   jsr SysKeys             ; the other letters: module 171
        jmp @skip
@serialS:
        ldx #serialKey - keys   ; "ERIAL="
        jsr Match
        beq @isSerial
        jsr KeyBack
        ldx #slowKey - keys     ; "LOW=" a permanent name for 1 MHz
        jsr Match
        beq @slow
        jsr KeyBack
        ldx #startKey - keys    ; "TART=GUSH": gush instead of the desktop
        jsr Match
        beq :+
        jmp @skip0              ; (too far for a branch)
:
        lda #$80
        sta startGush
        jmp @skip
@slow:  jsr SlowName
        jmp @skip
@isSerial:
        jsr Hex2                ; four hex digits, high byte first
        bcs @skip
        sta serialNumber+1
        jsr Hex2
        bcs @skip
        sta serialNumber
        lda #1
        sta serialSet
        jmp @skip
@section:
        ldx #systemKey - keys
        jsr Match
        php
        lda #0
        plp
        bne @set                ; (Match: Z set when equal)
        lda #1
@set:   sta inDrives
@skip:  jsr SkipLine
        jmp @line
@end:   rts

SysKeys:                        ; (below; the C128's by way of startpic.s,
        jsr OvlCall             ; which has columns=)
.if MACHINE = 128
        .byte MOD_START, START_KEY
.else
        .byte 171, 0
.endif

; PointerInit (cold start, after MountAll: the modules are there):
; SETTINGS.INI's pointer design (pointer.s, module 86; 0, the classic
; arrow, is the kernal's own).
PointerInit:
        jsr InputCold           ; the 1351's driver as the one in use
        lda ptrDesign           ; (0: the classic arrow, the kernal's own;
        ldx ptrColour           ; $FF: no colour named)
        bne :+
        cpx #$FF
        beq @end
:       jsr OvlCall
        .byte 86, 0
@end:   rts

InputCold:                      ; (input.s)
        jsr OvlCall
        .byte 184, 3

; Large: A | F_BACKUP for a DNP of more than BACKUP_TRACKS tracks, unless
; backup=all: no backup copy for it (drvflags.inc). Destroys Y.
Large:  BACKUP_LARGE type, tracks
        rts

; KeyBack: r1 back at the key's start (keyAt).
KeyBack:
        lda keyAt
        sta r1L
        lda keyAt+1
        sta r1H
        rts

settingsName:   .byte "SETTINGS.INI", 0
keys:
systemKey:      .byte "SYSTEM]", 0
serialKey:      .byte "ERIAL=", 0
hibKey:         .byte "IBERNATE=", 0
homeKey:        .byte "OME=", 0
turboKey:       .byte "URBO=", 0
slowKey:        .byte "LOW=", 0
startKey:       .byte "TART=GUSH", 0
backupKey:      .byte "ACKUP=OFF", 0
backupAllKey:   .byte "ACKUP=ALL", 0
reuKey:         .byte "EU=", 0
reuMaxKey:      .byte "EUMAX=", 0
.ifdef BYPASS
protKey:        .byte "ROTECTION=BYPASS", 0
.endif
ptrKey:         .byte "OINTER=", 0
pcolKey:        .byte "OINTERCOLOUR=", 0
legacyKey:      .byte "EGACY=", 0
LegacyDigit:    .byte "5124"            ; legacy= 512, 1024, 2048, 4096 KB
LegacyBanks:    .byte 8, 16, 32, 64     ; (64 KB banks)

; Decimal: A = the decimal number that follows (up to 255; stops at the
; first other character).
Decimal:
        lda #0
        sta r2L
@digit: jsr AtEnd
        bcs @end
        ldy #0
        lda (r1),y
        sec
        sbc #'0'
        cmp #10
        bcs @end
        pha
        jsr GetChar
        lda r2L                 ; r2L = r2L * 10 + digit
        asl
        asl
        clc
        adc r2L
        asl
        sta r2L
        pla
        clc
        adc r2L
        sta r2L
        jmp @digit
@end:   lda r2L
        rts

; Match: the next characters (upper case) against keys + X up to its 0.
; Z set when they match (C clear).
Match:  lda r1L                 ; (the key's start, for KeyBack and the
        sta keyAt               ; next try)
        lda r1H
        sta keyAt+1
@char:  lda keys,x
        beq @yes
        jsr GetChar
        cmp #'a'
        bcc @cmp
        and #$DF
@cmp:   cmp keys,x
        bne @no
        inx
        bne @char
@yes:   clc
        lda #0
        rts
@no:    clc
        lda #1
        rts

; Hex2: two hex digits -> A. C set when not hex.
Hex2:   jsr Nibble
        bcs @end
        asl
        asl
        asl
        asl
        sta r2L
        jsr Nibble
        bcs @end
        ora r2L
@end:   rts
Nibble: jsr GetChar
        cmp #'a'
        bcc @upper
        and #$DF
@upper: sec
        sbc #'0'
        cmp #10
        bcc @ok
        sbc #'A' - '0' - 10
        cmp #10
        bcc @bad
        cmp #16
        bcs @bad
@ok:    clc
        rts
@bad:   sec
        rts

; ReadList: the file into TEXT; textEnd past its end. C set on failure.
; ReadText: the same for the file named at path; when it does not open,
; the .TMP that a save cut short left of it (module 172, #94).
ReadList:
        jsr ListName
ReadText:
        jsr ReadOnce
        bcc :+
        jsr OvlCall             ; (a tail call)
        .byte 172, 0
:       rts

; ReadOnce: the file named at path itself, as ReadText.
ReadOnce:
        lda #$01
        jsr OpenFile
        bne @fail
        lda #TARGET_DOS
        sta cmdBuf
        lda #DOS_READ
        sta cmdBuf+1
        lda #<TEXT_MAX
        sta cmdBuf+2
        lda #>TEXT_MAX
        sta cmdBuf+3
        lda #4
        sta cmdLen
        jsr UciSend
        lda #<TEXT
        sta r0L
        lda #>TEXT
        sta r0H
        lda #<(TEXT + TEXT_MAX)
        sta dataEnd
        lda #>(TEXT + TEXT_MAX)
        sta dataEnd+1
@packet:
        jsr UciData
        lda uciCtrl             ; "data more": the next packet after an ack
        and #$30
        cmp #$30
        bne @last
        jsr UciAccept
        jmp @packet
@last:  lda r0L
        sta textEnd
        lda r0H
        sta textEnd+1
        jsr UciStatus
        jsr UciAccept
        jsr CloseFile
        clc
        rts
@fail:  sec
        rts

; ParseList: every A= .. D= line of [drives] mounted.
ParseList:
        lda #<TEXT
        sta r1L
        lda #>TEXT
        sta r1H
        lda #0
        sta inDrives
@line:  jsr AtEnd
        bcs @end
        jsr GetChar
        cmp #'['
        beq @section
        cmp #13
        beq @line
        cmp #10
        beq @line
        ldx inDrives
        beq @skip
        and #$DF                ; upper case
        sec
        sbc #'A'
        cmp #4
        bcs @skip
        sta drive
        jsr GetChar
        cmp #'='
        bne @skip
        jsr ReadPath
        jsr StashPath           ; the whole line: it stays when the image
                                ; cannot be mounted (enginemount.s, Clean)
        jsr SizeOption          ; ",tracks=N" after a DNP's path
        jsr Mount
        jmp @line
@section:
        ldx #0                  ; "[drives]"? (any case)
@cmp:   jsr GetChar
        cmp #'a'
        bcc @upper
        and #$DF
@upper: cmp drivesName,x
        bne @other
        inx
        cpx #DRIVES_LEN
        bne @cmp
        lda #1
        sta inDrives
        bne @skip
@other: lda #0
        sta inDrives
@skip:  jsr SkipLine
        jmp @line
@end:   rts

drivesName:     .byte "DRIVES]"
DRIVES_LEN      = * - drivesName

; AtEnd: C set when r1 has reached textEnd.
AtEnd:  lda r1H
        cmp textEnd+1
        bne @cmp
        lda r1L
        cmp textEnd
@cmp:   rts

; GetChar: A = (r1), r1 + 1 (0 at the end).
GetChar:
        jsr AtEnd
        lda #0
        bcs @end
        ldy #0
        lda (r1),y
        inc r1L
        bne @end
        inc r1H
@end:   rts

SkipLine:
@next:  jsr AtEnd
        bcs @end
        jsr GetChar
        cmp #13
        beq @end
        cmp #10
        bne @next
@end:   rts

; ReadPath: path = the rest of the line (spaces at the end dropped);
; slashPos = after its last "/".
ReadPath:
        ldx #0
        stx slashPos
@char:  jsr AtEnd
        bcs @end
        jsr GetChar
        cmp #13
        beq @end
        cmp #10
        beq @end
        cpx #63
        bcs @char
        sta path,x
        inx
        cmp #'/'
        bne @char
        stx slashPos
        jmp @char
@end:   dex                     ; trailing spaces
        bmi @empty
        lda path,x
        cmp #' '
        beq @end
@empty: inx
        lda #0
        sta path,x
        stx pathLen
        rts

; --- One drive ----------------------------------------------------------------

; Mount: drive (0-3) from path. Logs to LOG + 16 * drive.
Mount:  lda drive
        asl
        asl
        asl
        asl
        tax
        lda drive
        clc
        adc #'A'
        sta LOG+$10,x
        jsr ImageType           ; by the extension
        bcs @end
        ldx slashPos            ; the folder: path up to the last "/"
        beq @file
        lda path,x
        pha
        lda #0
        sta path,x
        stx pathLen
        jsr ChangeDir
        pla
        ldx slashPos
        sta path,x
@file:  ldx slashPos            ; the file name: the rest
        ldy #0
@name:  lda path,x
        sta path,y
        beq @named
        inx
        iny
        bne @name
@named: sty pathLen
        lda #$01
        jsr OpenFile
        php
        ldy #1
        jsr LogStatus
        plp
        bne @end
        jsr ImageSize           ; banks, tracks (native: FILE_INFO)
        jsr ResizeFirst         ; another size wanted: what to load
        lda nextBank            ; room left?
        clc
        adc banks
        bcs @close
        cmp legacyFirst         ; (one past its last bank: at most the
        beq :+                  ; area's first, reu=)
        bcs @close
:
        jsr LoadReu
        php
        ldy #3
        jsr LogStatus
        plp
        bne @close
        jsr ResizeThen          ; the BAM to the wanted size (C: refused)
        bcs @close
        jsr Enter               ; the mount table entry
        jsr ClearMap
        lda nextBank
        clc
        adc banks
        sta nextBank
@close: jsr CloseFile
@end:   rts

; --- A native drive of another size than its DNP (docs/design/DESIGN.md "DNP
; of another size than the drive", user 2026-11-04) ---------------------

; SizeOption (after ReadPath): options after the path, each after a
; comma: ",tracks=N" gives wantTracks = N (0: none), ",longnames=off"
; wantNoLong = F_NOLONG; the path ends before the first comma.
SizeOption:
        lda #0
        sta wantTracks
        sta wantNoLong
        ldx #0
@find:  lda path,x
        beq @end
        cmp #','
        beq @comma
        inx
        bne @find
@end:   rts
@comma: lda #0
        sta path,x
        stx pathLen
@opt:   inx                     ; an option: "tracks=N" or "longnames=off"
        lda path,x
        ora #$20
        sta r2L                 ; (its key's first letter)
@eq:    inx
        lda path,x
        beq @end
        cmp #'='
        bne @eq
        lda r2L
        cmp #'l'
        bne @digit
        lda path+2,x            ; longnames=: "off" by its second letter
        ora #$20
        cmp #'f'
        bne @next
        lda #F_NOLONG
        sta wantNoLong
@next:  inx                     ; on to the next option
        lda path,x
        beq @end
        cmp #','
        beq @opt
        bne @next
@digit: inx
        lda path,x
        cmp #','
        beq @opt
        sec
        sbc #'0'
        cmp #10
        bcs @end
        sta r2H
        lda wantTracks          ; wantTracks * 10 + digit
        cmp #26
        bcs @big
        asl
        asl
        clc
        adc wantTracks
        asl
        clc
        adc r2H
        bcs @big
        sta wantTracks
        jmp @digit
@big:   lda #0                  ; (more than 255 tracks, the native most:
        sta wantTracks          ; no resize)
        rts

MIN_TRACKS      = 2             ; native: track 1 holds header, BAM and
                                ; directory start; at least one track more

; ResizeFirst (after ImageSize): with a wanted size for a native image,
; the drive gets that many banks; a smaller drive loads only its tracks.
ResizeFirst:
        lda #0
        sta resized
        lda tracks
        sta fileTracks
        lda type
        cmp #DRV_NATIVE
        bne @end
        lda wantTracks
        cmp #MIN_TRACKS
        bcc @end                ; (none, or too small for a native disk)
        cmp tracks
        beq @end                ; (the same size: nothing to do)
        sta banks
        bcs @end                ; larger: the whole file is loaded
        sta tracks              ; smaller: only the first wantTracks
@end:   rts

; ResizeThen (after LoadReu, drive at nextBank): smaller: refused (C set)
; when the BAM shows a used block after the last track; larger: the new
; tracks' blocks set free. Then the BAM's last track (1/2 $08) = the
; size, the drive F_RESIZED. C clear when the drive can be mounted.
ResizeThen:
        lda banks
        cmp fileTracks
        beq @out                ; (no resize, or the same size)
        lda type
        cmp #DRV_NATIVE
        beq @go
@out:   clc
        rts
@go:    lda banks
        cmp fileTracks
        bcs @grow
        tax                     ; smaller: tracks banks+1 .. fileTracks
@check: inx                     ; must be free
        txa
        pha
        ldy #REU_FETCH
        jsr BamDma
        pla
        tax
        ldy #31
@free:  lda SCRATCH,y
        cmp #$FF
        bne @used
        dey
        bpl @free
        cpx fileTracks
        bne @check
        beq @size
@used:  sec                     ; files after the last track: not mounted
        rts
@grow:  ldy #31                 ; larger: tracks fileTracks+1 .. banks free
        lda #$FF
@ff:    sta SCRATCH,y
        dey
        bpl @ff
        ldx fileTracks
@new:   inx
        txa
        pha
        ldy #REU_STASH
        jsr BamDma
        pla
        tax
        cpx banks
        bne @new
@size:  lda banks               ; the BAM's last track, in the REU
        sta tracks
        sta wantTracks
        lda #<wantTracks
        sta reuC64
        lda #>wantTracks
        sta reuC64+1
        lda #$08
        sta reuAddr
        lda #$02
        sta reuAddr+1
        lda #1
        sta reuLen
        lda #0
        sta reuLen+1
        lda nextBank
        sta reuAddr+2
        lda #0
        sta reuCtrl
        lda #REU_STASH
        REU_RUN
        lda #F_RESIZED
        sta resized
@done:  clc
        rts

; BamDma: A = track, Y = REU command: its 32 BAM bytes (from 1/2: offset
; $0200 + track * 32 in the drive's first bank) <-> SCRATCH.
BamDma: pha
        asl
        asl
        asl
        asl
        asl
        sta reuAddr
        pla
        lsr
        lsr
        lsr
        clc
        adc #$02
        sta reuAddr+1
        lda nextBank
        sta reuAddr+2
        lda #<SCRATCH
        sta reuC64
        lda #>SCRATCH
        sta reuC64+1
        lda #32
        sta reuLen
        lda #0
        sta reuLen+1
        sta reuCtrl
        REU_RUN_Y
        rts

wantTracks:     .byte 0         ; MOUNTS.INI ",tracks=N" (0: the file's)
wantNoLong:     .byte 0         ; ",longnames=off": F_NOLONG
fileTracks:     .byte 0         ; the DNP's own track count
resized:        .byte 0         ; F_RESIZED for the mount table, or 0

; LogStatus: the status's two characters to LOG + 16 * drive + Y.
LogStatus:
        lda drive
        asl
        asl
        asl
        asl
        sta r3L
        tya
        clc
        adc r3L
        tax
        lda statBuf
        sta LOG+$10,x
        lda statBuf+1
        sta LOG+$11,x
        rts

; ImageType: type from the extension of path (D64 1541, D71 1571, D81
; 1581, DNP native). C set for anything else (G64 later).
ImageType:
        ldx pathLen
        cpx #4
        bcc @no
        lda path-4,x
        cmp #'.'
        bne @no
        lda path-3,x
        and #$DF
        cmp #'D'
        bne @no
        lda path-2,x
        and #$DF
        cmp #'N'
        beq @native
        lda path-2,x
        cmp #'6'
        bne @d7
        lda path-1,x
        cmp #'4'
        bne @no
        lda #DRV_1541
        bne @set
@d7:    cmp #'7'
        bne @d8
        lda path-1,x
        cmp #'1'
        bne @no
        lda #DRV_1571
        bne @set
@d8:    cmp #'8'
        bne @no
        lda path-1,x
        cmp #'1'
        bne @no
        lda #DRV_1581
        bne @set
@native:
        lda path-1,x
        and #$DF
        cmp #'P'
        bne @no
        lda #DRV_NATIVE
@set:   sta type
        clc
        rts
@no:    sec
        rts

; ImageSize: banks (64 KB each) and tracks for the type; a native image
; has as many tracks as 64 KB in the file (FILE_INFO).
ImageSize:
        lda #0
        sta tracks
        ldx type
        lda typeBanks,x
        sta banks
        cpx #DRV_NATIVE
        bne @end
        lda #TARGET_DOS
        sta cmdBuf
        lda #DOS_INFO
        sta cmdBuf+1
        lda #2
        sta cmdLen
        jsr Simple              ; the size in SCRATCH (LSB first)
        lda SCRATCH+2
        sta tracks
        sta banks
@end:   rts

typeBanks:      .byte 0, 3, 6, 13, 0
typeSize:       .faraddr 0, 683 * 256, 1366 * 256, 3200 * 256, 0

; LoadReu: the open file to bank nextBank (its whole length: the type's
; size, a native image tracks * 64 KB). Z set when it worked.
LoadReu:
        lda #TARGET_DOS
        sta cmdBuf
        lda #DOS_LOAD_REU
        sta cmdBuf+1
        lda #0
        sta cmdBuf+2
        sta cmdBuf+3
        sta cmdBuf+5
        sta cmdBuf+9
        lda nextBank
        sta cmdBuf+4
        lda type
        cmp #DRV_NATIVE
        bne @fixed
        lda #0
        sta cmdBuf+6
        sta cmdBuf+7
        lda tracks
        sta cmdBuf+8
        jmp @send
@fixed: asl                     ; 3 bytes per typeSize entry
        adc type
        tax
        lda typeSize,x
        sta cmdBuf+6
        lda typeSize+1,x
        sta cmdBuf+7
        lda typeSize+2,x
        sta cmdBuf+8
@send:  lda #10
        sta cmdLen
        jmp Simple

; Enter: the mount table entry (the image's path for the write-back
; follows with the write-back).
Enter:  lda drive
        asl
        asl
        asl
        asl
        asl
        tax
        lda type
        sta TABLE+$20,x
        lda nextBank
        sta TABLE+$21,x
        lda tracks
        sta TABLE+$22,x
        lda resized             ; F_RESIZED or 0, F_NOLONG
        ora wantNoLong
        jsr Large               ; (F_BACKUP: no backup copy)
        sta TABLE+$23,x
        lda drive               ; the log: type and bank
        asl
        asl
        asl
        asl
        tax
        lda type
        sta LOG+$15,x
        lda nextBank
        sta LOG+$16,x
        jsr OvlCall             ; its path alone, for the write-back
        .byte 66, 6             ; (enginemount.s, Clean)

; homeName in KCODE: INIT is full (the cold start still reads it there).
        .segment "KCODE"
homeName:       .byte HOME_NAME, 0
        .segment "INIT"

; StashHome: the home folder's path with a trailing "/" ("/USB0/GEOULTRA/",
; device in drive) to REU $01:0300, for the write-back's backups.
StashHome:
        ldx drive
        jsr HomePath
        lda #'/'
        sta path,x
        lda #0
        sta path+1,x
        lda #0
        sta reuAddr
        lda #$03
        sta reuAddr+1
        jmp StashAt

; StashPath: path (64 bytes) to REU $01:0200 + 64 * drive.
StashPath:
        lda drive               ; 64 * drive (at most 192)
        asl
        asl
        asl
        asl
        asl
        asl
        sta reuAddr
        lda #$02
        sta reuAddr+1
StashAt:
        lda #<path
        sta reuC64
        lda #>path
        sta reuC64+1
        lda #64
        sta reuLen
        lda #0
        sta reuLen+1
        sta reuCtrl
        lda #SYS_BANK
        sta reuAddr+2
        lda #REU_STASH
        REU_RUN
        rts

; ClearMap: the drive's dirty map ($01:2000 + $2000 * drive) to zeros.
ClearMap:
        lda #<zero
        sta reuC64
        lda #>zero
        sta reuC64+1
        lda #0
        sta reuAddr
        sta reuLen
        lda drive
        asl
        asl
        asl
        asl
        asl
        clc
        adc #$20
        sta reuAddr+1
        lda #SYS_BANK
        sta reuAddr+2
        lda #$20
        sta reuLen+1
        lda #$80                ; the same C64 byte for every REU byte
        sta reuCtrl
        lda #REU_STASH
        REU_RUN
        lda #0
        sta reuCtrl
        rts

zero:   .byte 0

; --- Turbo -----------------------------------------------------------------

; TurboInit (cold start, after MountAll, I/O on): the U64's turbo
; registers at full speed ($D031 = 15, badline stalls off; docs/design/DESIGN.md
; "Ultimate settings"). Without them ($D031 reads $FF: the firmware's
; Turbo Control is not "U64 Turbo Registers", as when the cartridge was
; not started with geoultra64.cfg) the setting is applied through the UCI
; first: only that line, written to /Temp/uci_config.cfg and loaded with
; control command $50 (REU and Command Interface are on already, and
; applying REU settings again might clear the REU). The ApplyCfg pattern
; (file in /Temp, control $50, status "89" fine) is from the author's
; u64-bbcbasic (src/mos/ultctl.s, uc_apply). No turbo on an Ultimate II+
; or a C128 ($D031 stays $FF there, so $D030 is not touched).
        PORT128 "TurboInit: $D031 reads $FF, so all turbo code stays off; 2 MHz in 80 columns"
TurboInit:
        jsr SlowList            ; the 1 MHz list to the REU (speed.s)
        bit turboOff            ; SETTINGS.INI [system] turbo=off
        bmi @end
        lda $D031
        cmp #$FF
        bne @on
        lda uciPresent
        beq @end
        jsr ApplyCfg
        lda $D031
        cmp #$FF
        beq @end
@on:    lda $D030
        ora #$01
        sta $D030
        lda #TURBO_FULL         ; full speed, or SETTINGS.INI's step (with
        ldx turboStep           ; the badline stalls off above 1 MHz)
        bmi @full
        txa
        beq @full
        ora #$80
@full:  sta $D031
        sta turboWant           ; (speed.s sets it per application)
        sta turboNow
@end:   rts

; SlowName (ReadSettings, r1 after "slow="): the rest of the line, up to
; SLOW_NAME characters, as the next name of the 1 MHz list.
SlowName:
        lda slowCount
        cmp #SLOW_MAX
        bcs @end
        ldx #0                  ; X: the name's first byte in slowList
        tay
        beq @at
@mul:   txa
        clc
        adc #SLOW_NAME
        tax
        dey
        bne @mul
@at:    ldy #SLOW_NAME
@char:  jsr AtEnd
        bcs @done
        sty r2H
        ldy #0
        lda (r1),y
        ldy r2H
        cmp #13
        beq @done
        cmp #10
        beq @done
        jsr GetChar
        sta slowList,x
        inx
        dey
        bne @char
@done:  inc slowCount
@end:   rts

; SlowList: slowList to the REU at SLOW_BANK:SLOW_LIST (all of it: unused
; names are 0; bank 3 is not hibernated, so a resumed session gets this
; boot's list).
SlowList:
        lda #<slowList
        sta reuC64
        lda #>slowList
        sta reuC64+1
        lda #<SLOW_LIST
        sta reuAddr
        lda #>SLOW_LIST
        sta reuAddr+1
        lda #SLOW_BANK
        sta reuAddr+2
        lda #SLOW_MAX * SLOW_NAME
        sta reuLen
        lda #0
        sta reuLen+1
        sta reuCtrl
        lda #REU_STASH
        REU_RUN
        rts

SLOW_LIST       = $FF00
SLOW_MAX        = 6
SLOW_NAME       = 12
slowList:       .res SLOW_MAX * SLOW_NAME
slowCount:      .byte 0
turboOff:       .byte 0
turboStep:      .byte $FF       ; [system] turbo=N (0-15); $FF: full speed

ApplyCfg:
        ldy #0
@name:  lda cfgName,y
        sta path,y
        beq @named
        iny
        bne @name
@named: sty pathLen
        lda #$0A                ; write, create always
        jsr OpenFile
        bne @end
        lda #TARGET_DOS
        sta cmdBuf
        lda #DOS_WRITE
        sta cmdBuf+1
        lda #0
        sta cmdBuf+2
        sta cmdBuf+3
        ldx #0
@copy:  lda cfgText,x
        sta cmdBuf+4,x
        inx
        cpx #CFG_TEXT_LEN
        bne @copy
        lda #CFG_TEXT_LEN + 4
        sta cmdLen
        jsr Simple
        jsr CloseFile
        lda #TARGET_CTRL        ; load the default file /Temp/uci_config.cfg
        sta cmdBuf
        lda #$50
        sta cmdBuf+1
        lda #2                  ; no payload: the firmware's default file
        sta cmdLen
        jsr Simple
        lda statBuf             ; the log: its status ("00", or "89" on a
        sta LOG+6               ; device without some of the items)
        lda statBuf+1
        sta LOG+7
@end:   rts

TURBO_FULL      = $8F           ; speed index 15, badline stalls off
cfgName:        .byte "/Temp/uci_config.cfg", 0
cfgText:        .byte "[U64 Specific Settings]", 10
                .byte "Turbo Control=U64 Turbo Registers", 10
                .byte "Turbo Control=C64U Turbo Registers", 10
CFG_TEXT_LEN    = * - cfgText

; --- File commands ----------------------------------------------------------

; OpenFile: A = attributes, path = the name. Z set when it worked.
OpenFile:
        sta cmdBuf+2
        lda #DOS_OPEN
        ldx #1                  ; one byte before the name
        jmp PathCmdX

CloseFile:
        lda #TARGET_DOS
        sta cmdBuf
        lda #DOS_CLOSE
        sta cmdBuf+1
        lda #2
        sta cmdLen
        jmp Simple

; PathCmd: A = DOS command with path as its argument. Z set on "00".
PathCmd:
        ldx #0
PathCmdX:
        sta cmdBuf+1
        lda #TARGET_DOS
        sta cmdBuf
        ldy #0
@copy:  lda path,y
        beq @end
        sta cmdBuf+2,x
        inx
        iny
        bne @copy
@end:   txa
        clc
        adc #2
        sta cmdLen

; Simple: send, data to SCRATCH, status, accept. Z set on "00".
Simple: lda #<SCRATCH
        sta r0L
        lda #>SCRATCH
        sta r0H
        lda #<(SCRATCH + $100)  ; (one page)
        sta dataEnd
        lda #>(SCRATCH + $100)
        sta dataEnd+1
        jmp UciCommand

; --- UCI ------------------------------------------------------------------------

UCI_STAT_MAX    = 31            ; (statBuf: 32 bytes)
        .include "uci.inc"

; --- Serial number from the user's own GEOS boot disk -------------------------

; SerialFromDisk (cold start, after DiskInit, $01 = $30): the serial
; from the user's own GEOBOOT (the C128: GEOBOOT128 too), in module 139 (safe.s) since 2026-12-13
; for room here; its variables stay in INIT (a module's own bytes are
; fetched anew after every nested overlay call).
SerialFromDisk:
        jsr OvlCall
        .byte 139, 3

; ======================================================================
; The system fonts at the cold start (docs/design/DESIGN.md "System font
; folder"): overlay modules 121 and 122 (INIT is full). They call back
; into INIT (OpenFile, ImageSize, LoadReu, CloseFile), still there then.
; Their variables live in TEXT (FV, fontvars below): a module's own
; bytes are fetched anew after the other's call.

        .segment "OVL121"
        .scope Mod121

        jmp Load                        ; entry 0 (LoadFonts)
        jmp Reloc                       ; entry 3 (tests/fonts/f1reloc.py)
        jmp InText                      ; entry 6 (module 157, filebox.s)

        .include "fontblk.inc"

Entries:                                ; (module 122: DBUF's entries)
        jsr OvlCall
        .byte 122, 0

; Load (MountAll's LoadFonts, in the home folder before the drives):
; GEOULTRA/FONTS.DNP into banks FONT_BANK on and relocated there
; (Reloc), fontsOn $80. Absent, larger than FONT_TRACKS tracks or
; damaged: no system fonts (fontsOn 0).
Load:   jsr Keys                ; fontsOn $40 (diskfonts=hide), guPrnFast
        ldx #0
@name:  lda fontsName,x
        sta path,x
        beq @named
        inx
        bne @name
@named: stx pathLen
        lda #$01
        jsr OpenFile
        bne @end
        lda #DRV_NATIVE
        sta type
        jsr ImageSize           ; tracks (FILE_INFO)
        lda tracks
        beq @close
        cmp #FONT_TRACKS + 1
        bcs @close
        sta fTracks
        lda nextBank            ; LoadReu loads to nextBank
        sta fKeep
        lda #FONT_BANK
        sta nextBank
        jsr LoadReu
        php
        lda fKeep
        sta nextBank
        plp
        bne @close
        jsr Reloc
        bcs @close
        lda fontsOn
        ora #$80
        sta fontsOn
@close: jsr CloseFile
@end:   jmp KeepKeys            ; (the values for a resumed session)

KeepKeys:                               ; (module 122, entry 3)
        jsr OvlCall
        .byte 122, 3

fontsName:      .byte "FONTS.DNP", 0

; Keys: two SETTINGS.INI keys (the text still in TEXT up to textEnd:
; ReadSettings; letters in any case; each name is the only one of its
; kind, so its section is not checked): "diskfonts=hide" ([system]):
; fontsOn = $40, programs' font lists leave the drives' fonts out
; (sysdrive.s module 124), else 0; "fastbus=on" ([print]): guPrnFast =
; $80, GeoUltra's printer drivers send at the faster bus timing, else 0.
; Then module 157's (boxsort=, filebox.s), through InText (entry 6).
Keys:   lda #0
        sta fontsOn
        sta guPrnFast
        ldx #<hideKey
        ldy #>hideKey
        jsr InText
        bcc :+
        lda #$40
        sta fontsOn
:       ldx #<fastKey
        ldy #>fastKey
        jsr InText
        bcc :+
        lda #$80
        sta guPrnFast
:       jsr OvlCall             ; the file boxes' keys (filebox.s)
        .byte 157, 0
        rts

; InText: C set when the zero-ended key at X/Y (upper case) is in TEXT
; before textEnd. Destroys A, X, Y, r1, r2.
InText: stx r2L
        sty r2H
        lda #<TEXT
        sta r1L
        lda #>TEXT
        sta r1H
@at:    lda r1L                 ; r1 < textEnd: compare there
        cmp textEnd
        lda r1H
        sbc textEnd+1
        bcs @no
        ldy #0
@cmp:   lda (r2),y
        beq @yes                ; (the key's end: found)
        lda (r1),y
        cmp #'a'
        bcc :+
        and #$DF                ; (lower case letters to upper case)
:       cmp (r2),y
        bne @next
        iny
        bne @cmp
@next:  inc r1L
        bne @at
        inc r1H
        bne @at
@no:    clc
        rts
@yes:   sec
        rts

hideKey:        .byte "DISKFONTS=HIDE", 0
fastKey:        .byte "FASTBUS=ON", 0

; Reloc: every track/sector reference of FONTS.DNP in banks FONT_BANK on
; moved up by FONT_TRACK, so its files load from any drive as tracks
; FONT_TRACK+1 on (reudrv.s Locate), as tools/dev/sysreloc.py does for drive
; E at build time: the root header 1/1 (its directory link, its own
; block, the parent fields, the border block), then each block of the
; root directory and the border block (their files and entries: module
; 122). Folders (type 6) are left as they are and not searched. C set
; when a reference lies outside the image (damaged: no system fonts).
; Own code, after sysreloc.py.
Reloc:  lda #1
        ldx #1
        ldy #>DBUF
        jsr FGet
        lda DBUF
        sta dirT
        lda DBUF+1
        sta dirS
        lda DBUF+$AB
        sta bordT
        lda DBUF+$AC
        sta bordS
        ldx #4
@hdr:   ldy hdrFields,x
        lda #>DBUF
        jsr FMove
        dex
        bpl @hdr
        lda #1
        ldx #1
        ldy #>DBUF
        jsr FPut
@dir:   lda dirT                ; the directory chain: each block's
        beq @border             ; entries, then its link
        ldx dirS
        jsr FCheck
        bcs @bad
        ldy #>DBUF
        jsr FGet
        lda DBUF
        sta nextT
        lda DBUF+1
        sta nextS
        jsr Entries
        bcs @bad
        ldy #0
        lda #>DBUF
        jsr FMove
        lda dirT
        ldx dirS
        ldy #>DBUF
        jsr FPut
        lda nextT
        sta dirT
        lda nextS
        sta dirS
        jmp @dir
@border:
        lda bordT               ; the off-page directory block
        beq @done
        ldx bordS
        jsr FCheck
        bcs @bad
        ldy #>DBUF
        jsr FGet
        jsr Entries
        bcs @bad
        lda bordT
        ldx bordS
        ldy #>DBUF
        jsr FPut
@done:  clc
@bad:   rts

hdrFields:      .byte 0, $20, $22, $24, $AB

        .endscope

        .segment "OVL122"
        .scope Mod122

        jmp Entries                     ; entry 0 (module 121)
        jmp Keep                        ; entry 3 (module 121, Load's end)
        jmp NoNote                      ; entry 6 (MountAll: no home folder)

        .include "fontblk.inc"

; Keep (Load's end, the keys read and the fonts loaded or not): fontsOn,
; guPrnFast and boxOpts to REU bank COLD_BANK at COLD_KEYS, where a resumed
; session finds them (hibernate.s Resumed: its RAM brings the saved
; session's values; a font installed before a restart would not be seen,
; a file box setting changed before it not used).
Keep:   lda fontsOn
        sta FV + 20
        lda guPrnFast
        sta FV + 21
        lda boxOpts
        sta FV + 22
        lda #<(FV + 20)
        sta reuC64
        lda #>(FV + 20)
        sta reuC64+1
        lda #<COLD_KEYS
        sta reuAddr
        lda #>COLD_KEYS
        sta reuAddr+1
        lda #COLD_BANK
        sta reuAddr+2
        lda #COLD_N
        sta reuLen
        lda #0
        sta reuLen+1
        sta reuCtrl
        lda #REU_STASH
        REU_RUN
        jsr NoNote
        lda #<TEXT              ; [serials] from the same text (serials.s
        sta r2L                 ; module 126)
        lda #>TEXT
        sta r2H
        lda textEnd
        sta r3L
        lda textEnd+1
        sta r3H
        jsr OvlCall
        .byte 126, 0

; NoNote (Keep; MountAll without a home folder or an Ultimate, entry 6:
; the fresh install of Werner Weicht's report, where Keep never ran):
; no refusal noted and the file box's generation 0 in the REU.
NoNote: lda #<Zero              ; no refusal noted (serials.s, SERIALS_REFUSED:
        sta reuC64              ; after a power-on the REU holds random bytes,
        lda #>Zero              ; and the desktop's first tick asked about a
        sta reuC64+1            ; garbled class; VICE's REU starts zeroed)
        lda #<GF_GEN            ; and the file box's generation 0, which
        sta reuAddr             ; no box uses: a resumed session's box
        lda #>GF_GEN            ; reads its folder again (filebox.inc)
        sta reuAddr+1
        lda #SERIALS_BANK
        sta reuAddr+2
        lda #2
        sta reuLen
        lda #0
        sta reuLen+1
        sta reuCtrl
        lda #REU_STASH
        REU_RUN
        rts
Zero:   .byte 0, 0
        .assert GF_GEN + 1 = SERIALS_REFUSED && GF_BANK = SERIALS_BANK, error, "mount.s Keep: the generation byte just below SERIALS_REFUSED"

; Entries: the 8 entries of DBUF: each file's chains moved, then its
; entry's start and header addresses. C set: a reference out of range.
Entries:
        lda #2
        sta ent
@one:   ldx ent
        lda DBUF,x
        and #$07
        beq @next               ; (empty)
        cmp #6
        beq @next               ; (a folder: left as it is)
        lda DBUF+1,x
        sta ft
        lda DBUF+2,x
        sta fs
        lda DBUF+$16,x          ; GEOS and VLIR: the index's records
        beq @seq
        lda DBUF+$15,x
        cmp #1
        bne @seq
        jsr Vlir
        jmp @moved
@seq:   lda ft
        ldx fs
        jsr Chain
@moved: bcs @end
        ldy ent                 ; (the start track: the entry's byte 1)
        iny
        lda #>DBUF
        jsr FMove
        ldx ent
        lda DBUF+$16,x
        beq @next               ; (not GEOS: no header)
        txa
        clc
        adc #$13
        tay
        lda #>DBUF
        jsr FMove               ; (header track)
@next:  lda ent                 ; (entries at 2, 34 ... 226: the
        clc                     ; eighth's + 32 carries)
        adc #32
        sta ent
        bcc @one
        clc
@end:   rts

; Vlir: the index block ft/fs: each record's chain moved, then the
; index's own entries. C set: out of range.
Vlir:   lda ft
        ldx fs
        jsr FCheck
        bcs @end
        ldy #>IBUF
        jsr FGet
        lda #2
        sta rec
@rec:   ldx rec
        lda IBUF,x
        beq @next               ; (0/0 none, 0/$FF empty)
        pha
        lda IBUF+1,x
        tax
        pla
        jsr Chain
        bcs @end
        ldy rec
        lda #>IBUF
        jsr FMove
@next:  lda rec                 ; (entries at 2 ... 254)
        clc
        adc #2
        sta rec
        bne @rec
        lda ft
        ldx fs
        ldy #>IBUF
        jsr FPut
        clc
@end:   rts

; Chain: A/X = a chain's first block: each block's link moved (read
; before it changes). C set: a block out of range, or more blocks than
; the image holds (a loop).
Chain:  sta ct
        stx cs
        lda #0
        sta cnt
        sta cnt+1
@blk:   lda ct
        beq @end                ; (the chain's end)
        ldx cs
        jsr FCheck
        bcs @bad
        ldy #>CBUF
        jsr FGet
        lda CBUF
        pha
        lda CBUF+1
        pha
        ldy #0
        lda #>CBUF
        jsr FMove
        lda ct
        ldx cs
        ldy #>CBUF
        jsr FPut
        pla
        sta cs
        pla
        sta ct
        inc cnt
        bne @blk
        inc cnt+1
        lda cnt+1
        cmp #FONT_TRACKS
        bcc @blk
@bad:   sec
        rts
@end:   clc
        rts

        .endscope
        .segment "INIT"

; ======================================================================
; HomeSwitch (overlay module 166, MountAll after ReadSettings; INIT is
; full; it calls back into INIT, still there then): [system] home= in
; the SETTINGS.INI of the device FindHome took (drive: the first with a
; GEOULTRA folder) names another device whose GEOULTRA folder then is
; the home folder: its SETTINGS.INI read instead (slow= names started
; afresh; other keys as it sets them). That one decides too: home=first
; there, or home= naming FindHome's device (Settings' "first" or "usb0",
; chosen while the home is the other device), goes back to FindHome's
; device, read again. Without a folder on the
; named device (the stick not in) the first stays: nothing lost. One
; switch at most, no loop. The user's decision of 2026-12-17.

        .segment "OVL166"
        .scope Mod166

        jmp Switch                      ; entry 0
        jmp None                        ; entry 3 (NoHome)
        jmp QuarterOv                   ; entry 6 (FindHome)
        jmp PathCheck                   ; entry 9 (NoUci)

; None: no home folder: an empty path at REU $01:0300 and an empty mount
; table (unless a drive in it has unsaved changes: KeepDirty). After a
; power-on both are noise: FE_HOME gave 32 random bytes, and the start
; hung looking for the path's end (autoexec.s; #109).
None:   jsr KeepDirty
        bcs :+
        jsr ClearTable
        jsr StoreTable
NoPath:
:       lda #0
        sta path
        sta reuAddr
        lda #$03
        sta reuAddr+1
        jmp StashAt

; PathCheck: no Ultimate interface (off, on a firmware that cannot switch it
; on from here; or VICE): the home path in the REU stays when it is one (a
; "/" first and an end within its 64 bytes: the tests put one there), else
; it is power-on noise and becomes empty (the start hung as in #109).
PathCheck:
        lda #<path
        sta reuC64
        lda #>path
        sta reuC64+1
        lda #0
        sta reuAddr
        sta reuLen+1
        sta reuCtrl
        lda #$03
        sta reuAddr+1
        lda #SYS_BANK
        sta reuAddr+2
        lda #64
        sta reuLen
        lda #REU_FETCH
        REU_RUN
        lda path
        cmp #'/'
        bne NoPath
        ldx #63
@z:     lda path,x
        beq @ok
        dex
        bne @z
        beq NoPath
@ok:    rts

Switch: ldx homeWant
        bmi @any                        ; (none, or first)
        cpx drive
        beq @end
        lda drive
        sta homeFirst
        lda #HOME_TRIES                 ; waited for, up to 10 s: at power-on
        sta homeTries                       ; the SD card is there seconds before
@try:   ldx homeWant                    ; a stick, and an old home folder on
        jsr Read                        ; it was taken (its home=usb0 tried
        beq @read                       ; once), without the drives and the
        jsr Quarter                     ; settings (#108; the user,
        dec homeTries                       ; 2026-12-24)
        bne @try
        beq @back
@any:   lda drive                       ; the SD card's folder, and nothing
        cmp #DEV_SD                     ; says that it is the one: a stick's
        bne @end                        ; goes before it, and may come later
        sta homeFirst                       ; (5 s; the user, 2026-12-24;
        lda #HOME_TRIES / 2             ; home=sd: no wait)
        sta homeTries
@round: jsr DevList                     ; (behind a hub: listed by now?)
        ldx #0
@dev:   jsr Read
        beq @read
        ldx drive
        inx
        cpx #DEV_SD
        bne @dev
        jsr QuarterOv
        dec homeTries
        bne @round
        beq @back
@read:  lda drive                       ; a device before the one found: as
        cmp homeFirst                       ; if FindHome had found it, so the
        bcc Switch                      ; choice is the same however late it
                                        ; came (two homes naming each other)
        lda homeWant                    ; the new home's own key: first,
        cmp #HOME_FIRST                 ; or the first device by name
        beq @back                       ; (Settings there offers "usb0":
        cmp homeFirst                       ; the user's hand test of
        bne @end                        ; 2026-12-18, #74)
@back:  ldx homeFirst
        jmp Read
@end:   rts

; QuarterOv: about a quarter second (raster line 248 comes once a frame).
; When homeTries says that a second has gone by (of 10 or of 5), the
; step's text first. Destroys A, X, Y, r0-r12.
QuarterOv:
        lda homeTries
        cmp #HOME_TRIES - WAIT_SAID
        beq @say
        cmp #HOME_TRIES / 2 - WAIT_SAID
        bne @wait
@say:   lda #STEP_WAIT                  ; (startpic.s)
        jsr StartSay
@wait:  ldy #12
@frame: lda $D012
        cmp #248
        bne @frame
@past:  lda $D012
        cmp #248
        beq @past
        dey
        bne @frame
        rts

; Read: device X the home folder (its GEOULTRA folder current, its path
; stashed) and its SETTINGS.INI read; Z clear when it has no folder
; (then nothing changed but the current folder, which is none).
Read:   stx drive
        jsr HomePath
        jsr ChangeDir
        bne @end
        jsr StashHome
        lda #0
        sta slowCount
        sta guDates
        sta guHours
        lda #$FF
        sta homeWant
        lda #REU_TEXTS
        sta guLang
        lda #'.'
        sta guDecimal
        jsr ReadSettings
        lda #0                          ; (Z set: read)
@end:   rts

WAIT_SAID       = 4                     ; quarter seconds before the step's text

        .endscope

; ======================================================================
; A save of SETTINGS.INI or MOUNTS.INI that was cut short, at the cold
; start (issue #94), called back into INIT as modules 121 and 166.

        .segment "OVL172"
        .scope Mod172

        jmp TmpText                     ; entry 0 (ReadText)
        jmp Pack                        ; entry 3 (LangPack)

DOS_RENAME      = $0A

; TmpText (ReadText: the file named at path, ".INI", did not open): the
; file is written anew as .TMP, the old one deleted, the .TMP renamed
; (enginemount.s OvIni, inifile.inc IniSave); stopped before the last
; step, the whole new file is there as .TMP only. When the .INI is not
; there (any other error: nothing is done), the .TMP into TEXT, textEnd
; past its end, and renamed to its .INI; the firmware refuses that when
; the .INI does exist, so it never takes a file's place. Not taken: an
; empty .TMP, and a MOUNTS.TMP that does not end with a line's end, as
; the one OvIni writes always does (a first list cut while it was
; written: half a path, or ",tracks=1" of 16). C set: nothing read
; (path then names the .TMP). Destroys A, X, Y, r0.
TmpText:
        lda statBuf                     ; not there: "FILE DOESN'T EXIST" from
        cmp #'F'                        ; the firmware's file system ("FILE
        bne @code                       ; EXISTS" is another), or "82", "83",
        lda statBuf+5                   ; "88" (engineult.s, Statuses)
        cmp #'D'
        beq @tmp
@no:    sec
        rts
@code:  cmp #'8'
        bne @no
        lda statBuf+1
        cmp #'2'
        beq @tmp
        cmp #'3'
        beq @tmp
        cmp #'8'
        bne @no
@tmp:   ldx pathLen
        ldy #2
@ext:   lda TmpExt,y
        sta path-1,x
        dex
        dey
        bpl @ext
        jsr ReadOnce
        bcs @no
        lda textEnd                     ; empty?
        cmp #<TEXT
        bne @some
        lda textEnd+1
        cmp #>TEXT
        beq @no
@some:  lda path
        cmp #'M'
        bne @take
        lda textEnd                     ; MOUNTS.TMP: its last byte an LF
        sec
        sbc #1
        sta r0L
        lda textEnd+1
        sbc #0
        sta r0H
        ldy #0
        lda (r0),y
        cmp #10
        bne @no
@take:  lda #DOS_RENAME                 ; the .TMP's name (PathCmdX with no
        sta cmdBuf+1                    ; byte before it), a zero, the .INI's
        lda #TARGET_DOS
        sta cmdBuf
        ldy #0
@old:   lda path,y
        sta cmdBuf+2,y
        beq @new
        iny
        bne @old
@new:   ldx #0                          ; (Y: the length; the new name after
@ch:    lda path,x                      ; the zero, its extension put right)
        sta cmdBuf+3,y
        iny
        inx
        cpx pathLen
        bne @ch
        ldx #2
@ini:   lda IniExt,x
        sta cmdBuf+2,y
        dey
        dex
        bpl @ini
        lda pathLen
        asl a
        clc
        adc #3
        sta cmdLen
        jsr Simple                      ; (an error ignored: the text is
        clc                             ; read, the next start tries again)
        rts

TmpExt:         .byte "TMP"
IniExt:         .byte "INI"

; Pack (MountAll, SETTINGS.INI in TEXT, the home folder current): with
; language= another one than English and German (module 171), the file
; lang/<language>.gul (mktexts.py "pack") into the REU over the German
; texts, and guLang on them. English stays when the file is not there or
; is not whole: the table's layout and sum are compared. Another GeoUltra version's is taken: a text it lacks comes in
; English (GetText). A bad file has spoiled the German table until the next
; cold start, which brings it back from the cartridge. The key's section
; is not checked (no other has a "language"). Destroys A, X, Y, r0, r1.
PACK_NAME_MAX   = 8

Pack:   lda guLang
        cmp #REU_TEXTS
        bne @none
        lda #<TEXT
        sta r1L
        lda #>TEXT
        sta r1H
@line:  ldx #0
@char:  jsr AtEnd
        bcs @none
        jsr GetChar             ; (keeps X)
        cmp #' '                ; (the line's end: the next one is next)
        bcc @line
        ora #$20
        cmp LangKey,x
        bne @skip
        inx
        cpx #LANG_KEY
        bne @char
        beq @name
@skip:  jsr SkipLine
        jmp @line
@close: jmp CloseFile
@none:  rts
@name:  ldx #LANG_DIR - 1
@dir:   lda LangDir,x
        sta path,x
        dex
        bpl @dir
        ldx #LANG_DIR
@copy:  jsr GetChar             ; (0 at the text's end; letters only: no
        ora #$20                ; other folder's file)
        cmp #'a'
        bcc @named
        cmp #'z' + 1
        bcs @named
        sta path,x
        inx
        cpx #LANG_DIR + PACK_NAME_MAX
        bne @copy
@named: ldy #0
@ext:   lda PackExt,y
        sta path,x
        inx
        iny
        cpy #PACK_EXT
        bne @ext
        lda #$01
        jsr OpenFile
        bne @none
        lda #DRV_NATIVE         ; its size in SCRATCH (whole pages, below 64 KB)
        sta type
        jsr ImageSize
        lda SCRATCH+1
        sta pages
        beq @close
        lda SCRATCH
        ora SCRATCH+2
        ora SCRATCH+3
        bne @close
        ldx #9
        sta cmdBuf+2            ; (0)
@zero:  sta cmdBuf,x            ; LOAD_REU: to the bank's start, its size
        dex
        cpx #2
        bne @zero
        lda #REU_TEXTS_DE
        sta cmdBuf+4
        lda pages
        sta cmdBuf+7            ; (cmdBuf: TARGET_DOS, as ImageSize left it)
        lda #DOS_LOAD_REU
        sta cmdBuf+1
        lda #10
        sta cmdLen
        jsr Simple
        php
        jsr CloseFile
        plp
        bne @bad
        lda #0                  ; the first page: the header
        sta page
        jsr Page
        lda SCRATCH+4
        cmp #PACK_LAYOUT
        bne @bad
        lda SCRATCH+$12         ; the sum of its bytes from the index on
        sta r1L
        lda SCRATCH+$13
        sta r1H
        ldy #PACK_INDEX
        ldx #0
        txa
@sum:   clc                     ; X/A: the sum, high and low
        adc SCRATCH,y
        bcc :+
        inx
:       iny
        bne @sum
        inc page
        ldy page
        cpy pages
        beq @compare
        pha
        jsr Page                ; (Y = 0; keeps X)
        pla
        jmp @sum
@compare:
        cmp r1L
        bne @bad
        cpx r1H
        bne @bad
        lda #REU_TEXTS_DE
        sta guLang
@bad:   rts

; Page: SCRATCH = the bank's page `page`. Y = 0; destroys A.
Page:   lda #<SCRATCH
        sta reuC64
        lda #>SCRATCH
        sta reuC64+1
        lda page
        sta reuAddr+1
        lda #REU_TEXTS_DE
        sta reuAddr+2
        ldy #0
        sty reuAddr
        sty reuLen
        sty reuCtrl
        lda #1
        sta reuLen+1
        lda #REU_FETCH
        REU_RUN
        ldy #0
        rts

LangKey:        .byte "language="
LANG_KEY        = * - LangKey
LangDir:        .byte "lang/"
LANG_DIR        = * - LangDir
PackExt:        .byte ".gul", 0
PACK_EXT        = * - PackExt
pages:          .res 1
page:           .res 1

        .endscope

        .segment "INIT"

; ======================================================================
; SysKeys (overlay module 171, ReadSettings; INIT is full): [system]'s
; keys for GeoUltra's language, dates and numbers, Y2K and CHARSET (#33; docs/design/
; LOCALISATION.md, the user's decisions of 2026-12-23): A = the key's
; first letter (upper case), r1 the text after it. A match sets its byte
; (Table); an unknown value or key leaves the default. Destroys A, X, Y, r2; r1 may move within the line.

        .segment "OVL171"
        .scope Mod171

        jmp Find                        ; entry 0
        jmp First                       ; entry 3 (DevFirst)
        jmp List                        ; entry 6 (DevList)
        jmp Want                        ; entry 9 (HomeDev)

Find:   sta letter
        ldx #0
@key:   lda Table,x
        beq @end
        cmp letter
        bne @past
        lda r1L                         ; (for the next try)
        pha
        lda r1H
        pha
@char:  inx
        lda Table,x
        beq @found
        jsr GetChar                     ; (keeps X, as for Match)
        cmp #'a'
        bcc :+
        and #$DF
:       cmp Table,x
        beq @char
        pla
        sta r1H
        pla
        sta r1L
@past:  inx                             ; to the key's zero, over its three
        lda Table,x                     ; bytes
        bne @past
        inx
        inx
        inx
        inx
        bne @key
@found: pla
        pla
        lda Table + 1,x                 ; the byte's address, its value
        sta r2L
        lda Table + 2,x
        sta r2H
        lda Table + 3,x
        ldy #0
        sta (r2),y
@end:   rts

Table:  .byte "LANGUAGE=DE", 0
        .word guLang
        .byte REU_TEXTS_DE
        .byte "DATES=DOT", 0
        .word guDates
        .byte 1
        .byte "DATES=ISO", 0
        .word guDates
        .byte 2
        .byte "DATES=US", 0
        .word guDates
        .byte 3
        .byte "HOURS=12", 0
        .word guHours
        .byte $80
        .byte "DECIMAL=COMMA", 0
        .word guDecimal
        .byte ','
        .byte "Y2K=OFF", 0              ; no century correction (y2k.s, issue
        .word y2kOff                    ; #10; on without the key)
        .byte $80
        .byte "CHARSET=DE", 0           ; the German character set for programs
        .word nationality               ; (#32), as German GEOS sets it; the
        .byte 1                         ; font and keyboard follow it
        .byte 0
        .assert * - Table < 256, error, "SysKeys: the table"
letter: .byte 0

; The devices FindHome and HomeSwitch look at (DEVS): usb0 to usb2 always,
; asked for by name as ever; then other USB devices, in the order they were
; seen; the SD card last, for a stick goes before it. A device keeps its
; place, so one that appears late moves no other.

; First: DEVS with usb0 to usb2 and the SD card. Destroys A, X, Y.
First:  ldy #'0'
        ldx #0
@slot:  lda #'/'
        sta DEVS,x
        sta DEVS+5,x
        lda #'U'
        sta DEVS+1,x
        lda #'S'
        sta DEVS+2,x
        lda #'B'
        sta DEVS+3,x
        tya
        cpx #3 * DEV_LEN
        bcc :+
        lda #DEV_FREE
:       sta DEVS+4,x
        lda #0
        sta DEVS+6,x
        iny
        txa
        clc
        adc #DEV_LEN
        tax
        cpx #DEV_SD * DEV_LEN
        bcc @slot
        ldx #4
@sd:    lda SdName,x
        sta DEVS + DEV_SD * DEV_LEN,x
        dex
        bpl @sd
        rts
SdName: .byte "/SD/", 0

; List: the USB devices the Ultimate's own root lists added to DEVS (as the
; file engine lists them: engineult.s, OvRoot; one packet an entry, an
; attribute byte and the name, as its OvList has it). Without an answer
; nothing changes. Destroys A, X, Y, r0, r1, path, SCRATCH.
List:   lda #'/'
        sta path
        lda #0
        sta path+1
        jsr ChangeDir
        bne @end
        lda #0                          ; (no path in the next two)
        sta path
        lda #DOS_OPENDIR
        jsr PathCmd
        bne @end
        lda #DOS_READDIR                ; (the rest of the command, its length
        sta cmdBuf+1                    ; and dataEnd as PathCmd left them)
        jsr UciSend
@packet:
        lda #<SCRATCH
        sta r0L
        lda #>SCRATCH
        sta r0H
        sta r1H
        jsr UciData
        lda #0
        tay
        sta (r0),y
        lda #<(SCRATCH + 1)
        sta r1L
        jsr Add
        lda uciCtrl                     ; "data more": the next after an ack
        and #$30
        cmp #$30
        bne @last
        jsr UciAccept
        jmp @packet
@last:  jsr UciStatus
        jmp UciAccept
@end:   rts

; Want (r1 at the value of home=): homeWant = a device's place in DEVS
; ("usb0", "usb12", "sd"; one not seen yet gets a place, for its stick may
; come late), HOME_FIRST for "first"; anything else: as without the key.
; The user's decision of 2026-12-17 (Bruce Thomas's two sticks; module 166
; acts on it).
Want:   ldy #0
        lda (r1),y
        and #$DF
        ldx #HOME_FIRST
        cmp #'F'
        beq @set
        ldx #DEV_SD
        cmp #'S'
        beq @set
        jsr Add
        bcs @end
@set:   stx homeWant
@end:   rts

; Add: a device's name at (r1), either case, ending at a character below
; "0": X = its place in DEVS, a new one when it has none. C set: not "usb"
; and a digit, or no place left. Destroys A, Y.
Add:    ldy #0
        jsr Char
        cmp #'U'
        bne @no
        ldy #3
        jsr Char
        cmp #'0'
        bcc @no
        cmp #'9' + 1
        bcs @no
        ldx #0
@slot:  stx at
        ldy #0
@same:  jsr Char
        cmp DEVS+1,x
        bne @other
        inx
        iny
        cmp #'/'
        bne @same
@found: lda at                          ; its place: at / DEV_LEN
        ldx #$FF
        sec
:       inx
        sbc #DEV_LEN
        bcs :-
        clc
        rts
@other: ldx at
        lda DEVS+4,x
        cmp #DEV_FREE
        beq @new
        txa
        clc
        adc #DEV_LEN
        tax
        cpx #DEV_SD * DEV_LEN
        bcc @slot
@no:    sec
        rts
@new:   ldy #0
@put:   jsr Char
        sta DEVS+1,x
        inx
        iny
        cmp #'/'
        bne @put
        lda #0
        sta DEVS+1,x
        beq @found
DEV_NAME        = 8                     ; "USB123L1": the home folder's path is
        .assert DEV_NAME + 4 <= DEV_LEN, error, "Add: DEV_LEN" ; built into short buffers

; Char: A = the character at (r1) + Y, a letter in upper case; "/" for one
; below "0", and past the longest name (cut off: a folder that is not there).
Char:   lda (r1),y
        cpy #DEV_NAME
        bcs @cut
        cmp #'0'
        bcs :+
@cut:   lda #'/'
:       cmp #'a'
        bcc :+
        and #$DF
:       rts
at:     .byte 0

        .endscope
