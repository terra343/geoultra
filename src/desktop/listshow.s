; GeoUltra Desktop: the list's changes drawn (overlay 10; issues #12,
; #20: at 1 MHz a whole ListDraw takes about a second). ListShow after
; the cursor, the selection or the first entry shown changed: a list
; scrolled a few rows is moved on the screen by REU DMA (in 80 columns the
; background by the REU, the picture by the VDC's block copy), then only the
; rows that look otherwise than they were drawn (rowLook, list.s) are
; drawn again. PaneFlip: the other pane made active in the same way.
; What is on the screen afterwards is what ListDraw would have drawn,
; pixel for pixel (tests/desktop/d65.py). Own design and code.

        .include "geos.inc"
        .include "desktop.inc"

        .import ListDraw, Rows, Strip, Frame, Status, DrawRow, RowTexts, RowLook
        .import AlignTop, RowY, RowBox, RowEntry, Fetch, ListRCard, SelCount
        .import rowLook, listSeen, shownTop, selShown, sortPending, row, ry, top
        .import viewMode, tStatus, tSel, tCur, tIcons, rows, rowH, listTop, bottom
        .import listL, stripL, paneR, iconCard, cDesk, cIconP, pathY
        .import Blank, Paint, px0, px1, py0, py1, pcol, FullSpan, text
        .import CellPos, CellBox, CellName, cellY, DrawCell, step
        .import nameX, NameClip, paneDim, Other, CdPath, FreeRead, lettersDue, freeOK, freeVal, freeMB
.if COLS80
        .import BackOnly, RowShow
.endif
        .export Ov_ListShow, Ov_PaneFlip

ST_UNDERLINE    = 2             ; tCur: the cursor a line under the name
DIRTY           = $FF           ; rowLook: to be drawn whatever it looks like
MOVE_LEAST      = 3             ; rows left on the screen that a move is for
LINE_BYTES      = 320           ; a card row of the bitmap
buf             = text          ; (side.s: free while the list is drawn)

p1      = r5                    ; Move: a card row in the foreground
p2      = r6                    ; and in the background

        .segment "OV10"

; Ov_ListShow (the last call of listin.s's routines; list.s RightPress):
; the screen made to show top, cur and the selection as they are now. X
; = the double-click count to start once it is drawn, 0 none. C clear.
; Destroys A, X, Y, r0-r15, row.
Ov_ListShow:
        stx clicks
        jsr Show
        lda clicks
        beq :+
        sta dblClickCount
:       clc
        rts

Show:
        jsr Seen
        bcs AllList
        lda viewMode            ; the icon view: all its cells, not what is
        cmp #VIEW_ICONS         ; above and below them
        bne :+
        jsr AlignTop
        lda top
        cmp shownTop
        bne @page
        lda top+1
        cmp shownTop+1
        bne @page
        jsr Cells
        jmp Count
@page:  jsr Page
        jmp @strip
:       lda top                 ; d = the rows to go on (or back)
        sec
        sbc shownTop
        sta d
        lda top+1
        sbc shownTop+1
        sta d+1
        ora d
        beq @same
        lda tSel                ; (rows with colours of their own: all)
        cmp #ST_BAR
        beq AllList
        lda tCur
        cmp #ST_MARK
        beq AllList
        jsr Move
        bcc :+
        jsr Page
        jmp @strip
:       jsr Changed
@strip: jsr Strip
        jmp Count
@same:  jsr Changed
        ; (falls into Count)

; Count: the status line, when the selection's size changed.
Count:  jsr SelCount
        cmp selShown
        bne :+
        cpx selShown+1
        beq @end
:       jmp Status              ; (nothing when the theme has none)
@end:   rts
AllList:
        jmp ListDraw

; Seen: C clear when the list is on the screen as list.s's record of it
; says (listSeen, shownTop, rowLook); C set: ListDraw has to draw it
; (not drawn since it was read).
Seen:   lda listSeen
        beq @no
        lda sortPending
        bne @no
        clc
        rts
@no:    sec
        rts

; Page: all rows drawn anew: their area cleared, the lines round it that
; lie in its cells again (Frame).
Page:   jsr ListCards
        lda listTop
        lsr a
        lsr a
        lsr a
        sta py0
        lda bottom
        lsr a
        lsr a
        lsr a
        sta py1
        lda viewMode            ; (the icon view's cells have colours by type)
        cmp #VIEW_ICONS
        bne :+
        lda cDesk
        sta pcol
        jsr Paint
:       jsr Blank
        ldx listTop             ; the line above: the first row's gap
        dex
        stx r2L
        stx r2H
        jsr Wipe
        jsr Rows
        jmp Frame

; ListCards: px0, px1 = the rows' first and last card.
ListCards:
        lda listL
        lsr a
        lsr a
        lsr a
        sta px0
        jsr ListRCard
        sta px1
        rts

; Wipe: lines r2L-r2H of the rows' width cleared (from x 1 in the left
; pane: the frame's line is at 0). Destroys A, X, Y, r3-r8, r11.
Wipe:   lda #0
        sta r3H
        jsr SetPattern
        lda listL
        bne :+
        lda #1
:       sta r3L
        lda stripL
        sec
        sbc #1
        sta r4L
        lda stripL+1
        sbc #0
        sta r4H
        jmp Rectangle

; Changed: the rows that look otherwise than drawn (rowLook), drawn
; again: first all of them cleared, then each drawn from the top down.
; A name's last lines lie in the next row (two with 8-pixel rows, one with 9:
; list.s RowBase): a row that stays keeps them (the window's bottom),
; and what the row above has in a cleared one is drawn first (Tail).
Changed:
        ldx #0
        stx row
        stx under
@look:  jsr RowLook             ; dirty: not what it was, or the underline
        ldx row                 ; of the row above lies in it
        ldy rowLook,x
        sty old
        cmp old
        php
        ora old
        tay                     ; (Y = both looks)
        lda under
        plp
        beq :+
        lda #DIRTY
:       sta dirty,x
        ldx #0
        cmp #0
        beq :+
        lda tCur
        cmp #ST_UNDERLINE
        bne :+
        tya
        and #LOOK_CUR
        beq :+
        dex
:       stx under
        ldx row
        lda dirty,x
        beq @next
        jsr Clear
@next:  inc row
        lda row
        cmp rows
        bcc @look
        lda #0
        sta row
@draw:  ldx row
        lda dirty,x
        beq @on
        txa
        beq :+                  ; (the first row: none above)
        lda dirty - 1,x
        bne :+
        jsr Tail
:       jsr RowEntry
        bcs @on                 ; (past the end: cleared)
        jsr Fetch
        ldx row                 ; the next row stays: not into it
        inx
        cpx rows
        bcs :+
        lda dirty,x
        bne :+
        lda row
        jsr RowY
        clc
        adc #7
        sta windowBottom
:       jsr DrawRow
        lda #SC_PIX_HEIGHT - 1
        sta windowBottom
@on:    inc row
        lda row
        cmp rows
        bcc @draw
        rts

; Cells: Changed for the icon view: the cells that look otherwise than
; drawn, cleared and drawn again. In 40 columns a name's last line lies in
; the cell below (step cells on), as a row's: kept in one that stays, drawn
; first in a cleared one whose neighbour above stays. (In 80 columns a name
; lies in its cell.)
Cells:  ldx #0
        stx row
@look:  jsr RowLook
        ldx row
        eor rowLook,x
        sta dirty,x
        beq @next
        jsr CellPos
        jsr CellBox
        lda #0
        jsr SetPattern
        jsr Rectangle
@next:  inc row
        lda row
        cmp rows
        bcc @look
        lda #0
        sta row
@draw:  ldx row
        lda dirty,x
        beq @on
.if COLS80 = 0
        txa                     ; the name above
        sec
        sbc step
        bcc @below              ; (none)
        tax
        lda dirty,x
        bne @below
        stx old
        jsr CellPos
        lda cellY
        sta windowTop
        lda row
        pha
        lda old
        sta row
        jsr RowEntry            ; (there: this one is after it)
        jsr Fetch
        jsr CellPos
        jsr CellName
        pla
        sta row
        lda #0
        sta windowTop
@below: jsr CellPos
        lda row                 ; the cell below stays: not into it
        clc
        adc step
        tax
        cpx rows
        bcs @keep
        lda dirty,x
        bne @cell
@keep:  lda cellY
        clc
        adc #ICON_CELL_H - 1
        sta windowBottom
@cell:
.endif
        jsr RowEntry            ; (there: past the end nothing changes)
        jsr Fetch
        jsr DrawCell
        lda #SC_PIX_HEIGHT - 1
        sta windowBottom
@on:    inc row
        lda row
        cmp rows
        bcc @draw
        rts

; Clear: row `row` cleared as ListDraw leaves it: its lines, its
; colours (the desk's, the icon column's; old: its look until now).
Clear:  ldx row                 ; (an empty row has its look now)
        lda #0
        sta rowLook,x
        txa
        jsr RowY
        sta ry
        jsr RowBox              ; (r2: its lines)
        jsr Wipe
        jsr ListCards
        lda ry
        lsr a
        lsr a
        lsr a
        sta py0
        sta py1
        lda tCur                ; (the mark's colour: the whole line's
        cmp #ST_MARK            ; cells)
        bne :+
        lda old
        and #LOOK_CUR
        beq :+
        lda ry
        clc
        adc #7
        lsr a
        lsr a
        lsr a
        sta py1
:       lda cDesk
        sta pcol
        jsr Paint
        lda tIcons              ; (a row never shares a cell row with the
        bne @end                ; line under the path or the bottom line:
        lda iconCard            ; Derive, theme.s; #35)
        sta px0
        sta px1
        lda cIconP
        sta pcol
        jmp Paint
@end:   rts

; Tail: of the row above `row`, which stays, the lines of its texts that
; lie in this one.
Tail:   lda row
        jsr RowY
        sta ry
        jsr RowBox
        lda r2L
        sta windowTop
        dec row
        lda row
        jsr RowY
        sta ry
        jsr RowEntry
        bcs :+
        jsr Fetch
.if COLS80
        jsr BackOnly
        jsr RowTexts
        jsr RowShow
.else
        jsr RowTexts
.endif
:       inc row
        lda #0
        sta windowTop
        rts

; Move: the rows moved on the screen by d rows (their first pixel row
; and all: the rows' lines from one above listTop with 9-pixel rows), C
; clear; C set when too few would stay (nothing moved). rowLook goes
; along; rows to be drawn are DIRTY: those that come into view, the
; first and last (letters of a row now gone hang into them, or out of
; them), the cursor's (its dots go by the screen's lines).
; The card rows go through the REU: stashed whole from the foreground,
; fetched back sh lines on into both screens. A line of a card comes
; from the card row it falls in or from the next: the more frequent of
; the two by the DMA for all, the others then by the CPU. Destroys A,
; X, Y, r0-r8, r11, buf.
Move:   lda d
        ldx d+1
        beq @down               ; (0 to 255 on)
        inx
        bne @no                 ; (more than 255 back)
        eor #$FF                ; -d
        clc
        adc #1
        beq @no
@down:  sta n
        clc
        adc #MOVE_LEAST
        bcs @no
        cmp rows
        bcc @go
@no:    sec
        rts
@go:    jsr Looks
        lda #0                  ; sh = n * rowH
        ldx n
        clc
@mul:   adc rowH
        dex
        bne @mul
        sta sh
        lda #8                  ; lastY = the rows' last line, and firstY
        sec                     ; their first
        sbc rowH                ; (0, or -1 with 9-pixel rows)
        clc
        adc listTop
        sta firstY
        ldx rows
        sec
        sbc #1
        clc
@end:   adc rowH
        dex
        bne @end
        sta lastY
.if COLS80
        ; 80 columns: a line is 80 bytes of the background screen, 0 to 99
        ; from BACK_SCR_BASE, 100 to 199 from BACK_LOWER. All of it to the
        ; REU (bank 0, as Keep), each line back from sh on; in the
        ; VDC's own memory the VDC copies the line itself (CopyLine). From
        ; the end that the rows move to, so that no line is lost.
        jsr TempHideMouse       ; (until MainLoop draws it again)
        ldx #0
        ldy #<BACK_SCR_BASE
        lda #>BACK_SCR_BASE
        jsr HalfOut
        ldx #>HALF_BYTES
        ldy #<BACK_LOWER
        lda #>BACK_LOWER
        jsr HalfOut
        lda listL               ; the rows' bytes: two pixels a unit
        lsr a
        lsr a
        sta lineX
        lda stripL+1
        lsr a
        lda stripL
        ror a
        lsr a
        sec
        sbc lineX
        sta len
        lda firstY
        bit d+1
        bpl :+
        lda lastY
:       sta lineY
@y:     bit d+1                 ; from line y + sh, or y - sh
        bmi @up
        clc
        adc sh
        bcs @skip
        cmp lastY
        beq @fetch
        bcs @skip
        bcc @fetch              ; (always)
@up:    sec
        sbc sh
        bcc @skip
        cmp firstY
        bcc @skip
@fetch: jsr LineAt
        sta r1L
        sta from
        stx r1H
        stx from+1
        lda lineY
        jsr LineAt
        sta to
        stx to+1
        ldy lineY               ; its place in memory
        cpy #100
        bcc @upper
        clc
        adc #<(BACK_LOWER - HALF_BYTES)
        sta r0L
        txa
        adc #>(BACK_LOWER - HALF_BYTES)
        bcc @both               ; (always)
@upper: sta r0L
        txa
        adc #>BACK_SCR_BASE     ; (C clear)
@both:  sta r0H
        lda len
        sta r2L
        lda #0
        sta r2H
        sta r3L
        jsr FetchRAM
        jsr CopyLine
@skip:  lda lineY
        bit d+1
        bmi @less
        inc lineY
        cmp lastY
        bne @y1
        beq @moved              ; (always)
@less:  dec lineY
        cmp firstY
        beq @moved
@y1:    lda lineY
        jmp @y
@moved: bit d+1
        bmi :+
        lda firstY              ; (what the row that is gone left there:
        sta r2L                 ; the line above the first row's letters,
        sta r2H                 ; list.s RowBase)
        jsr Wipe
:
.else
        lda sh                  ; s = sh, or -sh (back)
        ldx #0
        bit d+1
        bpl :+
        eor #$FF
        clc
        adc #1
        dex
:       sta s
        stx s+1
        and #7                  ; r = s & 7, q = s / 8 (rounded down)
        sta r
        lda s
        ldx #3
@q:     cpx #4                  ; (C clear)
        bit s+1
        bpl :+
        sec
:       ror a
        dex
        bne @q
        sta q                   ; (-23 to 23)
        ; base = 320 * q + r: the lines l < 8 - r of a card; base + 312:
        ; the others
        ldx #0
        stx base
        and #$FF
        bpl :+
        dex
:       stx base+1              ; q * 64 (16 bits, signed), + q * 256
        ldx #6
@x64:   asl a
        rol base+1
        dex
        bne @x64
        ora r                   ; (bits 0-5 are free)
        sta base
        lda base+1
        clc
        adc q
        sta base+1
        lda base                ; other = base + 312
        clc
        adc #<(LINE_BYTES - 8)
        sta other
        lda base+1
        adc #>(LINE_BYTES - 8)
        sta other+1
        lda #8                  ; the CPU's lines: 8 - r to 7 from other
        sec
        sbc r
        sta l0
        lda #8
        sta l1
        lda r
        cmp #5
        bcc @rows
        ldx #1                  ; or 0 to 7 - r from base
@ex:    lda base,x
        ldy other,x
        sta other,x
        tya
        sta base,x
        dex
        bpl @ex
        lda l0
        sta l1
        lda #0
        sta l0
@rows:  bit d+1                 ; the card rows: on: the first to the one
        bmi @back               ; with the last line that comes from a row
        lda lastY
        sec
        sbc sh
        ldx firstY
        inx                     ; (the line above listTop: its row is DIRTY)
        bne @cards              ; (always)
@back:  lda firstY              ; back: from the first line that does, on
        clc
        adc sh
        tax
        lda lastY
@cards: lsr a
        lsr a
        lsr a
        sta last
        txa
        lsr a
        lsr a
        lsr a
        sta card
        jsr Keep                ; the foreground's card rows to the REU
        jsr ListCards
        jsr CardAt              ; at = the first row's first byte
        lda px1                 ; len = the rows' bytes in a card row
        sec
        sbc px0
        adc #0                  ; (C set: + 1)
        asl a
        asl a
        asl a
        sta len
@card:  lda base                ; r1 = its source, into both screens
        ldx base+1
        jsr Source
        lda at
        sta r0L
        lda at+1
        clc
        adc #>SCREEN_BASE
        sta r0H
        sta p1+1
        jsr FetchRAM
        lda r0H
        sec
        sbc #>(SCREEN_BASE - BACK_SCR_BASE)
        sta r0H
        sta p2+1
        jsr FetchRAM
        lda r
        beq @next
        lda at
        sta p1
        sta p2
        lda other               ; the lines from the other card row
        ldx other+1
        jsr Source
        lda #<buf
        sta r0L
        lda #>buf
        sta r0H
        jsr FetchRAM
        ldx l0
@line:  txa
        tay
@byte:  lda buf,y
        sta (p1),y
        sta (p2),y
        tya
        clc
        adc #8
        tay
        cpy len
        bcc @byte
        inx
        cpx l1
        bcc @line
@next:  lda at
        clc
        adc #<LINE_BYTES
        sta at
        lda at+1
        adc #>LINE_BYTES
        sta at+1
        lda card
        inc card
        cmp last
        bcc @card
.endif
        lda top
        sta shownTop
        lda top+1
        sta shownTop+1
        ldx lastY               ; below the rows: nothing but the last
        inx                     ; one's letters, drawn anew with it
        stx r2L
        ldx bottom
        dex
        stx r2H
        jsr Wipe
        clc
        rts

; Looks (Move): rowLook n rows on or back (d's sign), DIRTY as above.
Looks:  bit d+1
        bmi @back
        ldy #0
        ldx n
@on:    lda #DIRTY
        cpx rows
        bcs :+
        lda rowLook,x
:       sta rowLook,y
        inx
        iny
        cpy rows
        bcc @on
        bcs @marks
@back:  lda rows
        tay
        sec
        sbc n
        tax                     ; (X = the row before Y's)
@bk:    dey
        bmi @marks
        lda #DIRTY
        dex
        bmi :+
        lda rowLook,x
:       sta rowLook,y
        jmp @bk
@marks: ldy rows
        dey
        lda #DIRTY
        sta rowLook,y           ; the last,
        ldx #0
        bit d+1                 ; the first (back: the one that was)
        bpl :+
        ldx n
.if COLS80
        bne :++                 ; (always)
:       ldy rowH                ; on, 9-pixel rows: only the line above its
        cpy #9                  ; own letters are the gone one's: Move wipes
        bne :+                  ; them, unless a selection covers them
        ldy rowLook
        beq @first
:       sta rowLook,x
@first: ldy rows
        dey
        lda #DIRTY
.else
:       sta rowLook,x
.endif
@cur:   lda rowLook,y           ; and the cursor's
        and #LOOK_CUR
        beq :+
        lda #DIRTY
        sta rowLook,y
:       dey
        bpl @cur
        rts

.if COLS80
; HalfOut (Move): a half of the background screen, at Y/A, to the REU's
; bank 0, page X. LineAt: A/X = line A's first byte of the rows, from the
; screen's start. Destroys Y (as StashRAM does).
HALF_BYTES      = 8000
BACK_LOWER      = $A040         ; (vdc.inc)
HalfOut:
        sta r0H
        sty r0L
        stx r1H
        lda #0
        sta r3L
        cpx #0
        beq :+
        lda #<HALF_BYTES
:       sta r1L
        lda #<HALF_BYTES
        sta r2L
        lda #>HALF_BYTES
        sta r2H
        jmp StashRAM
; CopyLine: len bytes in the VDC's memory from `from` to `to`, by its block
; copy. Interrupts off and the I/O visible meanwhile (vdc.inc's rule for
; code outside the kernal). Destroys A, X, Y.
CopyLine:
        php
        sei
        lda MMU_CONFIG
        pha
        and #<~MMU_NO_IO
        sta MMU_CONFIG
        ldx #VDCR_CONTROL
        jsr VdcAt
        lda VDC_DATA
        pha
        ora #VDC_COPY
        sta VDC_DATA
        ldy #COPY_REGS - 1
@reg:   ldx copyReg,y
        jsr VdcAt
        ldx copyVal,y
        lda from,x
        sta VDC_DATA
        dey
        bpl @reg
        ldx #VDCR_CONTROL       ; (ready: the copy is done)
        jsr VdcAt
        pla
        sta VDC_DATA
        pla
        sta MMU_CONFIG
        plp
        rts

; VdcAt: the VDC's register X selected and ready. Destroys N, V, Z.
VdcAt:  stx VDC_ADDR
:       bit VDC_ADDR
        bpl :-
        rts

TempHideMouse   = $C2D7         ; (GEOS 128's jump table)
MMU_CONFIG      = $FF00
MMU_NO_IO       = $01
VDC_ADDR        = $D600         ; (hw128.inc, vdc.inc)
VDC_DATA        = $D601
VDCR_CONTROL    = 24
VDC_COPY        = $80
; The registers from the last to the first: to, from, the count (starts it)
copyReg:        .byte 30, 33, 32, 19, 18
COPY_REGS       = * - copyReg
copyVal:        .byte len - from, 0, 1, to - from, to + 1 - from
LineAt: sta at                  ; * 5
        ldx #0
        stx at+1
        asl a
        rol at+1
        asl a
        rol at+1
        adc at                  ; (C clear)
        bcc :+
        inc at+1
:       ldx #4                  ; * 16
@m:     asl a
        rol at+1
        dex
        bne @m
        adc lineX                  ; (C clear)
        ldx at+1
        bcc :+
        inx
        clc
:       rts
.else
; Keep (Move): the foreground's card rows from listTop's to bottom's to
; the application's REU, bank 0 (MoveData's scratch area), each at its
; offset in the bitmap.
Keep:   lda card
        pha
        lda #0
        sta px0
        sta r0L
        sta r1L
        sta r3L
        lda listTop
        lsr a
        lsr a
        lsr a
        sta card
        jsr CardAt
        lda at
        sta r0L
        sta r1L
        lda at+1
        sta r1H
        clc
        adc #>SCREEN_BASE
        sta r0H
        lda bottom              ; r2 = (its card row + 1) * 320 - at
        lsr a
        lsr a
        lsr a
        sta card
        inc card
        jsr CardAt
        lda at
        sec
        sbc r1L
        sta r2L
        lda at+1
        sbc r1H
        sta r2H
        pla
        sta card
        jmp StashRAM

; CardAt: at = card * 320 + px0 * 8. Destroys A, X.
CardAt: lda #0
        sta at+1
        lda card                ; * 5 (below 128), + px0 / 8 ...
        asl a
        asl a
        adc card                ; (C clear)
        ldx #3                  ; * 8: * 40
@m1:    asl a
        rol at+1
        dex
        bne @m1
        adc px0                 ; (C clear)
        bcc :+
        inc at+1
:       ldx #3                  ; * 8
@m2:    asl a
        rol at+1
        dex
        bne @m2
        sta at
        rts

; Source: r1-r3L for FetchRAM: len bytes from at + A/X in bank 0.
Source: clc
        adc at
        sta r1L
        txa
        adc at+1
        sta r1H
        lda len
        sta r2L
        lda #0
        sta r2H
        sta r3L
        rts
.endif

; Ov_PaneFlip (panes.s PaneSwitch, two panes): the other pane made the
; active one, its folder the file engine's: the selection of the one
; that was hidden, the other's shown, both path lines inverted, the
; status line when the free space is another by now. C set when a pane
; is not on the screen as recorded (nothing done). Destroys A, X, Y,
; r0-r15.
Ov_PaneFlip:
        lda lettersDue          ; (the path lines not complete yet)
        bne @no
        ldx selShown+1          ; (another text on the status line)
        inx
        .assert STATUS_OTHER = $FF, error, "PaneFlip: inx"
        beq @no
        jsr Seen
        bcs @no
        jsr Other               ; (panes.s, SwapPane: not drawn)
        jsr Seen
        php
        jsr Other
        plp
        bcc :+
@no:    sec
        rts
:       inc paneDim             ; (IsSelected: none)
        jsr Changed
        dec paneDim
        jsr PathInv
        jsr Other
        jsr NameClip            ; (its names' right edge: ListDraw's work)
        jsr CdPath
        ldx #FREE_BYTES - 1     ; the free space as shown
@keep:  lda freeOK,x
        sta free,x
        dex
        bpl @keep
        jsr FreeRead
        inc paneDim             ; the pane's rows as they are drawn
        lda #0
        sta row
@snap:  jsr RowLook
        ldx row
        sta rowLook,x
        inc row
        lda row
        cmp rows
        bcc @snap
        dec paneDim
        jsr Changed
        jsr PathInv
        jsr SelCount
        sta selShown
        stx selShown+1
        ldx #FREE_BYTES - 1
@cmp:   lda freeOK,x
        cmp free,x
        bne @status
        dex
        bpl @cmp
        clc
        rts
@status:
        jsr Status
        clc
        rts

; PathInv: the active pane's path line inverted, with its disk name and
; drive letters: as list.s PaneMark, listin.s PaneRow and pnames.s
; Invert together leave it (the frame's line at x 0 stays).
PathInv:
        lda pathY
        sec
        sbc #7
        sta r2L
        clc
        adc #8
        sta r2H
        ldx listL
        bne :+
        inx
:       stx r3L
        lda #0
        sta r3H
        lda paneR+1
        sta r4H
        ldx paneR               ; (159 or 319: no borrow)
        dex
        stx r4L
        jmp InvertRectangle

; Scratch (set before use on every call)
clicks: .byte 0                 ; ListShow: the double-click count
d:      .word 0                 ; the rows to move, signed
n:      .byte 0                 ; and without its sign
under:  .byte 0                 ; Changed: the row above has the underline
old:    .byte 0                 ; a row's look until now
dirty:  .res ROW_LOOKS          ; Changed: the rows to draw
sh:     .byte 0                 ; Move: the lines moved,
s:      .word 0                 ; signed,
r:      .byte 0                 ; its lines within a card
q:      .byte 0                 ; and whole card rows
base:   .word 0                 ; from a byte to its source: most lines
other:  .word 0                 ; and lines l0 to l1 - 1
l0:     .byte 0
l1:     .byte 0
.if COLS80
from:   .word 0                 ; CopyLine: in the VDC's memory
to:     .word 0
lineX:  .byte 0                 ; Move: the rows' first byte in a line
lineY:  .byte 0                 ; the line
.endif
firstY: .byte 0                 ; the rows' first and last line
lastY:  .byte 0
card:   .byte 0                 ; the card row, the last one
last:   .byte 0
at:     .word 0                 ; its first byte's offset in the bitmap
len:    .byte 0                 ; its bytes
FREE_BYTES      = 4             ; list.s: freeOK, freeVal, freeMB
free:   .res FREE_BYTES
        .assert freeVal = freeOK + 1 && freeMB = freeOK + 3, lderror, "FREE_BYTES: list.s's order"
