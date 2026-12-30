; gush on the C128: one program for 40 and for 80 columns (docs/design/GUSH.md,
; "Screen"). The console is the only code that differs: console.s, assembled
; once for each width and linked at the same place, SCREEN, as the VLIR
; records 6 (40 columns) and 7 (80). ScreenInit loads the one for the screen
; in use; the others call it through the jump table at its start and find its
; measures in the table behind that. What both parts keep in memory (the
; cursor, the text on the screen) is here. Empty on the C64, whose gush has
; its console in the core. Own code.

        .include "geos.inc"
        .include "gush.inc"

.if SCREENS

        .export ScreenInit, conCol, conRow, shadow, lettersEnd
        .exportzp glyph, cell, shPtr
        ; the parts' jump table and measures: console.s, Part, in this order
        .export ConInit         := SCREEN
        .export ConPut          := SCREEN + 3
        .export ConPuts         := SCREEN + 6
        .export ConNewLine      := SCREEN + 9
        .export ConClear        := SCREEN + 12
        .export ConSet          := SCREEN + 15
        .export ConRedraw       := SCREEN + 18
        .export ConCursor       := SCREEN + 21
        .export ConStatus       := SCREEN + 24
        .export KeysChanged     := SCREEN + 27
        .export scColsP1        := SCREEN + 30
        .export scCols          := SCREEN + 31
        .export scColsM1        := SCREEN + 32
        .export scColsM2        := SCREEN + 33
        .export scColsM3        := SCREEN + 34
        .export scCellW         := SCREEN + 35
        .export scCloseLo       := SCREEN + 36
        .export scCloseHi       := SCREEN + 37
        .export scMore          := SCREEN + 38
        .export scMoreM1        := SCREEN + 39
        .export ConMove         := SCREEN + 40
        .export ConRow          := SCREEN + 43
        .export ConRowOf        := SCREEN + 46

GetBlock        = $C1E4         ; GEOS jump table
ReadFile        = $C1FF
EnterDeskTop    = $C22C
graphMode       = $3F           ; GEOS 128: bit 7 set in 80 columns
REC_40          = 6             ; the parts' records

        .segment "ZEROPAGE"
glyph:          .res 2          ; ConCell: the glyph, the cell in the bitmap
cell:           .res 2
shPtr:          .res 2          ; a row of the shadow

        .segment "CODE"

; ScreenInit: the part for the screen in use, from gush's own file
; (dirEntryBuf still holds its entry, and does afterwards). A part that
; cannot be read: back to the desktop, as nothing can be shown.
ScreenInit:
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
        ldx #2 + 2 * REC_40
        bit graphMode
        bpl :+
        ldx #2 + 2 * (REC_40 + 1)
:       lda diskBlkBuf,x
        beq @fail
        sta r1L
        lda diskBlkBuf + 1,x
        sta r1H
        lda #<SCREEN
        sta r7L
        lda #>SCREEN
        sta r7H
        lda #<($5000 - SCREEN)
        sta r2L
        lda #>($5000 - SCREEN)
        sta r2H
        jsr ReadFile
        txa
        bne @fail
        rts
@fail:  jmp EnterDeskTop

        .segment "DATA"
lettersEnd:     .byte 129       ; the code after the language's last letter
conCol:         .byte 0
conRow:         .byte 0

        .segment "HIGHBSS"
shadow:         .res 23 * 80    ; (the wider screen's; 24 * 53 is less)
        .assert 23 * 80 >= 24 * 53, error, "shadow"

.endif
