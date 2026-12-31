; load128.s - the C128 system's loader (docs/design/C128.md, "The kernal's
; gates"): the program of the cartridge's start-up (boot128.s), run from RAM
; block 0. The system image goes to the REU from $020000 (mkimage.py), from
; the cartridge's ROM banks (mkcrt.py --image); from there each part is
; fetched to its address in RAM block 1, the kernal's parts for block 0 (from
; B0_ROW on) to block 0, the 40-column picture last; then the kernal starts.
; Empty stretches are not in the cartridge: NextPart fills them with $FF.
;
; Two versions (Makefile): build/geoultra128.crt's, with LOAD_ROM = 1; and
; build/load128.bin, a function ROM of 32 KB for x128, which has not the
; Ultimate's cartridge: there VICE puts the image into the REU.

        .ifndef LOAD_ROM
LOAD_ROM        = 0
        .endif

        .include "hw.inc"
        .include "image128.inc"
        .include "startpic.inc"

        .export Program

RAM0_IO         = %00111110     ; mmuConfig: RAM block 0, with I/O ...
RAM0_ALL        = %00111111     ; ... and without
RAM_B1          = %01000000     ; mmuRam: DMA and VIC-II in block 1, no
keepScreen      = $2B           ; PIC_KEEP and PIC_KEEP80, or 0
RAM_B0          = %00000000     ; common RAM; in block 0
IMG_ROW         = 7             ; a row of the table: REU, address, length
COLD_START      = $4E80         ; init.s
TRAMPOLINE      = $0100         ; (the stack page: the same in both blocks)
FF_ROW          = (IMG_COUNT - 6) * IMG_ROW     ; the page of the interrupt
                                ; entry: for block 1 and for block 0
B0_ROW          = (IMG_COUNT - 5) * IMG_ROW     ; block 0's own two
PIC_ROW         = (IMG_COUNT - 3) * IMG_ROW     ; the 40 columns' picture, in block 1
LOW_ROW         = (IMG_COUNT - 1) * IMG_ROW     ; block 0's pages 2 and 3 (kcall128.s)

        .segment "PROGRAM"

.if LOAD_ROM
RES_PAL         = $1C07         ; (screens128.inc; as the test screen's)
RES_VDC         = $1C08
PICTURE         = 1             ; (screens128.inc: PrintAt)
        .include "screens128.inc"
        .include "splash128.inc"

ROW_NAME        = 10
ROW_WORK        = 12
COL_TEXT        = 6
ROM_PART        = $8100         ; a bank's two parts (mkcrt.py): clear of its
ROM_PART_PAGES  = $4F           ; first bytes, the I/O area and the MMU's
ROM_HIGH        = $E000         ; registers at $FF00
ROM_HIGH_PAGES  = $1F
IMG_REU         = $020000
TRIES           = 5
REU_FAULT       = %00100000     ; reuStatus: a verify found a difference
CHECK_ROUNDS    = 512           ; ReuCheck: about 1 second (a multiple of 256)
CHECK_MODULE    = IMG_REU + 39 * $0200  ; the overlay module that failed,
CHECK_OTHER     = IMG_REU + 28 * $0200  ; what is there before it,
CHECK_LEN       = $01F0         ; their length (overlay.s OVL_SIZE)
CHECK_RAM       = $5D80         ; and where (free; the slot is $9D80)

romBank         = $20           ; zero page beside screens128.inc's
reuTo           = $21           ; word: the REU address's upper two bytes
left            = $23           ; word: pages still to copy
pages           = $25
tries           = $26
room            = $2C           ; pages of the ROM's part still to copy
part            = $2D           ; the next row of IMG_PARTS
fixed           = $2E           ; REU_FIX_C64 while a gap is filled, else 0
mark            = $27           ; ReuSize's byte
picShown        = $28           ; $80: the 80 columns show the picture
picColour       = $29           ; $80: the VDC has 64 KB, the picture its colours
count           = $2A           ; Status: lines left
HALF            = $80           ; REU bank: the second half of 16 MB

; The start picture in 80 columns (tools/dev/splash/mksplash128.py, packed in
; ROM bank 0). The registers it changes are the kernal's own (vdc.s): pixels
; black on light grey, a card's ink in the high nibble.
VDC_CONTROL     = 24            ; registers screens128.inc does not name
VDC_COLORS      = 26
VDC_CHARSET     = 28
VDC_COUNT       = 30
VDC_ATTR_HI     = 20
VDC_ATTR_LO     = 21
VDC_ATTR        = $4000         ; the colours in the VDC's RAM (GEOS's modes 2-4)
VDC_LINE_LEN    = 80

