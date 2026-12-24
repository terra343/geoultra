; GeoUltra128 test screen: what the start-up (boot128.s) found, on the
; 40-column and the 80-column screen at once: the display key, the video
; standard, the VDC's version, the REU's size, the cartridge's banks, REU
; DMA from the cartridge ROM, the Ultimate's command interface. Runs from
; RAM ($2000), so the ROM bank can be changed under it. Each line appears
; when its check is done: a machine that hangs shows where.
; Groundwork (docs/design/C128.md, "Groundwork before 1.0"); the answers
; for the hardware test are also at RESULTS, to read through the
; Ultimate's REST interface (the II+ has no video stream):
;   +0  "GU128"
;   +5  checks done (CHECKS_ALL at the end)
;   +6  mmuMode as read (bit 7: 1 = 40 columns)
;   +7  1 = PAL, 0 = NTSC
;   +8  VDC version
;   +9  REU: banks of 64 KB as a power of 2 (8 = 16 MB), NOT_THERE = none
;   +10 ROM banks: number of tested banks that were right (BANKS_TESTED = all)
;   +11 the first ROM bank that was wrong (0 = none)
;   +12 DMA from ROM: bit 0 $8000 right, bit 1 $E000 right; NOT_THERE = no REU
;   +13 byte read at $DF1D ($C9 = command interface)
;   +16 the Ultimate's identification, zero-ended (32 bytes)
; Measurements for the memory map (docs/design/C128.md, "Hardware test:
; the measurements"); words are low byte first, counts of wrong bytes stop
; near 10000, NOT_THERE = not tried (no REU, no cartridge RAM):
;   +48 cartridge RAM: banks of 128 bytes that answer (word; 0 = none)
;   +50 its mark: starts counted before this one (0 = no mark found)
;   +51 cartridge RAM written and read at 1 MHz: wrong bytes (word)
;   +53 the same with 2 MHz: written slow and read fast, 8 times, then
;       written fast and read slow (word)
;   +55 the ROM bank of the next lines (31, or 0 with one bank)
;   +56 ROM read at 1 MHz twice after it was copied to RAM at 1 MHz:
;       bytes that differed (word)
;   +58 the same, read 8 times at 2 MHz (word)
;   +60 ROM at $C000-$FFFF only: bit 0 the ROM right there, bit 1 the RAM
;       right at $8000-$BFFF, in RAM block 0; bits 2, 3 in block 1
;   +61 8 KB of DMA to RAM block 0 at $A000, the MMU's configuration in
;       block 1, the VIC-II turned to block 0 meanwhile: bit 0 all in block
;       0, bit 1 all in block 1, bit 2 block 0 untouched, bit 3 block 1
;       untouched (9 = as wanted)
;   +62 its cycles at 1 MHz (word)
;   +64 the same bits for 4 KB at $C000 with mmuRam = $00 (VIC-II in block
;       0, no common RAM), $40 (block 1, none), $0B (block 0, 16 KB common
;       at the top), $4B (block 1, 16 KB common): 4 bytes; 9 6 9 6 = the
;       common RAM makes no difference to the DMA

        .include "hw.inc"

        .export Program

VIC_SCREEN      = $0400
VIC_COLS        = 40
SCREEN_CELLS    = 1000
VDC_CELLS       = 2000
VDC_MARGIN      = 20            ; the 40 columns in the middle of the 80
VDC_CHARS_HI    = $20           ; character pictures at $2000 in VDC RAM
VDC_CHAR_LINES  = 16            ; bytes a character takes there (8 used)
CHARS           = 128           ; characters copied (without the reversed)
COLOUR_RAM      = $D800
COLOUR_TEXT     = 1             ; white
SPACE           = $20

RESULTS         = $1C00
RES_DONE        = RESULTS + 5
RES_MODE        = RESULTS + 6
RES_PAL         = RESULTS + 7
RES_VDC         = RESULTS + 8
RES_REU         = RESULTS + 9
RES_BANKS       = RESULTS + 10
RES_BADBANK     = RESULTS + 11
RES_DMA         = RESULTS + 12
RES_UCI         = RESULTS + 13
RES_NAME        = RESULTS + 16
RES_NAME_MAX    = 32            ; with the final zero
RES_RAM         = RESULTS + 48
RES_RAM_KEPT    = RESULTS + 50
RES_RAM_SLOW    = RESULTS + 51
RES_RAM_FAST    = RESULTS + 53
RES_ROM_BANK    = RESULTS + 55
RES_ROM_SLOW    = RESULTS + 56
RES_ROM_FAST    = RESULTS + 58
RES_HIGH        = RESULTS + 60
RES_BLOCK       = RESULTS + 61
RES_CYCLES      = RESULTS + 62
RES_COMMON      = RESULTS + 64
RES_SIZE        = 68
CHECKS_ALL      = 11
NOT_THERE       = $FF

PAL_RASTER      = $20           ; NTSC's last raster line is $106, PAL's $137
VEC_NMI         = $FFFA         ; in RAM with MMU_RAM_IO
VEC_NMI_KERNAL  = $0318         ; the KERNAL's own, with MMU_CHARROM

REU_SIZES       = 9             ; 64 KB x 1, 2, 4 ... 256
REU_TAG         = $A5           ; tag of size n: REU_TAG ^ n
cia2TimerA      = $DD04
CIA_ONCE        = $19           ; timer: load, start, one-shot
CIA_STOP        = $08
REU_BYTE        = $FFF0         ; the byte of a bank that is tagged

TARGET_DOS      = $01
UCI_IDENTIFY    = $01
UCI_ID          = $C9
UCI_STAT_MAX    = 8

COL_LABEL       = 1
COL_VALUE       = 16

; Zero page: free, the program never returns.
r0              = $02           ; (uci.inc's data pointer)
r0L             = $02
r0H             = $03
text            = $04           ; the string to print
vicPtr          = $06
vdcCell         = $08
row             = $0A
col             = $0B
tmp             = $0C
bank            = $0D
index           = $0E
ptr             = $10
ptr2            = $12
wrong           = $14           ; word: bytes that differed
count           = $16
passes          = $17
speed           = $18
ramTag          = $19
blockKey        = $1A           ; zpFill, zpTest: the pattern's key
blockPage       = $1B           ;   and the page's number in it
dmaPage         = $1C           ; TryDma: the target
dmaPages        = $1D
dmaMmu          = $1E           ;   mmuRam during the DMA
number          = $20           ; word: ShowNumber
ZP_CODE         = $80           ; the routines below that run in every
                                ; configuration (zpCode)

; Print a string constant at a row and column of the 40-column layout.
.macro  Say atRow, atCol, string
        ldy #atRow
        ldx #atCol
        jsr PrintAt
        .segment "STRINGS"
:       .byte string, 0         ; (unnamed: a name would end the scope of
        .segment "PROGRAM"      ; the routine's @labels)
        .word :-
.endmacro

ROW_TITLE       = 1
ROW_VERSION     = 2
ROW_BUILT       = 3
ROW_KEY         = 5
ROW_VIDEO       = 6
ROW_VDC         = 7
ROW_REU         = 8
ROW_ROM         = 9
ROW_DMA         = 10
ROW_UCI         = 11
ROW_NAME        = 12
ROW_RAM         = 14
ROW_KEPT        = 15
ROW_RAMWRONG    = 16
ROW_ROMWRONG    = 17
ROW_HIGH        = 18
ROW_BLOCK       = 19
ROW_COMMON      = 20
ROW_END         = 22
COL_SLOW        = COL_VALUE + 6 ; the numbers after "1 MHz", "2 MHz"
COL_FAST        = COL_VALUE + 18

        .segment "PROGRAM"

; Program: both screens on, then the checks one by one. The cartridge is
; still mapped; from here RAM and I/O only. Does not return.
Program:
        lda #MMU_RAM_IO
        sta mmuConfig
        lda #<RamNmi            ; RESTORE: ignored, whatever is mapped
        sta VEC_NMI
        lda #>RamNmi
        sta VEC_NMI+1
        lda #<KernalNmi
        sta VEC_NMI_KERNAL
        lda #>KernalNmi
        sta VEC_NMI_KERNAL+1

        ldx #RES_SIZE - 1
        lda #0
@clear: sta RESULTS,x
        dex
        bpl @clear
        ldx #4
@magic: lda magic,x
        sta RESULTS,x
        dex
        bpl @magic

        jsr FindVideo
        jsr ClearVic
        jsr VdcInit
        Say ROW_TITLE, COL_LABEL, "GeoUltra128"
        Say ROW_VERSION, COL_LABEL, .sprintf("Cartridge test, version %d.%d.%d", VERSION_MAJOR, VERSION_MINOR, VERSION_PATCH)
        Say ROW_BUILT, COL_LABEL, .sprintf("Built %04d-%02d-%02d %02d:%02d", 2000 + BUILD_YEAR, BUILD_MONTH, BUILD_DAY, BUILD_HOUR, BUILD_MINUTE)

        jsr ShowKey
        inc RES_DONE
        jsr ShowVideo
        inc RES_DONE
        jsr ShowReu
        inc RES_DONE
        jsr ShowRom
        inc RES_DONE
        jsr ShowDma
        inc RES_DONE
        jsr ShowUci
        inc RES_DONE
        jsr ShowCartRam
        inc RES_DONE
        jsr ShowRomSpeed
        inc RES_DONE
        jsr ShowRomHigh
        inc RES_DONE
        jsr ShowBlockDma
        inc RES_DONE
        jsr ShowCommonDma
        inc RES_DONE
        Say ROW_END, COL_LABEL, "Ready."
@stop:  jmp @stop

; RESTORE's NMI with RAM at $FFFA.
RamNmi: rti

; RESTORE's NMI through the KERNAL (its entry at $FF05 saves A, X, Y and
; the configuration, and switches to its own).
KernalNmi:
        pla
        sta mmuConfig
        pla
        tay
        pla
        tax
        pla
        rti

; --- The checks -------------------------------------------------------

; FindVideo: RES_PAL from the last raster line. Destroys A, X.
FindVideo:
@upper: bit vicCtrl1            ; to the lines from 256
        bpl @upper
        ldx #0                  ; the highest low byte seen there
@line:  lda vicRaster
        bit vicCtrl1
        bpl @end                ; (read past the last line: not used)
        sta tmp
        cpx tmp
        bcs @line
        tax
        bcc @line
@end:   lda #0
        cpx #PAL_RASTER
        rol
        sta RES_PAL
        rts

; ShowKey: the 40/80 display key, as the MMU reads it.
ShowKey:
        Say ROW_KEY, COL_LABEL, "Display key:"
        lda mmuMode
        sta RES_MODE
        .assert MODE_40_BIT = $80, error, "probe128.s: the display key's bit"
        bmi @forty
        Say ROW_KEY, COL_VALUE, "80 columns"
        rts
@forty: Say ROW_KEY, COL_VALUE, "40 columns"
        rts

; ShowVideo: PAL or NTSC, and the VDC's version (0 and 1: 8563, 2: 8568).
ShowVideo:
        Say ROW_VIDEO, COL_LABEL, "Video:"
        lda RES_PAL
        beq @ntsc
        Say ROW_VIDEO, COL_VALUE, "PAL"
        jmp @vdc
@ntsc:  Say ROW_VIDEO, COL_VALUE, "NTSC"
@vdc:   Say ROW_VDC, COL_LABEL, "VDC:"
        Say ROW_VDC, COL_VALUE, "version"
        lda RES_VDC
        ora #'0'
        sta numText
        lda #0
        sta numText+1
        ldy #ROW_VDC
        ldx #COL_VALUE + 8
        jsr PrintAt
        .word numText
        rts

; ShowReu: the REU's size. One byte in each of the banks 0, 1, 2, 4 ... 128
; gets a tag, the highest bank first: a bank past the end of the REU shows
; bank 0's (or nothing). The bytes are put back. RES_REU = log2(banks).
ShowReu:
        Say ROW_REU, COL_LABEL, "REU:"
        lda #NOT_THERE
        sta RES_REU
        lda #$55                ; the address registers keep what is written
        sta reuC64
        cmp reuC64
        bne @none
        lda #$AA
        sta reuC64
        cmp reuC64
        bne @none

        ldx #REU_SIZES - 1      ; save, then tag (reuBuf is DMA's byte)
@save:  ldy #REU_FETCH
        jsr ReuByte
        lda reuBuf
        sta reuSaved,x
        dex
        bpl @save
        ldx #REU_SIZES - 1
@tag:   txa
        eor #REU_TAG
        sta reuBuf
        ldy #REU_STASH
        jsr ReuByte
        dex
        bpl @tag

        ldx #0                  ; the first size whose bank is not its own
@check: ldy #REU_FETCH
        jsr ReuByte
        txa
        eor #REU_TAG
        cmp reuBuf
        bne @found
        inx
        cpx #REU_SIZES
        bne @check
@found: dex                     ; (none right: $FF, no memory there)
        stx RES_REU
        ldx #0                  ; the bytes put back
@put:   lda reuSaved,x
        sta reuBuf
        ldy #REU_STASH
        jsr ReuByte
        inx
        cpx #REU_SIZES
        bne @put

        ldx RES_REU
        bmi @none
        lda sizeLo,x
        sta @size
        lda sizeHi,x
        sta @size+1
        ldy #ROW_REU
        ldx #COL_VALUE
        jsr PrintAt
@size:  .word 0
        rts
@none:  Say ROW_REU, COL_VALUE, "not found"
        rts

; ReuByte: one byte between reuBuf and the REU's bank of size X (0, 1, 2,
; 4 ... 128). Input: X, Y = REU_FETCH or REU_STASH. Destroys A.
ReuByte:
        lda #<reuBuf
        sta reuC64
        lda #>reuBuf
        sta reuC64+1
        lda #<REU_BYTE
        sta reuAddr
        lda #>REU_BYTE
        sta reuAddr+1
        lda reuBankOf,x
        sta reuAddr+2
        lda #1
        sta reuLen
        lda #0
        sta reuLen+1
        sta reuCtrl
        sty reuCmd
        rts

; ShowRom: the cartridge's ROM banks. Every bank in bankList (each address
; bit once, and the last) must show its own pattern (mkcrt.py --pattern-at)
; in four pages. RES_BANKS, RES_BADBANK. Leaves bank 0.
ShowRom:
        Say ROW_ROM, COL_LABEL, "Cartridge ROM:"
        lda #0
        sta index
