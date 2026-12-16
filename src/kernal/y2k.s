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
        .export GuNext, GuName, drvPick, drvAnswer, drvKeep
        .import OvlCall

O_GHCLASS       = $4D           ; the header's class name (permanent name)
CLASS_LEN       = 8             ; the characters compared

        .segment "DATA"

y2kOn:          .byte 0         ; $80: the running program is listed (its
                                ; century); $40: listed for its drives
y2kFrom:        .word 0         ; ReadFile's buffer at its start
y2kOff:         .byte 0         ; $80: SETTINGS.INI [system] y2k=off (mount.s)

        .segment "CODE"

; LoadScan (ReadFile while y2kOn, Y2kApp): what was just loaded
; (y2kFrom..r7) scanned for the century and the drive switch (module 163).
; Destroys A, Y, r4, r5.
LoadScan:
        jsr OvlCall
        .byte 163, 0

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
; just loaded) scanned. In module 134 (once per program start); then a
; document's folder (AppLoaded).
Y2kApp:
        jsr OvlCall
        .byte 134, 0

; Y2kDa (LdDeskAcc, after its ReadFile; fileHeader = its header): the
; century of the known desk accessory versions (module 134).
Y2kDa:
        jsr OvlCall
        .byte 134, 3

        .segment "OVL134"

        jmp AppLoaded
        jmp OvY2kDa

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
        .byte 0

; The programs whose drive switch module 163 changes (issue #62), by the
; first CLASS_LEN characters of their class name: geoWrite 2.x, geoPaint
; 2.x, geoCalc, geoFile, geoChart, geoMerge (English and German).
DrvClasses:
        .byte "geoWrite"
        .byte "geoPaint"
        .byte "geoCalc "
        .byte "GEOFILE "
        .byte "GEOCHART"
        .byte "GEOMERGE"
        .byte 0

; --- Module 163: what a listed program loaded, scanned (LoadScan) ---------

        .segment "OVL163"
.scope M163

        jmp OvLoadScan          ; entry 0

; OvLoadScan: y2kFrom..r7 in one pass: with y2kOn bit 7 every lda year /
; clc / adc #$6C followed by lda #$07 (9 bytes on) gets adc #$D0 (the
; year 2000 + year; the century, issue #10); with bit 6 the drive switch
; (inx / cpx #9 / beq +2 / ldx #8 after ldx zp or ldx abs) becomes
; jsr GuNext and four nop, its address kept in drvTog, and a cmp #answer /
; bne / jsr drvTog gives drvAnswer. Destroys A, Y, r4, r5.
OvLoadScan:
        lda y2kFrom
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
:       cmp #$E8
        bne :+
        bit y2kOn
        bvc @next
        jsr Switch
        jmp @next
:       cmp #$C9
        bne @next
        bit y2kOn
        bvc @next
        jsr Caller
@next:  inc r4L
        bne @loop
        inc r4H
        bne @loop
@end:   rts

; Year: at r4 lda year / clc / adc #$6C, lda #$07 9 bytes on: adc #$D0.
Year:   ldy #5
@cmp:   lda (r4),y
        cmp YearPat,y
        bne @no
        dey
        bpl @cmp
        ldy #9
        lda (r4),y
        cmp #$07
        bne @no
        ldy #5
        lda #$D0
        sta (r4),y
@no:    rts

YearPat: .byte $AD, <year, >year, $18, $69, $6C

; Switch: at r4 inx / cpx #9 / beq +2 / ldx #8 after ldx zp (r4 - 2:
; $A6) or ldx abs (r4 - 3: $AE): jsr GuNext, nop x 4; drvTog = the ldx.
Switch: ldy #6
@cmp:   lda (r4),y
        cmp SwitchPat,y
        bne @no
        dey
        bpl @cmp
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
        ldy #0
        lda #$20                ; jsr GuNext
        sta (r4),y
        iny
        lda #<GuNext
        sta (r4),y
        iny
        lda #>GuNext
        sta (r4),y
        lda #$EA
@nop:   iny
        sta (r4),y
        cpy #6
        bne @nop
@no:    rts

SwitchPat: .byte $E8, $E0, $09, $F0, $02, $A2, $08
NamePat: .byte $C9, $08, $F0, $08, $A9, >DrBCurDkNm, $85, r0H
         .byte $A9, <DrBCurDkNm, $85, r0L

; Caller: at r4 cmp #8 / beq +8 / r0 = DrBCurDkNm (the disk name of A or
; B): jsr GuName, nop x 9. Else cmp #answer / bne / jsr drvTog (a switch
; found before): drvAnswer = answer.
Caller: ldy #11
@name:  lda (r4),y
        cmp NamePat,y
        bne @answer
        dey
        bpl @name
        ldy #0
        lda #$20
        sta (r4),y
        iny
        lda #<GuName
        sta (r4),y
        iny
        lda #>GuName
        sta (r4),y
        lda #$EA
@nop:   iny
        sta (r4),y
        cpy #11
        bne @nop
        rts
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
        iny
        lda (r4),y
        cmp drvTog
        bne @no
        iny
        lda (r4),y
        cmp drvTog+1
        bne @no
        ldy #1
        lda (r4),y
        sta drvAnswer
@no:    rts

.endscope
