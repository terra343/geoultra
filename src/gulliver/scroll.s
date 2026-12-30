; GUlliver: the page's picture moved up or down on the screen, so that only the
; rows that come in have to be drawn (show.s ShowScroll). In 40 columns the 6510
; copies the bitmap's bytes; in 80 the VDC copies in its own memory, a line at a
; time. Own code; the VDC's part after gush's (src/gush/console80.inc).

        .include "geos.inc"
        .include "web.inc"

        .import wide, textBuf
        .export ScrollDots, PutDots

TempHideMouse   = $C2D7         ; GEOS 128's jump table: until MainLoop
MMU_CONFIG      = $FF00
MMU_NO_IO       = $01
VDC_ADDR        = $D600
VDC_DATA        = $D601
VDCR_ADDR_HI    = 18            ; and 19: where to
VDCR_CONTROL    = 24
VDC_COPY        = $80           ; there: the count copies, else it fills
VDCR_COUNT      = 30            ; starts it
VDCR_DATA       = 31            ; a byte there, and one on
VDCR_FROM_HI    = 32            ; and 33: where from
BITMAP          = $A000         ; 40 columns: 320 bytes a row of cells
CELLS           = 39            ; the page's width in cells: a full line's last space, underlined,
                                ; stands in the last one (with the bar's edge, the same on each line)
CELLS80         = 78
DOTS            = ROWS * 10     ; the rows alone: a picture's dots go to a row's edge

        .segment "ZEROPAGE" : zeropage

from:   .res 2
to:     .res 2

        .segment "BSS"

fromY:          .res 1
toY:            .res 1
step:           .res 1          ; 1 or $FF
count:          .res 1          ; lines still to copy
flags:          .res 1
config:         .res 1
control:        .res 1

        .segment "CODE"

; ScrollDots: the page A dots (1 to DOTS - 1) up, or with C set down. What comes
; in is not cleared. Destroys A, X, Y.
ScrollDots:
        sta count               ; (for now: the dots)
        bcs @down
        adc #TOP_Y              ; from the top, so that no line is lost
        sta fromY
        lda #TOP_Y
        ldx #1
        bne @go
@down:  lda #TOP_Y + DOTS - 1   ; from the bottom
        sbc count
        sta fromY
        lda #TOP_Y + DOTS - 1
        ldx #$FF
@go:    sta toY
        stx step
        lda #DOTS
        sec
        sbc count
        sta count
        bit wide
        bpl @line
        jsr TempHideMouse       ; (the pointer is drawn into the same bitmap)
@line:  bit wide
        bmi @80
        lda fromY
        jsr Address40
        sta from
        stx from + 1
        lda toY
        jsr Address40
        sta to
        stx to + 1
        ldx #CELLS
        ldy #0
        clc
@byte:  lda (from),y
        sta (to),y
        tya
        adc #8
        tay
        bcc @same
        inc from + 1
        inc to + 1
        clc
@same:  dex
        bne @byte
        beq @next
@80:    lda fromY
        jsr Address80
        sta from
        stx from + 1
        lda toY
        jsr Address80
        sta to
        stx to + 1
        jsr VdcLine
@next:  lda fromY
        clc
        adc step
        sta fromY
        lda toY
        clc
        adc step
        sta toY
        dec count
        bne @line
        rts

; PutDots: X bytes (75 at most) of textBuf into dot line A, from the second cell on.
; Destroys A, X, Y.
PutDots:
        stx count
        bit wide
        bmi @80
        jsr Address40
        clc
        adc #8
        sta to
        bcc :+
        inx
:       stx to + 1
        ldx #0
        ldy #0
@byte:  lda textBuf,x
        sta (to),y
        tya
        clc
        adc #8
        tay
        bcc :+
        inc to + 1
:       inx
        cpx count
        bcc @byte
        rts
@80:    pha
        jsr TempHideMouse
        pla
        jsr Address80
        clc
        adc #1
        sta to
        bcc :+
        inx
:       stx to + 1
        jsr VdcOn
        ldx #VDCR_ADDR_HI
        lda to + 1
        jsr Put
        inx
        lda to
        jsr Put
        ldx #VDCR_DATA
        jsr At
        ldy #0
@vdc:   lda textBuf,y
:       bit VDC_ADDR
        bpl :-
        sta VDC_DATA
        iny
        cpy count
        bcc @vdc
        jmp VdcOff

; Address40: A = a dot line: A/X = its first byte. (A cell row is 5 * 64 bytes.)
Address40:
        pha
        and #$F8                ; row * 8
        sta to
        lsr
        lsr
        lsr
        clc
        adc #>BITMAP            ; row * 256 and
        tax
        lda #0
        sta to + 1
        asl to                  ; row * 64
        rol to + 1
        asl to
        rol to + 1
        asl to
        rol to + 1
        txa
        clc
        adc to + 1
        tax
        pla
        and #7
        ora to                  ; (a multiple of 64)
        rts

; Address80: A = a dot line: A/X = its first byte in the VDC's memory: 80 * A.
Address80:
        sta to
        ldx #0
        stx to + 1
        asl
        rol to + 1
        asl
        rol to + 1
        clc
        adc to                  ; 5 * A
        bcc :+
        inc to + 1
:       ldx #4                  ; * 16
@asl:   asl
        rol to + 1
        dex
        bne @asl
        ldx to + 1
        rts

; VdcLine: CELLS80 bytes from `from` to `to`, by the VDC. It has one register
; pointer, which the interrupt uses too: off meanwhile, a line at a time.
VdcLine:
        jsr VdcOn
        ldx #VDCR_CONTROL
        jsr At
        lda VDC_DATA
        sta control
        ora #VDC_COPY
        sta VDC_DATA
        ldx #VDCR_ADDR_HI
        lda to + 1
        jsr Put
        inx
        lda to
        jsr Put
        ldx #VDCR_FROM_HI
        lda from + 1
        jsr Put
        inx
        lda from
        jsr Put
        ldx #VDCR_COUNT
        lda #CELLS80
        jsr Put
        ldx #VDCR_CONTROL       ; (waits until it is done)
        lda control
        jsr Put
VdcOff: lda config
        sta MMU_CONFIG
        lda flags
        pha
        plp
        rts
VdcOn:  php
        pla
        sei
        sta flags
        lda MMU_CONFIG
        sta config
        and #<~MMU_NO_IO
        sta MMU_CONFIG
        rts
Put:    jsr At
        sta VDC_DATA
        rts
At:     stx VDC_ADDR
:       bit VDC_ADDR
        bpl :-
        rts
