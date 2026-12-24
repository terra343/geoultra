; vdctest.s - the test ROM of the 80-column drawing (src/vdc/), for x128
; (tests/vdc/vdc.py, make test-vdc). It puts the drawing into RAM block 0 at
; $E000 and waits; the Python test writes the screens and the inputs, sets
; the PC to Driver and compares what comes out.
;
; The set-up is the system's (docs/design/C128.md): the program in RAM block
; 1, zero page and stack in block 0, 16 KB of common RAM at the top during
; a call. In BOTH, the same in both blocks: the driver, the stub FarCall,
; the interrupt entry.
;
; At PARAMS in block 1: +0 A, +1 X, +2 Y, +3 flags for the call; +4 what came
; back: A, X, Y, flags; +8 the time, 32 bits, in cycles of 1 MHz, counting
; down from $FFFFFFFF; +12 interrupts that came (word); +14 1 when the ROM
; is ready. farTarget (block 0) = the routine; irqSprites (both blocks): not
; 0: every interrupt calls VdcSprites.

        .include "geos.inc"
        .include "vdc.inc"

        .export Program, Driver, DriverStop, farTarget, irqSprites
        .import VdcInit, VdcSprites
        .import __TESTBOTH_LOAD__, __TESTBOTH_RUN__
        .import __VDCCODE_LOAD__, __VDCCODE_RUN__, __VDCDATA_RUN__, __VDCDATA_SIZE__

PARAMS          = $5F00
PAR_RESULT      = PARAMS + 4
PAR_TIME        = PARAMS + 8
PAR_IRQS        = PARAMS + 12
PAR_READY       = PARAMS + 14

RAM_BLOCK0      = %00111110
COMMON_OFF      = %01000000
COMMON_TOP_16K  = %01001011
TEMP            = $3000         ; block 0: the drawing on its way
DRAW_PAGES      = $20
BOTH_PAGES      = 2
CPU_VECTORS     = $FFFA

CIA_IRQS_OFF    = $7F
CIA_TIMER_STOP  = $08
CIA_TIMER_RUN   = $11           ; load, start, continuous
CIA_COUNT_A     = $51           ; timer B: the same, counts timer A
CIA_IRQ_TIMER   = $81
IRQ_CYCLES      = 1997          ; of 1 MHz, between two interrupts
cia1TimerA      = $DC04
cia2TimerA      = $DD04
cia2TimerB      = $DD06

src             = $02
dst             = $04
count           = $06
FarPut          = $80           ; code

        .segment "PROGRAM"

Program:
        sei
        lda #0
        sta vicCtrl1            ; the VIC-II's screen off, 2 MHz
        lda #1
        sta vicSpeed
        lda #<__TESTBOTH_LOAD__ ; out of the ROM into RAM
        sta src
        lda #>__TESTBOTH_LOAD__
        sta src+1
        lda #<TEMP
        sta dst
        lda #>TEMP
        sta dst+1
        ldx #DRAW_PAGES + BOTH_PAGES
        jsr CopyPages
        lda #RAM_BLOCK0
        sta mmuConfig
        lda #COMMON_OFF
        sta mmuRam
        lda #<(__VDCCODE_LOAD__ - __TESTBOTH_LOAD__ + TEMP)
        sta src
        lda #>(__VDCCODE_LOAD__ - __TESTBOTH_LOAD__ + TEMP)
        sta src+1
        lda #0
        sta dst
        lda #>__VDCCODE_RUN__
        sta dst+1
        ldx #DRAW_PAGES - 1     ; (not $FF00)
        jsr CopyPages

        ldx #farPutEnd - farPutCode - 1
@zp:    lda farPutCode,x
        sta FarPut,x
        dex
        bpl @zp
        lda #<TEMP              ; the common part to both blocks
        sta src
        lda #>TEMP
        sta src+1
        lda #<__TESTBOTH_RUN__
        sta dst
        lda #>__TESTBOTH_RUN__
        sta dst+1
        ldy #0
        lda #BOTH_PAGES
        sta count
