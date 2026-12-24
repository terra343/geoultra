; appfind.inc: the application for a document, the newest version on any
; drive (shared by the desktop, appfind.s in overlay 6, and gush, docrun.s
; in overlay 3; docs/design/DESKTOP.md "Opening"; the rules are the user's of
; 2026-11-18 and are described in src/desktop/appfind.s). Moved here from
; there unchanged on 2026-12-24 (#83). The includer has geos.inc, the file
; engine's constants, OpenDisk, SetDevice, FindFTypes, FileEngine, and
;   appClass  the parent's class (12 characters, a zero),
;   docDrive  the document's drive, its folder current there,
;   appName   17 bytes, the application's name on return,
;   path      the document's folder ("/x/Folder/..."; Above), of which
;             PATH_SEEN bytes are looked at.
; Included in an overlay's segment: its variables are scratch, but AppGo
; uses what AppFind found, so the overlay stays in place between the two.
; Own code.

FindFile        = $C20B         ; (GEOS jump table)
GetFHdrInfo     = $C229
SET_CUR_DIR     = 5             ; the extension table: SetCurDir, r0 = name
DIR_ROOT        = 15            ; DirRoot (as open.s)
VER_AT          = O_GHFNAME + 12 ; the version in a header ("V2.1")
VER_LEN         = 4
NAME_MAX        = 17            ; a short name's room (appName's too)
FOLD_MAX        = 40            ; folders below a root looked in
NONE            = 0             ; bestDrv: nothing found yet
DOC_FOLDER      = $FF           ; subNow, bestSub: the document's folder
PATH_SEEN       = 3 + NAME_MAX + 1

; AppFind: see above. C clear: one found (best*), C set: none. The
; current drive and folders are left as the search left them. Destroys
; A, X, Y, r0-r15.
AppFind:
        lda #NONE
        sta bestDrv
        jsr FindApp             ; the document's folder
        bcs :+
        lda #DOC_FOLDER
        sta subNow
        lda docDrive
        jsr Consider
:       lda #8                  ; each drive: its root, the folders below
        sta drv
