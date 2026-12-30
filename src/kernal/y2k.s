; The year 2000 for Berkeley's programs, in memory (issue #10). GEOS keeps
; the year in two digits (year, $8516: 26 for 2026); Berkeley's programs
; turn it into four with a fixed century:
;
;       lda year / clc / adc #$6C / sta zp / lda #$07 / adc #0
;
; ($076C, 1900), so geoPublish's "Created ... on" date said 1926. Werner
; Weicht's Y2K patches (1999) change that constant on disk to $07D0
; (2000); GeoUltra changes it in memory when such a program loads, so an
; unpatched copy prints the right year and the disk stays as it is.
; Credit: the pattern and the programs that use it are from Werner
; Weicht's Y2K patch notes (Y2K_Patch.doc, "Technicalyties", in his
; Y2KPATUS.ZIP, https://wweicht.hier-im-netz.de/); Bruce Thomas pointed us
; to them. No code of the patches is used: GeoUltra searches for the
; sequence itself. SETTINGS.INI [system] y2k=off switches it all off
; (mount.s reads it at the start).
;
; While a listed program runs (its class name, LdApplic: Y2kApp, module
; 134), every ReadFile (its own load, the overlays it reads with
; PointRecord and ReadFile, as geoPublish and geoWrite do) scans what it
; loaded (Y2kScan). Other programs pay nothing.
;
; DeskPack's Calendar (a desk accessory) keeps the century as two digit
; bytes, 1 and 9, at a different place in each version: Y2kDa (LdDeskAcc)
; changes them to 2 and 0 for the versions it knows, and only when every
; original byte is where it should be. Version 1.2: the two bytes after
; its jump table at $0406 (Werner Weicht's Calendar-Patch changes the
; same two bytes on disk); version 1.0: the immediate operands of its
; lda #1 / lda #9 at $067A and $067F (found here).

        .include "geos.inc"

        .export LoadScan, Y2kApp, Y2kDa, y2kOn, y2kFrom, y2kOff
        .export GuNext, GuName, drvPick, drvAnswer, drvKeep, drvTog
        .import OvlCall

O_GHCLASS       = $4D           ; the header's class name (permanent name)
CLASS_LEN       = 8             ; the characters compared

        .segment "DATA"

y2kOn:          .byte 0         ; $80: the running program is listed (its
                                ; century); $40: listed for its drives
y2kFrom:        .word 0         ; ReadFile's buffer at its start
y2kOff:         .byte 0         ; $80: SETTINGS.INI [system] y2k=off (mount.s)

        .segment SEG_INFO

; LoadScan (ReadFile while y2kOn, Y2kApp): what was just loaded
; (y2kFrom..r7) scanned for the century and the drive switch (module 163).
; Destroys A, Y, r4, r5.
LoadScan:
        jsr OvlCall
.if MACHINE = 128
        .byte 181, 0            ; (flip128.s, then 163)
.else
        .byte 163, 0
.endif

