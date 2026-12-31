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

        .export KeyScan, GetNextChar, KeyReset, QueueKey, rowsNow, lastKey, repeatCount
        .import taskReq
        .export QueueKey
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

; The queue and the rows are where GEOS 2.0's kernal has its own keyboard
; variables ($87DA-$880D: private to the kernal, no program's; ColdStart
; clears them), as the kernal's DATA has no room.
; geoBASIC finds them through GetNextChar (info.s NextCharGate), empties the
; queue itself (the indexes and 16 bytes from qTail + 3) and watches it for
; the STOP key (the byte before the free slot: qTail + 2 + index).
qTail           = $87D7         ; next key to read (MainLoop)
qHead           = $87D8         ; next free slot (written by the IRQ)
keyQueue        = $87DA         ; QUEUE_SIZE bytes
        .assert qHead = qTail + 1 && keyQueue = qTail + 3 && QUEUE_SIZE = 16, error, "geoBASIC's key queue"
rowsNow         = keyQueue + QUEUE_SIZE ; a column's rows, a bit set = held:
                                ; this scan
rowsWas         = rowsNow + KEY_COLS    ; the scan before
rowsSeen        = rowsWas + KEY_COLS    ; what has been dealt with
        .assert rowsSeen + KEY_COLS <= $880E, error, "keyboard variables"

        .segment "DATA"

lastKey:        .byte $FF       ; matrix index of the key pressed last ($FF:
                                ; none, or released): it repeats
repeatCount:    .byte 0
modifiers:      .byte 0
newKeys:        .byte 0         ; KeyScan: the keys of a column not yet seen
column:         .byte 0         ; KeyScan: the loops' places (NewKey
row:            .byte 0         ; destroys X and Y)

        .segment "RODATA"

colSelect:
        .byte $FE, $FD, $FB, $F7, $EF, $DF, $BF, $7F

; The English tables (keytabs.inc); locale.s (module 140) copies the German
; ones over them at a fresh start with charset=de, and back for gush.
keyNormal:
        KEYS_ENGLISH
keyShifted = keyNormal + 64

        .segment "CODE"

; Interrupt level. Every key that goes down counts at once, also while
; others are held (fast typing overlaps: until 2026-12-25 only the first
; held key was seen, and one pressed and released meanwhile was lost). A
; column counts when two scans in a row read the same (contacts bounce).
; The key pressed last repeats as long as it is held. As GEOS 2.0
; (tests/kernal/rollover.py). Skips the frame when a port 1 device (mouse
; button, joystick) pulls lines low, as those share the keyboard rows.
KeyScan:
        lda #$FF
        sta cia1PortA
        lda cia1PortB
        cmp #$FF
        bne @restore
        ldx #KEY_COLS - 1
@read:
.if MACHINE = 64
        lda colSelect,x
        sta cia1PortA
        lda cia1PortB
.else
        jsr Rows
.endif
        eor #$FF
        sta rowsNow,x
        dex
        bpl @read
        jsr Modifiers
        ldx #KEY_COLS - 1
@col:   lda rowsNow,x
        cmp rowsWas,x
        sta rowsWas,x
        bne @nextCol
        eor rowsSeen,x
        beq @nextCol
        and rowsNow,x           ; (changed and held: new)
        sta newKeys
        lda rowsNow,x
        sta rowsSeen,x
        stx column
        ldy #7
@row:   asl newKeys
        bcc @nextRow
        sty row
        lda column              ; index = column * 8 + row
        asl a
        asl a
        asl a
        ora row
        ldx #REPEAT_DELAY
        jsr NewKey
        ldy row
@nextRow:
        dey
        bpl @row
        ldx column
@nextCol:
        dex
        bpl @col
        jsr Repeat
@restore:
        lda #POT_SELECT
        sta cia1PortA
        rts

