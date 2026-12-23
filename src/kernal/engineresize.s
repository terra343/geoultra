; File engine: FE_RESIZE, a mounted native (DNP) drive given another
; number of tracks while GEOS runs (the user's scope of 2026-12-13: from
; the desktop and gush, and "shrink to what is used"). It is FE_MOUNT of
; the drive's own image with ",tracks=N" (module 91 does the resizing),
; checked first, so that a size that cannot be had never leaves the
; drive empty: FE_MOUNT writes the drive back and unmounts it before it
; loads the image again.
; Module 168. Own code.

        .include "geos.inc"
        .include "hw.inc"
        .include "kcalls.inc"
        .include "engine.inc"
        .include "drvflags.inc"

        .import OvlCall, SysRAMOp, drvTracks, drvFlags, driveLimit

SYS_BANK        = 1             ; the mount table and paths (engine.inc)
MIN_TRACKS      = 2             ; (enginesize.s: track 1 and one more)
BAM_PAGE        = $02           ; a native BAM: $0200 + track * 32 in the
                                ; drive's first bank (enginesize.s)
OPT_MAX         = 12            ; ",tracks=255" and its zero

        .segment "OVL168"
        .scope Mod168

        jmp OvResize            ; entry 0

        .include "femount.inc"         ; (ParseDrive)

Mount:  jsr OvlCall             ; (module 65: FE_MOUNT from argR0, argR1)
        .byte 65, 0
Room:   jsr OvlCall             ; (module 169: mBanks free banks in all?
        .byte 169, 6            ; counted only, see @grow)
Info:   jsr OvlCall             ; (module 69: FE_MOUNTINFO, long names)
        .byte 69, 3

; FE_RESIZE: r0 = a drive ("/a"-"/d") holding a native image, r2L = its
; new number of tracks (MIN_TRACKS-255; 0: as few as its files need,
; the last track with a used block). Its changes are written back, the
; image loaded again at that size (FE_MOUNT with ",tracks=N"), its long
; names setting kept. Out: r3L = the drive's tracks now. X = 0, or
; DEV_NOT_FOUND (no image), FE_NOT_SUPPORTED (not native, too small, or
; used blocks after the last track), INSUFF_SPACE (no room in the REU),
; or FE_MOUNT's error. The drive is unchanged when X is not 0, unless
; the mount itself failed after the write-back: then it is mounted
; again at its old size.
; Values that must outlive the nested calls (the module is fetched anew
; after each) are on the stack or in the engine's work area (mSlot,
; mWant, mFile: free here, module 91 sets them for each mount).
OvResize:
        jsr ParseDrive
        bcs @end
        stx mSlot
        lda driveType,x
        and #$0F
        bne :+
        ldx #DEV_NOT_FOUND
@end:   rts
:       cmp #DRV_NATIVE
        beq :+
        jmp @no
:       lda drvTracks,x
        sta mFile               ; (its tracks now)
        lda ramBase,x
        sta mBank
        lda argR2               ; the size wanted
        bne :+
        jsr Fit                 ; 0: what its files need
:       sta mWant
        cmp #MIN_TRACKS
        bcc @no
        cmp mFile
        bne :+
        ldx #0                  ; (the same size: nothing to do)
        beq @out
:       bcs @grow
        jsr Free                ; smaller: its blocks after mWant free?
        bcs @no
        bcc @go
@grow:  sta mBanks              ; larger: mWant banks free in the REU?
        jsr Room                ; (the drive's own left out. No drive may
        bcs @end                ; be moved yet: this one's banks count as
                                ; free, its changes are written back in
                                ; Mount; X = INSUFF_SPACE)
@go:    ldx mSlot               ; (after the nested calls: X anew)
        lda drvFlags,x
        and #F_NOLONG
        pha                     ; its long names setting
        lda mFile
        pha                     ; its old size, for a failed mount
        lda mWant
        jsr PathOpt             ; fileHeader = its path ",tracks=N"
        jsr Mount
        txa
        beq @long
        pla                     ; failed after the write-back: the old
        sta mWant               ; size again (its banks are free now)
        txa
        pha                     ; (the error)
        jsr Slot                ; (mSlot anew: the nested calls use it)
        lda mWant
        jsr PathOpt
        jsr Mount
        pla
        tax
        pla                     ; (its long names setting: dropped)
        rts
