; load128.s - the C128 system's loader (docs/design/C128.md, "The kernal's
; gates"): the program of the cartridge's start-up (boot128.s), run from RAM
; block 0. The system image is in the REU from $020000 (mkimage.py): here
; each part is fetched to its address in RAM block 1, the last two (the
; kernal's parts for block 0) to block 0, then the kernal starts.
;
; For x128 so far: VICE gets an REU with the image in it (tests/c128/).
; Copying the image from the cartridge's ROM banks to the REU comes with
; the first start on the real C128.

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

Program:
        sei
        lda #RAM0_IO
        sta mmuConfig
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
