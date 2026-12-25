; REU for programs beyond their own (overlay module 151; the user's
; decisions of 2026-12-13, docs/reference/ARCHITECTURE.md "REU map").
; The legacy area (reumap.inc, from legacyFirst to bank 255) holds each
; task slot's own area (ownBanks, legacy=) and above them the pool. At
; every program start (StartAppl) a program borrows from the pool up to
; maxBanks in all (reumax=, 2 MB by default): its ramExpSize grows by the
; banks it got, DoRAMOp (reu.s) maps its banks from ownBanks on to
; lentBase. GeoUltra's own programs (class "GU ..." and gush) borrow
; nothing. What a slot borrowed goes back at its next program start and
; when the task is closed (task.s). The print queue uses the rest of the
; pool from bank 255 down, at least spoolMin banks more than its own two
; (spool=): while it is empty, its ring is fitted to what is not lent;
; while it holds jobs, a program borrows only below it.
; LEND_TABLE (REU bank 1, $E980): per slot the first bank lent (8 bytes),
; then the number (8 bytes). Own code.

        .include "geos.inc"
        .include "kcalls.inc"
        .include "hw.inc"
        .include "reumap.inc"

        .export Lend, LEND_TABLE, LEND_LEN
.if MACHINE = 64
        .export LendFree, LendTop
.endif
        .import OvlCall, SysRAMOp, taskCur, taskSlots, legacyFirst
        .import ownBanks, maxBanks, lentBase, spoolExtra, spoolBase, spoolMin

LEND_TABLE      = $E980         ; REU bank 1 (ARCHITECTURE.md, bank 1's map)
SYS_BANK        = 1
TASKS_MAX       = 8
LEND_LEN        = TASKS_MAX * 2 ; (init.s clears it at the cold start)


        .segment "KCODE"

; Lend (StartAppl): this task's program gets its REU; LendFree (task.s,
; a task closed: slot X): that slot's banks back; LendTop (hibernate.s
; Parts): A = the legacy banks to save, at least A as given, up to the
; last bank lent. Module 151; they keep nothing in the module that a
; nested overlay call would lose (SysRAMOp is resident).
Lend:   jsr OvlCall
        .byte 151, 0
.if MACHINE = 64                        ; (C128: in the module that calls it, no room in KCODE)
LendFree:
        jsr OvlCall
        .byte 151, 3
LendTop:
        jsr OvlCall
        .byte 151, 6
.endif

        .segment "OVL151"
        .scope Mod151

        jmp OvLend              ; entry 0
        jmp OvFree              ; entry 3
        jmp OvTop               ; entry 6