@bank:  ldx index
        lda bankList,x
        sta bank
        lda #MMU_CART
        sta mmuConfig
        lda bank
        sta c128RomBank
        jsr CheckBank
        lda #0                  ; bank 0, RAM and I/O again (Z kept in X)
        sta c128RomBank
        lda #MMU_RAM_IO
        sta mmuConfig
        cpx #0
        bne @wrong
        inc RES_BANKS
        inc index
        lda index
        cmp #BANKS_TESTED
        bne @bank
        Say ROW_ROM, COL_VALUE, "all banks (1 MB)"
        rts
@wrong: lda bank
        sta RES_BADBANK
        lda index
        bne @some
        Say ROW_ROM, COL_VALUE, "one bank (32 KB)"
        rts
@some:  Say ROW_ROM, COL_VALUE, "wrong at bank"
        lda bank                ; two digits
        ldx #'0'
@ten:   cmp #10
        bcc @one
        sbc #10
        inx
        bne @ten
@one:   ora #'0'
        stx numText
        sta numText+1
        lda #0
        sta numText+2
        ldy #ROW_ROM
        ldx #COL_VALUE + 14
        jsr PrintAt
        .word numText
        rts

; CheckBank: is ROM bank `bank` in the window? Its byte n (from $8000) is
; (n ^ (n >> 8) ^ bank * 37) & $FF, but for the start and the end that
; every bank has (boot128.s). Output: X = 0 right, 1 wrong.
; Destroys A, Y, ptr, tmp, col.
CheckBank:
        lda #0
        ldx bank                ; bank * 37 (low byte)
