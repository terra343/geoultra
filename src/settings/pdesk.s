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
        .include "texts.inc"

        .import ChoiceDraw, ChoicePress, Notes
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
        .word TX_BASE + T_DSK_VIEW, SDesktop, KView
        .byte 3, 0
.if COLS80                      ; (the wide list, also for 40 columns' "list",
        .word COL1, TX_BASE + T_DSK_DETAILED, VDetail   ; is the default: the first)
        .word SORT2, TX_BASE + T_VIEWS_PANEL, VPanel
        .word COL3, TX_BASE + T_DSK_ICONS, VIcons
.else
        .word COL1, TX_BASE + T_DSK_LIST, VList
        .word COL2, TX_BASE + T_DSK_ICONS, VIcons
        .word COL3, TX_BASE + T_DSK_DETAILED, VDetail
.endif
        .byte Y0 + DY                           ; the toolbar
        .word TX_BASE + T_DSK_TOOLBAR, SDesktop, KBar
        .byte 3, 0
        .word COL1, TX_BASE + T_DSK_TWO_LINES, V16
        .word COL2, TX_BASE + T_DSK_ONE_LINE, V8
        .word COL3, TX_BASE + T_DSK_OFF, VOff
        .byte Y0 + 2 * DY                       ; the clock
        .word TX_BASE + T_DSK_CLOCK, SDesktop, KClock
        .byte 2, 0                              ; (12 or 24 hours: Language)
        .word COL1, TX_BASE + T_DSK_ON, 0
        .word COL2, TX_BASE + T_DSK_OFF, VOff
        .byte Y0 + 3 * DY                       ; two panes
        .word TX_BASE + T_DSK_PANES, SDesktop, KPanes
        .byte 2, 0
        .word COL1, TX_BASE + T_DSK_ONE_LIST, V1
        .word COL2, TX_BASE + T_DSK_TWO_PANES, V2
        .byte Y0 + 4 * DY                       ; the sort order
        .word TX_BASE + T_DSK_SORT, SDesktop, KSort
        .byte 5, 0                              ; (five: closer than the
        .word SORT1, TX_BASE + T_DSK_NAME, VName               ; columns, by the measured
        .word SORT2, TX_BASE + T_DSK_DATE, VDate               ; widths; "disk": the disk's
        .word SORT3, TX_BASE + T_DSK_SIZE, VSize               ; own order, sort=off, #54;
        .word SORT4, TX_BASE + T_DSK_TYPE, VType               ; the user, 2026-12-17)
        .word SORT5, TX_BASE + T_DSK_DISK, VOff
        .byte Y0 + 5 * DY                       ; a file at the target
        .word TX_BASE + T_DSK_EXISTING, SDesktop, KCopy
        .byte 4, 0
        .word COL1, TX_BASE + T_DSK_ASK, VAsk
        .word COL2, TX_BASE + T_DSK_REPLACE, VReplace
        .word COL3, TX_BASE + T_DSK_SKIP, VSkip
        .word COL4, TX_BASE + T_DSK_NEWER, VNewer
        .byte Y0 + 6 * DY                       ; deleting
        .word TX_BASE + T_DSK_DELETE, SDesktop, KDel
        .byte 2, 0
        .word COL1, TX_BASE + T_DSK_ASK_FIRST, VAsk
        .word COL2, TX_BASE + T_DSK_AT_ONCE, VNow
        .byte Y0 + 7 * DY                       ; icon colours by type
        .word TX_BASE + T_DSK_COLOURS, SDesktop, KIcols          ; (the user, 2026-11-14:
        .byte 2, 0                              ; optional, whatever the
        .word COL1, TX_BASE + T_DSK_BY_TYPE, VOn                ; theme says)
        .word COL2, TX_BASE + T_DSK_OFF, VOff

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
        lda #<BoxNotes
        ldx #>BoxNotes
        jmp Notes
Ov_BoxPress:
        lda #<BoxRows
        ldx #>BoxRows
        jmp ChoicePress

BoxRows:
        .byte 2
        .byte Y0                                ; 8 names and the info line
        .word TX_BASE + T_BOX_SIZE, SSystem, KBoxRows       ; (none: the default), or
        .byte 2, 0                              ; GEOS 2.0's 5
        .word BOX_COL1, TX_BASE + T_BOX_8, 0
        .word BOX_COL2, TX_BASE + T_BOX_5, V5
        .byte Y0 + DY                           ; sorted (the default) or
        .word TX_BASE + T_BOX_ORDER, SSystem, KBoxSort      ; as on the disk
        .byte 2, 0
        .word BOX_COL1, TX_BASE + T_BOX_BY_NAME, 0
        .word BOX_COL2, TX_BASE + T_BOX_AS_DISK, VOff

BoxNotes:                       ; (Notes: x, baseline, pitch, gap; widths)
        .byte BOX_NOTE_X, BOX_NOTE_Y, 11, 3
        .byte 183
        .word NOTE_MORE | T_BOX_NOTE_SIZE, T_BOX_NOTE_SIZE2
        .byte 170
        .word T_BOX_NOTE_ORDER
        .byte 0
SSystem:        .byte "system", 0
KBoxRows:       .byte "boxrows", 0
KBoxSort:       .byte "boxsort", 0
V5:             .byte "5", 0

SDesktop:       .byte "desktop", 0
KView:          .byte "view", 0
KBar:           .byte "toolbar", 0
KClock:         .byte "clock", 0
KPanes:         .byte "panes", 0
KSort:          .byte "sort", 0
KCopy:          .byte "copy", 0
KDel:           .byte "delete", 0
KIcols:         .byte "iconcolours", 0
VOn:            .byte "on", 0
VAsk:           .byte "ask", 0
VReplace:       .byte "replace", 0
VSkip:          .byte "skip", 0
VNewer:         .byte "newer", 0
VNow:           .byte "now", 0
VName:          .byte "name", 0
VDate:          .byte "date", 0
VSize:          .byte "size", 0
VType:          .byte "type", 0
.if COLS80
VPanel:         .byte "panel", 0
.else
VList:          .byte "list", 0
.endif
VIcons:         .byte "icons", 0
VDetail:        .byte "detailed", 0
V16:            .byte "16", 0
V8:             .byte "8", 0
VOff:           .byte "off", 0
V1:             .byte "1", 0
V2:             .byte "2", 0
