; The C128's tasks and hibernation: what a session is, put away in the REU
; and fetched back (docs/design/C128.md, "Tasks and hibernation"). A slot has
; two REU banks: A (TASK_BANK_A + n) RAM block 1, B (TASK_BANK_B + n) block 0
; up to $9FFF, the 80-column picture and block 0's kernal variables. Module
; 177 the picture, 178 the memory. Used by task.s and hibernate.s. Empty for
; the C64. Own design and code.

        .include "geos.inc"

.if MACHINE = 128
        .include "vdc.inc"             ; (hw.inc too)
        .include "task128.inc"
        .import taskCur, OvlCall, FarToB0, B0_Show, TempHideMouse, SetColorMode
        .import SysRAMOp
        .import __VDCDATA_LOAD__, __VDCDATA_SIZE__, __VDCLODATA_LOAD__, __VDCLODATA_SIZE__

; Bank B
PIC             = $A000         ; the bitmap, VDC $0000-$3FFF (the last page:
                                ; pages, below)
PIC_CARDS       = $DF00         ; the colour cards, VDC $4000 up (8,000 at most)
B_DATA          = $FE40         ; the variables of block 0's kernal
B_LODATA        = $FF20
        .assert PIC_CARDS + 8000 <= B_DATA, error, "task128.s: the cards run into the variables"
        .assert B_DATA + __VDCDATA_SIZE__ <= B_LODATA, lderror, "task128.s: VDCDATA too long"
        .assert B_LODATA + __VDCLODATA_SIZE__ <= $FFFF, lderror, "task128.s: VDCLODATA too long"

        .segment "OVL177"
        .scope Mod177

        jmp Out                 ; entry 0 (PicOut)
        jmp In                  ; entry 3 (PicIn)
        jmp Arrive              ; entry 6 (PicArrive)
        jmp NoReq               ; entry 9 (module 95)

BUF             = $2000         ; the program's memory, lent for the copy
BUF_PAGES       = $20

