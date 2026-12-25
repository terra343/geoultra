; The C128's desktop and Settings: one file for 40 and for 80 columns. Record
; 0 is this starter, records 1 to PARTS the program for 40 columns (its core,
; then its overlays, ovlcore.inc with REC_BASE), the next PARTS the one for 80:
; the same sources built twice, as the two layouts differ in many small places
; (gush has one core for both, src/gush/screen.s). The starter moves itself to
; the overlays' area, loads the core for the screen in use to $0400 and starts
; it, with r0-r3 and dirEntryBuf (the program's own entry) as GEOS gave them.
; Input: PARTS (ca65 -D). Own code.

        .include "geos.inc"

GetBlock        = $C1E4         ; GEOS jump table
ReadFile        = $C1FF
EnterDeskTop    = $C22C
graphMode       = $3F           ; GEOS 128: bit 7 set in 80 columns
CORE            = $0400
TRANS           = $5000

        .org CORE
        ldx #0
@copy:  lda Moved,x
        sta TRANS,x
        inx
        cpx #<(Moved_END - Moved_AT)
        bne @copy
        jmp TRANS
Moved:
        .org TRANS
Moved_AT:
        ldx #7
@save:  lda r0,x
        sta kept,x
        dex
        bpl @save
        lda dirEntryBuf + OFF_DE_TR_SC
        sta r1L
        lda dirEntryBuf + OFF_DE_TR_SC + 1
        sta r1H
        lda #<diskBlkBuf        ; the index: record n at 2 + 2 * n
        sta r4L
        lda #>diskBlkBuf
        sta r4H
        jsr GetBlock
        txa
        bne @fail
        ldx #2 + 2 * 1
        bit graphMode
        bpl :+
        ldx #2 + 2 * (1 + PARTS)
:       lda diskBlkBuf,x
        beq @fail
        sta r1L
        lda diskBlkBuf + 1,x
        sta r1H
        lda #<CORE
        sta r7L
        sta r2L                 ; (at most TRANS - CORE = $4C00 bytes)
        lda #>CORE
        sta r7H
        lda #>(TRANS - CORE)
        sta r2H
        jsr ReadFile
        txa
        bne @fail
        ldx #7
@back:  lda kept,x
        sta r0,x
        dex
        bpl @back
        jmp CORE
@fail:  jmp EnterDeskTop
kept:   .res 8
Moved_END:
        .assert <CORE = <(TRANS - CORE), error, "r2L"
        .assert Moved_END - Moved_AT < 256, error, "the copy's count"
