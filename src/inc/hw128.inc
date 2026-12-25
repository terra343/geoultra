; C128 hardware used by GeoUltra128, beside what it shares with the C64
; (hw.inc: VIC-II, SID, CIAs, REU), which includes this with MACHINE = 128. Values from docs/design/C128.md
; "Cartridge start": the MMU as in Mapping the Commodore 128 and the C128
; Programmer's Reference Guide, the cartridge as in the Ultimate's
; firmware (c64_crt.cc, all_carts_v5.vhd, v3.14d).

; MMU 8722. The configuration register is at $FF00 in every configuration;
; the others are I/O.
mmuConfig       = $FF00
mmuMode         = $D505         ; mode configuration register
mmuRam          = $D506         ; RAM configuration register
mmuPage0Lo      = $D507         ; where the CPU's page 0 is (write the
mmuPage0Hi      = $D508         ; high byte first: the low one sets both)
mmuPage1Lo      = $D509
mmuPage1Hi      = $D50A

; mmuConfig: bits 7-6 RAM block, 5-4 $C000-$FFFF and 3-2 $8000-$BFFF
; (00 system ROM, 01 internal, 10 external function ROM, 11 RAM), bit 1
; $4000-$7FFF RAM, bit 0 no I/O at $D000 (RAM or character ROM instead).
MMU_CART        = %00101010     ; RAM 0, the cartridge at $8000-$FFFF, I/O
MMU_RAM_IO      = %00111110     ; RAM 0 and I/O
MMU_CHARROM     = %00001111     ; RAM 0 to $BFFF, character ROM at $D000
                                ; (and with it the KERNAL at $E000)
; mmuMode: 8502 on, no fast serial, GAME and EXROM not pulled, 128 mode
MMU_MODE_128    = %10110001
MMU_COMMON_1K   = %00000100     ; mmuRam: 1 KB common RAM at the bottom,
                                ; the VIC-II (and DMA) in RAM block 0
COMMON_TOP      = $0400         ; ... and where it ends
MODE_40_BIT     = $80           ; mmuMode read: 1 = the display key is up
                                ; (40 columns)

; The 8502's port: as on the C64, but bit 0 and 1 pick the colour RAM bank
; (CPU, VIC-II) and bit 2 = 0 shows the VIC-II the character ROM.
PORT_DDR        = $00
PORT_8502       = $01
PORT_DDR_128    = $2F
PORT_128        = $E3

; VIC-II registers only the C128 has
vicKeyLines     = $D02F         ; extra keyboard lines K0-K2
vicSpeed        = $D030         ; bit 0: 2 MHz

; VDC 8563/8568: a register's number in vdcAddr, then its value in vdcData
; when bit 7 of vdcAddr reads 1. Never with (zp),y addressing.
vdcAddr         = $D600
vdcData         = $D601
VDC_VERSION     = $07           ; vdcAddr read: the chip's version
VDCR_ROWS_TOTAL = 4
VDCR_VSYNC      = 7
VDCR_ADDR_HI    = 18
VDCR_ADDR_LO    = 19
VDCR_HSCROLL    = 25
VDCR_DATA       = 31

; Character ROM with MMU_CHARROM: the upper/lower case set
CHARROM_LOWER   = $D800

; The Ultimate's C128 cartridge (CRT type 1, subtype 2): external function
; ROM in banks of 32 KB at $8000-$FFFF. Write-only registers: a read gives
; the cartridge ROM's byte at that place.
c128RamBank     = $DF7E         ; bank of the 128 bytes RAM at c128Ram
c128Ram         = $DF80
C128_RAM_BYTES  = $80
c128RomBank     = $DF7F         ; ROM bank (firmware 3.14d: 5 bits, 3.15a: 7)

; The busy pointer in 80 columns (src/vdc/sprites.s VdcPointer, irq.s Pointer80)
VP_GLASS        = 1             ; VdcPointer's A: the pointer an hourglass,
VP_OWN          = $FF           ; the program's own picture again

; boxState (irq.s): the dialog box that is open
BOX_OPEN        = $01
BOX_TEXT        = $40
BOX_OWN         = $80