@both:  lda (src),y
        sta (dst),y
        ldx #RAM_IO
        jsr FarPut
        iny
        bne @both
        inc src+1
        inc dst+1
        dec count
        bne @both
        lda #<CPU_VECTORS
        sta dst
        lda #>CPU_VECTORS
        sta dst+1
        ldy #5
@vec:   lda vectors,y
        sta (dst),y
        ldx #RAM_IO
        jsr FarPut
        dey
        bpl @vec
        jmp Start

CopyPages:
        ldy #0
@byte:  lda (src),y
        sta (dst),y
        iny
        bne @byte
        inc src+1
        inc dst+1
        dex
        bne @byte
        rts

; FarPut: A to (dst),y in the block of mmuConfig X, then block 0 again.
farPutCode:
        stx mmuConfig
        sta (dst),y
        ldx #RAM_BLOCK0
        stx mmuConfig
        rts
farPutEnd:
vectors:
        .word IrqRti, Irq, Irq
        .segment "STRINGS"      ; (boot128.s copies up to its end)
        .byte 0

        .segment "TESTBOTH"

Start:  lda #RAM_IO             ; the program: block 1
        sta mmuConfig
        lda #1
        sta PAR_READY
DriverStop:
        jmp DriverStop

; Driver: one call, timed. Interrupts as the caller's flags in PARAMS + 3.
Driver: ldx #$FF
        txs
        sei
        lda #CIA_IRQS_OFF
        sta cia1Icr
        lda cia1Icr
        lda #<IRQ_CYCLES
        sta cia1TimerA
        lda #>IRQ_CYCLES
        sta cia1TimerA+1
        lda #CIA_IRQ_TIMER
        sta cia1Icr
        lda #CIA_TIMER_RUN
        sta cia1CtrlA
        lda #0
        sta PAR_IRQS
        sta PAR_IRQS+1
        lda #$FF
        ldx #3
@timer: sta cia2TimerA,x
        dex
        bpl @timer
        lda PARAMS+3
        pha
        ldx PARAMS+1
        ldy PARAMS+2
        lda #CIA_COUNT_A
        sta cia2CtrlB
        lda #CIA_TIMER_RUN
        sta cia2CtrlA
        lda PARAMS
        plp
        jsr FarCall
        php
        sei
        pha
        lda #CIA_TIMER_STOP
        sta cia2CtrlA
        pla
        sta PAR_RESULT
        stx PAR_RESULT+1
        sty PAR_RESULT+2
        pla
        sta PAR_RESULT+3
        ldx #3
@time:  lda cia2TimerA,x
        sta PAR_TIME,x
        dex
        bpl @time
        lda #CIA_IRQS_OFF
        sta cia1Icr
        jmp DriverStop

; FarCall: the routine farTarget of block 0, with common RAM on meanwhile.
; All registers and flags go in and out. I/O must be visible.
FarCall:
        php
        pha
        lda #COMMON_TOP_16K
        sta mmuRam              ; the next byte comes from block 0
        pla
        plp
        jsr @go
        php
        pha
        lda #COMMON_OFF
        sta mmuRam              ; and from here from block 1
        pla
        plp
        rts
@go:    jmp (farTarget)
farTarget:
        .word 0
irqSprites:
        .byte 0

; Irq: into block 1 without common RAM, back to what was visible.
Irq:    pha
        txa
        pha
        tya
        pha
        lda mmuConfig
        pha
        lda #RAM_IO
        sta mmuConfig
        lda mmuRam
        pha
        lda #COMMON_OFF
        sta mmuRam
        lda cia1Icr
        inc PAR_IRQS
        bne :+
        inc PAR_IRQS+1
:       lda irqSprites
        beq :+
        lda #COMMON_TOP_16K
        sta mmuRam
        jsr VdcSprites
:       pla
        sta mmuRam
        pla
        sta mmuConfig
        pla
        tay
        pla
        tax
        pla
IrqRti: rti
