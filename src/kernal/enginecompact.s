; File engine: the drives' REU banks moved together (overlay module 169;
; issue #91, the user's decision of 2026-12-19). A drive's image needs
; its banks in one stretch; after unmounts and resizes the free banks of
; the drive area can lie in gaps between drives, so a mount or a resize
; was refused ("no room in the REU") with enough free banks in all.
; Compact (module 68 Banks0, when no stretch is long enough) moves the
; other drives down, in the order of their banks, so the free banks are
; one stretch at the top; Resync (module 96, a task arriving after a
; switch) takes the drives' state from the REU mount table, as another
; task's RAM snapshot keeps the banks of before, and reads the BAM in
; memory anew. Own code.

        .include "geos.inc"
        .include "hw.inc"
        .include "kcalls.inc"
        .include "engine.inc"

        .import SysRAMOp, drvTracks, drvFlags, driveLimit, imgFlags
        .import natLoaded, bamDrive, guTaskBack

SYS_BANK        = 1             ; the mount table (engine.inc MOUNT_ENTRY)
BUF             = diskBlkBuf    ; a page in transit (free during an engine call)

        .segment "OVL169"
        .scope Mod169

        jmp Compact             ; entry 0 (module 68 Banks0)
        jmp Resync              ; entry 3 (module 96, after a task switch)
        jmp Room                ; entry 6 (module 168, FE_RESIZE)

        .include "banksof.inc"

; Compact (Banks0, no stretch of mBanks free banks): when the drive area
; (FE_FIRST_BANK to driveLimit - 2) holds mBanks free banks in all, drive
; mSlot's own counted free (its old image is unmounted or written back
; first: FE_MOUNT, also for FE_RESIZE, which only counts before, with
; Room), the other drives move down, the lowest
; first, each to the end of the one before; ramBase and each moved
; drive's mount table entry follow. C clear when done; C set when there
; are not mBanks free banks in all (nothing moved). Calls no other
; module, so its variables can live in its own bytes. Destroys A, X, Y,
; r0-r3.
Compact:
        jsr Count
        bcc :+
        rts                     ; (C set: not enough in all)
:       lda #0                  ; (an image gone into: its copy may be
        sta imgFlags            ; written over: read anew, engineimg.s)
        lda #FE_FIRST_BANK
        sta target
@pick:  lda #$FF                ; the lowest drive from target on
        sta best
        ldx #3
@scan:  jsr Other
        bcs @sn
        lda ramBase,x
        cmp target
        bcc @sn
        cmp best
        bcs @sn
        sta best
        stx slot
@sn:    dex
        bpl @scan
        lda best
        cmp #$FF
        beq @done
        ldx slot
        jsr BanksOf
        sta count
        lda best
        cmp target
        beq @next               ; (in place already)
        jsr Move
        ldx slot
        lda target
        sta ramBase,x
        jsr Entry
@next:  lda target
        clc
        adc count
        sta target
        jmp @pick
@done:  clc
        rts

; Room: C set and X = INSUFF_SPACE when the drive area has not mBanks
; free banks in all, drive mSlot's own counted free. Moves nothing.
Room:   jsr Count
        ldx #INSUFF_SPACE
        rts

; Count: C clear when the area holds mBanks free banks in all, drive
; mSlot's own counted free. Destroys A, X, Y.
Count:  lda driveLimit          ; the area's banks
        sec
        sbc #FE_FIRST_BANK + 1
        sta free
        ldx #3
@sum:   jsr Other               ; minus the other drives'
        bcs @nx
        jsr BanksOf
        sta count
        lda free
        sec
        sbc count
        sta free
@nx:    dex
        bpl @sum
        lda mBanks              ; mBanks - free - 1: C clear when
        clc                     ; mBanks <= free
        sbc free
        rts

; Other: C clear when drive X is mounted and not mSlot. X kept.
Other:  cpx mSlot
        beq @no
        lda driveType,x
        and #$0F
        beq @no
        clc
        rts
@no:    sec
        rts

; Move: count banks from bank best down to bank target (target < best, so
; copying from the first page up never overwrites a page not yet copied).
Move:   lda #<BUF
        sta r0L
        lda #>BUF
        sta r0H
        lda #0
        sta r1L
        sta r2L
        lda #1                  ; a page at a time
        sta r2H
        lda best
        sta src
        lda target
        sta dst
        lda count
        sta left
