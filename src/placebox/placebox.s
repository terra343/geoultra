; The place box: GeoUltra's standard box for a drive, a folder and a name (docs/design/
; PLACEBOX.md), a desk accessory on drive E that programs start with placebox.inc. Without
; a program's block (chosen in the geos menu) it ends at once.
; The folder's entries wait in the program's REU, bank 0, which GEOS uses for its own moves
; only (LIST_AT on; MoveData's use begins at 0 and is as long as what is moved): ENTRY
; bytes each, in the order they came; `order` has their numbers sorted.
; x is counted in units of 2 dots, in 80 columns of 4 (X11, Rect).
; Own code.

        .include "geos.inc"
        .include "engine.inc"
        .include "placebox.inc"

SetPattern      = $C139         ; GEOS jump table
Rectangle       = $C124
InvertRectangle = $C12A
FrameRectangle  = $C127
HorizontalLine  = $C118
PutChar         = $C145
PutString       = $C148
UseSystemFont   = $C14B
GetRealSize     = $C1B1
ColorCard       = $C2F8         ; (the C128's)
ColorRectangle  = $C2FB
vdcClrMode      = $88BE
StartMouseMode  = $C14E
VerticalLine    = $C121
REU_STASH       = 0             ; Colours
REU_FETCH       = 1
PutDecimal      = $C184
RstrAppl        = $C23E
InitTextPrompt  = $C1C0
PromptOn        = $C29B
PromptOff       = $C29E
stringX         = $84BE         ; GEOS's place for the cursor
stringY         = $84C0
StashRAM        = $C2C8
FetchRAM        = $C2CB
guExtTable      = $C0E4
FE_ENTRY        = 30
C128_KIND       = $C013         ; bit 7: a C128
GMODE           = $3F           ; there, bit 7: 80 columns
block           = $FB           ; a0: the program's block (placebox.inc)

; The box, in units and lines, on the 8 x 8 cells of the colours: rows 3 to 23. The list (its
; bar beside it) and the name's field are white, all else has the colours of a frame.
LEFT            = 8
RIGHT           = 151
TOP             = 24
BOTTOM          = 191
IN_L            = LEFT + 4      ; what is in it
IN_R            = RIGHT - 4
TITLE_B         = TOP + 14      ; the title bar's lower edge
TITLE_Y         = TOP + 10      ; base lines
PLACE_T         = TITLE_B + 5   ; the places' buttons
PLACE_B         = PLACE_T + 12
PATH_Y          = 67
LIST_T          = 72
ROW_H           = 10
ROWS            = 7
LIST_B          = LIST_T + ROWS * ROW_H + 1
BAR_L           = 140           ; the scroll bar
ARROW_H         = 11
TRACK_T         = LIST_T + ARROW_H + 1
TRACK_B         = LIST_B - ARROW_H - 1
THUMB_H         = 12
NAME_T          = 152
NAME_B          = NAME_T + 15
NAME_Y          = NAME_T + 10
NAME_L          = 32
CARET_UP        = 7             ; the cursor's top above the letters' baseline, its height
CARET_H         = 9
BUT_T           = 173           ; OK, Cancel
BUT_B           = BUT_T + 12
BUT_W           = 24
NEW_L           = 60            ; New folder
NEW_W           = 38
WHITE_PAPER     = $01           ; black on white (the C64's colour matrix)
FRAME_PAPER     = $BF           ; dark grey on light grey, GeoUltra's own look
FRAME_80        = $0E           ; (the VDC's: ink, paper) black on light grey
WHITE_80        = $0F           ; and on white
CELLS80         = (RIGHT + 1 - LEFT) / 2
COLOUR_KEPT     = $C400         ; the program's colours meanwhile, bank 0, behind the list
COLOURS         = COLOR_MATRIX + 40 * (TOP / 8)
COLOURS_LEN     = 40 * ((BOTTOM + 1 - TOP) / 8)

PLACES_MAX      = 9
PLACE_LEN       = 9             ; a place's name with its 0
ENTRY           = 64            ; an entry: its kind, its size in KB (2 bytes), its name
E_KIND          = 0
E_SIZE          = 1
E_NAME          = 3
E_NAME_MAX      = ENTRY - E_NAME - 1
LIST_AT         = $4000
ENTRIES_MAX     = 512
KIND_UP         = 0             ; "..", folders, files: sorted so
KIND_FOLDER     = 1
KIND_FILE       = 2
NAME_MAX        = 48            ; a typed name

.enum                           ; what the line below the list asks
        M_NAME
        M_FOLDER                ; a new folder's name
        M_REPLACE
        M_SAID                  ; it says something: until the next key or click
.endenum

.macro LoadW at, value
        lda #<(value)
        sta at
        lda #>(value)
        sta at + 1
.endmacro
.macro Text at                  ; A/Y = a text
        lda #<(at)
        ldy #>(at)
.endmacro

        .segment "CODE"

Start:  ldy #PB_MAGIC           ; a program's block?
        lda (block),y
        cmp #'P'
        bne @no
        iny
        lda (block),y
        cmp #'B'
        beq @is
@no:    jmp RstrAppl
@is:    ldy #PB_FLAGS
        lda (block),y
        sta flags
        iny
        lda (block),y
        sta title
        iny
        lda (block),y
        sta title + 1
        iny
        lda (block),y
        sta back
        sta r0L
        iny
        lda (block),y
        sta back + 1
        sta r0H
        lda guExtTable
        clc
        adc #FE_ENTRY
        sta engine
        lda guExtTable + 1
        adc #0
        sta engine + 1
        lda #0
        sta wide
        bit C128_KIND
        bpl :+
        lda GMODE
        sta wide
:       ldy #0                  ; the path to begin with
@path:  lda (r0),y
        sta path,y
        beq @split
        iny
        bpl @path
        lda #0
        sta path - 1,y
@split: jsr LastPart            ; its last part is the name
        ldy #0
        lda path,x
        bne :+
        sta path                ; (no folder in it)
        beq @root
:       inx
@name:  lda path,x
        sta name,y
        beq @cut
        inx
        iny
        cpy #NAME_MAX
        bcc @name
        lda #0
        sta name,y
@cut:   jsr LastPart
        lda #0
        sta path,x
        beq @folder
@root:  sta name
@folder:
        jsr UseSystemFont
        lda #ST_WR_FORE
        sta dispBufferOn
        jsr Box
        jsr ReadPlaces
        jsr DrawPlaces
        jsr GoPath
        LoadW keyVector, Key
        LoadW otherPressVec, Press
        clc                     ; (the pointer stays where it is)
        jmp StartMouseMode

; LastPart: X = where path's last "/" is (its end when there is none).
LastPart:
        ldy #$FF
        ldx #0
@ch:    lda path,x
        beq @end
        cmp #'/'
        bne :+
        txa
        tay
:       inx
        bne @ch
@end:   tya
        bmi @r                  ; (none: X is the end)
        tax
@r:     rts

Engine: jmp (engine)

; Done: the path `full` for the program; A = PB_CHOSEN or PB_REPLACE. Leave: PB_NONE.
Done:   ldy #PB_RESULT
        sta (block),y
        lda back
        sta r0L
        lda back + 1
        sta r0H
        ldy #PB_SIZE - 1
@c:     lda full,y
        sta (r0),y
        dey
        bpl @c
Leave:  jsr CaretOff
        lda coloured
        beq :+
        ldy #REU_FETCH
        jsr Colours
:       jmp RstrAppl

; --- drawing

; X16: A = units; back A/X = dots.
X16:    ldx #0
        stx hi
        asl
        rol hi
        bit wide
        bpl :+
        asl
        rol hi
:       ldx hi
        rts

; Rect: r2-r4 from A = left, X = right (units, the last one's last dot), r2 set by the caller.
Rect:   pha
        txa
        jsr X16
        ora #1
        bit wide
        bpl :+
        ora #2
:       sta r4L
        stx r4H
        pla
        jsr X16
        sta r3L
        stx r3H
        rts

; FillR: the rectangle r2-r4 with pattern `pat`.
FillR:  lda pat
        jsr SetPattern
        jmp Rectangle
White:  ldy #0
        sty pat
        jsr Rect
        jmp FillR
Frame:  jsr White
        lda #$FF
        jmp FrameRectangle

; At: the text's place: A = units, Y = its base line.
At:     sty r1H
        jsr X16
        sta r11L
        stx r11H
        rts

; Say: the text A/Y; no letter goes past `edge` (units).
Say:    sta r0L
        sty r0H
SayR:   lda edge
        jsr X16
        sta rightMargin
        stx rightMargin + 1
        ldy #0
@ch:    sty at
        lda (r0),y
        beq @r
        ldx r0L                 ; (PutChar destroys r1-r10, not r0)
        stx keep
        ldx r0H
        stx keep + 1
        jsr PutChar
        lda keep
        sta r0L
        lda keep + 1
        sta r0H
        ldy at
        iny
        bne @ch
@r:     rts

Box:    bit wide                ; the colours; none in 80 columns without colours, or with
        bpl :+                  ; cells lower than 8 lines
        ldx vdcClrMode
        beq @none
        cpx #3
        bcc :+
@none:  jmp @draw
:       inc coloured
        ldy #REU_STASH
        jsr Colours
        lda #TOP / 8
        ldx #(BOTTOM + 1 - TOP) / 8
        ldy #LEFT / 4
        sty n
        ldy #(RIGHT + 1 - LEFT) / 4
        sty at
        ldy #FRAME_PAPER
        jsr Paper
        lda #LIST_T / 8
        ldx #9
        ldy #IN_L / 4
        sty n
        ldy #(BAR_L - IN_L) / 4
        sty at
        ldy #WHITE_PAPER
        jsr Paper
        lda #NAME_T / 8
        ldx #2
        ldy #NAME_L / 4
        sty n
        ldy #(IN_R + 1 - NAME_L) / 4
        sty at
        ldy #WHITE_PAPER
        jsr Paper
@draw:  lda #TOP
        sta r2L
        lda #BOTTOM
        sta r2H
        lda #LEFT
        ldx #RIGHT
        jsr Frame
        lda #TITLE_B            ; the title bar: stripes, the title in the middle of them
        jsr Across
        lda #TOP + 3
@stripe:
        pha
        jsr Across
        pla
        clc
        adc #2
        cmp #TITLE_B - 1
        bcc @stripe
        lda #SET_BOLD
        sta currentMode
        lda title
        sta r0L
        lda title + 1
        sta r0H
        jsr Width               ; its width in dots
        lsr r5H                 ; r5: half of it, and 6 dots at each side
        ror r5L
        lda #(LEFT + RIGHT + 1) / 2
        jsr X16
        sta r11L
        stx r11H
        clc
        adc r5L
        sta r4L
        txa
        adc r5H
        sta r4H
        lda r11L
        sec
        sbc r5L
        sta r11L
        lda r11H
        sbc r5H
        sta r11H
        lda r11L
        sec
        sbc #6
        sta r3L
        lda r11H
        sbc #0
        sta r3H
        lda r4L
        clc
        adc #6
        sta r4L
        bcc :+
        inc r4H
:       lda #TOP + 2
        sta r2L
        lda #TITLE_B - 1
        sta r2H
        lda r11H
        pha
        lda r11L
        pha
        lda #0
        jsr SetPattern
        jsr Rectangle
        pla
        sta r11L
        pla
        sta r11H
        lda #TITLE_Y
        sta r1H
        lda #RIGHT - 2
        sta edge
        lda title
        ldy title + 1
        jsr Say
        lda #0
        sta currentMode
        lda #IN_L
        ldx #IN_L + BUT_W
        jsr Button
        Text TOk
        jsr Caption
        lda #IN_R - BUT_W
        ldx #IN_R
        jsr Button
        Text TCancel
        jsr Caption
        bit flags               ; (a folder is made when saving)
        bmi @r
        lda #NEW_L
        ldx #NEW_L + NEW_W
        jsr Button
        Text TNew
        jmp Caption
@r:     rts

; Across: a line of the title bar at line A.
Across: sta r11L
        lda #LEFT + 1
        ldx #RIGHT - 1
        jsr Rect
        lda #$FF
        jmp HorizontalLine

; Button: from A to X (units) in the buttons' lines, a shadow below and right of it.
Button: ldy #BUT_T
        sty r2L
        ldy #BUT_B
        sty r2H
Raised: sta capL                ; (r2: other lines)
        stx capR
        ldy r2H
        dey
        dey
        dey
        sty capY
        jsr Frame
        inc r3L                 ; the shadow
        inc r4L
        bne :+
        inc r4H
:
        lda r2H
        clc
        adc #1
        sta r11L
        lda #$FF
        jsr HorizontalLine
        inc r2L
        lda r2L
        sta r3L
        lda r2H
        clc
        adc #1
        sta r3H
        lda #$FF
        jmp VerticalLine
; Caption: the text A/Y in the middle of the button just drawn (CaptionR: the text r0).
Caption:
        sta r0L
        sty r0H
CaptionR:
        jsr Width
        lsr r5H
        ror r5L
        lda capR
        sta edge
        clc
        adc capL
        ror                     ; (C: the sum's ninth bit)
        jsr X16
        sec
        sbc r5L
        sta r11L
        txa
        sbc r5H
        sta r11H
        lda capY
        sta r1H
        jmp SayR

; Width: r5 = the width of the text r0 in the current style.
Width:  ldy #0
        sty r5L
        sty r5H
@ch:    sty at
        lda (r0),y
        beq @r
        ldx currentMode
        jsr GetRealSize         ; Y: its width
        tya
        clc
        adc r5L
        sta r5L
        bcc :+
        inc r5H
:       ldy at
        iny
        bne @ch
@r:     rts

; Colours: the program's colours in the box's rows kept (Y = REU_STASH) or put back.
Colours:
        bit wide
        bmi Colours80
        LoadW r0, COLOURS
        LoadW r1, COLOUR_KEPT
        LoadW r2, COLOURS_LEN
        lda #0
        sta r3L
        cpy #REU_STASH
        beq :+
        jmp FetchRAM
:       jmp StashRAM

; Colours80: the same from the VDC's memory, a row of cells at a time by way of `full`.
Colours80:
        sty pat
        LoadW r1, COLOUR_KEPT
        lda #TOP
        sta r11L
@row:   lda pat
        beq @cells              ; (REU_STASH: read first)
        jsr @reu
        jsr FetchRAM
@cells: ldy #0
        sty r3H
        lda #LEFT * 4
        sta r3L
@cell:  sty keep
        lda full,y
        ldx pat
        cpx #REU_FETCH          ; (C set: ColorCard sets it)
        jsr ColorCard
        ldy keep
        ldx pat
        bne :+
        sta full,y
:       lda r3L
        clc
        adc #8
        sta r3L
        bcc :+
        inc r3H
:       iny
        cpy #CELLS80
        bcc @cell
        lda pat
        bne :+
        jsr @reu
        jsr StashRAM
:       lda r1L
        clc
        adc #CELLS80
        sta r1L
        bcc :+
        inc r1H
:       lda r11L
        clc
        adc #8
        sta r11L
        cmp #BOTTOM
        bcc @row
        rts
@reu:   LoadW r0, full
        LoadW r2, CELLS80
        lda #0
        sta r3L
        rts

; Paper80: Paper with ColorRectangle.
Paper80:
        asl
        asl
        asl
        sta r2L
        txa
        asl
        asl
        asl
        clc
        adc r2L
        sbc #0                  ; (C is clear: one less)
        sta r2H
        tya
        pha
        lda n
        jsr @x16
        sta r3L
        stx r3H
        lda n
        clc
        adc at
        jsr @x16
        sec
        sbc #1
        sta r4L
        txa
        sbc #0
        sta r4H
        pla
        cmp #WHITE_PAPER
        beq :+
        lda #FRAME_80
        .byte $2C               ; (over the next)
:       lda #WHITE_80
        jmp ColorRectangle
@x16:   ldx #0
        stx hi
        ldx #4
@d:     asl
        rol hi
        dex
        bne @d
        ldx hi
        rts

; Paper: colour Y in X rows from row A, `at` cells from cell n on.
Paper:  bit wide
        bmi Paper80
        sty pat
        stx keep
        ldx #>COLOR_MATRIX
        stx r0H
        ldx #<COLOR_MATRIX
        stx r0L
        tax
        beq @rows
@down:  jsr @next
        dex
        bne @down
@rows:  lda n
        clc
        adc r0L
        sta r0L
        bcc @row
        inc r0H
@row:   ldy at
        lda pat
@c:     dey
        sta (r0),y
        bne @c
        jsr @next
        dec keep
        bne @row
        rts
@next:  lda r0L
        clc
        adc #40
        sta r0L
        bcc :+
        inc r0H
:       rts

; DrawPlaces: a button for each place.
DrawPlaces:
        lda #IN_L
        sta edge
        ldx #0
@one:   stx n
        cpx places
        bcs @r
        lda edge
        sta placeL,x
        jsr PlaceAt             ; r0: its name
        jsr Width               ; its width in units, and the edges
        lsr r5H
        ror r5L
        bit wide
        bpl :+
        lsr r5L
:       lda r5L
        clc
        adc #10
        ldx n
        adc placeL,x
        sta placeR,x
        cmp #IN_R + 1           ; (no room for more)
        bcs @cut
        lda #PLACE_T
        sta r2L
        lda #PLACE_B
        sta r2H
        lda placeL,x
        pha
        lda placeR,x
        tax
        pla
        jsr Raised
        ldx n
        jsr PlaceAt
        jsr CaptionR
        ldx n
        lda placeR,x
        clc
        adc #3
        sta edge
        inx
        bne @one
@cut:   stx places
@r:     rts

PlaceAt:                        ; r0 = place X's name
        lda #<placeName
        sta r0L
        lda #>placeName
        sta r0H
@add:   dex
        bmi @r
        lda r0L
        clc
        adc #PLACE_LEN
        sta r0L
        bcc @add
        inc r0H
        bne @add
@r:     rts

; DrawPath: the folder's path: its end when it is long.
DrawPath:
        lda #PATH_Y - 8
        sta r2L
        lda #PATH_Y + 2
        sta r2H
        lda #IN_L
        ldx #IN_R
        jsr White
        lda #IN_R
        sta edge
        lda #IN_L
        ldy #PATH_Y
        jsr At
        ldx #0
@len:   lda path,x
        beq @end
        inx
        bne @len
@end:   txa
        beq @root
        ldy #0
        sec
        sbc #44                 ; (letters that fit for sure)
        bcc :+
        tay
:       tya
        clc
        adc #<path
        pha
        lda #>path
        adc #0
        tay
        pla
        jmp Say
@root:  Text TPlaces
        jmp Say

; DrawList: the rows, the arrows, the thumb.
DrawList:
        lda #LIST_T
        sta r2L
        lda #LIST_B
        sta r2H
        lda #IN_L
        ldx #IN_R
        jsr Frame
        lda #LIST_T             ; the bar
        sta r2L
        lda #LIST_B
        sta r2H
        lda #BAR_L
        ldx #IN_R
        jsr Rect
        lda #$FF
        jsr FrameRectangle
        lda #TRACK_T - 1        ; a box for each arrow
        jsr BarLine
        lda #TRACK_B + 1
        jsr BarLine
        ldx #0                  ; the arrows, a line wider each time
@arrow: stx n
        txa
        clc
        adc #LIST_T + 4
        jsr ArrowLine
        lda #LIST_B - 4
        sec
        sbc n
        jsr ArrowLine
        ldx n
        inx
        cpx #4
        bcc @arrow
        lda #TRACK_T            ; the track, grey when there is more than fits
        sta r2L
        lda #TRACK_B
        sta r2H
        jsr More
        lda #0
        bcc :+
        lda #2
:       sta pat
        lda #BAR_L + 1
        ldx #IN_R - 1
        jsr Rect
        inc r4L
        dec r3L
        jsr FillR
        jsr More
        bcc @rows
        jsr Thumb
        lda #BAR_L
        ldx #IN_R
        jsr Frame
        lda r2L                 ; its grip
        clc
        adc #4
        jsr GripLine
        lda r2L
        clc
        adc #6
        jsr GripLine
        lda r2L
        clc
        adc #8
        jsr GripLine
@rows:  ldx #0
@row:   stx row
        jsr DrawRow
        ldx row
        inx
        cpx #ROWS
        bcc @row
        rts
More:   lda count               ; C set: there are more than fit
        cmp #ROWS + 1
        lda count + 1
        sbc #0
        rts
BarLine:
        sta r11L
        lda #BAR_L
        ldx #IN_R
        bne LineR
GripLine:
        sta r11L
        lda #BAR_L + 2
        ldx #IN_R - 2
LineR:  jsr Rect
        lda #$FF
        jmp HorizontalLine
ArrowLine:                      ; a line of an arrow, n dots to both sides of the middle
        sta r11L
        lda #BAR_L + 4
        jsr X16
        stx r3H
        stx r4H
        tay                     ; (the middle lies between two dots)
        sec
        sbc n
        bit wide
        bpl :+
        sec                     ; (80 columns: twice as wide)
        sbc n
:       sec
        sbc #1
        sta r3L
        tya
        clc
        adc n
        bit wide
        bpl :+
        clc
        adc n
:       sta r4L
        lda #$FF
        jmp HorizontalLine

; Thumb: r2 = its lines.
Thumb:  lda top                 ; TRACK_T + top * its way / (count - ROWS), by subtraction
        sta r5L
        lda top + 1
        sta r5H
        lda #0
        sta r6L
        sta r6H
        ldx #TRACK_B + 1 - TRACK_T - THUMB_H
@mul:   lda r6L
        clc
        adc r5L
        sta r6L
        lda r6H
        adc r5H
        sta r6H
        dex
        bne @mul
        lda count
        sec
        sbc #ROWS
        sta r5L
        lda count + 1
        sbc #0
        sta r5H
        ldx #0
@div:   lda r6L
        sec
        sbc r5L
        sta r6L
        lda r6H
        sbc r5H
        sta r6H
        bcc @end
        inx
        bne @div
@end:   txa
        clc
        adc #TRACK_T
        sta r2L
        adc #THUMB_H - 1
        sta r2H
        rts

; RowLines: r2 = the lines of row X.
RowLines:
        lda #LIST_T + 1
@add:   dex
        bmi @is
        clc
        adc #ROW_H
        bne @add
@is:    sta r2L
        clc
        adc #ROW_H - 1
        sta r2H
        rts

; DrawRow: row `row`, the chosen one inverted.
DrawRow:
        ldx row
        jsr RowLines
        lda #IN_L + 1
        ldx #BAR_L - 1
        jsr White
        jsr RowEntry
        bcs @r
        jsr Fetch
        lda #BAR_L - 2
        sta edge
        lda entry + E_KIND
        cmp #KIND_FILE
        bne @name
        lda entry + E_SIZE      ; its size (the Ultimate's listing has none)
        ora entry + E_SIZE + 1
        beq @name
        ldx row
        jsr RowLines
        lda #BAR_L - 22
        ldy r2H
        dey
        dey
        jsr At
        lda #BAR_L
        jsr X16
        sta rightMargin
        stx rightMargin + 1
        lda entry + E_SIZE
        sta r0L
        lda entry + E_SIZE + 1
        sta r0H
        lda #SET_SUPRESS | 26   ; (to the right, 26 dots)
        jsr PutDecimal
        Text TKB
        jsr SayR0
        lda #BAR_L - 26
        sta edge
@name:  ldx row
        jsr RowLines
        lda #IN_L + 3
        ldy r2H
        dey
        dey
        jsr At
        Text entry + E_NAME
        jsr Say
        lda entry + E_KIND
        cmp #KIND_FOLDER
        bne :+
        lda #'/'
        jsr PutChar
:       jsr RowEntry            ; the chosen one?
        cmp sel
        bne @r
        cpx sel + 1
        beq Mark
@r:     rts
; Mark: row `row` inverted.
Mark:   ldx row
        jsr RowLines
        lda #IN_L + 1
        ldx #BAR_L - 1
        jsr Rect
        jmp InvertRectangle
SayR0:  sta r0L
        sty r0H
        ldy #0
        lda #BAR_L
        sta edge
        jmp SayR

; RowEntry: A/X = the entry's place in `order` for row `row`. C set: none.
RowEntry:
        lda row
        clc
        adc top
        pha
        lda top + 1
        adc #0
        tax
        pla
        cpx count + 1
        bcc @r
        bne @no
        cmp count
        bcs @no
        rts
@no:    sec
@r:     rts

; Fetch: entry = the one at place A/X.
Fetch:  jsr Order
FetchN: jsr EntryAt             ; (number A/X)
        jmp FetchRAM

; Order: A/X = the number of the entry at place A/X.
Order:  jsr OrderAt
        ldy #0
        lda (r0),y
        pha
        iny
        lda (r0),y
        tax
        pla
        rts
OrderAt:                        ; r0 = place A/X in `order`
        stx r0H
        asl
        rol r0H
        clc
        adc #<order
        sta r0L
        lda r0H
        adc #>order
        sta r0H
        rts

; EntryAt: r0-r3L for `entry` and the REU's place of number A/X.
EntryAt:
        stx r1H                 ; * 64
        sta r1L
        ldx #6
@s:     asl r1L
        rol r1H
        dex
        bne @s
        lda r1H
        clc
        adc #>LIST_AT
        sta r1H
        LoadW r0, entry
        LoadW r2, ENTRY
        lda #0
        sta r3L
        rts

; DrawName: the line below the list: what is asked, and in the field the name or a message.
DrawName:
        jsr CaretOff
        lda #NAME_T
        sta r2L
        lda #NAME_B
        sta r2H
        lda #IN_L
        ldx #NAME_L - 1
        jsr White
        bit flags               ; (opening: no name to type)
        bmi @field
        lda #NAME_L - 1
        sta edge
        lda #IN_L
        ldy #NAME_Y
        jsr At
        ldx mode
        cpx #M_FOLDER
        beq :+
        Text TName
        jsr Say
        jmp @field
:       Text TFolder
        jsr Say
@field: lda #NAME_T
        sta r2L
        lda #NAME_B
        sta r2H
        lda #NAME_L
        ldx #IN_R
        jsr Frame
        lda #IN_R - 1
        sta edge
        lda #NAME_L + 3
        ldy #NAME_Y
        jsr At
        ldx mode
        cpx #M_REPLACE
        beq @replace
        cpx #M_SAID
        beq @said
        bit flags
        bpl Field
        lda sel + 1             ; opening: the chosen file
        bmi @r
        lda sel
        ldx sel + 1
        jsr Fetch
        lda entry + E_KIND
        cmp #KIND_FILE
        bne @r
        lda #NAME_L + 3         ; (Fetch took r11)
        ldy #NAME_Y
        jsr At
        Text entry + E_NAME
        jmp Say
@r:     rts
@replace:
        Text TReplace
        jmp Say
@said:  lda saidAt
        ldy saidAt + 1
        jmp Say
Field:  jsr CaretOff
        lda #NAME_T + 1         ; only what is in the frame
        sta r2L
        lda #NAME_B - 1
        sta r2H
        lda #NAME_L + 1
        ldx #IN_R - 1
        jsr White
        lda #IN_R - 2
        sta edge
        lda #NAME_L + 3
        ldy #NAME_Y
        jsr At
        ldx #0                  ; its end, when it is longer than the field
@len:   lda name,x
        beq @end
        inx
        bne @len
@end:   txa
        ldy #0
        sec
        sbc #34
        bcc :+
        tay
:       tya
        clc
        adc #<name
        pha
        lda #>name
        adc #0
        tay
        pla
        jsr Say
        lda r11L                ; where the next letter comes: GEOS's own upright cursor, which blinks
        sta stringX
        lda r11H
        sta stringX + 1
        lda #NAME_Y - CARET_UP
        sta stringY
        lda #CARET_H
        jsr InitTextPrompt
        jmp PromptOn

; CaretOff: no cursor, and the interrupt leaves it alone. Destroys A, X, r3L.
CaretOff:
        lda #0
        sta alphaFlag
        jsr PromptOff
        lda #0
        sta alphaFlag
        rts

; Tell: the message A/Y in the line below the list.
Tell:   sta saidAt
        sty saidAt + 1
        lda #M_SAID
        sta mode
        jmp DrawName

; Again: the name's question again, when something else was there.
Again:  lda mode
        cmp #M_REPLACE
        bcc @r
        lda #M_NAME
        sta mode
        jmp DrawName
@r:     rts

; --- the places and the folder

ReadPlaces:
        lda #0
        sta places
        LoadW r0, TRoot
        jsr OpenDir
        bne @r
@one:   jsr NextEntry
        bne @end
        ldx places
        cpx #PLACES_MAX
        bcs @one
        jsr Barred
        bcs @one
@is:    jsr PlaceAt
        ldy #0
@c:     lda nameBuf,y
        cpy #PLACE_LEN - 1
        bcc :+
        lda #0
:       jsr Upper
        sta (r0),y
        cmp #0
        beq @put
        iny
        bne @c
@put:   inc places
        bne @one
@end:   jsr CloseDir
@r:     rts

; Barred: C set: nameBuf, in "/", is no place for this: saving, drive E, which is only read;
; with PB_DRIVES the Ultimate's devices.
Barred: bit flags
        bmi @ok
        lda nameBuf + 1
        beq @drive
        bvs @no
@ok:    clc
        rts
@drive: lda nameBuf
        and #$5F
        cmp #'E'
        bne @ok
@no:    sec
        rts

Upper:  cmp #'a'
        bcc @r
        cmp #'z' + 1
        bcs @r
        and #$DF
@r:     rts

OpenDir:                        ; r0 = the folder; Z clear: an error, in X
        lda #FE_OPENDIR
        jsr Engine
        sta handle
        cpx #0
        rts
CloseDir:
        ldy handle
        lda #FE_CLOSE
        jmp Engine
NextEntry:                      ; info, nameBuf; Z clear: no more
        LoadW r1, info
        LoadW r2, nameBuf
        lda #0
        sta r3L
        sta r3H
        ldy handle
        lda #FE_READDIR
        jsr Engine
        cpx #0
        rts

; GoPath: into the folder `path`; one that cannot be opened: the one above it.
GoPath: jsr ReadDir
        beq @is
        lda path
        beq @is                 ; ("/" itself: nothing)
        jsr LastPart
        lda #0
        sta path,x
        jmp GoPath
@is:    lda #0
        sta top
        sta top + 1
        lda #$FF
        sta sel
        sta sel + 1
        lda #0
        sta moved
        jsr DrawPath
        jsr DrawList
        lda #M_NAME
        sta mode
        jmp DrawName

; ReadDir: the entries of `path` to the REU, sorted. Z clear: it cannot be opened (X).
ReadDir:
        lda #0
        sta count
        sta count + 1
        lda path
        bne @folder
        LoadW r0, TRoot
        jmp @open
@folder:
        LoadW r0, path          ; (FE_OPENDIR takes a name that is not there for a pattern)
        jsr StatR0
        bne @r
        jsr IsFolder
        bcs @r                  ; (Z is clear)
        LoadW r0, path
@open:  jsr OpenDir
        bne @r
        lda path
        beq @one                ; (nothing above "/")
        ldx #KIND_UP
        lda #'.'
        sta entry + E_NAME
        sta entry + E_NAME + 1
        lda #0
        sta entry + E_NAME + 2
        jsr Add
@one:   lda count + 1
        cmp #>ENTRIES_MAX
        bcs @end
        jsr NextEntry
        bne @end
        jsr Size
        ldy #0
@name:  lda nameBuf,y
        sta entry + E_NAME,y
        beq @named
        iny
        cpy #E_NAME_MAX
        bcc @name
        bcs @one                ; (too long to be shown or typed: left out)
@named: lda entry + E_NAME
        beq @one
        ldx #KIND_FOLDER
        lda info
        cmp #3                  ; (FE_STAT's kinds: 1 a drive, 2 a folder, 3-5 files, 6 a folder there)
        bcc @add
        cmp #6
        beq @add
        inx
@add:   lda path
        bne @put
        jsr Barred
        bcs @one
@put:   jsr Add
        jmp @one
@end:   jsr CloseDir
        lda #0
@r:     rts

; Size: entry's size in KB from info: bytes on the Ultimate, blocks on a drive.
Size:   lda info                ; (5: a file on the Ultimate)
        cmp #5
        beq @bytes
        lda info + 4            ; blocks / 4, upwards
        clc
        adc #3
        sta r0L
        lda info + 5
        adc #0
        lsr
        ror r0L
        lsr
        ror r0L
        sta entry + E_SIZE + 1
        lda r0L
        sta entry + E_SIZE
        rts
@bytes: lda info + 4            ; bytes / 1024, upwards
        clc
        adc #$FF
        lda info + 5
        adc #3
        sta r0L
        lda info + 6
        adc #0
        sta r0H
        lda info + 7
        adc #0
        lsr
        ror r0H
        ror r0L
        lsr
        ror r0H
        ror r0L
        cmp #0
        beq :+
        lda #$FF                ; (64 MB and more)
        sta r0L
        sta r0H
:       lda r0L
        sta entry + E_SIZE
        lda r0H
        sta entry + E_SIZE + 1
        rts

; Add: `entry` with the kind X, at its place (halving).
Add:    stx entry + E_KIND
        ldy #E_NAME_MAX         ; kept: Fetch overwrites it
@keep:  lda entry + E_NAME,y
        sta newName,y
        dey
        bpl @keep
        stx newKind
        lda count
        ldx count + 1
        jsr EntryAt
        jsr StashRAM
        lda #0
        sta lo
        sta lo + 1
        lda count
        sta up
        lda count + 1
        sta up + 1
@half:  lda lo                  ; lo = up: here
        cmp up
        bne @mid
        lda lo + 1
        cmp up + 1
        beq @here
@mid:   lda lo
        clc
        adc up
        sta mid
        lda lo + 1
        adc up + 1
        lsr
        sta mid + 1
        ror mid
        lda mid
        ldx mid + 1
        jsr Fetch
        jsr Before
        bcc @less
        lda mid                 ; after it
        clc
        adc #1
        sta lo
        lda mid + 1
        adc #0
        sta lo + 1
        jmp @half
@less:  lda mid
        sta up
        lda mid + 1
        sta up + 1
        jmp @half
@here:  lda count               ; those behind it one further
        ldx count + 1
        jsr OrderAt
        lda count
        sec
        sbc lo
        sta r2L
        lda count + 1
        sbc lo + 1
        sta r2H
@move:  lda r2L
        ora r2H
        beq @in
        lda r0L
        sec
        sbc #2
        sta r0L
        bcs :+
        dec r0H
:       ldy #0
        lda (r0),y
        ldy #2
        sta (r0),y
        dey
        lda (r0),y
        ldy #3
        sta (r0),y
        lda r2L
        bne :+
        dec r2H
:       dec r2L
        jmp @move
@in:    ldy #0
        lda count
        sta (r0),y
        iny
        lda count + 1
        sta (r0),y
        inc count
        bne :+
        inc count + 1
:       rts

; Before: C clear when the new one comes before `entry`: by kind, then by name.
Before: lda newKind
        cmp entry + E_KIND
        bne @r
        ldy #0
@ch:    lda entry + E_NAME,y
        jsr Upper
        sta hi
        lda newName,y
        jsr Upper
        cmp hi
        bne @r
        cmp #0
        beq @same
        iny
        bne @ch
@same:  sec
@r:     rts

; --- the user

; Press: what is clicked. A mouse's button that comes up counts for nothing.
Press:  lda mouseData
        bmi @r
        jsr Units
        lda mouseYPos
        cmp #PLACE_T
        bcc @r
        cmp #PLACE_B + 1
        bcs :+
        jmp Place
:       cmp #LIST_T
        bcc @r
        cmp #LIST_B
        bcs :+
        jmp InList
:       cmp #BUT_T
        bcc @r
        cmp #BUT_B + 1
        bcs @r
        lda mouseU
        cmp #IN_L
        bcc @r
        cmp #IN_L + BUT_W + 1
        bcs :+
        jmp Ok
:       cmp #IN_R - BUT_W
        bcs @cancel
        bit flags
        bmi @r
        cmp #NEW_L
        bcc @r
        cmp #NEW_L + NEW_W + 1
        bcs @r
        jmp NewFolder
@cancel:
        cmp #IN_R + 1
        bcs @r
        jmp Cancel
@r:     rts

Units:  lda mouseXPos + 1       ; mouseU = the pointer's x in units
        sta hi
        lda mouseXPos
        lsr hi
        ror
        bit wide
        bpl :+
        lsr hi
        ror
:       sta mouseU
        rts

Place:  ldx places
@one:   dex
        bmi @r
        lda mouseU
        cmp placeL,x
        bcc @one
        cmp placeR,x
        beq @is
        bcs @one
@is:    jsr PlaceAt             ; "/" and its name
        lda #'/'
        sta path
        ldy #0
@c:     lda (r0),y
        cmp #'A'
        bcc :+
        cmp #'Z' + 1
        bcs :+
        ora #$20
:       sta path + 1,y
        cmp #0
        beq @go
        iny
        bne @c
@go:    jmp GoPath
@r:     rts

InList: lda mouseU
        cmp #IN_L
        bcc @r
        cmp #IN_R + 1
        bcs @r
        cmp #BAR_L
        bcs InBar
        lda mouseYPos           ; the row
        sec
        sbc #LIST_T + 1
        ldx #$FF
@div:   inx
        sec
        sbc #ROW_H
        bcs @div
        cpx #ROWS
        bcs @r
        stx row
        jsr RowEntry
        bcs @r
        cmp sel                 ; once more on the same one: opened
        bne @new
        cpx sel + 1
        bne @new
        lda dblClickCount
        beq @clock
        lda #0
        sta dblClickCount
        jmp Take
@new:   pha
        txa
        pha
        jsr Unmark
        pla
        sta sel + 1
        pla
        sta sel
        lda #0
        sta moved
        jsr Mark
        jsr Chosen
@clock: lda #30                 ; (the interrupt counts it down)
        sta dblClickCount
@r:     rts

InBar:  lda mouseYPos
        cmp #TRACK_T
        bcc @up
        cmp #TRACK_B + 1
        bcs @down
        jsr Thumb
        lda mouseYPos
        cmp r2L
        bcs :+
        jmp PageUp
:       jmp PageDown
@up:    jsr ScrollUp
        jmp @held
@down:  jsr ScrollDown
@held:  ldx #60                 ; again while the button is held
@wait:  lda mouseData
        bmi @r
        jsr Delay
        dex
        bne @wait
        lda mouseYPos
        cmp #TRACK_T
        bcc @up
        cmp #TRACK_B + 1
        bcs @down
@r:     rts

Delay:  ldy #0
@w:     nop
        iny
        bne @w
        rts

; Unmark: the chosen row as the others, when it is on the screen. Keeps row.
Unmark: lda row
        sta mouseRow
        ldx #0
@one:   stx row
        jsr RowEntry
        bcs @next
        cmp sel
        bne @next
        cpx sel + 1
        bne @next
        jsr Mark
        jmp @r
@next:  ldx row
        inx
        cpx #ROWS
        bcc @one
@r:     lda mouseRow
        sta row
        rts

; Chosen: a file chosen while saving gives its name.
Chosen: bit flags
        bmi @ask
        lda mode
        cmp #M_FOLDER
        beq @r
        lda sel
        ldx sel + 1
        jsr Fetch
        lda entry + E_KIND
        cmp #KIND_FILE
        bne @ask
        ldy #0
@c:     lda entry + E_NAME,y
        sta name,y
        beq @ask
        iny
        cpy #NAME_MAX
        bcc @c
        lda #0                  ; (not cut: it would be another file)
        sta name
        Text TLong
        jmp Tell
@ask:   lda #M_NAME
        sta mode
        jmp DrawName
@r:     rts

; Take: the chosen entry: a folder is entered, a file is the answer (saving: OK).
Take:   lda sel + 1
        bmi @r                  ; ($FFFF: none)
        lda sel
        ldx sel + 1
        jsr Fetch
        lda entry + E_KIND
        beq UpOne
        cmp #KIND_FOLDER
        beq @in
        bit flags
        bmi @open
        jmp Ok
@open:  jsr Full
        bcs @long
        lda #PB_CHOSEN
        jmp Done
@in:    jsr Full
        bcs @long
        ldx #PB_SIZE - 1
@c:     lda full,x
        sta path,x
        dex
        bpl @c
        jmp GoPath
@long:  Text TLong
        jmp Tell
@r:     rts
UpOne:  lda path
        beq @r
        jsr LastPart
        lda #0
        sta path,x
        jmp GoPath
@r:     rts

; Full: full = path, "/", entry's name (FullName: the typed one). C set: too long.
Full:   ldx #ENTRY - E_NAME - 1
@c:     lda entry + E_NAME,x
        sta newName,x
        dex
        bpl @c
        bmi FullOf
FullName:
        ldx #NAME_MAX
@c:     lda name,x
        sta newName,x
        dex
        bpl @c
FullOf: ldx #0
@path:  lda path,x
        beq @slash
        sta full,x
        inx
        bne @path
@slash: lda #'/'
        sta full,x
        inx
        ldy #0
@name:  cpx #PB_SIZE - 1
        bcs @long
        lda newName,y
        sta full,x
        beq @end
        cmp #'/'                ; (one in a GEOS name: enginepath.s)
        bne :+
        lda #NAME_SLASH
        sta full,x
:
        inx
        iny
        bne @name
@end:   clc
        rts
@long:  lda #0
        sta full
        sec
        rts

; Ok: the name asked for is given.
Ok:     ldx mode
        cpx #M_REPLACE
        bne :+
        lda #PB_REPLACE
        jmp Done
:       cpx #M_FOLDER
        bne :+
        jmp Make
:       cpx #M_SAID
        bne :+
        jsr Again
:       bit flags
        bpl @save
        jmp Take
@save:  lda name
        bne @named
        lda sel + 1             ; no name: into the chosen folder
        bmi :+
        jmp Take
:       Text TNoName
        jmp Tell
@named: lda path
        bne @in
        Text TNoPlace
        jmp Tell
@in:    jsr FullName
        bcs @long
        jsr IsLong
        bcs @long
        jsr Stat
        beq @there
        lda #PB_CHOSEN
        jmp Done
@there: jsr IsFolder            ; a folder of that name: into it
        bcc @into
        lda #M_REPLACE
        sta mode
        jmp DrawName
@into:  ldx #PB_SIZE - 1
@c:     lda full,x
        sta path,x
        dex
        bpl @c
        jmp GoPath
@long:  Text TLong
        jmp Tell

; IsFolder: C clear when info is a drive's, a folder's (A <> 0, Z clear, when not).
IsFolder:
        lda info
        cmp #3
        bcc @r
        cmp #6
        beq @is
        ora #0
        sec
@r:     rts
@is:    clc
        rts
Stat:   LoadW r0, full          ; Z set: it is there (info)
StatR0: LoadW r1, info
        lda #0
        sta r2L
        sta r2H
        lda #FE_STAT
        jsr Engine
        cpx #0
        rts

; IsLong: C set when the name is too long for a drive: 16 letters; a CVT, which becomes a
; GEOS file there, 4 more.
IsLong: lda path + 2            ; ("/a", "/a/...": a drive)
        beq @drive
        cmp #'/'
        bne @no
@drive: ldx #$FF
@len:   inx
        lda name,x
        bne @len
        cpx #17
        bcc @no
        cpx #21
        bcs @yes
        ldy #3
@cvt:   dex
        lda name,x
        jsr Upper
        cmp TCvt,y
        bne @yes
        dey
        bpl @cvt
@no:    clc
        rts
@yes:   sec
        rts

; NewFolder: its name asked; Make: made, and into it.
NewFolder:
        lda mode
        cmp #M_FOLDER
        beq @r
        lda path
        bne :+
        Text TNoPlace
        jmp Tell
:       ldx #NAME_MAX           ; the file's name comes back afterwards
@c:     lda name,x
        sta oldName,x
        dex
        bpl @c
        lda #0
        sta name
        lda #M_FOLDER
        sta mode
        jmp DrawName
@r:     rts
Make:   lda name
        beq OldName
        jsr FullName
        bcs @no
        jsr IsLong
        bcs @no
        jsr Stat
        beq @no
        LoadW r0, full
        lda #0
        sta r2L
        lda #FE_MKDIR
        jsr Engine
        txa
        bne @no
        ldx #PB_SIZE - 1
@c:     lda full,x
        sta path,x
        dex
        bpl @c
        jsr Old
        jmp GoPath
@no:    jsr Old
        Text TNoFolder
        jmp Tell
OldName:
        jsr Old
        lda #M_NAME
        sta mode
        jmp DrawName
Old:    ldx #NAME_MAX
@c:     lda oldName,x
        sta name,x
        dex
        bpl @c
        rts

Cancel: lda mode
        cmp #M_FOLDER
        beq OldName
        cmp #M_REPLACE
        beq :+
        jmp Leave
:       jmp Again

; Key: a key: moves in the list, or a letter of the name.
Key:    ldx #KeysEnd - Keys
@one:   dex
        dex
        dex
        bmi @letter
        lda Keys,x
        cmp keyData
        bne @one
        lda Keys + 1,x
        sta r0L
        lda Keys + 2,x
        sta r0H
        jmp (r0)
@letter:
        lda keyData
        bit flags
        bmi @r
        cmp #' '
        bcc @r
        cmp #127
        bcs @r
        cmp #'/'                ; (it parts folders)
        beq @r
        pha
        jsr Again
        ldx #$FF
@end:   inx
        lda name,x
        bne @end
        pla
        cpx #NAME_MAX
        bcs @r
        sta name,x
        lda #0
        sta name + 1,x
        sta moved
        jmp Field
@r:     rts

RubOut: bit flags
        bmi @r
        jsr Again
        ldx #$FF
@end:   inx
        lda name,x
        bne @end
        dex
        bmi @r
        sta name,x
        jmp Field
@r:     rts

; Return: with a folder chosen by the keys, into it; else OK.
Return: lda mode
        cmp #M_FOLDER
        beq @ok
        cmp #M_REPLACE
        beq @ok
        lda moved
        beq @ok
        jmp Take
@ok:    jmp Ok

SelDown:
        lda sel
        clc
        adc #1
        tay
        lda sel + 1
        adc #0
        tax
        tya
SelTo:  cpx count + 1           ; (A/X: this one, when it is there)
        bcc @is
        bne @no
        cmp count
        bcc @is
@no:    rts
@is:    pha
        txa
        pha
        jsr Unmark
        pla
        sta sel + 1
        pla
        sta sel
        lda #1
        sta moved
        lda sel                 ; on the screen?
        sec
        sbc top
        tay
        lda sel + 1
        sbc top + 1
        bcc @above
        bne @below
        cpy #ROWS
        bcs @below
        sty row
        jsr Mark
        jmp Chosen
@above: lda sel
        sta top
        lda sel + 1
        sta top + 1
        jmp @draw
@below: lda sel
        sec
        sbc #ROWS - 1
        sta top
        lda sel + 1
        sbc #0
        sta top + 1
@draw:  jsr DrawList
        jmp Chosen
@r:     rts
SelUp:  lda sel + 1
        bmi @r
        ora sel
        beq @r
        lda sel
        sec
        sbc #1
        tay
        lda sel + 1
        sbc #0
        tax
        tya
        jmp SelTo
@r:     rts
Home:   lda #0
        tax
        jmp SelTo

ScrollUp:
        lda #1
        bne UpBy
PageUp: lda #ROWS - 1
UpBy:   sta hi
        lda top
        sec
        sbc hi
        tay
        lda top + 1
        sbc #0
        bcs :+
        lda #0
        tay
:       tax
        tya
        jmp TopTo
ScrollDown:
        lda #1
        bne DownBy
PageDown:
        lda #ROWS - 1
DownBy: clc
        adc top
        tay
        lda top + 1
        adc #0
        tax
        tya
TopTo:  sta r0L                 ; the last page is full
        stx r0H
        lda count
        sec
        sbc #ROWS
        sta r1L
        lda count + 1
        sbc #0
        sta r1H
        bcs :+
        lda #0
        sta r1L
        sta r1H
:       lda r1L
        cmp r0L
        lda r1H
        sbc r0H
        bcs :+
        lda r1L
        sta r0L
        lda r1H
        sta r0H
:       lda r0L
        cmp top
        bne @to
        lda r0H
        cmp top + 1
        beq @r
@to:    lda r0L
        sta top
        lda r0H
        sta top + 1
        jmp DrawList
@r:     rts
WheelUp:
        jsr ScrollUp
        jmp ScrollUp
WheelDown:
        jsr ScrollDown
        jmp ScrollDown

Keys:   .byte CR
        .word Return
        .byte KEY_DOWN
        .word SelDown
        .byte KEY_UP
        .word SelUp
        .byte KEY_WHEEL_DOWN
        .word WheelDown
        .byte KEY_WHEEL_UP
        .word WheelUp
        .byte KEY_RIGHT
        .word PageDown
        .byte KEY_LEFT
        .word PageUp
        .byte KEY_HOME
        .word Home
        .byte KEY_DELETE
        .word RubOut
        .byte KEY_LARROW
        .word UpOne
        .byte KEY_STOP
        .word Cancel
KeysEnd:

TRoot:          .byte "/", 0
TPlaces:        .byte "All drives", 0
TOk:            .byte "OK", 0
TCancel:        .byte "Cancel", 0
TNew:           .byte "New folder", 0
TName:          .byte "Name:", 0
TFolder:        .byte "Folder:", 0
TReplace:       .byte "That file is there already. Replace it?", 0
TNoName:        .byte "Type a name first.", 0
TNoPlace:       .byte "Choose a drive first.", 0
TLong:          .byte "This name is too long there.", 0
TNoFolder:      .byte "The folder could not be made.", 0
TKB:            .byte " KB", 0
TCvt:           .byte ".CVT"

; The variables, in the file: what it covers is what LdDeskAcc keeps.
flags:          .byte 0
coloured:       .byte 0         ; the box has its own colours: the program's come back
wide:           .byte 0         ; bit 7: 80 columns
title:          .word 0
back:           .word 0
engine:         .word 0
hi:             .byte 0
pat:            .byte 0
at:             .byte 0
keep:           .word 0
edge:           .byte 0
n:              .byte 0
row:            .byte 0
mouseRow:       .byte 0
mouseU:         .byte 0
moved:          .byte 0         ; the entry was chosen by the keys
mode:           .byte 0
saidAt:         .word 0
handle:         .byte 0
places:         .byte 0
placeL:         .res PLACES_MAX
capL:           .res 1          ; the button drawn last (Caption)
capR:           .res 1
capY:           .res 1
placeR:         .res PLACES_MAX
placeName:      .res PLACES_MAX * PLACE_LEN
count:          .word 0         ; entries
top:            .word 0         ; the first one shown
sel:            .word 0         ; the chosen one's place; $FFFF: none
lo:             .word 0
up:             .word 0
mid:            .word 0
newKind:        .byte 0
newName:        .res ENTRY
info:           .res 16
nameBuf:        .res 64
entry:          .res ENTRY
name:           .res NAME_MAX + 2
oldName:        .res NAME_MAX + 2
path:           .res PB_SIZE
full:           .res PB_SIZE
order:          .res 2 * (ENTRIES_MAX + 1)