; Picture: drawn while the screen is black, then shown. ScreensInit was
; called. Destroys A, X, Y.
Picture:
        ldy #0
        jsr @regs               ; black on black, addresses for 64 KB
        lda #0                  ; 64 KB? A mark at 0 stays when a byte at
        sta picColour           ; every single address bit is written (as
        sta vdcCell             ; vdc.s VdcInit)
        sta vdcCell+1
        jsr VdcAddress
        lda #0
        jsr VdcPut
        lda #1
        sta vdcCell
@bit:   jsr VdcAddress
        lda #$FF
        jsr VdcPut
        asl vdcCell
        rol vdcCell+1
        bcc @bit
        jsr VdcAddress          ; (vdcCell is 0 again)
:       bit vdcAddr
        bpl :-
        lda vdcData
        bne @small
        lda #$80
        sta picColour
        bne @draw               ; (always)
@small: ldy #@reg16 - @reg
        jsr @regs
@draw:  jsr VdcAddress
        lda #<PictureData
        ldx #>PictureData
        jsr Unpack
        bit picColour
        bpl @mono
        lda #>VDC_ATTR
        sta vdcCell+1
        jsr VdcAddress
        lda #<(PictureData + PIC_COLOURS)
        ldx #>(PictureData + PIC_COLOURS)
        jsr Unpack
        ldy #@reg64 - @reg
        bne @show               ; (always)
@mono:  lda #<PIC_LINE          ; a line for the band
        sta vdcCell
        lda #>PIC_LINE
        sta vdcCell+1
        jsr VdcAddress
        lda #$FF
        jsr VdcPut
        ldx #VDC_COUNT
        lda #VDC_LINE_LEN - 1
        jsr VdcWrite
        ldy #@reg1 - @reg
@show:  lda #$80
        sta picShown
        lda RES_VDC             ; (versions from 1 start at 7, not 0)
        beq @regs
        lda #VDC_HSCROLL_NEW
        ora @reg + 1,y          ; (the first of its rows: VDCR_HSCROLL)
        sta @reg + 1,y
@regs:  ldx @reg,y              ; rows of register, value from Y on; $80 ends
        bmi @end
        lda @reg + 1,y
        jsr VdcWrite
        iny
        iny
        bne @regs
@end:   rts
@reg:   .byte VDC_COLORS, $00, VDC_CHARSET, $3F, $80
@reg16: .byte VDC_CHARSET, $2F, $80
@reg64: .byte VDCR_HSCROLL, $C0         ; bitmap, colours
        .byte VDC_ATTR_HI, >VDC_ATTR, VDC_ATTR_LO, <VDC_ATTR
        .byte VDC_CONTROL, $40, VDC_COLORS, $E0, $80
@reg1:  .byte VDCR_HSCROLL, $80         ; bitmap
        .byte VDC_CONTROL, $40, VDC_COLORS, $E0, $80

; Unpack: packed data in ROM bank 0 at A/X to the VDC's RAM from its address
; on. Destroys A, X, Y.
Unpack: sta ptr
        stx ptr+1
        lda #MMU_CART           ; the ROM and I/O; this code in RAM below it
        sta mmuConfig
        ldy #0
@next:  jsr @byte
        tax
        beq @end
        bmi @run
        stx tmp
@plain: jsr @byte
        jsr VdcPut
        dec tmp
        bne @plain
        beq @next               ; (always)
@run:   and #$7F
        sta tmp
        dec tmp
        jsr @byte
        jsr VdcPut              ; one, and tmp more
        ldx #VDC_COUNT
        lda tmp
        jsr VdcWrite
        ldx #VDCR_DATA
        stx vdcAddr
        bne @next               ; (always)
@byte:  lda (ptr),y
        inc ptr
        bne :+
        inc ptr+1
:       rts
@end:   lda #RAM0_IO
        sta mmuConfig
        rts

; Status: message A (MSG_) on the picture. Destroys A, X, Y.
Status: tax
        lda #<(PictureData + PIC_STATUS)
        sta ptr
        lda #>(PictureData + PIC_STATUS)
        sta ptr+1
