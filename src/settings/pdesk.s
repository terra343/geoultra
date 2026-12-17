; GeoUltra Settings: the Desktop page (overlay 1, ovl.s; docs/design/SETTINGS.md,
; "Pages"): the desktop's view, toolbar, clock, panes, the sort order,
; what an existing file at a copy's target gets and whether deleting
; asks first (the user, 2026-11-12, after GeoDesk64), as choice rows
; (choice.s) over SETTINGS.INI's keys, written with the values the
; desktop reads ([desktop] view=, toolbar=, clock=, panes=, sort=,
; copy=, delete=; src/desktop/inifile.s). The choice of GEOS 2.0's
; deskTop is gone (the user, 2026-11-13: GeoUltra's desktop only).
; Own design and code.

        .include "geos.inc"
        .include "settings.inc"

        .import ChoiceDraw, ChoicePress
        .export Ov_DeskDraw, Ov_DeskPress, Ov_BoxDraw, Ov_BoxPress

        .segment "OV1"

; Ov_DeskDraw: the page's rows drawn. Ov_DeskPress: a click on them.
Ov_DeskDraw:
        lda #<Rows
        ldx #>Rows
        jmp ChoiceDraw
Ov_DeskPress:
        lda #<Rows
        ldx #>Rows
        jmp ChoicePress

COL1            = 130           ; the options' four columns, the same in
COL2            = 186           ; every row (the user, 2026-11-13: boxes
COL3            = 247           ; aligned), from the system font's widths:
COL4            = 280           ; labels to 124, each column's longest
                                ; option (40, 46, 17 or 32 without a 4th,
                                ; 26) and 11 for its box, 4-6 pixels
                                ; between (2026-11-15: they touched);
                                ; "newer" to 317
SORT1           = COL1          ; the sort row's five (#54): a box, its
SORT2           = 169           ; text at + 11 (choice.s TEXT_DX), 7 or
SORT3           = 206           ; more pixels to the next box; "disk"
SORT4           = 244           ; ends at 312
SORT5           = 281
Y0              = PAGE_TOP + 20 ; the rows' baselines, 18 apart
DY              = 18

Rows:   .byte 8
        .byte Y0                                ; the view
        .word LView, SDesktop, KView
        .byte 3, 0
        .word COL1, TList, VList
        .word COL2, TIcons, VIcons
        .word COL3, TDetail, VDetail
        .byte Y0 + DY                           ; the toolbar
        .word LBar, SDesktop, KBar
        .byte 3, 0
        .word COL1, TTwo, V16
        .word COL2, TOne, V8
        .word COL3, TOff, VOff
        .byte Y0 + 2 * DY                       ; the clock
        .word LClock, SDesktop, KClock
        .byte 3, 0
        .word COL1, T24, V24
        .word COL2, T12, V12
        .word COL3, TOff, VOff
        .byte Y0 + 3 * DY                       ; two panes
        .word LPanes, SDesktop, KPanes
        .byte 2, 0
        .word COL1, TOneList, V1
        .word COL2, TTwoPanes, V2
        .byte Y0 + 4 * DY                       ; the sort order
        .word LSort, SDesktop, KSort
        .byte 5, 0                              ; (five: closer than the
        .word SORT1, TName, VName               ; columns, by the measured
        .word SORT2, TDate, VDate               ; widths; "disk": the disk's
        .word SORT3, TSize, VSize               ; own order, sort=off, #54;
        .word SORT4, TType, VType               ; the user, 2026-12-17)
        .word SORT5, TDisk, VOff
        .byte Y0 + 5 * DY                       ; a file at the target
        .word LCopy, SDesktop, KCopy
        .byte 4, 0
        .word COL1, TAsk, VAsk
        .word COL2, TReplace, VReplace
        .word COL3, TSkip, VSkip
        .word COL4, TNewer, VNewer
        .byte Y0 + 6 * DY                       ; deleting
        .word LDel, SDesktop, KDel
        .byte 2, 0
        .word COL1, TAskFirst, VAsk
        .word COL2, TAtOnce, VNow
        .byte Y0 + 7 * DY                       ; icon colours by type
        .word LIcols, SDesktop, KIcols          ; (the user, 2026-11-14:
        .byte 2, 0                              ; optional, whatever the
        .word COL1, TByType, VOn                ; theme says)
        .word COL2, TOff, VOff

; The File boxes page (the Programs group; the user, 2026-12-16, #62):
; programs' boxes to open a file, the taller box and the sorting, both
; on by default ([system] boxrows=5, boxsort=off; the kernal reads them
; at the start: filebox.s module 157). Own design and code.

BOX_COL1        = 130           ; as the Desktop page's first column
BOX_COL2        = 200
BOX_NOTE_Y      = Y0 + 2 * DY + 6
BOX_NOTE_X      = PAGE_LEFT + 2

; Ov_BoxDraw: the rows, then the notes. Ov_BoxPress: a click on them.
Ov_BoxDraw:
        lda #<BoxRows
        ldx #>BoxRows
        jsr ChoiceDraw
        ldx #0
@note:  stx boxAt
        lda BoxNoteLo,x
        sta r0L
        lda BoxNoteHi,x
        sta r0H
        lda #<BOX_NOTE_X
        sta r11L
        lda #>BOX_NOTE_X
        sta r11H
        lda BoxNoteY,x
        sta r1H
        jsr PutString
        ldx boxAt
        inx
        cpx #BOX_NOTES_N
        bcc @note
        rts
Ov_BoxPress:
        lda #<BoxRows
        ldx #>BoxRows
        jmp ChoicePress

BoxRows:
        .byte 2
        .byte Y0                                ; 8 names and the info line
        .word LBoxSize, SSystem, KBoxRows       ; (none: the default), or
        .byte 2, 0                              ; GEOS 2.0's 5
        .word BOX_COL1, T8Names, 0
        .word BOX_COL2, T5Names, V5
        .byte Y0 + DY                           ; sorted (the default) or
        .word LBoxOrder, SSystem, KBoxSort      ; as on the disk
        .byte 2, 0
        .word BOX_COL1, TByName, 0
        .word BOX_COL2, TOnDisk, VOff

BOX_NOTES_N     = 4
BoxNoteLo:      .byte <BoxNote1, <BoxNote2, <BoxNote3, <BoxNote4
BoxNoteHi:      .byte >BoxNote1, >BoxNote2, >BoxNote3, >BoxNote4
BoxNoteY:       .byte BOX_NOTE_Y, BOX_NOTE_Y + 11, BOX_NOTE_Y + 25, BOX_NOTE_Y + 36
BoxNote1:       .byte "8 names: with the selected file's size", 0
BoxNote2:       .byte "and date; 5 when the box has no room.", 0
BoxNote3:       .byte "Folders always come first. From the", 0
BoxNote4:       .byte "next fresh start.", 0
SSystem:        .byte "system", 0
KBoxRows:       .byte "boxrows", 0
KBoxSort:       .byte "boxsort", 0
LBoxSize:       .byte "Size", 0
LBoxOrder:      .byte "Order", 0
T8Names:        .byte "8 names", 0
T5Names:        .byte "5 names", 0
TByName:        .byte "by name", 0
TOnDisk:        .byte "as on disk", 0
V5:             .byte "5", 0
boxAt:          .byte 0

SDesktop:       .byte "desktop", 0
KView:          .byte "view", 0
KBar:           .byte "toolbar", 0
KClock:         .byte "clock", 0
KPanes:         .byte "panes", 0
KSort:          .byte "sort", 0
KCopy:          .byte "copy", 0
KDel:           .byte "delete", 0
KIcols:         .byte "iconcolours", 0
LIcols:         .byte "Colours", 0  ; (the icons': "Icon colours" passed the
                                ; labels' x 134; the user, 2026-11-15)
TByType:        .byte "by type", 0
VOn:            .byte "on", 0
LCopy:          .byte "Existing", 0
LDel:           .byte "Delete", 0
TAsk:           .byte "ask", 0
TReplace:       .byte "replace", 0
TSkip:          .byte "skip", 0
TNewer:         .byte "newer", 0
TAskFirst:      .byte "ask first", 0
TAtOnce:        .byte "at once", 0
VAsk:           .byte "ask", 0
VReplace:       .byte "replace", 0
VSkip:          .byte "skip", 0
VNewer:         .byte "newer", 0
VNow:           .byte "now", 0
LSort:          .byte "Sort by", 0
TName:          .byte "name", 0
TDate:          .byte "date", 0
TSize:          .byte "size", 0
TType:          .byte "type", 0
TDisk:          .byte "disk", 0
VName:          .byte "name", 0
VDate:          .byte "date", 0
VSize:          .byte "size", 0
VType:          .byte "type", 0
LView:          .byte "View", 0
LBar:           .byte "Toolbar", 0
LClock:         .byte "Clock", 0
LPanes:         .byte "Panes", 0
TList:          .byte "list", 0
TIcons:         .byte "icons", 0
TDetail:        .byte "detailed", 0
TTwo:           .byte "two lines", 0
TOne:           .byte "one line", 0
TOff:           .byte "off", 0
T24:            .byte "24 hours", 0
T12:            .byte "12 hours", 0
TOneList:       .byte "one list", 0
TTwoPanes:      .byte "two panes", 0
VList:          .byte "list", 0
VIcons:         .byte "icons", 0
VDetail:        .byte "detailed", 0
V16:            .byte "16", 0
V8:             .byte "8", 0
VOff:           .byte "off", 0
V24:            .byte "24", 0
V12:            .byte "12", 0
V1:             .byte "1", 0
V2:             .byte "2", 0
