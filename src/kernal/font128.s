; The system font of the screen in use (C128): overlay module 135. GEOS 128
; has another font in 80 columns, where a pixel is half as wide; so has
; GeoUltra128 (tools/fonts/system9w.py), one for each language and
; character set (tools/dev/mkfonts128.py), in the REU; a language pack
; brings its own (packs.inc). Empty for the C64,
; where module 135 is graphics.s's.

        .include "geos.inc"

.if MACHINE = 128
        .include "hw.inc"
        .include "reumap.inc"
        .include "fonts128.inc"         ; (generated)
        .export ScreenFont
        .include "packs.inc"
        .import SysRAMOp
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
        lda guLang
        cmp #REU_TEXTS_DE
        bne @english
        lda #<PACK_INDEX        ; a pack over the German table, or not
        ldx #>PACK_INDEX
        jsr Word
        lda word
        ora word+1
        beq @german
        lda word
        clc
        adc #PACK_FONTS
        tay
        lda word+1
        adc #0
        tax
        tya
        jsr Word
        lda word
        ora word+1
        beq @english
        lda nationality         ; its fonts: + 1 for programs' German set, + 2
        beq :+                  ; for 80 columns, PACK_FONT each
        lda #1
:       bit graphMode
        bpl :+
        ora #2
:       tax
        lda word+1
@slot:  dex
        bmi :+
        clc
        adc #>PACK_FONT
        bne @slot               ; (always)
:       tax
        ldy word
        lda #REU_TEXTS_DE
        bne @fetch
@german:
        lda #2                  ; the cartridge's: + 2 for German
        .byte $2C               ; bit abs: skips the next lda
@english:
        lda #0
        ldx nationality
        beq :+
        ora #1
:       bit graphMode
        bpl :+
        ora #4
:       asl a                   ; 1 KB each
        asl a
        tax
        ldy #0
        lda #REU_SYSFONTS
@fetch: sta word                ; A bank, X/Y the font's place in it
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
        sty reuAddr
        stx reuAddr+1
        lda word
        sta reuAddr+2
        lda #0
        sta reuCtrl
        lda #<FONT128_ROOM
        sta reuLen
        lda #>FONT128_ROOM
        sta reuLen+1
        lda #REU_FETCH_FF00
        REU_RUN_FF00
        pla
        sta CPU_PORT
        plp
        jmp UseSystemFont

; Word: `word` = the two bytes at A/X in the German table's bank. r0-r3L
; kept; destroys A, X, Y.
Word:   sta word
        stx word+1
        ldx #6
@save:  lda r0L,x
        pha
        dex
        bpl @save
        lda word
        sta r1L
        lda word+1
        sta r1H
        lda #<word
        sta r0L
        lda #>word
        sta r0H
        lda #2
        sta r2L
        lda #0
        sta r2H
        lda #REU_TEXTS_DE
        sta r3L
        ldy #REU_FETCH
        jsr SysRAMOp
        ldx #0
@back:  pla
        sta r0L,x
        inx
        cpx #7
        bne @back
        rts
word:   .word 0
        .assert <PACK_FONT = 0, error, "font128.s: a pack's fonts in whole pages"
.endif