@msg:   dex
        bmi @at
        lda ptr
        clc
        adc #<STATUS_SIZE
        sta ptr
        lda ptr+1
        adc #>STATUS_SIZE
        sta ptr+1
        bne @msg                ; (always)
@at:    lda #<STATUS_ADDR
        sta vdcCell
        lda #>STATUS_ADDR
        sta vdcCell+1
        lda #STATUS_LINES
        sta count
        lda #MMU_CART
        sta mmuConfig
@line:  jsr VdcAddress
        ldy #0
@byte:  lda (ptr),y
        jsr VdcPut
        iny
        cpy #STATUS_CELLS
        bne @byte
        tya
        clc
        adc ptr
        sta ptr
        bcc :+
        inc ptr+1
:       lda vdcCell
        clc
        adc #VDC_LINE_LEN
        sta vdcCell
        bcc :+
        inc vdcCell+1
:       dec count
        bne @line
        lda #RAM0_IO
        sta mmuConfig
        rts

        .segment "PICTURE"
PictureData:
        .incbin "splash128.bin"
        .segment "PROGRAM"

; ReuSize: C set when the REU has 16 MB. In a smaller one the banks from HALF
; on are the lower ones again: a mark in bank 0 (free until the kernal's
; start) is seen there too, twice, each time another. Nothing is written to
; bank HALF: after a reboot a drive's data may still be there. Destroys A, X, Y.
ReuSize:
        ldx #$55
        jsr @seen
        bcs @end
        ldx #$AA
@seen:  stx mark
        ldy #0
        lda #REU_STASH
        jsr @byte
        ldy #HALF
        lda #REU_FETCH
        jsr @byte
        cpx mark
        clc
        beq @end
        sec
@end:   rts
@byte:  pha                     ; command A for the byte at 0 of bank Y
        lda #0
        sta reuAddr
        sta reuAddr+1
        sta reuC64+1
        sta reuLen+1
        sta reuCtrl
        sty reuAddr+2
        lda #<mark
        sta reuC64
        lda #1
        sta reuLen
        pla
        sta reuCmd
        rts

; ReuCheck: C clear when copies from the REU leave bytes out. Seen on a C128
; (PAL) with an Ultimate II+ and firmware 3.14d, 2026-12-25: 1 copy of module
; 39 in about 240 left the byte at $0177 as it was, and GeoUltra128 hung later;
; never with "PHI2 edge recovery" on. So: another module, that one over it, and
; the REU compares. Destroys A, X, Y.
ReuCheck:
        .assert <CHECK_ROUNDS = 0 && <CHECK_MODULE = 0 && <CHECK_OTHER = 0, error, "ReuCheck: low bytes"
        .assert ^CHECK_MODULE = ^CHECK_OTHER, error, "ReuCheck: one bank"
        lda #0
        sta left
        lda #>CHECK_ROUNDS
        sta left+1
@round: lda #>CHECK_OTHER
        ldy #REU_FETCH
        jsr @dma
        lda #>CHECK_MODULE
        ldy #REU_FETCH
        jsr @dma
        bit reuStatus           ; (reading it clears its bits)
        lda #>CHECK_MODULE
        ldy #REU_VERIFY
        jsr @dma
        lda reuStatus
        and #REU_FAULT
        clc
        bne @end
        dec left
        bne @round
        dec left+1
        bne @round
        sec
@end:   rts
@dma:   sta reuAddr+1           ; command Y for the module at page A
        lda #0
        sta reuAddr
        sta reuCtrl
        lda #^CHECK_MODULE
        sta reuAddr+2
        lda #<CHECK_RAM
        sta reuC64
        lda #>CHECK_RAM
        sta reuC64+1
        lda #<CHECK_LEN
        sta reuLen
        lda #>CHECK_LEN
        sta reuLen+1
        sty reuCmd
        rts

; AnyKey: until no key is down, then until one is. Destroys A.
AnyKey: lda #$FF
        sta $DC02               ; CIA 1: every column low, the rows read
        lda #0
        sta $DC03
        sta $DC00
@up:    lda $DC01
        cmp #$FF
        bne @up
@down:  lda $DC01
        cmp #$FF
        beq @down
        rts

; CopyRom: the image from the ROM banks, from 1 on, to the REU, each part
; compared after it was copied (and copied again when it differs: the II+'s
; DMA was seen to damage bytes on some machines). C set when it is all right.
CopyRom:
        lda #MMU_CART           ; the cartridge and I/O
        sta mmuConfig
        lda #<(IMG_REU >> 8)
        sta reuTo
        lda #^IMG_REU
        sta reuTo+1
        lda #0
        sta part
        sta left
        sta left+1
        jsr NextPart
        lda #1
        sta romBank
