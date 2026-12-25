; screens128.inc - text on the C128's two screens at once, before a system is
; there: for the test screen (probe128.s) and the loader (load128.s). In the
; 40-column layout, on 80 columns in the middle. Included in the segment
; PROGRAM (boot128.cfg), which runs in RAM block 0; the includer defines
; RES_PAL and RES_VDC (two bytes: the video standard and the VDC's version).

VIC_SCREEN      = $0400
VIC_COLS        = 40
SCREEN_CELLS    = 1000
VDC_CELLS       = 2000
VDC_MARGIN      = 20            ; the 40 columns in the middle of the 80
VDC_CHARS_HI    = $20           ; character pictures at $2000 in VDC RAM
VDC_CHAR_LINES  = 16            ; bytes a character takes there (8 used)
CHARS           = 128           ; characters copied (without the reversed)
COLOUR_RAM      = $D800
COLOUR_TEXT     = 1             ; white
SPACE           = $20
PAL_RASTER      = $20           ; NTSC's last raster line is $106, PAL's $137

; Zero page (nothing else runs)
text            = $04           ; the string to print
vicPtr          = $06
vdcCell         = $08
row             = $0A
col             = $0B
tmp             = $0C
index           = $0E
ptr             = $10

; Print a string constant at a row and column of the 40-column layout.
.macro  Say atRow, atCol, string
        ldy #atRow
        ldx #atCol
        jsr PrintAt
        .segment "STRINGS"
:       .byte string, 0         ; (unnamed: a name would end the scope of
        .segment "PROGRAM"      ; the routine's @labels)
        .word :-
.endmacro

        .segment "PROGRAM"

; ScreensInit: both screens on and empty. The program's configuration: RAM and
; I/O (MMU_RAM_IO). Destroys A, X, Y.
ScreensInit:
        jsr FindVideo
        jsr ClearVic
        jmp VdcInit

; FindVideo: RES_PAL from the last raster line. Destroys A, X.
FindVideo:
@upper: bit vicCtrl1            ; to the lines from 256
        bpl @upper
        ldx #0                  ; the highest low byte seen there
@line:  lda vicRaster
        bit vicCtrl1
        bpl @end                ; (read past the last line: not used)
        sta tmp
        cpx tmp
        bcs @line
        tax
        bcc @line
@end:   lda #0
        cpx #PAL_RASTER
        rol
        sta RES_PAL
        rts

; PrintAt: a zero-ended ASCII string on both screens. Input: Y row, X
; column, the string's address in the word after the jsr. Characters
; past the character set print as their low 7 bits; no line wrap.
; Destroys A, X, Y.
PrintAt:
        stx col
        sty row
        pla                     ; the word after the call
        sta ptr
        pla
        sta ptr+1
        ldy #1
        lda (ptr),y
        sta text
        iny
        lda (ptr),y
        sta text+1
        clc                     ; return after it
        lda ptr
        adc #2
        tax
        lda ptr+1
        adc #0
        pha
        txa
        pha

        lda #0                  ; vicPtr = row * 40, vdcCell = row * 80
        sta vicPtr+1
        lda row
        asl
        asl
        asl
        sta vicPtr              ; row * 8 (below 256)
        sta tmp
        asl
        rol vicPtr+1
        asl
        rol vicPtr+1
        clc
        adc tmp
        sta vicPtr
        bcc @twice
        inc vicPtr+1
@twice: lda vicPtr
        asl
        sta vdcCell
        lda vicPtr+1
        rol
        sta vdcCell+1
        lda col                 ; then the column
        clc
        adc vicPtr
        sta vicPtr
        lda vicPtr+1
        adc #>VIC_SCREEN
        sta vicPtr+1
        .assert <VIC_SCREEN = 0, error, "probe128.s: the screen at a page"
        lda col
        clc
        adc #VDC_MARGIN
        adc vdcCell
        sta vdcCell
        bcc @addr
        inc vdcCell+1
@addr:  jsr VdcAddress

.ifdef PICTURE                          ; (load128.s: the 80 columns show it)
        bit picShown
        bmi @vic
.endif
        ldy #0
@char:  lda (text),y
        beq @end
        and #$7F
        cmp #$60                ; ASCII to screen code (upper/lower set)
        bcc @put
        sbc #$60
@put:   sta (vicPtr),y
        jsr VdcPut
        iny
        bne @char
@end:   rts
.ifdef PICTURE
@vic:   ldy #0                  ; the 40 columns alone
@one:   lda (text),y
        beq @end
        and #$7F
        cmp #$60
        bcc :+
        sbc #$60
:       sta (vicPtr),y
        iny
        bne @one
.endif

; ClearVic: spaces in white on the 40-column screen. Destroys A, X.
ClearVic:
        ldx #0
@cell:  lda #SPACE
        .repeat 4, i
        sta VIC_SCREEN + i * $100,x
        .endrepeat
        lda #COLOUR_TEXT
        .repeat 4, i
        sta COLOUR_RAM + i * $100,x
        .endrepeat
        inx
        bne @cell
        rts

; VdcInit: the VDC from its power-on state to 80 x 25 text without
; attributes, white on black, the characters from the character ROM; its
; version to RES_VDC. Input: RES_PAL. Destroys A, X, Y.
VdcInit:
        lda vdcAddr
        and #VDC_VERSION
        sta RES_VDC
        ldy #0
@reg:   ldx vdcInit,y
        bmi @regs
        lda vdcInit+1,y
        jsr VdcWrite
        iny
        iny
        bne @reg
@regs:  lda RES_PAL
        beq @scroll
        ldx #VDCR_ROWS_TOTAL    ; 50 Hz: more lines
        lda #VDC_PAL_ROWS
        jsr VdcWrite
        ldx #VDCR_VSYNC
        lda #VDC_PAL_VSYNC
        jsr VdcWrite
@scroll:
        ldy RES_VDC
        beq @chars              ; (version 0 keeps 0)
        ldx #VDCR_HSCROLL
        lda #VDC_HSCROLL_NEW
        jsr VdcWrite

@chars: lda #0                  ; the characters: 8 lines from the ROM,
        sta vdcCell             ; 8 empty
        lda #VDC_CHARS_HI
        sta vdcCell+1
        jsr VdcAddress
        lda #<CHARROM_LOWER
        sta ptr
        lda #>CHARROM_LOWER
        sta ptr+1
        lda #CHARS
        sta index
@char:  lda #MMU_CHARROM        ; (no I/O meanwhile)
        sta mmuConfig
        ldy #7
@fetch: lda (ptr),y
        sta charBuf,y
        dey
        bpl @fetch
        lda #MMU_RAM_IO
        sta mmuConfig
        ldy #0
@line:  lda charBuf,y           ; (8 to 15 are zero)
        jsr VdcPut
        iny
        cpy #VDC_CHAR_LINES
        bne @line
        clc
        lda ptr
        adc #8
        sta ptr
        bcc @next
        inc ptr+1
@next:  dec index
        bne @char

        lda #0                  ; the screen: 2000 spaces
        sta vdcCell
        sta vdcCell+1
        jsr VdcAddress
        ldy #>VDC_CELLS + 1     ; (whole pages: up to $07FF)
        ldx #0
@cell:  lda #SPACE
        jsr VdcPut
        inx
        bne @cell
        dey
        bne @cell
        rts

; VdcAddress: the VDC's next address = vdcCell, its data register selected.
; Destroys A, X.
VdcAddress:
        ldx #VDCR_ADDR_HI
        lda vdcCell+1
        jsr VdcWrite
        ldx #VDCR_ADDR_LO
        lda vdcCell
        jsr VdcWrite
        ldx #VDCR_DATA
        stx vdcAddr
        rts

; VdcWrite: A to VDC register X. Destroys no register.
VdcWrite:
        stx vdcAddr
; VdcPut: A to the selected VDC register (VDCR_DATA: the next cell).
VdcPut: bit vdcAddr
        bpl VdcPut
        sta vdcData
        rts

; VDC register, value; $80 ends. 80 x 25 characters of 8 x 8 at 60 Hz:
; the KERNAL's own timing (Mapping the Commodore 128, "VDC registers"),
; attributes, cursor and blinking off.
VDC_PAL_ROWS    = $26
VDC_PAL_VSYNC   = $20
VDC_HSCROLL_NEW = $07           ; versions from 1 start at 7, not 0
vdcInit:
        .byte 0, $7E            ; characters a line in all, - 1
        .byte 1, 80             ; shown
        .byte 2, $66            ; horizontal sync position
        .byte 3, $49            ; sync widths
        .byte VDCR_ROWS_TOTAL, $20
        .byte 5, 0
        .byte 6, 25             ; rows shown
        .byte VDCR_VSYNC, $1D
        .byte 8, 0              ; no interlace
        .byte 9, 7              ; lines a row, - 1
        .byte 10, $20           ; no cursor
        .byte 11, 7
        .byte 12, 0             ; screen at $0000
        .byte 13, 0
        .byte 22, $78           ; character width
        .byte 23, 8             ; character height
        .byte 24, 0             ; no scroll, not reversed
        .byte VDCR_HSCROLL, 0   ; text, no attributes
        .byte 26, $F0           ; white on black
        .byte 27, 0
        .byte 28, VDC_CHARS_HI
        .byte 29, 7
        .byte 34, $7D           ; blanking
        .byte 35, $64
        .byte 36, 5             ; refresh
        .byte $80

charBuf:        .res VDC_CHAR_LINES, 0
