; load128.s - the C128 system's loader (docs/design/C128.md, "The kernal's
; gates"): the program of the cartridge's start-up (boot128.s), run from RAM
; block 0. The system image goes to the REU from $020000 (mkimage.py), from
; the cartridge's ROM banks (mkcrt.py --image); from there each part is
; fetched to its address in RAM block 1, the last two (the kernal's parts for
; block 0) to block 0, then the kernal starts.
;
; Two versions (Makefile): build/geoultra128.crt's, with LOAD_ROM = 1; and
; build/load128.bin, a function ROM of 32 KB for x128, which has not the
; Ultimate's cartridge: there VICE puts the image into the REU.

        .ifndef LOAD_ROM
LOAD_ROM        = 0
        .endif

        .include "hw.inc"
        .include "image128.inc"

        .export Program

RAM0_IO         = %00111110     ; mmuConfig: RAM block 0, with I/O ...
RAM0_ALL        = %00111111     ; ... and without
RAM_B1          = %01000000     ; mmuRam: DMA and VIC-II in block 1, no
RAM_B0          = %00000000     ; common RAM; in block 0
IMG_ROW         = 7             ; a row of the table: REU, address, length
COLD_START      = $4E80         ; init.s
TRAMPOLINE      = $0100         ; (the stack page: the same in both blocks)
FF_ROW          = (IMG_COUNT - 3) * IMG_ROW     ; the page of the interrupt
                                ; entry: for block 1 and for block 0
B0_ROW          = (IMG_COUNT - 2) * IMG_ROW     ; block 0's own two

        .segment "PROGRAM"

.if LOAD_ROM
RES_PAL         = $1C07         ; (screens128.inc; as the test screen's)
RES_VDC         = $1C08
        .include "screens128.inc"

ROW_NAME        = 10
ROW_WORK        = 12
COL_TEXT        = 6
ROM_PART        = $8100         ; a bank's two parts (mkcrt.py): clear of its
ROM_PART_PAGES  = $4F           ; first bytes, the I/O area and the MMU's
ROM_HIGH        = $E000         ; registers at $FF00
ROM_HIGH_PAGES  = $1F
IMG_PAGES       = IMG_BANKS * $20
IMG_REU         = $020000
TRIES           = 5
REU_FAULT       = %00100000     ; reuStatus: a verify found a difference

romBank         = $20           ; zero page beside screens128.inc's
reuTo           = $21           ; word: the REU address's upper two bytes
left            = $23           ; word: pages still to copy
pages           = $25
tries           = $26
mark            = $27           ; ReuSize's byte
HALF            = $80           ; REU bank: the second half of 16 MB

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
        lda #<IMG_PAGES
        sta left
        lda #>IMG_PAGES
        sta left+1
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

; CopyPart: X pages from page A, at most as many as are left. C clear when
; they do not get across. Destroys A, X, Y.
CopyPart:
        tay                     ; (Y: the ROM's page from here on)
        lda left+1
        bne @size
        cpx left
        bcc @size
        ldx left
        beq @right              ; (nothing left)
@size:  stx pages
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
:       lda left
        sec
        sbc pages
        sta left
        bcs @right
        dec left+1
@right: sec
        rts

; RunReu: command A for `pages` pages from page Y of the ROM. Keeps X, Y.
RunReu: pha
        lda #0
        sta reuC64
        sta reuAddr
        sta reuLen
        sta reuCtrl
        sty reuC64+1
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
.if LOAD_ROM
        jsr ScreensInit
        Say ROW_NAME, COL_TEXT, "GeoUltra128"
        lda #$55                ; an REU must be there
        sta reuC64
        cmp reuC64
        bne @noreu
        lda #$AA
        sta reuC64
        cmp reuC64
        beq @reu
@noreu: Say ROW_WORK, COL_TEXT, "No REU found: enable the REU"
        Say ROW_WORK + 1, COL_TEXT, "(16 MB) in the Ultimate's menu."
@halt:  jmp @halt
@reu:   jsr ReuSize
        bcs @size
        Say ROW_WORK, COL_TEXT, "The REU is too small: set it to"
        Say ROW_WORK + 1, COL_TEXT, "16 MB in the Ultimate's menu."
        jmp @halt
@size:  Say ROW_WORK, COL_TEXT, "Copying the system to the REU ..."
        jsr CopyRom
        bcs @copied
        Say ROW_WORK, COL_TEXT, "The REU does not keep the system."
        jmp @halt
@copied:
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
        lda #RAM_B1
        sta mmuRam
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
        jmp COLD_START
jumpEnd:

table:  IMG_TABLE

        .segment "STRINGS"      ; (none here; boot128.s counts them in)
        .segment "HIGHPAGE"