@times: clc
        adc #BANK_FACTOR
        dex
        bne @times
        sta tmp
        lda #0
        sta ptr
        ldx #BANK_PAGES - 1
@page:  lda bankPages,x
        sta ptr+1
        and #$7F                ; n >> 8
        eor tmp
        sta col
        ldy #1                  ; (byte 0 of a bank is its number)
@byte:  tya
        eor col
        cmp (ptr),y
        bne @wrong
        iny
        bne @byte
        dex
        bpl @page
        ldx #0
        rts
@wrong: ldx #1
        rts

; ShowDma: does the REU's DMA read the cartridge ROM (the way the C64
; version's boot ROM copies itself)? One page at $8000 and one at $E000
; to REU bank 0 and back into RAM, compared with what the CPU reads. The
; REU's page is put back. RES_DMA.
ShowDma:
        Say ROW_DMA, COL_LABEL, "DMA from ROM:"
        lda RES_REU
        bpl @reu
        sta RES_DMA
        Say ROW_DMA, COL_VALUE, "no REU"
        rts
@reu:   lda #>dmaSaved
        ldy #REU_FETCH
        jsr ReuPage
        lda #>DMA_PAGE_HIGH
        jsr DmaPage
        rol RES_DMA             ; (bit 1 in the end)
        lda #>DMA_PAGE_LOW
        jsr DmaPage
        rol RES_DMA
        lda #>dmaSaved
        ldy #REU_STASH
        jsr ReuPage
        lda RES_DMA
        cmp #%11
        bne @not
        Say ROW_DMA, COL_VALUE, "works"
        rts
@not:   Say ROW_DMA, COL_VALUE, "does not work"
        rts

; DmaPage: cartridge ROM page A to the REU by DMA, back to dmaBuf, and
; compared. Output: C set when equal. Destroys A, X, Y, ptr.
DmaPage:
        sta ptr+1
        lda #0
        sta ptr
        tay
        lda #MMU_CART
        sta mmuConfig
@spoil: lda (ptr),y             ; the RAM under the page and dmaBuf unlike
        eor #$FF                ; the ROM first (a write there goes to RAM)
        sta (ptr),y
        sta dmaBuf,y
        iny
        bne @spoil
        lda ptr+1
        ldy #REU_STASH
        jsr ReuPage
        lda #>dmaBuf
        ldy #REU_FETCH
        jsr ReuPage
        ldy #0
@byte:  lda (ptr),y
        cmp dmaBuf,y
        bne @not
        iny
        bne @byte
        sec
        bcs @end
@not:   clc
@end:   lda #MMU_RAM_IO
        sta mmuConfig
        rts

; ReuPage: one page between memory (page A) and REU $000000, Y = REU_FETCH
; or REU_STASH, in the present MMU configuration. Destroys A.
ReuPage:
        sta reuC64+1
        lda #0
        sta reuC64
        sta reuAddr
        sta reuAddr+1
        sta reuAddr+2
        sta reuLen
        sta reuCtrl
        lda #1
        sta reuLen+1
        sty reuCmd
        rts

; ShowUci: the Ultimate's command interface and what its first target (DOS)
; calls itself. uci.inc waits without an end for an answer: the line
; before says so.
ShowUci:
        Say ROW_UCI, COL_LABEL, "Ultimate:"
        lda uciCmd              ; read: the identity
        sta RES_UCI
        cmp #UCI_ID
        beq @there
        Say ROW_UCI, COL_VALUE, "no command interface"
        rts
@there: Say ROW_UCI, COL_VALUE, "asked for its name"
        lda #TARGET_DOS
        sta cmdBuf
        lda #UCI_IDENTIFY
        sta cmdBuf+1
        lda #2
        sta cmdLen
        lda #<RES_NAME
        sta r0L
        lda #>RES_NAME
        sta r0H
        lda #<(RES_NAME + RES_NAME_MAX - 1)     ; (the last byte stays 0)
        sta dataEnd
        lda #>(RES_NAME + RES_NAME_MAX - 1)
        sta dataEnd+1
        jsr UciCommand
        Say ROW_UCI, COL_VALUE, "command interface "
        ldy #ROW_NAME
        ldx #COL_LABEL + 2
        jsr PrintAt
        .word RES_NAME
        rts

        .include "uci.inc"

; --- The measurements for the memory map ------------------------------

; ShowCartRam: the cartridge's RAM, 128 bytes at a time at c128Ram: how many
; banks answer, whether what one bank holds stays when the others are
; written, at 1 MHz and at 2 MHz, and whether it survived the last reset.
; Its contents are put back, but for the mark in bank 0. RES_RAM to
; RES_RAM_FAST. Uses RAM $4000-$BFFF. Leaves bank 0.
MARK            = c128Ram + $78 ; "GU128", a counter, the counter ^ $FF
MARK_COUNT      = MARK + 5
RAM_PROBE       = c128Ram + $7F ; the byte CountRamBanks uses (where the REU
                                ; may answer to $DF00-$DFFF it is no register)
