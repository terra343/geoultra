; A document in another folder than its program, on the same drive
; (overlay module 150; issue #47, the user's decision 2026-12-11). Also in
; this module, for its room: BasicApp (geoBASIC on the C128) and DaDrives
; (drive letters in Photo and Text Manager).
; GEOS keeps one current folder per drive. To start a program for a
; document, the desktop makes the program's folder current (appfind.s
; AppGo); when that folder is not above the document's, the document's
; folder on that drive was lost and the program did not find its
; document (geoWrite: error 1:05). Now:
;
; 1. The desktop calls FE_DOCFOLD just before it leaves the document's
;    folder: that folder waits (appDrv bit 7, appT/appS).
; 2. LdApplic's AppGate (sysdrive.s, module 15) arms what waits (bit 6)
;    and drops anything older: a start that fails after arming leaves
;    nothing for the next one.
; 3. After the program is loaded from its folder, before it runs
;    (LdApplic: Y2kApp, module 134 calls entry 3), the armed folder is
;    made current on the current drive (the document's, under whatever
;    letter drvswap.s gave it), the program's folder is kept in appT/appS
;    with appDrv = that drive, the drive opened again (curDirHead and the
;    disk name: a native folder's own name) and the name given to the
;    program as its document's disk (dataDiskName), so that both agree.
; 4. While it runs, a search that the folders above the document's
;    did not answer tries the program's folder once (rootmerge.s, Up):
;    the program finds its own file (geoWrite's records, geoPaint's
;    FindFTypes for its class).
;
; The three bytes are resident (CODE), so each task's snapshot and a
; hibernated session keep their own. Own code.

        .include "geos.inc"
        .include "kcalls.inc"
        .include "engine.inc"
        .include "docfold.inc"

        .export appDrv, appT, appS
        .import folderT, folderS, drvAnswer
.if MACHINE = 128
        .import BasicStores     ; (gate128.s)
.endif

DRV_HERE        = $7F           ; (as in drvlist.s)
O_GHCLASS       = $4D
DA_NAME         = 9             ; characters compared
GetPtrCurDkNm   = $C298         ; GEOS jump table
CopyFString     = $C268
NAME_LEN        = 16            ; a disk name (dataDiskName holds 16 and 0)


        .segment "CODE"         ; (resident; the last free bytes)

appDrv:         .byte 0         ; APP_WAIT or APP_ARMED (appT/S the
                                ; document's folder), or the drive whose
                                ; current program came from appT/S, or 0
appT:           .byte 0
appS:           .byte 0

        .segment "OVL150"
        .scope Mod150

        jmp OvDocFold           ; entry 0: FE_DOCFOLD (engine.s)
        jsr BasicApp            ; entry 3: a program loaded (y2k.s): made with
        jmp OvAtStart           ; geoBASIC? then a document's folder

; DaDrives (entry 9, a desk accessory loaded, y2k.s): Photo Manager and Text Manager (2.1) have no drive choice: they
; use the current drive all the time. Their file box gets the drive letters,
; and a letter switches the drive in the box (drvAnswer = DRV_HERE, drvlist.s
; Here). fileHeader = the accessory's. Destroys A, X, Y.
DaDrives:
        ldx #0
@name:  ldy #0
@char:  lda DaNames,x
        cmp fileHeader + O_GHCLASS,y
        bne @skip
        inx
        iny
        cpy #DA_NAME
        bne @char
        lda #DRV_HERE
        sta drvAnswer
@end:   rts
@skip:  inx                     ; the next name
        iny
        cpy #DA_NAME
        bne @skip
        cpx #DaNamesEnd - DaNames
        bne @name
        rts
DaNames: .byte "Photo Mgr", "Text Mgr "
DaNamesEnd:

; BasicApp: a program made with geoBASIC (its header names "basic" as the
; creator) keeps the address of BitmapUp's stores that it changes (graphics.s
; BitmapLine), as found when it was made: $E45C in GEOS 2.0, other code here,
; which it damaged when it quit (#158). With that address empty it searches
; at its start, as geoBASIC itself does. The address's place comes from the
; routine that reads it (the search is in record 1, not loaded yet), in two
; versions: the later one (programs of 1996, Bruce Thomas' disk) has a test for
; the C128 behind it.
; Destroys A, X, Y, r0, r1.
O_GHCREATOR     = $75
BASIC_LEN       = 5
BASIC_PAT       = 15            ; (a version's length, the same for both)
BASIC_VAR       = 6             ; (the variable's address in it)
BasicApp:
.if ::MACHINE = 128
        lda #$91                ; the stores it finds as built (a program that
        sta BasicStores         ; crashed left them changed)
        lda #r6
        sta BasicStores+3
.endif
        ldx #BASIC_LEN - 1
@name:  lda BasicName,x
        cmp fileHeader + O_GHCREATOR,x
        bne @end
        dex
        bpl @name
        inx
        stx r0L
        lda #$04                ; (applications from $0400)
        sta r0H
@at:    ldx #BASIC_PAT - 1
        jsr BasicIs
        bmi @found
        ldx #2 * BASIC_PAT - 1
        jsr BasicIs
        bpl @next
@found: ldy #BASIC_VAR          ; found: its variable's address
        lda (r0),y
        sta r1L
        iny
        lda (r0),y
        sta r1H
        lda #0
        tay
        sta (r1),y
        iny
        sta (r1),y
        rts
@next:  inc r0L
        bne @at
        inc r0H
        lda r0H
        cmp r7H                 ; (the end of what was loaded)
        bcc @at
@end:   rts

; BasicIs: N set when the version of BasicPat that ends at X stands at r0.
; Destroys A, X, Y.
BasicIs:
        ldy #BASIC_PAT - 1
@byte:  lda BasicPat,x
        beq @any
        cmp (r0),y
        bne @end
@any:   dex
        dey
        bpl @byte
@end:   tya                     ; ($FF: all the same)
        rts
BasicName: .byte "basic"
        .assert * - BasicName = BASIC_LEN, error
; lda var+1 / sta r1H / lda var / sta r1L (0: any), then rts / jsr to it / ldy
; or, later, lda graphMode's copy ($95) / beq + 3 / jmp
BasicPat: .byte $AD, 0, 0, $85, r1H, $AD, 0, 0, $85, r1L, $60, $20, 0, 0, $A0
          .byte $AD, 0, 0, $85, r1H, $AD, 0, 0, $85, r1L, $A5, $95, $F0, 3, $4C
        .assert * - BasicPat = 2 * BASIC_PAT, error

; OvDocFold (FE_DOCFOLD): r0L = 1: the current drive's current folder
; waits for the next program start; 0: nothing waits. X = 0.
OvDocFold:
        lda argR0
        beq @set                ; (A = 0: nothing waits)
        ldx curDrive
        lda folderT-8,x
        sta appT
        lda folderS-8,x
        sta appS
        lda #APP_WAIT
@set:   sta appDrv
        ldx #0
        rts

; OvAtStart (LdApplic, after the program's load, before its start): the
; armed document folder current on the current drive, the program's
; folder kept (above). Nothing armed: appDrv = 0 (a program from
; anywhere else has no folder of its own to fall back on). Destroys A,
; X, Y, r0-r5 (LdApplic sets r0L, r2, r3, r7 again).
OvAtStart:
        bit appDrv
        bvs @armed
        lda #0
        sta appDrv
        rts
@armed: ldx curDrive
        stx appDrv
        lda folderT-8,x         ; the two folders change places
        ldy appT
        sta appT
        tya
        sta folderT-8,x
        lda folderS-8,x
        ldy appS
        sta appS
        tya
        sta folderS-8,x
        jsr OpenDisk            ; curDirHead and the disk name of the
        txa                     ; document's folder
        bne @end                ; (an error: the program will say so)
        ldx #r4
        jsr GetPtrCurDkNm
        lda #<dataDiskName
        sta r5L
        lda #>dataDiskName
        sta r5H
        ldx #r4
        ldy #r5
        lda #NAME_LEN
        jmp CopyFString
@end:   rts

        .endscope
