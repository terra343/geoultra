; Texts of the kernal's own with a number in them, and the file box's
; date (overlay modules 174, 175; docs/design/LOCALISATION.md). The text by its
; number is put together in textLine (gettext.s, under the I/O area) and
; drawn from there in one piece: a sentence is never glued on the screen,
; other languages have another order. Own code.

        .include "geos.inc"
        .include "reumap.inc"
        .include "texts.inc"
        .include "filebox.inc"

        .import GetText, OvlCall, PutString, textLine
        .import gfEnt, infoBuf
        .export TextNum, HexText

GU_DATES        = $C0EE         ; guDates (info.s): 0 12 Nov 1986, 1
                                ; 12.11.1986, 2 1986-11-12, 3 11/12/1986
CENTURY         = 80            ; a GEOS year from here on is 19yy

.if MACHINE = 64
        .segment "IOCODE"       ; (all callers have $01 = RAM_ALL; made room in
.else                           ; KCODE for graphics.s ScanGate)
        .segment "KCODE"
.endif

; TextNum: text A/X (low, high) with r0 in decimal for its %1, drawn at
; r11, baseline r1H (PutString). HexText: the same with r0 as four hex
; digits, only put into textLine, for a dialogue's DBTXTSTR (its first
; text: the next one by number replaces it). Destroy A, X, Y, r0, r2L.
TextNum:
        jsr OvlCall
        .byte 174, 0
HexText:
        jsr OvlCall
        .byte 174, 3
.if MACHINE = 64
        .export FileDate
FileDate:                       ; (its description at Date below; C128: in
        jsr OvlCall             ; filebox.s, module 160, no room here)
        .byte 175, 0
.endif

        .segment "OVL174"
        .scope Mod174

        jmp Number              ; entry 0
        jmp Hex                 ; entry 3

Number: sta number
        stx number+1
        lda r0L
        ldx r0H
        jsr Digits
        jsr Build
        lda #<textLine
        sta r0L
        lda #>textLine
        sta r0H
        jmp PutString

Hex:    sta number
        stx number+1
        ldy #0
        lda r0H
        jsr @byte
        lda r0L
        jsr @byte
        lda #0
        sta digits,y
        beq Build
@byte:  pha
        lsr
        lsr
        lsr
        lsr
        jsr @digit
        pla
        and #$0F
@digit: cmp #10
        bcc :+
        adc #'A' - '0' - 10 - 1
:       adc #'0'
        sta digits,y
        iny
        rts

; Build: textLine = text number with digits for its %1. Destroys A, X,
; Y, r0, r2L.
Build:  lda #GOT_LEN
        sta r2L
        lda #<got               ; (a buffer in the slot: below $D000)
        sta r0L
        lda #>got
        sta r0H
        lda number
        ldx number+1
        jsr GetText
        ldx #0
        ldy #0
@ch:    lda got,x
        beq @end
        cmp #'%'
        beq @num
        sta textLine,y
        iny
@next:  inx
        bne @ch
@num:   inx                     ; (its 1)
        stx at
        ldx #0
@dig:   lda digits,x
        beq @back
        sta textLine,y
        iny
        inx
        bne @dig
@back:  ldx at
        bne @next
@end:   sta textLine,y
        rts

        .include "digits.inc"

GOT_LEN         = 48            ; a text with a %1 (mktexts.py FILLED)
number:         .res 2
at:             .res 1
numL:           .res 1          ; (digits.inc)
numH:           .res 1
tmpY:           .res 1
lead:           .res 1
digit:          .res 1
digits:         .res 6
got:            .res GOT_LEN

        .endscope

        .segment "OVL175"
        .scope Mod175

        jmp Date                ; entry 0 (filebox.s FileDate)
        jmp IsNameBox           ; entry 3

; Date: gfEnt's date in the format of the user's choice (guDates) to
; infoBuf, zero-ended: the year in two digits (four in 1986-11-12). Its
; month is 1-12 (the caller checked). As the desktop's dates.s.
; Destroys A, X, Y, r0, r2L.
Date:   ldy #0
        ldx GU_DATES
        beq @word
        dex
        beq @dot
        dex
        beq @iso
        jsr Month               ; 11/12/86
        lda #'/'
        jsr Char
        jsr Day
        lda #'/'
        bne @year
@dot:   jsr Day                 ; 12.11.86
        lda #'.'
        jsr Char
        jsr Month
        lda #'.'
        bne @year
@iso:   lda #19                 ; 1986-11-12
        ldx gfEnt + E_DATE
        cpx #CENTURY
        bcs :+
        lda #20
:       jsr Two
        jsr Year
        lda #'-'
        jsr Char
        jsr Month
        lda #'-'
        jsr Char
        jsr Day
        jmp @end
@word:  lda gfEnt + E_DATE + 2  ; 12 Nov 86
        cmp #10
        bcs :+
        ora #'0'
        jsr Char
        bne @mon                ; (always: Y is not 0)
