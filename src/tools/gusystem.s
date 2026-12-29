; GU System: the system at a glance on one screen (issue #162), started by
; GeoUltra info's "system" button (src/desktop/about.s) or from drive E:
; everything gush's gufetch and ifconfig show. The lines are gufetch's own
; (src/cmds/gufetch.s, included with GU_SYSTEM defined): gush's calls they
; use (GU_PRINT ...) are here, drawing on the screen. An application, not an
; accessory: one on drive E would take a place in every program's geos menu.
; A key or a click goes back to the desktop. Own code, GeoUltra.

GU_SYSTEM       = 1

        .include "geos.inc"

guExtTable      = $C0E4         ; GeoUltra: the extension jump table
c128Flag        = $C013         ; bit 7, a C128
graphMode       = $3F           ; GEOS 128: bit 7, 80 columns
Rectangle       = $C124         ; GEOS 2.0's jump table
SetPattern      = $C139
PutChar         = $C145
UseSystemFont   = $C14B
PutDecimal      = $C184
EnterDeskTop    = $C22C
StartMouseMode  = $C14E
DOUBLE_W        = $80           ; GEOS 128: an x (its high byte) doubled
JUST_LEFT       = $C0           ; PutDecimal: left, no zeros before
FE_ENTRY        = 30            ; the file engine in guExtTable
LEFT            = 8             ; the labels' x, the values'
VALUES          = 72
SECOND          = 176           ; and a line's second pair of them
SECOND_VALUES   = 232
FIRST_Y         = 10            ; the first line's baseline
LINE_H          = 9
GAP             = 4             ; between the groups, with room for it
IF_MAX          = 3             ; network interfaces shown

        .segment "ZEROPAGE"
fe:             .res 2          ; the file engine
text:           .res 2          ; GU_PRINT's

        .segment "CODE"

; Begin: the screen, then the keys and the mouse taken; back to MainLoop.
Begin:  lda guExtTable
        clc
        adc #FE_ENTRY
        sta fe
        lda guExtTable+1
        adc #0
        sta fe+1
        lda #ST_WR_FORE
        sta dispBufferOn
        jsr UseSystemFont
        lda #0
        sta wide
        bit c128Flag
        bpl :+
        bit graphMode
        bpl :+
        lda #DOUBLE_W
        sta wide
:       lda #0                  ; the whole screen white
        jsr SetPattern
        lda #0
        sta r2L
        sta r3L
        sta r3H
        lda #199
        sta r2H
        lda #<319
        sta r4L
        lda #>319
        ora wide
        sta r4H
        bit wide
        bpl :+
        lda #<639
        sta r4L
        lda #>639
        sta r4H
:       lda r4L                 ; (GEOS 2.0 cuts text at rightMargin)
        sta rightMargin
        lda r4H
        sta rightMargin+1
        jsr Rectangle

        lda #1                  ; (no logo: gufetch -s)
        sta short
        lda #0
        sta elite
        sta gap
        lda #FIRST_Y
        sta penY
        jsr Settings            ; (gufetch: SETTINGS.INI's lines)
        jsr CountIfs
        lda ifCount
        cmp #IF_MAX
        bcs :+
        lda #GAP
        sta gap
:       lda #LEFT
        jsr AtX
        lda #<BoldT
        ldy #>BoldT
        jsr GU_PRINT
        jsr Title
        lda #<PlainT
        ldy #>PlainT
        jsr GU_PRINT
        lda penY                ; (its hint at the right)
        pha
        lda #FIRST_Y
        sta penY
        lda #SECOND
        jsr AtX
        lda #<(TX_BASE + T_SYS_BACK)
        ldy #>(TX_BASE + T_SYS_BACK)
        jsr Out
        pla
        sta penY
        lda #LEFT
        jsr AtX
        jsr Gap
        jsr Build
        jsr Machine
        jsr Speed
        jsr Memory
        jsr Gap
        jsr Interfaces
        jsr Gap
        jsr Drives
        jsr Gap
        jsr Tasks
        jsr Queue
        jsr Theme
        jsr When
        jsr Ntp

        lda #<EnterDeskTop
        sta keyVector
        lda #>EnterDeskTop
        sta keyVector+1
        lda #<Click
        sta otherPressVec
        lda #>Click
        sta otherPressVec+1
        clc                     ; (the pointer stays where it is)
        jmp StartMouseMode

; Click: the mouse button's press, not its release.
Click:  lda mouseData
        bmi :+
        jmp EnterDeskTop
:       rts

Gap:    lda penY
        clc
        adc gap
        sta penY
        rts

; --- the network's lines (gush: ifconfig, src/gush/net.s) ----------------

N_IFCOUNT       = $02
N_NETADDR       = $04

; CountIfs: ifCount = the network interfaces, 0 without an Ultimate, at
; most IF_MAX.
CountIfs:
        lda #N_IFCOUNT
        jsr Net
        lda #0
        bcs :+
        lda reply
        cmp #IF_MAX + 1
        bcc :+
        lda #IF_MAX
:       sta ifCount
        rts

; Net: the network target's command A for interface iface (Uci's answer).
Net:    sta cmd+1
        lda #U_NET
        sta cmd
        lda iface
        sta cmd+2
        lda #3
        jmp Uci

; Interfaces: two lines each: "net0", address and netmask; gateway and MAC
; address (link down: the MAC address alone; switched off: one line).
Interfaces:
        lda #0
        sta iface
        lda ifCount
        bne @if
        lda #LEFT
        jsr AtX
        lda #<(TX_BASE + T_SH_F_NONET)
        ldy #>(TX_BASE + T_SH_F_NONET)
        jmp Say
@if:    lda #LEFT
        jsr AtX
        lda #<NetT
        ldy #>NetT
        jsr GU_PRINT
        lda iface
        jsr Num
        lda #N_IPADDR
        jsr Net
        bcc @is
        jsr Column
        lda #<(TX_BASE + T_SH_IF_OFF)
        ldy #>(TX_BASE + T_SH_IF_OFF)
        jsr SayTrim
        jmp @next
@is:    lda reply
        ora reply+1
        ora reply+2
        ora reply+3
        bne @up
        jsr Column
        lda #<(TX_BASE + T_SH_IF_DOWN)
        ldy #>(TX_BASE + T_SH_IF_DOWN)
        jsr SayTrim
        lda #LEFT
        jsr AtX
        lda #<(TX_BASE + T_SH_IF_MAC)
        ldy #>(TX_BASE + T_SH_IF_MAC)
        jsr OutTrim
        jsr Column
        jmp @mac
@up:    jsr Column
        ldx #0
        jsr Dotted
        lda #SECOND
        jsr AtX
        lda #<(TX_BASE + T_SH_IF_MASK)
        ldy #>(TX_BASE + T_SH_IF_MASK)
        jsr OutTrim
        lda #SECOND_VALUES
        jsr AtX
        ldx #4
        jsr Dotted
        jsr GU_NEWLINE
        lda #LEFT
        jsr AtX
        lda #<(TX_BASE + T_SH_IF_GW)
        ldy #>(TX_BASE + T_SH_IF_GW)
        jsr OutTrim
        jsr Column
        ldx #8
        jsr Dotted
        lda #SECOND
        jsr AtX
        lda #<(TX_BASE + T_SH_IF_MAC)
        ldy #>(TX_BASE + T_SH_IF_MAC)
        jsr OutTrim
        lda #SECOND_VALUES
        jsr AtX
@mac:   jsr Mac
        jsr GU_NEWLINE
@next:  inc iface
        lda iface
        cmp ifCount
        bcs :+
        jmp @if
:       rts

; Mac: interface iface's MAC address (nothing when it is not told).
Mac:    lda #N_NETADDR
        jsr Net
        bcs @r
        ldx #0
@b:     stx part
        lda reply,x
        lsr a
        lsr a
        lsr a
        lsr a
        jsr @digit
        ldx part
        lda reply,x
        and #$0F
        jsr @digit
        ldx part
        inx
        cpx #6
        beq @r
        stx part
        lda #':'
        jsr GU_PUTC
        ldx part
        bne @b
@r:     rts
@digit: cmp #10
        bcc :+
        adc #'A' - '0' - 10 - 1 ; (C set)
:       adc #'0'
        jmp GU_PUTC

; Dotted: reply's 4 bytes from X on as "a.b.c.d".
Dotted: stx part
        lda #4
        sta left
@b:     ldx part
        lda reply,x
        jsr Num
        inc part
        dec left
        beq @r
        jsr Dot
        jmp @b
@r:     rts

; SayTrim, OutTrim: Say and Out (gushtext.inc) without the spaces that set
; ifconfig's lines in.
SayTrim:
        jsr OutTrim
        jmp GU_NEWLINE
OutTrim:
        ldx #1
        stx trim
        jsr Out
        lda #0
        sta trim
        rts

; --- gush's calls, on the screen -----------------------------------------

; GU_PUTC: the character A at the pen. Destroys A, X, Y, r1-r13.
GU_PUTC:
        ldx trim
        beq @put
        cmp #' '
        beq @r
        ldx #0
        stx trim
@put:   pha
        jsr Pen
        pla
        jsr PutChar
        jmp Penned
@r:     rts
Penned: lda r11L
        sta penX
        lda r11H
        sta penX+1
        rts
Pen:    lda penX
        sta r11L
        lda penX+1
        sta r11H
        lda penY
        sta r1H
        rts

; GU_PRINT: the zero-ended text at A/Y.
GU_PRINT:
        sta text
        sty text+1
        ldy #0
@c:     sty textAt
        lda (text),y
        beq @r
        jsr GU_PUTC
        ldy textAt
        iny
        bne @c
@r:     rts

; GU_DECIMAL: the number r0 (the lines here have none above 65535).
GU_DECIMAL:
        jsr Pen
        lda #JUST_LEFT
        jsr PutDecimal
        jmp Penned

GU_NEWLINE:
        lda penY
        clc
        adc #LINE_H
        sta penY
        lda #LEFT
        bne AtX                 ; (always)

; Column: on to the values' x. AtX: to x A (doubled in 80 columns).
Column: lda #VALUES
AtX:    ldx #0
        stx penX+1
        bit wide
        bpl :+
        asl a
        rol penX+1
:       sta penX
        rts

GU_FILEENGINE:
        jmp (fe)

        .include "../cmds/gufetch.s"

        .segment "CODE"                 ; (gufetch.s ends in its BSS)

BoldT:          .byte BOLDON, 0
PlainT:         .byte PLAINTEXT, 0
NetT:           .byte "net", 0

        .segment "BSS"
wide:           .res 1          ; DOUBLE_W: 80 columns
penX:           .res 2          ; where the next character goes
penY:           .res 1
gap:            .res 1
textAt:         .res 1
trim:           .res 1          ; nonzero: spaces left out up to a character
ifCount:        .res 1
iface:          .res 1
part:           .res 1
left:           .res 1
