; The C128's other screen: while GeoUltra128 runs in 40 columns, the
; 80-column screen says so (it was black, which looks like a computer that
; hangs: the user's C128, 2026-12-25; a session comes back in the columns it
; was left in, whatever the 40/80 key says). The other way round nothing can
; be shown: at 2 MHz the VIC-II has no picture. Module 182, called when the
; desktop starts (sysdrive.s OvRefused) and when a task or a session comes
; back (task128.s Arrive). Own design and code; empty for the C64.
; Here too, for want of room under the I/O area: the file box's arrows.

        .include "geos.inc"

.if MACHINE = 128
        .include "vdc.inc"      ; (hw.inc too)
        .include "texts.inc"
        .import scrRight, Rectangle, SetPattern, PutString, ScreenFont, SetColorMode

        .segment "OVL182"
        .scope Mod182

        jmp SideNote            ; entry 0
        jmp Arrows              ; entry 3 (filebox.s, module 152)

; Arrows: arrowPic in the modules' scratch, for BitmapUp. Destroys A, X.
SCRATCH         = $9F70
Arrows: ldx #ARROW_BYTES
:       lda arrowPic-1,x
        sta SCRATCH-1,x
        dex
        bne :-
        rts
        .include "arrows.inc"
ARROW_BYTES     = * - arrowPic

STATE           = $22           ; the drawing state of the program: pattern,
STATE_END       = $38           ; font, mode, window ($22-$38, as task.s Popup)
TEXT_X          = 80
LINE_H          = 14
FIRST_Y         = 84

; SideNote: in 40 columns the text on the 80-column screen; in 80 nothing.
; The kernal draws it as if the screen had 80 columns, interrupts off.
; Destroys A, X, Y, r0-r15. A nested call takes this module's variables.
SideNote:
        bit graphMode
        bpl :+
        rts
:       php
        sei
        lda CPU_PORT
        pha
        lda #RAM_ALL
        sta CPU_PORT
        ldx #STATE
@keep:  lda $00,x
        pha
        inx
        cpx #STATE_END + 1
        bne @keep
        lda dispBufferOn
        pha
        lda vdcClrMode
        pha
        lda #ST_WR_FORE
        sta dispBufferOn
        lda #$80
        sta graphMode
        ldx #<(VDC_WIDTH - 1)
        ldy #>(VDC_WIDTH - 1)
        jsr Right
        lda #0
        jsr SetColorMode        ; monochrome
        lda #0
        sta windowTop
        sta r2L
        sta r3L
        sta r3H
        sta leftMargin
        sta leftMargin+1
        sta currentMode
        jsr SetPattern
        lda #199
        sta windowBottom
        sta r2H
        lda #<(VDC_WIDTH - 1)
        sta r4L
        lda #>(VDC_WIDTH - 1)
        sta r4H
        jsr Rectangle
        jsr ScreenFont          ; (the wider letters)
        lda #0
@line:  sta line
        asl a
        tax
        lda texts,x
        sta r0L
        lda texts + 1,x
        sta r0H
        lda #TEXT_X
        sta r11L
        lda #0
        sta r11H
        ldx line
        lda ys,x
        sta r1H
        txa
        pha                     ; (PutString: a nested call may take this
        jsr PutString           ; module's bytes)
        pla
        clc
        adc #1
        cmp #LINES
        bcc @line
        lda #0                  ; 40 columns again
        sta graphMode
        ldx #<319
        ldy #>319
        jsr Right
        lda #RAM_IO
        sta CPU_PORT
        ldx #VDCR_COLORS        ; its picture on (LoShow had it off)
        stx vdcAddr
        VdcWait
        lda scr80colors
        sta vdcData
        lda #RAM_ALL
        sta CPU_PORT
        jsr ScreenFont
        pla
        sta vdcClrMode
        pla
        sta dispBufferOn
        ldx #STATE_END
@back:  pla
        sta $00,x
        dex
        cpx #STATE - 1
        bne @back
        pla
        sta CPU_PORT
        plp
        rts

; Right: the screen's last pixel, X low, Y high.
Right:  stx scrRight
        stx rightMargin
        sty scrRight+1
        sty rightMargin+1
        rts

texts:          .word TX_BASE + T_SIDE_1, TX_BASE + T_SIDE_2, TX_BASE + T_SIDE_3
LINES           = (* - texts) / 2
ys:             .byte FIRST_Y, FIRST_Y + LINE_H, FIRST_Y + 2 * LINE_H
line:           .byte 0
        .endscope
.endif
