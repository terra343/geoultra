; Locale: the character set of programs (module 140; #32). German GEOS
; changes its kernal's keyboard (QWERTZ, the umlauts in the DIN 66003
; places) and its system font; GeoUltra keeps the English tables and font
; resident (keyboard.s, sysfont) and copies the German ones over them at a
; fresh start when SETTINGS.INI has [system] charset=de (nationality = 1,
; mount.s). The keyboard goes back to English for gush, which always
; works with the English set (its console font is its own, gush6, so the
; system font stays German). Tables: keytabs.inc; the German font:
; modules 141-142 (localefont.s). Own code.
;
; Entries: 0 German, font and keyboard (the cold start, init.s), 3 the
; English keyboard, 6 FE_KEYS (engine.s): r2L = 0 the English keyboard,
; else the setting's (nationality). X = 0. A, Y destroyed. On the C128 with
; r2L = KEYS_FONT: no keyboard, but the system font for graphMode's screen (GU
; PostScript measures with the 40 columns' in 80 columns; here as the
; engine's table of functions is full).

        .include "geos.inc"
        .include "hw.inc"
        .include "engine.inc"
        .include "keytabs.inc"

        .import keyNormal, KeyFrom, nationality
        .import SystemFont, FONT_ROOM, FONT_DE_SIZE
.if MACHINE = 128
        .import ScreenFont
.endif

FONT_MOD        = 141           ; the German font's first module (localefont.s)
FONT_REU        = $020000 + FONT_MOD * $0200 ; (overlay.s: OVL_REU, OVL_STRIDE)
FONT_PART       = $01F0         ; the first module's part (OVL_SIZE)

        .segment "OVL140"

        jmp Cold                ; entry 0
        jmp English             ; entry 3
        jmp OvKeys              ; entry 6

OvKeys: lda argR2
        beq English
.if MACHINE = 128
        cmp #KEYS_FONT
        bne :+
        jmp ScreenFont          ; (font128.s; another module: a tail call)
:
.endif
        lda nationality         ; (1: German)
        bne German
English:
        ldy #0
        beq Copy
German: ldy #1

; Copy: Y = 0 the English tables, else the German ones, into the
; resident keyboard (with interrupts off: the keyboard scan reads them).
Copy:   php
        sei
        ldx #127
@keys:  lda KeysEn,x
        cpy #0
        beq :+
        lda KeysDe,x
:       sta keyNormal,x
        dex
        bpl @keys
        ldx #2 * KEYS_N - 1
@cbm:   lda CbmEn,x
        cpy #0
        beq :+
        lda CbmDe,x
:       sta KeyFrom,x
        dex
        bpl @cbm
        plp
        ldx #0
        rts

; Cold: the German font over the resident one, then the German keyboard.
Cold:   jsr FontDe
        jmp German

; FontDe: the German system font from modules 141-142 straight over
; SystemFont (under I/O: each DMA started by the write to $FF00 with all
; RAM visible, as task.s). Interrupts off, the CPU port kept.
FontDe: php
        sei
        lda CPU_PORT
        pha
        ldx #1
@part:  lda #RAM_IO
        sta CPU_PORT
        lda partC64,x
        sta reuC64
        lda partC64H,x
        sta reuC64+1
        lda #0
        sta reuAddr
        sta reuCtrl
        lda partReu,x
        sta reuAddr+1
        lda #^FONT_REU
        sta reuAddr+2
        lda partLen,x
        sta reuLen
        lda partLenH,x
        sta reuLen+1
        lda #REU_FETCH_FF00
        REU_RUN_FF00
        dex
        bpl @part
        pla
        sta CPU_PORT
        plp
        rts

partC64:  .byte <SystemFont, <(SystemFont + FONT_PART)
partC64H: .byte >SystemFont, >(SystemFont + FONT_PART)
partReu:  .byte >FONT_REU, >(FONT_REU + $0200)
partLen:  .byte <FONT_PART, <(FONT_DE_SIZE - FONT_PART)
partLenH: .byte >FONT_PART, >(FONT_DE_SIZE - FONT_PART)
        .assert <FONT_REU = 0 && FONT_DE_SIZE > FONT_PART, error, "locale.s: the font's parts"
        .assert FONT_DE_SIZE <= FONT_ROOM, error, "locale.s: the German font larger than the room at SystemFont"

KeysEn: KEYS_ENGLISH
KeysDe: KEYS_GERMAN
CbmEn:  CBM_ENGLISH
CbmDe:  CBM_GERMAN
        .assert * - KeysEn = 2 * 128 + 4 * KEYS_N, error, "locale.s: a table's length"
