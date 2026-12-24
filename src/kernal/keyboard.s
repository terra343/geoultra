; Keyboard: matrix scan at interrupt level, key repeat, a 16-key queue,
; and GetNextChar. Key codes from HG2G2022 (ASCII plus the KEY_ codes in
; geos.inc); the C64 key matrix is the hardware's. What a key gives is
; GEOS 2.0's: the up arrow "^", the pound key KEY_BPS, CTRL + a letter
; $01-$1A, C= bit 7 and then nine C= keys replaced by characters the C64
; has no key for (KeyPost). Behaviour read from GEOS 2.0's keyboard
; (the reassembled kernal, mist64/geos kernal/keyboard, and the tables on
; the GEOS 2.0 boot disk); the code and tables are our own.

        .include "geos.inc"
        .include "hw.inc"
        .include "keytabs.inc"

        .export KeyScan, GetNextChar, KeyReset
        .export keyQueue, qHead, qTail  ; (for the tests: keys into the queue)
        .export keyNormal, KeyFrom      ; (locale.s: the German tables over them)

QUEUE_SIZE      = 16
REPEAT_DELAY    = 25            ; frames before a held key repeats
REPEAT_RATE     = 3             ; frames between repeats
POT_SELECT      = $7F           ; CIA1 port A value that selects port 1 pots

; Matrix positions (column * 8 + row) of the modifier keys
K_LSHIFT        = 15
K_RSHIFT        = 52
K_CTRL          = 58
K_CBM           = 61
K_EXTRA         = 64            ; the C128's 24 extra keys, from here on
.if MACHINE = 128
KEY_COLS        = 11
.else
KEY_COLS        = 8
.endif
MOD_SHIFT       = $01
MOD_CBM         = $02
MOD_CTRL        = $04

        .segment "DATA"

keyQueue:       .res QUEUE_SIZE
qHead:          .byte 0         ; next free slot (written by the IRQ)
qTail:          .byte 0         ; next key to read (MainLoop)
lastKey:        .byte $FF
repeatCount:    .byte 0
pressed:        .byte $FF       ; matrix index of the key found this scan
tmpRow:         .byte 0
modifiers:      .byte 0
column:         .byte 0

        .segment "RODATA"

colSelect:
        .byte $FE, $FD, $FB, $F7, $EF, $DF, $BF, $7F

; The English tables (keytabs.inc); locale.s (module 140) copies the German
; ones over them at a fresh start with charset=de, and back for gush.
keyNormal:
        KEYS_ENGLISH
keyShifted = keyNormal + 64

        .segment "CODE"

; Interrupt level. Skips the frame when a port 1 device (mouse button,
; joystick) pulls lines low, as those share the keyboard rows.
KeyScan:
        lda #$FF
        sta cia1PortA
        lda cia1PortB
        cmp #$FF
        bne @restore
        lda #0
        sta modifiers
        sta column
@col:   ldx column
.if MACHINE = 64
        lda colSelect,x
        sta cia1PortA
        lda cia1PortB
.else
        jsr Rows
.endif
        eor #$FF
        beq @nextCol
        ldy #0                  ; row
@row:   lsr
        bcc @nextRow
        pha
        txa                     ; index = column * 8 + row
        asl
        asl
        asl
        sty tmpRow
        ora tmpRow
        jsr Classify
        pla
@nextRow:
        iny
        cpy #8
        bne @row
@nextCol:
        inc column
        lda column
        cmp #KEY_COLS
        bne @col
        jsr Emit
@restore:
        lda #POT_SELECT
        sta cia1PortA
        rts

; A = matrix index of a pressed key: note a modifier or keep the first
; other key in pressed.
Classify:
        cmp #K_LSHIFT
        beq @shift
        cmp #K_RSHIFT
        beq @shift
        cmp #K_CBM
        beq @cbm
        cmp #K_CTRL
        beq @ctrl
        ldx pressed
        cpx #$FF
        bne @end
        sta pressed
@end:   ldx column
        rts
@shift: lda modifiers
        ora #MOD_SHIFT
        sta modifiers
        jmp @end
@cbm:   lda modifiers
        ora #MOD_CBM
        sta modifiers
        jmp @end
@ctrl:  lda modifiers
        ora #MOD_CTRL
        sta modifiers
        jmp @end

; Compare the pressed key with the last one; queue new keys and repeats.
Emit:   lda pressed
        cmp lastKey
        bne @new
        cmp #$FF
        beq @none
        dec repeatCount
        bne @none
        lda #REPEAT_RATE
        sta repeatCount
        jmp @queue
