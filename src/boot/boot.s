; GeoUltra C64 boot ROM: Megabyter bank 0 at $8000.
;
; Shows the boot splash (copied by the CPU from the cartridge ROM, so it
; also works without an REU), checks the REU, copies the system image
; (ROM banks 1..IMG_BANKS; the empty ones, not in the file, as $FF) into
; the REU at $020000, switches the
; cartridge off and fetches every remaining image to its C64 address
; (docs/reference/ARCHITECTURE.md, "Boot"), then starts the kernal. Status
; messages are pre-drawn strips of the splash's status line
; (tools/dev/splash/mksplash.py --boot).

        .include "hw.inc"
        .assert MACHINE = 64, error, "boot.s: the C64's boot ROM (boot128.s: the C128's)"
        .include "image.inc"
        .include "splash.inc"
        .include "startpic.inc"

        .import __LOADER_LOAD__, __LOADER_RUN__

IOINIT  = $FDA3
HALF    = $80                   ; REU bank: the second half of 16 MB
KERNAL  = $4E80                 ; ColdStart, loaded with the system (segment
                                ; INIT; BootGEOS / ResetHandle reboot from ROM)
IMG_ROW = 7                     ; table row: REU address, C64 address, length
SCREEN  = $A000
COLOURS = $8C00
STATUS_ADDR  = SCREEN + STATUS_ROW * 320 + STATUS_COL * 8
STATUS_LINE  = STATUS_CELLS * 8             ; bytes per cell row of a strip
STATUS_COLRS = COLOURS + STATUS_ROW * 40 + STATUS_COL

src     = $FB                   ; zero page pointers (before GEOS runs)
dst     = $FD

        .segment "HEADER"
        .word Cold, Cold
        .byte $C3, $C2, $CD, $38, $30   ; "CBM80"

        .segment "STARTUP"
Cold:   sei
        ldx #$FF
        txs
        cld
        jsr IOINIT
        lda #$0B                ; screen off while the splash is copied
        sta vicCtrl1
        ldx #0
@copy:  lda __LOADER_LOAD__,x
        sta __LOADER_RUN__,x
        lda __LOADER_LOAD__+$100,x
        sta __LOADER_RUN__+$100,x
        lda __LOADER_LOAD__+$200,x
        sta __LOADER_RUN__+$200,x
        inx
        bne @copy
        jmp Loader

        .segment "MESSAGES"
Messages:
        .incbin "splash_msg.bin"

        .segment "LOADER"

Loader: ldx #0                  ; the splash: CPU copies from the ROM
@splash:
        cpx #IMG_CPU * IMG_ROW
        beq @show
        stx row
        jsr CpuCopy
        lda row
        clc
        adc #IMG_ROW
        tax
        bne @splash
@show:  jsr ShowSplash

        lda #$55                ; an REU must be present
        sta reuC64
        cmp reuC64
        bne @none
        lda #$AA
        sta reuC64
        cmp reuC64
        beq @reu
@none:  lda #MSG_NO_REU
@error: jsr Status
        jsr StatusError
@halt:  jmp @halt
@reu:   jsr ReuSize
        lda #MSG_SMALL_REU
        bcc @error

        lda #1                  ; ROM bank n -> REU $020000 + (n-1) * $2000
        sta bank
@stash: lda bank
        sta mbBank
        sec
        sbc #1
        sta tmp
        asl
        asl
        asl
        asl
        asl
        sta reuAddr+1
        lda tmp
        lsr
        lsr
        lsr
        clc
        adc #2
        sta reuAddr+2
        lda #0
        sta reuAddr
        sta reuLen
        ldy #$80                ; from $8000, the ROM bank ...
        ldx #IMG_GAP_COUNT * 2 - 2
@gap:   lda bank
        cmp gaps,x
        bcc @next
        cmp gaps+1,x
        bcs @next
        lda #REU_FIX_C64        ; ... or, for one that is not in the
        ldx #<gapFill           ; cartridge (mkcrt.py), $FF all over
        ldy #>gapFill
        bne @from               ; (always)
@next:  dex
        dex
        bpl @gap
        lda #0
        tax
@from:  sta reuCtrl
        stx reuC64
        sty reuC64+1
        lda #$20
        sta reuLen+1
        lda #REU_STASH
        sta reuCmd
        inc bank
        lda bank
        cmp #IMG_BANKS + 1
        bne @stash

        lda #MSG_STARTING
        jsr Status
        lda #MB_OFF             ; cartridge off: $8000-$9FFF is RAM again
        sta mbCtrl

        ldx #IMG_CPU * IMG_ROW  ; fetch the other images with all RAM visible
@load:  lda table,x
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
        lda #RAM_ALL
        sta CPU_PORT
        lda REU_TRIGGER         ; the write starts the DMA: the byte that
        sta REU_TRIGGER         ; is there written back (it is the input
                                ; driver's, $FE80-: storing A put $30 into
                                ; it once an earlier image had loaded it)
        lda #RAM_IO
        sta CPU_PORT
        txa
        clc
        adc #IMG_ROW
        tax
        cpx #IMG_COUNT * IMG_ROW
        bne @load
        lda #START_MARK         ; (init.s: the picture stays for now)
        ldy #START_MARK2
        ldx #0
        jmp KERNAL
        .assert START_X = STATUS_COL * 8 && START_Y / 8 = STATUS_ROW, error, "startpic.inc"

