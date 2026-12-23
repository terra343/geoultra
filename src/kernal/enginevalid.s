; File engine: FE_VALIDATE, a disk checked and its BAM made anew (#11;
; docs/design/DESIGN.md "Validate"). The checks and the reports follow
; Super Validate 64/128 by Paul B. Murdaugh (ReRUN, March/April 1992):
; every block of the directory, the border block and each file's header,
; VLIR index, records and chains is followed and marked in a map; the
; first error stops the check and is reported with the block before it
; (where the chain can be cut); only a disk without errors gets its BAM
; made anew from the map. Behaviour from his documentation only, with
; his permission of 2026-12-10 (the user's mail; issue #11). Own code.
;
; Calls (A = FE_VALIDATE): r0 = a path on the drive (/a-/d, or an image
; gone into), r1 = a report of VR_LEN bytes (engine.inc). X = 0: checked,
; the report says how (VR_WHAT VE_OK: the BAM written); else the check
; could not start (FE_NOT_SUPPORTED: no GEOS drive; WR_PR_ON: drive E or
; the system fonts; INSUFF_SPACE: no REU bank free for the map; a disk
; error writing the BAM).
;
; Modules: 143 the start (the map's bank, the disk's own blocks), 144 the
; directory (the border block, the pages, native folders), 145 a file,
; 146 the BAM compared and written, 147 the report, 148 the map (a block
; marked and read, a chain followed). Shared: fevsect.inc.
; The whole disk is checked from its root, whatever folder the path
; names (the dispatcher gives the caller's folder back); a 1581's
; partitions are marked as a whole, not gone into.

        .include "geos.inc"
        .include "hw.inc"
        .include "kcalls.inc"
        .include "engine.inc"

        .import OvlCall, SysRAMOp, folderT, folderS, drvTracks, driveLimit
        .import sysActive, imgFlags, imgBank, imgType, imgTracks, FindFile

_AllocateBlock  = $9048         ; the disk driver's entry (reudrv.s)

        .segment "OVL143"
        .scope Mod143

        jmp OvValidate          ; entry 0

Resolve:
        jsr OvlCall             ; module 23: the path resolved
        .byte 23, 0
VMark:  jsr OvlCall             ; module 148: a block marked
        .byte 148, 6
Walk:   jsr OvlCall             ; module 144: the directory
        .byte 144, 0
NewBam: jsr OvlCall             ; module 146: the BAM made anew
        .byte 146, 0
Report: jsr OvlCall             ; module 147: the report to the caller
        .byte 147, 0

; OvValidate: FE_VALIDATE (above).
OvValidate:
        lda argR0
        sta r0L
        lda argR0+1
        sta r0H
        jsr Resolve
        txa
        beq :+
        jmp SysPath             ; (/e or /f without a slot to show it in)
:       ldx #FE_NOT_SUPPORTED
        lda feKind
        cmp #FE_P_GEOS
        bne @ret
        ldx #WR_PR_ON
        bit sysActive           ; (drive E, the system fonts: read-only;
        bmi @ret                ; an image gone into, $60: checked)
        ldx curDrive
        lda #1                  ; the root (1/1 on every drive; folders.s)
        sta folderT-8,x
        sta folderS-8,x
        lda #$FF
        sta feTouched
        lda driveType-8,x
        and #$0F
        sta vType
        tay
        ldx #FE_NOT_SUPPORTED
        lda TrackTab,y
        beq @ret
        cpy #DRV_NATIVE
        bne :+
        ldx curDrive
        lda drvTracks-8,x
:       sta vTracks
        jsr FindBank
        bcs @ret
        ldx #vPhase - vT        ; the counts and the state
        lda #0
:       sta vT,x
        dex
        bpl :-
        jsr Clear
        jsr GetDirHead
        txa
        beq @own
        lda #VE_OPEN            ; the disk cannot be opened
        sta vWhat
        lda #VW_READ
        sta vWhy
        bne @report
@own:   jsr Own
        jsr Walk
        bcs @report
        lda #VE_OK              ; (vWhat held the last part checked)
        sta vWhat
        jsr NewBam              ; (X = 0 or a disk error writing it)
        txa
        bne @ret
@report:
        jmp Report
@ret:   rts

TrackTab:       .byte 0, 35, 70, 80, 1  ; per type (native: drvTracks)

; SysPath: after a failed Resolve (error X), WR_PR_ON when the path is
; drive E or the system fonts ("/e", "/f", or below them): with drives
; A-D all in use they have no slot to be shown in, and they are
; read-only either way. Else X as it was.
SysPath:
        lda fePath+1
        cmp #'e'
        beq :+
        cmp #'f'
        bne @r
:       lda fePath+2
        beq @ro
        cmp #'/'
        bne @r
@ro:    ldx #WR_PR_ON
@r:     rts

; FindBank: vBank = a bank no drive uses, nor the copy of an image gone
; into (kept between calls, sysdrive.s imgFlags). C set: X = INSUFF_SPACE.
; Destroys A, X, Y.
FindBank:
        lda #FE_FIRST_BANK
        sta vBank
@try:   lda vBank
        cmp driveLimit          ; (the spooler's banks above, spool.s)
        bcs @full
        bit imgFlags
        bpl @drives
        lda imgType
        ldx imgTracks
        ldy imgBank
        jsr Within
        bcc @taken
@drives:
        ldx #3
@drive: lda driveType,x
        and #$0F
        beq @next
        stx vByte               ; (the drive)
        pha
        lda ramBase,x           ; its first bank
        tay
        lda drvTracks,x         ; (native: its tracks)
        tax
        pla
        jsr Within
        ldx vByte
        bcc @taken
@next:  dex
        bpl @drive
        clc
        rts
@taken: inc vBank
        bne @try
@full:  ldx #INSUFF_SPACE
        sec
        rts

; Within: C clear when vBank is one of the banks of an image of type A
; (native: X tracks) starting at bank Y. Destroys A, X, vMask, vSect.
Within: cmp #DRV_NATIVE
        beq :+
        tax
        lda BankTab,x
        tax
:       sty vMask               ; (its first bank)
        txa
        clc
        adc vMask
        sta vSect               ; (after its last)
        lda vBank
        cmp vMask
        bcc @out
        cmp vSect
        bcs @out
        clc
        rts
@out:   sec
        rts

BankTab:        .byte 0, 3, 6, 13       ; none, 1541, 1571, 1581 (mount.s)

; Clear: the map emptied (diskBlkBuf's 256 zeros stashed 32 times).
; Destroys A, X, Y, r0-r3L.
Clear:  ldx #0
        txa
:       sta diskBlkBuf,x
        inx
        bne :-
        lda #<diskBlkBuf
        sta r0L
        lda #>diskBlkBuf
        sta r0H
        lda #<VB_MAP
        sta r1L
        lda #>VB_MAP
        sta r1H
        lda #0
        sta r2L
        lda #1
        sta r2H
        lda vBank
        sta r3L
@page:  ldy #REU_STASH
        jsr SysRAMOp
        inc r1H
        lda r1H
        cmp #>(VB_MAP + $2000)
        bne @page
        rts

; Own: the disk's own blocks marked: its header and BAM blocks (1541
; 18/0; 1571 also 53/0, its second side's BAM; 1581 40/0-2; native
; 1/0-1/33, as a new native image has them, enginemkimg.s). The directory
; and the border block are marked as module 144 follows them.
Own:    ldy vType
        lda OwnT-1,y
        sta vT
        lda OwnN-1,y
        sta vCnt
        lda #0
        sta vS
@mark:  jsr VMark
        inc vS
        dec vCnt
        bne @mark
        lda vType
        cmp #DRV_1571
        bne @end
        lda #53
        sta vT
        lda #0
        sta vS
        jsr VMark
@end:   rts

OwnT:   .byte 18, 18, 40, 1     ; per type: the track,
OwnN:   .byte 1, 1, 3, 34       ; its blocks from sector 0

        .endscope

; --- module 144: the directory ----------------------------------------------

        .segment "OVL144"
        .scope Mod144

        jmp OvWalk              ; entry 0

MarkRead:
        jsr OvlCall             ; (module 148)
        .byte 148, 0
VFail:  jsr OvlCall
        .byte 148, 9

File:   jsr OvlCall             ; module 145: the entry at vDirO
        .byte 145, 0

; OvWalk: the border block (a GEOS disk's, its entries as files), then
; the directory from the header's link, page by page; on a native drive
; each folder's header and pages in turn (the place kept on the stack in
; vBank). C clear: all well; C set: the error (vWhat, vWhy, vErr*).
; Destroys A, X, Y, r0-r4.
OvWalk: lda #0
        sta vPhase
        sta vDepth
        lda curDirHead+OFF_GS_ID        ; "GEOS": the border block
        cmp #'G'
        bne @root
        lda curDirHead+OFF_GS_ID+1
        cmp #'E'
        bne @root
        ldx curDirHead+OFF_OP_TR_SC+1
        lda curDirHead+OFF_OP_TR_SC
        bne @start              ; (track 0: no border block)
@root:  lda #1
        sta vPhase
        lda curDirHead          ; the first page: the header's link
        ldx curDirHead+1
@start: sta vT
        stx vS
        lda #0
        sta vPrevDT
        sta vPrevDS
        sta vPage
@block: lda vT                  ; (0: the chain's end)
        bne :+
        jmp @end
:       lda vPrevDT
        sta vPT
        lda vPrevDS
        sta vPS
        inc vPage
        lda #VE_DIRPAGE         ; (the border block: phase 0)
        ldx vPhase
        bne :+
        lda #VE_BORDER
:       sta vWhat
        lda #0
        sta vDirO
        jsr MarkRead
        bcc :+
        rts
:       lda vT
        sta vDirT
        lda vS
        sta vDirS
        lda #2
        sta vDirO
@entry: ldx vDirO
        lda diskBlkBuf,x        ; (0: an empty entry)
        beq @nextE
        inc vFiles
        bne :+
        inc vFiles+1
:       and #7
        cmp #6                  ; a native folder: its header, its pages
        bne @file
        lda vType
        cmp #DRV_NATIVE
        bne @file
        jsr Folder
        bcc @block
        rts
@file:  jsr File
        bcs @rts
        jsr DirRead
        bcs @rts
@nextE: lda vDirO
        clc
        adc #32
        sta vDirO
        bcc @entry
        lda vDirT               ; the next page
        sta vPrevDT
        lda vDirS
        sta vPrevDS
        lda diskBlkBuf
        sta vT
        lda diskBlkBuf+1
        sta vS
        jmp @block
@end:   lda vDepth              ; a folder's end: back to its entry
        beq @phase
        dec vDepth
        jsr Stack
        ldy #REU_FETCH
        jsr SysRAMOp
        jsr DirRead
        bcc @nextE
        rts
@phase: lda vPhase              ; the border block done: the directory
        bne @done
        jmp @root
@done:  clc
@rts:   rts

; Folder: the native folder at vDirO entered: its place pushed, its header
; marked and read, vT/vS its first page. C set: the error.
Folder: ldx vDirO
        lda diskBlkBuf+OFF_DE_TR_SC,x
        sta vT
        lda diskBlkBuf+OFF_DE_TR_SC+1,x
        sta vS
        lda vDirT
        sta vPT
        lda vDirS
        sta vPS
        lda #VE_FOLDER
        sta vWhat
        lda vDepth
        cmp #VB_DEPTH
        bcc :+
        lda #VW_DEEP
        jmp VFail
:       jsr Stack
        ldy #REU_STASH
        jsr SysRAMOp
        inc vDepth
        jsr MarkRead
        bcs @end
        lda vT
        sta vPrevDT
        lda vS
        sta vPrevDS
        lda diskBlkBuf          ; its pages from its link
        sta vT
        lda diskBlkBuf+1
        sta vS
        lda #VE_DIRPAGE
        sta vWhat
        lda #0
        sta vPage
        clc
@end:   rts

; Stack: SysRAMOp's arguments for vDirT-vPage at the stack's level
; vDepth. Destroys A.
Stack:  lda #<vDirT
        sta r0L
        lda #>vDirT
        sta r0H
        lda vDepth
        asl a
        asl a
        sta r1L
        lda #>VB_STACK
        sta r1H
        lda #4
        sta r2L
        lda #0
        sta r2H
        lda vBank
        sta r3L
        rts

; DirRead: the page vDirT/vDirS into diskBlkBuf again. C set: the error
; (as a directory page). Destroys A, X, Y, r1, r4.
DirRead:
        lda vDirT
        sta r1L
        lda vDirS
        sta r1H
        lda #<diskBlkBuf
        sta r4L
        lda #>diskBlkBuf
        sta r4H
        jsr GetBlock
        txa
        clc
        beq @end
        lda #VE_DIRPAGE
        sta vWhat
        lda vDirT
        sta vT
        lda vDirS
        sta vS
        lda #VW_READ
        jmp VFail
@end:   rts

        .endscope

; --- module 145: a file ----------------------------------------------------

        .segment "OVL145"
        .scope Mod145

        jmp OvFile              ; entry 0

MarkRead:
        jsr OvlCall             ; (module 148)
        .byte 148, 0
Chain:  jsr OvlCall
        .byte 148, 3
Part:   jsr OvlCall
        .byte 148, 12

; OvFile: the entry at vDirO (in diskBlkBuf): its GEOS header (or a REL
; file's side sectors), then a VLIR file's index and records, a 1581
; partition's blocks, or the chain of any other file. C set: the error.
; Destroys A, X, Y, r0-r4.
OvFile: ldx vDirO
        lda diskBlkBuf,x
        and #7
        sta vKind
        lda diskBlkBuf+OFF_DE_TR_SC,x
        sta vDataT
        lda diskBlkBuf+OFF_DE_TR_SC+1,x
        sta vDataS
        lda diskBlkBuf+OFF_GHDR_PTR,x
        sta vHdrT
        lda diskBlkBuf+OFF_GHDR_PTR+1,x
        sta vHdrS
        lda diskBlkBuf+OFF_GSTRUC_TYPE,x
        sta vStruct
        lda diskBlkBuf+OFF_SIZE,x
        sta vCnt
        lda diskBlkBuf+OFF_SIZE+1,x
        sta vCnt+1
        lda vKind
        cmp #5                  ; a 1581 partition: its blocks in a row
        bne :+
        jmp Part
:       lda vHdrT               ; the header (one block; REL: a chain)
        beq @data
        sta vT
        lda vHdrS
        sta vS
        lda #VE_HEADER
        sta vWhat
        jsr Chain
        bcs @ret
@data:  lda vDataT
        beq @ok                 ; (no data)
        sta vT
        lda vDataS
        sta vS
        lda vHdrT
        beq @seq
        lda vStruct
        cmp #1
        beq Vlir
@seq:   lda #VE_CORRUPT
        sta vWhat
        jmp Chain
@ok:    clc
@ret:   rts

; Vlir: the index block vT/vS, then each record's chain.
Vlir:   lda #VE_INDEX
        sta vWhat
        lda #0
        sta vPT
        sta vPS
        jsr MarkRead
        bcs @ret
        lda #<VB_INDEX          ; the index kept in vBank meanwhile
        sta r1L
        lda #>VB_INDEX
        sta r1H
        lda #<diskBlkBuf
        sta r0L
        lda #>diskBlkBuf
        sta r0H
        lda #0
        sta r2L
        lda #1
        sta r2H
        lda vBank
        sta r3L
        ldy #REU_STASH
        jsr SysRAMOp
        lda #0
        sta vRec
@rec:   lda vRec                ; its track and sector
        asl a
        clc
        adc #<(VB_INDEX + 2)
        sta r1L
        lda #>VB_INDEX
        sta r1H
        lda #<vT
        sta r0L
        lda #>vT
        sta r0H
        lda #2
        sta r2L
        lda #0
        sta r2H
        lda vBank
        sta r3L
        ldy #REU_FETCH
        jsr SysRAMOp
        lda vT                  ; (0: no record, or an empty one)
        beq @next
        lda #VE_RECORD
        sta vWhat
        jsr Chain
        bcs @ret
@next:  inc vRec
        lda vRec
        cmp #127
        bne @rec
        clc
@ret:   rts

        .endscope

; --- module 146: the BAM made anew -----------------------------------------

        .segment "OVL146"
        .scope Mod146

        jmp OvNewBam            ; entry 0

        .include "fevsect.inc"

; OvNewBam: every block of the disk compared with the map: used in the
; map and free in the BAM taken (vAlloc), free in the map and used in the
; BAM freed (vFreed); the BAM written (PutDirHead). A 1571's track 53
; (its second side's BAM track, all used) is left as it is. A native
; drive: its BAM working copy (REU bank 1, the same layout as the map,
; a set bit free) a track at a time, and its last track as the drive
; has. X = 0 or the error writing it.
; Destroys A, X, Y, r0-r8.
OvNewBam:
        jsr GetDirHead          ; (the BAM as on the disk; X = 0 or the error)
        txa
        beq :+
        rts
:       lda vType
        cmp #DRV_NATIVE
        bne :+
        jmp Native
:       lda #1
        sta vT
@track: lda vType
        cmp #DRV_1571
        bne :+
        lda vT
        cmp #53
        beq @nextT
:       jsr VSect
        sta vSect
        lda #0
        sta vS
@sect:  jsr VAddr               ; in the map?
        ldy #REU_FETCH
        jsr SysRAMOp
        lda vT
        sta r6L
        lda vS
        sta r6H
        jsr CallFind            ; (Z set: used in the BAM)
        php
        lda vByte
        and vMask
        beq @free
        plp                     ; used in the map
        bne :+
        jmp @next               ; (and in the BAM)
:       jsr _AllocateBlock
        inc vAlloc
        bne @next
        inc vAlloc+1
        jmp @next
@free:  plp                     ; free in the map
        bne @next               ; (and in the BAM)
        jsr CallFree
        inc vFreed
        bne @next
        inc vFreed+1
@next:  inc vS
        lda vS
        cmp vSect
        bne @sect
@nextT: inc vT
        lda vT
        cmp vTracks
        beq @track
        bcc @track
        jmp PutDirHead

CallFind:
        jmp (_FindBAMBit)
CallFree:
        jmp (_FreeBlock)

; Native: per track the map's 32 bytes (diskBlkBuf) and the working
; copy's (diskBlkBuf + 32, REU bank 1 at NAT_WORK + 32 * track); the BAM
; byte becomes the map's inverse, the bits that change counted.
Native: lda #1
        sta vT
@track: jsr Bytes               ; the map's
        lda vBank
        sta r3L
        ldy #REU_FETCH
        jsr SysRAMOp
        jsr Bytes               ; the working copy's
        lda #<(diskBlkBuf + 32)
        sta r0L
        lda r1H
        clc
        adc #>(NAT_WORK * 256)
        sta r1H
        lda #SYS_BANK
        sta r3L
        ldy #REU_FETCH
        jsr SysRAMOp
        ldx #31
@byte:  lda diskBlkBuf,x        ; the new byte: a set bit free
        eor #$FF
        sta vByte
        eor diskBlkBuf+32,x     ; the bits that change
        beq @same
        sta vMask
        and vByte               ; now free: freed
        jsr Count
        lda vFreed
        adc vSect
        sta vFreed
        bcc :+
        inc vFreed+1
:       lda vMask
        and diskBlkBuf+32,x     ; were free: taken
        jsr Count
        lda vAlloc
        adc vSect
        sta vAlloc
        bcc :+
        inc vAlloc+1
:       lda vByte
        sta diskBlkBuf+32,x
@same:  dex
        bpl @byte
        lda #SYS_BANK           ; the track's bytes back
        sta r3L
        ldy #REU_STASH
        jsr SysRAMOp
        inc vT
        lda vT
        cmp vTracks
        beq @track
        bcc @track
        lda vTracks             ; the BAM's last track (1/2 $08): a drive
        sta diskBlkBuf+32       ; made smaller kept its old one until
        sta dir2Head+8          ; 2026-12-23 (enginesize.s; r0 and r3 are
        lda #8                  ; the loop's still)
        sta r1L
        lda #NAT_WORK
        sta r1H
        lda #1
        sta r2L
        ldy #REU_STASH
        jsr SysRAMOp
        jmp PutDirHead          ; (writes the working copy to the image)

; Bytes: SysRAMOp's arguments for track vT's 32 bytes of the map (r1:
; 32 * track; r0 diskBlkBuf). Destroys A.
Bytes:  lda #<diskBlkBuf
        sta r0L
        lda #>diskBlkBuf
        sta r0H
        lda vT
        lsr a
        lsr a
        lsr a
        sta r1H
        lda vT
        asl a
        asl a
        asl a
        asl a
        asl a
        sta r1L
        lda #32
        sta r2L
        lda #0
        sta r2H
        rts

; Count: vSect = the set bits of A; C clear. Destroys A, Y.
Count:  ldy #0
@bit:   asl a
        bcc :+
        iny
:       cmp #0
        bne @bit
        sty vSect
        clc
        rts

NAT_WORK        = $A0           ; (reudrv.s: the working copy's page)
SYS_BANK        = 1

        .endscope

; --- module 147: the report ------------------------------------------------

        .segment "OVL147"
        .scope Mod147

        jmp OvReport            ; entry 0

; OvReport: the report (engine.inc VR_*) to the caller's r1; a file's
; name read from its directory entry. X = 0. Destroys A, X, Y, r1, r4, r5.
OvReport:
        lda argR1
        sta r5L
        lda argR1+1
        sta r5H
        ldy #VR_LEN - 1         ; empty
        lda #0
:       sta (r5),y
        dey
        bpl :-
        ldy #VR_WHAT
        lda vWhat
        sta (r5),y
        beq @counts
        ldx #0
@err:   lda vWhy,x              ; vWhy, vErrT, vErrS, vErrPT, vErrPS, vRec
        iny
        sta (r5),y
        inx
        cpx #6
        bne @err
        lda vPage
        iny
        sta (r5),y
        lda vDirO               ; a file's (or folder's) name
        beq @counts
        lda vWhat
        cmp #VE_HEADER
        bcc @counts
        lda vDirT
        sta r1L
        lda vDirS
        sta r1H
        lda #<diskBlkBuf
        sta r4L
        lda #>diskBlkBuf
        sta r4H
        jsr GetBlock
        txa
        bne @counts
        lda vDirO
        clc
        adc #3
        tax
        ldy #VR_NAME
@name:  lda diskBlkBuf,x
        cmp #$A0                ; (the padding)
        beq @counts
        sta (r5),y
        inx
        iny
        cpy #VR_NAME + 16
        bne @name
@counts:
        ldx #0
        ldy #VR_FILES
@word:  lda vFiles,x            ; vFiles, vBlocks, vFreed, vAlloc
        sta (r5),y
        iny
        inx
        cpx #8
        bne @word
        ldx #0
        rts

        .endscope

; --- module 148: the map ---------------------------------------------------

        .segment "OVL148"
        .scope Mod148

        jmp MarkRead            ; entry 0
        jmp Chain               ; entry 3
        jmp VMark               ; entry 6
        jmp VFail               ; entry 9
        jmp Part                ; entry 12

        .include "fevsect.inc"

; VMark: the block vT/vS marked as used. C clear: done (vBlocks counted);
; C set: A = VW_LINK (no block of this disk) or VW_TWICE (marked before).
; Destroys A, X, Y, r0-r3L.
VMark:  lda vT
        beq @link
        cmp vTracks
        beq :+
        bcs @link
:       jsr VSect               ; (0: 256 sectors, every one exists)
        beq @in
        cmp vS
        beq @link
        bcc @link
@in:    jsr VAddr
        ldy #REU_FETCH
        jsr SysRAMOp
        lda vByte
        and vMask
        bne @twice
        lda vByte
        ora vMask
        sta vByte
        ldy #REU_STASH
        jsr SysRAMOp
        inc vBlocks
        bne :+
        inc vBlocks+1
:       clc
        rts
@link:  lda #VW_LINK
        sec
        rts
@twice: lda #VW_TWICE
        sec
        rts

; MarkRead: vT/vS marked and read into diskBlkBuf. C set: the error kept
; (vWhy; vErrT/S the block, vErrPT/PS the one linking to it: vPT/vPS).
; Destroys A, X, Y, r0-r4.
MarkRead:
        jsr VMark
        bcs VFail
        lda vT
        sta r1L
        lda vS
        sta r1H
        lda #<diskBlkBuf
        sta r4L
        lda #>diskBlkBuf
        sta r4H
        jsr GetBlock
        txa
        beq VOk
        lda #VW_READ
VFail:  sta vWhy
        lda vT
        sta vErrT
        lda vS
        sta vErrS
        lda vPT
        sta vErrPT
        lda vPS
        sta vErrPS
        sec
        rts
VOk:    clc
        rts

; Chain: the blocks from vT/vS on, each marked and read, to a link of
; track 0. C set: the error, vErrPT/PS the last good block (0/0: the
; first was bad).
Chain:  lda #0
        sta vPT
        sta vPS
@block: jsr MarkRead
        bcs @ret
        lda vT
        sta vPT
        lda vS
        sta vPS
        lda diskBlkBuf
        sta vT
        lda diskBlkBuf+1
        sta vS
        lda vT
        bne @block
        clc
@ret:   rts

; Part: a 1581 partition: vCnt blocks from vDataT/vDataS in a row
; (whole tracks of 40 sectors), marked, not read.
Part:   lda vDataT
        sta vT
        lda vDataS
        sta vS
        lda #VE_CORRUPT
        sta vWhat
        lda #0
        sta vPT
        sta vPS
@block: lda vCnt
        ora vCnt+1
        beq @ok
        jsr VMark
        bcc :+
        jmp VFail
:       inc vS
        lda vS
        cmp #40
        bne :+
        lda #0
        sta vS
        inc vT
:       lda vCnt
        bne :+
        dec vCnt+1
:       dec vCnt
        jmp @block
@ok:    clc
        rts

        .endscope