@new:   sta lastKey
        cmp #$FF
        beq @none
        lda #REPEAT_DELAY
        sta repeatCount
@queue: ldx lastKey
.if MACHINE = 128
        cpx #K_EXTRA
        bcs @extra              ; (SHIFT changes nothing there)
.endif
        lda modifiers
        and #MOD_SHIFT
        beq @plain
        lda keyShifted,x
        jmp @code
.if MACHINE = 128
@extra: lda keyExtra - K_EXTRA,x
        bne @code               ; (always)
.endif
@plain: lda keyNormal,x
@code:  beq @none
        jsr KeyPost             ; (CTRL, C=: in DRVEXT)
        ldx qHead
        sta keyQueue,x
        inx
        txa
        and #QUEUE_SIZE - 1
        cmp qTail
        beq @none               ; queue full: drop the key
        sta qHead
        lda pressFlag
        ora #KEYPRESS_BIT
        sta pressFlag
@none:  lda #$FF
        sta pressed
        rts

; GetNextChar: returns A = next key from the queue, 0 if none (Z set
; accordingly); clears KEYPRESS_BIT when the queue is empty. Destroys X.
GetNextChar:
        php
        sei
        ldx qTail
        cpx qHead
        beq @empty
        lda keyQueue,x
        pha
        inx
        txa
        and #QUEUE_SIZE - 1
        sta qTail
        cmp qHead
        bne @more
        lda pressFlag
        and #<~KEYPRESS_BIT
        sta pressFlag
@more:  pla
        plp
        cmp #0
        rts
@empty: lda pressFlag
        and #<~KEYPRESS_BIT
        sta pressFlag
        plp
        lda #0
        rts

        .segment "CODE"

; KeyReset: empty queue, no key held (warm start).
KeyReset:
        lda #0
        sta qHead
        sta qTail
        sta repeatCount
        lda #$FF
        sta lastKey
        sta pressed
        rts

        .segment "DRVEXT"               ; resident (the kernal has no room)

.if MACHINE = 128
        .segment "CODEFF"               ; (no room elsewhere)
; Rows (KeyScan): A = the rows of column X (0-7 the CIA's, 8-10 the lines
; K0-K2 of the extra keys). Keeps X. Destroys Y.
Rows:   cpx #K_EXTRA / 8
        bcs @extra
        lda colSelect,x
        sta cia1PortA
        lda cia1PortB
        rts
@extra: ldy #$FF                ; (no column of the CIA's)
        sty cia1PortA
        lda colSelect - K_EXTRA / 8,x
        sta vicKeyLines
        lda cia1PortB
        sty vicKeyLines
        rts

        .segment "DRVEXT"
; The C128's extra keys: what GEOS 128 2.0 gives a program for them
; (observed in x128, tests/conformance128/keyboard.py): lines K0, K1, K2.
keyExtra:
        .byte KEY_HELP, "85", KEY_TAB, "2471"
        .byte KEY_ESC, "+-", KEY_LF, KEY_ENTER, "693"
        .byte KEY_ALT, "0.", KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_NOSCRL
        .assert * - keyExtra = 24, error, "keyExtra: 24 keys"
.endif

; KeyPost (Emit, interrupt level): A = the table's code (not 0) for the
; modifiers held. CTRL + a letter gives $01-$1A; C= sets bit 7 (SHORTCUT),
; then GEOS 2.0's nine C= keys become { } | _ \ ~ ` { } (KeyFrom, KeyTo).
; Returns A, the code to queue. Destroys X, Y.
KeyPost:
        tay
        lda modifiers
        and #MOD_CTRL
        beq @cbm
        tya
        and #$DF                ; (a-z as A-Z)
        cmp #'A'
        bcc @cbm
        cmp #'Z' + 1
        bcs @cbm
        and #$1F                ; $01-$1A
        tay
@cbm:   tya
        tax
        lda modifiers
        and #MOD_CBM
        beq @end
        txa
        ora #SHORTCUT
        ldx #KEYS_N - 1
@find:  cmp KeyFrom,x
        beq @to
        dex
        bpl @find
        rts
@to:    lda KeyTo,x
        rts
@end:   txa
        rts

; The C= list (keytabs.inc: English here; locale.s copies the German one
; over it, KEYS_N codes then their characters).
KeyFrom:
        CBM_ENGLISH
KeyTo = KeyFrom + KEYS_N