@long:  pla
        pla                     ; long names were off: off again
        beq @out
        lda #0
        sta argR1
        sta argR1+1
        lda #1
        sta argR3
        jsr Info
@out:   txa
        pha
        jsr Slot
        lda drvTracks,x
        sta argR3               ; r3L: its tracks now
        pla
        tax
        rts
@no:    ldx #FE_NOT_SUPPORTED
        rts

; Slot: mSlot and X = the drive again (argR0 is checked already); after
; FE_MOUNT and FE_MOUNTINFO, whose MOUNTS.INI writer counts mSlot to 4.
; Destroys A, Y, r0.
Slot:   jsr ParseDrive
        stx mSlot
        rts

; Fit: A = the last track with a used block (MIN_TRACKS at least), from
; the drive's BAM in the REU (drive mSlot at bank mBank, mFile tracks).
Fit:    lda #MIN_TRACKS
        jsr Scan
        lda mIdx
        rts

; Free: C clear when tracks mWant+1 .. mFile have no used block.
Free:   lda mWant
; Scan: A = a track: tracks mFile down to A+1 looked at; C set at the
; first with a used block (mIdx = it), else C clear (mIdx = A).
Scan:   sta mTmp
        lda mFile
        sta mIdx
@track: lda mIdx
        cmp mTmp
        beq @ok
        jsr Used
        bcs @end
        dec mIdx
        bne @track              ; (always)
@ok:    clc
@end:   rts

; Used: A = a track: C set when its BAM shows a used block (a clear
; bit; native BAM: a set bit is a free block). Destroys r0-r3, A, Y.
Used:   pha
        asl
        asl
        asl
        asl
        asl
        sta r1L
        pla
        lsr
        lsr
        lsr
        clc
        adc #BAM_PAGE
        sta r1H
        lda #<diskBlkBuf
        sta r0L
        lda #>diskBlkBuf
        sta r0H
        lda #32
        sta r2L
        lda #0
        sta r2H
        lda mBank
        sta r3L
        ldy #REU_FETCH
        jsr SysRAMOp
        ldy #31
@byte:  lda diskBlkBuf,y
        cmp #$FF
        bne @used
        dey
        bpl @byte
        clc
        rts
@used:  sec
        rts

; PathOpt: A = tracks: fileHeader = drive mSlot's image path (from the
; mount table) followed by ",tracks=" and A in decimal; argR1 points at
; it (FE_MOUNT reads it into fePath first: fileHeader is free then).
; Destroys r0-r3, A, X, Y.
PathOpt:
        pha
        lda #<fileHeader
        sta r0L
        sta argR1
        lda #>fileHeader
        sta r0H
        sta argR1+1
        lda mSlot               ; MOUNT_PATHS + 64 * drive
        asl
        asl
        asl
        asl
        asl
        asl
        sta r1L
        lda #>MOUNT_PATHS
        sta r1H
        lda #64
        sta r2L
        lda #0
        sta r2H
        lda #SYS_BANK
        sta r3L
        ldy #REU_FETCH
        jsr SysRAMOp
        ldx #$FF                ; its end (at most 63 characters)
@end:   inx
        lda fileHeader,x
        bne @end
        ldy #0
@opt:   lda TracksOpt,y
        sta fileHeader,x
        inx
        iny
        cpy #TracksLen
        bne @opt
        lda #0
        sta r3H                 ; (no digit yet)
        pla                     ; the number: hundreds, tens, ones,
        ldy #100                ; without leading zeros
        jsr Digit
        ldy #10
        jsr Digit
        ora #'0'
        sta fileHeader,x
        lda #0
        sta fileHeader+1,x
        rts

; Digit: A = a number, Y = 100 or 10: its digit for Y added at X and X
; advanced (a 0 only after another digit: r3H not 0); A = the rest.
Digit:  sty r2L
        ldy #0
@sub:   cmp r2L
        bcc @put
        sbc r2L
        iny
        bne @sub                ; (always)
@put:   pha
        tya
        bne @digit
        ldy r3H                 ; (a 0: only after another digit)
        beq @none
@digit: ora #'0'
        sta fileHeader,x
        inx
        sta r3H
@none:  pla
        rts

TracksOpt:      .byte ",tracks="
TracksLen       = * - TracksOpt

        .assert * - $9D80 <= $01F0, error, "module 168 too large"
        .endscope
