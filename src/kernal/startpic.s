; The start picture during the cold start (the user, 2026-12-26: seconds of
; an empty screen without a sign): the boot ROM's picture stays until the
; desktop comes, each step in its status line. Without it (a C128 that
; starts in 40 columns, a test that jumps to ColdStart) the empty screen,
; the steps in a box in its middle.

        .include "geos.inc"
.if MACHINE = 128
        .include "vdc.inc"      ; (hw.inc in it)
        .import scrRight
.else
        .include "hw.inc"
.endif
        .include "startpic.inc"
        .include "texts.inc"

        .import Rectangle, SetPattern, FrameRectangle, UseSystemFont
        .import StringWidth, PutString, Numbered, ExtraColours
        .import StartState
.if MACHINE = 128
        .import StartScreen, ScreenFont, OvlCall
.endif

BOX_X           = 56            ; the box without the picture
BOX_Y           = 88
BOX_LINES       = 24
BACKGROUND      = 2             ; SetPattern: the desktop's grey

        .segment "OVL119"
        .import SlotPick, SlotOk

ModStart:
        jmp SlotPick            ; entry 0 (sysenter.s: the module's rest)
        jmp SlotOk              ; entry 3
        jmp StartEnd            ; entry 6
        jmp StartSay            ; entry 9
        jmp StartClear          ; entry 12
        jmp StartBegin          ; entry 15
.if MACHINE = 128
        jmp StartKey            ; entry 18
.endif
        .assert ModStart = $9D80, lderror, "startpic.s: module 119's jump list must come first"

; StartBegin: the screen empty when the picture is not on it (C128: when the
; screen in use is the 80 columns' and only the other one has it).
StartBegin:
        lda StartState
.if MACHINE = 64
        beq StartClear
        rts
.else
        bit graphMode
        bpl @narrow
        ldx #ST_WR_FORE         ; (until StartEnd: in 80 columns the back buffer
        stx dispBufferOn        ; lies where the 40-column picture is)
        and #PIC_VDC
        bne @note
        jsr StartClear
        jmp @note
@narrow:
        tax
        bne :+
        jmp StartClear
:       rts
@note:  jsr OvlCall             ; 80 columns: the other screen says so
        .byte MOD_START128, START_NOTE
        rts
.endif

; StartEnd: the screen empty when the picture or a box is on it. Destroys
; A, X, Y, r2-r12. C128: on the screen the desktop comes up on from here
; (twoscreens.s StartMode).
StartEnd:
.if MACHINE = 64
        lda StartState
        bne StartClear
        rts
.else
        jsr GetMode             ; (a routine of its own: OvlCall returns to
        lda #ST_WR_FORE | ST_WR_BACK    ; its caller's caller)
        sta dispBufferOn
        jsr StartClear          ; (StartScreen: the VDC, the clock, scrRight,
        lda CPU_PORT            ; rightMargin)
        pha
        lda #RAM_ALL            ; (scrRight and the font lie under the I/O)
        sta CPU_PORT
        jsr ScreenFont
        lda SCR_RIGHT
        sta mouseRight
        lda SCR_RIGHT_HI
        sta mouseRight+1
        pla
        sta CPU_PORT
        rts
GetMode:                        ; graphMode for the desktop
        jsr OvlCall
        .byte MOD_START128, START_MODE
.endif

.if MACHINE = 128
; StartKey (mount.s SysKeys): A = the first letter of a key in [system], r1 the
; text after it. columns=40 or 80 into StartState; every other one to module 171.
StartKey:
        cmp #'C'
        bne @other
        ldy #0
        lda (r1),y
        and #$DF
        cmp #'O'                ; (CHARSET= is the other one with a C)
        bne @c
        ldy #6                  ; "OLUMNS=": only looked at, r1 stays: the line
        lda (r1),y              ; is passed over by the caller (SkipLine; until
        cmp #'='                ; 2026-12-30 "columns=" alone took the next
        bne @end                ; line with it)
        iny
        lda (r1),y
        cmp #'8'
        beq @80
        cmp #'4'
        bne @end
        lda StartState          ; (the last line counts)
        and #<~PIC_WISH80
        bcs @set                ; (always)
@80:    lda StartState
        ora #PIC_WISH80
@set:   ora #PIC_WISH
        sta StartState
@end:   rts
@c:     lda #'C'
@other: jsr OvlCall
        .byte 171, 0
        rts
.endif

; StartClear: the screen empty: GEOS's colours and the background pattern
; (C128: the VDC set up anew). Destroys as StartEnd.
StartClear:
        lda CPU_PORT
        pha
        lda #RAM_ALL            ; (the patterns are under I/O)
        sta CPU_PORT
.if MACHINE = 64
        lda #0
        sta StartState
.else
        lda StartState          ; (what the start still needs)
        and #PIC_KEEP | PIC_KEEP80 | PIC_WISH | PIC_WISH80
        sta StartState
        lda graphMode           ; (no picture to keep, the same screen)
        and #$80
        lsr a
        lsr a
        lsr a
        lsr a
        ora #PIC_KEEP
        jsr StartScreen
.endif
        lda screencolors
        ldx #0                  ; colour matrix $8C00-$8FE7
@col:   sta COLOR_MATRIX,x
        sta COLOR_MATRIX+$100,x
        sta COLOR_MATRIX+$200,x
        sta COLOR_MATRIX+$2E8,x
        inx
        bne @col
        jsr ExtraColours
        lda #BACKGROUND
        jsr SetPattern
        lda #0
        sta r2L
        sta r3L
        sta r3H
        lda #SC_PIX_HEIGHT - 1
        jsr ToRight
        jsr Rectangle
        pla
        sta CPU_PORT
        rts

; LineX: A = the status line's x.
LineX:  lda #START_X
.if MACHINE = 128
        bit graphMode
        bpl :+
        lda #START_X80
:
.endif
        rts

; ToRight: r2H = A, r4 = the screen's last pixel.
ToRight:
        sta r2H
        lda SCR_RIGHT
        sta r4L
        lda SCR_RIGHT_HI
        sta r4H
        rts

; StartSay: A = step STEP_*: its text in the picture's status line, or in
; the box. In English until a SETTINGS.INI has been read; the letters of
; other languages come only later (LangFont), so these texts are plain
; ASCII in every language. The font lies under the I/O chips; the text's
; window is set here, the cold start sets it only after the mounts.
; Destroys A, X, Y, r0-r12.
StartSay:
        tax
        lda CPU_PORT
        pha
        lda #RAM_ALL
        sta CPU_PORT
        lda StepLo,x
        pha
        lda StepHi,x
        pha
        lda #0
        sta windowTop
        sta leftMargin
        sta leftMargin+1
        sta currentMode
        jsr SetPattern          ; (0: the paper)
        lda #SC_PIX_HEIGHT - 1
        sta windowBottom
        lda SCR_RIGHT
        sta rightMargin
        lda SCR_RIGHT_HI
        sta rightMargin+1
.if MACHINE = 128
        jsr ScreenFont          ; (80 columns: the wide letters; LangFont is late)
.else
        jsr UseSystemFont
.endif
        bit StartState
        bpl @box
        lda #START_Y
        sta r2L
        jsr LineX
        sta r3L
        lda #0
        sta r3H
        lda #SC_PIX_HEIGHT - 1
        jsr ToRight
        jsr Rectangle
        jsr @text
        jsr LineX
        sta r11L
        lda #0
        sta r11H
        lda #START_BASE
        bne @put                ; (always)

@box:
.if MACHINE = 128
        lda StartState
        and #PIC_KEEP | PIC_KEEP80 | PIC_WISH | PIC_WISH80
        ora #PIC_BOX
.else
        lda #PIC_BOX
.endif
        sta StartState
        lda #BOX_Y
        sta r2L
        lda #BOX_X
        sta r3L
        lda #0
        sta r3H
        lda #BOX_Y + BOX_LINES - 1
        jsr ToRight
        lda r4L                 ; (as far from the right)
        sec
        sbc #BOX_X
        sta r4L
        bcs :+
        dec r4H
:       jsr Rectangle
        lda #$FF
        jsr FrameRectangle
        jsr @text
        jsr StringWidth         ; r2: its width; centred
        lda SCR_RIGHT
        sec
        sbc r2L
        sta r11L
        lda SCR_RIGHT_HI
        sbc r2H
        lsr a
        sta r11H
        ror r11L
        lda #BOX_Y + 15
@put:   sta r1H
        jsr PutString
        pla                     ; (the text's number)
        pla
        pla
        sta CPU_PORT
        rts

; r0 = the step's text (its number below the return address).
@text:  tsx
        lda $0103,x
        sta r0H
        lda $0104,x
        sta r0L
        jmp Numbered

StepLo: .byte <(TX_BASE + T_WAIT_DRIVES), <(TX_BASE + T_START_MOUNT)
        .byte <(TX_BASE + T_START_SESSION), <(TX_BASE + T_START_CLOCK)
StepHi: .byte >(TX_BASE + T_WAIT_DRIVES), >(TX_BASE + T_START_MOUNT)
        .byte >(TX_BASE + T_START_SESSION), >(TX_BASE + T_START_CLOCK)
