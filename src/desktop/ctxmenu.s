; GeoUltra Desktop: the context menu, Info and validate disk (overlay 7, ovl.s;
; docs/design/DESKTOP.md, "Toolbar and right-click": the user's decisions of
; 2026-11-11). The right mouse button (guMouse2, the 1351 driver) opens
; a menu at the pointer: open, open in new task, copy, cut, paste,
; rename, delete, info,
; favourite, new folder, copy and move to the other pane, validate disk. Popup draws it (in the menu bar's colours, a
; frame round it), follows the pointer (the item under it inverted) and
; returns the item clicked; the core does it (most actions are overlay
; 2's: an overlay calls no other). Info shows an entry's name, kind,
; size, date and GEOS class in a dialog (FE_STAT, so an Ultimate file's
; real size too). Own design and code.

        .include "geos.inc"
        .include "desktop.inc"

        .import MenuNeutral, Recover, Dialog, FileEngine, entryInfo, entryName
        .import EntryR0, MenuCells, ShadowCells, BusyPause, BusyResume
        .import px0, px1, py0, py1
        .import cur, count, Fetch, IsDotDot, IsImage, path
        .import RunE, appName, docShort, docDrive, Busy, Idle, Refresh
        .export Ov_Popup, Ov_Info, Ov_MakePS, Ov_Validate
Ov_Popup = Popup
Ov_Info = Info

ITEMS_N         = 13            ; (CTX_* in desktop.inc: their order)
ITEM_H          = 14            ; as GEOS's menus
BOX_W           = 112           ; ("install as system font", 2026-11-19)
BOX_H           = ITEMS_N * ITEM_H + 2
TEXT_DX         = 6             ; an item's text: from the box's left edge
TEXT_DY         = 10            ; its baseline below the item's top
KEY_ESC         = 27
NONE            = $FF
LINE_LEN        = 40            ; an Info line, at most
FULL_T          = 24
FULL_B          = 175
FULL_L          = 32
FULL_R          = 287
COM_TOP         = 90
COM_DY          = 11
COM_LINES       = 3
COM_W           = FULL_R - FULL_L - 24 ; a comment line's pixels
HDR_ICON        = 4             ; the header: its icon (a $BF packet),
HDR_AUTHOR      = $61           ; an application's author, a document's
HDR_PARENT      = $75           ; program (20 bytes each)
VR_WHAT         = 0             ; FE_VALIDATE's report (engine.inc)
VR_WHY          = 1
VR_T            = 2
VR_PT           = 4
VR_REC          = 6
VR_PAGE         = 7
VR_NAME         = 8
VR_FILES        = 25
VR_BLOCKS       = 27
VR_FREED        = 29
VR_ALLOC        = 31
VR_LEN          = 33
VE_OPEN         = 1
VE_DIRPAGE      = 3
VE_RECORD       = 6
NAME_SHOWN      = 26            ; Info's name: its first characters (bold,
                                ; within the dialog's 176 pixels)

O_CLASS         = $4D           ; a file header's class (permanent name)
APPL_DATA       = 7             ; GEOS file type

        .segment "OV7"

; Popup (list.s, RightPress): the context menu at the pointer; A = the
; item clicked (0 to ITEMS_N - 1), NONE when it was closed without one
; (a click outside it, RUN/STOP, ESC or the right button again). Runs
; its own loop (MainLoop waits meanwhile). Destroys A, X, Y, r0-r11.
Popup:  jsr IsPrinter
        lda dispBufferOn         ; (drawn on the foreground only: the
        sta bufSave             ; background keeps the desktop, which
        lda #ST_WR_FORE         ; Recover gives back)
        sta dispBufferOn
        jsr Place
        lda #<hdr               ; the menu bar's colours under it
        sta r0L
        lda #>hdr
        sta r0H
        jsr MenuNeutral
        jsr BoxRegs             ; cleared, framed
        lda #0
        jsr SetPattern
        jsr Rectangle
        jsr BoxRegs
        lda #$FF
        jsr FrameRectangle
        lda #0
        sta at
@item:  jsr ItemText            ; each item's text
        inc at
        lda at
        cmp #ITEMS_N
        bcc @item
        lda #NONE
        sta hover
        php                     ; (a press before the menu: not ours)
        sei
        lda pressFlag
        and #$FF - MOUSE_BIT
        sta pressFlag
        plp
@loop:  jsr Under               ; the item under the pointer inverted
        cmp hover
        beq @input
        pha
        lda hover
        jsr Invert              ; (the old one back; NONE: nothing)
        pla
        sta hover
        jsr Invert
@input: lda guMouse2            ; the right button again: closed
        and #$40
        beq :+
        php
        sei
        lda guMouse2
        and #$FF - $40
        sta guMouse2
        plp
        lda #NONE
        bne @close
:       jsr GetNextChar         ; RUN/STOP or ESC: closed
        cmp #KEY_STOP
        beq @none
        cmp #KEY_ESC
        beq @none
        lda pressFlag           ; the left button: pressed?
        and #MOUSE_BIT
        beq @loop
        php
        sei
        lda pressFlag
        and #$FF - MOUSE_BIT
        sta pressFlag
        plp
        lda mouseData
        bmi @loop               ; (a release: on)
        lda hover               ; pressed: the item where the pointer is
        jsr Invert              ; now (NONE outside), not the one last
        jsr Under               ; shown under it
        jmp @close
@none:  lda #NONE
@close: sta hover
        jsr BoxRegs             ; the screen and its colours back
        jsr Recover
        lda bufSave
        sta dispBufferOn
        lda hover
        rts

; Place: the box's corners at the pointer, kept on the screen (x0-x1,
; y0-y1), and hdr (a menu table's first 6 bytes) for MenuNeutral.
Place:  lda mouseXPos+1         ; x0 = min(pointer x, 319 - BOX_W)
        bne @right
        lda mouseXPos
        cmp #<(SCREEN_RIGHT - BOX_W)
        bcc :+
@right: lda #<(SCREEN_RIGHT - BOX_W)
:       sta x0
        clc
        adc #BOX_W
        sta x1
        lda #0
        adc #0
        sta x1+1
        lda mouseYPos           ; y0 = min(pointer y, 199 - BOX_H)
        cmp #199 - BOX_H
        bcc :+
        lda #199 - BOX_H
:       sta y0
        clc
        adc #BOX_H
        sta y1
        sta hdr+1
        lda y0
        sta hdr
        lda x0
        sta hdr+2
        lda #0
        sta hdr+3
        lda x1
        sta hdr+4
        lda x1+1
        sta hdr+5
        rts

; BoxRegs: r2-r4 = the box.
BoxRegs:
        lda y0
        sta r2L
        lda y1
        sta r2H
        lda x0
        sta r3L
        lda #0
        sta r3H
        lda x1
        sta r4L
        lda x1+1
        sta r4H
        rts

; IsPrinter: isPrn $80 when the cursor's entry is a printer driver
; (its "open" item reads "use as printer"), else 0; isImg $80 when it is
; a disk image on the Ultimate (its "open in new task" item reads
; "mount": opening goes into it, the user, 2026-11-16), else 0.
IsPrinter:
        lda #0
        sta isPrn
        sta isImg
        sta isFont
        sta isWrite
        lda count
        ora count+1
        beq @end
        lda cur
        ldx cur+1
        jsr Fetch
        lda entryInfo + FI_KIND
        cmp #K_UFILE
        bne @geos
        jsr IsImage             ; (mount.s)
        bcs @end
        lda #$80
        sta isImg
        rts
@geos:  cmp #K_GEOS
        bne @end
        lda entryInfo + FI_GTYPE
        cmp #FONT_TYPE
        beq @font
        cmp #APPL_DATA          ; a geoWrite 2.x document: "make PostScript"
        bne :+
        jsr IsWrite
        bcs @end
        lda #$80
        sta isWrite
        rts
:       cmp #PRINTER_FILE
        bne @end
        lda #$80
        sta isPrn
@end:   rts
@font:  lda #$80                ; a font: $C0 when in /f (installed)
        ldx path + 1
        cpx #'f'
        bne :+
        ldx path + 2
        bne :+
        lda #$C0
:       sta isFont
        rts

; IsWrite: C clear when the entry fetched (entryName in the current
; folder) is a geoWrite 2.x document: its header's class "Write Image
; V2" (FE_STAT reads the header into fileHeader).
IsWrite:
        jsr EntryR0             ; (a "/" in the name: #26)
        lda #<statBuf
        sta r1L
        lda #>statBuf
        sta r1H
        lda #0
        sta r2L
        sta r2H
        lda #FE_STAT
        jsr FileEngine
        txa
        bne @no
        ldx #WRITE_LEN - 1
:       lda fileHeader + O_CLASS,x
        cmp WriteClass,x
        bne @no
        dex
        bpl :-
        clc
        rts
@no:    sec
        rts

; Ov_MakePS (list.s TaskOrMount, item 1 on a document): a geoWrite 2.x
; document written as PostScript: its drive and folder made current
; (FE_SELECT: its short name in docShort, its drive in docDrive), then
; GU PostScript started from drive E with it (open.s RunE, resident:
; it leaves the desktop, which calls another overlay). C set: no
; geoWrite document (the caller opens it in a new task).
Ov_MakePS:
        jsr IsWrite
        bcc :+
        rts
:       jsr EntryR0             ; (a "/" in the name: #26)
        lda #<docShort
        sta r1L
        lda #>docShort
        sta r1H
        lda #FE_SELECT
        jsr FileEngine
        txa
        bne @end
        lda curDrive
        sta docDrive
        ldx #PS_APP_LEN         ; appName = "GU PostScript"
:       lda PsApp,x
        sta appName,x
        dex
        bpl :-
        jmp RunE                ; (back with C clear)
@end:   clc
        rts
WriteClass:     .byte "Write Image V2"
WRITE_LEN       = * - WriteClass
PsApp:          .byte "GU PostScript", 0
PS_APP_LEN      = * - PsApp - 1
TPost:          .byte "make PostScript", 0

; ItemText: item `at`'s text in its place.
ItemText:
        lda at
        jsr ItemTop
        clc
        adc #TEXT_DY
        sta r1H
        lda x0
        clc
        adc #TEXT_DX
        sta r11L
        lda #0
        sta r11H
        ldx at
        lda TextLo,x
        sta r0L
        lda TextHi,x
        sta r0H
        txa                     ; a printer driver's "open": "use as
        bne @img                ; printer" (what Open does with it)
        bit isPrn
        bpl @put
        lda #<TPrinter
        sta r0L
        lda #>TPrinter
        sta r0H
        bne @put                ; (always)
@img:   cpx #1                  ; a disk image's "open in new task":
        bne @put                ; "mount" (list.s TaskOrMount); a font's:
        bit isWrite             ; "install as system font", in /f
        bpl :+                  ; "uninstall" (fontact.s); a geoWrite
        lda #<TPost             ; document's: "make PostScript" (the
        sta r0L                 ; user, 2026-11-19: a new task is for
        lda #>TPost             ; applications)
        sta r0H
        bne @put                ; (always)
:       bit isFont
        bpl @mnt
        lda #<TInstall
        ldx #>TInstall
        bvc :+
        lda #<TUninst
        ldx #>TUninst
:       sta r0L
        stx r0H
        bne @put                ; (always)
@mnt:   bit isImg
        bpl @put
        lda #<TMount
        sta r0L
        lda #>TMount
        sta r0H
@put:   jmp PutString

; ItemTop: A = item A's top pixel row (y0 + 1 + A * ITEM_H).
ItemTop:
        tax
        lda y0
        clc
        adc #1
@add:   dex
        bmi @end
        clc
        adc #ITEM_H
        bne @add
@end:   rts

; Under: A = the item under the pointer, NONE when it is outside.
Under:  lda mouseXPos+1
        cmp x1+1                ; x0 <= x < x1 (x0 < 256)
        bcc :+
        bne @none
        lda mouseXPos
        cmp x1
        bcs @none
:       lda mouseXPos+1
        bne @y
        lda mouseXPos
        cmp x0
        bcc @none
@y:     lda mouseYPos           ; y0 < y < y1: (y - y0 - 1) / ITEM_H
        sec
        sbc y0
        beq @none
        bcc @none
        sbc #1
        ldx #0
@row:   cmp #ITEM_H
        bcc @got
        sbc #ITEM_H
        inx
        bne @row
@got:   txa
        cmp #ITEMS_N
        bcs @none
        rts
@none:  lda #NONE
        rts

; Invert: item A's row inverted (NONE: nothing).
Invert: cmp #NONE
        beq @end
        jsr ItemTop
        sta r2L
        clc
        adc #ITEM_H - 1
        sta r2H
        lda x0
        clc
        adc #1
        sta r3L
        lda #0
        sta r3H
        lda x1
        sec
        sbc #1
        sta r4L
        lda x1+1
        sbc #0
        sta r4H
        jmp InvertRectangle
@end:   rts

; --- Info ----------------------------------------------------------------

; Info (the context menu, the toolbar's info button): the entry under
; the cursor in a dialog: its name, kind, size, date and GEOS class
; (FE_STAT: the size an Ultimate listing leaves out too). A GEOS file:
; the full box (#60) with its icon, author or program and comment, from
; the header FE_STAT left in fileHeader. Nothing for ".." or an empty
; folder.
Info:   lda count
        ora count+1
        beq @end
        lda cur
        ldx cur+1
        jsr Fetch
        jsr IsDotDot
        beq @end
        ldx #0                  ; line1: the name in bold (cut to fit)
        lda #BOLDON
        sta line1
@name:  lda entryName,x
        beq @named
        sta line1 + 1,x
        inx
        cpx #NAME_SHOWN
        bcc @name
@named: lda #PLAINTEXT
        sta line1 + 1,x
        lda #0
        sta line1 + 2,x
        jsr EntryR0             ; (a "/" in the name: #26)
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
        sta vErr                ; (Validate's: free here; Full needs 0)
        beq :+
        ldx #INFO_LEN - 1       ; (it failed: what the listing said)
@copy:  lda entryInfo,x
        sta info,x
        dex
        bpl @copy
:       jsr KindLine
        jsr SizeLine
        jsr DateLine
        jsr ClassLine
        lda info + FI_KIND
        cmp #K_GEOS
        bne :+
        lda vErr                ; (FE_STAT failed: fileHeader is another
        beq Full                ; file's, the small box)
:       lda #<infoDlg
        sta r0L
        lda #>infoDlg
        sta r0H
        jmp Dialog
@end:   rts

; Full: a GEOS file's full Info box (#60): the lines above, line6 its
; author (an application's, header $61) or its program (a document's,
; $75), the comment wrapped (Wrap); the box larger than DEF_DB_POS, its
; colour cells as theme.s Dialog sets them for that one.
Full:   jsr ByLine
        jsr Wrap
        lda #FULL_L / 8
        sta px0
        lda #(FULL_R + 8) / 8
        sta px1
        lda #FULL_T / 8
        sta py0
        lda #(FULL_B + 8) / 8
        sta py1
        jsr MenuCells
        jsr BusyPause
        lda #<fullDlg
        sta r0L
        lda #>fullDlg
        sta r0H
        jsr DoDlgBox
        jsr BusyResume
        lda #FULL_L / 8
        sta px0
        lda #(FULL_R + 8) / 8
        sta px1
        lda #FULL_T / 8
        sta py0
        lda #(FULL_B + 8) / 8
        sta py1
        jmp ShadowCells

; ByLine: line6 = "Author: " and header $61 (an application's author),
; for a document (APPL_DATA) "Program: " and $75 (the program that made
; it); empty when the field is.
ByLine: ldy #0
        sty line6
        ldx #HDR_AUTHOR
        lda #<AuthorWord
        sta r0L
        lda #>AuthorWord
        sta r0H
        lda info + FI_GTYPE
        cmp #APPL_DATA
        bne :+
        ldx #HDR_PARENT
        lda #<ProgWord
        sta r0L
        lda #>ProgWord
        sta r0H
:       lda fileHeader,x        ; (empty: no line)
        cmp #' ' + 1
        bcc @end
@w:     lda (r0),y
        beq @name
        sta line6,y
        iny
        bne @w
@name:  lda #20                 ; (the field: 20 bytes)
        sta tmpY
@ch:    lda fileHeader,x
        cmp #' '                ; (a control character or 0: its end)
        bcc @zero
        sta line6,y
        iny
        inx
        dec tmpY
        bne @ch
@zero:  lda #0
        sta line6,y
@end:   rts

; Wrap: the comment (header $A0-$FF, its last byte made 0) in COM_LINES
; lines of COM_W pixels at most, broken at a space (in a long word at a
; character, which is lost): the break becomes 0 in fileHeader itself
; (FE_STAT's copy, not written back), each line's start goes into
; fullDlg. Control characters become spaces.
Wrap:   ldx #COM_LINES - 1      ; no lines yet
@none:  stx wl
        lda #<Nothing
        ldy #>Nothing
        jsr Store
        ldx wl
        dex
        bpl @none
        lda #0
        sta fileHeader + $FF
        sta wl
        ldx #O_GHINFO_TXT
@line:  lda fileHeader,x
        beq @end
        stx ls
        lda #0
        sta ww
        lda #$FF                ; (no space yet; $FF holds the end)
        sta sp
@ch:    lda fileHeader,x
        beq @last
        cmp #' '
        bcs :+
        lda #' '
        sta fileHeader,x
:       cmp #' '
        bne :+
        stx sp
:       stx tmpX
        jsr GetCharWidth
        ldx tmpX
        clc
        adc ww
        bcs @break
        cmp #COM_W
        bcs @break
        sta ww
        inx
        bne @ch
@last:  jsr StoreLs
@end:   rts
@break: ldy sp                  ; at the line's last space, else here
        cpy #$FF
        beq :+
        tya
        tax
:       lda #0
        sta fileHeader,x
        jsr StoreLs
        inx
        inc wl
        lda wl
        cmp #COM_LINES
        bcc @line
        rts

; StoreLs: line wl starts at fileHeader + ls. Store: at A/Y. Keeps X.
StoreLs:
        lda ls
        ldy #>fileHeader
Store:  stx tmpX                ; (X kept: through tmpX)
        ldx wl
        pha
        lda ComOff,x
        tax
        pla
        sta fullDlg,x
        tya
        sta fullDlg + 1,x
        ldx tmpX
        rts

; InfoArt (fullDlg's DB_USR_ROUT): the file's icon at the box's top left
; (when the header has one: a $BF packet, as iconview.s checks) and the
; comment's frame.
InfoArt:
        lda fileHeader + HDR_ICON
        cmp #$BF
        bne @frame
        lda #<(fileHeader + HDR_ICON)
        sta r0L
        lda #>(fileHeader + HDR_ICON)
        sta r0H
        lda #(FULL_L + 8) / 8
        sta r1L
        lda #FULL_T + 6
        sta r1H
        lda #3
        sta r2L
        lda #21
        sta r2H
        jsr BitmapUp
@frame: lda #FULL_T + COM_TOP
        sta r2L
        lda #FULL_T + COM_TOP + COM_LINES * COM_DY + 4
        sta r2H
        lda #<(FULL_L + 6)
        sta r3L
        lda #>(FULL_L + 6)
        sta r3H
        lda #<(FULL_R - 6)
        sta r4L
        lda #>(FULL_R - 6)
        sta r4H
        lda #$FF
        jmp FrameRectangle

; KindLine: line2 = "Kind: " and the entry's kind (GEOS files: by their
; GEOS type).
KindLine:
        lda #0                  ; (into line2)
        sta which
        ldy #0
        lda #<KindWord
        ldx #>KindWord
        jsr Cat
        ldx info + FI_KIND
        cpx #K_GEOS
        bne @kind
        lda info + FI_GTYPE     ; a GEOS file: its GEOS type's name
        cmp #GTYPES_N
        bcc :+
        lda #0
:       tax
        lda GLo,x
        pha
        lda GHi,x
        tax
        pla
        jmp CatEnd
@kind:  cpx #KINDS_N
        bcc :+
        ldx #KINDS_N - 1
:       lda KLo,x
        pha
        lda KHi,x
        tax
        pla
        jmp CatEnd

; SizeLine: line3 = "Size: " and the size: blocks on GEOS drives (and
; KB), bytes on the Ultimate (KB from 64 KB); empty for folders and
; drives.
SizeLine:
        lda #1                  ; (into line3)
        sta which
        ldy #0
        lda info + FI_KIND
        cmp #K_GEOS
        beq @blocks
        cmp #K_CBM
        beq @blocks
        cmp #K_UFILE
        beq @bytes
        jmp Empty
@blocks:
        jsr SizeWord
        lda info + FI_SIZE
        ldx info + FI_SIZE + 1
        jsr Decimal
        lda #<BlocksWord
        ldx #>BlocksWord
        jmp CatEnd
@bytes: jsr SizeWord
        lda info + FI_SIZE + 2  ; from 64 KB: in KB (bytes / 1024)
        ora info + FI_SIZE + 3
        bne @kb
        lda info + FI_SIZE
        ldx info + FI_SIZE + 1
        jsr Decimal
        lda #<BytesWord
        ldx #>BytesWord
        jmp CatEnd
@kb:    lda info + FI_SIZE + 1  ; bytes 1-3 >> 2
        sta numL
        lda info + FI_SIZE + 2
        sta numH
        lda info + FI_SIZE + 3
        lsr a
        ror numH
        ror numL
        lsr a
        ror numH
        ror numL
        lda numL
        ldx numH
        jsr Decimal
        lda #<KBWord
        ldx #>KBWord
        jmp CatEnd

; SizeWord: "Size: " into line3 (Y on).
SizeWord:
        lda #<SizeText
        ldx #>SizeText
        jmp Cat

; DateLine: line4 = "Date: 12 Nov 1986  21:42" for GEOS files (as their
; directory entry has it), else empty.
; Empty4: line4 empty (DateLine: no date).
Empty4: lda #0
        sta line4
        rts
DateLine:
        ldy #0
        lda info + FI_KIND
        cmp #K_GEOS
        bne Empty4
        lda info + FI_DATE + 1  ; (a month 1-12, else no date)
        beq Empty4
        cmp #13
        bcs Empty4
        lda #<DateWord
        ldx #>DateWord
        jsr Cat4
        lda info + FI_DATE + 2  ; day
        ldx #0
        jsr Dec4
        lda #' '
        jsr Put4
        lda info + FI_DATE + 1  ; month: its three letters ((m - 1) * 3)
        sec
        sbc #1
        sta tmpX
        asl a
        adc tmpX
        tax
        lda MonN,x
        jsr Put4
        lda MonN + 1,x
        jsr Put4
        lda MonN + 2,x
        jsr Put4
        lda #' '
        jsr Put4
        lda info + FI_DATE      ; year: 19yy from 80, else 20yy
        cmp #80
        lda #<1900
        ldx #>1900
        bcs :+
        lda #<2000
        ldx #>2000
:       clc
        adc info + FI_DATE
        bcc :+
        inx
:       jsr Dec4
        lda #' '
        jsr Put4
        jsr Put4
        lda info + FI_DATE + 3  ; hour, minute
        ldx #0
        jsr Dec4
        lda #':'
        jsr Put4
        lda info + FI_DATE + 4
        cmp #10
        bcs :+
        pha
        lda #'0'
        jsr Put4
        pla
:       ldx #0
        jsr Dec4
        lda #0
        sta line4,y
        rts

; ClassLine: line5 = "Class: " and a GEOS file's permanent name (its
; header's class, cut at its first zero or 20 characters), else empty.
ClassLine:
        lda #0
        sta line5
        lda info + FI_KIND
        cmp #K_GEOS
        bne @end
        ldy #0
        ldx #0
@w:     lda ClassWord,x
        beq @name
        sta line5,y
        inx
        iny
        bne @w
@name:  ldx #0
@ch:    lda fileHeader + O_GHFNAME,x
        beq @zero
        cmp #' '                ; (control characters: not shown)
        bcc @zero
        sta line5,y
        iny
        inx
        cpx #20
        bcc @ch
@zero:  lda #0
        sta line5,y
@end:   rts

; Empty: line3 empty.
Empty:  lda #0
        sta line3
        rts

; Cat: the text at A/X into line2 or line3 (which) from Y; CatEnd: the
; same, then its end. Y on.
Cat:    sta r0L
        stx r0H
        sty tmpY
        ldy #0
@ch:    lda (r0),y
        beq @end
        sty r1L
        ldy tmpY
        jsr PutL
        inc tmpY
        ldy r1L
        iny
        bne @ch
@end:   ldy tmpY
        rts
CatEnd: jsr Cat
        lda #0
        jmp PutL

; PutL: A into the line being built (line2 while which is 0, else
; line3) at Y. Keeps A, Y.
PutL:   ldx which
        beq :+
        sta line3,y
        rts
:       sta line2,y
        rts

; Cat4, Put4, Dec4: the same into line4.
Cat4:   sta r0L
        stx r0H
        sty tmpY
        ldy #0
@ch:    lda (r0),y
        beq @end
        sty r1L
        ldy tmpY
        sta line4,y
        inc tmpY
        ldy r1L
        iny
        bne @ch
@end:   ldy tmpY
        rts
Put4:   sta line4,y
        iny
        rts
Dec4:   jsr Digits
        ldx #0
@c:     lda digits,x
        beq @end
        jsr Put4
        inx
        bne @c
@end:   rts

; Decimal: A/X in decimal into the line being built (PutL) at Y; Y on.
Decimal:
        jsr Digits
        ldx #0
@c:     lda digits,x
        beq @end
        stx tmpX
        jsr PutL
        ldx tmpX
        iny
        inx
        bne @c
@end:   rts

; --- Validate disk (issue #11) -------------------------------------------

; Ov_Validate (geos > GeoUltra > validate disk; the context menu): the
; disk of the drive under the cursor (an entry of "/"), else of the
; current folder's drive, checked by FE_VALIDATE (src/kernal/enginevalid.s)
; with the hourglass; the report in Info's dialog: all well, the files
; and blocks and what the BAM written anew freed and took; an error, the
; file, the part, what is wrong with which block and the block before it
; (Super Validate 64/128's reports, by Paul B. Murdaugh, with his
; permission). The list read again after a BAM was written (Refresh,
; resident; the last call, as overlay code may not return into it).
Ov_Validate:
        jsr GotoFirstMenu
        lda #<path
        sta r0L
        lda #>path
        sta r0H
        lda count
        ora count+1
        beq @go
        lda cur
        ldx cur+1
        jsr Fetch
        lda entryInfo + FI_KIND
        cmp #K_DRIVE            ; a drive of "/": "/" and its letter
        bne @go
        lda #'/'
        sta vPath
        lda entryName
        sta vPath+1
        lda #0
        sta vPath+2
        lda #<vPath
        sta r0L
        lda #>vPath
        sta r0H
@go:    lda #<vRep
        sta r1L
        lda #>vRep
        sta r1H
        jsr Busy
        lda #FE_VALIDATE
        jsr FileEngine
        jsr Idle                ; (keeps X: the error)
        stx vErr
        jsr Clear5
        lda vErr
        bne @fail
        lda vRep + VR_WHAT
        beq @ok
        jmp VBad
@fail:  jsr Title
        lda #1
        jsr Line
        ldx #3                  ; the error's words (the last: any other)
        lda vErr
:       cmp ErrOf,x
        beq :+
        dex
        bne :-
:       lda ErrLo,x
        pha
        lda ErrHi,x
        tax
        pla
        jsr VCat
        jmp Show
@ok:    jsr Title
        lda #1                  ; "3 files, 107 blocks in use"
        jsr Line
        ldx #VR_FILES
        lda #<TFile
        ldy #>TFile
        jsr Count
        lda #<TCOMMA
        ldx #>TCOMMA
        jsr VCat
        ldx #VR_BLOCKS
        jsr Blocks
        lda #<TINUSE
        ldx #>TINUSE
        jsr VCat
        lda #2
        jsr Line
        lda #<TANEW
        ldx #>TANEW
        jsr VCat
        lda #3                  ; "1 block freed, 0 taken"
        jsr Line
        ldx #VR_FREED
        jsr Blocks
        lda #<TFREED
        ldx #>TFREED
        jsr VCat
        ldx #VR_ALLOC
        jsr Word
        lda #<TTAKEN
        ldx #>TTAKEN
        jsr VCat
        jsr Show
        jmp Refresh

; VBad: an error's report (the disk left as it was).
VBad:   cmp #VE_OPEN
        bne :+
        jsr Title
        lda #1
        jsr Line
        lda #<TOPEN
        ldx #>TOPEN
        jsr VCat
        jmp @left
:       lda vRep + VR_NAME      ; line 1: the file's name in bold, else the title
        bne :+
        jsr Title
        jmp @what
:       lda #0
        jsr Line
        lda #BOLDON
        jsr VCh
        lda #<(vRep + VR_NAME)
        ldx #>(vRep + VR_NAME)
        jsr VCat
@what:  lda #1                  ; line 2: the part
        jsr Line
        ldx vRep + VR_WHAT
        lda WhatLo-2,x
        pha
        lda WhatHi-2,x
        tax
        pla
        jsr VCat
        lda vRep + VR_WHAT
        cmp #VE_DIRPAGE
        bne :+
        lda vRep + VR_PAGE
        ldx #0
        jsr VNum
:       lda vRep + VR_WHAT
        cmp #VE_RECORD
        bne :+
        lda vRep + VR_REC
        ldx #0
        jsr VNum
:       lda #<TISBAD
        ldx #>TISBAD
        jsr VCat
        lda #2                  ; line 3: what is wrong with which block
        jsr Line
        ldx vRep + VR_WHY
        lda WhyLo-1,x
        pha
        lda WhyHi-1,x
        tax
        pla
        jsr VCat
        ldx #VR_T
        jsr VBlock
        ldx vRep + VR_WHY
        lda Why2Lo-1,x
        pha
        lda Why2Hi-1,x
        tax
        pla
        jsr VCat
        lda #3                  ; line 4: the block before it
        jsr Line
        lda vRep + VR_PT
        beq :+
        lda #<TBEFORE
        ldx #>TBEFORE
        jsr VCat
        ldx #VR_PT
        jsr VBlock
        jmp @left
:       lda #<TNONE
        ldx #>TNONE
        jsr VCat
@left:  lda #4                  ; line 5
        jsr Line
        lda #<TLEFT
        ldx #>TLEFT
        jsr VCat
        ; fall through
; Show: Info's dialog with the five lines.
Show:   lda #<infoDlg
        sta r0L
        lda #>infoDlg
        sta r0H
        jmp Dialog

; Clear5: the five lines empty. Destroys A.
Clear5: lda #0
        sta line1
        sta line2
        sta line3
        sta line4
        sta line5
        rts

; Title: line 1 = "validate disk" in bold.
Title:  lda #0
        jsr Line
        lda #BOLDON
        jsr VCh
        lda #<T11
        ldx #>T11
        jmp VCat

; Line: r14 = line A's start (0-4), vAt = 0.
Line:   tax
        lda LineLo,x
        sta r14L
        lda LineHi,x
        sta r14H
        lda #0
        sta vAt
        rts

; VCh: A added to the line (and its end). VCat: the text at A/X.
; Destroy A, X, Y.
VCh:    ldy vAt
        sta (r14),y
        iny
        sty vAt
        lda #0
        sta (r14),y
        rts
VCat:   sta r0L
        stx r0H
        lda #0
        sta vI
@ch:    ldy vI
        lda (r0),y
        beq @end
        jsr VCh
        inc vI
        bne @ch
@end:   rts

; VNum: A/X in decimal added. Word: the report's word at X.
VNum:   jsr Digits
        ldx #0
@c:     lda digits,x
        beq @end
        stx vI
        jsr VCh
        ldx vI
        inx
        bne @c
@end:   rts
Word:   lda vRep,x
        pha
        lda vRep + 1,x
        tax
        pla
        jmp VNum

; Count: the report's word at X and the noun A/Y, plural unless it is 1.
; Blocks: the noun "block". VBlock: the report's T/S at X.
Blocks: lda #<TBlock
        ldy #>TBlock
Count:  sta vNoun
        sty vNoun+1
        stx vI2
        jsr Word
        lda vNoun
        ldx vNoun+1
        jsr VCat
        ldx vI2
        lda vRep + 1,x
        bne :+
        lda vRep,x
        cmp #1
        beq @one
:       lda #'s'
        jmp VCh
@one:   rts
VBlock: stx vI2
        lda vRep,x
        ldx #0
        jsr VNum
        lda #'/'
        jsr VCh
        ldx vI2
        lda vRep + 1,x
        ldx #0
        jmp VNum

LineLo: .byte <line1, <line2, <line3, <line4, <line5
LineHi: .byte >line1, >line2, >line3, >line4, >line5
; the parts (VE_BORDER 2 to VE_FOLDER 8), the errors (VW_LINK 1 to
; VW_DEEP 4) and their ends; FileEngine's errors (0: any other)
WhatLo: .byte <W2, <W3, <W4, <W5, <W6, <W7, <W8
WhatHi: .byte >W2, >W3, >W4, >W5, >W6, >W7, >W8
WhyLo:  .byte <Y1, <Y2, <Y2, <Y4
WhyHi:  .byte >Y1, >Y2, >Y2, >Y4
Why2Lo: .byte <Z1, <Z2, <Z3, <TEND
Why2Hi: .byte >Z1, >Z2, >Z3, >TEND
ErrOf:  .byte 0, FE_NOT_SUPPORTED, WR_PR_ON, INSUFF_SPACE
ErrLo:  .byte <EDISK, <ENOTGEOS, <ELOCK, <ENOREU
ErrHi:  .byte >EDISK, >ENOTGEOS, >ELOCK, >ENOREU
W2:     .byte "the border block", 0
W3:     .byte "directory page ", 0
W4:     .byte "its header block", 0
W5:     .byte "its VLIR index", 0
W6:     .byte "VLIR record ", 0
W7:     .byte "the file", 0
W8:     .byte "the folder's header", 0
TISBAD: .byte " is bad", 0
Y1:     .byte "a link to ", 0
Y2:     .byte "block ", 0
Y4:     .byte "folders too deep at ", 0
Z1:     .byte ", off the disk", 0     ; (the longest line: "a link to
                                ; 255/255, off the disk", 31 characters
                                ; fit the box)
Z2:     .byte " cannot be read", 0
Z3:     .byte " is used twice", 0
TEND:   .byte 0
TBEFORE: .byte "the block before it: ", 0
TNONE:  .byte "no block before it", 0
TLEFT:  .byte "the disk is left as it was", 0
TOPEN:  .byte "the disk cannot be opened", 0
TCOMMA: .byte ", ", 0
TINUSE: .byte " in use", 0
TANEW:  .byte "the BAM written anew:", 0
TFREED: .byte " freed, ", 0
TTAKEN: .byte " taken", 0
ENOTGEOS: .byte "only drives A-D can be checked", 0
ELOCK:  .byte "drive E cannot be changed", 0
ENOREU: .byte "no REU bank free for the check", 0
EDISK:  .byte "a disk error", 0
TFile:  .byte " file", 0
TBlock: .byte " block", 0

        .include "digits.inc"   ; (Digits: shared with about.s)

; The menu's items (sentence case, the desktop's menus' words) in
; CTX_* order (desktop.inc).
TextLo: .byte <T0, <TN, <T1, <T2, <T3, <T4, <T5, <T6, <T7, <T8, <T9, <T10, <T11
TextHi: .byte >T0, >TN, >T1, >T2, >T3, >T4, >T5, >T6, >T7, >T8, >T9, >T10, >T11
T0:     .byte "open", 0
TMount: .byte "mount", 0
TInstall:       .byte "install as system font", 0
TUninst:        .byte "uninstall", 0
TPrinter:
        .byte "use as printer", 0
TN:     .byte "open in new task", 0
T1:     .byte "copy", 0
T2:     .byte "cut", 0
T3:     .byte "paste", 0
T4:     .byte "rename", 0
T5:     .byte "delete", 0
T6:     .byte "info", 0
T7:     .byte "favourite", 0
T8:     .byte "new folder", 0
T9:     .byte "copy to other", 0
T10:    .byte "move to other", 0
T11:    .byte "validate disk", 0
        .assert ITEMS_N = CTX_N, error, "an item per CTX_ code"

KindWord:       .byte "Kind: ", 0
SizeText:       .byte "Size: ", 0
DateWord:       .byte "Date: ", 0
ClassWord:      .byte "Class: ", 0
BlocksWord:     .byte " blocks", 0
BytesWord:      .byte " bytes", 0
KBWord:         .byte " KB", 0
; the kinds (FE_STAT's info: 0 root, 1 drive, 2 folder, 3 GEOS file,
; 4 CBM file, 5 Ultimate file, 6 Ultimate folder)
K0:     .byte "all drives", 0
K1:     .byte "drive", 0
K2:     .byte "folder", 0
K3:     .byte "GEOS file", 0
K4:     .byte "CBM file", 0
K5:     .byte "file on the Ultimate", 0
K6:     .byte "folder on the Ultimate", 0
KINDS_N = 7
KLo:    .byte <K0, <K1, <K2, <K3, <K4, <K5, <K6
KHi:    .byte >K0, >K1, >K2, >K3, >K4, >K5, >K6
; the GEOS types' names (HG2G: 0 non-GEOS ... 15 INPUT_128)
GTYPES_N = 16
GLo:    .byte <G0, <G1, <G2, <G3, <G4, <G5, <G6, <G7, <G8, <G9, <G10, <G11, <G12, <G13, <G14, <G15
GHi:    .byte >G0, >G1, >G2, >G3, >G4, >G5, >G6, >G7, >G8, >G9, >G10, >G11, >G12, >G13, >G14, >G15
G0:     .byte "GEOS file", 0
G1:     .byte "BASIC program", 0
G2:     .byte "machine code program", 0
G3:     .byte "data file", 0
G4:     .byte "system file", 0
G5:     .byte "desk accessory", 0
G6:     .byte "GEOS application", 0
G7:     .byte "GEOS document", 0
G8:     .byte "font", 0
G9:     .byte "printer driver", 0
G10:    .byte "input driver", 0
G11:    .byte "disk driver", 0
G12:    .byte "boot file", 0
G13:    .byte "temporary file", 0
G14:    .byte "auto-exec program", 0
G15:    .byte "input driver (128)", 0
MonN:   .byte "JanFebMarAprMayJunJulAugSepOctNovDec"

; Info's dialog: the name in bold, then four lines (measured: a line
; holds LINE_LEN characters, the dialog's text 176 pixels).
infoDlg:
        .byte DEF_DB_POS | 1
        .byte DBTXTSTR, TXT_LN_X, 14
        .word line1
        .byte DBTXTSTR, TXT_LN_X, 26
        .word line2
        .byte DBTXTSTR, TXT_LN_X, 38
        .word line3
        .byte DBTXTSTR, TXT_LN_X, 50
        .word line4
        .byte DBTXTSTR, TXT_LN_X, 62
        .word line5
        .byte OK, DBI_X_2, DBI_Y_2
        .byte 0

; The full Info box (#60): FULL_T-FULL_B x FULL_L-FULL_R; the icon at
; the top left, the name and kind beside it, the other lines below, the
; comment in a frame (COM_TOP below the box's top), OK under it.
fullDlg:
        .byte 1                 ; (its shadow's pattern; bit 7 clear: the
        .byte FULL_T, FULL_B    ; box's place follows)
        .word FULL_L, FULL_R
        .byte DB_USR_ROUT
        .word InfoArt
        .byte DBTXTSTR, 40, 14
        .word line1
        .byte DBTXTSTR, 40, 26
        .word line2
        .byte DBTXTSTR, 8, 46
        .word line3
        .byte DBTXTSTR, 8, 58
        .word line4
        .byte DBTXTSTR, 8, 70
        .word line5
        .byte DBTXTSTR, 8, 82
        .word line6
        .byte DBTXTSTR, 12, COM_TOP + COM_DY - 1
com1:   .word Nothing
        .byte DBTXTSTR, 12, COM_TOP + 2 * COM_DY - 1
com2:   .word Nothing
        .byte DBTXTSTR, 12, COM_TOP + 3 * COM_DY - 1
com3:   .word Nothing
        .byte OK, (FULL_R - FULL_L) / 8 - 7, FULL_B - FULL_T - 22
        .byte 0
ComOff: .byte com1 - fullDlg, com2 - fullDlg, com3 - fullDlg
        .assert * - ComOff = COM_LINES, error, "ctxmenu.s: a place per comment line"
Nothing:        .byte 0
AuthorWord:     .byte "Author: ", 0
ProgWord:       .byte "Program: ", 0

; Scratch (overlay data: fetched anew with the overlay; Info's dialog
; runs while it is in)
hdr:    .res 6
x0:     .res 1
x1:     .res 2
y0:     .res 1
y1:     .res 1
at:     .res 1
hover:  .res 1
which:  .res 1
bufSave:        .res 1
isPrn:  .res 1                  ; IsPrinter: $80 a printer driver
isImg:  .res 1                  ; IsPrinter: $80 a disk image
isFont: .res 1                  ; IsPrinter: $80 a font, $C0 one in /f
isWrite: .res 1                 ; IsPrinter: $80 a geoWrite 2.x document
statBuf: .res 16                ; (IsWrite: FE_STAT's info)
tmpX:   .res 1
tmpY:   .res 1
numL:   .res 1
numH:   .res 1
lead:   .res 1
digit:  .res 1
digits: .res 6
vPath:  .res 3                  ; Validate: "/" and a drive's letter
vRep:   .res VR_LEN             ; Validate: FE_VALIDATE's report
vErr:   .res 1                  ; Validate: FileEngine's error
vAt:    .res 1                  ; Validate: the place in the line
vI:     .res 1
vI2:    .res 1
vNoun:  .res 2
info:   .res INFO_LEN
line1:  .res NAME_SHOWN + 3
line2:  .res LINE_LEN
line3:  .res LINE_LEN
line4:  .res LINE_LEN
line5:  .res LINE_LEN
line6:  .res LINE_LEN
wl:     .res 1                  ; Wrap: the line, its start, its width,
ls:     .res 1                  ; its last space
ww:     .res 1
sp:     .res 1