@drive: ldx drv
        lda driveType-8,x
        beq @next
        jsr Folders             ; (its root's folders listed first)
        lda drv
        jsr SetDevice
        jsr Root
        jsr OpenDisk
        lda #0                  ; the root
        sta subNow
        jsr FindApp
        bcs :+
        lda drv
        jsr Consider
:       lda #0
        sta sub
@sub:   lda sub
        cmp nFold
        bcs @next
        jsr Root
        jsr SubName             ; r0 = folder `sub`'s name
        lda #SET_CUR_DIR
        jsr Ext
        txa
        bne @skip
        jsr OpenDisk
        jsr FindApp
        bcs @skip
        ldx sub                 ; (subNow: the folder's number + 1)
        inx
        stx subNow
        lda drv
        jsr Consider
@skip:  inc sub
        bne @sub                ; (always)
@next:  inc drv
        lda drv
        cmp #12
        bcc @drive
        lda bestDrv
        beq @none
        clc
        rts
@none:  sec
        rts

; AppGo (after AppFind found one and Document made the document's drive
; and folder current again): the winner's drive and folder current, its
; name in appName; then SwapDoc. Destroys A, X, Y, r0-r15.
AppGo:  ldx #NAME_MAX - 1
@name:  lda bestName,x
        sta appName,x
        dex
        bpl @name
        lda bestSub
        cmp #DOC_FOLDER         ; the document's folder: current already
        beq @end
        jsr Above               ; a folder above the document's on its
        bcc @end                ; drive: the document's stays current
        lda bestDrv             ; another folder of the document's drive:
        cmp docDrive            ; the document's folder made current again
        bne @dev                ; once the program is loaded (FE_DOCFOLD,
        lda #1                  ; the kernal's docfold.s; issue #47)
        sta r0L
        lda #FE_DOCFOLD
        jsr FileEngine
        lda bestDrv
@dev:   jsr SetDevice
        jsr Root
        lda bestSub
        beq @open               ; (the root)
        lda #<bestFold
        sta r0L
        lda #>bestFold
        sta r0H
        lda #SET_CUR_DIR
        jsr Ext
@open:  jsr OpenDisk
@end:   ; (on into SwapDoc)

; SwapDoc (AppGo's end): a document on drive C or D: drives B and its
; drive swapped (FE_DRVSWAP, drvswap.s; swapped back by EnterDeskTop):
; geoWrite 2.1 looks for a document on drive A or else on B only (the
; user, 2026-11-18). The program's drive is current again under its
; new letter, docDrive B.
SwapDoc:
        lda docDrive
        cmp #10
        bcc @end
        sta r0L
        lda #FE_DRVSWAP
        jsr FileEngine
        txa
        bne @end                ; (not swapped: as it was)
        lda curDrive            ; the program's drive under its new letter
        cmp #9
        bne :+
        lda docDrive            ; (B -> the document's old letter)
        bne @cur                ; (always)
:       cmp docDrive
        bne @cur
        lda #9                  ; (the document's drive -> B)
@cur:   jsr SetDevice
        jsr OpenDisk
        lda #9
        sta docDrive
@end:   rts

; Above: C clear when the winner's folder lies above the document's on
; the same drive: its root, or the folder below the root that path (the
; document's folder, "/x/Folder/...") lies in. The document's folder then
; stays current, so the program finds its document there as on a GEOS
; disk, and its own file through the kernal's search of the folders above
; (rootmerge.s; the user's hand test, 2026-12-04: geoPaint in Graphics/
; started for a document in Graphics/Samples/ showed its open dialog: it
; looked in Graphics/). Else C set. Destroys A, X, Y.
Above:  lda bestDrv
        cmp docDrive
        bne @no
        lda bestSub
        beq @yes                ; (the root: above every folder)
        ldy #0                  ; path from its 4th character: the folder
@ch:    lda bestFold,y          ; name, then "/"
        beq @end
        cmp path + 3,y
        bne @no
        iny
        cpy #NAME_MAX
        bcc @ch
@no:    sec
        rts
@end:   lda path + 3,y
        cmp #'/'
        bne @no
@yes:   clc
        rts

; Folders: the folders right below drive drv's root (FE_OPENDIR "/x"),
; their short names into fold (nFold of them, at most FOLD_MAX); none on
; an error or a drive without folders.
Folders:
        lda #0
        sta nFold
        lda drv                 ; "/a" ... "/d"
        clc
        adc #'a' - 8
        sta dirPath + 1
        lda #<dirPath
        sta r0L
        lda #>dirPath
        sta r0H
        lda #FE_OPENDIR
        jsr FileEngine
        cpx #0
        bne @end
        sta handle
@read:  lda nFold               ; the short name straight into its place
        sta sub                 ; in fold (kept only for a folder)
        jsr SubName
        lda r0L
        sta r3L
        lda r0H
        sta r3H
        lda #<info
        sta r1L
        lda #>info
        sta r1H
        lda #<longName
        sta r2L
        lda #>longName
        sta r2H
        ldy handle
        lda #FE_READDIR
        jsr FileEngine
        txa
        bne @close              ; (FE_END_OF_DIR, or an error)
        lda info + FI_KIND
        cmp #K_FOLDER
        bne @read
        inc nFold
        lda nFold
        cmp #FOLD_MAX
        bcc @read
@close: ldy handle
        lda #FE_CLOSE
        jsr FileEngine
@end:   rts

; SubName: r0 = folder `sub`'s short name in fold (sub * NAME_MAX).
; Destroys A, X.
SubName:
        lda #<fold
        sta r0L
        lda #>fold
        sta r0H
        ldx sub
        beq @end
@add:   clc
        lda r0L
        adc #NAME_MAX
        sta r0L
        bcc :+
        inc r0H
:       dex
        bne @add
@end:   rts

; Root: the current drive's root folder (DirRoot; a drive without folders:
; an error, left, it has only its root).
Root:   lda #DIR_ROOT
; Ext: the extension table's entry at offset A. X = its error.
Ext:    clc
        adc guExtTable
        sta @call+1
        lda guExtTable+1
        adc #0
        sta @call+2
@call:  jmp $FFFF

; Consider (A = the drive, subNow = where: DOC_FOLDER, 0 the root, else
; folder subNow - 1 below it): appName, found on the current drive in
; its current folder, read for its version; it becomes the best when
; there is none yet or its version is higher.
Consider:
        sta drvNow
        lda #<appName
        sta r6L
        lda #>appName
        sta r6H
        jsr FindFile
        txa
        bne @end
        lda #<dirEntryBuf
        sta r9L
        lda #>dirEntryBuf
        sta r9H
        jsr GetFHdrInfo
        txa
        bne @end
        lda bestDrv
        beq @take
        ldx #0                  ; compare with the best, character by
@cmp:   lda fileHeader + VER_AT,x ; character ("V1.3" < "V2.1")
        cmp bestVer,x
        bcc @end
        bne @take
        inx
        cpx #VER_LEN
        bcc @cmp
        rts                     ; (equal: the earlier one stays)
@take:  lda drvNow
        sta bestDrv
        lda subNow
        sta bestSub
        ldx #VER_LEN - 1
@v:     lda fileHeader + VER_AT,x
        sta bestVer,x
        dex
        bpl @v
        ldx #NAME_MAX - 1
@n:     lda appName,x
        sta bestName,x
        dex
        bpl @n
        lda subNow              ; a folder below the root: its name
        beq @end
        cmp #DOC_FOLDER
        beq @end
        lda sub                 ; (sub: that folder's number now)
        jsr SubName
        ldy #NAME_MAX - 1
@f:     lda (r0),y
        sta bestFold,y
        dey
        bpl @f
@end:   rts

; FindApp: an application of class appClass in the current drive's
; current folder: its name to appName, C clear; C set when none.
FindApp:
        lda #<appName
        sta r6L
        lda #>appName
        sta r6H
        lda #APPLICATION
        sta r7L
        lda #1
        sta r7H
        lda #<appClass
        sta r10L
        lda #>appClass
        sta r10H
        jsr FindFTypes
        lda r7H                 ; (0: one found)
        cmp #1
        rts

dirPath:        .byte "/a", 0
drv:            .byte 0
drvNow:         .byte 0
sub:            .byte 0
subNow:         .byte 0
nFold:          .byte 0
handle:         .byte 0
bestDrv:        .byte 0
bestSub:        .byte 0
bestVer:        .res VER_LEN
bestName:       .res NAME_MAX
bestFold:       .res NAME_MAX
info:           .res INFO_LEN
longName:       .res 61
fold:           .res FOLD_MAX * NAME_MAX
