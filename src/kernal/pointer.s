; The mouse pointer's designs (docs/design/SETTINGS.md, the Pointer page;
; module 86). Four own drawings (tools/dev/mkpointers.py): a classic arrow,
; a large arrow, a hand, a crosshair, each with its hot spot (the pixel
; the mouse position points at). A design is copied into the kernal's
; pointer picture (pointerPic, what the cold start and a new pointer
; use) and into sprite 0's picture, and PosPointer (irq.s) places the
; sprite so the hot spot is at the mouse: its x and y offsets are the
; operands PtrDX, PtrDY (24 and 50, less the hot spot). An application
; that draws its own pointer (DrawSprite on sprite 0) gets the offsets
; back to 24 and 50 (sprites.s), as GEOS 2.0 places it. Used at boot
; ([system] pointer=, mount.s) and by FE_POINTER. A pointer of the user's
; own (#43) comes from a pointer file's text (ptrfile.s), at boot read by
; module 93 (autoexec.s). Own design and code.

        .include "geos.inc"
        .include "engine.inc"

        .import pointerPic, PtrDX, PtrDY, ptrOffX, ptrOffY, ptrColour, OvlCall
        .include "hw.inc"

POS_DX          = 24            ; PosPointer's offsets for a hot spot 0, 0
POS_DY          = 50
OWN             = $FE           ; FE_POINTER's r2L: a pointer file's text

        .segment "OVL86"
        .scope Mod86

        jmp OvBoot              ; entry 0: A = the design, X = the colour
        jmp OvFePointer         ; entry 3: FE_POINTER

; OvFePointer (FE_POINTER): r2L = the design (0-3), r2H = the colour
; (0-15); $FF: as it is. r2L = $FE: a pointer file's text at r0, in a
; buffer of 1024 + 66 bytes (ptrfile.s: what is found is left behind the
; text). Applied at once. FE_BAD_PATH for a design or
; a colour that does not exist.
OvFePointer:
        ldx #FE_BAD_PATH
        lda argR2
        cmp #OWN
        bcs :+
        cmp #POINTERS_N
        bcs @end
:       lda argR2 + 1
        cmp #$FF
        beq :+
        cmp #16
        bcs @end
:       jsr Colour
        lda argR2
        cmp #OWN
        beq @own
        jsr OvApply
        ldx #0
@end:   rts
@own:   lda argR0               ; (r0 itself is the dispatcher's by now)
        sta r0L
        lda argR0 + 1
        sta r0H
        jsr Parse
        txa
        bne @end
        lda argR0               ; r0 = its picture, the hot spot after it
        sta r0L
        lda argR0 + 1
        clc
        adc #>1024
        sta r0H
        ldy #64
        lda (r0),y
        tax
        dey
        lda (r0),y
        jsr Use
.if ::MACHINE = 128
        jsr File80
.endif
        ldx #0
        rts

Parse:  jsr OvlCall             ; (module 176: ptrfile.s)
        .byte 176, 0
.if ::MACHINE = 128
File80: jsr OvlCall             ; (module 180: pointer80.s)
        .byte 180, 3
Design80:
        jsr OvlCall
        .byte 180, 0
.endif

; Colour: A ($FF: nothing) the pointer's colour, at once (sprite 0) and
; at every program's start (info.s's ptrColour, which load.s's module 0
; gives sprite 0; the [system]
; pointercolour= of SETTINGS.INI, the user's choice of 2026-11-12, after
; GeoDesk64's system colours). Destroys A.
Colour: cmp #16
        bcs @end
        sta ptrColour
        php
        sei
        pha
        lda CPU_PORT
        tax
        lda #RAM_IO
        sta CPU_PORT
        pla
        sta vicSpr0Color
        stx CPU_PORT
        plp
@end:   rts

; OvBoot (mount.s PointerInit): design A and colour X ($FF: as it is).
OvBoot: pha
        txa
        jsr Colour
        pla                     ; (on into OvApply)

; OvApply: design A (0-3; others: nothing) into pointerPic and sprite
; 0's picture, its hot spot into PosPointer's offsets; on the C128 also
; the 80 columns' (pointer80.s). Destroys A, X, Y.
OvApply:
        cmp #POINTERS_N
        bcc :+
        rts
:
        pha
.if ::MACHINE = 128
        jsr Design80
        pla
        pha
.endif
        tax
        lda #<Pointers          ; its picture: Pointers + X * 63
        sta r0L                 ; (r0: the caller's are kept by the file
        lda #>Pointers          ; engine's dispatcher; at boot free)
        sta r0H
@add:   dex
        bmi @copy
        lda r0L
        clc
        adc #63
        sta r0L
        bcc @add
        inc r0H
        bne @add
@copy:  pla                     ; its hot spot
        asl a
        tay
        ldx PointerHot + 1,y
        lda PointerHot,y
; Use: the picture at r0 with its hot spot at A, X (x, y).
Use:    sta PtrDX               ; the offsets less the hot spot
        stx PtrDY
        lda #POS_DX
        sec
        sbc PtrDX
        sta PtrDX
        sta ptrOffX + 1         ; (irq.s PtrPic: for the design's picture)
        lda #POS_DY
        sec
        sbc PtrDY
        sta PtrDY
        sta ptrOffY + 1
        ldy #62
@b:     lda (r0),y
        sta pointerPic,y
        sta SPRITE_PICS,y
        sta mousePicData,y      ; (MainLoop's source, irq.s PtrPic)
        dey
        bpl @b
        rts

        .include "pointers.inc"

        .endscope