; Arrive: the screen of the session that has just come back (taskCur,
; graphMode, vdcClrMode): 40 or 80 columns on, the speed with it, the
; picture. Interrupts off. Destroys A, X, Y, r5.
Arrive: lda CPU_PORT
        pha
        lda #RAM_ALL
        sta CPU_PORT
        jsr Show
        bit graphMode
        bpl @note
        lda vdcClrMode          ; (its registers; the cards are In's)
        jsr SetColorMode
        jsr In
        pla
        sta CPU_PORT
        rts
@note:  pla
        sta CPU_PORT
        jsr OvlCall             ; (40 columns: a text on the other screen,
        .byte 182, 0            ; sidenote.s; a tail call)
Show:   jsr FarToB0
        .addr B0_Show - 1

; Out, In: the 80-column picture to the current slot's bank B, and back; in
; 40 columns nothing. The pointer and the sprites are off the picture then
; (MainLoop draws them again). The bytes go through BUF, whose own stay in
; bank A meanwhile. Interrupts are off for about 0.2 s. Destroys A, X, Y.
Out:    lda #REU_STASH
        .byte $2C               ; (skips the lda)
In:     lda #REU_FETCH
        bit graphMode
        bmi :+
        rts
:       sta way
        lda CPU_PORT
        pha
        php
        sei
        lda #RAM_ALL
        sta CPU_PORT
        jsr TempHideMouse
        lda #RAM_IO
        sta CPU_PORT
        lda #REU_STASH
        jsr BufDma
        ldx #0
@piece: stx piece
        lda pages,x
        cpx #PIECE_CARDS
        bne :+
        ldy vdcClrMode
        lda cardPages,y
        beq @done               ; (monochrome, or mode 1: in the first two)
:       sta count
        lda way
        cmp #REU_STASH
        beq @out
        jsr PicDma
        jsr Seek
        jsr ToVdc
        jmp @next
@out:   jsr Seek
        jsr FromVdc
        jsr PicDma
@next:  ldx piece
        inx
        cpx #PIECES
        bne @piece
@done:  lda #REU_FETCH
        jsr BufDma
        plp
        pla
        sta CPU_PORT
        rts

; Seek: the VDC's address = this piece's. Destroys A, X, Y.
Seek:   ldy piece
        ldx #VDCR_ADDR_HI
        stx vdcAddr
        VdcWait
        lda vdcHi,y
        sta vdcData
        inx
        stx vdcAddr
        VdcWait
        lda #0
        sta vdcData
        lda #VDCR_DATA
        sta vdcAddr
        ldx count
        ldy #0
        rts

; FromVdc, ToVdc: X pages between BUF and the VDC; Y = 0. Destroys A, X, Y.
FromVdc:
        lda #>BUF
        sta @to+2
@b:     VdcWait
        lda vdcData
@to:    sta BUF,y
        iny
        bne @b
        inc @to+2
        dex
        bne @b
        rts
ToVdc:  lda #>BUF
        sta @from+2
@from:  lda BUF,y
        VdcWait
        sta vdcData
        iny
        bne @from
        inc @from+2
        dex
        bne @from
        rts

; BufDma: A = REU command: BUF and its place in bank A. PicDma: command way,
; this piece's pages: BUF and bank B. Destroys A, X.
BufDma: pha
        lda #>BUF
        sta reuAddr+1
        lda #BUF_PAGES
        sta reuLen+1
        lda #0
        sta reuLen
        sta reuAddr
        lda #TASK_BANK_A
        bne Dma                 ; (always)
PicDma: ldx piece
        lda picHi,x
        sta reuAddr+1
        lda count
        sta reuLen+1
        lda #0
        sta reuLen
        sta reuAddr
        cpx #PIECE_CARDS        ; (the cards' last page is not whole)
        bne :+
        ldx vdcClrMode
        lda cardRest,x
        beq :+
        sta reuLen
        dec reuLen+1
:       lda way
        pha
        lda #TASK_BANK_B
Dma:    clc
        adc taskCur
        sta reuAddr+2
        lda #<BUF
        sta reuC64
        lda #>BUF
        sta reuC64+1
        lda #0
        sta reuCtrl
        pla
        REU_RUN
        rts

; NoReq: no path waiting for a new task (task.s REQ's first byte 0; moved
; here from module 95 for room). Destroys A, X, Y, r0-r3.
NoReq:  lda #0
        sta zero
        lda #<zero
        sta r0L
        lda #>zero
        sta r0H
        lda #<TASK_REQ
        sta r1L
        lda #>TASK_REQ
        sta r1H
        lda #1
        sta r2L
        lda #0
        sta r2H
        lda #1                  ; (REU bank 1)
        sta r3L
        ldy #REU_STASH
        jmp SysRAMOp

PIECES          = 3
PIECE_CARDS     = 2
vdcHi:          .byte $00, $20, $40
picHi:          .byte >PIC, >PIC + $20, >PIC_CARDS
pages:          .byte $20, $20, 0      ; (the second: with mode 1's last cells,
                                        ; to $3F5F; its last page in bank B is
                                        ; the cards' first, in the other modes
                                        ; written over by them)
cardPages:      .byte 0, 0, 8, 16, 32           ; by colour mode, rounded up
cardRest:       .byte 0, 0, <2000, <4000, <8000 ; bytes in the last page
        .assert PIC_CARDS = PIC + $3F00 && <PIC = 0 && <PIC_CARDS = 0 && <BUF = 0, error, "task128.s: whole pages"
        .assert BUF_PAGES >= $20, error, "task128.s: BUF"
way:            .byte 0         ; REU_STASH: out, REU_FETCH: in
piece:          .byte 0
count:          .byte 0         ; its pages
zero:           .byte 0

        .endscope

; ======================================================================

        .segment "OVL178"
        .import StartMode, StartNote
        .scope Mod178

ModStart:
        jmp Out                 ; entry 0 (SnapOut)
        jmp In                  ; entry 3 (SnapIn)
        jmp StartMode           ; entry 6 (twoscreens.s, the module's rest; that
        jmp StartNote           ; entry 9  file comes after this one by name)
        .assert ModStart = $9D80, lderror, "task128.s: module 178's jump list must come first"

; Out: both RAM blocks to slot A's banks. Returns A = 0 (Z set); when In
; fetches the slot later, once more, with A = 1, in the memory of then.
; In: slot A's memory back; returns from its Out. Interrupts off, the
; picture and the VIC-II's registers are the caller's business; leaves I/O
; visible. Destroys A, X, Y.
;
; From the first fetch on nothing but this module is used, no stack, no zero
; page: block 0's part brings another stack. The module's bytes are fetched
; too, last, and are the same but for its variables, which are the other
; session's then: sp is its stack pointer. Y holds the result all along.
In:     ldy #1
        ldx #REU_FETCH_FF00
        bne Both                ; (always)
Out:    ldy #0
        ldx #REU_STASH_FF00
Both:   stx cmd
        sta slot
        tsx
        stx sp
        lda #RAM_IO
        sta CPU_PORT
        lda vicSpeed
        sta speed
        lda #0                  ; 1 MHz for the REU
        sta vicSpeed
        lda vicCtrl1            ; the VIC-II's picture off, below its last
        and #$7F                ; line: it would show block 0 meanwhile
        sta ctrl
@low:   bit vicCtrl1
        bpl @low
        and #<~VIC_ON
        sta vicCtrl1
        ldx #LAST
@part:  lda parts + P_RAM,x     ; the RAM block the REU sees
        sta mmuRam
        lda parts + P_ADDR,x
        sta reuC64
        lda parts + P_ADDR + 1,x
        sta reuC64+1
        lda parts + P_REU,x
        sta reuAddr
        lda parts + P_REU + 1,x
        sta reuAddr+1
        lda parts + P_BANK,x
        clc
        adc slot
        sta reuAddr+2
        lda parts + P_LEN,x
        sta reuLen
        lda parts + P_LEN + 1,x
        sta reuLen+1
        lda #0
        sta reuCtrl
        lda cmd
        sta reuCmd
        lda #RAM_ALL            ; (this write starts it)
        sta CPU_PORT
        lda #RAM_IO
        sta CPU_PORT
        txa
        sec
        sbc #PART_LEN
        tax
        bcs @part
        ldx sp                  ; (the other session's from here on)
        txs
        lda ctrl
        sta vicCtrl1
        lda speed
        sta vicSpeed
        tya
        rts

VIC_ON          = $10           ; vicCtrl1: the picture on
RAM_SEES_B0     = %00000000     ; mmuRam: the VIC-II's and the REU's block,
RAM_SEES_B1     = %01000000     ; no common RAM

; The DMAs, the last one first; block 1's, with this module, at the end.
; The MMU's $FF00-$FF04 and block 1's hidden pages 0 and 1 are left out.
P_RAM           = 0
P_ADDR          = 1
P_REU           = 3
P_LEN           = 5
P_BANK          = 7
PART_LEN        = 8
.macro  PART ram, from, reu, len, bank
        .byte ram
        .word from, reu, len
        .byte bank
.endmacro
parts:  PART RAM_SEES_B1, $0200, $0200, $FF00 - $0200, TASK_BANK_A
        PART RAM_SEES_B1, $FF05, $FF05, $10000 - $FF05, TASK_BANK_A
        PART RAM_SEES_B0, __VDCLODATA_LOAD__, B_LODATA, __VDCLODATA_SIZE__, TASK_BANK_B
        PART RAM_SEES_B0, __VDCDATA_LOAD__, B_DATA, __VDCDATA_SIZE__, TASK_BANK_B
        PART RAM_SEES_B0, $0000, $0000, $A000, TASK_BANK_B
LAST            = * - parts - PART_LEN

cmd:            .byte 0
slot:           .byte 0
sp:             .byte 0
ctrl:           .byte 0         ; vicCtrl1 and
speed:          .byte 0         ; vicSpeed, as they were

        .endscope
.endif