; ReuSize: C set when the REU has 16 MB. In a smaller one the banks from HALF
; on are the lower ones again: a mark in bank 0's first byte is seen there
; too, twice, each time another. The byte is put back, and nothing is written
; to bank HALF: a mounted drive's data may be there (a reboot). As the C128's
; (load128.s). Destroys A, X, Y.
ReuSize:
        ldy #0
        lda #REU_FETCH
        jsr ReuByte
        lda tmp
        pha
        ldx #$55
        jsr @seen
        bcs @end
        ldx #$AA
        jsr @seen
@end:   pla
        sta tmp
        php
        ldy #0
        lda #REU_STASH
        jsr ReuByte
        plp
        rts
@seen:  stx tmp
        ldy #0
        lda #REU_STASH
        jsr ReuByte
        ldy #HALF
        lda #REU_FETCH
        jsr ReuByte
        cpx tmp
        clc
        beq @same
        sec
@same:  rts

; ReuByte: command A for the byte at 0 of REU bank Y, from or to tmp. Keeps
; X, Y.
ReuByte:
        pha
        lda #0
        sta reuAddr
        sta reuAddr+1
        sta reuLen+1
        sta reuCtrl
        sty reuAddr+2
        lda #<tmp
        sta reuC64
        lda #>tmp
        sta reuC64+1
        lda #1
        sta reuLen
        pla
        sta reuCmd
        rts

; Copy image table row X from the cartridge ROM with the CPU. Its REU
; address gives the place in the ROM: offset = address - $020000, bank =
; 1 + offset / $2000.
CpuCopy:
        lda table+1,x           ; bank = 1 + ((hi - 2) << 3 | mid >> 5)
        lsr
        lsr
        lsr
        lsr
        lsr
        sta tmp
        lda table+2,x
        sec
        sbc #2
        asl
        asl
        asl
        ora tmp
        clc
        adc #1
        sta bank
        sta mbBank
        lda table,x             ; src = $8000 + offset & $1FFF
        sta src
        lda table+1,x
        and #$1F
        ora #$80
        sta src+1
        lda table+3,x
        sta dst
        lda table+4,x
        sta dst+1
        lda table+5,x
        sta count
        lda table+6,x
        sta count+1
        ldy #0
@byte:  lda (src),y
        sta (dst),y
        inc dst
        bne @src
        inc dst+1
@src:   inc src
        bne @count
        inc src+1
        lda src+1
        cmp #$A0                ; end of the window: next bank
        bne @count
        lda #$80
        sta src+1
        inc bank
        lda bank
        sta mbBank
@count: lda count
        bne @dec
        dec count+1
@dec:   dec count
        lda count
        ora count+1
        bne @byte
        rts

; VIC-II bank 2, bitmap at $A000, colours at $8C00, display on.
ShowSplash:
        lda cia2DdrA
        ora #$03
        sta cia2DdrA
        lda cia2PortA
        and #$FC
        ora #$01
        sta cia2PortA
        lda #$08
        sta vicCtrl2
        lda #$38
        sta vicMemPtr
        lda #0
        sta vicSprEnable
        lda #BORDER_COLOUR
        sta vicBorder
        lda #$3B
        sta vicCtrl1
        rts

; Show status message A: copy its strip (in ROM bank 0) into the status
; line. The cartridge must still be on.
Status: tax
        lda #0
        sta mbBank
        lda msgLo,x
        sta src
        lda msgHi,x
        sta src+1
        ldy #0
@row1:  lda (src),y
        sta STATUS_ADDR,y
        iny
        cpy #STATUS_LINE
        bne @row1
        lda src                 ; the strip's second cell row
        clc
        adc #STATUS_LINE
        sta src
        bcc @row2y
        inc src+1
@row2y: ldy #0
@row2:  lda (src),y
        sta STATUS_ADDR + 320,y
        iny
        cpy #STATUS_LINE
        bne @row2
        rts

; Colour the status line light red: an error.
StatusError:
        ldx #STATUS_CELLS - 1
        lda #STATUS_ERROR_COLOURS
@col:   sta STATUS_COLRS,x
        sta STATUS_COLRS + 40,x
        dex
        bpl @col
        rts

msgLo:
        .repeat MSG_COUNT, i
        .byte <(Messages + i * STATUS_SIZE)
        .endrepeat
msgHi:
        .repeat MSG_COUNT, i
        .byte >(Messages + i * STATUS_SIZE)
        .endrepeat

gaps:   IMG_GAPS
        .assert IMG_GAP_COUNT > 0, error, "boot.s: no gaps in the image: leave the loop out"
gapFill:.byte $FF
bank:   .byte 0
tmp:    .byte 0
row:    .byte 0
count:  .word 0
table:  IMG_TABLE
