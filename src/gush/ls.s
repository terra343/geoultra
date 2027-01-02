; gush: ls (docs/design/GUSH.md, "Commands"; overlay 5, ovl.s; until
; 2026-12-24 in cmds.s). Its filters by type and date (#84; geoShell has
; the idea, none of its code or texts is used). Own code.

        .include "geos.inc"
        .include "gush.inc"

        .import ConPut, ConNewLine, conCol, sinkOn
        .import FileEngine, argc, ArgR0, Print, Fail, Decimal, num
        .export Ov_CmdLs := CmdLs

NAME_ROOM       = 128           ; a name shown: an entry's (61 bytes), or a
                                ; path as given, cut
; What a type of -t looks at (Types):
BY_KIND         = 0             ; the kind is this one
BY_GTYPE        = 1             ; a GEOS file of this type
BY_CBM          = 2             ; a plain file of this CBM type
BY_FOLDER       = 3             ; a folder or drive (value 0: a file)
NO_TYPE         = $FF           ; no -t

        .segment "ZEROPAGE"

pathAt:         .res 2          ; the path being looked at
str:            .res 2          ; an option word

        .segment "OV5"                 ; (overlay 5, ovl.s)

; ls [-l] [-t type] [-n date] [-o date] [path...]: each folder listed (its
; names, or with -l one line each: kind, type, size, date, name); a file:
; its own line. -t: only that type (Types); -n: only changed on that date
; or after it; -o: only before it (YYYY-MM-DD). Files without a date fit
; neither -n nor -o. Letters it does not know are passed over.
CmdLs:  lda #0
        sta long
        sta newer
        sta older
        lda #NO_TYPE
        sta typeBy
        ldx #1                  ; options first
@opt:   cpx argc
        bcs @paths
        stx optAt
        jsr ArgR0
        lda r0L
        sta str
        lda r0H
        sta str+1
        ldy #0
        lda (str),y
        cmp #'-'
        bne @paths
@flag:  iny
        lda (str),y
        beq @nextopt
        cmp #'l'
        bne :+
        sta long
        beq @flag               ; (Z is still cmp's)
:       cmp #'t'
        beq @arg
        cmp #'n'
        beq @arg
        cmp #'o'
        bne @flag
@arg:   sta optCh               ; its word: the next one
        sty optY
        inc optAt
        ldx optAt
        cpx argc
        bcs @bad
        jsr ArgR0
        jsr Filter
        bcs @bad
        ldy optY
        bne @flag               ; (always)
@bad:   ldx #ERR_WORDS
        ldy #$FF
        jmp Fail
@nextopt:
        ldx optAt
        inx
        bne @opt
@paths:
        cpx argc
        bcc @each
        lda #<Dot               ; none: "."
        sta r0L
        lda #>Dot
        sta r0H
        lda #$FF
        sta argAt
        jmp One
@each:  stx argAt
        jsr ArgR0
        jsr One
        ldx argAt
        inx
        cpx argc
        bcc @each
        rts

; Filter: option optCh's word at r0 taken: a type of Types (typeBy,
; typeIs), or a date (newer, older: Date3). C set: none. Destroys A, X, Y.
Filter: lda optCh
        cmp #'t'
        beq @type
        jsr Date3
        bcs @end
        ldx #0                  ; (newer's place, then older's)
        lda optCh
        cmp #'n'
        beq :+
        ldx #older - newer
:       inc newer,x
        ldy #0
@copy:  lda date3,y
        sta newer + 1,x
        inx
        iny
        cpy #3
        bne @copy
        clc
@end:   rts
@type:  ldx #0
@try:   ldy #0
@ch:    lda Types,x
        cmp (r0),y
        bne @next
        inx
        iny
        cmp #0
        bne @ch
        lda Types,x
        sta typeBy
        lda Types + 1,x
        sta typeIs
        clc
        rts
@next:  lda Types,x             ; past its name, zero and two bytes
        beq :+
        inx
        bne @next
