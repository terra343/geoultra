; Task switching: each task its own current folder of the file engine, and
; the input driver in use now (Arrive, input.s)
; (module 173). The engine keeps one (FE_CWD, REU bank 1) for all tasks:
; after a switch it was the other task's, so a task's next name without a
; path meant a file in the other task's folder, and the desktop, which
; reads its list again on the way back (taskback.s), showed that folder
; (#99, tests/desktop/d23.py). Called in between by module 96
; (task.s): Commit and Resync there come here, and go on from here to
; modules 97 and 169. Own code.

        .include "geos.inc"
        .include "hw.inc"
        .include "engine.inc"

        .import OvlCall, SysRAMOp, taskCur, inputNow

CWDS            = $F000         ; REU bank 1: per task slot a page
                                ; (TASKS_MAX = 8: to $F7FF)

        .segment "OVL173"
        .scope Mod173

        jmp Leave               ; entry 0 (module 96, Commit)
        jmp Arrive              ; entry 3 (module 96, Resync)

; Leave: the current folder to this task's page; then the open VLIR
; file's changes to disk (module 97). Destroys A, X, Y, r0-r5.
Leave:  lda #>FE_CWD
        ldy #REU_FETCH
        jsr Page
        lda taskCur
        clc
        adc #>CWDS
        ldy #REU_STASH
        jsr Page
        jsr OvlCall             ; (a tail call)
        .byte 97, 6

; Arrive (the arriving task's RAM is in): its folder back to the engine;
; then the drives and the BAM as they are now (module 169). r0-r3 kept
; (the arriving task's). Destroys A, X, Y, r4.
Arrive: ldx #7
@save:  lda r0,x
        pha
        dex
        bpl @save
        lda taskCur
        clc
        adc #>CWDS
        ldy #REU_FETCH
        jsr Page
        lda #>FE_CWD
        ldy #REU_STASH
        jsr Page
        jsr Input
        ldx #0
@back:  pla
        sta r0,x
        inx
        cpx #8
        bne @back
        jsr OvlCall             ; (a tail call)
        .byte 169, 3

; Input: the input driver in use to this task's memory when it is another
; one than when the task left (input.s). Destroys A, X, Y, r0-r3.
Input:  lda #>INPUT_STATE       ; (its page: the count is at $80)
        ldy #REU_FETCH
        jsr Page
        lda buf + <INPUT_STATE
        cmp inputNow
        beq @end
        sta inputNow
        php
        sei                     ; (the interrupt calls it)
        lda #<MOUSE_BASE
        sta r0L
        lda #>MOUSE_BASE
        sta r0H
        lda #<INPUT_REU
        sta r1L
        lda #>INPUT_REU
        sta r1H
.if ::MACHINE = 64
        lda #$7A                ; (to $FFF9: the vectors after it)
.else
        lda #$80
.endif
        sta r2L
        lda #1
        sta r2H
        sta r3L
        ldy #REU_FETCH
        jsr SysRAMOp
        plp
@end:   rts

; Page: buf <-> page A of REU bank 1, Y the command.
Page:   sta r1H
        lda #<buf
        sta r0L
        lda #>buf
        sta r0H
        lda #0
        sta r1L
        sta r2L
        lda #1                  ; (256 bytes; and the bank)
        sta r2H
        sta r3L
        jmp SysRAMOp
        .assert <FE_CWD = 0 && <CWDS = 0 && FE_BANK = 1, error, "taskcwd.s: whole pages of bank 1"

buf:    .res 256                ; (between two calls only: no nested
                                ; overlay call fetches the module anew)

        .assert * - $9D80 <= $01F0, error, "module 173 too large"
        .endscope
