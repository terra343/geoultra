; GeoUltra Desktop: opening (docs/design/DESKTOP.md). Open: the
; cursor's entry (RETURN, a double click): a folder or drive entered
; (FE_CD), an application started in the desktop's place, a desk
; accessory run (it comes back: the screen drawn again), a printer
; driver made the printer (inifile.s UsePrinter). Up (cursor
; left): the parent folder. Drive (a click on a sidebar line): that
; drive's root. Programs start as gush starts them (gush's prog.s, own
; code): FE_SELECT makes their drive and folder current, GetFile by the
; short name; on drive E (no slot stays E's, FILE_ENGINE.md) an
; application through FE_RUNSYS, a desk accessory through GetFile by
; its name (GetFile falls back to drive E). A document opens with its
; application (Document). Own code.

        .include "geos.inc"
        .include "desktop.inc"

        .import PalBack, ThemeBorder
        .import FileEngine, ListRead, ListDraw, Fetch, entryInfo, entryName
        .import EntryR0
        .import cur, count, path, Redraw, RecentAdd, Mount, Leave, SideArrows
        .importzp rootPool
        .import AppsPath, InApps, work
        .export TopHere, appsRoot
        .export Open, SelShort, Up, Drive, RootOf, Into, Document, Back, StartR6
        .import HistAdd, IsImage, Error, UsePrinter, PrnUlt, AppFind, AppGo, OpenHere, Fonts
        .export appName, appClass, docDrive, docShort, RunE, InImage
        .import RunPrg, OtherAsk, ModeGo

DIR_ROOT        = 15            ; DirRoot: guExtTable + 15
ST_LD_DATA      = $80
INCOMPATIBLE    = 14            ; GetFile: not for this screen (load.s ModeGate)
O_GHP_FNAME     = $75           ; a document's parent application's name
CLASS_LEN       = 12

        .segment "CODE"

; Open: the cursor's entry opened (see above); a file on the Ultimate
; that is a disk image is mounted (mount.s). Nothing for other kinds.
Open:   lda count               ; (an empty folder: nothing)
        ora count+1
        beq @end
        lda cur
        ldx cur+1
        jsr Fetch
        lda entryInfo + FI_KIND
        cmp #K_FOLDER
        beq @enter
        cmp #K_UDIR
        beq @enter
        cmp #K_DRIVE
        bne :+
        lda path + 1            ; a drive below "/": the system fonts'
        beq @enter              ; entry in drive E (list.s ReadList)
        jmp Fonts               ; (toolbar.s: /f)
:       cmp #K_UFILE            ; a disk image: gone into like a folder
        bne @geos               ; (the user, 2026-11-13; the engine's
        jsr IsImage             ; engineimg.s); another file: Mount says
        bcs @mount              ; it is not opened here
        jsr EntryR0             ; (a "/" in the name: #26)
        lda #FE_CD
        jsr FileEngine
        txa
        bne @noimg
        jmp Entered
@noimg: cpx #INSUFF_SPACE       ; (here: the REU's room, not a drive's)
        bne @err
        ldx #ERR_REU
@err:   jmp Error               ; (the image's name on its first line)
@mount: jmp Mount
@geos:  cmp #K_CBM              ; a plain file: a PRG is run in BASIC
        bne :+                  ; (asked; desktop.s Ov_RunPrg)
        jmp RunPrg
:       cmp #K_GEOS
        bne @end
        lda entryInfo + FI_GTYPE
        cmp #APPLICATION
        beq Program
        cmp #AUTO_EXEC
        beq Program
        cmp #DESK_ACC
        beq Program
        cmp #PRINTER_FILE       ; a printer driver: the printer from now
        bne :+                  ; (inifile.s; as GEOS 2.0's deskTop), the
        jsr UsePrinter          ; Ultimate's printer set up for it
        jmp PrnUlt              ; (prnult.s)
:       jmp Document            ; (any other GEOS file: a document)
@end:   rts
@enter: jsr EntryR0             ; (A/X; a "/" in the name: #26)
Into:   sta r0L                 ; FE_CD (A/X), then the list read again
        stx r0H
        sta intoP               ; (for an error: the engine changes r0)
        stx intoP + 1
        ldy #0                  ; (a whole path, not ".." or a folder's name:
        lda (r0),y              ; through "Programs" only when AppsPath or the
        cmp #'/'                ; history says so)
        bne :+
        lda appsRoot
        sta path + APPS_ROOT
        sty appsRoot
:       lda #FE_CD
        jsr FileEngine
        txa
        bne NoCd
Entered:                        ; (Open: a disk image gone into)
        jsr ListRead
        jsr HistAdd             ; (history.s: the toolbar's back, forward)
        jsr SideArrows          ; (desktop.s: the open drive's arrow)
        jmp ListDraw
NoCd:   cpx #FE_NO_SLOT         ; (no place for it among A-D: said; a
        bne :+                  ; folder that is gone: nothing)
        jmp NoSlot
:       rts

; Up: the parent folder (nothing at "/").
Up:     jsr TopHere
        beq @end
        lda #<DotDot
        ldx #>DotDot
        jmp Into
@end:   rts

; Drive: A = a sidebar line's code: a drive letter ('a'-'e', its root)
; or an Ultimate device's code (RootOf).
Drive:  jsr RootOf
        jmp Into

; RootOf: A/X = the path of the line with code A (below 'a': a device's,
; its place in rootPool + 1; desktop.s, Ultimate).
RootOf: cmp #'a'
        bcs @drive
        adc #<(rootPool - 1)    ; (C clear)
        ldx #0
        rts
@apps:  jmp AppsPath            ; (apps.s, overlay 7)
@drive: cmp #CODE_APPS
        beq @apps
        sta drivePath + 1
        lda #<drivePath
        ldx #>drivePath
        rts

; Program: entryName (in path) started (see above); a desk accessory
; comes back: the screen drawn again.
Program:
        lda path + 1            ; on drive E ("/e" or "/e/...")?
        cmp #'e'
        bne @select
        lda path + 2
        beq @e
        cmp #'/'
        bne @select
@e:     lda entryInfo + FI_GTYPE
        cmp #DESK_ACC
        beq @byName
        jsr Leave               ; (desktop.s: the panes kept, GEOS's colours)
        lda #<entryName         ; an application: FE_RUNSYS (back only
        ldx #>entryName         ; with an error)
@run:   sta r0L
        stx r0H
        lda #FE_RUNSYS
        jsr FileEngine
        jmp ErrBack
@byName:
        lda #<entryName         ; (E's names are short names)
        sta r6L
        lda #>entryName
        sta r6H
        jmp StartR6
@select:
        jsr SelShort            ; its drive and folder current, its
        txa                     ; short name to docShort
        beq @short
        cpx #FE_NOT_SUPPORTED   ; (not found: nothing)
        bne ImgEnd
        jsr InApps              ; (apps.s: in an image of GEOULTRA/apps: started
        bcs ImgMount            ; from there, docs/design/PROGRAMS.md)
        jsr Leave
        lda #<work
        ldx #>work
        bne @run                ; (always)
@short: lda #<docShort
        sta r6L
        lda #>docShort
        sta r6H

; StartR6 (also desktop.s RunDA): the program or accessory r6 names. r10L
; must be 0 for an accessory (HG2G, GetFile): some save the screen to a
; file "foreground buff" by its bits and leave it there (issue #80).
StartR6:
        jsr Leave               ; (desktop.s: the panes kept, GEOS's colours)
        lda #0                  ; GetFile (an application does not come
        sta r0L                 ; back)
        sta r10L
        jmp Get                 ; (a desk accessory comes back)

; InImage: X = FE_SELECT's error: inside a disk image gone into (its
; slot is lent for one engine call only: FE_NOT_SUPPORTED) the message
; that it must be mounted; else nothing (not found).
InImage:
        cpx #FE_NOT_SUPPORTED
        bne ImgEnd
ImgMount:                       ; (also Program)
        jmp OpenHere            ; (side.s: offered for mounting, then
ImgEnd: rts                     ; opened from its drive)

; Document: entryName (a GEOS file in path that is no program) opened
; with its application, as the deskTop passes a document: the parent's
; permanent name (the document's header at $75; the class is its first
; 12 characters) looked for among the applications of the document's
; folder (FE_SELECT makes it current) and on each drive A-D in its root
; and the folders right below it, the newest version taken (appfind.s,
; overlay 6; the user, 2026-11-18); started with ST_LD_DATA, r2 the
; document disk's name, r3 the document's name. An application finds
; its document on its own drive in its own folder, or by the disk's
; name on another drive (geoWrite 2.1's findDocDevice, mist64/geowrite,
; read for this behaviour only). Nothing when none is found. The document
; goes to the top of the recent ones (side.s) first.
Document:
        jsr EntryR0             ; its header: the parent's name (#26:
                                ; a "/" in it)
        lda #<statInfo
        sta r1L
        lda #>statInfo
        sta r1H
        lda #0
        sta r2L
        sta r2H
        lda #FE_STAT
        jsr FileEngine
        txa
        beq :+
        rts                     ; (not there: nothing)
:       ldy #CLASS_LEN - 1
@class: lda fileHeader + O_GHP_FNAME,y
        sta appClass,y
        dey
        bpl @class
        lda #0
        sta appClass + CLASS_LEN
        lda appClass            ; (no parent named: nothing)
        beq @none
        jsr RecentAdd           ; (side.s: to the recent documents)
        jsr SelShort            ; its drive and folder current
        txa
        beq :+
        jmp InImage
:       lda curDrive
        sta docDrive
        jsr AppFind             ; (appfind.s, overlay 6: the newest
        bcs @none               ; version on any drive, folders too)
        jsr SelShort            ; the document's drive and folder again
        jsr AppGo               ; (the search moved them), then the
        jmp Launch              ; winner's
@none:  jsr SelShort            ; (none: as the document left them)
        rts

; SelShort: entryName's drive and folder current, its short name in
; docShort (FE_SELECT). X = its error.
SelShort:
        jsr EntryR0             ; (#26: a "/" in the name)
        lda #<docShort
        sta r1L
        lda #>docShort
        sta r1H
        lda #FE_SELECT
        jmp FileEngine

; Launch: appName (on the current drive, in its current folder) started
; with docShort of docDrive (an application does not come back; an error
; leaves the desktop drawn again).
Launch: jsr Leave               ; (desktop.s: the panes kept, GEOS's colours;
        ldx docDrive            ; first: its palette call to the Ultimate
        lda DiskLo-8,x          ; destroys r0-r3, the user's hand test
                                ; 2026-12-05, issue #19: the document's
                                ; names lost, geoPaint not started)
        sta r2L
        lda DiskHi-8,x
        sta r2H
        lda #<docShort
        sta r3L
        lda #>docShort
        sta r3H
        lda #<appName
        sta r6L
        lda #>appName
        sta r6H
        lda #ST_LD_DATA
        sta r0L
; Get: GetFile; a program for the C128's other screen (HG2G's INCOMPATIBLE):
; asked whether to switch, then opened there (actions.s OtherAsk).
Get:    jsr GetFile
        cpx #INCOMPATIBLE
        beq Other
; ErrBack: X = 0 (a desk accessory ended: RstrAppl) or the error of a start
; that failed: shown with entryName, then Back. Until Beta 7 the desktop was
; only drawn again, "just a flash" (issue #160).
ErrBack:
        txa
        beq Back
        jsr Error
; Back: the screen drawn again: Redraw, the menu bar too.
Back:   jsr PalBack             ; (desktop.s: the theme's palette again)
        jsr ThemeBorder         ; (theme.s: and its border)
        jmp Redraw              ; (the menu bar too)
Other:  jsr OtherAsk
        bcs Back
        jmp ModeGo              ; (desktop.s)

; RunE (ctxmenu.s MakePS): appName on drive E started with docShort of
; docDrive (FE_RUNDOC), as Launch for an application on E; resident,
; as Leave calls an overlay. Back only after an error, the desktop drawn
; again; C clear.
RunE:   jsr Leave
        lda #<appName
        sta r0L
        lda #>appName
        sta r0H
        lda #<docShort
        sta r1L
        lda #>docShort
        sta r1H
        ldx docDrive
        lda DiskLo-8,x
        sta r2L
        lda DiskHi-8,x
        sta r2H
        lda #FE_RUNDOC
        jsr FileEngine
        jsr ErrBack
        clc
        rts

DiskLo: .byte <DrACurDkNm, <DrBCurDkNm, <DrCCurDkNm, <DrDCurDkNm
DiskHi: .byte >DrACurDkNm, >DrBCurDkNm, >DrCCurDkNm, >DrDCurDkNm

DotDot:         .byte "..", 0

        .segment "DATA"

drivePath:      .byte "/a", 0
docDrive:       .byte 0

        .segment "BSS"

docShort:       .res 17
appName:        .res 17
appClass:       .res CLASS_LEN + 1
statInfo:       .res 16

        .segment "CODE"

; TopHere: Z set (A = 0) when there is nothing above the current folder: "/", or
; apps/ when the list came there through "Programs" (the user, 2027-01-01).
; Destroys X.
TopHere:
        ldx path + APPS_ROOT    ; (0: path's "/", not its end)
        lda path,x
        beq :+
        lda path + 1
:       rts

; NoSlot: Error with FE_NO_SLOT, the path asked for (intoP) on its first
; line. Destroys A, X, Y, r0, entryName.
NoSlot: lda intoP
        sta r0L
        lda intoP + 1
        sta r0H
        ldy #$FF
@copy:  iny
        lda (r0),y
        sta entryName,y
        beq :+
        cpy #NAME_LEN + 1       ; (a long path: its beginning)
        bcc @copy
        lda #0
        sta entryName,y
:       ldx #FE_NO_SLOT
        jmp Error

        .segment "BSS"

intoP:          .res 2          ; Into: the path asked for
appsRoot:       .res 1          ; Into: path + APPS_ROOT for a whole path
