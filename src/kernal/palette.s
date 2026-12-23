; The palette of a task (module 149; issue #19). A theme with a palette
; sets the Ultimate 64's 16 colours only while GeoUltra's desktop shows
; (the desktop's themefile.s: the Ultimate's own palette before a
; program, the theme's after it). A switch to another task (C= + RUN/STOP
; or the task list) happens inside the kernal, so the kernal keeps each
; task's palette: FE_PALETTE sets it (the desktop calls it, never the
; Ultimate directly), the task popup takes it away before a switch and
; gives the arriving task its own after (task.s, module 95). taskPal
; (task.s, resident: each snapshot keeps its own) says whether this task
; set one; the 48 bytes stay in REU bank 1 at PAL_SLOTS, per slot
; (docs/reference/ARCHITECTURE.md, "REU bank 1"). Commands as the
; ultimate-uci-oscar64 library's (docs/UCILIB_MANUAL.md: the control
; target's SET_PALETTE and RESET_PALETTE, firmware 3.15a on the U64).
; Without palette control (an Ultimate II+, VICE) the Ultimate says no or
; is not there: the state is kept all the same. Own code.
;
; Entries: 0 FE_PALETTE (engine.s): r0 = 16 colours of red, green and
; blue (48 bytes), or 0 for the Ultimate's own palette; X = 0, or
; DEV_NOT_FOUND without a Command Interface. 3 Leave, 6 Arrive (module
; 95): this task's palette taken away, given back; A kept.
; Destroys A (not for 3 and 6), X, Y, r0-r3.

        .include "geos.inc"
        .include "hw.inc"
        .include "engine.inc"

        .import SysRAMOp, uciPresent, taskPal, taskCur

UCI_CONTROL     = 4             ; the control target
SET_PALETTE     = $52
RESET_PALETTE   = $54
PAL_LEN         = 48            ; 16 colours of red, green and blue
PAL_SLOTS       = $E800         ; REU bank 1: per slot PAL_LEN bytes (to $E97F)
SYS_BANK        = 1
        .assert PAL_SLOTS + 8 * PAL_LEN <= $E980, error, "palette.s: PAL_SLOTS past its room"

        .segment "OVL149"
        .scope Mod149

        jmp OvPalette           ; entry 0
        jmp Leave               ; entry 3
        jmp Arrive              ; entry 6

; OvPalette: FE_PALETTE (above). The palette kept in this task's slot,
; then sent; 0: taskPal cleared, the Ultimate's own palette back.
OvPalette:
        lda argR0
        ora argR0+1
        sta taskPal             ; (nonzero: this task has its own)
        beq Reset
        lda argR0
        sta r0L
        lda argR0+1
        sta r0H
        ldy #0                  ; the command: the palette after its head
@c:     lda (r0),y
        sta cmdBuf+2,y
        iny
        cpy #PAL_LEN
        bne @c
        ldy #REU_STASH
        jsr Keep
        jmp Send

; Leave: the Ultimate's own palette while this task is away (when it has
; one: taskPal stays, Arrive sends it again). A kept.
Leave:  pha
        lda taskPal
        beq @r
        jsr Reset
@r:     pla
        rts

; Arrive: this task's palette back after a switch, when it has one. A
; kept.
Arrive: pha
        lda taskPal
        beq @r
        ldy #REU_FETCH
        jsr Keep
        jsr Send
@r:     pla
        rts

; Keep: Y = REU_STASH or REU_FETCH: cmdBuf's palette to or from this
; slot's place in bank 1. Destroys A, Y, r0-r3.
Keep:   lda #<(cmdBuf+2)
        sta r0L
        lda #>(cmdBuf+2)
        sta r0H
        lda taskCur             ; * 48: * 16 * 3
        asl a
        asl a
        asl a
        asl a
        sta r1L
        asl a
        clc
        adc r1L
        sta r1L
        lda #0
        adc #>PAL_SLOTS
        sta r1H
        lda #PAL_LEN
        sta r2L
        lda #0
        sta r2H
        lda #SYS_BANK
        sta r3L
        jmp SysRAMOp
        .assert <PAL_SLOTS = 0, error, "palette.s: Keep adds to the high byte only"

; Send: SET_PALETTE with cmdBuf's palette; Reset: RESET_PALETTE (PalUci:
; A = the command, X = its length; tests/desktop/d53.py stops there). X = 0,
; or DEV_NOT_FOUND without a Command Interface (the Ultimate's own "no",
; without palette control, is left: nothing changes then). Destroys A,
; Y.
Send:   lda #SET_PALETTE
        ldx #2 + PAL_LEN
        bne PalUci
Reset:  lda #RESET_PALETTE
        ldx #2
        PORT128 "palette: the VIC-II of an Ultimate 64 only; the VDC has none"
PalUci: sta cmdBuf+1
        stx cmdLen
        ldx #DEV_NOT_FOUND
        lda uciPresent
        beq @r
        lda #UCI_CONTROL
        sta cmdBuf
        lda CPU_PORT
        pha
        lda #RAM_IO
        sta CPU_PORT
        jsr UciCommand
        pla
        sta CPU_PORT
        ldx #0
@r:     rts

UCI_STAT_MAX    = 2
        .include "uci.inc"

palData:        .res 2 + ::PAL_LEN  ; the command (cmdBuf)
cmdBuf          = palData
cmdLen:         .byte 0
statBuf:        .res UCI_STAT_MAX + 1
dataEnd:        .word 0         ; (no reply data kept)

        .endscope