RAM_SAVED       = $4000         ; 32 KB
RAM_TAG         = $A5
FAST_PASSES     = 8
ShowCartRam:
        Say ROW_RAM, COL_LABEL, "Cartridge RAM:"
        Say ROW_KEPT, COL_LABEL, "RAM kept:"
        Say ROW_RAMWRONG, COL_LABEL, "RAM, wrong:"
        jsr CountRamBanks
        lda RES_RAM
        ora RES_RAM+1
        bne @there
        lda #NOT_THERE
        sta RES_RAM_SLOW
        sta RES_RAM_SLOW+1
        sta RES_RAM_FAST
        sta RES_RAM_FAST+1
        Say ROW_RAM, COL_VALUE, "not here"
        Say ROW_KEPT, COL_VALUE, "not here"
        Say ROW_RAMWRONG, COL_VALUE, "not here"
        rts
@there: jsr BanksToBytes
        ldy #ROW_RAM
        ldx #COL_VALUE
        jsr ShowNumber
        Say ROW_RAM, COL_VALUE + 6, "bytes"

        lda #0                  ; the mark
        sta c128RamBank
        ldx #4
@mark:  lda MARK,x
        cmp magic,x
        bne @new
        dex
        bpl @mark
        lda MARK_COUNT
        eor MARK_COUNT+1
        cmp #$FF
        bne @new
        lda MARK_COUNT
        sta RES_RAM_KEPT
        sta number
        lda #0
        sta number+1
        ldy #ROW_KEPT
        ldx #COL_VALUE + 13
        jsr ShowNumber
        Say ROW_KEPT, COL_VALUE, "yes, starts:"
        jmp @test
@new:   Say ROW_KEPT, COL_VALUE, "no mark yet"

@test:  jsr RamPointer          ; all of it saved
@save:  lda c128Ram,y
        sta (ptr),y
        jsr NextRamByte
        bne @save

        jsr BlankVic
        lda #RAM_TAG            ; written and read slowly
        jsr FillRam
        jsr CheckRam
        lda wrong
        sta RES_RAM_SLOW
        lda wrong+1
        sta RES_RAM_SLOW+1
        lda #0
        sta wrong
        sta wrong+1
        inc vicSpeed            ; read fast
        lda #FAST_PASSES
        sta passes
@fast:  jsr CheckMore
        dec passes
        bne @fast
        lda #RAM_TAG ^ $FF      ; written fast, read slowly
        jsr FillRam
        dec vicSpeed
        jsr CheckMore
        lda wrong
        sta RES_RAM_FAST
        lda wrong+1
        sta RES_RAM_FAST+1
        jsr ShowVic

        jsr RamPointer          ; put back
@put:   lda (ptr),y
        sta c128Ram,y
        jsr NextRamByte
        bne @put
        lda #0                  ; a new mark
        sta c128RamBank
        ldx #4
@write: lda magic,x
        sta MARK,x
        dex
        bpl @write
        ldx RES_RAM_KEPT
        inx
        bne @count
        inx                     ; (0 is "no mark")
@count: stx MARK_COUNT
        txa
        eor #$FF
        sta MARK_COUNT+1

        ldy #ROW_RAMWRONG
        ldx #RES_RAM_SLOW - RESULTS
        jmp ShowSpeeds

; BanksToBytes: number = RES_RAM (word) * 128. Destroys A.
BanksToBytes:
        lda RES_RAM+1
        lsr
        lda RES_RAM
        ror
        sta number+1
        lda #0
        ror
        sta number
        rts

; CountRamBanks: RES_RAM = the number of banks (up to 256) that each keep a
; byte of their own. It is written from the last bank to the first, so where
; the register has fewer bits the first banks win. Twice, with opposite
; bytes; the smaller count. The bytes are put back. Destroys A, X.
CountRamBanks:
        ldx #0
@save:  stx c128RamBank
        lda RAM_PROBE
        sta ramByte,x
        inx
        bne @save
        lda #RAM_TAG
        jsr @try
        sta RES_RAM
        stx RES_RAM+1
        lda #RAM_TAG ^ $FF
        jsr @try
        cpx RES_RAM+1
        bcc @less
        bne @put
        cmp RES_RAM
        bcs @put
@less:  sta RES_RAM
        stx RES_RAM+1
@put:   ldx #0
@back:  dex
        stx c128RamBank
        lda ramByte,x
        sta RAM_PROBE
        txa
        bne @back
        rts
; Tag A: output X/A = the banks that are right, from bank 0
@try:   sta ramTag
        ldx #0
@tag:   dex
        stx c128RamBank
        txa
        eor ramTag
        sta RAM_PROBE
        txa
        bne @tag
@check: stx c128RamBank         ; (X = 0)
        txa
        eor ramTag
        cmp RAM_PROBE
        bne @end
        inx
        bne @check
        lda #0                  ; all 256
        ldx #1
        rts
@end:   txa
        ldx #0
        rts

; FillRam: every bank of the cartridge RAM with bytes of its own: offset ^
; bank ^ tag. Input: A = tag. Destroys A, X, Y.
FillRam:
        sta ramTag
        jsr RamPointer
@byte:  tya
        eor count
        eor ramTag
        sta c128Ram,y
        jsr NextRamByte
        bne @byte
        rts

; CheckRam: compare with FillRam's bytes. Output: wrong. CheckMore adds to
; it. Destroys A, X, Y.
CheckRam:
        lda #0
        sta wrong
        sta wrong+1
CheckMore:
        jsr RamPointer
@byte:  tya
        eor count
        eor ramTag
        cmp c128Ram,y
        beq @right
        jsr CountWrong
@right: jsr NextRamByte
        bne @byte
        rts

; RamPointer: at the cartridge RAM's first byte: count = bank, Y = byte, ptr
; = its place in RAM_SAVED. NextRamByte: the next one; Z set after the last
; bank. Destroy A.
RamPointer:
        lda #0
        sta count
        sta c128RamBank
        tay
        sta ptr
        lda #>RAM_SAVED
        sta ptr+1
        rts
NextRamByte:
        iny
        bpl @end                ; (Z clear: Y is not 0)
        .assert C128_RAM_BYTES = $80, error, "probe128.s: NextRamByte"
        ldy #0
        lda ptr
        eor #C128_RAM_BYTES
        sta ptr
        bmi @bank
        inc ptr+1
@bank:  inc count
        lda count
        sta c128RamBank
        cmp RES_RAM             ; (256 banks: 0 and 0)
@end:   rts

; CountWrong: wrong + 1, up to WRONG_MAX. Destroys no register.
WRONG_MAX       = $2700
CountWrong:
        pha
        lda wrong+1
        cmp #>WRONG_MAX
        beq @end
        inc wrong
        bne @end
        inc wrong+1
@end:   pla
        rts

