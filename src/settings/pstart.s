; GeoUltra Settings: the Start page (overlay 8, ovl.s; the user's
; decisions of 2026-11-14, docs/design/DESIGN.md): the auto-exec files
; the cold start runs, in order: SETTINGS.INI [system] autoexec=/a/NAME
; lines (a path with its drive and folder; the kernal's autoexec.s reads
; them). A list (AUTO_MAX at most) with add, remove, up and down; add
; opens a browser of the GEOS drives (/a ... /e, their folders and their
; AUTO_EXEC files), a file chosen added at the list's end. Below the
; list: the device whose GEOULTRA folder is the home folder ([system]
; home=usb0 ... sd, or first: the first that has one, as without the
; key; the kernal's mount.s HomeDev, module 166; the user's decision of
; 2026-12-17; a device behind a hub or in a card reader in the place of a
; usb0-usb2 that is not there, HomeFill). Written with
; OK or Save, as the other pages. GeoUltra128 has a row more: the screen a
; start ends on ([system] columns=40 or 80; without it the 40/80 key's; the
; kernal's startpic.s, issue #167). Own design and code.

        .include "geos.inc"
        .include "engine.inc"
        .include "settings.inc"
        .include "texts.inc"

        .import ButtonDraw, OnButton, FileEngine, DrawPage, ChoiceDraw, ChoicePress
        .import IniFind, IniSet, IniDel, iniSkip, dirty, NoRoom
        .import TextWidth
        .import bpath, tpath, kinds, names, bOwner ; (settings.s: the core's buffers)
        .export Ov_StartDraw, Ov_StartPress

        .segment "ZEROPAGE"

sp:             .res 2          ; a name in the browser's list

        .segment "OV8"

; Ov_StartDraw: the list, or the browser while one is chosen.
Ov_StartDraw:
        lda mode
        beq :+
        jmp BrowseDraw
:       jsr HomeFill
        lda #<HomeRows          ; (the list's view: the home row below it)
        ldx #>HomeRows
        jsr ChoiceDraw
        jmp ListDraw

; Ov_StartPress: a click in the view in use.
Ov_StartPress:
        lda mode
        beq :+
        jmp BrowsePress
:       jsr HomeFill            ; (this overlay may have been read again)
        lda #<HomeRows          ; (its band, HOME_Y - 9 to + 2, is clear
        ldx #>HomeRows          ; of the list's box and the buttons)
        jsr ChoicePress
        jmp ListPress

; ======================================================================
; The list

; ListDraw: the title, the note, the list's box with the paths (the
; selected one inverted), the buttons.
ListDraw:
        lda #<(TX_BASE + T_STA_TITLE)
        ldx #>(TX_BASE + T_STA_TITLE)
        ldy #HEAD_Y
        jsr Line
        lda #<(TX_BASE + T_STA_NOTE)
        ldx #>(TX_BASE + T_STA_NOTE)
        ldy #NOTE_Y
        jsr Line
        jsr ListBox
        lda #$FF
        jsr FrameRectangle
        ldx #0
@r:     stx at
        txa
        jsr Entry               ; (C set: none)
        bcs @btn
        lda at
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
        lda at
        cmp sel
        bne :+
        jsr RowInvert
:       ldx at
        inx
        cpx #AUTO_MAX
        bcc @r
@btn:   stx count               ; (the entries)
        jsr Place
        lda #B_ADD
        jsr BtnDraw
        lda #B_REMOVE
        jsr BtnDraw
        lda #B_UP
        jsr BtnDraw
        lda #B_DOWN
        jmp BtnDraw

; ListPress: add, remove, up, down; a row selected (again: not).
ListPress:
        jsr Count
        jsr Place
        lda #B_ADD
        jsr BtnOn
        bcs :+
        lda count
        cmp #AUTO_MAX
        bcs @end
        jmp BrowseStart
:       lda #B_REMOVE
        jsr BtnOn
        bcs :+
        jmp Remove
:       lda #B_UP
        jsr BtnOn
        bcs :+
        lda sel
        beq @end                ; (the first: stays)
        cmp count
        bcs @end
        jmp Up
:       lda #B_DOWN
        jsr BtnOn
        bcs :+
        lda sel
        clc
        adc #1
        cmp count
        bcs @end                ; (the last: stays)
        lda sel
        jmp Down
:       jsr ListBox             ; a row?
        lda mouseYPos
        cmp r2L
        bcc @end
        cmp r2H
        bcs @end
        sec
        sbc #LIST_TOP + 1
        ldx #0
@div:   cmp #ROW_H
        bcc :+
        sbc #ROW_H
        inx
        bne @div
:       cpx count
        bcs @end
        cpx sel
        bne :+
        ldx #$FF
:       txa
        pha                     ; only the two rows change (not the page:
        lda sel                 ; about a second)
        jsr AutoInvert
        pla
        sta sel
        jmp AutoInvert
@end:   rts

; AutoInvert: the row of entry A inverted, when it is shown ($FF: none is).
AutoInvert:
        cmp #AUTO_MAX
        bcs @end
        jmp RowInvert
@end:   rts

; Place: the buttons right of "add" moved on when its text needs a wider
; button. Once per fetch of the overlay, which brings the records back to
; their first places with `placed` = 0; the page may be drawn and clicked
; many times in between. Destroys A, X, Y, r0.
Place:  lda placed
        bne @end
        inc placed
        lda #<(TX_BASE + T_STA_ADD)
        sta r0L
        lda #>(TX_BASE + T_STA_ADD)
        sta r0H
        jsr TextWidth
        sec
        sbc #ADD_W - 4          ; (widgets.s BTN_PAD)
        bcc @end
        sta tmp
        ldx #3 * 6              ; remove, up, down
@next:  lda BtnDefs,x
        clc
        adc tmp
        sta BtnDefs,x
        bcc :+
        inc BtnDefs + 1,x
:       txa
        sec
        sbc #6
        tax
        bne @next
@end:   rts

; Count: count = the autoexec= lines (AUTO_MAX at most).
Count:  ldx #0
@c:     stx count
        txa
        jsr Find
        bcs @end
        ldx count
        inx
        cpx #AUTO_MAX
        bcc @c
        stx count
@end:   lda #0
        sta iniSkip
        rts

; Entry: shown = autoexec= line A's path (cut to LIST_CHARS); C set when
; there is none. iniSkip 0 again.
Entry:  jsr Find
        bcs @none
        cmp #LIST_CHARS
        bcc :+
        lda #LIST_CHARS
:       tay
        lda #0
        sta shown,y
@c:     dey
        bmi @ok
        lda (r2),y
        sta shown,y
        jmp @c
@ok:    lda #0
        sta iniSkip
        clc
        rts
@none:  lda #0
        sta iniSkip
        sec
        rts

; Find: IniFind for autoexec= line A (r2 its value, A its length; C set:
; none). Leaves iniSkip = A.
Find:   sta iniSkip
        jsr Key
        jmp IniFind

; Key: r0 = "system", r1 = "autoexec".
Key:    lda #<SSystem
        sta r0L
        lda #>SSystem
        sta r0H
        lda #<KAuto
        sta r1L
        lda #>KAuto
        sta r1H
        rts

; Remove: the selected line taken out.
Remove: lda sel
        cmp count
        bcs @end
        sta iniSkip
        jsr Key
        jsr IniDel
        lda #0
        sta iniSkip
        lda #$FF
        sta sel
        jmp Changed
@end:   rts

; Up, Down: the selected line (A) swapped with the one before (Up) or
; after it (Down); the selection follows it.
Up:     sec
        sbc #1
Down:   sta at                  ; lines at and at + 1 swapped
        jsr Find                ; the first's value to tpath
        bcs @end
        jsr Copy
        lda at
        clc
        adc #1
        jsr Find                ; the second's to bpath (the browser's
        bcs @end                ; buffer: free here; no longer the
        tay                     ; Drives page's folder: bOwner 0, #76)
        lda #0
        sta bOwner
        sta bpath,y
@b:     dey
        bmi :+
        lda (r2),y
        sta bpath,y
        jmp @b
:
        lda at                  ; line at = the second's
        sta iniSkip
        jsr Key
        lda #<bpath
        sta r2L
        lda #>bpath
        sta r2H
        jsr IniSet
        bcs @room
        lda at
        clc
        adc #1
        sta iniSkip             ; line at + 1 = the first's
        jsr Key
        lda #<tpath
        sta r2L
        lda #>tpath
        sta r2H
        jsr IniSet
        bcs @room
        lda sel                 ; the selection with its line
        cmp at
        bne :+
        inc sel
        jmp Changed
:       dec sel
        jmp Changed
@room:  lda #0
        sta iniSkip
        jmp NoRoom
@end:   lda #0
        sta iniSkip
        rts

; Copy: tpath = the value at r2 (A its length).
Copy:   sta vlen
        tay
        lda #0
        sta tpath,y
@c:     dey
        bmi @end
        lda (r2),y
        sta tpath,y
        jmp @c
@end:   rts

; Changed: dirty, iniSkip 0, the page drawn again.
Changed:
        lda #0
        sta iniSkip
        lda #1
        sta dirty
        jmp DrawPage

; ======================================================================
; The browser: the GEOS drives, their folders and AUTO_EXEC files

; BrowseStart: from "/" (the drives).
BrowseStart:
        lda #'/'
        sta bpath
        lda #0
        sta bpath+1
        sta bOwner              ; (bpath no longer the Drives page's, #76)
        lda #1
        sta mode
        jsr ReadDir
        jmp DrawPage

; ReadDir: names = bpath's drives (A-E), folders and AUTO_EXEC files
; (".." first below "/"), bcount of them; top 0, nothing chosen.
ReadDir:
        lda #0
        sta bcount
        sta top
        lda #$FF
        sta bsel
        lda bpath+1             ; below "/": ".."
        beq :+
        lda #<DotDot
        sta r0L
        lda #>DotDot
        sta r0H
        lda #FE_K_FOLDER
        jsr AddR0
:       lda #<bpath
        sta r0L
        lda #>bpath
        sta r0H
        lda #FE_OPENDIR
        jsr FileEngine
        sta handle
        txa
        bne @end
@read:  lda bcount
        cmp #NAMES_MAX
        bcs @close
        lda #<info
        sta r1L
        lda #>info
        sta r1H
        lda #<ename
        sta r2L
        lda #>ename
        sta r2H
        lda #0
        sta r3L
        sta r3H
        ldy handle
        lda #FE_READDIR
        jsr FileEngine
        txa
        bne @close
        lda info + FI_KIND
        cmp #FE_K_DRIVE
        beq @add
        cmp #FE_K_FOLDER
        beq @add
        cmp #FE_K_GEOS
        bne @read
        lda info + FI_GTYPE
        cmp #AUTO_EXEC
        bne @read
        lda #FE_K_GEOS
@add:   pha
        lda #<ename
        sta r0L
        lda #>ename
        sta r0H
        pla
        jsr AddR0
        jmp @read
@close: lda #FE_CLOSE
        ldy handle
        jsr FileEngine
@end:   rts

; AddR0: the name at r0 (kind A) as the browser's next entry when it
; fits (NAME_LEN - 1 characters).
AddR0:  ldx bcount
        sta kinds,x
        jsr NameAt
        ldy #0
@c:     lda (r0),y
        sta (sp),y
        beq @ok
        iny
        cpy #NAME_LEN
        bcc @c
        rts
@ok:    inc bcount
        rts

; NameAt: sp = the browser's name X (X kept).
NameAt: txa
        pha
        lda #<names
        sta sp
        lda #>names
        sta sp+1
@m:     dex
        bmi @end
        lda sp
        clc
        adc #NAME_LEN
        sta sp
        bcc @m
        inc sp+1
        bne @m
@end:   pla
        tax
        rts

; BrowseDraw: the title, the folder, the entries (from top; a folder or
; drive with "/" after it), the chosen one inverted, the buttons.
BrowseDraw:
        lda #<(TX_BASE + T_STA_CHOOSE)
        ldx #>(TX_BASE + T_STA_CHOOSE)
        ldy #HEAD_Y
        jsr Line
        lda #<bpath
        ldx #>bpath
        ldy #NOTE_Y
        jsr Line
        jsr BrowseRows
        lda #B_OPEN
        jsr BtnDraw
        lda #B_CANCEL
        jsr BtnDraw
        lda #B_PGUP
        jsr BtnDraw
        lda #B_PGDN
        jmp BtnDraw

; BrowseRows: the list's frame and its rows from top.
BrowseRows:
        jsr ListBox
        lda #$FF
        jsr FrameRectangle
        ldx #0
@r:     stx at
        txa
        clc
        adc top
        cmp bcount
        bcs @btn
        tax
        jsr NameAt
        ldy #0
@c:     lda (sp),y
        sta shown,y
        beq :+
        iny
        cpy #LIST_CHARS
        bcc @c
:       lda kinds,x
        cmp #FE_K_GEOS
        beq :+
        lda #'/'
        sta shown,y
        iny
:       lda #0
        sta shown,y
        lda at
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
        ldx at
        txa
        clc
        adc top
        cmp bsel
        bne :+
        lda at
        jsr RowInvert
:       ldx at
        inx
        cpx #LIST_ROWS
        bcc @r
@btn:   rts

; BrowsePress: open, cancel, page up, down, an entry (chosen; again or
; open: a drive or folder entered, ".." up, a file added).
BrowsePress:
        lda #B_CANCEL
        jsr BtnOn
        bcs :+
        jmp Back
:       lda #B_OPEN
        jsr BtnOn
        bcs :+
        jmp Act
:       lda #B_PGUP
        jsr BtnOn
        bcs :+
        lda top
        sec
        sbc #LIST_ROWS
        bcs @top
        lda #0
@top:   sta top
        jmp Paged
:       lda #B_PGDN
        jsr BtnOn
        bcs :+
        lda top
        clc
        adc #LIST_ROWS
        cmp bcount
        bcs @end
        sta top
        jmp Paged
:       jsr ListBox
        lda mouseYPos
        cmp r2L
        bcc @end
        cmp r2H
        bcs @end
        sec
        sbc #LIST_TOP + 1
        ldx #0
@div:   cmp #ROW_H
        bcc :+
        sbc #ROW_H
        inx
        bne @div
:       txa
        clc
        adc top
        cmp bcount
        bcs @end
        cmp bsel
        beq Act
        pha                     ; only the two rows change (not the page:
        lda bsel                 ; about a second)
        jsr SelInvert
        pla
        sta bsel
        jmp SelInvert
@end:   rts

; SelInvert: the row of entry A inverted, when it is shown ($FF: none is).
SelInvert:
        sec
        sbc top
        cmp #LIST_ROWS
        bcs @end
        jmp RowInvert
@end:   rts

; Paged: the list alone drawn again.
Paged:  jsr ListBox
        lda #0
        jsr SetPattern
        jsr Rectangle
        jmp BrowseRows

; Act: the chosen entry: ".." up, a drive or folder entered, a file's
; path added as the list's last autoexec= line (back to the list).
Act:    ldx bsel
        cpx bcount
        bcs @stay
        jsr NameAt
        lda kinds,x
        cmp #FE_K_GEOS
        beq @file
        ldy #0
        lda (sp),y
        cmp #'.'
        bne @into
        iny
        lda (sp),y
        cmp #'.'
        bne @into
        ldx #$FF                ; up: bpath to its last "/" ("/" stays)
@e:     inx
        lda bpath,x
        bne @e
@cut:   dex
        lda bpath,x
        cmp #'/'
        bne @cut
        txa
        bne :+
        inx                     ; ("/a" up: "/")
:       lda #0
        sta bpath,x
        jmp @read
@into:  jsr Join
        bcs @stay
@read:  jsr ReadDir
        lda #NOTE_Y - 8         ; another folder: its path, the list; the
        sta r2L                 ; title, the buttons stay
        lda #NOTE_Y + 2
        sta r2H
        lda #<LIST_X
        sta r3L
        lda #>LIST_X
        sta r3H
        lda #<(SCREEN_RIGHT - 1)
        sta r4L
        lda #>(SCREEN_RIGHT - 1)
        sta r4H
        lda #0
        jsr SetPattern
        jsr Rectangle
        lda #<bpath
        ldx #>bpath
        ldy #NOTE_Y
        jsr Line
        jmp Paged
@stay:  rts
@file:  jsr Join                ; bpath "/" name: the path
        bcs @end
        lda #$FF                ; a new autoexec= line (after the others)
        sta iniSkip
        jsr Key
        lda #<bpath
        sta r2L
        lda #>bpath
        sta r2H
        jsr IniSet
        bcc :+
        lda #0
        sta iniSkip
        jmp NoRoom
:       lda #0
        sta mode
        lda #$FF
        sta sel
        jmp Changed
@end:   rts

; Join: bpath "/" the name at sp (at "/": no second "/"); C set when it
; would not fit AUTO_LEN - 1 (the kernal's list).
Join:   ldx #$FF
@e:     inx
        lda bpath,x
        bne @e
        stx at
        cpx #1                  ; ("/": the name right after it)
        beq :+
        lda #'/'
        sta bpath,x
        inx
:       ldy #0
@c:     lda (sp),y
        sta bpath,x
        beq @ok
        inx
        iny
        cpx #AUTO_LEN - 1
        bcc @c
        ldx at
        lda #0
        sta bpath,x
        sec
        rts
@ok:    clc
        rts

; Back: the list again.
Back:   lda #0
        sta mode
        jmp DrawPage

; ======================================================================
; Shared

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

; BtnDraw, BtnOn: button A of BtnDefs: drawn; C clear when the pointer
; is on it.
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

; Line: the text at A/X at LIST_X, baseline Y.
Line:   sty r1H
        sta r0L
        stx r0H
        lda #<LIST_X
        sta r11L
        lda #>LIST_X
        sta r11H
        jmp PutString

; --- data

HEAD_Y          = 26
NOTE_Y          = 37
LIST_X          = PAGE_LEFT + 6
LIST_R          = 300
LIST_TOP        = 42
ROW_H           = 10
c128Flag        = $C013         ; the info block: $80 on a C128
LIST_ROWS       = 8             ; (AUTO_MAX; the home row below the box)
HOME_Y          = LIST_TOP + LIST_ROWS * ROW_H + 13
SCREEN_Y        = HOME_Y + 13   ; GeoUltra128: the screen it starts on (#167)
        .assert HOME_Y - 9 > LIST_TOP + LIST_ROWS * ROW_H + 2 && SCREEN_Y + 2 < BTN_Y, error, "pstart.s: the two rows between the list and the buttons"
LIST_CHARS      = 30
TEXT_X          = LIST_X + 4
AUTO_MAX        = 8             ; (the kernal's autoexec.s)
AUTO_LEN        = 64
BTN_Y           = 157
ADD_W           = 30            ; ("add": its width, Place)
B_ADD           = 0
B_REMOVE        = 1
B_UP            = 2
B_DOWN          = 3
B_OPEN          = 4
B_CANCEL        = 5
B_PGUP          = 6
B_PGDN          = 7
placed:         .byte 0         ; (Place: the records are moved)
BtnDefs:
        .word LIST_X
        .byte BTN_Y, ADD_W
        .word TX_BASE + T_STA_ADD
        .word LIST_X + 36
        .byte BTN_Y, 46
        .word TX_BASE + T_STA_REMOVE
        .word LIST_X + 88
        .byte BTN_Y, 24
        .word TX_BASE + T_STA_UP
        .word LIST_X + 118
        .byte BTN_Y, 38
        .word TX_BASE + T_STA_DOWN
        .word LIST_X
        .byte BTN_Y, 40
        .word TX_BASE + T_STA_OPEN
        .word LIST_X + 46
        .byte BTN_Y, 44
        .word TX_BASE + T_STA_CANCEL
        .word LIST_R + 4
        .byte LIST_TOP + 1, 14
        .word MinusB
        .word LIST_R + 4
        .byte LIST_TOP + LIST_ROWS * ROW_H - 11, 14
        .word PlusB

; HomeFill: on a C128 the row of its screen; the home row's devices, once each time this overlay is read:
; usb0-usb2 and sd, but a USB device that is there under another name
; ("usb12") takes the place of one that is not, from usb2 down; the one in
; the INI text too, there or not. Destroys A, X, Y, r0-r4.
HomeFill:
        lda filled
        beq :+
        rts
:       inc filled
        bit c128Flag
        bpl :+
        inc HomeRows
:
        lda #0                  ; first which of them are there, then the
        sta placing             ; others' places
        jsr HomeList
        inc placing
        jsr HomeList
        lda #<SSystem
        sta r0L
        lda #>SSystem
        sta r0H
        lda #<KHome
        sta r1L
        lda #>KHome
        sta r1H
        jsr IniFind
        bcs @end
        tax
        cpx #HOME_NAME_MAX + 1
        bcs @end
        ldy #0
@ch:    dex
        bmi @in
        lda (r2),y
        cmp #'A'                ; (as the Ultimate's names are shown)
        bcc :+
        ora #$20
:       sta ename,y
        iny
        bne @ch
@in:    lda #0
        sta ename,y
        jmp HomePlace
@end:   rts

; HomeList: HomePlace for each of the Ultimate's devices (the root
; listing's Ultimate folders; none without an Ultimate).
HomeList:
        lda #<RootName
        sta r0L
        lda #>RootName
        sta r0H
        lda #FE_OPENDIR
        jsr FileEngine
        sta handle
        txa
        bne @end
@read:  lda #<info
        sta r1L
        lda #>info
        sta r1H
        lda #<ename
        sta r2L
        lda #>ename
        sta r2H
        lda #0
        sta r3L
        sta r3H
        ldy handle
        lda #FE_READDIR
        jsr FileEngine
        txa
        bne @close
        lda info + FI_KIND
        cmp #FE_K_UDIR
        bne @read
        jsr HomePlace
        jmp @read
@close: lda #FE_CLOSE
        ldy handle
        jmp FileEngine
@end:   rts

; HomePlace: ename one of the row's devices: there. Else, when placing, in
; the place of the last USB one that is not there (none: not offered).
HomePlace:
        ldx #0
@dev:   stx at
        ldy #0
@ch:    lda UsbTs,x
        cmp ename,y
        bne @not
        inx
        iny
        cmp #0
        bne @ch
        ldx at
        inc UsbTs + HOME_NAME_MAX + 1,x
@end:   rts
@not:   lda at
        clc
        adc #HOME_LEN
        tax
        cpx #4 * HOME_LEN
        bcc @dev
        lda placing
        beq @end
        lda ename               ; (USB devices only; "first" is no device)
        cmp #'u'
        bne @end
        ldx #2 * HOME_LEN
@place: lda UsbTs + HOME_NAME_MAX + 1,x
        beq @free
        txa
        sec
        sbc #HOME_LEN
        tax
        bcs @place
        rts
@free:  inc UsbTs + HOME_NAME_MAX + 1,x
        ldy #0
@copy:  lda ename,y
        sta UsbTs,x
        beq @end
        inx
        iny
        cpy #HOME_NAME_MAX
        bcc @copy
        lda #0
        sta UsbTs,x
        rts

RootName:       .byte "/", 0
filled:         .byte 0
placing:        .byte 0
HOME_NAME_MAX   = 8             ; ("usb123l1"; mount.s DEV_NAME)
HOME_LEN        = HOME_NAME_MAX + 2 ; a name, its zero, and whether it is there

HomeRows:       .byte 1         ; (2 on a C128: HomeFill)
        .byte HOME_Y
        .word TX_BASE + T_STA_HOME, SSystem, KHome
        .byte 5, 0
        .word PAGE_LEFT + 48, TX_BASE + T_STA_FIRST, VFirst ; (written:
                                        ; home=first in the other device's INI
                                        ; sends the start back)
        .word PAGE_LEFT + 84, Usb0T, Usb0T
        .word PAGE_LEFT + 120, Usb1T, Usb1T
        .word PAGE_LEFT + 156, Usb2T, Usb2T
        .word PAGE_LEFT + 192, SdT, SdT
        .byte SCREEN_Y
        .word TX_BASE + T_STA_SCREEN, SSystem, KColumns
        .byte 3, 0
        .word PAGE_LEFT + 48, TX_BASE + T_STA_KEY, 0
        .word PAGE_LEFT + 120, TX_BASE + T_STA_40, V40 ; (its boxes
        .word PAGE_LEFT + 156, TX_BASE + T_STA_80, V80 ; under Home's)
KColumns:       .byte "columns", 0
V40:            .byte "40", 0
V80:            .byte "80", 0
VFirst:         .byte "first", 0        ; (the value; the devices' names are
UsbTs:                                  ; shown as they are written)
Usb0T:          .byte "usb0", 0, 0, 0, 0, 0, 0
Usb1T:          .byte "usb1", 0, 0, 0, 0, 0, 0
Usb2T:          .byte "usb2", 0, 0, 0, 0, 0, 0
SdT:            .byte "sd", 0, 0, 0, 0, 0, 0, 0, 0
        .assert * - UsbTs = 4 * HOME_LEN, error, "pstart.s: the devices' names"
KHome:          .byte "home", 0
MinusB:         .byte "-", 0
PlusB:          .byte "+", 0
SSystem:        .byte "system", 0
KAuto:          .byte "autoexec", 0
DotDot:         .byte "..", 0

mode:           .byte 0         ; 0 the list, 1 the browser
sel:            .byte $FF       ; the list's selected line
count:          .byte 0
at:             .byte 0
tmp:            .byte 0
vlen:           .byte 0
handle:         .byte 0
bcount:         .byte 0
bsel:           .byte $FF
top:            .byte 0
info:           .res 16
shown:          .res LIST_CHARS + 2
ename:          .res 61
