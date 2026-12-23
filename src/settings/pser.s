; GeoUltra Settings: the Serials page (overlay 2 with the Pointer page,
; ovl.s; docs/design/DESIGN.md "Serial number", the user's decisions of
; 2026-11-19: the full design, a tenth page). The serial number GeoUltra
; gives (SETTINGS.INI [system] serial=: none the user's own GEOS boot
; disk, found on the drives at the start; four hex digits a fixed one,
; also stored by a click on "boot disk" from the boot disk mounted, #78;
; GeoUltra's own number, SERIAL, for "GeoUltra") and the one in use now
; (GetSerialNumber);
; the bypass ([system] protection=bypass; switching it on shows the
; disclaimer); the serials per application ([serials] class=hex: the
; class only, any case), Add (asked: the class, then the number) and
; Remove; the disclaimer under them. The [serials] list takes effect at
; once on Save (settings.s Write: FE_SERIALS), the rest at the next
; start. Own design and code.

        .include "geos.inc"
        .include "engine.inc"
        .include "settings.inc"

        .import ChoiceDraw, ChoicePress, ButtonDraw, OnButton, DrawPage
        .import IniFind, IniSet, IniDel, iniSkip, dirty, NoRoom, Dialog, Plain
        .import iniBase, iniLen
        .import SbarDraw, SbarPress, sbX, sbY0, sbY1, sbTop, sbCount, sbRows
        .export Ov_SerDraw, Ov_SerPress, Ov_SerFor

GetSerialNumber = $C196         ; GEOS jump table
GetBlock        = $C1E4

        .segment "ZEROPAGE"

tp:             .res 2          ; the INI text being read
askLine:        .res 2          ; (DBVARSTR)

        .segment "OV2"

; Ov_SerDraw: the rows, the number in use, the list, the buttons, the
; disclaimer.
Ov_SerDraw:
        jsr Fixed               ; fixedVal: [system] serial='s hex, if any
        lda #<Rows
        ldx #>Rows
        jsr ChoiceDraw
        jsr InUse
        lda #<ListT
        ldx #>ListT
        ldy #LIST_HEAD
        jsr Line
        jsr ListDraw
        lda #B_ADD
        jsr BtnDraw
        lda #B_REMOVE
        jsr BtnDraw
        lda #B_DISK
        jsr BtnDraw
        ldx #0                  ; the disclaimer
:       stx at
        lda DiscLo,x
        pha
        lda DiscHi,x
        tax
        pla
        ldy at
        pha
        lda DiscY,y
        tay
        pla
        jsr Line
        ldx at
        inx
        cpx #DISC_N
        bcc :-
        rts

; Ov_SerPress: "fixed" asks for a number; the rows (the bypass switched
; on: the disclaimer once more); Add, Remove; a list row selected.
Ov_SerPress:
        jsr OnFixed
        bcs :+
        jmp AskFixed
:       jsr OnBoot
        bcs :+
        jmp BootFixed
:       lda #B_ADD
        jsr BtnOn
        bcs :+
        jmp Add
:       lda #B_REMOVE
        jsr BtnOn
        bcs :+
        jmp Remove
:       lda #B_DISK
        jsr BtnOn
        bcs :+
        jmp FromDisk
:       jsr Scroll
        bcs :+
        rts
:       jsr OnList
        bcs :+
        rts
:       jsr Bypass              ; (A: $80 when it is on)
        sta wasOn
        lda #<Rows
        ldx #>Rows
        jsr ChoicePress
        jsr Bypass
        bit wasOn
        bmi @end
        tax
        bpl @end
        lda #<DiscDlg           ; switched on: the disclaimer
        ldx #>DiscDlg
        jmp Plain
@end:   rts

; --- The serial number GeoUltra gives ------------------------------------

; Fixed: fixedVal = [system] serial='s value when it is four hex digits,
; else "-" (no option matches it then: "fixed" is not marked).
Fixed:  lda #'-'
        sta fixedVal
        lda #0
        sta fixedVal + 1
        jsr KeySerial
        jsr IniFind
        bcs @end
        cmp #4
        bne @end
        ldy #3
:       lda (r2),y
        jsr IsHex
        bcs @end
        dey
        bpl :-
        ldy #3                  ; (GeoUltra's own number: "GeoUltra", not
:       lda (r2),y              ; "fixed")
        jsr Upper
        cmp VOwn,y
        bne @fixed
        dey
        bpl :-
        rts
