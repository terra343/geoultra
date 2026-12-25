; Texts by number (docs/design/LOCALISATION.md): GeoUltra's own texts are
; tables in the REU, one bank a language, made from lang/ by
; tools/dev/mktexts.py (the layout is there); the same for a language in
; the cartridge and for a pack from the stick. Resident, under the I/O
; area: called with $01 = $30, as MainLoop runs programs, through the
; info block's guText ($C0EB):
;
;       lda #T_NAME             ; (numbers below 256: ldx #0)
;       ldx #>T_NAME
;       jsr ...  jmp (guText)
; Own code.

        .include "geos.inc"
        .include "hw.inc"
        .include "reumap.inc"

        .include "texts.inc"

        .import SysRAMOp, guLang, OvlCall, StringWidth
        .import SystemFont, FONT_ROOM, UseSystemFont, nationality
        .import SysIconOK, SysIconEnd
.if MACHINE = 64
        .export GetText
.else                           ; (GetText in RAM block 0: gate128.s)
        .export B0_GetText
        .import GetText         ; (its stub, for block 1's code below)
        .import B0SysRAMOp
.endif
        .export Numbered, textLine

TX_INDEX        = $20           ; the table: 2048 words, a text's offset
TX_FONTS        = $14           ; two fonts: offset, length (English, German
                                ; character set of programs)
TX_ICONS        = $1C           ; the system icons: offset, length

.macro  RAMOP                   ; SysRAMOp, from where GetText is
    .if ::MACHINE = 64
        jsr SysRAMOp
    .else
        jsr B0SysRAMOp
    .endif
.endmacro

.if MACHINE = 128
        .segment "DATA"
found:  .word 0                 ; Find's word (the DMA reaches RAM block 1,
.endif                          ; the zero page is block 0's)

        .segment SEG_B0_IO

; GetText: A/X = a text's number (low, high; below 2048), r0 = a buffer,
; r2L = its size (2-255): the text, zero-ended, cut when it is longer
; than the buffer; not one in $D000-$DFFF (DMA writes to the I/O chips
; there). In the language in use (guLang, its bank); a text it
; lacks in English; none at all: an empty one. The buffer's bytes after
; the text's zero are changed too. Keeps r0-r15; destroys A, X, Y.
.if MACHINE = 64
GetText:
.else
B0_GetText:
.endif
        asl a                   ; tAt = the index's word for it
        sta tAt
        txa
        rol a
        sta tAt+1
        ldx #6
@save:  lda r0L,x               ; r0, r1, r2, r3L
        sta tRegs,x
        dex
        bpl @save
        lda guLang
        jsr Find
        bne @got
        lda #REU_TEXTS          ; (not there: the English one)
        jsr Find
        beq @end                ; (r1 = 0: none; A = 0 the empty text)
@got:   lda tRegs               ; its bytes, as many as the buffer takes
        sta r0L
        lda tRegs+1
        sta r0H
        lda tRegs+4
        sta r2L
        ldy #REU_FETCH          ; (r2H 0, r3L its bank: Find)
        RAMOP
        ldy tRegs+4             ; a zero in the last one
        dey
        .byte $2C               ; (bit abs: skips the ldy)
@end:   ldy #0
        lda tRegs
        sta r0L
        lda tRegs+1
        sta r0H
        lda #0
        sta (r0),y
        ldx #6
@back:  lda tRegs,x
        sta r0L,x
        dex
        bpl @back
        rts

; Find: r1 = the text's offset in bank A (r3L = the bank, r2H = 0); Z set
; when it is not there. The word is fetched straight into r1.
Find:   sta r3L
        lda tAt
        clc
        adc #TX_INDEX
        sta r1L
        lda tAt+1
        adc #0
        sta r1H
.if MACHINE = 64
        lda #r1L
        sta r0L
        lda #0
        sta r0H
.else
        lda #<found
        sta r0L
        lda #>found
        sta r0H
        lda #0
.endif
        sta r2H
        lda #2
        sta r2L
        ldy #REU_FETCH
        RAMOP
.if MACHINE = 128
        lda found
        sta r1L
        lda found+1
        sta r1H
.endif
        lda r1L
        ora r1H
        rts

        .segment "IODATA"

tAt:    .word 0
tRegs:  .res 7                  ; the caller's r0, r1, r2, r3L
TEXT_LINE       = 64
textLine:                       ; the text PutString draws (Numbered)
        .res TEXT_LINE
pos:    .res 1                  ; its key's place (not in the overlay
                                ; scratch: a module that draws a text by
                                ; number may keep its own state there)

.if MACHINE = 128
        .import boxState
.endif

; --- A text by its number, for PutString (module 170) ----------------------

        .segment "KCODE"

; Numbered: r0 = TX_BASE + a text's number: the text fetched, r0 = it. A
; {right} in it (TX_RIGHT) becomes the GOTOX that puts what follows, a
; menu item's key, right-aligned at the right margin (menu.s: the pixel
; before the frame), KEY_ROOM pixels before it. Destroys A, X, Y, r2.
Numbered:
        jsr OvlCall
        .byte 170, 0

        .segment "OVL170"

        jmp NumberedOv          ; entry 0
        jmp LangFontOv          ; entry 3 (init.s, after locale.s)

