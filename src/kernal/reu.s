; REU and block moves: DoRAMOp, StashRAM, FetchRAM, SwapRAM, VerifyRAM,
; MoveData, i_MoveData. Written from the HG2G2022 descriptions; checked
; with tests/conformance/misc.py.
;
; Applications see ramExpSize banks (the legacy view, docs/design/DESIGN.md);
; their bank n is physical REU bank legacyBase + n, the current task's own
; area, so they never reach the system banks, drives, task slots or other
; tasks' data. Their bank 0 is also MoveData's DMA scratch area, as in
; GEOS 2.0.

        .include "geos.inc"
        .include "hw.inc"

        .export DoRAMOp, StashRAM, FetchRAM, SwapRAM, VerifyRAM
        .export MoveData, i_MoveData, legacyBase, SysRAMOp, taskSlots, legacyFirst
        .export ownBanks, maxBanks, lentBase, spoolMin
        .import DoInlineReturn

        .include "reumap.inc"
LEGACY_FIRST    = REU_LEGACY    ; task 0's area; task n at + n * ramExpSize
returnAddress   = $3D

        .segment "DATA"

port:   .byte 0
bank:   .byte 0
legacyBase:                     ; the current task's legacy REU area
        .byte LEGACY_FIRST      ; (task.s sets it for a new task)
ownBanks:       .byte 8         ; each slot's own REU (legacy=, mount.s)
maxBanks:       .byte 32        ; a program's REU at most with what it
                                ; borrows (reumax=, mount.s; lend.s)
spoolMin:       .byte 14        ; the print queue's banks never lent, beyond
                                ; its own two (spool=, spool.s; 1 MB in all)
lentBase:       .byte 0         ; this task's borrowed banks: the first
                                ; (its banks ownBanks.. map there; lend.s)
legacyFirst:                    ; the area's first bank: task slot 0's own
        .byte LEGACY_FIRST      ; REU, the drives end below ([system] reu=,
                                ; mount.s; reumap.inc)
taskSlots:                      ; the task slots: [system] tasks= (mount.s),
        .byte 4                 ; within the legacy area (task.s); the
                                ; default 4 since 2026-11-27 (DESIGN.md
                                ; "REU map": the user's new defaults)
mdCount:.res 2

        .segment "CODE"

; StashRAM / FetchRAM / SwapRAM / VerifyRAM: r0 = C64 address, r1 = REU
; address, r2 = length, r3L = bank. Returns X = error, A = status & $60.
StashRAM:
        ldy #REU_STASH
        bne DoRAMOp
FetchRAM:
        ldy #REU_FETCH
        bne DoRAMOp
SwapRAM:
        ldy #REU_STASH | 2
        bne DoRAMOp
VerifyRAM:
        ldy #REU_STASH | 3

; DoRAMOp: as above, Y = REU command. r0-r3L unchanged. Destroys Y.
DoRAMOp:
        lda r3L
        cmp ramExpSize
        bcc @bank
        ldx #DEV_NOT_FOUND
        lda #0
        rts
@bank:  cmp ownBanks              ; its own area, then what it borrowed
        bcs @lent               ; (lend.s)
        adc legacyBase          ; (C clear)
        jmp Xfer
@lent:  sbc ownBanks            ; (C set)
        clc
        adc lentBase
        jmp Xfer

; SysRAMOp: as DoRAMOp, but r3L is a physical REU bank (the kernal's own
; banks: desk accessory swap, tasks, spooler).
SysRAMOp:
        lda r3L
        PORT128 "REU DMA: in the RAM block of the VIC-II (mmuRam bits 6-7), at 1 MHz only"
Xfer:   sta bank
        php
        sei
        lda CPU_PORT
        sta port
        lda #RAM_IO
        sta CPU_PORT
        lda r0L
        sta reuC64
        lda r0H
        sta reuC64+1
        lda r1L
        sta reuAddr
        lda r1H
        sta reuAddr+1
        lda bank
        sta reuAddr+2
        lda r2L
        sta reuLen
        lda r2H
        sta reuLen+1
        lda #0
        sta reuCtrl
        REU_RUN_Y
        lda reuStatus
        and #$60
        ldx port
        stx CPU_PORT
        ldx #0
        plp
        rts

; MoveData: r0 = source, r1 = destination, r2 = count; overlapping areas
; in either direction. With sysRAMFlg bit 7 by REU DMA (through the
; applications' bank 0), else by the CPU. r0-r2 unchanged; destroys A, Y.
; C128: the DMA goes to RAM block 1 and does not see the common RAM at the
; bottom, so an area that starts there (zero page!) goes by the CPU
; (geoWrite 128 moves its document's header fields to $E2).
MoveData:
        lda r2L
        ora r2H
        beq @end
        bit sysRAMFlg
        bpl Cpu
.if MACHINE = 128
        lda r0H
        cmp #>COMMON_TOP
        bcc Cpu
        lda r1H
        cmp #>COMMON_TOP
        bcc Cpu
.endif
        txa
        pha
        ldx #3                  ; r0 and r1, and r3L, on the stack
@save:  lda r0L,x
        pha
        dex
        bpl @save
        lda r3L
        pha
        lda #0
        sta r3L
        sta r1L                 ; stash the source to REU 0:0000 ...
        sta r1H
        jsr StashRAM
        tsx                     ; ... and fetch it to the destination (r1 on
        lda $0104,x             ; the stack: above r3L and r0)
        sta r0L
        lda $0105,x
        sta r0H
        jsr FetchRAM
        pla
        sta r3L
        ldx #0
@back:  pla
        sta r0L,x
        inx
        cpx #4
        bne @back
        pla
        tax
@end:   rts

; CPU copy: forwards when the destination is below the source, else
; backwards from the end.
Cpu:    lda r2L
        sta mdCount
        lda r2H
        sta mdCount+1
        lda r1H
        cmp r0H
        bne @cmp
        lda r1L
        cmp r0L
@cmp:   bcs Backward
        lda r0L                 ; forwards, self-modified addresses
        sta @src+1
        lda r0H
        sta @src+2
        lda r1L
        sta @dst+1
        lda r1H
        sta @dst+2
        ldy #0
@fwd:   lda $FFFF
@src    = * - 3
        sta $FFFF
@dst    = * - 3
        inc @src+1
        bne @s
        inc @src+2
@s:     inc @dst+1
        bne @d
        inc @dst+2
@d:     lda mdCount
        bne @dec
        dec mdCount+1
@dec:   dec mdCount
        lda mdCount
        ora mdCount+1
        bne @fwd
        rts

Backward:
        clc                     ; the last byte of each area
        lda r0L
        adc r2L
        sta @src+1
        lda r0H
        adc r2H
        sta @src+2
        clc
        lda r1L
        adc r2L
        sta @dst+1
        lda r1H
        adc r2H
        sta @dst+2
@back:  lda @src+1              ; step back first: the addresses are one past
        bne @s
        dec @src+2
@s:     dec @src+1
        lda @dst+1
        bne @d
        dec @dst+2
@d:     dec @dst+1
        lda $FFFF
@src    = * - 3
        sta $FFFF
@dst    = * - 3
        lda mdCount
        bne @dec
        dec mdCount+1
@dec:   dec mdCount
        lda mdCount
        ora mdCount+1
        bne @back
        rts

; i_MoveData: .word source, destination, count follow the jsr.
i_MoveData:
        pla
        sta returnAddress
        pla
        sta returnAddress+1
        ldy #6
@args:  lda (returnAddress),y
        sta r0-1,y
        dey
        bne @args
        jsr MoveData
        php
        lda #7
        jmp DoInlineReturn