; ShowRomSpeed: does the CPU read the cartridge ROM at 2 MHz as at 1 MHz? A
; whole bank ($8000-$FEFF) is copied to RAM at 1 MHz, 16 KB at a time, and
; compared with the ROM at 1 MHz and at 2 MHz. RES_ROM_BANK to
; RES_ROM_FAST. Uses RAM $4000-$7FFF. Leaves bank 0.
MMU_CART_ALL    = MMU_CART | 1  ; also $D000-$DFFF from the ROM
ROM_COPY        = $4000
SLOW_PASSES     = 2
ShowRomSpeed:
        Say ROW_ROMWRONG, COL_LABEL, "ROM, wrong:"
        lda RES_BANKS
        cmp #BANKS_TESTED
        bne @one                ; (bank 0 then)
        lda bankList + BANKS_TESTED - 1
        sta RES_ROM_BANK
@one:   jsr BlankVic
        lda #$80
        ldx #$40
        jsr @half
        lda #$C0
        ldx #$3F                ; (not $FFxx: the MMU's registers)
        jsr @half
        jsr ShowVic
        ldy #ROW_ROMWRONG
        ldx #RES_ROM_SLOW - RESULTS
        jmp ShowSpeeds

; X pages from page A
@half:  sta dmaPage
        stx dmaPages
        jsr @start
@copy:  lda (ptr),y
        sta (ptr2),y
        iny
        bne @copy
        inc ptr+1
        inc ptr2+1
        dex
        bne @copy
        jsr RomOff
        lda #SLOW_PASSES
        ldx #RES_ROM_SLOW - RESULTS
        ldy #0
        jsr @passes
        lda #FAST_PASSES
        ldx #RES_ROM_FAST - RESULTS
        ldy #1

; A passes at speed Y, added to the word at RESULTS + X
@passes:
        sta passes
        sty vicSpeed
        stx index
        lda RESULTS,x
        sta wrong
        lda RESULTS+1,x
        sta wrong+1
@pass:  jsr @start
@byte:  lda (ptr),y
        cmp (ptr2),y
        beq @right
        jsr CountWrong
@right: iny
        bne @byte
        inc ptr+1
        inc ptr2+1
        dex
        bne @byte
        jsr RomOff
        dec passes
        bne @pass
        ldx index
        lda wrong
        sta RESULTS,x
        lda wrong+1
        sta RESULTS+1,x
        lda #0
        sta vicSpeed
        rts

; ptr, ptr2, X = pages, Y = 0; the ROM bank in the whole window
@start: lda dmaPage
        sta ptr+1
        lda #>ROM_COPY
        sta ptr2+1
        ldy #0
        sty ptr
        sty ptr2
        ldx dmaPages
        lda #MMU_CART
        sta mmuConfig
        lda RES_ROM_BANK
        sta c128RomBank
        lda #MMU_CART_ALL
        sta mmuConfig
        rts

; RomOff: ROM bank 0 again, RAM and I/O visible. Destroys A.
RomOff: lda #MMU_CART
        sta mmuConfig
        lda #0
        sta c128RomBank
        lda #MMU_RAM_IO
        sta mmuConfig
        rts

; ShowRomHigh: the cartridge ROM only at $C000-$FFFF, RAM at $8000-$BFFF
; (for overlays that run from the ROM), in both RAM blocks. The RAM pages
; get the opposite of the ROM under them. RES_HIGH. (Interrupts take their
; vectors from the ROM then, and code below $C000 there is not visible:
; RESTORE would crash in this moment.) Leaves bank 0.
MMU_HIGH        = %00101110     ; block 0: ROM from $C000, RAM, I/O
MMU_BLOCK1      = %01000000     ; mmuConfig: the same with block 1
MMU_COMMON_LOW  = %00000111     ; mmuRam: 16 KB common at the bottom, for
                                ; this program in both blocks
ShowRomHigh:
        Say ROW_HIGH, COL_LABEL, "ROM from C000:"
        lda #MMU_CART
        sta mmuConfig
        lda RES_ROM_BANK
        sta c128RomBank
        ldy #0
@copy:  lda $C000,y
        sta highBuf,y
        lda $E000,y
        sta highBuf+$100,y
        lda $8000,y
        eor #$FF
        sta highBuf+$200,y
        lda $BF00,y
        eor #$FF
        sta highBuf+$300,y
        iny
        bne @copy
        lda #MMU_RAM_IO
        sta mmuConfig
        lda #MMU_COMMON_LOW
        sta mmuRam
        lda #MMU_BLOCK1
        jsr @block
        lda #0
        jsr @block
        jsr RomOff
        lda #MMU_COMMON_1K
        sta mmuRam
        lda RES_HIGH
        cmp #%1111
        bne @not
        Say ROW_HIGH, COL_VALUE, "works"
        rts
@not:   Say ROW_HIGH, COL_VALUE, "does not work"
        rts

; RAM block of A (its bits of mmuConfig): two bits into RES_HIGH
@block: pha
        ora #MMU_RAM_IO
        sta mmuConfig
        ldy #0
@plant: lda highBuf+$200,y
        sta $8000,y
        lda highBuf+$300,y
        sta $BF00,y
        iny
        bne @plant
        pla
        ora #MMU_HIGH
        sta mmuConfig
        ldx #%11
@byte:  lda $8000,y
        cmp highBuf+$200,y
        bne @ram
        lda $BF00,y
        cmp highBuf+$300,y
        beq @rom
@ram:   txa
        and #%01
        tax
@rom:   lda $C000,y
        cmp highBuf,y
        bne @wrong
        lda $E000,y
        cmp highBuf+$100,y
        beq @next
@wrong: txa
        and #%10
        tax
@next:  iny
        bne @byte
        stx tmp
        lda RES_HIGH
        asl
        asl
        ora tmp
        sta RES_HIGH
        lda #MMU_RAM_IO
        sta mmuConfig
        rts

; ShowBlockDma: 8 KB from the REU into RAM block 0 while the CPU's
; configuration is the system's (block 1): the DMA goes to the VIC-II's
; block, turned for it with the screen off. RES_BLOCK, RES_CYCLES.
; ShowCommonDma: the same DMA to $C000, where common RAM at the top would
; be, for four values of mmuRam. RES_COMMON. Both use RAM $4000-$CFFF of
; block 0, $A000-$CFFF of block 1; the REU is put back.
MMU_BLOCK1_IO   = %01111110     ; block 1 and I/O: GEOS's configuration
DMA_TARGET      = $A000
DMA_KB          = 8
COMMON_TARGET   = $C000
COMMON_KB       = 4
KEY_REU         = $5A           ; the patterns' keys
KEY_BLOCK0      = $C3
KEY_BLOCK1      = $3C
DMA_RIGHT       = %1001         ; in block 0, block 1 untouched
ShowBlockDma:
        Say ROW_BLOCK, COL_LABEL, "DMA, block 0:"
        lda RES_REU
        bpl @reu
        sta RES_BLOCK
        sta RES_CYCLES
        sta RES_CYCLES+1
        Say ROW_BLOCK, COL_VALUE, "no REU"
        rts