; Modifiers (KeyScan): modifiers from rowsNow. Destroys A.
Modifiers:
        lda rowsNow + K_RSHIFT / 8
        and #1 << (K_RSHIFT & 7)
        asl a
        asl a
        asl a                   ; (as the left one's bit 7)
        .assert K_RSHIFT & 7 = 4 && K_LSHIFT & 7 = 7, error, "KeyScan: SHIFT"
        ora rowsNow + K_LSHIFT / 8
        asl a
        lda #0
        rol a                   ; MOD_SHIFT
        sta modifiers
        lda rowsNow + K_CBM / 8
        and #1 << (K_CBM & 7)
        lsr a
        lsr a
        lsr a
        lsr a                   ; MOD_CBM
        .assert 1 << (K_CBM & 7) = MOD_CBM << 4, error, "KeyScan: C="
        ora modifiers
        sta modifiers
        lda rowsNow + K_CTRL / 8
        and #1 << (K_CTRL & 7)  ; MOD_CTRL
        .assert 1 << (K_CTRL & 7) = MOD_CTRL, error, "KeyScan: CTRL"
        ora modifiers
        sta modifiers
        rts

; Repeat (KeyScan): the key pressed last, when it is still held and its
; time has come; released: none.
Repeat: lda lastKey
        cmp #$FF
        beq RepeatEnd
        pha
        and #7
        tay
        pla
        lsr a
        lsr a
        lsr a
        tax
        lda rowsSeen,x
@bit:   lsr a
        dey
        bpl @bit
        lda #$FF
        bcc @none
        dec repeatCount
        bne RepeatEnd
        lda lastKey
        ldx #REPEAT_RATE
        bne NewKey              ; (always)
@none:  sta lastKey
RepeatEnd:
        rts

; NewKey: A = a key's matrix index: its code queued (none: a modifier); it
; repeats in X scans. Destroys A, X, Y.
NewKey: sta lastKey
        stx repeatCount
        tax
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
@code:  beq NoCode
        jsr KeyPost             ; (CTRL, C=: in DRVEXT)
        beq NoCode              ; (kept for the pointer)
; QueueKey: A into the queue, as a key pressed. Interrupts off. Destroys A, X.
QueueKey:
        ldx qHead
        sta keyQueue,x
        inx
        txa
        and #QUEUE_SIZE - 1
        cmp qTail
        beq @full               ; queue full: drop the key
        sta qHead
        lda pressFlag
        ora #KEYPRESS_BIT
        sta pressFlag
@full:
NoCode: rts

; GetNextChar: returns A = next key from the queue, 0 if none (Z set
; accordingly); clears KEYPRESS_BIT when the queue is empty. Destroys X.
; (Its first three instructions as they are: geoBASIC takes qTail's address
; from the third, info.s NextCharGate.)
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

        .segment "KCODE"

; KeyReset: empty queue, no key held (warm start).
KeyReset:
        lda #0
        sta qHead
        sta qTail
        sta repeatCount
        lda #$FF
        sta lastKey
        rts

        .segment "DRVEXT"               ; resident (the kernal has no room)

.if MACHINE = 128
        .segment SEG_INFO                ; (no room elsewhere)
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

CPU_LINES       = $01           ; the 8502's port: bit 6 the CAPS LOCK key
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
; The C128's CAPS LOCK (bit 6 of the 8502's port, 0 when down): a-z as A-Z,
; before C= (observed on GEOS 128 2.0, tests/kernal/keys128.py), and the
; German umlauts behind z.
; Returns A, the code to queue (0, Z set: none). Destroys X, Y.
KeyPost:
.if MACHINE = 128
        cmp #'a'
        bcc @case
        cmp #$7D + 1            ; (the umlauts: $7B-$7D; English keys give
        bcs @case               ; none of these three without C=)
        bit CPU_LINES
        bvs @case
        and #$DF
@case:
.endif
        tay
        lda modifiers
        and #MOD_CTRL
        beq @cbm
        tya
        cmp #' '                ; cursor keys, RETURN ...: at MainLoop's end, task.s KeyPointer
        bcs :+
        ora #$40
        sta taskReq
        lda #0
        rts
:       and #$DF                ; (a-z as A-Z)
        cmp #'A'
        bcc @cbm
        cmp #'Z' + 1
        bcs @cbm
        and #$1F                ; $01-$1A
        tay
@cbm:   lda modifiers
        and #MOD_CBM
        beq @end
        tya
        ora #SHORTCUT
        ldx #KEYS_N - 1
@find:  cmp KeyFrom,x
        beq @to
        dex
        bpl @find
        rts
@to:    lda KeyTo,x
        rts
@end:   tya
        rts

; The C= list (keytabs.inc: English here; locale.s copies the German one
; over it, KEYS_N codes then their characters).
KeyFrom:
        CBM_ENGLISH
KeyTo = KeyFrom + KEYS_N
