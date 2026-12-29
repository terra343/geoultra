; GeoUltra128's start and its two screens (#167; Werner on forum64.de): the
; start picture is always on the 80-column screen, so that a display key left
; on 40 columns (for the Ultimate's menu) shows nothing twice. Until the
; desktop comes the 40-column one shows its own start picture with a line that
; says so: the start runs at 1 MHz for that, as at 2 MHz the VIC-II has no
; picture; most of it waits for the Ultimate and the REU anyway. Then the
; desktop, on the screen of [system] columns= or the display key's.
; Entries of module 178 (task128.s has its first two). Own design and code;
; empty for the C64.

        .include "geos.inc"

.if MACHINE = 128
        .include "vdc.inc"      ; (hw.inc too)
        .include "startpic.inc"
        .import StartState, scrRight
        .import Rectangle, SetPattern, PutString, ScreenFont
        .export StartMode, StartNote

        .segment "OVL178"

VIC_ON          = $10           ; vicCtrl1: the picture on
KEY_COLUMN      = $FD           ; the key 4: cia1PortA's column 1,
KEY_ROW         = $08           ; cia1PortB's bit 3

; StartMode (startpic.s StartEnd): graphMode for the desktop. The key 4 held:
; 40 columns, for who sees no 80-column picture; after a restart from within
; GeoUltra (PIC_KEEP) the one in use; else that of columns=, without it the
; display key's. A session that comes back does not get here. Destroys A, X.
StartMode:
        php
        sei                     ; (the interrupt reads the keyboard too)
        lda CPU_PORT
        pha
        lda #RAM_IO
        sta CPU_PORT
        lda #KEY_COLUMN
        sta $DC00
        lda $DC01
        ldx #$FF
        stx $DC00
        and #KEY_ROW
        beq @set                ; (held: 0)
        lda StartState
        and #PIC_KEEP
        bne @end
        lda StartState
        and #PIC_WISH
        beq @key
        lda StartState
        and #PIC_WISH80
        beq @set
        lda #$80
        bne @set                ; (always)
@key:   lda mmuMode             ; bit 7 = 0: the key is down, 80 columns
        and #MODE_40_BIT
        eor #MODE_40_BIT
@set:   sta graphMode
@end:   pla
        sta CPU_PORT
        plp
        rts

; StartNote (startpic.s StartBegin): in 80 columns the line in the 40-column
; picture's status line, that picture on, 1 MHz (until StartClear's LoShow). In
; English: SETTINGS.INI is not read yet. dispBufferOn is ST_WR_FORE (StartBegin). Destroys A, X, Y, r0-r12.
StartNote:
        bit graphMode
        bmi :+
        rts
:       lda CPU_PORT
        pha
        lda #RAM_ALL
        sta CPU_PORT
        lda #0                  ; the kernal draws as in 40 columns
        sta graphMode
        ldx #<319
        ldy #>319
        jsr Right
        jsr ScreenFont
        lda #0
        sta windowTop
        sta leftMargin
        sta leftMargin+1
        sta currentMode
        jsr SetPattern          ; (0: the paper)
        lda #SC_PIX_HEIGHT - 1
        sta windowBottom
        sta r2H
        lda #START_Y
        sta r2L
        lda #START_X
        sta r3L
        lda #0
        sta r3H
        lda #<319
        sta r4L
        lda #>319
        sta r4H
        jsr Rectangle
        lda #START_X
        sta r11L
        lda #0
        sta r11H
        lda #START_BASE
        sta r1H
        lda #<noteText
        sta r0L
        lda #>noteText
        sta r0H
        jsr PutString
        lda #$80
        sta graphMode
        ldx #<(VDC_WIDTH - 1)
        ldy #>(VDC_WIDTH - 1)
        jsr Right
        lda #RAM_IO
        sta CPU_PORT
        lda #0
        sta vicSpeed
        lda vicCtrl1
        and #$7F
        ora #VIC_ON
        sta vicCtrl1
        pla
        sta CPU_PORT
        rts

; Right: the screen's last pixel, X low, Y high.
Right:  stx scrRight
        stx rightMargin
        sty scrRight+1
        sty rightMargin+1
        rts

noteText:       .byte "Starting on 80 columns; hold 4 for 40", 0
.endif
