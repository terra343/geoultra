; GeoUltra Settings: the Pointer page (overlay 2, ovl.s; docs/design/SETTINGS.md,
; "Pages"): the mouse pointer's four designs (tools/dev/mkpointers.py, the
; kernal's module 86) as one choice row over SETTINGS.INI's [system]
; pointer= (read at every start), each with its picture under it, and
; its colour (pointercolour=, 0-15, with - and +; the user, 2026-11-12,
; after GeoDesk64). Both are also applied at once (FE_POINTER). Under
; them a pointer of the user's own (#43): the pointer files of
; GEOULTRA/POINTERS (ptrfile.s has their form), one after another with -
; and +; pointer= is then the file's name without ".ini", its first
; character a letter (a number is one of the four designs). A file that is
; no pointer is passed over. Own design and code.

        .include "geos.inc"
        .include "engine.inc"
        .include "settings.inc"
        .include "texts.inc"

        .import ChoiceDraw, ChoicePress, FileEngine, sel, ButtonDraw, OnButton
        .import Load, IniFind, IniSet, dirty, NoRoom, TextWidth, DrawPage
        .import names           ; (the core's; the folder browser's: each
                                ; browser reads its folder anew)
        .export Ov_PtrDraw, Ov_PtrPress, Ov_PtrBack

