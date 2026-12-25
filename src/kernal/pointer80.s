; The user's pointer in the C128's 80 columns (module 180, called by module
; 86, pointer.s): one of GeoUltra's designs, or a pointer file's part
;
;   [pointer80]
;   hotspot=0,0         (x 0-15, y 0-7)
;   ##oo....            8 rows of 16: # black, o white, . what is behind it
;
; GEOS 128's software pointer is 16 x 8 dots; it takes programs' pictures by
; SetMsePic, and has one of its own (r0 = 0, ARROW). That one is the user's
; here: SetMsePic with r0 = 1 (src/vdc/sprites.s; not GEOS's) sets it. A
; file without that part, or with a wrong hot spot in it: the classic
; arrow. Empty for the C64. Own code.

.if MACHINE = 128

        .include "geos.inc"

        .import FarToB0, B0_SetMsePic

ROWS            = 8
SIZE            = 34            ; mask, picture, hot spot (mkpointers.py)

        .segment "OVL180"
        .scope Mod180

        jmp OvDesign            ; entry 0: A = the design (0-3)

; entry 3: r0 = 1024 bytes after a pointer file's text (pointer.s: its
; picture there, by ptrfile.s, which checked the text). Its variables are as
; assembled at each call: module 86 calls it, so it is always loaded anew.
; Destroys A, X, Y, r0, r1, r3.
OvFile: lda r0H
        sec
        sbc #>1024
        sta r0H
@line:  ldy #0
        lda (r0),y
        beq @end
        cmp #'['
        bne @in
        ldx #KSect - Keys
        jsr Match
        ror sect                ; (C clear: this one)
        jmp @skip
@in:    bit sect
        bmi @skip
        ldx #KHot - Keys
        jsr Match
        bcs @row
        jsr Number
        cmp #16
        bcs @bad
        sta pic + SIZE - 2
        lda (r0),y
        cmp #','
        bne @bad
        iny
        jsr Number
        cmp #ROWS
        bcs @bad
        sta pic + SIZE - 1
        jmp @skip
@row:   jsr Row
@skip:  ldy #0                  ; past the line's LF
@s:     lda (r0),y
        beq @end
        inc r0L
        bne :+
        inc r0H
:       cmp #10
        bne @s
        jmp @line
@end:   lda some
        beq @bad
        lda #<pic
        ldy #>pic
        bne Set                 ; (always)
@bad:   lda #0

OvDesign:
        tax
        lda #<Pointers80
        ldy #>Pointers80
@add:   dex
        bmi Set
        clc
        adc #SIZE
        bcc @add
        iny
        bne @add
; Set: the 34 bytes at A/Y are the user's pointer.
Set:    sta r1L
        sty r1H
        lda #1
        sta r0L
        lda #0
        sta r0H
        jsr FarToB0             ; (not SetMsePic: its stub is under I/O, which
        .addr B0_SetMsePic - 1  ; is on at the cold start)

; Row: the line at r0, when it is one of the picture's, as the next row.
Row:    ldx row
        cpx #2 * ROWS
        bcs @end
        ldy #0
        lda (r0),y
        jsr Dot
        bcs @end                ; (another line)
@byte:  lda #8
        sta bits
@bit:   lda (r0),y
        jsr Dot
        bcs @blank
        iny
@roll:  lsr a                   ; bit 0: black
        rol pic + 2 * ROWS,x
        lsr a                   ; bit 1: see-through
        rol pic,x
        dec bits
        bne @bit
        lda pic,x               ; (a dot in it: not all see-through)
        eor #$FF
        ora some
        sta some
        inx
        txa
        lsr a
        bcs @byte
        stx row
@end:   rts
@blank: lda #2                  ; the row's end: what is left is behind it
        bne @roll               ; (always)

; Dot: A = a row's character: C clear, A = 1 black, 0 white, 2 what is
; behind it; C set: another character.
Dot:    ora #$20                ; (# and . have that bit)
        cmp #'.'
        beq @2
        cmp #'#'
        beq @1
        cmp #'o'
        beq @0
        sec
        rts
@2:     lda #2
        .byte $2C               ; (bit: skips the lda)
@1:     lda #1
        .byte $2C
@0:     lda #0
        clc
        rts

; Number: A = the decimal number at r0 + Y (0-99; none: 255), Y after it.
Number: ldx #$FF
        stx r3L
@d:     lda (r0),y
        sec
        sbc #'0'
        cmp #10
        bcs @end
        ldx r3L                 ; (the first digit, or one more)
        bpl :+
        ldx #0
:       stx r3L
        sta r3H
        txa
        asl a
        asl a
        adc r3L
        asl a
        adc r3H
        and #$7F
        sta r3L
        iny
        bne @d
@end:   lda r3L
        rts

; Match: C clear when the line at r0 starts with Keys + X (any case), Y
; after it.
Match:  ldy #0
@c:     lda Keys,x
        beq @yes
        lda (r0),y
        ora #$20
        cmp Keys,x
        bne @no
        inx
        iny
        bne @c
@yes:   clc
        rts
@no:    sec
        rts

Keys:                           ; (with bit 5 set, as Match compares)
KSect:          .byte "{pointer80}", 0
KHot:           .byte "hotspot=", 0
sect:           .byte $80       ; bit 7 clear: in [pointer80]
row:            .byte 0         ; the next row's first byte
bits:           .byte 0
some:           .byte 0         ; the picture has a dot

        .include "pointers80.inc"
pic:            .res 2 * ::ROWS, $FF    ; the file's: all see-through at first
                .res 2 * ::ROWS + 2, 0

        .assert * - $9D80 <= $01F0, error, "module 180"
        .endscope
.endif
