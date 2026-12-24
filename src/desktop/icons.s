; GeoUltra Desktop: the 8 x 8 icons (docs/design/DESKTOP.md, "Look and
; themes"), own drawings from the approved mock-up
; (2026-11-06): an entry's kind in the list, the sidebar's drives,
; Ultimate roots, favourites and recent documents, the open drive's
; arrow and the scroll strip's arrows. Each is a GEOS compacted bitmap
; (one unique packet of 8 bytes) for BitmapUp, so it sits on a card.

        .include "geos.inc"
        .include "desktop.inc"

        .import entryInfo, IsImage
        .export IconUp, IconFor, Busy, Idle, IdleKeep, BusyPause, BusyResume, Icons, Arrow

FONT            = 8             ; GEOS file type
ICON_BYTES      = 9             ; the packet's count byte and 8 rows

        .segment "CODE"

; IconUp: icon A drawn at card X, pixel row Y (both screens, as
; dispBufferOn says). Destroys A, X, Y, r0-r2 and BitmapUp's.
.if COLS80                      ; (drawn for 80 columns: 16 x 7 pixels)
IconUp: sty r1H
        sta r0L                 ; Icons80 + A * 15
        asl a
        asl a
        asl a
        asl a
        sec
        sbc r0L
        clc
        adc #<Icons80
        sta r0L
        lda #0
        adc #>Icons80
        sta r0H
        txa
        ora #$80                ; DOUBLE_B: its place, not its width
        sta r1L
        lda #2
        sta r2L
        lda #7
        sta r2H
        jmp $C142               ; BitmapUp

        .include "icons80.inc"  ; (tools/dev/mkicons80.py)
        .export Icons80
Icons80:
        LIST80
        .assert ICONS80_N = IC_EJECT80 + 1, error, "mkicons80.py: an icon per IC_"
.else
IconUp: stx r1L
        sty r1H
        sta r0L                 ; Icons + A * ICON_BYTES
        asl a
        asl a
        asl a
        clc
        adc r0L
        clc
        adc #<Icons
        sta r0L
        lda #0
        adc #>Icons
        sta r0H
        lda #1
        sta r2L
        lda #8
        sta r2H
        jmp BitmapUp
.endif

; IconFor: A = the icon for the entry in entryInfo/entryName.
IconFor:
        lda entryInfo + FI_KIND
        cmp #K_FOLDER
        beq @folder
        cmp #K_UDIR
        beq @folder
        cmp #K_DRIVE
        beq @drive
        cmp #K_UFILE
        beq @ufile
        cmp #K_GEOS
        bne @file
        lda entryInfo + FI_GTYPE
        cmp #APPLICATION
        beq @app
        cmp #AUTO_EXEC
        beq @app
        cmp #DESK_ACC
        beq @da
        cmp #FONT
        beq @font
        lda #IC_DOC
        rts
@folder:
        lda #IC_FOLDER
        rts
@drive: lda #IC_DRIVE
        rts
@ufile: jsr IsImage             ; (mount.s: a disk image by its name)
        bcs @file
        lda #IC_IMAGE
        rts
@app:   lda #IC_APP
        rts
@da:    lda #IC_DA
        rts
@font:  lda #IC_FONT
        rts
@file:  lda #IC_FILE
        rts

; Busy: the mouse pointer an hourglass while the desktop works (reading
; a folder, copying, mounting); Idle: the pointer back. Nested: only the
; outermost pair changes it. Shown the GEOS way, through msePicPtr (the
; kernal's MainLoop draws sprite 0 from it, irq.s PtrPic, issue #15), and
; drawn at once for work that does not pass MainLoop. IdleKeep (list.s
; ListRead, a list still to be sorted): as Idle, but the hourglass stays
; until SortNow has drawn the list (issue #20). Keep A, X, Y.
Busy:   php
        pha
        lda busyDepth
        inc busyDepth
        cmp #0
        bne BusyOut
        jsr Glass
        jmp BusyOut
Idle:   php
        pha
        lda busyDepth
        beq BusyOut             ; (not busy: nothing)
        dec busyDepth
        bne BusyOut
        jsr Arrow
        jmp BusyOut
IdleKeep:
        php
        pha
        lda busyDepth
        beq BusyOut
        dec busyDepth
        jmp BusyOut

; BusyPause, BusyResume (theme.s, Dialog): while busy, the arrow back
; for a dialog, the hourglass again after it. Keep A, X, Y.
BusyPause:
        php
        pha
        lda busyDepth
        beq BusyOut
        jsr Arrow
        jmp BusyOut
BusyResume:
        php
        pha
        lda busyDepth
        beq BusyOut
        jsr Glass
BusyOut:
        pla
        plp
        rts

.if COLS80
; Glass, Arrow: the soft pointer an hourglass, or its own picture again: the
; kernal's extension + 40 (folders.s), which draws it at once. Keep X, Y.
        .import feVec
Glass:  lda #1
        bne Show                ; (always)
Arrow:  lda #$FF
Show:   sta @what+1
        txa
        pha
        tya
        pha
        lda feVec
        clc
        adc #POINTER80 - FE_ENTRY
        sta @call+1
        lda feVec+1
        adc #0
        sta @call+2
@what:  lda #0
@call:  jsr $FFFF
        pla
        tay
        pla
        tax
        rts
FE_ENTRY        = 30            ; (feVec: guExtTable + 30)
POINTER80       = 40
.else
; Glass, Arrow: msePicPtr to the hourglass or to mousePicData (the
; pointer the kernal keeps: the design, or the Preference Manager's),
; and that picture in sprite 0 now. Keep X, Y.
Glass:  lda #<Hourglass
        sta msePicPtr
        lda #>Hourglass
        bne Show
Arrow:  lda #<mousePicData
        sta msePicPtr
        lda #>mousePicData
Show:   sta msePicPtr+1
        tya
        pha
        ldy #SPRITE_LEN - 1
@copy:  lda (msePicPtr),y
        sta SPRITE_PICS,y
        dey
        bpl @copy
        pla
        tay
        rts

; The busy pointer (inc/hourglass.inc, the kernal's too).
Hourglass:
        .include "hourglass.inc"
SPRITE_LEN      = 63
        .res SPRITE_LEN - (* - Hourglass), 0    ; (a whole picture: msePicPtr)
.endif

; The icons, rows top to bottom, bit 7 left (the mock-up's drawings).
Icons:  .byte $88, $00, $70, $8F, $81, $81, $81, $FF, $00     ; folder
        .byte $88, $7E, $81, $FF, $81, $A5, $81, $7E, $00     ; application
        .byte $88, $7C, $46, $5F, $41, $5D, $41, $7F, $00     ; document
        .byte $88, $3C, $42, $A5, $81, $BD, $42, $3C, $00     ; desk accessory
        .byte $88, $7E, $5A, $18, $18, $18, $18, $3C, $00     ; font
        .byte $88, $7E, $81, $99, $BD, $99, $81, $7E, $00     ; disk image
        .byte $88, $7C, $44, $46, $42, $42, $42, $7E, $00     ; other file
        .byte $88, $00, $FF, $81, $99, $81, $FF, $00, $00     ; drive
        .byte $88, $00, $FF, $AB, $AB, $AB, $FF, $24, $00     ; native drive
        .byte $88, $18, $3C, $3C, $7E, $7E, $7E, $7E, $00     ; usb
        .byte $88, $3E, $42, $82, $82, $82, $82, $FE, $00     ; sd
        .byte $88, $00, $20, $30, $38, $30, $20, $00, $00     ; the open drive
        .byte $88, $00, $10, $38, $7C, $10, $10, $00, $00     ; scroll up
        .byte $88, $00, $10, $10, $7C, $38, $10, $00, $00     ; scroll down
        .assert * - Icons < 256, error, "IconUp: A * ICON_BYTES in a byte"

        .segment "DATA"

busyDepth:      .byte 0

        .segment "BSS"