@reu:   jsr PrepareDma
        lda #>DMA_TARGET
        ldx #DMA_KB * 4
        ldy #0                  ; the VIC-II in block 0, no common RAM
        jsr TryDma
        sta RES_BLOCK
        lda number              ; TryDma's cycles
        sta RES_CYCLES
        lda number+1
        sta RES_CYCLES+1
        jsr FinishDma
        lda RES_BLOCK
        cmp #DMA_RIGHT
        bne @wrong
        lda RES_CYCLES
        sta number
        lda RES_CYCLES+1
        sta number+1
        ldy #ROW_BLOCK
        ldx #COL_VALUE + 7
        jsr ShowNumber
        Say ROW_BLOCK, COL_VALUE, "works,"
        Say ROW_BLOCK, COL_VALUE + 13, "cycles"
        rts
@wrong: Say ROW_BLOCK, COL_VALUE, "wrong"
        lda RES_BLOCK
        ldy #ROW_BLOCK
        ldx #COL_VALUE + 6
        jmp ShowBits

COMMON_TRIES    = 4
commonMmu:                      ; mmuRam: bit 6 the VIC-II in block 1, bits
        .byte $00, $40, $0B, $4B        ; 3-0 the common RAM
commonSame:
        .byte %1001, %0110, %1001, %0110
ShowCommonDma:
        Say ROW_COMMON, COL_LABEL, "Common RAM:"
        lda RES_REU
        bpl @reu
        ldx #COMMON_TRIES - 1
@none:  sta RES_COMMON,x
        dex
        bpl @none
        Say ROW_COMMON, COL_VALUE, "no REU"
        rts
@reu:   jsr PrepareDma
        lda #0
        sta index
@try:   ldx index
        ldy commonMmu,x
        lda #>COMMON_TARGET
        ldx #COMMON_KB * 4
        jsr TryDma
        ldx index
        sta RES_COMMON,x
        inc index
        cpx #COMMON_TRIES - 1
        bne @try
        jsr FinishDma
        ldx #COMMON_TRIES - 1
@same:  lda RES_COMMON,x
        cmp commonSame,x
        bne @differs
        dex
        bpl @same
        Say ROW_COMMON, COL_VALUE, "no matter for DMA"
        rts
@differs:
        Say ROW_COMMON, COL_VALUE, "matters:"
        lda #0
        sta index
@show:  ldx index
        lda RES_COMMON,x
        pha
        txa
        asl
        adc #COL_VALUE + 9
        tax
        ldy #ROW_COMMON
        pla
        jsr ShowBits
        inc index
        lda index
        cmp #COMMON_TRIES
        bne @show
        rts

; ShowBits: the number A (0-15) as a hexadecimal digit at row Y, column X.
ShowBits:
        cmp #10
        bcc @digit
        adc #'A' - '0' - 10 - 1
@digit: adc #'0'
        sta numText
        lda #0
        sta numText+1
        jsr PrintAt
        .word numText
        rts

; PrepareDma: the REU's first 8 KB to RAM at REU_SAVED, the test's pattern in
; their place; the code for all configurations to the zero page; the screen
; off. FinishDma: the REU's bytes back, the screen on.
REU_SAVED       = $6000
REU_SOURCE      = $4000
PrepareDma:
        ldx #zpCodeEnd - zpCode - 1
@zp:    lda zpCode,x
        sta ZP_CODE,x
        dex
        bpl @zp
        jsr ZP_VECTORS
        jsr BlankVic
        lda #>REU_SAVED
        ldx #DMA_KB * 4
        ldy #REU_FETCH
        jsr ReuPages
        lda #>REU_SOURCE
        ldx #DMA_KB * 4
        ldy #KEY_REU
        sty blockKey
        ldy #MMU_RAM_IO
        jsr FillPages
        lda #>REU_SOURCE
        ldx #DMA_KB * 4
        ldy #REU_STASH
        bne ReuPages            ; (always)
FinishDma:
        jsr ShowVic
        lda #>REU_SAVED
        ldx #DMA_KB * 4
        ldy #REU_STASH

; ReuPages: X pages between memory (from page A) and REU $000000, Y =
; REU_FETCH or REU_STASH, in the present configuration. Destroys A.
ReuPages:
        jsr SetReu
        sty reuCmd
        rts

; SetReu: the REU's registers for that, but the command. Destroys A.
SetReu: sta reuC64+1
        stx reuLen+1
        lda #0
        sta reuC64
        sta reuAddr
        sta reuAddr+1
        sta reuAddr+2
        sta reuLen
        sta reuCtrl
        rts

; TryDma: X pages from the REU to page A with mmuRam = Y meanwhile, and
; where they went. Output: A = the bits of RES_BLOCK, number = cycles.
; Destroys X, Y.
REU_NOTHING     = REU_FETCH & $7F       ; the command without "execute"
TryDma:
        sta dmaPage
        stx dmaPages
        sty dmaMmu
        ldy #KEY_BLOCK0
        sty blockKey
        ldy #MMU_RAM_IO
        jsr FillTarget
        ldy #KEY_BLOCK1
        sty blockKey
        ldy #MMU_BLOCK1_IO
        jsr FillTarget

        ldy #REU_NOTHING        ; what the measuring takes
        jsr @timed
        sta number
        stx number+1
        ldy #REU_FETCH
        jsr @timed
        sec
        sbc number
        sta number
        txa
        sbc number+1
        sta number+1

        ldy #KEY_BLOCK1
        lda #MMU_BLOCK1_IO
        jsr @test
        ldy #KEY_BLOCK0
        lda #MMU_RAM_IO
        jsr @test
        ldy #KEY_REU
        lda #MMU_BLOCK1_IO
        jsr @test
        ldy #KEY_REU
        lda #MMU_RAM_IO
        jsr @test
        lda tmp
        and #%1111
        rts

; One DMA (command Y) between a timer's start and end: X/A = cycles
@timed: lda dmaPage
        ldx dmaPages
        jsr SetReu
        lda #$FF
        sta cia2TimerA
        sta cia2TimerA+1
        ldx dmaMmu
        lda #CIA_ONCE
        sta cia2CtrlA
        lda #MMU_BLOCK1_IO
        jsr ZP_DMA
        lda #CIA_STOP
        sta cia2CtrlA
        lda cia2TimerA+1
        eor #$FF
        tax
        lda cia2TimerA
        eor #$FF
        rts

; Do all pages hold the pattern of key Y in configuration A? Into tmp.
@test:  sty blockKey
        sta speed
        lda dmaPage
        sta ptr+1
        lda #0
        sta ptr
        sta blockPage
@page:  lda speed
        jsr ZP_TEST
        cmp #0
        bne @wrong
        inc ptr+1
        inc blockPage
        lda blockPage
        cmp dmaPages
        bne @page
        sec
        rol tmp
        rts
@wrong: clc
        rol tmp
        rts

