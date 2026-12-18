; GeoUltra Desktop: "make PostScript" from the context menu (overlay 1,
; ovl.s; moved out of overlay 7, ctxmenu.s, on 2026-12-17 for the "disk >"
; submenu). Own code.

        .include "geos.inc"
        .include "desktop.inc"

        .import FileEngine, EntryR0, RunE, appName, docShort, docDrive
        .export Ov_MakePS

O_CLASS         = $4D           ; a file header's class (permanent name)

        .segment "OV1"

; Ov_MakePS (list.s TaskOrMount, the context menu's item 1 on a document): a geoWrite 2.x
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

; IsWrite: C clear when the entry fetched (entryName in the current
; folder) is a geoWrite 2.x document: its header's class "Write Image
; V2" (FE_STAT reads the header into fileHeader). A copy of ctxmenu.s's
; (its context menu names item 1 by it; an overlay calls no other).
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

WriteClass:     .byte "Write Image V2"
WRITE_LEN       = * - WriteClass
PsApp:          .byte "GU PostScript", 0
PS_APP_LEN      = * - PsApp - 1
statBuf:        .res 16         ; (FE_STAT's info)