; The drives of the programs listed in DrvClasses (issue #62; the user's
; decisions 2026-12-16): Berkeley's programs switch their document drive
; with ldx var / inx / cpx #9 / beq +2 / ldx #8 / stx var (A <-> B only;
; geoWrite 2.1's swapDrive, mist64/geowrite; found in geoPaint, geoCalc,
; geoFile, geoChart, geoMerge, English and German). Module 163 puts
; jsr GuNext and four nop in place of inx .. ldx #8, so the drive comes
; from here: the one a file box letter picked (drvPick), else the next
; drive that exists, A to D and round. The program's own Drive answer
; (its cmp #answer / bne / jsr switch) goes to drvAnswer: module 87 draws
; the letters for it and a letter ends the box with that answer.
drvPick:        .byte 0         ; the drive a letter picked (8-11), or 0
drvAnswer:      .byte 0         ; the running program's Drive answer, or 0
drvKeep:        .byte 0         ; drvAnswer while a desk accessory runs
drvTog:         .word 0         ; the switch routine's address (module 163)

; GuNext (called from the program's switch routine): X = the drive now;
; returns X = drvPick when a letter picked one (then cleared), else the
; next drive with a type, 8-11 and round. A and the flags of the caller's
; next stx are not relied on; A kept.
GuNext: pha
        lda drvPick
        beq @step
        tax
        lda #0
        sta drvPick
        pla
        rts
@step:  inx
        cpx #12
        bcc :+
        ldx #8
:       lda driveType-8,x
        beq @step
        pla
        rts

; GuName (in place of the programs' cmp #8 / beq / r0 = DrBCurDkNm, which
; shows B's disk name for any drive but A): A = the drive (8-11); r0 =
; its disk name (DrA-DrDCurDkNm). Destroys A, Y (the programs' ldy #0
; follows).
GuName: and #3
        tay
        lda NameLo,y
        sta r0L
        lda NameHi,y
        sta r0H
        rts
NameLo: .byte <DrACurDkNm, <DrBCurDkNm, <DrCCurDkNm, <DrDCurDkNm
NameHi: .byte >DrACurDkNm, >DrBCurDkNm, >DrCCurDkNm, >DrDCurDkNm

; Y2kApp (LdApplic, after LdFile; fileHeader = the program's header):
; y2kOn when its class name is listed, and its first part (y2kFrom..r7,
; just loaded) scanned. In module 134 (once per program start); then module
; 150: geoBASIC, a document's folder (docfold.s OvAtStart).
Y2kApp:
        jsr OvlCall
        .byte 134, 0

; Y2kDa (LdDeskAcc, after its ReadFile; fileHeader = its header): the
; century of the known desk accessory versions (module 134), and the drive
; letters of Photo and Text Manager (module 150, docfold.s DaDrives).
Y2kDa:
        jsr OvlCall
        .byte 134, 3

        .segment "OVL134"

        jmp AppLoaded
        jsr OvY2kDa             ; entry 3 (Y2kDa)
        jsr OvlCall             ; (drive letters: docfold.s; no return here)
        .byte 150, 9

; AppLoaded (Y2kApp's entry: once per program start, after its load):
; the century, then a document's folder made current (docfold.s, module
; 150, issue #47). Destroys A, X, Y, r0-r5.
AppLoaded:
        jsr OvY2kApp
        jsr AtStart
        rts
AtStart:                        ; (a stub here: the return goes to the
        jsr OvlCall             ; caller, back in this module)
        .byte 150, 3

OvY2kApp:
        lda #0
        sta y2kOn
        bit y2kOff              ; (switched off: no century)
        bmi @none
        ldx #0                  ; the list's entry
@class: stx entry
        lda Classes,x
        beq @none               ; (the list's end)
        ldy #0
@char:  lda Classes,x
        cmp fileHeader + O_GHCLASS,y
        bne @skip
        inx
        iny
        cpy #CLASS_LEN
        bne @char
        lda #$80                ; listed
        sta y2kOn
        bne @drv                ; (always)
@skip:  lda entry               ; the next entry
        clc
        adc #CLASS_LEN
        tax
        bne @class
@none:
@drv:   lda #0                  ; the drives: a new program, nothing
        sta drvPick             ; found yet
        sta drvAnswer
        sta drvKeep
        sta drvTog+1
        ldx #0
@dcls:  stx entry
        lda DrvClasses,x
        beq @scan
        ldy #0
@dch:   lda DrvClasses,x
        cmp fileHeader + O_GHCLASS,y
        bne @dskip
        inx
        iny
        cpy #CLASS_LEN
        bne @dch
        lda y2kOn
        ora #$40
        sta y2kOn
        bne @scan
@dskip: lda entry
        clc
        adc #CLASS_LEN
        tax
        bne @dcls
@scan:  lda y2kOn               ; listed: its first part scanned
        beq :+
        jmp LoadScan
:       rts

entry:  .byte 0

; OvY2kDa: the desk accessory's class name against each DaTable entry (all
; 16 characters); for the one that matches, first every row checked (its
; original byte), then all written. Destroys A, X, Y, r4.
OvY2kDa:
        bit y2kOff              ; (switched off: nothing)
        bmi @none
        lda #<DaTable
        sta r4L
        lda #>DaTable
        sta r4H
@entry: ldy #0
        lda (r4),y
        beq @none               ; (the table's end)
@class: lda (r4),y
        cmp fileHeader + O_GHCLASS,y
        bne @next
        iny
        cpy #16
        bne @class
        lda (r4),y              ; its rows
        sta rows
        lda #0                  ; check, then write
        sta pass
@pass:  ldx #0                  ; (the rows follow the count: 17 on)
        ldy #17
@row:   lda (r4),y              ; r5 = the row's address
        sta r5L
        iny
        lda (r4),y
        sta r5H
        iny
        sty at
        lda (r4),y              ; the original byte
        ldy #0
        bit pass
        bmi @put
        cmp (r5),y
        bne @none               ; another version: nothing changed
        beq @on
@put:   ldy at
        iny
        lda (r4),y              ; the new byte
        ldy #0
        sta (r5),y
@on:    ldy at
        iny
        iny
        inx
        cpx rows
        bne @row
        bit pass
        bmi @none
        lda #$80
        sta pass
        bne @pass
@next:  clc                     ; the next entry: 16 + 1 + 4 * rows
        ldy #16
        lda (r4),y
        asl a
        asl a
        adc #17
        adc r4L
        sta r4L
        bcc @entry
        inc r4H
        bne @entry
@none:  rts

rows:   .byte 0
pass:   .byte 0
at:     .byte 0

; The known desk accessory versions: class name (16 characters), row
; count, rows of (address, original byte, new byte).
DaTable:
        .byte "Calendar I  V1.2", 2
        .word $0406
        .byte $01, $02
        .word $0407
        .byte $09, $00
        .byte "Calendar I  V1.0", 2
        .word $067A
        .byte $01, $02
        .word $067F
        .byte $09, $00
        .byte 0

; The programs whose century Werner Weicht's patches change (geoWrite 2.1,
; geoMerge 2.1, geoPublish; GeosLQ's class name is not known here) and the
; geoLaser programs with the same code (geoLaser 2.1, geoPubLaser 1.0;
; Bruce Thomas's question, 2026-12-02), by the first CLASS_LEN characters
; of their class name.
Classes:
        .byte "geoWrite"
        .byte "GEOMERGE"
        .byte "geoPubli"
        .byte "GEOLASER"
        .byte "GEOPUBLA"
        .byte "PALGEOLA"        ; (the German geoLaser and geoPubLaser)
        .byte "PALPUBLA"
        .byte 0

; The programs whose drive switch module 163 changes (issue #62), by the
; first CLASS_LEN characters of their class name: geoWrite 2.x, geoPaint
; 2.x, geoCalc, geoFile, geoChart, geoMerge, geoSpell 1.1 (English and
; German; geoSpell added after the user's hand test of 2026-12-18: the
; same switch in both its parts, Drive answer 23), geoPublish 1.0 (the
; user, 2026-12-25: in its overlay record 1, read again for each box; 23).
DrvClasses:
        .byte "geoWrite"
        .byte "geoPaint"
        .byte "geoCalc "
        .byte "GEOFILE "
        .byte "GEOCHART"
        .byte "GEOMERGE"
        .byte "GEOSPELL"
        .byte "geoPubli"
        .byte 0

; --- Module 163: what a listed program loaded, scanned (LoadScan) ---------

        .segment "OVL163"
.scope M163

        jmp OvLoadScan          ; entry 0

; OvLoadScan: y2kFrom..r7 scanned: with y2kOn bit 7 every lda year /
; clc / adc #$6C followed by lda #$07 (9 bytes on) gets adc #$D0 (the
; year 2000 + year; the century, issue #10); with bit 6 the program's
; "next drive" code (Switch: Berkeley's and Weicht's forms) becomes jsr
; GuNext, Weicht's drive count before it is skipped (Count), the routine's
; address is kept in drvTog, and a cmp #answer / bne / jsr drvTog gives
; drvAnswer. A second pass when the routine was found but its caller
; came before it (Weicht-patched geoWrite V2.2); what is patched does not match
; again. Destroys A, X, Y, r4, r5.
OvLoadScan:
        lda #1                  ; (a second pass at most)
        sta scans
@scan:  lda y2kFrom
        sta r4L
        lda y2kFrom+1
        sta r4H
@loop:  lda r4L                 ; r4 < r7?
        cmp r7L
        lda r4H
        sbc r7H
        bcs @end
        ldy #0
        lda (r4),y
        cmp #$AD
        bne :+
        bit y2kOn
        bpl @next
        jsr Year
        jmp @next
:       bit y2kOn               ; (the rest: drives only)
        bvc @next
        cmp #$E8
        bne :+
        jsr Switch
        jmp @next
:       cmp #$A9
        bne :+
        jsr Count
        jmp @next
:       cmp #$C9
        bne @next
        jsr Caller
@next:  inc r4L
        bne @loop
        inc r4H
        bne @loop
@end:   lda drvTog+1            ; a routine without its answer: once more
        beq @done
        lda drvAnswer
        bne @done
        dec scans
        bpl @scan
@done:  rts

scans:  .byte 0
form:   .byte 0
base:   .byte 0

; Year: at r4 lda year / clc / adc #$6C, lda #$07 9 bytes on: adc #$D0.
Year:   ldx #YearEnd - Pats
        ldy #9
        jsr Match
        bne @no
        ldy #5
        lda #$D0
        sta (r4),y
@no:    rts

; Match: the bytes at r4 against a pattern, from its last byte back: X = that
; byte's place in Pats, Y = its length - 1 (a 0 in it matches any byte). Z set
; and Y = 0: they match. Destroys A, X, Y.
Match:  lda Pats,x
        beq @any
        cmp (r4),y
        bne @no
@any:   dex
        dey
        bpl Match
        iny                     ; (Y = 0, Z set)
@no:    rts

; PutJsr: at r4 jsr (A low, X high), nops to the byte `base`. Destroys A, Y.
PutJsr: ldy #1
        sta (r4),y
        iny
        txa
        sta (r4),y
        ldy #0
        lda #$20
        sta (r4),y
        ldy #2
        lda #$EA
@nop:   iny
        sta (r4),y
        cpy base
        bne @nop
        rts

Pats:
        .byte $AD, <year, >year, $18, $69, $6C, 0, 0, 0, $07  ; Year
YearEnd = * - 1
        .byte $A9, $0B, $8D, 0, 0, $A2, $03, $BD, <driveType, >driveType ; Count
        .byte $D0, $06, $CE, 0, 0, $CA, $D0, $F5
CountEnd = * - 1
        .byte $C9, $08, $F0, $08, $A9, >DrBCurDkNm, $85, r0H    ; Caller
        .byte $A9, <DrBCurDkNm, $85, r0L
NameEnd = * - 1
        .byte $C9, $08, $D0, $03, $4C, 0, 0, $A9, >DrBCurDkNm     ; (geoPublish)
PubEnd = * - 1
        .byte $E8, $E0, $09, $F0, $02, $A2, $08                 ; Switch
Sw0End = * - 1
        .byte $E8, $E0, $0C, $D0, $02, $A2, $08, $BD, <(driveType - 8)
        .byte >(driveType - 8), $F0, $F4
Sw1End = * - 1
        .byte $E8, $E0, 0, $F0, $04, $90, $02, $A2, $08
Sw2End = * - 1

; Switch: at r4 one of three forms of "the next drive after X", replaced
; by jsr GuNext and nops (in Pats; a 0 there matches any byte):
; 0. Berkeley's: inx / cpx #9 / beq +2 / ldx #8;
; 1. Weicht-patched geoWrite V2.2 (4 Lfw fuer GEOS): inx / cpx #12 / bne +2 /
;    ldx #8 / lda driveType - 8,x / beq back (drives without an image
;    skipped);
; 2. Weicht's other patched programs: inx / cpx #n / beq +4 / bcc +2 / ldx #8,
;    n the last drive + 1, written there by their drive count (Count).
; Forms 0 and 1 after ldx zp (r4 - 2: $A6) or ldx abs (r4 - 3: $AE):
; drvTog = the ldx. Form 2 only 18 to 27 bytes after the count that
; Count found (drvTog, the routine's start).
Switch: ldx #SW_FORMS - 1
@form:  stx form
        ldy SwLen,x
        lda SwEnd,x
        tax
        jsr Match
        bne @other
        ldx form                ; found: which form
        cpx #2
        beq @count
        sec                     ; r5 = r4 - 3
        lda r4L
        sbc #3
        sta r5L
        lda r4H
        sbc #0
        sta r5H
        ldy #1                  ; ldx zp at r4 - 2
        lda (r5),y
        cmp #$A6
        beq @zp
        dey                     ; ldx abs at r4 - 3
        lda (r5),y
        cmp #$AE
        bne @no
        beq @at                 ; (Y = 0: the ldx at r5)
@zp:    inc r5L                 ; (the ldx at r5 + 1)
        bne @at
        inc r5H
@at:    lda r5L
        sta drvTog
        lda r5H
        sta drvTog+1
        jmp @patch
@count: lda drvTog+1            ; 18-27 bytes after Count's routine start
        beq @no
        sec
        lda r4L
        sbc drvTog
        tay
        lda r4H
        sbc drvTog+1
        bne @no
        cpy #COUNT_LEN
        bcc @no
        cpy #COUNT_LEN + 10
        bcs @no
@patch: ldx form
        ldy SwLen,x
        sty base                ; (the form's last byte)
        lda #<GuNext
        ldx #>GuNext
        jmp PutJsr
@other: ldx form
        dex
        bmi @no
        jmp @form
@no:    rts

SwEnd:  .byte Sw0End - Pats, Sw1End - Pats, Sw2End - Pats
SwLen:  .byte 7 - 1, 12 - 1, 9 - 1      ; (their lengths - 1)
SW_FORMS = 3

; Count: at r4 Weicht's drive count before his "next drive" (form 2):
; lda #11 / sta n / ldx #3 / lda driveType,x / bne +6 / dec n / dex /
; bne back, n the cpx operand there (in Pats). Becomes a
; jmp past it (n stays: GuNext steps instead); drvTog = r4, the
; routine's start, which the program's Drive answer calls.
Count:  ldx #CountEnd - Pats
        ldy #COUNT_LEN - 1
        jsr Match
        bne @no
        lda r4L                 ; (n not compared: the pattern with
        sta drvTog              ; driveType in it is specific enough)
        clc
        adc #COUNT_LEN
        tax
        lda r4H
        sta drvTog+1
        adc #0
        ldy #2                  ; jmp r4 + COUNT_LEN
        sta (r4),y
        dey
        txa
        sta (r4),y
        dey
        lda #$4C
        sta (r4),y
@no:    rts

COUNT_LEN = 18

; Caller: at r4 cmp #8 / beq +8 / r0 = DrBCurDkNm (the disk name of A or
; B): jsr GuName, nop x 9. Else cmp #answer / bne / jsr drvTog (a switch
; found before; the jsr may go up to 8 bytes before it, to code that picks
; the drive variable first): drvAnswer = answer.
Caller: ldx #NameEnd - Pats
        ldy #11
        sty base                ; (the last byte to fill)
        jsr Match
        beq @put
        ldx #PubEnd - Pats      ; geoPublish's publication drive: cmp #8 /
        ldy #8                  ; bne +3 / jmp end / r0 = DrBCurDkNm / jmp end
        jsr Match
        bne @answer
        lda #14
        sta base
@put:   lda #<GuName
        ldx #>GuName
        jmp PutJsr
@answer:
        lda drvTog+1
        beq @no
        ldy #2
        lda (r4),y
        cmp #$D0
        bne @no
        ldy #4
        lda (r4),y
        cmp #$20
        bne @no
        iny                     ; the jsr to drvTog or up to 8 bytes before
        lda drvTog              ; it in its page (geoMerge 2.1: ldx doc /
        sbc (r4),y              ; lda $DA / bne +2 / ldx $9B first; the
        cmp #9                  ; user's hand test of 2026-12-18; C set
        bcs @no                 ; by the cmp #$20 above)
        iny
        lda (r4),y
        cmp drvTog+1
        bne @no
        ldy #1
        lda (r4),y
        sta drvAnswer
@no:    rts

.endscope