OWN_MAX         = 16            ; files offered (in the folder's order)
OWN_LEN         = 16            ; a name and its zero
FILE            = names         ; a path, then a pointer file's text and what
FILE_MAX        = 1024          ; FE_POINTER makes of it (1024 + 66 bytes)
F_COLOUR        = FILE + FILE_MAX + 65
ENTRY           = FILE + FILE_MAX + 66 ; a folder entry's name
ENTRY_INFO      = ENTRY + FE_LONG_MAX + 1 ; and its information
list            = ENTRY_INFO + FE_INFO_LEN ; the names (List; OWN_MAX * OWN_LEN)

        .segment "OV2"

; Ov_PtrDraw: the row, the four pictures, the note.
Ov_PtrDraw:
        jsr OwnRead
        lda #<Rows
        ldx #>Rows
        jsr ChoiceDraw
        lda #0
        sta at
@pic:   ldx at                  ; picture n: a compacted bitmap made from
        jsr Picture             ; its 63 bytes (Pic)
        ldx at
        lda Card,x
        sta r1L
        lda #PIC_Y
        jsr PicDraw
        inc at
        lda at
        cmp #POINTERS_N
        bcc @pic
        jsr ReadColour          ; the colour row: label, buttons, name
        lda #<(TX_BASE + T_PTR_COLOUR)
        ldx #>(TX_BASE + T_PTR_COLOUR)
        ldy #COL_Y
        jsr Line
        lda #<Minus
        ldx #>Minus
        jsr ButtonDraw
        lda #<Plus
        ldx #>Plus
        jsr ButtonDraw
        jsr ColourDraw
        lda #<(TX_BASE + T_PTR_OWN) ; the user's own: label, buttons, name
        ldx #>(TX_BASE + T_PTR_OWN)
        ldy #OWN_Y
        jsr Line
        lda #<OwnMinus
        ldx #>OwnMinus
        jsr ButtonDraw
        lda #<OwnPlus
        ldx #>OwnPlus
        jsr ButtonDraw
        jsr OwnDraw
        lda #<(TX_BASE + T_PTR_NOTE)
        ldx #>(TX_BASE + T_PTR_NOTE)
        ldy #NOTE_Y
        jsr Line
        lda #<(TX_BASE + T_PTR_NOTE2)
        ldx #>(TX_BASE + T_PTR_NOTE2)
        ldy #NOTE_Y + 11
; Line: the text A/X at the page's left, its baseline Y.
Line:   sta r0L
        stx r0H
        sty r1H
        lda #<X0
        sta r11L
        lda #>X0
        sta r11H
        jmp PutString

; Ov_PtrPress: a click on the row; a new design applied at once.
Ov_PtrPress:
        jsr OwnRead             ; (the row's default, with a fresh overlay)
        lda sel
        sta before
        lda #<Rows
        ldx #>Rows
        jsr ChoicePress
        lda sel
        cmp before
        beq @col
        sta r2L                 ; (the option's index is the design)
        lda #$FF                ; (its colour as it is)
        sta r2H
        lda #FE_POINTER
        jsr FileEngine
        jsr OwnRead             ; (no own one now)
        jmp OwnDraw
@col:   lda #<Minus             ; the colour's - and +
        ldx #>Minus
        jsr OnButton
        bcs :+
        lda colour
        sec
        sbc #1
        jmp NewColour
:       lda #<Plus
        ldx #>Plus
        jsr OnButton
        bcc :+
        jmp OwnPress
:       lda colour
        clc
        adc #1
; NewColour: colour A (0-15, wrapping) for the pointer: pointercolour=
; in the text, its name drawn, applied at once (FE_POINTER).
NewColour:
        and #$0F
        sta colour
        jsr ColourKey
        ldx #0                  ; its digits as the value
        lda colour
        cmp #10
        bcc :+
        lda #'1'
        sta buf
        inx
        lda colour
        sec
        sbc #10
:       ora #'0'
        sta buf,x
        lda #0
        sta buf + 1,x
        lda #<buf
        sta r2L
        lda #>buf
        sta r2H
        jsr IniSet
        bcc :+
        jmp NoRoom
:       lda #1
        sta dirty
        jsr ColourDraw
        lda #$FF                ; (the design as it is)
        sta r2L
        lda colour
        sta r2H
        lda #FE_POINTER
        jmp FileEngine

; Ov_PtrBack (settings.s DoCancel): the pointer in use as SETTINGS.INI has
; it, when something was changed: the page shows each choice at once.
Ov_PtrBack:
        lda dirty
        beq @end
        jsr Load                ; (the file's text again, without the changes)
        jsr OwnRead
        jsr ReadColour
        lda cur
        beq @design
        jsr Apply               ; an own one, then its colour
        txa
        bne @first              ; (not there any more)
        lda #$FF
        bne @set                ; (always)
@design:
        jsr PtrKey
        jsr IniFind
        bcs @first              ; (no pointer=: the first)
        ldy #0
        lda (r2),y
        sec
        sbc #'0'
        cmp #POINTERS_N
        bcc @set
@first: lda #0
@set:   sta r2L
        lda colour
        sta r2H
        lda #FE_POINTER
        jmp FileEngine
@end:   rts

; ======================================================================
; A pointer of the user's own

; OwnRead: cur = the pointer file SETTINGS.INI's pointer= names (empty: one
; of the four designs), and the row's default: none of its boxes with an
; own pointer.
OwnRead:
        lda #0
        sta cur
        sta RowDef
        jsr PtrKey
        jsr IniFind             ; (r2 the value, A its length)
        bcs @end
        cmp #OWN_LEN
        bcs @end
        tax
        beq @end
        ldy #0
        lda (r2),y
        cmp #'A'
        bcc @end
@c:     lda (r2),y
        sta cur,y
        iny
        dex
        bne @c
        txa
        sta cur,y
        lda #POINTERS_N
        sta RowDef
@end:   rts

; PtrKey: r0 = "system", r1 = "pointer".
PtrKey: jsr ColourKey
        lda #<KPointer
        sta r1L
        lda #>KPointer
        sta r1H
        rts

; OwnPress: a click on the own row's - or +: the file before or after the
; one in use, in use at once with its colour; round at the ends.
OwnPress:
        lda #<OwnMinus
        ldx #>OwnMinus
        jsr OnButton
        lda #$FF
        bcc @step
        lda #<OwnPlus
        ldx #>OwnPlus
        jsr OnButton
        lda #1
        bcc @step
        rts
@step:  sta step
        jsr List
        lda nOwn
        beq @end                ; (no files)
        sta tries
        lda cur
        sta was                 ; (0: a design of the four until now)
        jsr Place
@try:   lda at
        clc
        adc step
        bpl :+
        ldx nOwn                ; before the first: the last
        dex
        txa
:       cmp nOwn
        bcc :+
        lda #0
:       sta at
        jsr OwnAt               ; cur = it
        ldy #OWN_LEN - 1
@c:     lda (r0),y
        sta cur,y
        dey
        bpl @c
        jsr Apply
        txa
        beq @ok
        dec tries               ; (no pointer in it: the next)
        bne @try
        jmp OwnRead
@ok:    jsr PtrKey
        lda #<cur
        sta r2L
        lda #>cur
        sta r2H
        jsr IniSet
        bcc :+
        jmp NoRoom
:       lda #1
        sta dirty
        lda F_COLOUR            ; the file's colour ($FF: none, as it is)
        bmi :+
        jsr NewColour
:       lda was
        bne :+
        jmp DrawPage            ; (the four boxes: none now)
:       jmp OwnDraw
@end:   rts

; Place: at = cur's place in the list; not there: such that + gives the
; first and - the last.
Place:  lda #0
        sta at
@n:     jsr OwnAt
        ldy #0
@c:     lda (r0),y
        cmp cur,y
        bne @no
        cmp #0
        beq @end
        iny
        bne @c
@no:    inc at
        lda at
        cmp nOwn
        bcc @n
        lda #$FF                ; (+: 0; -: $FE, the last)
        sta at
@end:   rts

; OwnAt: r0 = the list's name `at`.
OwnAt:  lda at
        asl a
        asl a
        asl a
        asl a
        .assert OWN_LEN = 16 && OWN_MAX <= 16, error, "OwnAt"
        clc
        adc #<list
        sta r0L
        lda #>list
        adc #0
        sta r0H
        rts

; List: list = the names of the POINTERS folder's .ini files, nOwn of
; them (a letter first, OWN_LEN - 1 characters at most).
List:   lda #0
        sta nOwn
        jsr Folder
        bcs @end
        lda #FE_OPENDIR
        jsr FileEngine
        sta handle
        txa
        bne @end
@read:  lda nOwn
        cmp #OWN_MAX
        bcs @close
        lda #<ENTRY_INFO
        sta r1L
        lda #>ENTRY_INFO
        sta r1H
        lda #<ENTRY
        sta r2L
        lda #>ENTRY
        sta r2H
        lda #0
        sta r3L
        sta r3H
        lda #FE_READDIR
        ldy handle
        jsr FileEngine
        txa
        bne @close
        jsr Named
        bcs @read
        lda nOwn
        sta at
        jsr OwnAt
        ldy #OWN_LEN - 1
@c:     lda ENTRY,y
        sta (r0),y
        dey
        bpl @c
        inc nOwn
        bne @read
@close: lda #FE_CLOSE
        ldy handle
        jsr FileEngine
@end:   rts

; Named: C clear when ENTRY is "Name.ini" with a name that fits: the
; ".ini" cut off.
Named:  lda ENTRY
        cmp #'A'
        bcc @no
        ldy #$FF
@e:     iny
        lda ENTRY,y
        bne @e
        cpy #5
        bcc @no
        cpy #OWN_LEN + 4
        bcs @no
        ldx #3
@x:     dey
        lda ENTRY,y
        ora #$20                ; (the "." has the bit)
        cmp SIni,x
        bne @no
        dex
        bpl @x
        lda #0
        sta ENTRY,y
        clc
        rts
@no:    sec
        rts

; Folder: FILE = the home folder's POINTERS, zero-ended; r0 = FILE, Y at
; its end. C set: no home folder.
Folder: lda #<FILE
        sta r1L
        lda #>FILE
        sta r1H
        lda #FE_HOME
        jsr FileEngine
        cpx #1
        bcs @end
        lda #<FILE
        sta r0L
        lda #>FILE
        sta r0H
        ldy #$FF
@e:     iny
        lda (r0),y
        bne @e
        ldx #SFolder - Strings
        jsr Add
        clc
@end:   rts

; Add: Strings + X and its zero to r0 + Y; Y at the zero.
Add:    lda Strings,x
        sta (r0),y
        beq @end
        inx
        iny
        bne Add
@end:   rts

; Apply: cur's file read into FILE and in use (FE_POINTER). X: an error.
Apply:  jsr Folder
        ldx #FE_ULTIMATE
        bcs @end
        ldx #SSlash - Strings
        jsr Add
        ldx #0
@c:     lda cur,x
        beq :+
        sta (r0),y
        iny
        inx
        bne @c
:       ldx #SIni - Strings
        jsr Add
        lda #FO_READ
        sta r2L
        lda #FE_OPEN
        jsr FileEngine
        sta handle
        txa
        bne @end
        lda #<FILE
        sta r1L
        lda #>FILE
        sta r1H
        lda #<(FILE_MAX - 1)
        sta r2L
        lda #>(FILE_MAX - 1)
        sta r2H
        ldy handle
        lda #FE_READ
        jsr FileEngine
        stx step + 1
        lda #<FILE              ; the end: zero
        clc
        adc r2L
        sta r0L
        lda #>FILE
        adc r2H
        sta r0H
        ldy #0
        tya
        sta (r0),y
        ldy handle
        lda #FE_CLOSE
        jsr FileEngine
        ldx step + 1
        bne @end
        lda #<FILE
        sta r0L
        lda #>FILE
        sta r0H
        lda #$FE                ; (a pointer file's text; the colour later)
        sta r2L
        lda #$FF
        sta r2H
        lda #FE_POINTER
        jmp FileEngine
@end:   rts

; OwnDraw: cur's name between the buttons, as much as fits, and its
; picture (the pointer's, in use); "none" without one.
OwnDraw:
        lda #OWN_Y
        jsr NameBox
        lda #<OWNPIC_X          ; the picture's place
        sta r3L
        lda #>OWNPIC_X
        sta r3H
        lda #<(OWNPIC_X + 23)
        sta r4L
        lda #>(OWNPIC_X + 23)
        sta r4H
        lda #OWNPIC_Y
        sta r2L
        lda #OWNPIC_Y + 20
        sta r2H
        jsr Rectangle
        lda #<(TX_BASE + T_PTR_NO_OWN)
        ldx #>(TX_BASE + T_PTR_NO_OWN)
        ldy cur
        beq @name
        lda #<mousePicData
        sta r0L
        lda #>mousePicData
        sta r0H
        jsr PicCopy
        lda #OWNPIC_X / 8
        sta r1L
        lda #OWNPIC_Y
        jsr PicDraw
        ldy #OWN_LEN - 1        ; (its name cut in a copy)
@c:     lda cur,y
        sta shown,y
        dey
        bpl @c
@fit:   lda #<shown
        sta r0L
        lda #>shown
        sta r0H
        jsr TextWidth
        cmp #PLUS_X - 2 - COLNAME_X
        bcc @fits
        ldy #$FF
@e:     iny
        lda shown,y
        bne @e
        sta shown - 1,y
        beq @fit                ; (always)
@fits:  lda #<shown
        ldx #>shown
@name:  sta r0L
        stx r0H
        lda #<COLNAME_X
        sta r11L
        lda #>COLNAME_X
        sta r11H
        lda #OWN_Y
        sta r1H
        jmp PutString

; NameBox: the place between a row's - and + cleared, A its baseline.
NameBox:
        sec
        sbc #9
        sta r2L
        clc
        adc #11
        sta r2H
        lda #0
        jsr SetPattern
        lda #<COLNAME_X
        sta r3L
        lda #>COLNAME_X
        sta r3H
        lda #<(PLUS_X - 2)
        sta r4L
        lda #>(PLUS_X - 2)
        sta r4H
        jmp Rectangle

; ReadColour: colour = pointercolour= (one or two digits; none or
; another: 6, blue, the kernal's).
ReadColour:
        lda #DEFAULT_COLOUR
        sta colour
        jsr ColourKey
        jsr IniFind             ; (r2 the value, A its length)
        bcs @end
        tax
        ldy #0
        lda (r2),y
        sec
        sbc #'0'
        cmp #10
        bcs @end
        cpx #2
        bcc @one
        pha                     ; two digits: 10 + the second (10-15)
        iny
        lda (r2),y
        sec
        sbc #'0'
        cmp #6
        pla
        bcs @end
        lda (r2),y
        sec
        sbc #'0' - 10
@one:   sta colour
@end:   rts

; ColourDraw: the colour's name between its buttons.
ColourDraw:
        lda #COL_Y
        jsr NameBox
        lda #<(TX_BASE + T_COLOUR_BLACK) ; its name (the numbers in a row, in
        clc                     ; the C64's order)
        adc colour
        sta r0L
        lda #>(TX_BASE + T_COLOUR_BLACK)
        sta r0H
        .assert >(T_COLOUR_BLACK + 15) = >T_COLOUR_BLACK, error, "pptr.s: the colours' numbers cross a page"
        lda #<COLNAME_X
        sta r11L
        lda #>COLNAME_X
        sta r11H
        lda #COL_Y
        sta r1H
        jmp PutString

; ColourKey: r0 = "system", r1 = "pointercolour".
ColourKey:
        lda #<SSystem
        sta r0L
        lda #>SSystem
        sta r0H
        lda #<KColour
        sta r1L
        lda #>KColour
        sta r1H
        rts

; Picture: Pic = design X's 63 bytes as a compacted bitmap (one run of
; 63 bytes as they are).
Picture:
        lda #<Pointers          ; r0 = Pointers + X * 63
        sta r0L
        lda #>Pointers
        sta r0H
@add:   dex
        bmi @copy
        lda r0L
        clc
        adc #63
        sta r0L
        bcc @add
        inc r0H
        bne @add
@copy:
; PicCopy: Pic = the 63 bytes at r0, as Picture.
PicCopy:
        lda #$80 + 63
        sta Pic
        ldy #62
@b:     lda (r0),y
        sta Pic + 1,y
        dey
        bpl @b
        rts

; PicDraw: Pic at card r1L, its top A.
PicDraw:
        sta r1H
        lda #<Pic
        sta r0L
        lda #>Pic
        sta r0H
        lda #3
        sta r2L
        lda #21
        sta r2H
        jmp BitmapUp

X0              = PAGE_LEFT + 10 ; the four options' columns, 56 apart
STEP            = 56
Y0              = PAGE_TOP + 20 ; the row's baseline
PIC_Y           = Y0 + 10       ; the pictures' top
COL_Y           = PIC_Y + 21 + 20 ; the colour row's baseline
MINUS_X         = X0 + 50
COLNAME_X       = MINUS_X + 18
PLUS_X          = MINUS_X + 92
OWN_Y           = COL_Y + 20    ; the own row's baseline
OWNPIC_X        = 280           ; its picture, right of the buttons
OWNPIC_Y        = OWN_Y - 14
NOTE_Y          = OWN_Y + 22
DEFAULT_COLOUR  = 6             ; blue (load.s)

Card:   .byte X0 / 8 + 1, (X0 + STEP) / 8 + 1, (X0 + 2 * STEP) / 8 + 1
        .byte (X0 + 3 * STEP) / 8 + 1

Rows:   .byte 1
        .byte Y0
        .word 0, SSystem, KPointer      ; (no label: the options say it)
        .byte POINTERS_N
RowDef: .byte 0                 ; (POINTERS_N: none, an own pointer; OwnRead)
        .word X0, TX_BASE + T_PTR_CLASSIC, V0
        .word X0 + STEP, TX_BASE + T_PTR_LARGE, V1
        .word X0 + 2 * STEP, TX_BASE + T_PTR_HAND, V2
        .word X0 + 3 * STEP, TX_BASE + T_PTR_CROSS, V3

SSystem:        .byte "system", 0
KPointer:       .byte "pointer", 0
V0:             .byte "0", 0
V1:             .byte "1", 0
V2:             .byte "2", 0
V3:             .byte "3", 0
KColour:        .byte "pointercolour", 0
TMinus:         .byte "-", 0
TPlus:          .byte "+", 0
Minus:  .word MINUS_X
        .byte COL_Y - 9, 14
        .word TMinus
Plus:   .word PLUS_X
        .byte COL_Y - 9, 14
        .word TPlus
OwnMinus:
        .word MINUS_X
        .byte OWN_Y - 9, 14
        .word TMinus
OwnPlus:
        .word PLUS_X
        .byte OWN_Y - 9, 14
        .word TPlus

Strings:
SFolder:        .byte "POINTERS", 0
SSlash:         .byte "/", 0
SIni:           .byte ".ini", 0

        .include "pointers.inc"

; Scratch (overlay data: fetched anew with the overlay)
at:             .byte 0
before:         .byte 0
colour:         .byte 0         ; the pointer's colour (0-15)
buf:            .res 4          ; its value's digits
Pic:            .res 64
handle:         .byte 0
step:           .res 2          ; 1 or -1; Apply's read error
tries:          .byte 0
was:            .byte 0
nOwn:           .byte 0         ; the names in list
cur:            .res OWN_LEN    ; the own pointer in use (empty: none)
shown:          .res OWN_LEN