; FillTarget: TryDma's target; FillPages: X pages from page A, with the
; pattern of blockKey, in configuration Y. Destroys A, X, Y.
FillTarget:
        lda dmaPage
        ldx dmaPages
FillPages:
        sty speed
        stx count
        sta ptr+1
        lda #0
        sta ptr
        sta blockPage
@page:  lda speed
        jsr ZP_FILL
        inc ptr+1
        inc blockPage
        lda blockPage
        cmp count
        bne @page
        rts

; Code for the zero page, which is RAM block 0's in every configuration.
; It holds no absolute address of its own place.
ZP_FILL         = ZP_CODE
ZP_TEST         = ZP_CODE + zpTest - zpCode
ZP_DMA          = ZP_CODE + zpDma - zpCode
ZP_VECTORS      = ZP_CODE + zpVectors - zpCode
zpCode:
; ZP_FILL: page ptr with byte ^ blockPage ^ blockKey, in configuration A;
; then block 0 again. Destroys A, Y.
        sta mmuConfig
        ldy #0
@fill:  tya
        eor blockPage
        eor blockKey
        sta (ptr),y
        iny
        bne @fill
        lda #MMU_RAM_IO
        sta mmuConfig
        rts
; ZP_TEST: page ptr against that. Output: A = 0 when all bytes are right.
zpTest: sta mmuConfig
        ldx #0
        ldy #0
@test:  tya
        eor blockPage
        eor blockKey
        cmp (ptr),y
        beq @right
        ldx #1
@right: iny
        bne @test
        lda #MMU_RAM_IO
        sta mmuConfig
        txa
        rts
; ZP_DMA: REU command Y with mmuRam = X, mmuConfig = A; then as before.
zpDma:  stx mmuRam
        sta mmuConfig
        sty reuCmd
        lda #MMU_RAM_IO
        sta mmuConfig
        lda #MMU_COMMON_1K
        sta mmuRam
        rts
; ZP_VECTORS: in block 1 RESTORE goes to an rti here.
zpVectors:
        lda #MMU_BLOCK1_IO
        sta mmuConfig
        lda #ZP_CODE + zpRti - zpCode
        sta VEC_NMI
        lda #0
        sta VEC_NMI+1
        lda #MMU_RAM_IO
        sta mmuConfig
        rts
zpRti:  rti
zpCodeEnd:
        .assert ZP_CODE + zpCodeEnd - zpCode < $FB, error, "probe128.s: the zero page"

; BlankVic: the 40-column screen off, from the next frame on (no cycles
; taken from the CPU, and nothing to see of what the VIC-II reads). ShowVic:
; on again. Destroy A.
VIC_OFF         = $0B
VIC_ON          = $1B
BlankVic:
        lda #VIC_OFF
        sta vicCtrl1
@low:   bit vicCtrl1            ; to the lines from 256, and past them
        bpl @low
@high:  bit vicCtrl1
        bmi @high
        rts
ShowVic:
        lda #VIC_ON
        sta vicCtrl1
        rts

; ShowSpeeds: "1 MHz n" and "2 MHz n" at row Y: the words at RESULTS + X.
ShowSpeeds:
        stx index
        sty count
        lda #<@slow
        sta @text
        lda #>@slow
        sta @text+1
        ldx #COL_VALUE
        jsr @one
        lda #<@fast
        sta @text
        lda #>@fast
        sta @text+1
        inc index
        inc index
        ldx #COL_FAST - COL_SLOW + COL_VALUE
@one:   txa
        pha
        ldy count
        jsr PrintAt
@text:  .word 0
        ldx index
        lda RESULTS,x
        sta number
        lda RESULTS+1,x
        sta number+1
        pla
        clc
        adc #COL_SLOW - COL_VALUE
        tax
        ldy count
        jmp ShowNumber
        .segment "STRINGS"
@slow:  .byte "1 MHz", 0
@fast:  .byte "2 MHz", 0
        .segment "PROGRAM"

; ShowNumber: number (word) in decimal at row Y, column X. Destroys all.
ShowNumber:
        stx col
        sty row
        ldx #0                  ; numText's place
        ldy #0                  ; the power of ten
@digit: lda #'0'
        sta numText,x
@less:  sec
        lda number
        sbc tenLo,y
        pha
        lda number+1
        sbc tenHi,y
        bcc @done
        sta number+1
        pla
        sta number
        inc numText,x
        bne @less               ; (always)
@done:  pla
        iny
        lda numText,x
        cmp #'0'
        bne @keep
        cpx #0                  ; no zero in front, but for the last digit
        bne @keep
        cpy #TENS
        bne @digit
@keep:  inx
        cpy #TENS
        bne @digit
        lda #0
        sta numText,x
        ldy row
        ldx col
        jsr PrintAt
        .word numText
        rts
tenLo:  .byte <10000, <1000, <100, <10, <1
tenHi:  .byte >10000, >1000, >100, >10, >1
TENS    = * - tenHi

; --- The screens ------------------------------------------------------

; PrintAt: a zero-ended ASCII string on both screens. Input: Y row, X
; column, the string's address in the word after the jsr. Characters
; past the character set print as their low 7 bits; no line wrap.
; Destroys A, X, Y.
PrintAt:
        stx col
        sty row
        pla                     ; the word after the call
        sta ptr
        pla
        sta ptr+1
        ldy #1
        lda (ptr),y
        sta text
        iny
        lda (ptr),y
        sta text+1
        clc                     ; return after it
        lda ptr
        adc #2
        tax
        lda ptr+1
        adc #0
        pha
        txa
        pha

        lda #0                  ; vicPtr = row * 40, vdcCell = row * 80
        sta vicPtr+1
        lda row
        asl
        asl
        asl
        sta vicPtr              ; row * 8 (below 256)
        sta tmp
        asl
        rol vicPtr+1
        asl
        rol vicPtr+1
        clc
        adc tmp
        sta vicPtr
        bcc @twice
        inc vicPtr+1
@twice: lda vicPtr
        asl
        sta vdcCell
        lda vicPtr+1
        rol
        sta vdcCell+1
        lda col                 ; then the column
        clc
        adc vicPtr
        sta vicPtr
        lda vicPtr+1
        adc #>VIC_SCREEN
        sta vicPtr+1
        .assert <VIC_SCREEN = 0, error, "probe128.s: the screen at a page"
        lda col
        clc
        adc #VDC_MARGIN
        adc vdcCell
        sta vdcCell
        bcc @addr
        inc vdcCell+1
@addr:  jsr VdcAddress

        ldy #0
@char:  lda (text),y
        beq @end
        and #$7F
        cmp #$60                ; ASCII to screen code (upper/lower set)
        bcc @put
        sbc #$60
@put:   sta (vicPtr),y
        jsr VdcPut
        iny
        bne @char
@end:   rts

; ClearVic: spaces in white on the 40-column screen. Destroys A, X.
ClearVic:
        ldx #0
