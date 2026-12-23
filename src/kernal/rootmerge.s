; Fonts and desk accessories from the folders above (overlay module 17;
; docs/design/DESIGN.md "Directories", user 2026-10-30; the parents too
; since 2026-12-02, the user's choice: a geoPublish in Publishing/MegaPatch
; did not find the fonts in Publishing): on a native drive inside a
; folder, FindFTypes for DESK_ACC, FONT or APPLICATION adds each parent folder's after
; the folder's, up to and with the root, and the FindFile fallback
; (SysFindFile, sysdrive.s) looks for a desk accessory, font or printer
; driver, or an application, in the parents in turn before drive E. A file in a parent is on
; the same drive, so its track/sector pairs are valid from any folder:
; only the search needs the parent, done by making it the drive's current
; folder (folderT/folderS, which FirstDirBlock reads) for a moment; a
; folder's header has its parent's header at $22/$23 (0 at the root).
; After the root, once, the running program's own folder when it was
; started from another folder of the drive for a document (docfold.s,
; issue #47). Then drive E as before (module 15). Own code.

        .include "geos.inc"
        .include "kcalls.inc"

        .export RootFTypes, RootFind
        .import OvlCall, FindFTypes, FindFile, folderT, folderS, sysName
        .import ftStart, ftAll, ftLeft, appDrv, appT, appS

FONT            = 8
OFF_FNAME       = 3

        .segment "CODE"

RootFTypes:                     ; FindFTypes's end (files.s, SysFTypes)
        jsr OvlCall
        .byte 17, 0
RootFind:                       ; FindFile failed (sysdrive.s, SysFindFile)
        jsr OvlCall
        .byte 17, 3

; Resident: survive the overlay calls of the searches.
rootLink:       .word 0         ; the drive's folder (folderT/S) meanwhile
rootR6:         .word 0         ; r6, A, Y of the failed FindFile
rootA:          .byte 0
rootY:          .byte 0

        .segment "KCODE"        ; (CODE is full)
upT:            .byte 0         ; the folder searched last (its header);
upS:            .byte 0         ; resident: the searches load modules
upLeft:         .byte 0         ; levels still allowed (a damaged image's
                                ; parent links in a loop: no endless search)
rootBusy:       .byte 0         ; a root search running: the searches'
                                ; own ends (FindFTypes > SysFTypes,
                                ; FindFile > SysFindFile) come back here
                                ; and must not search again (found
                                ; 2026-11-13: geoWrite and geoPaint
                                ; started in a folder hung at Open)

        .segment "OVL17"

        jmp OvRootFTypes        ; entry 0
        jmp OvRootFind          ; entry 3
        jmp EFirst              ; entry 6 (sysdrive.s, OvFTypes)

ETypes:                         ; drive E (module 15); stubs here: the
        jsr OvlCall             ; return goes to the caller in this module
        .byte 15, 0
EFind:  jsr OvlCall
        .byte 15, 3

; InFolder: C clear when there are more folders to search: the current
; drive is native and its current folder is not the root, or it is and
; the running program came from another folder of the drive (docfold.s
; appDrv: a document in the root, geoWrite in /Writing; Up goes there
; from the root too. Until 2026-12-23 geoWrite's "Error I:02").
InFolder:
        ldx curDrive
        lda driveType-8,x
        and #$0F
        cmp #DRV_NATIVE
        bne @no
        lda folderT-8,x
        cmp #1
        bne @yes
        lda folderS-8,x
        cmp #1
        bne @yes
        cpx appDrv
        beq @yes
@no:    sec                     ; (set here: the compares above change C;
        rts                     ; a 1541 drive once counted as "in a
@yes:   clc                     ; folder" and recursed without end)
        rts

; Start: the drive's folder kept in rootLink and as the first one whose
; parent Up takes. Destroys A, Y.
UP_MAX          = 16            ; folders deep, at most
Start:  lda #UP_MAX
        sta upLeft
        ldy curDrive
        lda folderT-8,y
        sta rootLink
        sta upT
        lda folderS-8,y
        sta rootLink+1
        sta upS
        rts

; Up: the parent of the folder searched last (upT/upS, its header's
; $22/$23) made the drive's current folder for the next search; after
; the root, once, the running program's own folder when it was started
; from another folder of this drive for a document (docfold.s appDrv,
; appT/appS; issue #47); C set when there is none (that searched too, or
; a header could not be read, or UP_MAX levels searched). Destroys A, X,
; Y, r1, r4.
PARENT          = $22           ; a native folder header's parent link
Up:     dec upLeft
        bmi @none               ; (UP_MAX levels searched: no more)
        lda upT
        sta r1L
        lda upS
        sta r1H
        lda #<diskBlkBuf
        sta r4L
        lda #>diskBlkBuf
        sta r4H
        jsr GetBlock
        txa
        bne @none
        lda diskBlkBuf + PARENT
        beq @none               ; (the root: no parent)
        sta upT
        ldy curDrive
        sta folderT-8,y
        lda diskBlkBuf + PARENT + 1
        sta upS
        sta folderS-8,y
        clc
        rts
@none:  lda upLeft              ; (negative: the levels used up, or the
        bmi @no                 ; program's folder searched already)
        lda appDrv              ; the running program's own folder on this
        cmp curDrive            ; drive, once, after the root (docfold.s,
        bne @no                 ; issue #47: started from there for a
        lda #0                  ; document in another folder)
        sta upLeft              ; (the next Up: none)
        ldy curDrive
        lda appT
        sta upT
        sta folderT-8,y
        lda appS
        sta upS
        sta folderS-8,y
        clc
        rts
@no:    sec
        rts

; Back: the drive's folder again. Keeps X (FindFile's error). Destroys
; A, Y.
Back:   ldy curDrive
        lda rootLink
        sta folderT-8,y
        lda rootLink+1
        sta folderS-8,y
        rts

; OvRootFTypes (after FindFTypes in the current folder; X its error,
; r6/r7H where it stopped): the root's desk accessories or fonts, then
; drive E's.
OvRootFTypes:
        txa
        bne @e                  ; (FindFTypes's error goes on in X)
        lda rootBusy            ; the root's own FindFTypes ending: back
        bne @in                 ; to the search below (X = 0)
        lda r7L
        cmp #DESK_ACC
        beq @type
        cmp #FONT
        beq @type
        cmp #APPLICATION        ; an application looking for itself by its
        bne @ok                 ; class from its document's folder (geoPaint
                                ; does: FindFTypes, then OpenRecordFile of
                                ; the name; the user's hand test, 2026-12-04)
@type:  lda r7H
        beq @ok
        jsr InFolder            ; (uses X: X = 0 again below)
        bcs @ok
        jsr Start
@up:    jsr Up                  ; each parent up to the root, while the
        bcs @back               ; list has room
        inc rootBusy            ; (r6 at the next free name: files.s
        jsr FindFTypes          ; FindFTypes; an error in a parent is dropped: the
        dec rootBusy            ; list so far stands, drive E next)
        lda r7H
        bne @up
@back:  jsr Back
@ok:    ldx #0
@e:     jmp ETypes
@in:    rts

; OvRootFind (FindFile failed with FILE_NOT_FOUND, sysName the name): in
; the root as a desk accessory or font (X = 0, dirEntryBuf, r1, r5 as
; FindFile leaves them), else drive E with A, Y and r6 as the failed
; FindFile left them.
OvRootFind:
        ldx rootBusy            ; the root's own FindFile failing: back to
        beq :+                  ; the search below
        ldx #FILE_NOT_FOUND
        rts
:       sta rootA
        sty rootY
        lda r6L
        sta rootR6
        lda r6H
        sta rootR6+1
        jsr InFolder
        bcs @e
        jsr Start
@up:    jsr Up                  ; each parent up to the root
        bcs @back
        lda sysName
        sta r6L
        lda sysName+1
        sta r6H
        inc rootBusy
        jsr FindFile
        dec rootBusy
        txa
        bne @up                 ; (not here: the next parent)
        lda dirEntryBuf + OFF_GFILE_TYPE
        cmp #DESK_ACC
        beq @found
        cmp #FONT
        beq @found
        cmp #PRINTER_FILE
        beq @found
        cmp #APPLICATION        ; an application in a folder above: the
        bne @up                 ; program started from its document's
                                ; folder below it finds its own file (its
                                ; VLIR records; the desktop keeps the
                                ; document's folder current, appfind.s
                                ; Above; the user's geoPaint, 2026-12-04)
@found: jsr Back                ; (keeps X = 0)
        rts
@back:  jsr Back
@e:     lda rootR6
        sta r6L
        lda rootR6+1
        sta r6H
        lda rootA
        ldy rootY
        ldx #FILE_NOT_FOUND
        jmp EFind

; EFirst (module 15's OvFTypes, after drive E's search; r7H as it
; left it): an application's desk accessories: the drive's (rows 0 to d-1)
; and drive E's after them (d to t-1) turned round, E's first: the two
; parts each reversed, then the whole (rows of 17 bytes from ftStart; d
; = ftAll - ftLeft, t = ftAll - r7H). Destroys A, X, Y, r0-r2L.
EFirst: lda ftAll
        sec
        sbc r7H
        sta ftT
        lda ftAll
        sec
        sbc ftLeft
        sta ftD
        lda #0                  ; the drive's
        ldx ftD
        jsr Reverse
        lda ftD                 ; E's
        ldx ftT
        jsr Reverse
        lda #0                  ; all
        ldx ftT
        ; (falls into Reverse)

; Reverse: rows A to X-1 in reverse order.
Reverse:
        sta ftLo
        stx ftHi
@pair:  lda ftHi                 ; two rows or more left? (an empty part,
        sec                     ; X = A, counted down below 0 once)
        sbc ftLo
        cmp #2
        bcc @end
        dec ftHi
        lda ftHi
        jsr RowAt
        lda r0L
        sta r1L
        lda r0H
        sta r1H
        lda ftLo
        jsr RowAt
        ldy #16
@swap:  lda (r0),y
        tax
        lda (r1),y
        sta (r0),y
        txa
        sta (r1),y
        dey
        bpl @swap
        inc ftLo
        bne @pair               ; (always)
@end:   rts

; RowAt: r0 = ftStart + 17 * A. Destroys A, X.
RowAt:  tax
        lda ftStart
        sta r0L
        lda ftStart+1
        sta r0H
@add:   dex
        bmi @end
        lda r0L
        clc
        adc #17
        sta r0L
        bcc @add
        inc r0H
        bne @add
@end:   rts

ftD:    .byte 0
ftT:    .byte 0
ftLo:   .byte 0
ftHi:   .byte 0
