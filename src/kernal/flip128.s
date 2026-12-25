; geoPaint 128's drive switch (module 181, C128 only; the user's hand test
; of 2026-12-25: no drive letters in its Open box). It goes between A and B
; with one eor, a form module 163 (y2k.s) does not know:
;
;       lda var / eor #1 / sta var / jsr SetDevice / jmp OpenDisk
;
; jsr GuNext in place of the eor takes one byte more than there is, so the
; helper goes where the program picks the disk name of A or B (NamePat, 12
; bytes, of which jsr GuName leaves 9), in the same part of the program:
;
;       name:   jsr GuName / jmp name + 12
;       helper: ldx var / jmp GuNext            (name + 6)
;       switch: jsr helper / stx var / txa / nop / jsr SetDevice / ...
;
; drvTog = the switch; module 163, which runs after this one, then finds the
; program's Drive answer by it. Nothing is changed unless both are there. Empty for the C64. Own code.

.if MACHINE = 128

        .include "geos.inc"

        .import OvlCall, y2kOn, y2kFrom, drvTog, GuNext, GuName

SetDevJmp       = $C2B0         ; the jump table, as programs call it
OpenDskJmp      = $C2A1

        .segment "OVL181"
        .scope Mod181

        jmp OvFlip              ; entry 0

; OvFlip (LoadScan, y2k.s): y2kFrom..r7, what was just loaded, searched and
; changed; on into module 163. Destroys A, X, Y, r4, r5.
OvFlip: bit y2kOn               ; (bit 6: listed for its drives)
        bvc @chain
        lda #0
        sta flip + 1
        sta name + 1
        lda y2kFrom
        sta r4L
        lda y2kFrom+1
        sta r4H
@loop:  lda r4L                 ; r4 < r7?
        cmp r7L
        lda r4H
        sbc r7H
        bcs @end
        ldx #0
        ldy #FLIP_LEN
        jsr Match
        bne :+
        lda r4L
        sta flip
        lda r4H
        sta flip + 1
:       ldx #NamePat - FlipPat
        ldy #NAME_LEN
        jsr Match
        bne :+
        lda r4L
        sta name
        lda r4H
        sta name + 1
:       inc r4L
        bne @loop
        inc r4H
        bne @loop
@end:   lda flip + 1
        beq @chain
        lda name + 1
        beq @chain
        jsr Change
@chain: jsr OvlCall             ; (a tail call: module 163 takes this
        .byte 163, 0            ; one's place)

; Match: Z set when the Y bytes at r4 are the pattern at FlipPat + X (0:
; any byte). Destroys A, X, Y.
Match:  sty len
        ldy #0
@byte:  lda FlipPat,x
        beq @any
        cmp (r4),y
        bne @no
@any:   inx
        iny
        cpy len
        bne @byte
@no:    rts

; Change: both places written. Destroys A, X, Y, r4, r5.
Change: lda flip
        sta r4L
        sta drvTog
        lda flip + 1
        sta r4H
        sta drvTog+1
        lda name
        sta r5L
        lda name + 1
        sta r5H
        ldy #1                  ; the program's drive variable
        lda (r4),y
        sta HelpVar
        sta FlipVar
        iny
        lda (r4),y
        sta HelpVar + 1
        sta FlipVar + 1
        clc                     ; past the helper; the helper itself
        lda name
        adc #NAME_LEN
        sta NamePast
        lda name + 1
        adc #0
        sta NamePast + 1
        clc
        lda name
        adc #NewHelp - NewName
        sta FlipHelp
        lda name + 1
        adc #0
        sta FlipHelp + 1
        ldy #NAME_LEN - 1
:       lda NewName,y
        sta (r5),y
        dey
        bpl :-
        ldy #NEW_LEN - 1
:       lda NewFlip,y
        sta (r4),y
        dey
        bpl :-
        rts

FlipPat:        .byte $AD, 0, 0, $49, $01, $8D, 0, 0
                .byte $20, <SetDevJmp, >SetDevJmp, $4C, <OpenDskJmp, >OpenDskJmp
FLIP_LEN        = * - FlipPat
NamePat:        .byte $C9, $08, $F0, $08, $A9, >DrBCurDkNm, $85, r0H
                .byte $A9, <DrBCurDkNm, $85, r0L
NAME_LEN        = * - NamePat

NewName:        .byte $20, <GuName, >GuName, $4C
NamePast:       .word 0
NewHelp:        .byte $AE
HelpVar:        .word 0
                .byte $4C, <GuNext, >GuNext
        .assert * - NewName = NAME_LEN, error, "flip128.s: the helper's room"
NewFlip:        .byte $20
FlipHelp:       .word 0
                .byte $8E
FlipVar:        .word 0
                .byte $8A, $EA
NEW_LEN         = * - NewFlip
        .assert NEW_LEN = FLIP_LEN - 6, error, "flip128.s: up to jsr SetDevice"

len:            .byte 0
flip:           .word 0
name:           .word 0

        .endscope
.endif
