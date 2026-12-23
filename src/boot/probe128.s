; GeoUltra 128 test screen: what the start-up (boot128.s) found, on the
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
;   +16 the Ultimate's identification, zero-ended

        .include "hw.inc"
        .include "hw128.inc"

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
CHECKS_ALL      = 6
NOT_THERE       = $FF

PAL_RASTER      = $20           ; NTSC's last raster line is $106, PAL's $137
VEC_NMI         = $FFFA         ; in RAM with MMU_RAM_IO
VEC_NMI_KERNAL  = $0318         ; the KERNAL's own, with MMU_CHARROM

REU_SIZES       = 9             ; 64 KB x 1, 2, 4 ... 256
REU_TAG         = $A5           ; tag of size n: REU_TAG ^ n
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
ROW_END         = 14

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

        ldx #RES_NAME_MAX + (RES_NAME - RESULTS) - 1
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
        Say ROW_TITLE, COL_LABEL, "GeoUltra 128"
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
; (n ^ (n >> 8) ^ bank * 37) & $FF. Output: X = 0 right, 1 wrong.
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
        .byte $80, $BF, $C0, $FE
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
numText:        .res 3
