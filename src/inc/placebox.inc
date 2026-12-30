; The standard box for a place and a name (docs/design/PLACEBOX.md), for a program of ours:
; r0 = the block (PB_*), which with its texts and its buffer lies outside $6000-$7FFF.
; (The program's call itself may lie there: that memory comes back.)
; Back: X = 0 and PB_RESULT, or an error (the box is not on this GeoUltra). r0-r15 are
; destroyed. The program draws its screen again itself (lines PB_TOP to PB_BOTTOM); its
; colours in 40 columns are as before, in 80 the box takes them as they are.
PB_FLAGS        = 0             ; PB_OPEN: a file that is there is chosen; else a name to save under
PB_TITLE        = 1             ; the title, zero-ended
PB_PATH         = 3             ; a buffer of PB_SIZE bytes: the folder and the name to begin with,
                                ; then what was chosen ("/usb0/Downloads/x.prg", "/a/Letter")
PB_RESULT       = 5             ; PB_NONE, PB_CHOSEN, PB_REPLACE (the file is there: yes, replace it)
PB_MAGIC        = 6             ; "PB"
PB_LEN          = 8

PB_OPEN         = $80
PB_DRIVES       = $40           ; saving: on a drive only (a GEOS file, made with the kernal's calls)
PB_NONE         = 0
PB_CHOSEN       = 1
PB_REPLACE      = 2
PB_SIZE         = 128
PB_TOP          = 24
PB_BOTTOM       = 191

.macro PlaceBoxCode
PlaceBox:
        lda $FB                 ; a0: the box finds the block with it
        pha
        lda $FC
        pha
        lda r0L
        sta $FB
        lda r0H
        sta $FC
        ldy #PB_RESULT
        lda #PB_NONE
        sta r0L
        sta r10L
        sta ($FB),y
        lda #<@name
        sta r6L
        lda #>@name
        sta r6H
        jsr $C208               ; GetFile: finds it on drive E, too
        pla
        sta $FC
        pla
        sta $FB
        rts
@name:  .byte "GU Place Box", 0
.endmacro