:       inx
        inx
        inx
        lda Types,x
        bne @try
        sec
        rts

; The types of -t: a name, zero, how it is found, the value.
Types:  .byte "app", 0, BY_GTYPE, APPLICATION
        .byte "auto", 0, BY_GTYPE, AUTO_EXEC
        .byte "da", 0, BY_GTYPE, DESK_ACC
        .byte "doc", 0, BY_GTYPE, APPL_DATA
        .byte "font", 0, BY_GTYPE, FONT_TYPE
        .byte "printer", 0, BY_GTYPE, PRINTER_FILE
        .byte "input", 0, BY_GTYPE, INPUT_DRIVER
        .byte "geos", 0, BY_KIND, K_GEOS
        .byte "seq", 0, BY_CBM, 1
        .byte "prg", 0, BY_CBM, 2
        .byte "usr", 0, BY_CBM, 3
        .byte "rel", 0, BY_CBM, 4
        .byte "file", 0, BY_FOLDER, 0
        .byte "folder", 0, BY_FOLDER, 1
        .byte 0
TypesEnd:
        .assert TypesEnd - Types < 256, error, "ls.s: Types past a page"
INPUT_DRIVER    = 10            ; (GEOS file type; geos.inc has no name for it)

; Date3: the word at r0, "YYYY-MM-DD", to date3: the years since 1980 (as
; GEOS's years 80-99, 0-79 go on), month, day. C set: no date. Destroys
; A, X, Y.
Date3:  ldy #0
        jsr Two                 ; the century
        bcs @no
        sta century
        jsr Two
        bcs @no
        jsr Since80
        sta date3
        lda century             ; (19 for 80-99, 20 for 0-79)
        ldx date3
        cpx #20
        bcs :+
        adc #1                  ; (C clear)
:       cmp #20
        bne @no
        ldx #1
@part:  lda (r0),y
        cmp #'-'
        bne @no
        iny
        jsr Two
        bcs @no
        beq @no                 ; (no month or day 0)
        cmp DateMax - 1,x
        bcs @no
        sta date3,x
        inx
        cpx #3
        bne @part
        lda (r0),y              ; (the word ends there)
        bne @no
        clc
        rts
@no:    sec
        rts
DateMax:        .byte 13, 32    ; month, day: below these

; Since80: A = a year as GEOS has it (0-99): the years since 1980. Keeps
; X, Y.
Since80:
        sec
        sbc #80
        bcs :+
        adc #100
:       rts

; Two: the two digits at (r0),y as a number in A (Z set for 0), Y past
; them; C set: none. Keeps X.
Two:    jsr @digit
        bcs @end
        sta tens
        asl                     ; * 10
        asl
        adc tens
        asl
        sta tens
        jsr @digit
        bcs @end
        adc tens                ; (C clear; clear again: 99 at most)
@end:   rts
@digit: lda (r0),y
        iny
        sec
        sbc #'0'
        cmp #10                 ; (C set: no digit)
        rts

; Wanted: C clear when the entry in info passes the filters -t, -n and -o.
; Destroys A, X, Y.
Wanted: lda typeBy
        cmp #NO_TYPE
        beq @dates
        ldx info + FI_KIND
        cmp #BY_FOLDER
        beq @folder
        cmp #BY_GTYPE
        beq @gtype
        cmp #BY_CBM
        beq @cbm
        txa                     ; BY_KIND
        jmp @same
@gtype: cpx #K_GEOS
        bne @no
        lda info + FI_GTYPE
        jmp @same
@cbm:   cpx #K_CBM
        bne @no
        lda info + FI_CBM
        and #$07
        jmp @same
@folder:
        lda #0                  ; (the kinds of files: K_GEOS to K_UFILE)
        cpx #K_GEOS
        bcc @fold
        cpx #K_UFILE + 1
        bcc @same
@fold:  lda #1
@same:  cmp typeIs
        bne @no
@dates: lda newer
        ora older
        beq @yes
        lda info + FI_DATE + 1  ; (no month: no date)
        beq @no
        lda info + FI_DATE
        jsr Since80
        sta date3
        lda info + FI_DATE + 1
        sta date3 + 1
        lda info + FI_DATE + 2
        sta date3 + 2
        lda newer
        beq :+
        ldx #0
        jsr Before
        bcc @no                 ; (before -n's date)
:       lda older
        beq @yes
        ldx #older - newer
        jsr Before
        bcs @no                 ; (not before -o's)
@yes:   clc
        rts
@no:    sec
        rts

; Before: C clear when date3 is before the date at newer + 1 + X.
; Destroys A.
Before: lda date3 + 2
        cmp newer + 3,x
        lda date3 + 1
        sbc newer + 2,x
        lda date3
        sbc newer + 1,x
        rts

; One: path r0 (word argAt, or $FF for "."): a folder listed, a file
; shown.
One:    lda r0L
        sta pathAt
        lda r0H
        sta pathAt+1
        lda #<info
        sta r1L
        lda #>info
        sta r1H
        lda #0
        sta r2L
        sta r2H
        lda #FE_STAT
        jsr FileEngine
        txa
        beq @stat
        ldy argAt
        jmp Fail
@stat:  lda info + FI_KIND
        cmp #K_GEOS
        beq @file
        cmp #K_CBM
        beq @file
        cmp #K_UFILE
        beq @file
        jmp List
@file:  ldy #$FF                ; its own name: the path as given
@nm:    iny                     ; (cut to the buffer)
        lda (pathAt),y
        sta nameBuf,y
        beq @named
        cpy #NAME_ROOM - 1
        bcc @nm
@named: lda #0
        sta nameBuf + NAME_ROOM - 1
        sta shortBuf
        jsr Wanted
        bcs :+
        jsr Entry
:       jmp EndList

; List: the folder at pathAt, entry by entry.
List:   lda pathAt
        sta r0L
        lda pathAt+1
        sta r0H
        lda #FE_OPENDIR
        jsr FileEngine
        sta handle
        txa
        beq @entry
        ldy argAt
        jmp Fail
@entry: lda #0                  ; (a listing of the Ultimate's gives no short name:
        sta shortBuf            ; the last one of a drive's stayed there)
        lda #<info
        sta r1L
        lda #>info
        sta r1H
        lda #<nameBuf
        sta r2L
        lda #>nameBuf
        sta r2H
        lda #<shortBuf
        sta r3L
        lda #>shortBuf
        sta r3H
        ldy handle
        lda #FE_READDIR
        jsr FileEngine
        txa
        bne @end
        jsr Wanted              ; (-t, -n, -o: this one?)
        bcs @entry
        jsr Entry
        jmp @entry
@end:   ldy handle
        lda #FE_CLOSE
        jsr FileEngine
; EndList: a line ended after the names.
EndList:
        lda conCol
        beq :+
        jmp ConNewLine
:       rts

; Entry: one name (nameBuf; shortBuf its short name, 0: none), with
; its info (info) for ls -l.
Entry:  lda long
        bne Long
        bit sinkOn              ; into a file: a name per line
        bpl @screen
        lda #<nameBuf
        ldy #>nameBuf
        jsr Print
        jmp ConNewLine
@screen:
        ldy #$FF                ; the name's length; on the next line when
@len:   iny                     ; it does not fit after the others
        lda nameBuf,y
        bne @len
        tya
        clc
        adc conCol
        Wide cmp, COLS, scCols
        bcc @put
        lda conCol
        beq @put
        jsr ConNewLine
@put:   lda #<nameBuf
        ldy #>nameBuf
        jsr Print
        lda conCol              ; two spaces after it (not at a line's end)
        beq @end
        Wide cmp, COLS - 2, scColsM2
        bcs @nl
        lda #' '
        jsr ConPut
        lda #' '
        jmp ConPut
@nl:    jmp ConNewLine
@end:   rts

; Long: "d/- type size  yy-mm-dd hh:mm  name [short]".
Long:   ldx info + FI_KIND
        lda KindChar,x
        jsr ConPut
        lda #' '
        jsr ConPut
        jsr Type
        lda #' '
        jsr ConPut
        jsr Size
        lda #' '
        jsr ConPut
        jsr Date
        lda #' '
        jsr ConPut
        lda #<nameBuf
        ldy #>nameBuf
        jsr Print
        lda shortBuf            ; the short name, when it differs
        beq @nl
        ldx #$FF
@cmp:   inx
        lda shortBuf,x
        cmp nameBuf,x
        bne @short
        cmp #0
        bne @cmp
        beq @nl
@short: lda #' '
        jsr ConPut
        lda #'('
        jsr ConPut
        lda #<shortBuf
        ldy #>shortBuf
        jsr Print
        lda #')'
        jsr ConPut
@nl:    jmp ConNewLine

KindChar:
        .byte "/dd--fd"         ; root, drive, folder, GEOS, CBM, file, dir

; Type: three characters for the kind and CBM type.
Type:   ldx info + FI_KIND
        cpx #K_GEOS
        beq @geos
        cpx #K_CBM
        beq @cbm
        lda #<Blank3
        ldy #>Blank3
        cpx #K_UFILE
        bne :+
        lda #<UltFile
        ldy #>UltFile
:       jmp Print
@geos:  lda #<Geos
        ldy #>Geos
        jmp Print
@cbm:   lda info + FI_CBM
        and #$07
        asl a
        asl a
        clc
        adc #<CbmTypes
        tax
        lda #>CbmTypes
        adc #0
        tay
        txa
        jmp Print

Geos:   .byte "geo", 0
UltFile:
        .byte "   ", 0
Blank3: .byte "   ", 0
CbmTypes:
        .byte "del", 0, "seq", 0, "prg", 0, "usr", 0, "rel", 0, "cbm", 0, "dir", 0, "???", 0

; Size: the size (4 bytes) in 8 columns, right-aligned.
Size:   ldx #3
@copy:  lda info + FI_SIZE,x
        sta num,x
        dex
        bpl @copy
        lda #8
        jmp Decimal

; Date: "yy-mm-dd hh:mm" (blanks for no date).
Date:   lda info + FI_DATE + 1  ; (a month: a date)
        bne @date
        lda #<NoDate
        ldy #>NoDate
        jmp Print
@date:  lda info + FI_DATE
        jsr TwoOut
        lda #'-'
        jsr ConPut
        lda info + FI_DATE + 1
        jsr TwoOut
        lda #'-'
        jsr ConPut
        lda info + FI_DATE + 2
        jsr TwoOut
        lda #' '
        jsr ConPut
        lda info + FI_DATE + 3
        jsr TwoOut
        lda #':'
        jsr ConPut
        lda info + FI_DATE + 4
; TwoOut: A (0-99) as two digits.
TwoOut: ldy #'0' - 1
        sec
@ten:   iny
        sbc #10
        bcs @ten
        adc #10 + '0'
        pha
        tya
        jsr ConPut
        pla
        jmp ConPut

NoDate: .byte "              ", 0

Dot:            .byte ".", 0

; Variables (each set before it is read: they stay from the last ls while
; the overlay does).
argAt:          .byte 0         ; the word being listed ($FF: ".")
long:           .byte 0         ; -l
handle:         .byte 0
optAt:          .byte 0         ; the option's word, its place in it
optY:           .byte 0
optCh:          .byte 0         ; its letter
typeBy:         .byte 0         ; -t: how (BY_*, NO_TYPE) and what
typeIs:         .byte 0
newer:          .byte 0, 0, 0, 0        ; -n: given, its year, month, day
older:          .byte 0, 0, 0, 0        ; -o: the same
date3:          .byte 0, 0, 0   ; a date: years since 1980, month, day
century:        .byte 0
tens:           .byte 0
info:           .res 16
shortBuf:       .res 17
nameBuf:        .res NAME_ROOM
