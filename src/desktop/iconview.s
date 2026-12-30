; GeoUltra Desktop: the icon view (docs/design/DESKTOP.md, "Decisions": the
; user, 2026-11-11). A grid of cells, CELL_W x CELL_H pixels, as many
; columns as fit beside the sidebar (5, or 6 with the narrow one) and as
; many rows as fit under the path line; each cell the entry's 24 x 21
; icon and its name centred under it (cut at the cell's edge). GEOS
; files show their header's own icon (FE_STAT; kept in the REU, so a
; folder's icons are read once), everything else the list's 8 x 8 icon
; three times as big. The list's code does the rest: in this view its
; `rows` is the cells on a page (Derive calls IconLayout), and `step`
; (a page's columns) makes scrolling move a whole row of cells. Core
; code: ListDraw, which draws the cells, is also called from overlays.
; Own design and code.

        .include "geos.inc"
        .include "desktop.inc"

        .import listL, listTop, bottom, rows, cur, row, RowEntry
        .import PutWhole
        .import RowLook, rowLook, entryInfo, entryName, IconFor, Icons, TextWidth
        .import EntryR0, EntryBack
        .import FileEngine, text, IsDotDot, stripL
        .import Paint, px0, px1, py0, py1, pcol, cIconT, cDesk, tByType, deskPrefs
        .export KindIcon, icon
        .export IconLayout, DrawCell, CellAt, IconsForget, step, bigOk
        .export gridCard, gridMargin
        .export CellPos, cellY, CellBox = Box, CellName = Name ; (listshow.s)

.if COLS80                      ; (units of two pixels:) 88 pixels, so that
CELL_W          = 44            ; five fit beside the sidebar, and a second
CELL_H          = 40            ; line for the names that need it (a quarter
NAME_LINE       = 9             ; of those on the applications disks)
.else
CELL_CARDS      = 5             ; a cell: 5 cards wide (the icon on 1-3)
CELL_W          = CELL_CARDS * 8
CELL_H          = ICON_CELL_H   ; the icon (21 rows), the name, a gap
.endif
ICON_W          = 3             ; cards
ICON_ROWS       = 21
ICON_LEN        = 1 + ICON_W * ICON_ROWS ; a BitmapUp packet: $BF, 63
ICON_PACKET     = $80 + ICON_W * ICON_ROWS ; (unique bytes, compacted)
NAME_BASE       = 30 - 2 * COLS80 ; the name's baseline in a cell
CACHE_BANK      = 6             ; (ovl.s: overlays $0000-$9FFF, history
CACHE_PAGE      = $B0           ; $A000-$AFFF; the icons from $B000)
CACHE_N         = (BIG_PAGE * 256 - CACHE_PAGE * 256) / 64 ; entries whose
                                ; icon is kept: 312 (to the big icons; 440
                                ; until 2026-11-19, the 9th overlay; 376
                                ; until 2026-12-17, the 10th)
SMALL_BYTES     = 9             ; icons.s: a packet byte and 8 rows
H_ICON          = 4             ; its icon: a $BF packet and 63 bytes

        .segment "OV1"          ; (theme.s's Derive, its only caller, is
                                ; overlay 1's: moved out of the full core,
                                ; 2026-11-19)

; IconLayout (theme.s, Derive, in the icon view): the grid's columns and
; rows, its first card, rows = the cells on a page, step = the columns.
; Destroys A, X, Y.
IconLayout:
        lda listL               ; the cards beside the sidebar
        lsr a
        lsr a
        lsr a
        sta first
        lda stripL+1            ; (the strip's card: stripL / 8)
        lsr a
        lda stripL
        ror a
        lsr a
        lsr a
        sec
        sbc first
        ldx #0
.if COLS80
        asl a                   ; (in half cards)
@col:   cmp #CELL_W / 4
        bcc :+
        sbc #CELL_W / 4
        inx
        bne @col
:       stx gridCols
        stx step
        lsr a
.else
@col:   cmp #CELL_CARDS
        bcc :+
        sbc #CELL_CARDS
        inx
        bne @col
:       stx gridCols
        stx step
.endif
        lsr a                   ; the cards left over: half on each side
        sta gridMargin          ; (kept: panes.s SetGeom puts the grid in
        clc                     ; the active pane, #77)
        adc first
        sta gridCard
        lda listTop             ; the grid's top on a cell row (the icons'
        clc                     ; colour cells their own: the colours by
        adc #7                  ; type, the user 2026-11-14)
        and #$F8
        sta gridTop
        lda bottom              ; the rows: (bottom + 1 - gridTop) / CELL_H
        sec
        sbc gridTop
        clc
        adc #1
        ldx #0
@row:   cmp #CELL_H
        bcc :+
        sbc #CELL_H
        inx
        bne @row
:       stx gridRows
        lda #0                  ; rows = the cells on a page
        ldy gridRows
@mul:   dey
        bmi :+
        clc
        adc gridCols
        jmp @mul
:       sta rows
        rts

        .segment "CODE"

; DrawCell (ListDraw, the icon view): cell `row` (its entry fetched):
; the icon, the name, the selection inverted, the cursor framed; its look
; into rowLook. Destroys A, X, Y, r0-r4, r11.
DrawCell:
        jsr CellPos
        jsr Tint
        jsr GetIcon
        lda #<icon
        sta r0L
        lda #>icon
        sta r0H
        ldx card
        inx
.if COLS80
        inx                     ; (a half card is a card of the screen)
.endif
        stx r1L
        ldx cellY
.if COLS80 = 0                  ; (80 columns: from the cell's first line, for
        inx                     ; the room of the name's second line)
.endif
        stx r1H
.if COLS80
        lda #ICON_W | $80       ; DOUBLE_B: only its pixels doubled, not
        sta r2L                 ; its place
        lda #ICON_ROWS
        sta r2H
        jsr $C142               ; BitmapUp
.else
        lda #ICON_W
        sta r2L
        lda #ICON_ROWS
        sta r2H
        jsr BitmapUp
.endif
        jsr Name
        jsr RowLook
        ldx row
        sta rowLook,x
        and #LOOK_SEL           ; selected: the cell inverted
        beq :+
        jsr Box
        jsr InvertRectangle
:       ldx row                 ; the cursor: a frame round the cell
        lda rowLook,x
        and #LOOK_CUR
        beq @end
        jsr Box
        lda #$FF
        jmp FrameRectangle
@end:   rts

; CellPos: card, cellX and cellY (its top left corner) of cell `row`.
; Destroys A, X, Y.
CellPos:
        lda row                 ; its column and row
        ldx #0
@div:   cmp gridCols
        bcc :+
        sbc gridCols
        inx
        bne @div
:       sta col
.if COLS80
        asl a                   ; in half cards: gridCard * 2 + col * 11
        asl a
        adc col
        adc gridCard
        asl a
        adc col
        sta card
        sta cellX
        lda #0
        sta cellX+1
.else
        asl a                   ; its card: gridCard + col * 5
        asl a
        adc col
        adc gridCard
        sta card
        sta cellX
        lda #0
        sta cellX+1
        asl cellX
        rol cellX+1
.endif
        asl cellX
        rol cellX+1
        asl cellX
        rol cellX+1
        txa                     ; its top: gridTop + row * CELL_H
        asl a
        asl a
        asl a
.if COLS80
        sta cellY
.endif
        asl a
        asl a
.if COLS80
        adc cellY
.endif
        adc gridTop
        sta cellY
        rts

; Tint: the icon's colour cells (cards card+1 to card+3, the cell's
; three top rows: cellY on a cell row) in its group's ink on the desk's
; paper (cIconT, the theme's icons-apps= ... lines; a group not set,
; icons-bytype=off or SETTINGS.INI iconcolours=off: the desk's colours). Groups: 0 applications (and auto-exec), 1 documents and
; other files, 2 desk accessories, 3 system files (fonts, drivers, boot),
; 4 folders and drives, 5 Ultimate files. Destroys A, X, Y.
Tint:   ldy #1                  ; (documents)
        lda entryInfo + FI_KIND
        cmp #K_GEOS
        bne @kind
        ldx entryInfo + FI_GTYPE
        cpx #16
        bcs @group
        ldy TypeGroup,x
        bpl @group              ; (always)
@kind:  ldy #4
        cmp #K_DRIVE
        beq @group
        cmp #K_FOLDER
        beq @group
        cmp #K_UDIR
        beq @group
        ldy #5
        cmp #K_UFILE
        beq @group
        ldy #1                  ; (a plain CBM file: as documents)
@group: ldx #ITYPE_NONE          ; (off in SETTINGS.INI, iconcolours=,
        lda deskPrefs           ; or in the theme, icons-bytype=: the
        and #PREF_PLAIN         ; desk's colours)
        ora tByType
        bne :+
        ldx cIconT,y
:       lda cDesk
        cpx #ITYPE_NONE
        beq :+
        and #$0F                ; ink << 4 | the desk's paper
        sta pcol
        txa
        asl a
        asl a
        asl a
        asl a
        ora pcol
:       sta pcol
.if COLS80
        lda card                ; (half cards card + 2 to card + 7: from an
        clc                     ; odd one half a colour cell more on both
        adc #2                  ; sides, empty there)
        lsr a
        sta px0
        lda card
        clc
        adc #7
        lsr a
        sta px1
.else
        ldx card
        inx
        stx px0
        inx
        inx
        stx px1
.endif
        lda cellY
        lsr a
        lsr a
        lsr a
        sta py0
        clc
        adc #2
        sta py1
        jmp Paint

; The group of each GEOS file type (Tint): 0 non-GEOS, BASIC, assembly,
; data, system, desk accessory, application, application data, font,
; printer, input, disk driver, boot, temporary, auto-exec, input 128.
TypeGroup:      .byte 1, 1, 1, 1, 3, 2, 0, 1, 3, 3, 3, 3, 3, 3, 0, 3

.if COLS80
; Name: entryName under the icon, centred (the icon is in the middle of the
; cell's first 40 units); one that is wider than the cell on two lines:
; broken after the last space, "-", "_", "." or "/" that leaves a first
; line that fits, else where the cell ends. The second is cut there.
Name:   lda #NAME_BASE
        sta tmp2                ; (the baseline)
        jsr NameR0
        jsr TextWidth
        jsr Fits
        bcs :+
        jmp @all
:       ldy #0                  ; the longest beginning that fits, and the
        sty breakAt             ; last good place in it
@try:   lda entryName,y
        beq @cut                ; (not reached: the whole does not fit)
        sty bits
        lda entryName + 1,y     ; the text up to and with character y
        pha
        lda #0
        sta entryName + 1,y
        jsr NameR0
        jsr TextWidth
        ldy bits
        pla
        sta entryName + 1,y
        jsr Fits
        bcs @cut
        lda entryName,y
        ldx #BREAKS_N - 1
@good:  cmp Breaks,x
        beq @here
        dex
        bpl @good
        bmi @more               ; (always)
@here:  iny
        sty breakAt
        dey
@more:  iny
        bne @try                ; (always)
@cut:   tya                     ; Y = the second line's first character
        beq @all                ; (not even one: as it is)
        lda breakAt
        beq @two
        pha                     ; the good place, unless what is after it is
        tya                     ; too wide for the second line
        pha
        lda breakAt
        jsr NameFrom
        jsr TextWidth
        pla
        tay
        pla
        jsr Fits
        bcs @two
        tay
@two:   tya
        pha
        lda entryName,y
        pha
        lda #0
        sta entryName,y
        sty bits
        jsr NameR0
        jsr Line
        ldy bits
        pla
        sta entryName,y
        lda #NAME_BASE + NAME_LINE
        sta tmp2
        pla
        jsr NameFrom
        jmp Line
@all:   jsr NameR0

; Line: the text at r0 centred, at most to the cell's right edge, its
; baseline tmp2 in the cell.
Line:   lda r0L
        pha
        lda r0H
        pha
        jsr TextWidth
        lda #0
        ldx r2H
        bne :+
        lda #40                 ; (40 - width) / 2, not left of the cell
        sec
        sbc r2L
        bcs @half
        lda #0
@half:  lsr a
:       sec                     ; (and one from its edge)
        adc cellX
        sta r11L
        lda cellX+1
        adc #0
        sta r11H
        lda cellX
        clc
        adc #CELL_W - 1
        sta rightMargin
        lda cellX+1
        adc #0
        sta rightMargin+1
        lda cellY
        clc
        adc tmp2
        sta r1H
        pla
        sta r0H
        pla
        sta r0L
        jmp PutWhole            ; (list.s: and the whole width again)

; NameR0: r0 = entryName. Fits: C clear when r2 units fit in a cell.
; NameFrom: r0 = entryName + A. Both keep X and Y, and Fits A too.
NameR0: lda #0
NameFrom:
        clc
        adc #<entryName
        sta r0L
        lda #0
        adc #>entryName
        sta r0H
        rts
Fits:   pha
        lda r2H
        cmp #1
        bcs :+
        lda r2L
        cmp #CELL_W - 1
:       pla                     ; (C kept)
        rts

Breaks: .byte " -_./"
BREAKS_N        = * - Breaks

.else
; Name: entryName centred under the icon (from the cell's left edge when
; it is wider than the cell, cut at its right edge).
Name:   lda #<entryName
        sta r0L
        lda #>entryName
        sta r0H
        jsr TextWidth           ; r2
        lda cellX
        clc
        adc #1
        sta r11L
        lda cellX+1
        adc #0
        sta r11H
        lda r2H
        bne @put
        lda r2L
        cmp #CELL_W - 2
        bcs @put
        lda #CELL_W - 2         ; (CELL_W - 2 - width) / 2 more
        sec
        sbc r2L
        lsr a
        clc
        adc r11L
        sta r11L
        bcc @put
        inc r11H
@put:   lda cellX               ; the cell's right edge
        clc
        adc #CELL_W - 2
        sta rightMargin
        lda cellX+1
        adc #0
        sta rightMargin+1
        lda cellY
        clc
        adc #NAME_BASE
        sta r1H
        lda #<entryName
        sta r0L
        lda #>entryName
        sta r0H
        jmp PutWhole            ; (list.s: and the whole width again)
.endif

; Box: r2-r4 = the cell's rectangle.
Box:    lda cellY
        sta r2L
        clc
        adc #CELL_H - 1
        sta r2H
        lda cellX
        sta r3L
        clc
        adc #CELL_W - 1
        sta r4L
        lda cellX+1
        sta r3H
        adc #0
        sta r4H
        rts

; CellAt (ListPress, the icon view): X = the cell under the pointer
; (mouseXPos, mouseYPos), C clear; C set when there is none.
CellAt: lda gridCard            ; x from the grid's left edge
        asl a
        asl a
        asl a
        sta tmp
        lda mouseXPos
        sec
        sbc tmp
        tay
        lda mouseXPos+1
        sbc #0
        bne @no                 ; (left of the grid, or far right)
        tya
        ldx #0
@col:   cmp #CELL_W
        bcc :+
        sbc #CELL_W
        inx
        bne @col
:       cpx gridCols
        bcs @no
        stx col
        lda mouseYPos
        sec
        sbc gridTop
        bcc @no
        ldx #0
@row:   cmp #CELL_H
        bcc :+
        sbc #CELL_H
        inx
        bne @row
:       cpx gridRows
        bcs @no
        lda col                 ; cell = row * columns + column
@mul:   dex
        bmi :+
        clc
        adc gridCols
        jmp @mul
:       tax
        clc
        rts
@no:    sec
        rts

; GetIcon: icon = the entry's 24 x 21 icon: a GEOS file's own (from the
; REU when read before; else its header, then kept), otherwise the
; list's 8 x 8 one three times as big.
GetIcon:
        lda entryInfo + FI_KIND
        cmp #K_GEOS
        bne @small
        jsr Slot                ; (C set: no place in the REU for it)
        bcs @read
        lda cached,x
        and mask
        beq @read
        jsr Regs
        jmp FetchRAM
@read:  jsr EntryR0             ; its header (FE_STAT, by its name in the
                                ; current folder; #26: a "/" in it)
        lda #<info
        sta r1L
        lda #>info
        sta r1H
        lda #0
        sta r2L
        sta r2H
        lda #FE_STAT
        jsr FileEngine
        jsr EntryBack           ; (its name drawn as it is; X kept)
        txa
        bne @small
        lda fileHeader + H_ICON
        cmp #ICON_PACKET        ; (an icon as GEOS writes it)
        bne @small
        lda #0                  ; its 63 bytes all zero: no picture, the
        ldx #ICON_LEN - 1       ; generic icon instead (an empty place
@any:   ora fileHeader + H_ICON,x   ; before; the user, 2026-11-27)
        dex
        bne @any
        tay
        beq @small
        ldx #ICON_LEN - 1
@copy:  lda fileHeader + H_ICON,x
        sta icon,x
        dex
        bpl @copy
        jsr Slot
        bcs @end
        lda cached,x
        ora mask
        sta cached,x
        jsr Regs
        jmp StashRAM
@end:   rts
@small:
; KindIcon (also the information panel's, infobox.s): icon = the entry's
; (entryInfo, entryName) by its kind.
KindIcon:
        jsr Generic
        bcs :+
        rts
:
.if COLS80 = 0
        jsr IconFor             ; (icons.s: none drawn big; three times)
        jmp Big
.else
        rts                     ; (BigFor has one for each)
.endif

; Generic: icon = the entry's 24 x 21 generic icon (tooldraw.s put them
; into the REU at the start), C clear; C set when it has none (or they
; are not there): ".." the parent folder; each USB device and sd their own;
; else by its 8 x 8 icon's kind (BigFor).
Generic:
        lda bigOk
        beq @none
        jsr IsDotDot
        bne :+
        lda #BIG_PARENT
        bne @fetch
:       lda entryInfo + FI_KIND
        cmp #K_DRIVE            ; an Ultimate root: its name longer than a
        bne @kind               ; drive letter
        lda entryName + 1
        beq @kind
        lda #BIG_SD
        ldx entryName
        cpx #'s'
        beq @fetch
        lda #BIG_USB
        bne @fetch
@kind:  jsr IconFor
        tax
        lda BigFor,x
        bmi @none
@fetch: sta slotLo              ; r1 = BIG_PAGE * 256 + n * 64
        lda #0
        sta slotHi
        jsr Regs
        lda r1H                 ; (Regs: CACHE_PAGE + n * 64; the big
        clc                     ; icons: BIG_PAGE + n * 64)
        adc #BIG_PAGE - CACHE_PAGE
        sta r1H
        lda #BIG_BANK
        sta r3L
        jsr FetchRAM
        clc
        rts
@none:  sec
        rts

; BigFor: the big icon for each 8 x 8 icon (icons.s's order), $FF none (a
; GEOS program, accessory or font without an icon of its own; 80 columns: as
; a file, for the core's room).
.if COLS80
NO_BIG = BIG_FILE
.else
NO_BIG = $FF
.endif
BigFor: .byte BIG_FOLDER, NO_BIG, BIG_FILE, NO_BIG, NO_BIG, BIG_IMAGE, BIG_FILE
        .byte BIG_DRIVE, BIG_DRIVE, BIG_USB, BIG_SD
BIG_FOLDER      = 0             ; (tools/dev/mkbigicons.py's order)
BIG_PARENT      = 1
BIG_DRIVE       = 2
BIG_FILE        = 3
BIG_IMAGE       = 4
BIG_USB         = 5
BIG_SD          = 6

; Slot: for the entry in row `row`: X = its byte in cached, mask = its
; bit, slotLo/Hi = its number; C set when it is past CACHE_N.
Slot:   lda row
        jsr RowEntry            ; A/X = its number
        sta slotLo
        stx slotHi
        cpx #>CACHE_N
        bcc :+
        bne @no
        cmp #<CACHE_N
        bcs @no
:       and #7
        tay
        lda #1
@b:     dey
        bmi :+
        asl a
        bne @b
:       sta mask
        lda slotHi              ; X = number / 8
        lsr a
        lda slotLo
        ror a
        lsr a
        lsr a
        tax
        clc
        rts
@no:    sec
        rts

; Regs: r0-r3L for the entry's icon in the REU (CACHE_BANK, $B000 + number * 64) <-> icon.
Regs:   lda #<icon
        sta r0L
        lda #>icon
        sta r0H
        lda slotLo              ; number * 64: (number << 6)
        sta r1L
        lda slotHi
        sta r1H
        ldx #6
@sh:    asl r1L
        rol r1H
        dex
        bne @sh
        lda r1H
        clc
        adc #CACHE_PAGE
        sta r1H
        lda #ICON_LEN
        sta r2L
        lda #0
        sta r2H
        lda #CACHE_BANK
        sta r3L
        rts

; IconsForget (list.s, ListRead: a folder read): no icon kept.
IconsForget:
        lda #0
        ldx #CACHE_N / 8 - 1
@clr:   sta cached,x
        dex
        bpl @clr
        rts

.if COLS80 = 0
; Big: icon = small icon A (icons.s) three times as big: each of its
; first 7 rows three times (21 rows), each pixel three wide (24).
Big:    sta tmp                 ; r4 = its rows: Icons + A * 9 + 1
        asl a
        asl a
        asl a
        adc tmp
        adc #<(Icons + 1)
        sta r4L
        lda #>(Icons + 1)
        adc #0
        sta r4H
        lda #ICON_PACKET
        sta icon
        ldx #1
        ldy #0
@row:   lda (r4),y
        jsr Triple
        lda #3
        sta tmp
@rep:   lda wide
        sta icon,x
        lda wide+1
        sta icon+1,x
        lda wide+2
        sta icon+2,x
        inx
        inx
        inx
        dec tmp
        bne @rep
        iny
        cpy #ICON_ROWS / 3
        bcc @row
        rts

; Triple: wide (3 bytes) = byte A with each bit three times. Keeps X, Y.
Triple: sta tmp2
        lda #8
        sta bits
@bit:   asl tmp2                ; (C: the bit)
        php
        rol wide+2
        rol wide+1
        rol wide
        plp
        php
        rol wide+2
        rol wide+1
        rol wide
        plp
        rol wide+2
        rol wide+1
        rol wide
        dec bits
        bne @bit
        rts
.endif

; Scratch in the end of side.s's text buffer: free while the list is
; drawn (its other users, the INI and theme files and the paths built
; for actions, are done by then; side.s lists them).
icon            = text + TEXT_MAX + 1 - ICON_LEN
info            = icon - 16

        .segment "DATA"

step:           .byte 1         ; scrolling: 1 (the list) or the columns
bigOk:          .byte 0         ; 1: the generic icons are in the REU

        .segment "BSS"

gridCols:       .res 1
gridRows:       .res 1
gridCard:       .res 1          ; the grid's first card
gridMargin:     .res 1          ; its cards from the list's left edge
                                ; (IconLayout; panes.s SetGeom, #77)
gridTop:        .res 1          ; its top (listTop on a cell row)
first:          .res 1
col:            .res 1
card:           .res 1
cellX:          .res 2
cellY:          .res 1
slotLo:         .res 1
slotHi:         .res 1
mask:           .res 1
tmp:            .res 1
tmp2:           .res 1
bits:           .res 1
.if COLS80
breakAt:        .res 1          ; Name: the second line's first character
.endif
.if COLS80 = 0
wide:           .res 3
.endif
cached:         .res CACHE_N / 8
        .assert ICON_LEN <= 64, error, "a cache slot holds 64 bytes"
