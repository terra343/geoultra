; Hibernation: the session's images and the ones mounted at this start
; (issue #127). Overlay module 157's second part (the first: filebox.s),
; called by CheckFile (hibresume.s) while HIBERNAT.BIN is open.
;
; A session keeps the REU banks of its images. The cold start mounts the
; same images one after the other, so after an unmount and a mount in the
; session they lie elsewhere: the ones that moved are loaded once more, at
; the session's banks, before the session itself is.

        .include "geos.inc"
        .include "hw.inc"
        .include "kcalls.inc"
        .include "reumap.inc"
        .include "drvflags.inc"

        .import Begin, Put, Simple, cmdLen, legacyFirst
        .export SameMounts

TARGET_DOS      = $01
DOS_OPEN        = $02
DOS_CLOSE       = $03
DOS_LOAD_REU    = $21
SYS_BANK        = 1
BUF             = $4000         ; hibresume.s's: the file's $01:0100-$04FF,
SAVED           = BUF + $20     ; (the drives' entries: type, bank, tracks,
SAVED_PATHS     = BUF + $100    ; flags; 32 bytes each)
SAVED_HOME      = BUF + $200
SAVED_FIRST     = BUF + $30D    ; legacyFirst then (header + 13)
NOW             = BUF + $400    ; and the REU's now, $01:0100-$03FF
NOW_DRIVES      = NOW + $20
NOW_PATHS       = NOW + $100
NOW_HOME        = NOW + $200

        .segment "OVL157"

; SameMounts: X = 0 when each drive has the session's image and lies at
; its banks (loaded there now if need be; HIBERNAT.BIN is open), else 1.
; Paths are compared up to their end: what a longer one left behind it
; does not count.
SameMounts:
        lda #0
        sta moved
        ldx #0
@home:  lda SAVED_HOME,x
        cmp NOW_HOME,x
        bne @no
        inx
        tay
        bne @home
        lda #0
        sta drive
@drive: jsr Entry               ; X = its entry, Y = its path
        lda SAVED,x
        cmp NOW_DRIVES,x
        bne @no
        tax
        beq @next               ; (empty, as then)
        jsr Entry
        lda SAVED+2,x
        cmp NOW_DRIVES+2,x
        bne @no
@path:  lda SAVED_PATHS,y
        cmp NOW_PATHS,y
        bne @no
        iny
        cmp #0
        bne @path
        lda SAVED+1,x
        cmp NOW_DRIVES+1,x
        beq @next
        cmp #REU_DRIVES_FIRST   ; moved: the session's bank makes sense,
        bcc @no
        lda SAVED_FIRST
        cmp legacyFirst
        bne @no
        lda NOW_DRIVES+3,x      ; and the file has all that is in the REU
        and #F_DIRTY | F_RESIZED
        bne @no
        inc moved
@next:  inc drive
        lda drive
        cmp #4
        bne @drive
        ldx moved
        beq @end
        jmp Move
@no:    ldx #1
@end:   rts

; Entry: X = 32 * drive, Y = 64 * drive.
Entry:  lda drive
        asl
        asl
        asl
        asl
        asl
        tax
        asl
        tay
        rts

; Move: the moved images loaded at the session's banks, one after the
; other. The table follows first: should one fail, its drive is empty, the
; others are right, and GeoUltra starts afresh. X as SameMounts.
Move:   lda #0
        sta moved               ; (from here on: an error)
        lda #DOS_CLOSE          ; (the Ultimate has one open file)
        jsr Begin
        jsr Simple
        lda #0
        sta drive
@drive: jsr Entry
        lda SAVED,x
        beq @next
        lda SAVED+1,x
        cmp NOW_DRIVES+1,x
        beq @next
        jsr Load
        beq @there
        inc moved
        jsr Entry
        lda #0
        sta NOW_DRIVES,x
        sta NOW_DRIVES+2,x
        sta NOW_DRIVES+3,x
@there: jsr Entry
        lda SAVED+1,x
        sta NOW_DRIVES+1,x
@next:  inc drive
        lda drive
        cmp #4
        bne @drive
        lda #<NOW               ; the table back to $01:0100
        sta reuC64
        sta reuAddr
        sta reuLen
        sta reuCtrl
        lda #>NOW
        sta reuC64+1
        lda #1
        sta reuAddr+1
        sta reuLen+1
        lda #SYS_BANK
        sta reuAddr+2
        lda #REU_STASH
        REU_RUN
        lda #DOS_OPEN           ; the session's file again (the current
        jsr Begin               ; folder is still the home folder)
        lda #$01
        jsr Put
        ldx #0
@name:  lda hibFile,x
        beq :+
        jsr Put
        inx
        bne @name
:       jsr Simple
        beq :+
        inc moved
:       ldx moved
        rts

; Load: drive's image to the session's bank. Z set when it worked.
Load:   lda #DOS_OPEN
        jsr Begin
        lda #$01                ; read
        jsr Put
        jsr Entry
        tya
        tax
@path:  lda SAVED_PATHS,x
        beq :+
        jsr Put
        inx
        bne @path
:       jsr Simple
        bne @end
        lda #DOS_LOAD_REU       ; address, length (4 bytes each)
        jsr Begin
        jsr Entry
        lda SAVED+1,x
        jsr Bank
        jsr Entry
        ldy SAVED,x
        lda SAVED+2,x           ; a native image: 64 KB a track
        cpy #DRV_NATIVE
        beq :+
        lda typeBanks,y         ; (the file's end stops it)
:       jsr Bank
        jsr Simple
        php
        lda #DOS_CLOSE
        jsr Begin
        jsr Simple
        plp
@end:   rts

; Bank: A as the third byte of a 32-bit value (A * 64 KB) to the command.
Bank:   pha
        lda #0
        jsr Put
        jsr Zero
        pla
        jsr Put
Zero:   lda #0
        jmp Put

typeBanks:      .byte 0, 3, 6, 13
hibFile:        .byte "HIBERNAT.BIN", 0
drive:          .byte 0
moved:          .byte 0         ; images at other banks; then: errors