@bank:  lda romBank
        sta c128RomBank
        lda #>ROM_PART
        ldx #ROM_PART_PAGES
        jsr CopyPart
        bcc @end
        lda #>ROM_HIGH
        ldx #ROM_HIGH_PAGES
        jsr CopyPart
        bcc @end
        inc romBank
        lda left
        ora left+1
        bne @bank
        sec
@end:   lda #0
        sta c128RomBank
        lda #RAM0_IO
        sta mmuConfig
        rts

; CopyPart: X pages from page A of the ROM bank to the REU, over as many parts
; of the image as they hold (NextPart). C clear when they do not get across.
; Destroys A, X, Y.
CopyPart:
        tay                     ; (Y: the ROM's page from here on)
        stx room
@more:  lda left+1              ; pages: the smaller of room and left
        bne @size
        ldx room
        cpx left
        bcc @size1
        ldx left
        beq @right              ; (nothing left)
        bne @size1
@size:  ldx room
@size1: stx pages
        jsr CopyPages
        bcc @end
        tya
        clc
        adc pages
        tay
        lda room                ; (before NextPart: it uses pages)
        sec
        sbc pages
        sta room
        lda left
        sec
        sbc pages
        sta left
        bcs :+
        dec left+1
:       ora left+1
        bne :+
        jsr NextPart
        bcc @end
:       lda room
        bne @more
@right: sec
@end:   rts

; CopyPages: `pages` pages to the REU and reuTo after them, compared, and
; again when they differ. C clear when they do not get across. Keeps X, Y.
CopyPages:
        lda #TRIES
        sta tries
@again: lda #REU_STASH
        jsr RunReu
        bit reuStatus           ; (reading it clears its bits)
        lda #REU_VERIFY
        jsr RunReu
        lda reuStatus
        and #REU_FAULT
        beq @done
        dec tries
        bne @again
        clc
        rts
@done:  lda reuTo
        clc
        adc pages
        sta reuTo
        bcc :+
        inc reuTo+1
:       sec
        rts

; NextPart: the image's next part (IMG_PARTS) to reuTo and left; what lies
; between, and is not in the cartridge, is filled with $FF in the REU. left =
; 0 after the last one. C clear when that does not get across. Keeps Y.
NextPart:
        ldx part
        cpx #IMG_PART_COUNT * 4
        beq @done               ; (left is 0)
        lda #REU_FIX_C64
        sta fixed
@fill:  lda reuTo               ; 32 pages at a time: parts are 8 KB banks
        cmp parts,x
        bne :+
        lda reuTo+1
        cmp parts+1,x
        beq @there
:       lda #$20
        sta pages
        jsr CopyPages
        bcs @fill
        rts
@there: lda #0
        sta fixed
        lda parts+2,x
        sta left
        lda parts+3,x
        sta left+1
        inx
        inx
        inx
        inx
        stx part
@done:  sec
        rts
parts:  IMG_PARTS
gapFill:.byte $FF

; RunReu: command A for `pages` pages from page Y of the ROM, or gapFill's
; byte (fixed). Keeps X, Y.
RunReu: pha
        lda #0
        sta reuC64
        sta reuAddr
        sta reuLen
        lda fixed               ; 0, or $FF all over (NextPart)
        sta reuCtrl
        beq :+
        lda #<gapFill
        sta reuC64
        lda #>gapFill
        bne :++
:       tya
:       sta reuC64+1
        lda reuTo
        sta reuAddr+1
        lda reuTo+1
        sta reuAddr+2
        lda pages
        sta reuLen+1
        pla
        sta reuCmd
        rts
.endif

Program:
        sei
        lda #RAM0_IO
        sta mmuConfig
        lda #0                  ; a restart: the screen it left, once
                                ; (startpic.inc KEEP_MARK)
        ldx KEEP_MARK
        cpx #KEEP_1
        bne :+
        ldx KEEP_MARK + 1
        cpx #KEEP_2
        bne :+
        sta KEEP_MARK
        lda KEEP_MARK + 2
        and #PIC_KEEP | PIC_KEEP80
:       sta keepScreen
.if LOAD_ROM
        lda #0
        sta picShown
        jsr ScreensInit
        jsr Picture
        Say ROW_NAME, COL_TEXT, "GeoUltra128"
        lda #$55                ; an REU must be there
        sta reuC64
        cmp reuC64
        bne @noreu
        lda #$AA
        sta reuC64
        cmp reuC64
        beq @reu
@noreu: lda #MSG_NO_REU
        jsr Status
        Say ROW_WORK, COL_TEXT, "No REU found: enable the REU"
        Say ROW_WORK + 1, COL_TEXT, "(16 MB) in the Ultimate's menu."
@halt:  jmp @halt
@reu:   jsr ReuSize
        bcs @size
        lda #MSG_SMALL_REU
        jsr Status
        Say ROW_WORK, COL_TEXT, "The REU is too small: set it to"
        Say ROW_WORK + 1, COL_TEXT, "16 MB in the Ultimate's menu."
        jmp @halt
@size:  Say ROW_WORK, COL_TEXT, "Copying the system to the REU ..."
        jsr CopyRom
        bcs @copied
        lda #MSG_BAD_REU
        jsr Status
        Say ROW_WORK, COL_TEXT, "The REU does not keep the system."
        jmp @halt
@copied:
        jsr ReuCheck
        bcs @good
        lda #MSG_SKIPS          ; (it may work all the same: a key goes on)
        jsr Status
        Say ROW_WORK, COL_TEXT, "Copies from the REU skip bytes:  "
        Say ROW_WORK + 1, COL_TEXT, "GeoUltra may hang. Change"
        Say ROW_WORK + 2, COL_TEXT, "PHI2 edge recovery (on/off)"
        Say ROW_WORK + 3, COL_TEXT, "in the Ultimate's menu."
        Say ROW_WORK + 5, COL_TEXT, "Start with any key."
        jsr AnyKey
@good:  lda #MSG_STARTING
        jsr Status
        Say ROW_WORK, COL_TEXT, "Starting GeoUltra ...            "
.endif
        lda #RAM_B1
        sta mmuRam
        lda #0                  ; no picture while it loads
        sta vicCtrl1
        ldx #0
@part:  cpx #B0_ROW
        beq @block0
        jsr Fetch
        txa
        clc
        adc #IMG_ROW
        tax
        bne @part               ; (always)
@block0:
        lda #RAM_B0
        sta mmuRam
        jsr Fetch
        ldx #B0_ROW + IMG_ROW
        jsr Fetch
        ldx #FF_ROW
        jsr Fetch
        ldx #LOW_ROW
        jsr Fetch
        lda #RAM_B1
        sta mmuRam
        ldx #PIC_ROW            ; the start picture in 40 columns: its bitmap
        jsr Fetch               ; and its colours
        ldx #PIC_ROW + IMG_ROW
        jsr Fetch
        ldx #jumpEnd - jump - 1
@copy:  lda jump,x
        sta TRAMPOLINE,x
        dex
        bpl @copy
        jmp TRAMPOLINE

; Fetch: row X of the table from the REU, with all RAM visible (the DMA
; starts when mmuConfig is written). Keeps X.
Fetch:  lda table,x
        sta reuAddr
        lda table+1,x
        sta reuAddr+1
        lda table+2,x
        sta reuAddr+2
        lda table+3,x
        sta reuC64
        lda table+4,x
        sta reuC64+1
        lda table+5,x
        sta reuLen
        lda table+6,x
        sta reuLen+1
        lda #0
        sta reuCtrl
        lda #REU_FETCH_FF00
        sta reuCmd
        lda #RAM0_ALL
        sta mmuConfig
        lda #RAM0_IO
        sta mmuConfig
        rts

jump:   lda #RAM_IO             ; RAM block 1, I/O: the kernal
        sta mmuConfig
.if LOAD_ROM
        lda picColour           ; (init.s: the picture stays for now)
        lsr a
        ora #PIC_VDC
        ora keepScreen
        tax
        .assert START_X80 = (STATUS_ADDR .mod VDC_LINE_LEN) * 8 && START_Y <= STATUS_ADDR / VDC_LINE_LEN, error, "startpic.inc"
.else
        ldx keepScreen
.endif
        lda #START_MARK
        ldy #START_MARK2
        jmp COLD_START
jumpEnd:

table:  IMG_TABLE

        .segment "STRINGS"      ; (none here; boot128.s counts them in)
        .segment "HIGHPAGE"
