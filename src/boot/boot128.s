; GeoUltra 128 boot ROM: bank 0 of the Ultimate's C128 cartridge (CRT type
; 1, subtype 2: external function ROM, 32 KB banks at $8000-$FFFF).
;
; The C128's KERNAL finds "CBM" at $8007 with ID 1 and calls $8000 at every
; reset, before its own IOINIT, RESTOR and CINT: no chip is set up yet
; (docs/design/C128.md "Cartridge start"). So nothing of the KERNAL is
; used, and we never return: this part sets the MMU, the port and the
; chips itself, copies the program to RAM and starts it there.
; For now the program is the test screen (probe128.s); the loader of the
; system comes in its place after 1.0.

        .include "hw.inc"
        .assert MACHINE = 128, error, "boot128.s: the C128's boot ROM (boot.s: the C64's)"

        .import __PROGRAM_LOAD__, __PROGRAM_RUN__
        .import __STRINGS_LOAD__, __STRINGS_SIZE__
        .import Program

AUTOSTART       = 1             ; the header's ID: start at reset
CIA_IRQS_OFF    = $7F
CIA_TIMER_STOP  = $08           ; stopped, one-shot
VIC_REGS        = $31           ; $D000-$D030
VIC_TEXT_ON     = $1B
VIC_40_COLUMNS  = $08
VIC_TEXT_LOWER  = $17           ; screen $0400, characters $1800 (ROM)

src             = $FB           ; pointers of the copy
dst             = $FD

        .segment "HEADER"
        jmp Cold                ; cold start (called through JSRFAR)
        jmp Cold                ; warm start
        .byte AUTOSTART
        .byte "CBM"             ; ($43 $42 $4D)

        .segment "STARTUP"

; Cold: from the KERNAL's reset (or any other state): the C128 to a known
; state, the program copied to RAM and started. Input: the cartridge
; visible at $8000. Does not return.
Cold:   sei
        cld
        lda #MMU_CART           ; the KERNAL's bank 8, whoever called us
        sta mmuConfig
        ldx #$FF
        txs
        lda #MMU_MODE_128
        sta mmuMode
        lda #MMU_COMMON_1K
        sta mmuRam
        lda #0                  ; pages 0 and 1 at their own place
        sta mmuPage0Hi
        sta mmuPage0Lo
        sta mmuPage1Hi
        lda #1
        sta mmuPage1Lo
        lda #PORT_128
        sta PORT_8502
        lda #PORT_DDR_128
        sta PORT_DDR

        lda #CIA_IRQS_OFF       ; CIAs: no interrupts, timers stopped
        sta cia1Icr
        sta cia2Icr
        lda cia1Icr             ; (a pending one is dropped)
        lda cia2Icr
        lda #CIA_TIMER_STOP
        sta cia1CtrlA
        sta cia1CtrlB
        sta cia2CtrlA
        sta cia2CtrlB
        lda #$FF                ; keyboard: columns out, rows in
        sta cia1DdrA
        lda #0
        sta cia1DdrB
        lda #$07                ; VIC-II bank 0, the serial bus let go
        sta cia2PortA
        lda #$3F
        sta cia2DdrA

        ldx #VIC_REGS - 1       ; VIC-II: 1 MHz, no sprites, no interrupts,
        lda #0                  ; black; then the text screen
@vic:   sta vicSpr0X,x
        dex
        bpl @vic
        stx vicIrq              ; ($FF: every pending one acknowledged)
        stx vicKeyLines
        sta sidVolume
        lda #VIC_TEXT_ON
        sta vicCtrl1
        lda #VIC_40_COLUMNS
        sta vicCtrl2
        lda #VIC_TEXT_LOWER
        sta vicMemPtr

        lda #<__PROGRAM_LOAD__  ; the program and its strings to RAM
        sta src
        lda #>__PROGRAM_LOAD__
        sta src+1
        lda #<__PROGRAM_RUN__
        sta dst
        lda #>__PROGRAM_RUN__
        sta dst+1
        ldx #>(__STRINGS_LOAD__ + __STRINGS_SIZE__ - __PROGRAM_LOAD__ + $FF)
        ldy #0
@copy:  lda (src),y
        sta (dst),y
        iny
        bne @copy
        inc src+1
        inc dst+1
        dex
        bne @copy
        jmp Program

; Interrupts while the cartridge is at $C000-$FFFF take their vectors from
; it. RESTORE's NMI goes back at once. An IRQ can only be one that was
; waiting when the KERNAL called us, and it comes before Cold's sei: at
; power-on BASIC runs until the Ultimate is ready and resets the C128,
; which leaves the VIC-II's raster interrupt on, and JSRFAR calls with
; interrupts allowed. Going back would let it in again for ever (the
; C128's hang after power-on, 2026-12-23), so it goes to Cold, which
; switches every source off. (A BRK comes here too: a fresh start.)
CartNmi:
        rti

        .segment "VECTORS"
        .word CartNmi, Cold, Cold       ; NMI, reset, IRQ and BRK