; LangFont (cold start): the system font with the letters of the language
; in use (codes 129 and up) from its table over SystemFont, the one for
; the programs' character set (nationality); nothing for a language that
; needs none, or a font larger than its room (a pack). Then the dialogue
; buttons (SysIconOK on) with the language's words, for every program.
; Destroys A, X, Y, r0-r3; the system font in use.
LangFontOv:
        lda #TX_ICONS
        jsr Place
        lda fetched             ; (none: the kernal's own, English)
        ora fetched+1
        beq @font
        lda fetched+2           ; laid out as the kernal's, or left alone
        cmp #<(SysIconEnd - SysIconOK)
        bne @font
        sta r2L
        lda fetched+3
        cmp #>(SysIconEnd - SysIconOK)
        bne @font
        sta r2H
        lda #<SysIconOK
        sta r0L
        lda #>SysIconOK
        sta r0H
        lda fetched
        sta r1L
        lda fetched+1
        sta r1H
.if MACHINE = 64
        ldy #REU_FETCH          ; (r3L its bank: Place)
        jsr SysRAMOp
.else
        jsr Icons128
.endif
@font:
.if MACHINE = 128
        jmp ScreenFont          ; (font128.s)
.else
        lda nationality         ; (0 or 1)
        asl a
        asl a
        adc #TX_FONTS
        jsr Place
        lda fetched
        ora fetched+1
        beq @end
        lda #<FONT_ROOM
        cmp fetched+2
        lda #>FONT_ROOM
        sbc fetched+3
        bcc @end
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
        ldx #1
@place: lda fetched,x
        sta reuAddr,x
        lda fetched+2,x
        sta reuLen,x
        dex
        bpl @place
        lda guLang
        sta reuAddr+2
        lda #0
        sta reuCtrl
        lda #REU_FETCH_FF00
        REU_RUN_FF00
        pla
        sta CPU_PORT
        plp
@end:   jmp UseSystemFont
.endif

.if MACHINE = 128
; Icons128: r2 bytes from the REU (r1, bank r3L) to r0 in RAM block 0, where
; the icons are on the C128: through diskBlkBuf, DMA reaches block 1 only.
; Destroys A, X, Y, r0-r2.
        .import ScreenFont, FarToB0, B0_BlockTo
        .assert <(SysIconEnd - SysIconOK) = 0, lderror, "gettext.s: the icons in whole pages"
Icons128:
        lda r0L
        pha
        lda r0H
        pha
        lda r2H
        pha
        lda #<diskBlkBuf
        sta r0L
        lda #>diskBlkBuf
        sta r0H
        lda #1
        sta r2H
        ldy #REU_FETCH
        jsr SysRAMOp
        pla
        sta r2H
        pla
        sta r0H
        pla
        sta r0L
        jsr ToBlock0
        inc r0H
        inc r1H
        dec r2H
        bne Icons128
        rts
ToBlock0:
        jsr FarToB0
        .addr B0_BlockTo - 1
.endif

; Place: fetched = four bytes of the language's table from A on: a part's
; offset and length. Destroys A, X, Y, r0-r3.
Place:  sta r1L
        lda #<fetched
        sta r0L
        lda #>fetched
        sta r0H
        lda #0
        sta r1H
        sta r2H
        lda #4
        sta r2L
        lda guLang
        sta r3L
        ldy #REU_FETCH
        jmp SysRAMOp

KEY_ROOM        = 3

NumberedOv:
.if MACHINE = 128
        lda boxState            ; (a box with one of GeoUltra's texts is
        and #BOX_OPEN           ; its own: irq.s BoxKey)
        beq :+
        ora #BOX_OWN
        sta boxState
:
.endif
        lda r0H
        and #7
        tax
        lda r0L
        ldy #<fetched
        sty r0L
        ldy #>fetched
        sty r0H
        ldy #TEXT_LINE - 2      ; (room for GOTOX's two bytes)
        sty r2L
        jsr GetText
        ldx #TEXT_LINE - 3      ; to textLine by the CPU: the REU's DMA
@copy:  lda fetched,x           ; runs with I/O on (SysRAMOp) and would
        sta textLine,x          ; write to the SID there
        dex
        bpl @copy
        lda #<textLine
        sta r0L
        lda #>textLine
        sta r0H
        ldx #$FF
@find:  inx
        lda textLine,x
        beq @end
        cmp #TX_RIGHT
        bne @find
        txa
        pha
        sec                     ; the key: from the byte after it
        adc r0L
        sta r0L
        bcc :+
        inc r0H
:       jsr StringWidth         ; (r2; module 132, this one back after it)
        pla
        sta pos
        ldx #TEXT_LINE - 1      ; the key two bytes on
@up:    lda textLine - 2,x
        sta textLine,x
        dex
        txa
        sec
        sbc #2
        cmp pos
        bne @up
        ldx pos
        lda #GOTOX
        sta textLine,x
        lda rightMargin
        sec
        sbc #KEY_ROOM
        tay
        lda rightMargin+1
        sbc #0
        sta textLine + 2,x
        tya
        sec
        sbc r2L
        sta textLine + 1,x
        lda textLine + 2,x
        sbc r2H
        sta textLine + 2,x
        lda #<textLine
        sta r0L
        lda #>textLine
        sta r0H
@end:   rts

fetched:                        ; (in the module: gone after a nested one)
        .res TEXT_LINE - 2
