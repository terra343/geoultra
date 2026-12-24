; speed128.s - what damages RAM at 2 MHz on the real C128? (2026-12-24: with
; the 80-column desktop at 2 MHz, bits changed in RAM block 1 at $F4xx-$FFxx,
; most where block 0's drawing code ran through common RAM; at 1 MHz none.)
; A program of its own in a function ROM, as switch128.s; no interrupts, the
; VIC-II's picture off. Each case runs the same loop for some seconds, with
; its own mmuRam (common RAM off, 8 or 16 KB at the top), speed and place;
; then, at 1 MHz, $C000-$CFFF and $E000-$FEFF of both RAM blocks are compared
; with what was put there. The border's colour is the case's number.
;
; Results at RESULTS in RAM block 1 (read them only when done: a REST read
; is a DMA, and stops the CPU at 2 MHz): +0 "SP128", +5 cases done, +6 all
; ($AA); from +16 for each case 16 bytes: wrong bytes in block 1 and in block
; 0 (words), then up to 4 of them: address, bits that changed (block 1's
; first). In x128 all are 0. The first four cases talk to the Command
; Interface (a first reply; 1 MHz; 2 MHz; 1 MHz): theirs have wrong and
; missing replies in +12 and +14 (words), and only 2 addresses.

        .include "hw.inc"
        .export Program

RESULTS         = $1C00
RES_DONE        = RESULTS + 5
RES_END         = RESULTS + 6
RES_CASES       = RESULTS + 16
CASE_SIZE       = 16

BLOCK0          = %00111110     ; mmuConfig, with I/O
BLOCK1          = %01111110
COMMON_OFF      = %01000000     ; mmuRam
COMMON_8K       = %01001010
COMMON_16K      = %01001011
WORK_F          = $F700         ; the loop, in both blocks at both places
WORK_C          = $C900
SRC_1           = $4000
SRC_2           = $5000
TARGET          = $7000
ROUNDS          = 160           ; x 256 x the loop: about 3 s at 2 MHz
UCI_ROUNDS      = 12            ; x 256 commands
REU_ROUNDS      = 60            ; x 256 transfers there and back
VIC_BORDER      = $D020

ptr             = $02
want            = $04
case            = $05
res             = $06           ; word: this case's results
count           = $08           ; word
list            = $0A
cnt             = $0B
jump            = $0C           ; word
save            = $0E
Poke            = $80           ; A to (ptr),y in block 1, back to block 0

        .segment "PROGRAM"
Program:
        sei
        lda #BLOCK0
        sta mmuConfig
        lda #COMMON_OFF
        sta mmuRam
        lda #0
        sta vicCtrl1
        sta vicSpeed
        sta case
        ldx #pokeEnd - pokeCode - 1
@poke:  lda pokeCode,x
        sta Poke,x
        dex
        bpl @poke
        lda #>Program           ; the program to block 1 too
        sta ptr+1
        lda #0
        sta ptr
        tay
@copy:  lda (ptr),y
        jsr Poke
        iny
        bne @copy
        inc ptr+1
        lda ptr+1
        cmp #>(ProgramEnd + $FF)
        bne @copy
        lda #BLOCK1
        sta mmuConfig
        ldx #4
@magic: lda magic,x
        sta RESULTS,x
        dex
        bpl @magic
        lda #0
        sta RES_DONE
        sta RES_END
        lda #<RES_CASES
        sta res
        lda #>RES_CASES
        sta res+1

Next:   lda case
        sta VIC_BORDER
        lda #BLOCK0
        sta mmuConfig
        jsr Fill
        lda #BLOCK1
        sta mmuConfig
        jsr Fill
        lda case                ; its row: mmuRam, speed, the routine
        asl a
        asl a
        tax
        lda cases+2,x
        sta jump
        lda cases+3,x
        sta jump+1
        lda cases+1,x
        ldy cases,x
        sty mmuRam
        sta vicSpeed
        jsr @go
        lda #0
        sta vicSpeed
        lda #COMMON_OFF
        sta mmuRam
        ldy #CASE_SIZE - 1      ; the results
        lda #0
@clear: sta (res),y
        dey
        bpl @clear
        lda #4
        sta list
        jsr Compare             ; block 1
        ldy #0
        jsr PutCount
        lda #BLOCK0
        sta mmuConfig
        jsr Compare             ; block 0 (its list is kept in block 1 by
        lda #BLOCK1             ; Note)
        sta mmuConfig
        ldy #2
        jsr PutCount
        lda case
        cmp #(MEMCASES - cases) / 4
        bcs @memory
        ldy #12
        ldx #0
@uci:   lda uciWrong,x
        sta (res),y
        iny
        inx
        cpx #4
        bne @uci
@memory:
        clc
        lda res
        adc #CASE_SIZE
        sta res
        bcc :+
        inc res+1
:       inc RES_DONE
        inc case
        lda case
        cmp #CASES
        beq @done
        jmp Next
@done:  lda #$AA
        sta RES_END
        lda #1
        sta VIC_BORDER
@stop:  jmp @stop
@go:    jmp (jump)

PutCount:
        lda count
        sta (res),y
        iny
        lda count+1
        sta (res),y
        rts

; Fill, Compare: $C000-$CFFF and $E000-$FEFF of the block in mmuConfig.
Fill:   ldx #$C0
@page:  stx ptr+1
        ldy #0
        sty ptr
@byte:  jsr Want
        sta (ptr),y
        iny
        bne @byte
        jsr NextPage
        bne @page
        rts

Compare:
        lda #0
        sta count
        sta count+1
        ldx #$C0
@page:  stx ptr+1
        ldy #0
        sty ptr
@byte:  jsr Want
        eor (ptr),y
        beq @right
        jsr Note
@right: iny
        bne @byte
        jsr NextPage
        bne @page
        rts

NextPage:
        ldx ptr+1
        inx
        cpx #$D0
        bne :+
        ldx #$E0
:       cpx #$FF
        rts

; Want: the byte that belongs at (ptr),y: the loop or a pattern. Keeps Y.
Want:   lda ptr+1
        cmp #>WORK_F
        beq @loop
        cmp #>WORK_C
        beq @loop
@pattern:
        tya
        eor ptr+1
        eor #$5A
        rts
@loop:  cpy #WORK_LEN
        bcs @pattern
        lda Work,y
        rts

; Note: a wrong byte at (ptr),y, A = its bits: counted, one of the first
; four kept (in block 1 through the config, whose program is the same).
Note:   sta want
        inc count
        bne :+
        inc count+1
:       ldx list
        cpx #CASE_SIZE
        bcs @end
        sty save
        lda mmuConfig
        pha
        lda #BLOCK1
        sta mmuConfig
        txa
        tay
        lda save
        sta (res),y
        iny
        lda ptr+1
        sta (res),y
        iny
        lda want
        sta (res),y
        iny
        sty list
        pla
        sta mmuConfig
        ldy save
@end:   rts

; Work: the loop, position independent; reads and writes block 1 below.
Work:   lda #ROUNDS
        sta cnt
@round: ldx #0
@loop:
        .repeat 8
        lda SRC_1,x
        eor SRC_2,x
        sta TARGET,x
        lda case
        nop
        .endrepeat
        dex
        bne @loop
        dec cnt
        bne @round
        rts
WORK_LEN        = * - Work

; Reu: 256 bytes to the REU and back, its registers written at the case's
; speed, the start at 1 MHz (as irq.s ReuGo).
Reu:    lda #REU_ROUNDS
        sta cnt
        ldy #0
@loop:  ldx #REU_STASH
        jsr @one
        ldx #REU_FETCH
        jsr @one
        dey
        bne @loop
        dec cnt
        bne @loop
        rts
@one:   lda #<TARGET
        sta reuC64
        lda #>TARGET
        sta reuC64+1
        lda #0
        sta reuAddr
        sta reuAddr+1
        sta reuLen
        sta reuCtrl
        lda #$FE
        sta reuAddr+2
        lda #1
        sta reuLen+1
        lda vicSpeed
        lsr a
        lda #0
        sta vicSpeed
        stx reuCmd
        bcc :+
        inc vicSpeed
:       rts

;
; Uci: the DOS target's IDENTIFY, UCI_ROUNDS x 256 times, its reply's data
; against the first reply (at 1 MHz): wrong replies, and exchanges that did
; not end, are counted in uciWrong, uciStuck (words).
Uci:    lda #UCI_ROUNDS
        sta cnt
        ldy #0
        sty uciWrong
        sty uciWrong+1
        sty uciStuck
        sty uciStuck+1
@loop:  tya
        pha
        jsr Identify
        bcs @stuck
        beq @next
        inc uciWrong
        bne @next
        inc uciWrong+1
        bne @next
@stuck: inc uciStuck
        lda uciStuck            ; (no interface, or it hangs: enough)
        cmp #8
        bne @next
        pla
        rts
@next:  pla
        tay
        dey
        bne @loop
        dec cnt
        bne @loop
        rts

; UciFirst: the reply all others are compared with.
UciFirst:
        lda #0
        sta uciKeep
        jsr Identify
        lda #$80
        sta uciKeep
        rts

; Identify: C set when the interface did not answer; Z clear: another reply.
Identify:
        jsr WaitIdle
        bcs @end
        lda #1                  ; target DOS 1, IDENTIFY
        sta $DF1D
        sta $DF1D
        sta $DF1C               ; push
        ldx #0
        ldy #0
@taken: lda $DF1C
        and #$31
        beq @more               ; (not taken yet: idle)
        and #$21
        cmp #$20
        beq @reply
@more:  dex
        bne @taken
        dey
        bne @taken
        sec
        rts
@reply: ldx #0
        stx want
@byte:  bit $DF1C
        bpl @status
        lda $DF1E
        bit uciKeep
        bmi @compare
        sta uciReply,x
        inx
        bne @byte
@compare:
        eor uciReply,x
        ora want
        sta want
        inx
        bne @byte
@status:
        bit uciKeep
        bmi @length
        stx uciLength
@length:
        cpx uciLength
        beq @text
        lda #$FF
        sta want
@text:  bit $DF1C               ; the status read and dropped
        bvc @accept
        lda $DF1F
        jmp @text
@accept:
        lda #2
        sta $DF1C
        jsr WaitIdle
        bcs @end
        lda want
        clc
@end:   rts

WaitIdle:
        ldx #0
        ldy #0
@wait:  lda $DF1C
        and #$36
        clc
        beq @ok
        lda #2                  ; an old reply released
        sta $DF1C
        dex
        bne @wait
        dey
        bne @wait
        sec
@ok:    rts

uciKeep:        .byte 0
uciLength:      .byte 0
uciWrong:       .word 0
uciStuck:       .word 0
uciReply:       .res 64

cases:  .byte COMMON_OFF, 0
        .addr UciFirst
        .byte COMMON_OFF, 0
        .addr Uci
        .byte COMMON_OFF, 1
        .addr Uci
        .byte COMMON_OFF, 0
        .addr Uci
MEMCASES:
        .byte COMMON_OFF, 0
        .addr WORK_F
        .byte COMMON_OFF, 1
        .addr WORK_F
        .byte COMMON_8K, 0
        .addr WORK_F
        .byte COMMON_8K, 1
        .addr WORK_F
        .byte COMMON_16K, 1
        .addr WORK_C
        .byte COMMON_16K, 1
        .addr WORK_F
        .byte COMMON_OFF, 1
        .addr WORK_C
        .byte COMMON_OFF, 1
        .addr Reu
.ifdef UCI_ONLY
CASES           = (MEMCASES - cases) / 4
.else
CASES           = (* - cases) / 4
.endif
magic:  .byte "SP128"
pokeCode:
        ldx #BLOCK1
        stx mmuConfig
        sta (ptr),y
        ldx #BLOCK0
        stx mmuConfig
        rts
pokeEnd:
ProgramEnd:

        .segment "STRINGS"
        .segment "HIGHPAGE"