:       jsr Two
@mon:   lda #' '
        jsr Char
        sty at
        lda #MONTH_LEN
        sta r2L
        lda #<got
        sta r0L
        lda #>got
        sta r0H
        lda gfEnt + E_DATE + 1
        clc
        adc #T_MON_JAN - 1
        ldx #0
        jsr GetText
        ldy at
        ldx #0
@m:     lda got,x
        beq @sp
        jsr Char
        inx
        bne @m
@sp:    lda #' '
@year:  jsr Char
        jsr Year
@end:   lda #0
        sta infoBuf,y
        rts

Day:    lda gfEnt + E_DATE + 2
        jmp Two
Month:  lda gfEnt + E_DATE + 1
        jmp Two
Year:   lda gfEnt + E_DATE

; Two: A in two digits (its last two) to infoBuf at Y; Char: A. Y on.
; Two destroys A, X.
Two:    sec
@hun:   sbc #100
        bcs @hun
        adc #100
        ldx #'0'
        sec
@ten:   sbc #10
        bcc @one
        inx
        bne @ten
@one:   adc #10 + '0'
        pha
        txa
        jsr Char
        pla
Char:   sta infoBuf,y
        iny
        rts

MONTH_LEN       = 5             ; a month's name, four letters at most:
                                ; infoBuf's 12 bytes, "12 Sept 86"
at:             .res 1
got:            .res MONTH_LEN

; IsNameBox (entry 3, dialog.s NameBox, a dialog's box drawn): is this the box in which a
; program asks for a new document's name? It stands at the default place, has a text field,
; CANCEL and the program's own Drive button (an icon whose routine begins with lda #answer,
; the answer module 163 found, y2k.s). Then NameDraw (filebox.s) puts the drive letters and
; the folder in it (#70; the user, 2026-12-31). Seen in geoWrite 2.1 and geoPaint 2.0.
; Programs changed for MegaPatch 3 have its command 7 (x, y: its drive icons) in place of the
; Drive button, and take $88-$8B as the answer: known by that (drvAnswer is 0 then; the user's
; geoWrite, 2027-01-01).
; Destroys A, X, Y, r0-r11.
        .import drvAnswer
HAS_CANCEL      = $01
HAS_FIELD       = $02
HAS_DRIVE       = $04
DB_DRIVES       = 7             ; MegaPatch 3's (found in the programs' boxes)
IsNameBox:
        lda #0
        sta found
        tay
        lda (DBoxDesc),y
        cmp #DEF_DB_POS | 1
        bne @no
        iny
@cmd:   sty place
        lda (DBoxDesc),y
        beq @all
        cmp #DB_USR_ROUT + 1    ; (a file list with MegaPatch's flags)
        bcs @no
        tax
        lda #HAS_CANCEL
        cpx #CANCEL
        beq @has
        asl a
        cpx #DBGETSTRING
        beq @field
        asl a
        cpx #DB_DRIVES
        beq @has
        cpx #DBUSRICON
        bne @next
        iny                     ; its routine: lda #answer?
        iny
        iny
        lda (DBoxDesc),y
        sta r0L
        iny
        lda (DBoxDesc),y
        sta r0H
        ldy #6
        lda (r0),y
        sta r1L
        iny
        lda (r0),y
        sta r1H
        ldy #0
        lda (r1),y
        cmp #$A9
        bne @next
        iny
        lda (r1),y              ; (drvAnswer 0: none; DRV_HERE: no button answers that)
        beq @next
        cmp drvAnswer
        bne @next
        lda #HAS_DRIVE
@has:   ora found
        sta found
@next:  sec                     ; the next command
        lda place
        adc CmdLen-1,x
        tay
        bne @cmd                ; (always)
@no:    rts
@field: sta r2L                 ; (Y at the command: x, y follow)
        iny
        iny
        sty field
        lda r2L
        bne @has                ; (always)
@all:   lda found
        cmp #HAS_CANCEL | HAS_FIELD | HAS_DRIVE
        bne @no
        ldy field               ; the name a little higher, off the letters: in the program's own box, which
        lda (DBoxDesc),y        ; has it once and for all
        cmp #NAME_FIELD
        bne :+
        lda #NAME_FIELD_UP
        sta (DBoxDesc),y
:
        jsr OvlCall
        .byte 160, 3
CmdLen:                         ; commands 1-19: their data bytes
        .byte 2, 2, 2, 2, 2, 2, 2, 0, 0, 0, 4, 3, 4, 0, 2, 2, 2, 4, 2
place:  .byte 0
found:  .byte 0
field:  .byte 0                 ; where the field's y is in the box

        .endscope
        .assert T_MON_DEC = T_MON_JAN + 11 && T_MON_DEC < 256, error, "textnum.s: the months in lang/texts.txt"