; OvLend: this slot's banks back; then, unless the program is GeoUltra's
; own, the pool's longest free run below the queue, up to what it may
; have; the queue's ring fitted when it is empty. Destroys A, X, Y,
; r0-r3.
OvLend: jsr QEmpty              ; (spool.s, a nested overlay call: first,
        lda #0                  ; before anything is kept in this module)
        rol a
        sta empty               ; (1: the queue empty)
        lda ownBanks
        sta ramExpSize
        lda #0
        sta lentBase
        ldx taskCur
        jsr Give                ; (table fetched, this slot cleared)
        jsr OwnProg
        bcs @done
        lda maxBanks            ; what it may borrow
        sec
        sbc ownBanks
        bcc @done
        beq @done
        sta want
        jsr Map                 ; poolLo, poolHi
        jsr Longest             ; best, bestLen
        lda bestLen
        beq @done
        cmp want
        bcc :+
        lda want
:       ldx taskCur
        sta table + TASKS_MAX,x
        clc
        adc ramExpSize
        sta ramExpSize
        lda best
        sta table,x
        sta lentBase
@done:  jsr Store
        jmp Ring

; OvFree: slot X's banks back, the ring fitted.
OvFree: jsr Give
        jsr Store
        ; (falls into Ring)

; Ring: the queue's ring may take the pool above the last lent bank
; (spool.s Fit, module 105: only while the queue is empty). Its call is
; the last thing done here (a tail call).
Ring:   jsr PoolLo
        beq @end                ; (no pool)
        sta best                ; the ring's lowest bank: above every run
        ldx #TASKS_MAX - 1
@slot:  lda table + TASKS_MAX,x
        beq @next
        clc
        adc table,x
        cmp best
        bcc @next
        sta best
@next:  dex
        bpl @slot
        lda best
        jmp SpoolFit
@end:   rts

; OvTop: A = the legacy banks hibernation saves (module 98's count): at
; least up to the end of every slot's lent run.
OvTop:  sta top
        jsr Fetch
        ldx #TASKS_MAX - 1
@slot:  lda table + TASKS_MAX,x
        beq @next
        clc
        adc table,x             ; (its end, a bank number)
        sec
        sbc legacyFirst         ; (banks from the area's start)
        cmp top
        bcc @next
        sta top
@next:  dex
        bpl @slot
        lda top
        rts

; Give: the table fetched, slot X's run cleared.
Give:   stx slot
        jsr Fetch
        ldx slot
        lda #0
        sta table,x
        sta table + TASKS_MAX,x
        rts

; OwnProg: C set when the program in fileHeader is GeoUltra's own (its
; class "GU " or "gush"): they need no REU beyond their own.
OwnProg:
        ldx #0
        lda fileHeader + O_GHFNAME
        cmp #'G'
        bne @gush
        lda fileHeader + O_GHFNAME + 1
        cmp #'U'
        bne @no
        lda fileHeader + O_GHFNAME + 2
        cmp #' '
        beq @yes
@no:    clc
        rts
@gush:  lda fileHeader + O_GHFNAME,x
        cmp GushName,x
        bne @no
        inx
        cpx #4
        bne @gush
@yes:   sec
        rts

; Map: poolLo = the first bank after the slots' own areas, poolHi = the
; queue's lowest bank while it holds jobs, else 256 - spoolMin (its part
; never lent); both 0 when there is no pool.
Map:    jsr PoolLo
        beq @none
        lda empty
        bne @empty
        lda spoolExtra          ; jobs waiting: below the ring
        beq @empty
        lda spoolBase
        bne @hi
@empty: lda #0                  ; 256 - spoolMin
        sec
        sbc spoolMin
@hi:    sta poolHi
        cmp poolLo
        bcs @end
@none:  lda #0
        sta poolLo
        sta poolHi
@end:   rts

; Longest: best = the first bank of the longest free run between poolLo
; and poolHi, bestLen its length (0: none). The candidates: poolLo and
; the end of every other slot's run; a candidate inside a run is none,
; its run reaches the next run's start or poolHi.
Longest:
        lda #0
        sta bestLen
        ldx #TASKS_MAX          ; X = 8: poolLo, then the runs' ends
@cand:  cpx #TASKS_MAX
        bne :+
        lda poolLo
        bne @try                ; (always: poolLo is not 0 here)
:       lda table + TASKS_MAX,x
        beq @next
        clc
        adc table,x
@try:   sta start
        cmp poolLo
        bcc @next
        cmp poolHi
        bcs @next
        lda poolHi              ; end = the lowest run start above it, or
        sta n                   ; poolHi; inside a run: no candidate
        ldy #TASKS_MAX - 1
@run:   lda table + TASKS_MAX,y
        beq @rnext
        lda table,y
        cmp start
        beq @next               ; (starts here: inside)
        bcs @above
        clc                     ; below: does it reach past start?
        adc table + TASKS_MAX,y
        cmp start
        beq @rnext
        bcs @next               ; (inside it)
        bcc @rnext
@above: cmp n
        bcs @rnext
        sta n
@rnext: dey
        bpl @run
        lda n                   ; its length
        sec
        sbc start
        cmp bestLen
        bcc @next
        beq @next
        sta bestLen
        lda start
        sta best
@next:  dex
        bpl @cand
        rts

; PoolLo: A = poolLo = the first bank after the slots' own areas, Z set
; when there is none (0).
PoolLo: lda legacyFirst
        ldx taskSlots
@own:   clc
        adc ownBanks
        bcs @none
        dex
        bne @own
        bcc @set                ; (always: the last adc carried nothing)
@none:  lda #0
@set:   sta poolLo
        tax                     ; (Z: as A; not BIT's skip, which sets Z)
        rts

; QEmpty, SpoolFit: spool.s module 105 (the queue's own header).
QEmpty: jsr OvlCall
        .byte 105, 3
SpoolFit:
        jsr OvlCall
        .byte 105, 6

; Fetch / Store: the lend table <-> table.
Fetch:  ldy #REU_FETCH
        .byte $2C               ; (bit abs: skips the ldy)
Store:  ldy #REU_STASH
        lda #<table
        sta r0L
        lda #>table
        sta r0H
        lda #<LEND_TABLE
        sta r1L
        lda #>LEND_TABLE
        sta r1H
        lda #TASKS_MAX * 2
        sta r2L
        lda #0
        sta r2H
        lda #SYS_BANK
        sta r3L
        jmp SysRAMOp

GushName:       .byte "gush"
table:          .res ::TASKS_MAX * 2
slot:           .byte 0
want:           .byte 0
best:           .byte 0
bestLen:        .byte 0
start:          .byte 0
n:              .byte 0
top:            .byte 0
poolLo:         .byte 0
poolHi:         .byte 0
empty:          .byte 0         ; (OvLend: the queue empty, 1)

        .endscope