@fixed: ldy #3
:       lda (r2),y
        sta fixedVal,y
        dey
        bpl :-
        lda #0
        sta fixedVal + 4
@end:   rts

; OnBoot, OnFixed: C clear when the click is on the row's "boot disk"
; or "fixed" option (between A and X, as columns).
OnBoot: lda #COL1
        ldx #COL2
        bne OnCols
OnFixed:
        lda #COL2
        ldx #COL3
OnCols: sta colL
        stx colR
        lda mouseYPos
        cmp #Y0 - 9
        bcc @no
        cmp #Y0 + 3
        bcs @no
        lda mouseXPos + 1
        bne @no
        lda mouseXPos
        cmp colL
        bcc @no
        cmp colR
        bcs @no
        clc
        rts
@no:    sec
        rts

; BootFixed ("boot disk" clicked, #78): the serial of the GEOS boot disk
; on drives A-D stored as [system] serial= (shown as "fixed" then), so
; that every start uses it, whatever is mounted then; before, no key
; made the kernal read a boot disk at every cold start (mount.s
; SerialFromDisk), and a start without it gave another number. None
; mounted: a note, nothing changed.
BootFixed:
        jsr FindBoot
        bcs @none
        ldy #3
:       lda num,y
        sta input,y
        dey
        bpl :-
        lda #0
        sta input + 4
        jsr KeySerial
        lda #<input
        sta r2L
        lda #>input
        sta r2H
        jsr IniSet
        bcs @full
        jmp Changed
@full:  jmp NoRoom
@none:  lda #<NoBootDlg
        ldx #>NoBootDlg
        jmp Plain

; AskFixed: a number asked (four hex digits; the one set as the
; default), then [system] serial= it.
AskFixed:
        ldy #4
:       lda fixedVal,y
        sta input,y
        dey
        bpl :-
        lda input
        cmp #'-'
        bne :+
        lda #0
        sta input
:       lda #<AskSerT
        ldx #>AskSerT
        ldy #4
        jsr Ask
        bcs @end
        jsr Hex4                ; (not four hex digits: nothing)
        bcs @end
        jsr KeySerial
        lda #<input
        sta r2L
        lda #>input
        sta r2H
        jsr IniSet
        bcs @full
        jmp Changed
@full:  jmp NoRoom
@end:   jmp DrawPage

; InUse: "In use: XXXX" (GetSerialNumber: Settings is in no [serials]
; list, so it is the system's).
InUse:  jsr GetSerialNumber
        lda r0H
        jsr HexByte
        stx useT + 8
        sta useT + 9
        lda r0L
        jsr HexByte
        stx useT + 10
        sta useT + 11
        lda #<useT
        ldx #>useT
        ldy #Y0 + DY
        jmp Line

; Bypass: A = $80 when [system] protection=bypass, else 0.
Bypass: lda #<SSystem
        sta r0L
        lda #>SSystem
        sta r0H
        lda #<KProt
        sta r1L
        lda #>KProt
        sta r1H
        jsr IniFind
        bcs @off
        ldy #0
        lda (r2),y
        ora #$20
        cmp #'b'
        bne @off
        lda #$80
        rts
@off:   lda #0
        rts

; KeySerial: r0, r1 = [system] serial.
KeySerial:
        lda #<SSystem
        sta r0L
        lda #>SSystem
        sta r0H
        lda #<KSerial
        sta r1L
        lda #>KSerial
        sta r1H
        rts

; --- The serials per application ----------------------------------------

; ListDraw: the box and [serials]' lines ("class  hex") from line top
; on (LIST_ROWS of them), the selected one inverted, the scroll bar
; (sbar.s, #68); count = all the lines (#58: more than LIST_ROWS
; scroll). A top at or past the end (a line removed) goes a page back.
ListDraw:
        jsr ListBox
        lda #$FF
        jsr FrameRectangle
        lda #0                  ; count: all the lines
        sta count
        jsr Section
        bcs @top
:       jsr NextLine
        bcs @top
        inc count
        bne :-
@top:   lda top                 ; (top past the end: a page back)
        beq @draw
        cmp count
        bcc @draw
        sbc #LIST_ROWS
        bcs :+
        lda #0
:       sta top
        jmp @top
@draw:  jsr Bar
        jsr SbarDraw
        lda #0
        sta at
        jsr Section
        bcs @end
@line:  jsr NextLine        ; (C set: no more)
        bcs @end
        lda at
        inc at
        sec
        sbc top
        bcc @line               ; (above the shown part)
        cmp #LIST_ROWS
        bcs @end
        sta row
        jsr RowBase
        sta r1H
        lda #<shown
        sta r0L
        lda #>shown
        sta r0H
        lda #<TEXT_X
        sta r11L
        lda #>TEXT_X
        sta r11H
        jsr PutString
        lda row
        clc
        adc top
        cmp sel
        bne @line
        lda row
        jsr RowInvert
        jmp @line
@end:   rts

; Scroll: a click on the scroll bar: top moved (sbar.s), the page drawn
; again. C set: not on it.
Scroll: jsr Bar
        jsr SbarPress
        bcs @no
        lda sbTop
        sta top
        jsr DrawPage
        clc
@no:    rts

; Bar: the scroll bar's place and the list's state for sbar.s.
Bar:    lda #<LIST_R
        sta sbX
        lda #>LIST_R
        sta sbX + 1
        lda #LIST_TOP
        sta sbY0
        lda #LIST_TOP + LIST_ROWS * ROW_H + 2
        sta sbY1
        lda top
        sta sbTop
        lda count
        sta sbCount
        lda #LIST_ROWS
        sta sbRows
        rts

; Section: tp at the line after "[serials]" in the INI text. C set: none.
Section:
        lda iniBase
        sta tp
        lda iniBase + 1
        sta tp + 1
@line:  jsr AtEnd
        bcs @no
        ldy #0
        lda (tp),y
        cmp #'['
        bne @skip
        ldy #1
:       lda (tp),y
        ora #$20
        cmp SectT - 1,y
        bne @skip
        iny
        cpy #SECT_LEN + 1
        bcc :-
        lda (tp),y
        cmp #']'
        bne @skip
        jsr EndLine
        clc
        rts
@skip:  jsr EndLine
        jmp @line
@no:    sec
        rts

; NextLine: the next "class=hex" line of the section as shown (the class,
; spaces to SHOWN_COL, the value) and key (its class, zero-ended); tp
; after it. C set: the section's end ("[" or the text's end).
NextLine:
@line:  jsr AtEnd
        bcs @no
        jsr Rest                ; rest: the bytes left (255 at most)
        ldy #0
        lda (tp),y
        cmp #'['
        beq @no
        cmp #CR
        beq @blank
        cmp #LF
        beq @blank
        ldx #0                  ; the class
@cls:   cpy rest            ; (the text's end, no "=": not a line of it)
        bcs @blank
        lda (tp),y
        cmp #'='
        beq @val
        cmp #CR
        beq @blank              ; (no "=": not a line of it; CR or LF,
        cmp #LF                 ; as the kernal's parser, serials.s)
        beq @blank
        cpx #KEY_MAX
        bcs :+
        sta key,x
        sta shown,x
        inx
:       iny
        bne @cls
@val:   lda #0
        sta key,x
:       cpx #SHOWN_COL
        bcs :+
        lda #' '
        sta shown,x
        inx
        bne :-
:       iny                     ; the value
@v:     cpy rest                ; (the last line without CR or LF)
        bcs @done
        lda (tp),y
        cmp #CR
        beq @done
        cmp #LF
        beq @done
        cpx #SHOWN_MAX
        bcs :+
        sta shown,x
        inx
:       iny
        bne @v
@done:  lda #0
        sta shown,x
        jsr EndLine
        clc
        rts
@blank: jsr EndLine
        jmp @line
@no:    sec
        rts

; EndLine: tp after the line (its CR, LF or both).
EndLine:
        ldy #0
@to:    jsr AtEnd
        bcs @end
        lda (tp),y
        jsr Step
        cmp #CR
        beq @eol
        cmp #LF
        bne @to
        rts
@eol:   jsr AtEnd
        bcs @end
        lda (tp),y
        cmp #LF
        bne @end
        jsr Step
@end:   rts

; Step: tp + 1. Keeps A, Y.
Step:   inc tp
        bne :+
        inc tp + 1
:       rts

; Rest: rest = the text's bytes from tp on, 255 at most (after AtEnd:
; tmp = the text's end, C clear).
Rest:   lda tmp
        sec
        sbc tp
        sta rest
        lda tmp + 1
        sbc tp + 1
        beq :+
        lda #$FF
        sta rest
:       rts

; AtEnd: C set when tp has reached the text's end (iniBase + iniLen).
AtEnd:  lda iniBase
        clc
        adc iniLen
        sta tmp
        lda iniBase + 1
        adc iniLen + 1
        sta tmp + 1
        lda tp
        cmp tmp
        lda tp + 1
        sbc tmp + 1
        rts

; Add: the class asked, then the number; [serials] class=hex.
Add:    lda #0
        sta input
        lda #<AskClsT
        ldx #>AskClsT
        ldy #12
        jsr Ask
        bcs AddEnd
        lda input
        beq AddEnd
        ldy #12
:       lda input,y
        sta key,y
        dey
        bpl :-
        lda #<AskNumT
        ldx #>AskNumT
; AddNum: the number for the class in key asked (the question at A/X);
; [serials] class=number.
AddNum: pha
        lda #0
        sta input
        pla
        ldy #4
        jsr Ask
        bcs @end
        jsr Hex4
        bcs @end
        jsr KeyApp
        lda #<input
        sta r2L
        lda #>input
        sta r2H
        jsr IniSet
        bcs @full
        jmp Changed
@full:  jmp NoRoom
@end:
AddEnd: jmp DrawPage

; Remove: the selected line taken out.
Remove: lda sel
        cmp count
        bcs @end
        jsr Section             ; key = its class
        bcs @end
        ldx #$FF
        stx at
:       inc at
        jsr NextLine
        bcs @end
        lda at
        cmp sel
        bne :-
        jsr KeyApp
        jsr IniDel
        lda #$FF
        sta sel
        jmp Changed
@end:   rts

; FromDisk (step S4): the serial of a GEOS boot disk on drives A-D (the
; first with GEOS 2.0's GEOBOOT, read as the kernal reads it at the cold
; start: mount.s SerialFromDisk, its file's 83rd block at offset 183),
; then the class asked: [serials] class=that number. None: a note.
FromDisk:
        jsr FindBoot
        bcc @found
        lda #<NoBootDlg
        ldx #>NoBootDlg
        jmp Plain
@found: lda drv                 ; the question names the drive and number
        clc
        adc #'A' - 8
        sta askDrv
        ldy #3
:       lda num,y
        sta askNum,y
        dey
        bpl :-
        jmp AskClass

; FindBoot (FromDisk, BootFixed): the first drive A-D with GEOS 2.0's
; GEOBOOT: C clear, drv, found and num (its four hex digits); C set when
; there is none. Settings' own drive current again either way.
FindBoot:
        lda curDrive
        sta home
        ldx #8
@drive: stx drv
        lda driveType - 8,x
        beq @next
        txa
        jsr SetDevice
        jsr OpenDisk
        txa
        bne @next
        jsr BootSerial
        bcc @found
@next:  ldx drv
        inx
        cpx #12
        bcc @drive
        jsr Home                ; none
        sec
        rts
@found: jsr Home
        lda found + 1           ; num: its four digits
        jsr HexByte
        stx num
        sta num + 1
        lda found
        jsr HexByte
        stx num + 2
        sta num + 3
        clc
        rts

; AskClass (FromDisk): the class asked, [serials] class=num.
AskClass:
        lda #0
        sta input
        lda #<AskDiskT
        ldx #>AskDiskT
        ldy #12
        jsr Ask
        bcs @end
        ldy #12
:       lda input,y
        sta key,y
        dey
        bpl :-
        ldy #3
:       lda num,y
        sta input,y
        dey
        bpl :-
        lda #0
        sta input + 4
        jsr KeyApp
        lda #<input
        sta r2L
        lda #>input
        sta r2H
        jsr IniSet
        bcs @full
        jmp Changed
@full:  jmp NoRoom
@end:   jmp DrawPage

; Home: Settings' own drive current and open again.
Home:   lda home
        jsr SetDevice
        jmp OpenDisk

; BootSerial: C clear and found = the serial when the open disk has GEOS
; 2.0's GEOBOOT ("GeoBoot     V1.0") with a number at block 82's 183.
BootSerial:
        lda #<BootName
        sta r6L
        lda #>BootName
        sta r6H
        jsr FindFile
        txa
        bne @no
        lda #<dirEntryBuf
        sta r9L
        lda #>dirEntryBuf
        sta r9H
        jsr GetFHdrInfo         ; (r1: the first data block)
        txa
        bne @no
        ldx #15
:       lda fileHeader + O_GHFNAME,x
        cmp BootPerm,x
        bne @no
        dex
        bpl :-
        lda #82
        sta walk
@block: lda #<diskBlkBuf
        sta r4L
        lda #>diskBlkBuf
        sta r4H
        jsr GetBlock
        txa
        bne @no
        lda walk
        beq @got
        dec walk
        lda diskBlkBuf          ; (shorter than that: not this one)
        beq @no
        sta r1L
        lda diskBlkBuf + 1
        sta r1H
        jmp @block
@got:   lda diskBlkBuf + 183
        sta found
        lda diskBlkBuf + 184
        sta found + 1
        ora found
        beq @no
        clc
        rts
@no:    sec
        rts

; Ov_SerFor (settings.s Start, started by the desktop for an application
; that refused its serial number; dataFileName its class): the number
; asked for that class, then [serials] class=number.
Ov_SerFor:
        ldy #12
:       lda dataFileName,y
        sta key,y
        dey
        bpl :-
        ldy #12                 ; (taskName's padding spaces off)
:       lda #0
        sta key,y
        dey
        bmi :+
        lda key,y
        cmp #' '
        beq :-
:       ldy #0                  ; a class that is none (empty, or not
        lda key                 ; printable: leftovers, #87) never becomes
        beq @none               ; a key of SETTINGS.INI (#92)
@char:  lda key,y
        beq @good
        cmp #' '
        bcc @none
        cmp #$7F
        bcs @none
        iny
        bne @char
@none:  rts                     ; (the page is drawn: nothing asked)
@good:  ldx #0                  ; "Serial for <class> (4 hex):"
:       lda ForT,x
        sta forText,x
        beq :+
        inx
        bne :-
:       ldy #0
:       lda key,y
        beq :+
        sta forText,x
        inx
        iny
        bne :-
:       ldy #0
:       lda ForEnd,y
        sta forText,x
        beq :+
        inx
        iny
        bne :-
:       lda #<forText
        ldx #>forText
        jmp AddNum

; KeyApp: r0, r1 = [serials] key.
KeyApp: lda #<SSerials
        sta r0L
        lda #>SSerials
        sta r0H
        lda #<key
        sta r1L
        lda #>key
        sta r1H
        rts

; OnList: a click on a list row selects it (again: not); C set when the
; click was not in the list.
OnList: jsr ListBox
        lda mouseYPos
        cmp r2L
        bcc @no
        cmp r2H
        bcs @no
        lda mouseXPos + 1
        bne @no
        lda mouseXPos
        cmp #LIST_X
        bcc @no
        cmp #LIST_R
        bcs @no
        lda mouseYPos
        sec
        sbc #LIST_TOP + 1
        ldx #0
@div:   cmp #ROW_H
        bcc :+
        sbc #ROW_H
        inx
        bne @div
:       txa                     ; (the line: row + top)
        clc
        adc top
        tax
        cpx count
        bcs @end
        cpx sel
        bne :+
        ldx #$FF
:       stx sel
        jsr DrawPage
@end:   clc
        rts
@no:    sec
        rts

; --- Shared --------------------------------------------------------------

; Ask: the question at A/X, the answer in input (Y characters at most,
; its start already there). C clear: OK or RETURN with an answer.
Ask:    sta askLine
        stx askLine + 1
        sty askLen
        lda #<input
        sta r5L
        lda #>input
        sta r5H
        lda askLen
        sta AskMax
        lda #<AskDlg
        sta r0L
        lda #>AskDlg
        sta r0H
        jsr Dialog
        lda r0L
        cmp #DBGETSTRING        ; (RETURN ends it as OK)
        beq @ok
        cmp #OK
        bne @no
@ok:    lda input
        beq @no
        clc
        rts
@no:    sec
        rts

; Hex4: C clear when input is four hex digits (written in upper case).
Hex4:   ldy #0
:       lda input,y
        jsr IsHex
        bcs @no
        jsr Upper
        sta input,y
        iny
        cpy #4
        bcc :-
        lda input,y
        bne @no
        clc
        rts
@no:    sec
        rts

; IsHex: C clear when A is a hex digit (any case). Keeps A, Y.
IsHex:  pha
        jsr Upper
        cmp #'0'
        bcc @no
        cmp #'9' + 1
        bcc @yes
        cmp #'A'
        bcc @no
        cmp #'F' + 1
        bcs @no
@yes:   pla
        clc
        rts
@no:    pla
        sec
        rts

; Upper: A in upper case (ASCII letters).
Upper:  cmp #'a'
        bcc :+
        cmp #'z' + 1
        bcs :+
        and #$DF
:       rts

; HexByte: A as two hex digits: X the first, A the second.
HexByte:
        pha
        lsr a
        lsr a
        lsr a
        lsr a
        jsr Digit
        tax
        pla
        and #$0F
Digit:  cmp #10
        bcc :+
        adc #'A' - 10 - 1
        rts
:       ora #'0'
        rts

; Changed: dirty, the page drawn again.
Changed:
        lda #$80
        sta dirty
        lda #0
        sta iniSkip
        jmp DrawPage

; ListBox: r2-r4 = the list's box.
ListBox:
        lda #LIST_TOP
        sta r2L
        lda #LIST_TOP + LIST_ROWS * ROW_H + 2
        sta r2H
        lda #<LIST_X
        sta r3L
        lda #>LIST_X
        sta r3H
        lda #<LIST_R
        sta r4L
        lda #>LIST_R
        sta r4H
        rts

; RowBase: A = row A's baseline.
RowBase:
        tax
        lda #LIST_TOP + ROW_H - 2
@m:     dex
        bmi @end
        clc
        adc #ROW_H
        bne @m
@end:   rts

; RowInvert: row A inverted.
RowInvert:
        jsr RowBase
        sec
        sbc #ROW_H - 3
        sta r2L
        clc
        adc #ROW_H - 1
        sta r2H
        lda #<(LIST_X + 1)
        sta r3L
        lda #>(LIST_X + 1)
        sta r3H
        lda #<(LIST_R - 1)
        sta r4L
        lda #>(LIST_R - 1)
        sta r4H
        jmp InvertRectangle

; BtnDraw, BtnOn: button A: drawn; C clear when the pointer is on it.
BtnDraw:
        jsr BtnAt
        jmp ButtonDraw
BtnOn:  jsr BtnAt
        jmp OnButton
BtnAt:  asl a                   ; (records of 6 bytes)
        sta tmp
        asl a
        adc tmp
        clc
        adc #<BtnDefs
        tay
        lda #>BtnDefs
        adc #0
        tax
        tya
        rts

; Line: the text at A/X at NOTE_X, baseline Y.
Line:   sty r1H
        sta r0L
        stx r0H
        lda #<NOTE_X
        sta r11L
        lda #>NOTE_X
        sta r11H
        jmp PutString

; --- data

Y0              = PAGE_TOP + 20 ; the rows' baselines (as the Printing page)
DY              = 14
COL1            = 132
COL2            = 196
COL3            = 240
NOTE_X          = PAGE_LEFT + 2
LIST_HEAD       = Y0 + 3 * DY + 4
LIST_X          = PAGE_LEFT + 2
LIST_R          = 244            ; (252 until #58; the scroll bar from here, #68)
LIST_TOP        = LIST_HEAD + 3
ROW_H           = 11
LIST_ROWS       = 5
TEXT_X          = LIST_X + 4
SHOWN_COL       = 14            ; the value's column in a row
SHOWN_MAX       = 24
KEY_MAX         = 16
BTN_X           = 258            ; (where it was before #58)
B_ADD           = 0
B_REMOVE        = 1
B_DISK          = 2
DISC_Y          = LIST_TOP + LIST_ROWS * ROW_H + 12
DISC_N          = 2
        .assert LIST_R + 9 < BTN_X, error, "pser.s: the scroll bar runs into the buttons"
        .assert DISC_Y + 10 <= PAGE_BOTTOM, error, "pser.s: the disclaimer below the page"

Rows:   .byte 1                         ; (the bypass: the Compatibility
        .byte Y0                        ; page since 2026-12-10) the serial
        .word LSerial, SSystem, KSerial
        .byte 3, 0
        .word COL1, TBoot, 0
        .word COL2, TFixed, fixedVal
        .word COL3, TOwn, VOwn
BtnDefs:
        .word BTN_X
        .byte LIST_TOP + 1, 56
        .word AddB
        .word BTN_X
        .byte LIST_TOP + 17, 56
        .word RemoveB
        .word BTN_X
        .byte LIST_TOP + 33, 56
        .word DiskB

DiscLo: .byte <Disc1, <Disc2
DiscHi: .byte >Disc1, >Disc2
DiscY:  .byte DISC_Y, DISC_Y + 10
Disc1:  .byte "For applications you own a licensed copy of.", 0
Disc2:  .byte "GEOS is under copyright: your responsibility.", 0
DiscDlg:                        ; (DESIGN.md's wording, the user's of
        .byte DEF_DB_POS | 1    ; 2026-10-29; four lines that fit the box)
        .byte DBTXTSTR, TXT_LN_X, 16
        .word DiscA
        .byte DBTXTSTR, TXT_LN_X, 28
        .word DiscB
        .byte DBTXTSTR, TXT_LN_X, 40
        .word DiscC
        .byte DBTXTSTR, TXT_LN_X, 52
        .word DiscD
        .byte OK, DBI_X_2, DBI_Y_2
        .byte 0
DiscA:  .byte "For applications you own a", 0
DiscB:  .byte "licensed copy of. GEOS software", 0
DiscC:  .byte "is still under copyright; use is", 0
DiscD:  .byte "your own responsibility.", 0
AskDlg: .byte DEF_DB_POS | 1
        .byte DBVARSTR, TXT_LN_X, TXT_LN_1_Y + 6, askLine
        .byte DBGETSTRING, TXT_LN_X, TXT_LN_2_Y, r5
AskMax: .byte 12
        .byte OK, 1, DBI_Y_2
        .byte CANCEL, DBI_X_2, DBI_Y_2
        .byte 0

ListT:          .byte BOLDON, "Per application", PLAINTEXT, 0
LSerial:        .byte "Serial", 0
TBoot:          .byte "boot disk", 0
TFixed:         .byte "fixed", 0
TOwn:           .byte "GeoUltra", 0
VOwn:           .byte .sprintf("%04X", SERIAL), 0      ; (GeoUltra's own, written
                                ; as a fixed number: the kernal needs no key)
SSystem:        .byte "system", 0
SSerials:       .byte "serials", 0
SectT:          .byte "serials"
SECT_LEN        = * - SectT
KSerial:        .byte "serial", 0
KProt:          .byte "protection", 0
AddB:           .byte "add", 0
DiskB:          .byte "from disk", 0
BootName:       .byte "GEOBOOT", 0
BootPerm:       .byte "GeoBoot     V1.0"
AskDiskT:       .byte BOLDON, "Serial "
askNum:         .byte "XXXX from drive "
askDrv:         .byte "A; class:", PLAINTEXT, 0
NoBootDlg:      .byte DEF_DB_POS | 1
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_1_Y + 6
                .word NoBoot1
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_2_Y + 6
                .word NoBoot2
                .byte OK, DBI_X_2, DBI_Y_2
                .byte 0
NoBoot1:        .byte BOLDON, "No GEOS boot disk", PLAINTEXT, 0
NoBoot2:        .byte "(GEOBOOT) on drives A-D.", 0
RemoveB:        .byte "remove", 0
AskSerT:        .byte BOLDON, "Serial number (4 hex digits):", PLAINTEXT, 0
AskClsT:        .byte BOLDON, "The application's class:", PLAINTEXT, 0
AskNumT:        .byte BOLDON, "Its serial (4 hex digits):", PLAINTEXT, 0
ForT:           .byte BOLDON, "Serial for ", 0
ForEnd:         .byte " (4 hex):", PLAINTEXT, 0
forText:        .res 40
useT:           .byte "In use: XXXX (the rows: at the next start)", 0

sel:            .byte $FF
count:          .byte 0
top:            .byte 0         ; the list's first line shown
row:            .byte 0         ; (ListDraw: the row drawn)
at:             .byte 0
tmp:            .res 2
rest:           .byte 0         ; NextLine: bytes left in the text
wasOn:          .byte 0
askLen:         .byte 0
home:           .byte 8
drv:            .byte 8
walk:           .byte 0
found:          .res 2
num:            .res 4
colL:           .res 1          ; (OnCols: the option's columns)
colR:           .res 1
fixedVal:       .res 6
input:          .res 18
key:            .res KEY_MAX + 1
shown:          .res SHOWN_MAX + 2
