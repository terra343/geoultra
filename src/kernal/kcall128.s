; The C128's KERNAL for programs, at $FF90-$FFE9 as in GEOS 128 (issue #160).
; A program of GEOS 128 that talks to a drive itself calls InitForIO and then
; the KERNAL at its usual addresses (GeoDOS 64: SETNAM, OPEN, CHKIN, LISTEN,
; ACPTR ...), though it runs in RAM block 1 with no ROM in sight. So each
; entry is `jsr KcEnter`: the ROM and the bottom 4 KB of RAM block 0, where
; the KERNAL's variables are, are shown, the ROM's routine is called, and the
; program's view comes back. A, X, Y and the flags go through both ways.
; That GEOS 128 has such a table, for which addresses, and with this memory
; configuration: from reading mist64/geos (kernal/start, C128); no code used.
; Not here: $FF81-$FF8D (they set up the machine) and $FFEA-$FFF3 (no room;
; no program seen that calls them).
;
; The work is done in block 0's page 2, BASIC's input buffer (KCLOW), seen
; while the 4 KB are common; KcSetup, once at the cold start, also gives the
; KERNAL its vectors and its routines in RAM, from the ROM.

.if MACHINE = 128

        .include "geos.inc"
        .include "hw.inc"

        .export KcSetup

KC_FIRST        = $FF90
KC_ENTRIES      = 30
RAM_B1          = %01000000     ; mmuRam: the program's (no common RAM)
RAM_B1_LOW      = RAM_B1 | %0101        ; 4 KB common at the bottom: block 0's
; The ROM's tables and its routines for the common RAM ("Mapping the
; Commodore 128": RESTOR's table, INDFET and the others, the DMA's start)
ROM_VECTORS     = $E073
VECTORS         = $0314
ROM_COMMON      = $F800
COMMON          = $02A2
COMMON_LEN      = 90
ROM_DMA         = $F85A
DMA_RAM         = $03F0
DMA_LEN         = 13
TIMOUT          = $0A0E         ; the serial bus's timeouts on
RS232_ON        = $0A0F         ; LISTEN waits until it is 0

        .segment "KCTABLE"

        .assert * = KC_FIRST, lderror, "kcall128.s: the table at $FF90"
        .repeat KC_ENTRIES
        jsr KcEnter
        .endrepeat

KcEnter:                        ; an interrupt here is harmless: it keeps
        pha                     ; mmuRam (irq.s)
        lda #RAM_B1_LOW
        sta mmuRam
        jmp KcCall
KcLeave:
        sta mmuRam
        pla
        plp
        rts

        .segment "KCLOW"

; KcCall: on the stack A, the entry + 2 and the program's return address. The
; ROM's routine runs with interrupts off, as its own handler would not do.
KcCall: php
        sei
        stx kcX
        lda CPU_PORT
        sta kcPort
        tsx
        lda $0103,x
        sec
        sbc #2
        sta @to + 1
        lda #ROM_IO
        sta CPU_PORT
        lda $0101,x             ; the program's carry and A
        lsr a
        lda $0102,x
        ldx kcX
@to:    jsr $FF00               ; (changed above)
        php
        stx kcX
        sta kcA
        lda kcPort
        sta CPU_PORT
        pla                     ; the flags: the routine's, the interrupts
        and #%11111011          ; as the program had them
        sta kcP
        tsx
        lda $0101,x
        and #%00000100
        ora kcP
        sta $0104,x             ; A and the flags in the place of the entry's
        lda kcA                 ; address: KcLeave takes them
        sta $0103,x
        pla
        pla
        ldx kcX
        lda #RAM_B1
        jmp KcLeave

; KcSetup (cold start: init.s; mmuRam = RAM_B1_LOW, interrupts off): the
; KERNAL's vectors and its RAM routines, from the ROM; the rest of pages 2
; and 3 came as zeros with this code (load128.s). Destroys A, X.
KcSetup:
        lda #ROM_IO
        sta CPU_PORT
        ldx #$1F
@vec:   lda ROM_VECTORS,x
        sta VECTORS,x
        dex
        bpl @vec
        ldx #COMMON_LEN - 1
@com:   lda ROM_COMMON,x
        sta COMMON,x
        dex
        bpl @com
        ldx #DMA_LEN - 1
@dma:   lda ROM_DMA,x
        sta DMA_RAM,x
        dex
        bpl @dma
        inx
        stx TIMOUT
        stx RS232_ON
        lda #RAM_IO
        sta CPU_PORT
        rts

kcA:    .byte 0
kcX:    .byte 0
kcP:    .byte 0
kcPort: .byte 0
        .assert * <= COMMON, lderror, "kcall128.s: KCLOW reaches the KERNAL's routines"
.endif
