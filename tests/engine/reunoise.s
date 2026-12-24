; REU filled with noise, as after a power-on (homeu64.py, #109): all 256
; banks from a xorshift stream; $AB at $0428 when done. Own code.
.segment "LOADADDR"
 .word $0801
.segment "CODE"
 .byte $0b,$08,$0a,0,$9e,"2061",0,0,0
 sei
 lda #0
 sta bank
next: lda #<$2000
 sta 2
 lda #>$2000
 sta 3
 ldy #0
gen: lda seed
 asl
 rol seed+1
 bcc :+
 eor #$2d
:  sta seed
 eor seed+1
 adc $d012
 sta (2),y
 iny
 bne gen
 inc 3
 lda 3
 cmp #$40
 bne gen
 ldx #0
lp: lda #0
 sta $df02
 sta $df04
 sta $df07
 sta $df0a
 lda #$20
 sta $df03
 txa
 asl
 asl
 asl
 asl
 asl
 sta $df05
 lda bank
 sta $df06
 lda #$20
 sta $df08
 lda #$90
 sta $df01
 inx
 cpx #8
 bne lp
 inc bank
 lda bank
 sta $0400
 bne next
 lda #$ab
 sta $0428
 inc $d020
 jmp *
bank: .byte 0
seed: .word $1d3b
