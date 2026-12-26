; GeoUltra Desktop: the sidebar's favourites and recent documents
; (docs/design/DESKTOP.md). Favourite folders are kept in
; SETTINGS.INI's [favourites] section, recent documents in RECENT.INI's
; [recent] section (both in the home folder, a path a line); the desktop
; reads them at its start (applications reuse its memory). Up to
; LIST_MAX of each: a favourite added at the end (the first dropped when
; full), a document opened goes to the top of the recent ones. Writing a
; file keeps its other lines (its section moves to the end): the text is
; read whole, written as a temporary file that then takes the old one's
; place (inifile.s). Without an Ultimate (VICE) the files cannot be read
; or written: the lists then live until the desktop starts again. A click on a favourite goes
; there, C=+click asks to remove it; a click on a recent document opens
; it in its folder; the right button opens a menu for the line (SideMenu,
; its items chosen by ctxmenu.s SidePop; #75). SETTINGS.INI's [desktop] lines are kept the same
; way (a third list, not shown): theme=, view=, clock=. The
; files themselves are read and written by inifile.s (overlay 4); the
; lists live here. Own code.

        .include "geos.inc"
        .include "desktop.inc"

        .include "texts.inc"
        .assert L_FAV = 0 && L_REC = 1, error, "SideLists: the headings' numbers"
        .import FileEngine, SideRedraw, SideHeading, SideItem, SideGap, SideArrows
        .import itemText, itemName, itemIcon, itemEject
        .import ThemeFiles, ThemeUse, ThemeTmp, viewMode
        .import ListRead, ListDraw, Fetch, IsSelected, Modifiers, mods
        .import IsDotDot
        .import Into, Document, Ask
        .import path, entryInfo, entryName, cur, count
        .import EscCh
        .import LoadAll, Save   ; (ovl.s: overlay 4, inifile.s)
        .import PrnUlt          ; (ovl.s: overlay 9, prnult.s)
        .export SideLoad, SideLists, SidePress, FavAdd, RecentAdd
        .export TaskOpen, Here, Join, work, docName, workLen, OpenHere
        .import ImgPath, ImgLocal, NameImg, AfterMount, Mount
        .import Open, TaskTake
        .import SidePop, SwapPane, TwoPanes, RootOf, Drive, Eject, MountOn, Validate
        .import ResizeFit, ResizeSize, MRemove, DriveInfo
        .export SideMenu, diskGiven
        .export text            ; (themefile.s reads and writes a theme in it)
        .export Setup, Slot, counts, which, at, wantTheme, wantView
        .export wantToolbar, wantPanes, sortMode, deskPrefs, sortPrev
        .import PanesOn
        .import tbMode, Derive
        .exportzp sp            ; (inifile.s, overlay 4, uses it)

        .segment "ZEROPAGE"

lp:             .res 2          ; the current list's first slot
sp:             .res 2          ; its section line ("[favourites]")

        .segment "CODE"

DefPrinter:     .byte "GU Epson FX-80", 0
DEF_PRN_LEN     = * - DefPrinter - 1

; SideLoad: the lists and the [desktop] wishes from the INI files
; (overlay 4, LoadAll), a theme's save that was cut short finished
; (overlay 7), THEMES made or listed (overlay 1), then the theme
; named there (GeoUltra when none) and its view, or the one named.
; Called here in turn: an overlay calls no other overlay.
SideLoad:
        lda PrntFilename        ; no printer yet: GU Epson FX-80 (drive E;
        bne :+                  ; docs/design/DESIGN.md "Printing"), unless
        ldx #DEF_PRN_LEN        ; printer= names another (LoadAll)
@def:   lda DefPrinter,x
        sta PrntFilename,x
        dex
        bpl @def
:       lda #$FF                ; nothing asked for yet
        sta wantView
        sta wantToolbar
        sta wantPanes
        jsr LoadAll
        jsr PrnUlt              ; (prnult.s: the Ultimate's printer set up
                                ; for the printer LoadAll named)
        lda wantToolbar         ; (before the theme: its layout follows)
        bmi :+
        sta tbMode
:       jsr ThemeTmp
        jsr ThemeFiles
        lda #<wantTheme
        ldx #>wantTheme
        ldy wantTheme
        bne :+
        lda #<DefaultTheme
        ldx #>DefaultTheme
:       sta r0L
        stx r0H
        jsr ThemeUse
        lda wantView            ; (a view named: it wins over the theme's)
        bmi :+
        sta viewMode
:       lda wantPanes           ; ("panes=2": two panes from the start,
        bmi :+                  ; panes.s)
        beq :+
        jsr PanesOn
:       jmp Derive              ; (the icon view: its grid; the panes')

; Setup: which = X; lp, sp for list X.
Setup:  stx which
        lda ListLo,x
        sta lp
        lda ListHi,x
        sta lp+1
        lda SectLo,x
        sta sp
        lda SectHi,x
        sta sp+1
        rts

; Slot: r6 = the current list's slot A (lp + A * 64).
Slot:   ldx #0
        stx r6H
        asl a                   ; (A < 4: A * 64 fits a byte)
        asl a
        asl a
        asl a
        asl a
        asl a
        clc
        adc lp
        sta r6L
        lda lp+1
        adc #0
        sta r6H
        rts

; --- Adding and removing -------------------------------------------------------

; FavAdd (file > add favourite, C=F): the cursor's entry when it is a
; selected folder, else the current folder, at the end of the
; favourites (the first dropped when full; one already there not added
; again); the sidebar drawn again, then saved (the user saw no reaction
; while saving first, 2026-11-06).
FavAdd: jsr Here                ; the current folder
        bcs @end
        lda count
        ora count+1
        beq @add
        lda cur
        ldx cur+1
        jsr IsSelected
        beq @add
        lda cur
        ldx cur+1
        jsr Fetch
        jsr IsDotDot            ; (".." selected: the current folder)
        beq @add
        lda entryInfo + FI_KIND
        cmp #K_FOLDER
        beq :+
        cmp #K_UDIR
        bne @add
:       jsr Join                ; the selected folder
        bcs @end
@add:   ldx #L_FAV
        jsr Setup
        jsr Find
        bcc @end                ; (there already)
        lda counts + L_FAV
        cmp #LIST_MAX
        bcc :+
        lda #0                  ; full: the first dropped
        jsr Remove
:       lda counts + L_FAV
        jsr Slot
        jsr Store
        inc counts + L_FAV
        jsr SideRedraw          ; shown first: the save takes a moment
        ldx #L_FAV
        jmp Save                ; (an error: kept until the next start)
@end:   rts

; RecentAdd (open.s, Document): entryName in the current folder at the
; top of the recent documents (moved there when it is in the list);
; saved. Not drawn: an application takes the screen next.
RecentAdd:
        jsr Here
        bcs @end
        jsr ImgPath             ; (a mounted image: its Ultimate path)
        jsr Join
        bcs @end                ; (too long: not kept)
        ldx #L_REC
        jsr Setup
        jsr Find
        bcs @new
        jsr Remove              ; (there: moved to the top)
@new:   lda counts + L_REC
        cmp #LIST_MAX
        bcc :+
        dec counts + L_REC      ; full: the last dropped
:       lda #0                  ; the others down a slot
        jsr Slot
        lda r6L
        sta r0L
        clc
        adc #PATH_LEN + 1
        sta r1L
        lda r6H
        sta r0H
        adc #0
        sta r1H
        lda counts + L_REC
        jsr Bytes
        jsr MoveData
        lda #0
        jsr Slot
        jsr Store
        inc counts + L_REC
        ldx #L_REC
        jmp Save                ; (an error: kept until the next start)
@end:   rts

; Remove: slot A of the current list (Setup) taken out, the ones after
; it up a slot.
Remove: sta at
        clc
        adc #1
        jsr Slot
        lda r6L
        sta r0L
        lda r6H
        sta r0H
        lda at
        jsr Slot
        lda r6L
        sta r1L
        lda r6H
        sta r1H
        ldx which
        lda counts,x
        sec
        sbc at
        sec
        sbc #1
        jsr Bytes
        jsr MoveData            ; (r2 = 0 moves nothing)
        ldx which
        dec counts,x
        rts

; Bytes: r2 = A slots' bytes (A * 64).
Bytes:  ldx #0
        stx r2H
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        sta r2L
        rts

; Here: work = path (the current folder); workLen its length. C set
; when it does not fit PATH_LEN.
Here:   ldy #0
@ch:    lda path,y
        sta work,y
        beq @end
        iny
        cpy #PATH_LEN - 1
        bcc @ch
        sec
        rts
@end:   sty workLen
        clc
        rts

; Join: "/" (unless work ends in one) and entryName after work. C set
; when the result does not fit PATH_LEN.
Join:   ldy workLen
        lda work-1,y
        cmp #'/'
        beq @name
        lda #'/'
        sta work,y
        iny
@name:  ldx #0
@ch:    cpy #PATH_LEN - 1
        bcs @long
        lda entryName,x
        jsr EscCh               ; (a "/" of the name: #26)
        sta work,y
        beq @end
        iny
        inx
        bne @ch
@long:  sec
        rts
@end:   sty workLen
        clc
        rts

; Find: C clear and A = the slot when work is in the current list.
Find:   lda #0
        sta at
@slot:  lda at
        ldx which
        cmp counts,x
        bcs @none
        jsr Slot
        ldy #$FF
@ch:    iny
        lda (r6),y
        cmp work,y
        bne @next
        tax
        bne @ch
        lda at
        clc
        rts
@next:  inc at
        bne @slot
@none:  sec
        rts

; Store: work into slot r6.
Store:  ldy #$FF
@ch:    iny
        lda work,y
        sta (r6),y
        bne @ch
        rts

; --- The sidebar ---------------------------------------------------------------

; SideLists (desktop.s, Sidebar): "FAVOURITES" and "RECENT", each with a
; line per path (its last part shown, a folder's or a document's icon),
; when there are any, after the sidebar's lines so far; lines that do
; not fit above the bottom left out.
SideLists:
        ldx #L_FAV
        jsr List
        ldx #L_REC
List:   jsr Setup
        ldx which
        lda counts,x
        beq @end
        jsr SideGap
        ldx which
        txa                     ; (L_FAV, L_REC: 0, 1)
        clc
        adc #T_SIDE_FAV
        jsr SideHeading
        bcs @end                ; (no room)
        lda #0
        sta at
@line:  lda at
        ldx which
        cmp counts,x
        bcs @end
        lda at
        jsr Slot
        jsr LastPart
        sta itemText
        stx itemText+1
        lda #0
        sta itemName+1
        sta itemEject
        ldx which
        lda ItemIcons,x
        sta itemIcon
        lda Codes,x
        ora at
        jsr SideItem
        bcs @end                ; (no room)
        inc at
        bne @line
@end:   rts

; LastPart: A/X = the path at r6's last part (after its last "/"); the
; whole path when it has one part ("/a", "/usb0") or nothing follows.
LastPart:
        ldy #0
        sty last
@ch:    lda (r6),y
        beq @end
        iny
        cmp #'/'
        bne @ch
        lda (r6),y
        beq @end
        sty last
        bne @ch
@end:   lda last
        cmp #2                  ; (one part: the whole path)
        bcs :+
        lda #0
        sta last
:       lda r6L
        clc
        adc last
        pha
        lda r6H
        adc #0
        tax
        pla
        rts

; SidePress (desktop.s, Press): A = a favourite's or recent document's
; sidebar code. A favourite: its folder (C= held: asked, then removed);
; a recent document: its folder shown, the document opened (open.s,
; Document; it goes to the top of the list there).
SidePress:
        sta code
        and #$0F
        sta at
        lda code
        and #CODE_REC - CODE_FAV
        bne @recent
        ldx #L_FAV
        jsr Setup
        lda at
        jsr Slot
        jsr Modifiers
        lda mods
        and #MOD_CBM
        bne @remove
        lda r6L
        ldx r6H
        jmp Into
@remove:
        ldy #PATH_LEN - 1       ; the path in the question (Ask shows
@copy:  lda (r6),y              ; entryName: the list's next Fetch
        sta entryName,y         ; fills it again)
        dey
        bpl @copy
        lda #<(TX_BASE + T_SIDE_REMOVE)
        ldx #>(TX_BASE + T_SIDE_REMOVE)
        jsr Ask
        bne @end                ; (NO)
        ldx #L_FAV
        jmp Drop
@recent:
        jsr Split
        bcs @end
        jmp OpenAt
@end:   rts

; Drop: slot at of list X taken out, the sidebar drawn again (first: the
; save takes a moment), the list saved.
Drop:   jsr Setup
        lda at
        jsr Remove
Shown:  lda which               ; (SideRedraw's SideLists sets it anew: the
        pha                     ; recent list was saved instead, 2026-12-24)
        jsr SideRedraw
        pla
        tax
        jmp Save                ; (an error: kept until the next start)

; Split: recent document at: work = its folder, docName = its name. C set:
; not a path.
Split:  ldx #L_REC
        jsr Setup
        lda at
        jsr Slot
        ldy #0                  ; work = the folder, docName = the name
        sty last
@ch:    lda (r6),y
        sta work,y
        beq @split
        iny
        cmp #'/'
        bne @ch
        sty last                ; (after the last "/"; sty sets no
        jmp @ch                 ; flags: Z is still cmp's)
@split: ldy last
        sec
        beq @end                ; (no folder: not a path)
        ldx #0
@name:  lda (r6),y
        sta docName,x
        beq :+
        iny
        inx
        bne @name
:       ldy last                ; the folder: up to its "/" ("/" for "/x")
        cpy #1
        beq :+
        dey
:       lda #0
        sta work,y
        clc
@end:   rts

; --- The sidebar's menu (#75) ---------------------------------------------

; SideMenu (list.s RightPress: the right button on a line of the sidebar):
; its menu (ctxmenu.s SidePop, overlay 7), the action chosen done here.
; A = the line's code.
SideMenu:
        sta code
        jsr SidePop
        cmp #SA_N
        bcs @end
        asl a
        tax
        lda SideDo+1,x
        pha
        lda SideDo,x
        pha
        lda code                ; the slot of a favourite or document
        and #$0F
        sta at
        lda code                ; (A = the code for the action)
@end:   rts
SideDo: .word MOpen-1, MOther-1, MDrop-1, MUp-1, MDown-1, MGoto-1, MClear-1
        .word MValidate-1, Eject-1, MMount-1, ResizeFit-1, ResizeSize-1, MRemove-1
        .word DriveInfo-1
        .assert (* - SideDo) / 2 = SA_N, error, "an action per SA_ code"

; MOpen: as a click on the line.
MOpen:  bpl :+                  ; (N: lda code)
        jmp SidePress
:       jmp Drive

; MOther: the folder shown in the other pane (two panes switched on: the
; list's folder stays in the left one).
MOther: jsr MenuPath
        jsr SwapPane            ; the other pane's folder set, then both
        ldy #PATH_LEN - 1       ; read and drawn (panes.s)
:       lda work,y
        sta path,y
        dey
        bpl :-
        jsr SwapPane
        jmp TwoPanes

; MenuPath: work = the path of the line `code`.
MenuPath:
        lda code
        bpl @root
        ldx #L_FAV
        jsr Setup
        lda at
        jsr Slot
        ldy #$FF
:       iny
        lda (r6),y
        sta work,y
        bne :-
        rts
@root:  jsr RootOf              ; (open.s: A/X = a drive's or root's path)
        sta r6L
        stx r6H
        ldy #$FF
:       iny
        lda (r6),y
        sta work,y
        bne :-
        rts

; MDrop: taken out of its list (no question: easily added again).
MDrop:  ldx #L_FAV
        cmp #CODE_REC
        bcc :+
        inx
:       jmp Drop

; MUp, MDown: a favourite one place up or down: slots at - 1 and at
; exchanged.
MDown:  inc at
MUp:    ldx #L_FAV
        jsr Setup
        lda at
        jsr Slot
        lda r6L
        sta r7L
        lda r6H
        sta r7H
        dec at
        lda at
        jsr Slot
        ldy #PATH_LEN
:       lda (r6),y
        pha
        lda (r7),y
        sta (r6),y
        pla
        sta (r7),y
        dey
        bpl :-
        jmp Shown

; MGoto: a recent document's folder shown (inside a disk image not mounted
; now: the folder the image is in).
MGoto:  jsr Split
        bcs @end
        jsr ImgLocal            ; (imgpath.s: on the drive it is mounted on)
        lda #<work
        ldx #>work
        jmp Into
@end:   rts

; MClear: the recent list emptied, after a question.
MClear: lda #0                  ; (Ask's second line: nothing)
        sta entryName
        lda #<(TX_BASE + T_SM_CLEAR_ASK)
        ldx #>(TX_BASE + T_SM_CLEAR_ASK)
        jsr Ask
        bne @end
        ldx #L_REC
        jsr Setup
        lda #0
        sta counts + L_REC
        jmp Shown
@end:   rts

; MValidate: that drive's disk checked (infobox.s takes it from diskGiven).
MValidate:
        sta diskGiven
        jsr Validate
        lda #0
        sta diskGiven
        rts

; MMount: the disk image under the list's cursor on that drive (mount.s).
MMount: lda cur
        ldx cur+1
        jsr Fetch
        lda code
        jmp MountOn

; OpenHere (open.s InImage: a document inside a disk image gone into,
; whose drive slot is lent for one engine call only): the document
; (entryName, in the current folder) opened through OpenAt.
OpenHere:
        jsr Here
        ldx #PATH_LEN - 1
@n:     lda entryName,x
        sta docName,x
        dex
        bpl @n
; OpenAt: the document docName in the folder work opened (its folder
; shown, then open.s Document). A folder inside a disk image goes to the
; drive the image is mounted on; an image not mounted is offered for
; mounting (the user, 2026-11-18: recent documents of an image unmounted
; since did nothing), then opened from its drive (imgpath.s, overlay 6).
OpenAt: jsr ImgLocal
        bcc @cd
        lda #<(TX_BASE + T_SIDE_MOUNT)            ; (entryName: the image, on the second line)
        ldx #>(TX_BASE + T_SIDE_MOUNT)
        jsr Ask
        bne @end                ; (NO)
        lda #<work              ; its folder shown, the image mounted
        ldx #>work
        jsr Into
        jsr NameImg
        jsr Mount
        jsr AfterMount
        bcs @end                ; (cancelled or failed)
@cd:    lda #<work
        sta r0L
        lda #>work
        sta r0H
        lda #FE_CD
        jsr FileEngine
        txa
        bne @end                ; (gone: nothing)
        jsr ListRead
        jsr SideArrows
        jsr ListDraw
        ldx #PATH_LEN - 1       ; the name to entryName now (ListDraw's
@doc:   lda docName,x           ; Fetches fill it)
        sta entryName,x
        dex
        bpl @doc
        jmp Document
@end:   rts

; TaskOpen (the desktop's start): a path left for this new task
; (FE_TASK, OpenTask) opened as the cursor's entry would be: TaskTake
; (overlay 2) enters its folder and leaves its name in docName; the
; entry of that name found and opened (Open: a folder entered, a program
; started, a document with its application). Nothing else.
TaskOpen:
        jsr TaskTake
        bcs @end
        jsr ListRead
        jsr SideArrows
        lda #0                  ; the entry of that name
        sta cur
        sta cur+1
@seek:  lda cur
        cmp count
        lda cur+1
        sbc count+1
        bcs @none
        lda cur
        ldx cur+1
        jsr Fetch
        ldx #0
@cmp:   lda entryName,x
        cmp docName,x
        bne @next
        inx
        cmp #0
        bne @cmp
        jsr ListDraw            ; (the cursor on it)
        jmp Open
@next:  inc cur
        bne @seek
        inc cur+1
        bne @seek
@none:  lda #0                  ; (not there: the folder, from its top)
        sta cur
        sta cur+1
        jmp ListDraw
@end:   rts

diskGiven:      .byte 0         ; (DATA would do: a drive's letter, 0 none)
DefaultTheme:   .byte "GeoUltra", 0
ListLo:         .byte <favs, <recents, <favs     ; ([desktop]: no list
ListHi:         .byte >favs, >recents, >favs     ; of its own since 2026-11-13,
                                                 ; inifile.s KeyVal, SetLine)
SectLo:         .byte <FavSect, <RecSect, <DeskSect
SectHi:         .byte >FavSect, >RecSect, >DeskSect
ItemIcons:      .byte IC_FOLDER, IC_DOC
DeskSect:       .byte "[desktop]", 0
Codes:          .byte CODE_FAV, CODE_REC
FavSect:        .byte "[favourites]", 0
RecSect:        .byte "[recent]", 0

        .segment "DATA"

counts:         .byte 0, 0, 0   ; favourites, recent documents, [desktop]
which:          .byte 0
at:             .byte 0
last:           .byte 0
code:           .byte 0
workLen:        .byte 0

        .segment "BSS"

wantTheme:      .res WANT_LEN   ; inifile.s, DeskRead: the theme named,
wantView:       .res 1          ; the view named ($FF: none)
wantToolbar:    .res 1          ; the toolbar named ($FF: none)
wantPanes:      .res 1          ; panes= (0 one, 1 two, $FF: none)
deskPrefs:      .res 1          ; copy= and delete= (PREF_*, desktop.inc)
sortMode:       .res 1          ; sort= (sort.s Lead): 0 name, 1 date, 2
                                ; size, 3 type
sortPrev:       .res 1          ; the order before the disk's own (listin.s
                                ; SortFlip, #54; not set at the start: read
                                ; masked to 0-3)
favs:           .res LIST_MAX * (PATH_LEN + 1)
recents:        .res LIST_MAX * (PATH_LEN + 1)
work:           .res PATH_LEN + 1
docName:        .res PATH_LEN   ; (entryName's size)
text:           .res TEXT_MAX + 1   ; shared, one user at a time: the INI
                                ; files (inifile.s), a theme file
                                ; (themefile.s), an action's path (full:
                                ; actions.s, tree.s, mount.s), the path
                                ; line's part (cutPath, list.s), the
                                ; toolbar's home path (toolbar.s), the
                                ; icon view's icon and info at its end
                                ; (iconview.s)
