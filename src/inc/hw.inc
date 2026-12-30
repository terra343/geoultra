; Hardware registers used by GeoUltra: the C64's; what the C128 has in
; addition is in hw128.inc.

        .include "machine.inc"

; CPU_PORT: the register that sets what the CPU sees, and its values: the
; 6510's port on the C64, the MMU's configuration register on the C128
; (HG2G's CIO_IN, CRAM_64K ...: applications run in RAM block 1). On the
; C128 it is REU_TRIGGER too: setting it starts a DMA that waits for $FF00.
.if MACHINE = 64
CPU_PORT        = $01
RAM_ALL         = $30     ; all RAM
RAM_IO          = $35     ; RAM with I/O at $D000
ROM_IO          = $36     ; Kernal and I/O
ROM_ALL         = $37     ; BASIC, I/O, Kernal
; The C64's KERNAL, for programs that call it (init.s)
IRQ_VECTOR      = $0314   ; its vectors, 32 bytes to $0333
ROM_VECTORS     = $FD30   ; their first values, in the ROM
.else
        .include "hw128.inc"
CPU_PORT        = mmuConfig
RAM_ALL         = $7F
RAM_IO          = $7E
ROM_IO          = $4E
ROM_ALL         = $40
.endif

; Zero page of the ROM's KERNAL, the same on both machines (load.s StartAppl)
ROM_ZP          = $90     ; status, serial bus, open files, input, messages
ROM_ZP_SIZE     = $20
ROM_DFLTO       = $9A     ; output device
ROM_BA          = $C6     ; C128: the RAM block of LOAD, SAVE
ROM_FNBANK      = $C7     ; and of a file's name (SETBNK)

; VIC-II
vicSpr0X        = $D000
vicSpr0Y        = $D001
vicSprXMsb      = $D010
vicCtrl1        = $D011
vicRaster       = $D012
vicSprEnable    = $D015
vicCtrl2        = $D016
vicMemPtr       = $D018
vicIrq          = $D019
vicIrqMask      = $D01A
vicSprMulti     = $D01C
vicBorder       = $D020
vicBackground   = $D021
vicSpr0Color    = $D027

; SID
sidVolume       = $D418
sidPotX         = $D419
sidPotY         = $D41A

; CIA
cia1PortA       = $DC00
cia1PortB       = $DC01
cia1DdrA        = $DC02
cia1DdrB        = $DC03
cia1Icr         = $DC0D
cia1CtrlA       = $DC0E
cia1CtrlB       = $DC0F
cia2PortA       = $DD00
cia2DdrA        = $DD02
cia2Icr         = $DD0D
cia2CtrlA       = $DD0E
cia2CtrlB       = $DD0F

; Megabyter cartridge (CRT type 86)
.if MACHINE = 64
mbBank          = $DE00
mbCtrl          = $DE02
MB_ON8K         = $00     ; EXROM active, GAME inactive: ROML at $8000
MB_OFF          = $02
.endif

; REU
reuStatus       = $DF00
reuCmd          = $DF01
reuC64          = $DF02
reuAddr         = $DF04   ; 3 bytes
reuLen          = $DF07
reuCtrl         = $DF0A
REU_FIX_C64     = %10000000 ; reuCtrl: the C64's address stays (a fill)
REU_STASH       = $90     ; execute now, C64 -> REU
REU_FETCH       = $91     ; execute now, REU -> C64
REU_VERIFY      = $93     ; execute now, compare (writes nothing)
REU_FETCH_FF00  = $81     ; execute on a write to $FF00, REU -> C64
REU_TRIGGER     = $FF00

; REU_RUN, REU_RUN_Y: the command in A or Y to the REU, which runs it at once
; (I/O visible); REU_RUN_FF00: A with the DMA under the I/O area (all RAM
; visible for it, I/O afterwards; destroys A and C). The C128's DMA works at
; 1 MHz only, and with 80 columns it runs at 2: irq.s ReuGo.
.macro  REU_RUN
.if ::MACHINE = 64
        sta reuCmd
.else
        .import ReuGo
        jsr ReuGo
.endif
.endmacro
.macro  REU_RUN_Y
.if ::MACHINE = 64
        sty reuCmd
.else
        tya
        REU_RUN
.endif
.endmacro
.macro  REU_RUN_FF00
.if ::MACHINE = 64
        sta reuCmd
        lda #RAM_ALL
        sta CPU_PORT
        lda REU_TRIGGER
        sta REU_TRIGGER
.else
        .import ReuGoFF00
        jsr ReuGoFF00
.endif
.endmacro
