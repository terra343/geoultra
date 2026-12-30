; counter: a document of its own, as a VLIR file. The first start makes "Counter
; doc" on the program's disk, with a number in record 0; every start adds
; one to it. Only GEOS 2.0's calls. A click returns to the desktop.
; Every disk call gives X = 0 or an error number: always look at it.
; Build: docs/reference/DEVELOPER_GUIDE.md, "Building".

        .include "ex.inc"
        .segment "CODE"

Start:  LoadW otherPressVec, Click
        clc                     ; no menu, no icons: the mouse switched on here
        jsr StartMouseMode      ; (clc: the pointer stays where it is)
        jsr Clear
        jsr Count
        txa
        bne Failed
        lda count
        sta r0L
        lda count+1
        sta r0H
        lda #<TxtCount
        ldx #>TxtCount
        jmp ShowNo

Failed: sta r0L                 ; "Disk error 5" and the like
        lda #0
        sta r0H
        lda #<TxtError
        ldx #>TxtError

; ShowNo: the text at A/X, then the number in r0.
ShowNo: ldy r0L
        sty number
        ldy r0H
        sty number+1
        sta r0L
        stx r0H
        lda #16
        sta r11L
        lda #0
        sta r11H
        lda #40                 ; the baseline
        sta r1H
        jsr PutString           ; r11 is now after the text
        lda number
        sta r0L
        lda number+1
        sta r0H
        lda #%11000000          ; at the left, without leading zeros
        jmp PutDecimal

; Count: the number read, one added, written back. Out: X = 0 or an error.
Count:  LoadW r0L, DocName
        jsr OpenRecordFile
        txa
        beq @read
        cpx #FILE_NOT_FOUND
        bne @end                ; (another error: not ours to repair)
        LoadW r9L, Header       ; SaveFile makes an empty VLIR file from a header
        lda #0
        sta r10L                ; its place: from the first directory page
        jsr SaveFile
        txa
        bne @end
        LoadW r0L, DocName
        jsr OpenRecordFile
        txa
        bne @end
        jsr AppendRecord        ; record 0, still empty
        txa
        bne @close
        beq @add                ; (always)
@read:  lda #0
        jsr PointRecord
        txa
        bne @close
        LoadW r7L, count
        LoadW r2L, 2            ; no more than there is room for
        jsr ReadRecord
        txa
        bne @close
@add:   inc count
        bne @write
        inc count+1
@write: LoadW r7L, count
        LoadW r2L, 2
        jsr WriteRecord
@close: txa                     ; the file is closed after an error as well
        pha
        jsr CloseRecordFile     ; writes the index and the BAM
        pla
        beq @end                ; (X = CloseRecordFile's own answer)
        tax
@end:   rts

Clear:  lda #0
        jsr SetPattern
        lda #0
        sta r2L
        sta r3L
        sta r3H
        lda #199
        sta r2H
        lda rightMargin
        sta r4L
        lda rightMargin+1
        sta r4H
        jmp Rectangle

; Click: GEOS calls it when the button goes down and when it comes up: only down
; counts (the program may have been started by a double click).
Click:  lda mouseData
        bpl Quit
        rts
Quit:   jmp EnterDeskTop

TxtCount:       .byte "Number of starts: ", 0
TxtError:       .byte "Disk error ", 0
DocName:        .byte "Counter doc", 0

; The document's file header (GEOS_REFERENCE.md, "File header block").
; Its first word is the name; SaveFile puts $00 $FF there on disk.
Header: .word DocName
        .byte 3, 21, $BF        ; the icon: 24 x 21 pixels, not packed
        .byte $FF, $FF, $FF
        .repeat 19
        .byte $80, $00, $01
        .endrepeat
        .byte $FF, $FF, $FF
        .byte $83               ; USR, closed
        .byte 7                 ; APPL_DATA: an application's document
        .byte 1                 ; VLIR
        .word 0, $FFFF, 0       ; start, end, start routine: none
        .byte "Counter doc V1.0", 0, 0, 0, 0
        .byte "GeoUltra example", 0, 0, 0, 0
        .byte "counter     V1.0", 0, 0, 0, 0
        .res 256 - (* - Header), 0

count:  .word 0
number: .word 0