@cell:  lda #SPACE
        .repeat 4, i
        sta VIC_SCREEN + i * $100,x
        .endrepeat
        lda #COLOUR_TEXT
        .repeat 4, i
        sta COLOUR_RAM + i * $100,x
        .endrepeat
        inx
        bne @cell
        rts

; VdcInit: the VDC from its power-on state to 80 x 25 text without
; attributes, white on black, the characters from the character ROM; its
; version to RES_VDC. Input: RES_PAL. Destroys A, X, Y.
VdcInit:
        lda vdcAddr
        and #VDC_VERSION
        sta RES_VDC
        ldy #0
@reg:   ldx vdcInit,y
        bmi @regs
        lda vdcInit+1,y
        jsr VdcWrite
        iny
        iny
        bne @reg
@regs:  lda RES_PAL
        beq @scroll
        ldx #VDCR_ROWS_TOTAL    ; 50 Hz: more lines
        lda #VDC_PAL_ROWS
        jsr VdcWrite
        ldx #VDCR_VSYNC
        lda #VDC_PAL_VSYNC
        jsr VdcWrite
@scroll:
        ldy RES_VDC
        beq @chars              ; (version 0 keeps 0)
        ldx #VDCR_HSCROLL
        lda #VDC_HSCROLL_NEW
        jsr VdcWrite

@chars: lda #0                  ; the characters: 8 lines from the ROM,
        sta vdcCell             ; 8 empty
        lda #VDC_CHARS_HI
        sta vdcCell+1
        jsr VdcAddress
        lda #<CHARROM_LOWER
        sta ptr
        lda #>CHARROM_LOWER
        sta ptr+1
        lda #CHARS
        sta index
@char:  lda #MMU_CHARROM        ; (no I/O meanwhile)
        sta mmuConfig
        ldy #7
@fetch: lda (ptr),y
        sta charBuf,y
        dey
        bpl @fetch
        lda #MMU_RAM_IO
        sta mmuConfig
        ldy #0
@line:  lda charBuf,y           ; (8 to 15 are zero)
        jsr VdcPut
        iny
        cpy #VDC_CHAR_LINES
        bne @line
        clc
        lda ptr
        adc #8
        sta ptr
        bcc @next
        inc ptr+1
@next:  dec index
        bne @char

        lda #0                  ; the screen: 2000 spaces
        sta vdcCell
        sta vdcCell+1
        jsr VdcAddress
        ldy #>VDC_CELLS + 1     ; (whole pages: up to $07FF)
        ldx #0
@cell:  lda #SPACE
        jsr VdcPut
        inx
        bne @cell
        dey
        bne @cell
        rts

; VdcAddress: the VDC's next address = vdcCell, its data register selected.
; Destroys A, X.
VdcAddress:
        ldx #VDCR_ADDR_HI
        lda vdcCell+1
        jsr VdcWrite
        ldx #VDCR_ADDR_LO
        lda vdcCell
        jsr VdcWrite
        ldx #VDCR_DATA
        stx vdcAddr
        rts

; VdcWrite: A to VDC register X. Destroys no register.
VdcWrite:
        stx vdcAddr
; VdcPut: A to the selected VDC register (VDCR_DATA: the next cell).
VdcPut: bit vdcAddr
        bpl VdcPut
        sta vdcData
        rts

; --- Data -------------------------------------------------------------

magic:  .byte "GU128"

; VDC register, value; $80 ends. 80 x 25 characters of 8 x 8 at 60 Hz:
; the KERNAL's own timing (Mapping the Commodore 128, "VDC registers"),
; attributes, cursor and blinking off.
VDC_PAL_ROWS    = $26
VDC_PAL_VSYNC   = $20
VDC_HSCROLL_NEW = $07           ; versions from 1 start at 7, not 0
vdcInit:
        .byte 0, $7E            ; characters a line in all, - 1
        .byte 1, 80             ; shown
        .byte 2, $66            ; horizontal sync position
        .byte 3, $49            ; sync widths
        .byte VDCR_ROWS_TOTAL, $20
        .byte 5, 0
        .byte 6, 25             ; rows shown
        .byte VDCR_VSYNC, $1D
        .byte 8, 0              ; no interlace
        .byte 9, 7              ; lines a row, - 1
        .byte 10, $20           ; no cursor
        .byte 11, 7
        .byte 12, 0             ; screen at $0000
        .byte 13, 0
        .byte 22, $78           ; character width
        .byte 23, 8             ; character height
        .byte 24, 0             ; no scroll, not reversed
        .byte VDCR_HSCROLL, 0   ; text, no attributes
        .byte 26, $F0           ; white on black
        .byte 27, 0
        .byte 28, VDC_CHARS_HI
        .byte 29, 7
        .byte 34, $7D           ; blanking
        .byte 35, $64
        .byte 36, 5             ; refresh
        .byte $80

reuBankOf:
        .byte 0, 1, 2, 4, 8, 16, 32, 64, 128    ; first bank past size n - 1
        .assert * - reuBankOf = REU_SIZES, error, "probe128.s: reuBankOf"

.define SIZES   size0, size1, size2, size3, size4, size5, size6, size7, size8
sizeLo: .lobytes SIZES
sizeHi: .hibytes SIZES
size0:  .byte "64 KB", 0
size1:  .byte "128 KB", 0
size2:  .byte "256 KB", 0
size3:  .byte "512 KB", 0
size4:  .byte "1 MB", 0
size5:  .byte "2 MB", 0
size6:  .byte "4 MB", 0
size7:  .byte "8 MB", 0
size8:  .byte "16 MB", 0

; The ROM banks that carry the test pattern (Makefile, PATTERN128): one for
; each address bit of 1 MB, and the last.
BANK_FACTOR     = 37            ; tools/dev/mkcrt.py, pattern()
bankList:
        .byte 1, 2, 4, 8, 16, 31
BANKS_TESTED    = * - bankList
bankPages:                      ; each of the 16 KB slots, below and above I/O
        .byte $81, $BF, $C0, $FE
BANK_PAGES      = * - bankPages

DMA_PAGE_LOW    = $8000         ; ROM pages of ShowDma: the start-up itself,
DMA_PAGE_HIGH   = $E000         ; and HIGHPAGE below

charBuf:        .res VDC_CHAR_LINES, 0
reuBuf:         .byte 0
cmdLen:         .byte 0
dataEnd:        .word 0

; A page to recognise in the upper 16 KB of ROM bank 0 (ShowDma).
        .segment "HIGHPAGE"
        .assert * = DMA_PAGE_HIGH, lderror, "probe128.s: HIGHPAGE"
        .repeat 256, i
        .byte (i * 7 + 3) & $FF
        .endrepeat

        .segment "PBSS"
        .align $100
dmaBuf:         .res $100
dmaSaved:       .res $100
reuSaved:       .res REU_SIZES
cmdBuf:         .res 2
statBuf:        .res UCI_STAT_MAX + 1
numText:        .res 6
ramByte:        .res $100         ; CountRamBanks
highBuf:        .res $400         ; ShowRomHigh