@bank:  lda #0
        sta r1H
@page:  lda src
        sta r3L
        ldy #REU_FETCH
        jsr SysRAMOp
        lda dst
        sta r3L
        ldy #REU_STASH
        jsr SysRAMOp
        inc r1H
        bne @page
        inc src
        inc dst
        dec left
        bne @bank
        rts

; Entry: drive X's first bank (ramBase) into its mount table entry.
Entry:  txa                     ; MOUNT_ENTRY + 32 * drive + 1
        jsr EntryR1
        inc r1L                 ; (no carry: at most $0181)
        txa
        clc
        adc #<ramBase
        sta r0L
        lda #>ramBase
        adc #0
        sta r0H
        lda #1
        ldy #REU_STASH
        ; (on into Op)

; Op: A bytes between r0 and bank 1 at r1, Y the command.
Op:     sta r2L
        lda #0
        sta r2H
        lda #SYS_BANK
        sta r3L
        jmp SysRAMOp

; EntryR1: r1 = MOUNT_ENTRY + 32 * A (A = 0-3).
EntryR1:
        asl
        asl
        asl
        asl
        asl
        clc
        adc #<MOUNT_ENTRY
        sta r1L
        lda #>MOUNT_ENTRY
        sta r1H
        rts

; Resync (module 96, Fetch: a task arriving after a switch): each
; mounted drive's state (driveType, ramBase, drvTracks, drvFlags) from
; its mount table entry, which every mount, unmount, resize, move and
; drive swap keeps current; the task's own snapshot has them as they
; were when it was switched away. An empty entry empties the drive: one
; unmounted meanwhile has its banks used by another by now. The task's
; current drive gone: the first one left is it.
; Then the BAM anew, another task may have changed it: a native drive's
; working copy is one for all tasks (REU bank 1), and by now perhaps
; another drive's, so this snapshot's natLoaded is worth nothing (issue
; #95: counts and allocations from the wrong drive's map). Read for the
; drive whose BAM the task had in memory (bamDrive), which need not be
; its current one: PutDirHead would else write another drive's header.
; r0-r3 kept (the arriving task's). Destroys A, X, Y, r4.
Resync: ldx #7
@save:  lda r0,x
        pha
        dex
        bpl @save
        ldx #3
@drive: stx slot
        txa
        jsr EntryR1
        lda #<ent
        sta r0L
        lda #>ent
        sta r0H
        lda #4
        ldy #REU_FETCH
        jsr Op
        ldx slot
        lda ent                 ; (type, bank, tracks, flags)
        beq :+
        ora #DRV_RAM
:       sta driveType,x
        lda ent+1
        sta ramBase,x
        lda ent+2
        sta drvTracks,x
        lda ent+3
        sta drvFlags,x
        dex
        bpl @drive
        ldy #0                  ; NUMDRV, and in best the first drive
        ldx #3
@num:   lda driveType,x
        beq :+
        iny
        stx best
:       dex
        bpl @num
        sty NUMDRV
        ldx curDrive
        cpx #12                 ; (drive E and others: as they are)
        bcs @bam
        lda driveType-8,x
        bne @bam
        tya
        beq @bam                ; (none left)
        lda best
        clc
        adc #8
        sta curDrive
        sta curDevice
@bam:   lda #$80                ; (the desktop: drives redrawn, taskback.s)
        sta guTaskBack
        lda #0                  ; the working copy: no drive's
        sta natLoaded
        lda curDrive
        pha
        lda bamDrive            ; (0: none read yet; its drive gone: the
        beq @read               ; current one's)
        tax
        ldy driveType-8,x
        beq @read
        sta curDrive
@read:  jsr GetDirHead          ; (calls other modules: no variable of
        pla                     ; this one is needed after it; an error:
        sta curDrive            ; the task sees it at its next call)
        ldx #0
@back:  pla
        sta r0,x
        inx
        cpx #8
        bne @back
        rts

free:   .res 1                  ; Compact: the free banks in all
count:  .res 1                  ; a drive's banks
target: .res 1                  ; where the next drive goes
best:   .res 1                  ; the lowest drive from target on: its bank
slot:   .res 1                  ; and its number
src:    .res 1                  ; Move: the banks
dst:    .res 1
left:   .res 1
ent:    .res 4                  ; Resync: a mount table entry

        .assert * - $9D80 <= $01F0, error, "module 169 too large"
        .endscope
