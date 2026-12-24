; The system font of the screen in use (C128): overlay module 135. GEOS 128
; has another font in 80 columns, where a pixel is half as wide; so has
; GeoUltra128 (tools/fonts/system9w.py), one for each language and
; character set (tools/dev/mkfonts128.py), in the REU. Empty for the C64,
; where module 135 is graphics.s's.

        .include "geos.inc"

.if MACHINE = 128
        .include "hw.inc"
        .include "reumap.inc"
        .include "fonts128.inc"         ; (generated)
        .export ScreenFont
        .import OvlCall, SystemFont, FONT_ROOM, UseSystemFont, guLang, nationality

        .assert FONT128_ROOM <= FONT_ROOM, lderror, "font128.s: the room at SystemFont"
        .assert FONT128_SLOT = $0400, error, "font128.s: the slots"

        .segment "CODE"

; ScreenFont: the font for graphMode, guLang and nationality over SystemFont,
; and in use. Destroys A, X, Y, r0.
ScreenFont:
        jsr OvlCall
        .byte 135, 0

        .segment "OVL135"

        jmp OvScreenFont

OvScreenFont:
        lda guLang              ; the slot: + 2 for German (a language of a
        cmp #REU_TEXTS + 1      ; pack: the English one)
        bne :+
        lda #2
        .byte $2C               ; bit abs: skips the next lda
:       lda #0
        ldx nationality
        beq :+
        ora #1
:       bit graphMode
        bpl :+
        ora #4
:       asl a                   ; 1 KB each
        asl a
        tax
        php                     ; under the I/O area: the DMA started by the
        sei                     ; write to $FF00 with all RAM visible (as
        lda CPU_PORT            ; locale.s FontDe)
        pha
        lda #RAM_IO
        sta CPU_PORT
        lda #<SystemFont
        sta reuC64
        lda #>SystemFont
        sta reuC64+1
        lda #0
        sta reuAddr
        sta reuCtrl
        stx reuAddr+1
        lda #REU_SYSFONTS
        sta reuAddr+2
        lda #<FONT128_ROOM
        sta reuLen
        lda #>FONT128_ROOM
        sta reuLen+1
        lda #REU_FETCH_FF00
        sta reuCmd
        lda #RAM_ALL
        sta CPU_PORT
        lda REU_TRIGGER
        sta REU_TRIGGER
        pla
        sta CPU_PORT
        plp
        jmp UseSystemFont
.endif
