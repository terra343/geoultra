; Wheels mode (docs/design/WHEELS.md): programs written for Wheels 64 that
; GeoUltra can run, listed by permanent name in WList, see the parts of
; Wheels that they use where they look for them; all others keep seeing GEOS
; 2.0. The first: Todd Elliott's geoPublish 1.1, which tests $C00F >= $41 and
; the disk driver's version ($904F) >= $52 and takes 128 KB of REU through
; Wheels' extended kernal (its source, gpbinit.a: GetNewKernal, GetRAMBam,
; RamBlkAlloc, PutRAMBam, FreeRAMBlock, RstrKernal). C64 only.
;
; Modules: 192 WheelsFor (the mode on or off, OvAppGate, at every program's
; start; OpenDirectory too), 189 the gate ($9D80 GetNewKernal, $9D83 RstrKernal), 190 the
; extended kernal's group 0 (linked at $5000), 191 the colour routines and
; directory calls. The gate is in the overlay slot whenever the program itself
; runs: StartAppl loads wheelsMod, and OvlCall brings back what was there.
; 193: a file list from the program's own search (DBGETFILES with bit 7 of r7L).
; Resident for all of it: wheelsMod and one call in load.s.
;
; The entries $C2D7-$C321 are put over the pointer's picture (data.s; it is only
; compared with, irq.s PtrCopy) while the mode is on; the bytes they cover are
; in REU bank 1 meanwhile (ENTRY_KEEP). Each task's memory keeps its own mode.
; Everything the entries do is a call of WGate, resident among them: module
; 191 finds in the return address which entry it was. So they also work while
; another module is in the slot (a dialogue's own routine).
; Wheels' addresses in the disk driver: reudrv.s wheels1-4.
; Own design and code (proof of concept of 2026-12-08, issue #30), written from
; the HG2G2022 descriptions (docs/reference/GEOS_API_REFERENCE.md, "Wheels 4.4
; additions") and geoPublish 1.1's calls; no Wheels code was read.

        .include "geos.inc"
        .include "hw.inc"
        .include "filebox.inc"

.if MACHINE = 64
        .import DoRAMOp, SysRAMOp, OvlCall, MoveData, Trap, folderT, folderS
        .import progColours, version, wheels1, wheels2, wheels3, wheels4, pointerPic, PtrCmp
        .import gfCls, gfName, gfEnt, gfFound, GfInsert
        .export WheelsFor, wheelsMod

OpenDisk        = $C2A1         ; (jump table)
GEOS_VERSION    = $20           ; GEOS 2.0
WHEELS_VERSION  = $41           ; Wheels 64 4.1: what geoPublish 1.1 tests
WHEELS_DRIVER   = $52           ; its test of the driver's version
FOR_MOD         = 192           ; (this file's modules)
GATE_MOD        = 189
GROUP_MOD       = 190
COL_MOD         = 191
NO_MODULE       = $FF           ; (overlay.s)
SYS_BANK        = 1
ENTRY_KEEP      = $E990         ; REU bank 1: what the entries cover (ARCHITECTURE.md)
GROUP_REU       = $020000 + GROUP_MOD * $0200 ; (overlay.s OVL_REU, OVL_STRIDE)
GROUP_LEN       = $01F0
GROUP_AT        = $5000         ; where Wheels' groups run
GROUP_SIZE      = $1000         ; $5000-$5FFF: the program's bytes kept
SAVE_AT         = $0000         ; ... at the last legacy bank's start
BAM_AT          = $1000         ; reuBAM there, after them
BAM_MAX         = 64            ; banks in the map (4 MB)
W_TOP           = $51FF         ; while group 0 is in: a bank + 1 is below this
W_REUBAM        = $5200         ; reuBAM's copy and the workspace (after its
W_PART          = W_REUBAM + BAM_MAX ; code), with the partitions between
W_RBAM          = W_PART + PARTS * PART_LEN ; them (kept with reuBAM)
PARTS           = 8             ; partitions; of each: its ID, first bank,
PART_LEN        = 20            ; banks (0: free), name (16 and a 0)
PART_ID         = W_PART
PART_BANK       = W_PART + 1
PART_SIZE       = W_PART + 2
PART_NAME       = W_PART + 3
KEPT_LEN        = BAM_MAX + PARTS * PART_LEN
        .assert KEPT_LEN < $0100, error, "wheels.s: BamArea takes less than a page"
STUBS           = 16            ; another group: its first entries
GROUP_DIRS      = 5             ; partitions and directories: no-ops here
DESK_DRIVE      = $8868         ; Wheels: the desktop's drive, partition,
                                ; type (from PostPrint's use; GEOS 2.0
                                ; leaves $8868-$886A unused)
APP_DB_COLOR    = $9FE2         ; Wheels' appDBColor, $9FE2-$9FE4: in the
                                ; overlay scratch, where no module may use
                                ; them (spool.s dataP moved for it)
MATRIX_W        = 40
MATRIX_H        = 25
INSUFF_SPACE    = 3             ; GEOS errors (HG2G)
FULL_DIRECTORY  = 4
BAD_BAM         = 6
STRUCT_MISMATCH = 10
DIR_81          = 40            ; a 1581's directory track
NO_MAP          = $FE           ; wGroup: no GetNewKernal yet
NO_GROUP        = $FF           ; none brought in
        .assert W_RBAM + BAM_MAX <= GROUP_AT + GROUP_SIZE, error, "wheels.s: the map past $5FFF"
        .assert GROUP_AT + GROUP_LEN <= W_TOP, error, "wheels.s: group 0's code over the map"

        .segment "KCODE"

wheelsMod:      .byte NO_MODULE ; the module that StartAppl leaves in the slot

; ----------------------------------------------------------------------
; Module 192: the mode on or off; OpenDirectory

        .segment "OVL192"
        .scope Mod192

        jmp OvWheels            ; (entry 0)
        jmp OpenDirectory       ; (entry 3: module 191's stub)

; OvWheels (entry 0; OvAppGate, sysdrive.s, a program about to start, its
; header in fileHeader, r9 its directory entry): Wheels mode for a listed
; program, else off.
; Destroys A, X, Y, r0-r3 (OvAppGate keeps r0-r15).
OvWheels:
        ldx #0
@name:  lda WList,x             ; (an empty name: the list's end)
        beq Off
        ldy #0
@char:  lda WList,x
        beq @size               ; the whole name matched
        cmp fileHeader + O_GHFNAME,y
        bne @skip
        inx
        iny
        bne @char
@skip:  lda WList,x             ; to the next name
        beq @next
        inx
        bne @skip
@next:  inx                     ; past the name's 0 and the size
        inx
        inx
        bne @name

@size:  ldy #OFF_SIZE           ; not smaller than the version that needs it?
        lda (r9),y
        cmp WList + 1,x
        iny
        lda (r9),y
        sbc WList + 2,x
        bcs On

Off:    lda version             ; (most starts end here)
        cmp #WHEELS_VERSION
        bne @end
        ldy #REU_FETCH          ; the pointer's picture back
        jsr Keep
        lda #GEOS_VERSION
        sta version
        lda #0
        sta wheels1
        lda sysRAMFlg           ; MoveData by REU DMA again (init.s)
        ora #$80
        sta sysRAMFlg
        lda #NO_MODULE
        sta wheelsMod
        lda #<pointerPic        ; the design is there to compare with again
        ldx #>pointerPic
        jmp SetCmp
@end:   rts

On:     lda version             ; (from one such program to the next: the
        cmp #WHEELS_VERSION     ; entries are there, the picture is kept)
        beq :+
        ldy #REU_STASH
        jsr Keep
:       ldx #ENTRIES_LEN - 1
@entry: lda Entries,x
        sta ENTRIES_AT,x
        dex
        bpl @entry
        ldx #DRV_LEN - 1        ; the driver's: its version, two entries,
@drv:   lda DrvBytes,x          ; and GetHeadTS (as the second of them)
        sta wheels1,x
        dex
        bpl @drv
        ldx #2
@head:  lda DrvBytes + 1,x
        sta wheels2,x
        dex
        bpl @head
        inx                     ; cableType: 0, no parallel cable
        stx wheels3
        lda #WHEELS_VERSION
        sta version
        lda #GATE_MOD
        sta wheelsMod
        lda sysRAMFlg           ; MoveData by the CPU: through the REU it
        and #$7F                ; uses legacy bank 0 from $0000, where
        sta sysRAMFlg           ; PostPrint keeps its modules (Wheels does
                                ; not; reu.s MoveData)
        lda curDrive            ; Wheels' desktop place (drive, partition,
        sta DESK_DRIVE          ; type), which PostPrint saves and puts
        lda #0                  ; back with SetDevice and OpenRoot: the
        sta DESK_DRIVE+1        ; program's drive (left 0, SetDevice(0)
        lda curType             ; gave drive B drive C's name)
        sta DESK_DRIVE+2
        lda progColours         ; appDBColor and the two after it: the
        ldx #2                  ; programs' colours (PostPrint reads them
@colour:                        ; for its dialogues)
        sta APP_DB_COLOR,x
        dex
        bpl @colour
        lda #<mousePicData      ; the entries cover the design: a program
        ldx #>mousePicData      ; that left mousePicData as the pointer has
                                ; the design in it (on into SetCmp)

; SetCmp: irq.s PtrCopy tells the design (its own hot spot) from a program's
; picture (top left) by comparing with the bytes at A/X. Its code lies under
; the I/O area. Destroys A, Y.
SetCmp: php
        sei
        ldy CPU_PORT
        pha
        lda #RAM_ALL
        sta CPU_PORT
        pla
        sta PtrCmp + 1
        stx PtrCmp + 2
        sty CPU_PORT
        plp
        rts

; Keep: Y = REU command: the bytes under the entries to ENTRY_KEEP or back.
Keep:   lda #<ENTRIES_AT
        sta r0L
        lda #>ENTRIES_AT
        sta r0H
        lda #<ENTRY_KEEP
        sta r1L
        lda #>ENTRY_KEEP
        sta r1H
        lda #ENTRIES_LEN
        sta r2L
        lda #0
        sta r2H
        lda #SYS_BANK
        sta r3L
        jmp SysRAMOp

; OpenDirectory: r1 = a folder's header (as GetHeadTS gives it): it
; becomes the current folder, then OpenDisk (Wheels: "basically the same
; thing as OpenDisk"; the disk name in DrXCurDkNm too: with GetDirHead
; only, PostPrint's restore left drive B named after drive C). X = error;
; then, also when the block is no folder's header, the drive is in the
; folder it was in.
; Track 0 is no folder: the root (PostPrint puts back 0/0 for a drive it
; never asked with GetHeadTS; Wheels opens a 1581's root then). So are a 1541's
; and 1571's only directory (18/0), and 40/0 and every other sector than 0
; on a 1581 (GeoUltra's root is 1/1 on all of them).
OpenDirectory:
        ldx curDrive
        lda folderT-8,x         ; (on the stack: OpenDisk calls overlays,
        pha                     ; this module's bytes are lost then)
        lda folderS-8,x
        pha
        ldy r1L
        beq @root
        lda driveType-8,x
        and #$0F
        cmp #DRV_NATIVE
        beq @take
        cmp #DRV_1581
        bne @root
        lda r1H
        bne @root
        cpy #DIR_81
        bne @take
@root:  lda #1
        sta r1L
        sta r1H
@take:  jsr SetFolder
        txa
        bne @back
        ldx curDrive            ; a folder's header? $02: "H" in a native
        ldy folderT-8,x         ; image, "D" in a 1581's; the root is not
        dey                     ; looked at (1/1)
        bne @look
        ldy folderS-8,x
        dey
        beq @good
@look:  ldy #'H'
        lda driveType-8,x
        and #$0F
        cmp #DRV_NATIVE
        beq :+
        ldy #'D'
:       cpy curDirHead + 2
        beq @good
        lda #STRUCT_MISMATCH
@back:  tay                     ; the error, over the way back
        pla
        sta r1H
        pla
        sta r1L
        tya
        pha
        jsr SetFolder
        pla
        tax
        rts
@good:  pla
        pla
        ldx #0
        rts

; SetFolder: r1 the current drive's folder, and OpenDisk. X = error.
SetFolder:
        ldx curDrive
        lda r1L
        sta folderT-8,x
        lda r1H
        sta folderS-8,x
        jmp OpenDisk

; Programs run in Wheels mode: their permanent names' start, a 0, and their
; smallest size in blocks. geoPublish 1.1 (Todd Elliott, for Wheels) has the
; same header as BSW's 1.0, which needs nothing of Wheels and crashed once in
; this mode (HANDTESTS.md, W1): 420 blocks, against 398 (English) and 399
; (German) of 1.0.
WList:  .byte "geoPublish", 0
        .word 410
        .byte "PP II ", 0       ; PostPrint II B4.0 ("PP II       B4.0")
        .word 0
        .byte 0

DrvBytes:
        .byte WHEELS_DRIVER     ; $904F
        jsr WGate               ; $9050 OpenRoot, $9063 GetHeadTS
        jsr WGate               ; $9053 OpenDirectory
DRV_LEN = * - DrvBytes

; GEOS 128's jump table entries from $C2D7 (HG2G2022), as Wheels 64 has
; them: the mouse and 80-column ones do nothing on the C64, NormalizeX
; and MoveBData (front RAM only: MoveData) work, the back-RAM and
; 128 colour ones trap. Then Wheels 64's colour entries (Wheels 4.4). Seven
; between them are not known: the first one's place holds WGate.
Entries:
ENTRIES_AT      = $C2D7
        rts                     ; $C2D7 TempHideMouse (also WGate's way out)
        .byte 0, 0
        rts                     ; $C2DA SetMsePic
        .byte 0, 0
        rts                     ; $C2DD SetNewMode
        .byte 0, 0
        jsr WGate               ; $C2E0 NormalizeX
        jmp MoveData            ; $C2E3 MoveBData
        jsr Trap                ; $C2E6 SwapBData
        jsr Trap                ; $C2E9 VerifyBData
        jsr Trap                ; $C2EC DoBOp
        rts                     ; $C2EF AccessCache (Wheels 4.4: no function)
        .byte NO_MAP, 0         ; ($C2F0: wGroup)
        rts                     ; $C2F2 HideOnlyMouse
        .byte 0, 0
        rts                     ; $C2F5 SetColorMode
        .byte 0, 0
        jsr Trap                ; $C2F8 ColorCard
        jsr Trap                ; $C2FB ColorRectangle (GEOS 128's)
        jsr OvlCall             ; $C2FE WGate
        .byte COL_MOD, 0, 0
        .repeat 5
        jsr Trap                ; $C304-$C310
        .endrepeat
        jsr WGate               ; $C313 ColorRectangle
        jsr Trap                ; $C316 i_ColorRectangle (not there)
        jsr WGate               ; $C319 SaveColor
        jsr WGate               ; $C31C RstrColor
        jsr WGate               ; $C31F ConvToCards
ENTRIES_LEN     = * - Entries
        .assert ENTRIES_LEN = $C322 - ENTRIES_AT, error, "wheels.s: the entries' length"
        .endscope

WGate           = $C2FE
wGroup          = $C2F0         ; the group GetNewKernal brought in, NO_GROUP
                                ; or NO_MAP; not in the slot, whose bytes
                                ; come back new after calls
WayOut          = $C2D7         ; an rts

; WheelsFor: OvAppGate's stub.
        .segment "OVL15"
WheelsFor:
        jsr OvlCall
        .byte FOR_MOD, 0

; ----------------------------------------------------------------------
; Module 189, in the slot at $9D80 while the program runs

        .segment "OVL189"

        jmp GetNewKernal        ; $9D80 (Wheels), entry 0
        jmp RstrKernal          ; $9D83 (Wheels), entry 3

; GetNewKernal: A = group (bits 0-5) | RUNFLAG (bit 6). The program's
; $5000-$5FFF kept, the group brought in there. RUNFLAG set: it stays
; until RstrKernal; clear: its first routine is run, then RstrKernal.
; r0-r15 kept (geoPublish sets r2L and r3L, r6 before the call).
GetNewKernal:
        pha
        ldx #7                  ; r0-r3 (DoRAMOp's) kept on the stack
@save:  lda r0L,x
        pha
        dex
        bpl @save
        ldy #REU_STASH
        jsr AppArea
        lda wGroup              ; the program's first call: a fresh map (now,
        cmp #NO_MAP             ; as its REU was lent after OvAppGate, lend.s)
        bne :+
        jsr NewMap
:       tsx
        lda $0109,x             ; the group byte (under the 8 saved bytes)
        and #$3F
        sta wGroup
        bne @stubs
        lda #<GROUP_AT          ; group 0: module 190
        sta r0L
        lda #>GROUP_AT
        sta r0H
        lda #<GROUP_REU
        sta r1L
        lda #>GROUP_REU
        sta r1H
        lda #<GROUP_LEN
        sta r2L
        lda #>GROUP_LEN
        sta r2H
        lda #^GROUP_REU
        sta r3L
        ldy #REU_FETCH
        jsr SysRAMOp
        ldy #REU_FETCH          ; reuBAM, and rBAM as it
        jsr BamArea
        ldx #BAM_MAX - 1
@copy:  lda W_REUBAM,x
        sta W_RBAM,x
        dex
        bpl @copy
        lda ramExpSize          ; the banks that the map knows
        cmp #BAM_MAX + 1
        bcc :+
        lda #BAM_MAX + 1
:       sta W_TOP
        bne @regs               ; (always)
@stubs: ldy #DEV_NOT_FOUND      ; another group: ldx #error, rts in each
        cmp #GROUP_DIRS         ; entry (partitions and directories: X = 0,
        bne :+                  ; nothing changed: GoPartition with the
        ldy #0                  ; partition GetHeadTS gave, ChDiskDirectory)
:       ldx #0
@stub:  lda #$A2                ; ldx #
        sta GROUP_AT,x
        tya
        sta GROUP_AT+1,x
        lda #$60                ; rts
        sta GROUP_AT+2,x
        inx
        inx
        inx
        cpx #STUBS * 3
        bne @stub
@regs:  ldx #0
@back:  pla
        sta r0L,x
        inx
        cpx #8
        bne @back
        pla
        and #$40                ; RUNFLAG
        bne @end
        jsr GROUP_AT            ; its first routine, then swapped back
        php
        pha
        jsr RstrKernal          ; (keeps X, Y)
        pla
        plp
@end:   rts

; RstrKernal: the bank map made permanent (group 0) and the program's
; $5000-$5FFF back. Destroys A; X, Y and r0-r15 kept.
RstrKernal:
        lda wGroup
        cmp #NO_MAP
        bcs @end                ; (none brought in: NO_MAP, NO_GROUP)
        txa
        pha
        tya
        pha
        ldx #7
@save:  lda r0L,x
        pha
        dex
        bpl @save
        lda wGroup
        bne @app
        ldy #REU_STASH
        jsr BamArea
@app:   ldy #REU_FETCH
        jsr AppArea
        lda #NO_GROUP
        sta wGroup
        ldx #0
@back:  pla
        sta r0L,x
        inx
        cpx #8
        bne @back
        pla
        tay
        pla
        tax
@end:   rts

; AppArea / BamArea: Y = REU command for $5000-$5FFF <-> SAVE_AT, or
; W_REUBAM <-> BAM_AT, in the last legacy bank. Destroys A, X, Y, r0-r3.
AppArea:
        lda #<GROUP_AT
        sta r0L
        lda #>GROUP_AT
        sta r0H
        lda #<SAVE_AT
        sta r1L
        lda #>SAVE_AT
        sta r1H
        lda #<GROUP_SIZE
        sta r2L
        lda #>GROUP_SIZE
        bne Last                ; (always)
BamArea:
        lda #<W_REUBAM
        sta r0L
        lda #>W_REUBAM
        sta r0H
        lda #<BAM_AT
        sta r1L
        lda #>BAM_AT
        sta r1H
        lda #KEPT_LEN
        sta r2L
        lda #0
Last:   sta r2H
        ldx ramExpSize
        dex
        stx r3L
        jmp DoRAMOp

; NewMap: a program's fresh bank map, made at W_REUBAM: bank 0 and the last
; one in use, the others free, no partitions; kept (BamArea). Destroys A, X, Y, r0-r3.
NewMap: ldx #BAM_MAX - 1
@bank:  ldy #$FF                ; in use: bank 0, the last, past the end
        txa
        beq @set
        clc
        adc #1
        cmp ramExpSize
        bcs @set
        ldy #0                  ; free
@set:   tya
        sta W_REUBAM,x
        dex
        bpl @bank
        lda #0
        ldx #PARTS * PART_LEN
@part:  sta W_PART - 1,x
        dex
        bne @part
        ldy #REU_STASH
        jmp BamArea

; ----------------------------------------------------------------------
; Module 190: Wheels' extended kernal group 0, linked at $5000 (fetched
; there by GetNewKernal, never run in the slot). The bank map at
; W_REUBAM (reuBAM) and W_RBAM (rBAM); a bank's byte 0 is free.

        .segment "OVL190"

        jmp GetRAMBam           ; $5000
        jmp PutRAMBam           ; $5003
        jmp AllocAllRAM         ; $5006
        jmp AllocRAMBlock       ; $5009
        jmp FreeRAMBlock        ; $500C
        jmp GetRAMInfo          ; $500F
        jmp RamBlkAlloc         ; $5012
        ldx #DEV_NOT_FOUND      ; $5015 RemoveDrive: no RAM drives here
        rts
        jmp SvRamDevice         ; $5018
        jmp DelRamDevice        ; $501B
        jmp RamDevInfo          ; $501E
        .assert * = $5021, error, "wheels.s: group 0's entries moved"

; GetRAMBam: rBAM = reuBAM. Destroys A, Y.
GetRAMBam:
        ldy #BAM_MAX - 1
@c:     lda W_REUBAM,y
        sta W_RBAM,y
        dey
        bpl @c
        rts

; PutRAMBam: reuBAM = rBAM (permanent at RstrKernal). Destroys A; Y kept
; (Wheels destroys it; geoPublish 1.1 stores it as SvRamDevice's partition).
PutRAMBam:
        tya
        pha
        ldy #BAM_MAX - 1
@c:     lda W_RBAM,y
        sta W_REUBAM,y
        dey
        bpl @c
        pla
        tay
        rts

; AllocAllRAM: every bank in use in rBAM. Destroys A, Y.
AllocAllRAM:
        lda #$FF
        ldy #BAM_MAX - 1
@c:     sta W_RBAM,y
        dey
        bpl @c
        rts

; AllocRAMBlock: r6L = bank (1 to W_TOP - 2) marked in use. X =
; error (BAD_BAM: not valid, or in use already). Destroys A, X, Y.
AllocRAMBlock:
        jsr Valid
        bcs @end
        lda W_RBAM,y
        bne Bad
        lda #$FF
        sta W_RBAM,y
        ldx #0
@end:   rts

; FreeRAMBlock: r6L = bank marked free. X = error (BAD_BAM: not valid,
; or free already). Destroys A, Y.
FreeRAMBlock:
        jsr Valid
        bcs @end
        lda W_RBAM,y
        beq Bad
        lda #0
        sta W_RBAM,y
        ldx #0
@end:   rts

; Valid: C clear and Y = r6L when it is 1 to W_TOP - 2; else C set
; and X = BAD_BAM.
Valid:  ldy r6L
        beq BadC
        tya
        sec                     ; r6L + 1 below ramExpSize (and r6L not
        adc #0                  ; $FF)
        bcs BadC
        cmp W_TOP
        bcs BadC
        clc
        rts
BadC:   sec
Bad:    ldx #BAD_BAM
        rts

; GetRAMInfo: r2L = the longest run of free banks, r3L its first bank,
; r4H the free banks (rBAM unchanged). Destroys A, X, Y, r6.
GetRAMInfo:
        lda #0
        sta r2L
        sta r3L
        sta r4H
        sta r6H                 ; the run being counted
        ldy #1
@bank:  tya                     ; banks 1 to W_TOP - 2
        clc
        adc #1
        cmp W_TOP
        bcs @end
        lda W_RBAM,y
        bne @used
        inc r4H
        lda r6H
        bne :+
        sty r6L                 ; a run starts
:       inc r6H
        lda r6H
        cmp r2L
        bcc @next
        beq @next
        sta r2L
        lda r6L
        sta r3L
        bcs @next               ; (always: C set from the compare)
@used:  lda #0
        sta r6H
@next:  iny
        bne @bank
@end:   ldx #0
        rts

; RamBlkAlloc: r2L = banks wanted, contiguous, from bank r3L on (0: from
; the first). X = error (INSUFF_SPACE), r3L = the first bank; marked in
; rBAM. Destroys A, Y, r6.
RamBlkAlloc:
        lda r2L
        beq @full
        lda r3L
        bne :+
        lda #1                  ; (bank 0 is the kernal's)
:       sta r6L                 ; the run tried
@try:   lda r6L
        clc
        adc r2L
        bcs @full
        sta r6H                 ; one past its end: at most the last bank
        cmp W_TOP
        bcs @full
        ldy r6L
@chk:   lda W_RBAM,y
        bne @past
        iny
        cpy r6H
        bne @chk
        ldy r6L                 ; all free: in use now
        lda #$FF
@mark:  sta W_RBAM,y
        iny
        cpy r6H
        bne @mark
        lda r6L
        sta r3L
        ldx #0
        rts
@past:  iny                     ; on after the bank in use
        sty r6L
        jmp @try
@full:  ldx #INSUFF_SPACE
        rts

; Partitions: banks with a number and a name, which a program finds again
; (geoPublish 1.1: two banks, ID $11). They last as long as the program's
; borrowed REU: until the next program starts.

; Part: Y = partition 1-8: X = its place in the table; C set: no such
; number. Y kept, destroys A.
Part:   cpy #PARTS + 1
        bcs @end
        tya
        beq @bad
        clc                     ; (one less, the borrow's place)
        sbc #0
        asl a                   ; * 20
        asl a
        sta partN
        asl a
        asl a
        clc                     ; (at most 140: C stays clear)
        adc partN
        tax
        clc
        rts
@bad:   sec
@end:   rts
partN:  .byte 0
partX:  .byte 0

; RamDevInfo: Y = partition: r2L = its banks (0: free), r3L the first, r7L
; its ID, r1 = its name (while the group is in). Destroys A.
RamDevInfo:
        stx partX
        jsr Part
        bcs @none
        lda PART_SIZE,x
        sta r2L
        lda PART_BANK,x
        sta r3L
        lda PART_ID,x
        sta r7L
        txa
        clc
        adc #<PART_NAME
        sta r1L
        lda #>PART_NAME
        adc #0
        sta r1H
        ldx partX
        rts
@none:  lda #0
        sta r2L
        sta r3L
        sta r7L
        lda #<NoName
        sta r1L
        lda #>NoName
        sta r1H
        ldx partX
        rts
NoName: .byte 0

; SvRamDevice: partition Y (0: the first free one) of r2L banks from r3L on
; (0: from the first) with ID r7L and the name at r0. X = error
; (FULL_DIRECTORY: none free or in use, INSUFF_SPACE); Y = the partition, r3L
; its first bank. Both maps changed. Destroys A, r6.
SvRamDevice:
        tya
        bne @this
@free:  iny
        jsr Part
        bcs @full
        lda PART_SIZE,x
        bne @free
        beq @take
@this:  jsr Part
        bcs @full
        lda PART_SIZE,x
        bne @full
@take:  tya
        pha
        stx partX
        jsr GetRAMBam
        jsr RamBlkAlloc
        txa
        bne @back
        ldx partX
        lda r7L
        sta PART_ID,x
        lda r3L
        sta PART_BANK,x
        lda r2L
        sta PART_SIZE,x
        ldy #0
@name:  lda (r0),y
        sta PART_NAME,x
        beq @put
        inx
        iny
        cpy #16
        bne @name
        lda #0
        sta PART_NAME,x
@put:   jsr PutRAMBam
        ldx #0
@back:  pla
        tay
        rts
@full:  ldx #FULL_DIRECTORY
        rts

; DelRamDevice: partition Y gone, its banks free in both maps. X = error
; (DEV_NOT_FOUND). Destroys A, Y, r6L.
DelRamDevice:
        jsr Part
        bcs @none
        lda PART_SIZE,x
        beq @none
        sta r6L
        lda PART_BANK,x
        sta partN
        lda #0
        sta PART_ID,x
        sta PART_BANK,x
        sta PART_SIZE,x
        sta PART_NAME,x
        jsr GetRAMBam
        ldy partN
        lda #0
@bank:  sta W_RBAM,y
        iny
        dec r6L
        bne @bank
        jsr PutRAMBam
        ldx #0
        rts
@none:  ldx #DEV_NOT_FOUND
        rts

; ----------------------------------------------------------------------
; Module 191: the entries' work (WGate), Wheels 64's colour routines on the
; colour matrix and its directory calls on GeoUltra's current folder. The
; colour routines' parameters as Todd Elliott's superdb.a (geoPublish 1.1)
; uses them: a card rectangle r1L x, r1H y (cards), r2L width (bit 7, GEOS
; 128's doubling, ignored), r2H height; r4H the colour; r0 a buffer of
; width x height bytes, a row after the other. Clipped to the 40 x 25 cards.
; r0-r4 kept.

        .segment "OVL191"

; Entry 0: which entry was called: the return address of its jsr WGate
; lies above the way back into OvlCall and the module it brings back.
; That address becomes WayOut's: the call ends at the program's own.
AT_RET          = $0104         ; + S: the two bytes of it
Which:  stx keepX
        tsx
        ldy #ENTRY_N - 1
        lda AT_RET,x            ; (the entry's last byte; the low bytes differ)
@find:  cmp EntryLo,y
        beq @found
        dey
        bpl @find
        jsr Trap                ; (WGate's own address called)
@found: lda #<(WayOut - 1)
        sta AT_RET,x
        lda #>(WayOut - 1)
        sta AT_RET + 1,x
        lda WorkHi,y
        pha
        lda WorkLo,y
        pha
        ldx keepX
        rts
keepX:  .byte 0
EntryLo:
        .byte $E2, $15, $1B, $1E, $21, $52, $55, $65
ENTRY_N         = * - EntryLo
WorkLo: .byte <(NormX - 1), <(ColorRect - 1), <(SaveColor - 1), <(RstrColor - 1)
        .byte <(ConvToCards - 1), <(OpenRoot - 1), <(OpenDirectory - 1), <(GetHeadTS - 1)
WorkHi: .byte >(NormX - 1), >(ColorRect - 1), >(SaveColor - 1), >(RstrColor - 1)
        .byte >(ConvToCards - 1), >(OpenRoot - 1), >(OpenDirectory - 1), >(GetHeadTS - 1)

; NormalizeX ($C2E0; X = zero page address of an x-coordinate word): on
; the C64 GEOS 128's DOUBLE_W and ADD1_W bits ($8000, $2000) taken off
; (PostPrint calls it without checking c128Flag, as Wheels 64 has it).
NormX:  lda 1,x
        and #$5F
        sta 1,x
        rts

; ColorRect: the rectangle's cards get colour r4H. Destroys A, X, Y.
ColorRect:
        jsr Setup
        bcs @end
@row:   lda mLo
        sta @put+1
        lda mHi
        sta @put+2
        ldy wid
        dey
        lda r4H
@put:   sta $FFFF,y
        dey
        bpl @put
        jsr Down
        dec rows
        bne @row
@end:   rts

; SaveColor: the rectangle's colour cards to the buffer at r0. Destroys
; A, X, Y.
SaveColor:
        jsr Setup
        bcs @end
@row:   lda mLo                 ; matrix to buffer
        sta @src
        lda mHi
        sta @src+1
        lda bLo
        sta @dst
        lda bHi
        sta @dst+1
        ldy wid
        dey
@c:     lda $FFFF,y
@src    = * - 2
        sta $FFFF,y
@dst    = * - 2
        dey
        bpl @c
        jsr Down
        dec rows
        bne @row
@end:   rts

; RstrColor: the buffer at r0 back to the rectangle's colour cards.
; Destroys A, X, Y.
RstrColor:
        jsr Setup
        bcs @end
@row:   lda bLo                 ; buffer to matrix
        sta @src
        lda bHi
        sta @src+1
        lda mLo
        sta @dst
        lda mHi
        sta @dst+1
        ldy wid
        dey
@c:     lda $FFFF,y
@src    = * - 2
        sta $FFFF,y
@dst    = * - 2
        dey
        bpl @c
        jsr Down
        dec rows
        bne @row
@end:   rts

; Setup: mLo/mHi = the rectangle's first card in the colour matrix,
; wid and rows clipped to the screen, bLo/bHi = r0. C set: nothing to
; do. Destroys A, X.
Setup:  lda r0L
        sta bLo
        lda r0H
        sta bHi
        lda r1L
        cmp #MATRIX_W
        bcs @none
        lda r1H
        cmp #MATRIX_H
        bcs @none
        lda r2L
        and #$7F
        beq @none
        sta wid
        clc                     ; wid at most 40 - x
        adc r1L
        cmp #MATRIX_W + 1
        bcc :+
        lda #MATRIX_W
        sec
        sbc r1L
        sta wid
:       lda r2H
        beq @none
        sta rows
        clc                     ; rows at most 25 - y
        adc r1H
        cmp #MATRIX_H + 1
        bcc :+
        lda #MATRIX_H
        sec
        sbc r1H
        sta rows
:       lda #<COLOR_MATRIX      ; the matrix row y, card x
        clc
        adc r1L
        sta mLo
        lda #>COLOR_MATRIX
        adc #0
        sta mHi
        ldx r1H
        beq @ok
@y:     lda mLo
        clc
        adc #MATRIX_W
        sta mLo
        bcc :+
        inc mHi
:       dex
        bne @y
@ok:    clc
        rts
@none:  sec
        rts

; Down: the next row: the matrix 40 cards on, the buffer wid bytes on.
Down:   lda mLo
        clc
        adc #MATRIX_W
        sta mLo
        bcc :+
        inc mHi
:       lda bLo
        clc
        adc wid
        sta bLo
        bcc :+
        inc bHi
:       rts

; ConvToCards: the pixel rectangle r2L-r2H (y), r3-r4 (x) as cards: r1L
; x, r1H y, r2L width, r2H height. Destroys A, X.
ConvToCards:
        lda r2L
        lsr a
        lsr a
        lsr a
        sta r1H
        lda r3H                 ; x / 8 (x below 512)
        lsr a
        lda r3L
        ror a
        lsr a
        lsr a
        sta r1L
        lda r4H
        lsr a
        lda r4L
        ror a
        lsr a
        lsr a
        sec
        sbc r1L
        tax
        inx
        stx r2L
        lda r2H
        lsr a
        lsr a
        lsr a
        sec
        sbc r1H
        tax
        inx
        stx r2H
        rts

; GetHeadTS: r1L/r1H = the current folder's header (GeoUltra's folderT,
; folderS: 1/1 the root; a 1581 partition: its track/0), r2L = 0 (no
; partitions). X = 0.
GetHeadTS:
        ldx curDrive
        lda folderT-8,x
        sta r1L
        sta wheels4             ; (in Wheels' driver too: PostPrint takes it
        lda folderS-8,x         ; from there, 0/0 was the root for it)
        sta r1H
        sta wheels4 + 1
        lda #0
        sta r2L
        tax
        rts

; OpenDirectory: module 192's (no room here), its entry 3.
OpenDirectory:
        jsr OvlCall
        .byte FOR_MOD, 3

; OpenRoot: the root folder (1/1), as OpenDirectory.
OpenRoot:
        lda #1
        sta r1L
        sta r1H
        jmp OpenDirectory

mLo:    .byte 0                 ; (module bytes: no overlay call while
mHi:    .byte 0                 ; they are used)
bLo:    .byte 0
bHi:    .byte 0
wid:    .byte 0
rows:   .byte 0

; --- Module 193: a file list from the program's own search -----------------

        .segment "OVL193"

        jmp OvOwnList           ; entry 0 (filebox.s OvGfRead)

; OvOwnList: gfCls = the program's search routine, which it gave in r5 with bit 7 of r7L
; (HG2G2022: "Wheels: r5 FILTER"; the details from geoPublish 1.1's own routine, for its EPS
; and JPEG files). Called with r6 = room for a name: C clear: the name is there, and r5 = the
; routine for the next one; C set: no more, r5 = the buffer for the name chosen. It keeps its
; place in the directory in r15. The names go into the list. Destroys r0-r11.
OvOwnList:
        lda gfCls
        sta r5L
        lda gfCls+1
        sta r5H
@next:  lda #<fileTrScTab
        sta r6L
        lda #>fileTrScTab
        sta r6H
        jsr @call
        lda r5L
        ldx r5H
        bcs @end
        pha
        txa
        pha
        ldx #GF_ELEN - 1        ; the entry: the name, all else 0
        lda #0
@zero:  sta gfEnt,x
        dex
        bpl @zero
        inx
@name:  lda fileTrScTab,x
        beq @add
        sta gfEnt,x
        inx
        cpx #16
        bne @name
@add:   lda gfFound+1           ; (a full list: the rest is left out, but the search goes on
        cmp #>GF_CAP            ; to its end, which has the name buffer)
        bcc @room
        lda gfFound
        cmp #<GF_CAP
        bcs @full
@room:  jsr GfInsert
        inc gfFound
        bne @full
        inc gfFound+1
@full:  pla
        sta r5H
        pla
        sta r5L
        jmp @next
@end:   sta gfName
        stx gfName+1
        rts
@call:  jmp (r5)
.endif
