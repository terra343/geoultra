; gush: switching drives as on DOS (user, 2026-11-06): a line of just
; "b:" (a-e, usb0, usb12, sd ...; either case) goes back to the folder gush
; was last in on that drive, its root the first time or when that folder
; is gone. Every successful cd keeps the folder for its drive (Remember);
; the folders live in the application's REU bank 1 after the history
; (DRV_PAGE, a page each). Own code.

        .include "geos.inc"
        .include "gush.inc"

        .import FileEngine, Status, pwdBuf, argc, argLo, argHi, Fail
        .export DriveSwitch, Remember, DrivesInit

StashRAM        = $C2C8         ; GEOS jump table
FetchRAM        = $C2CB
DRV_BANK        = 1             ; (edit.s: the history at $0000-$7FFF)
DRV_PAGE        = $80           ; slot n at page DRV_PAGE + n
DRIVES_N        = 5             ; slots 0-4: a-e; the others the Ultimate's
DEVICES_N       = 6             ; devices, by name, as they come (the oldest
SLOTS           = DRIVES_N + DEVICES_N  ; makes room for a seventh)
DEV_ROOM        = 12            ; a device's name and its zero

        .segment "ZEROPAGE"

dp:             .res 2          ; the word, a path

        .segment "CODE"

; DrivesInit (gush's start): no folder kept for any drive yet.
DrivesInit:
        lda #0
        sta zero
        sta devNext
        ldx #DEVICES_N * DEV_ROOM - 1
@name:  sta devs,x
        dex
        bpl @name
        ldx #SLOTS - 1
@slot:  stx slot
        jsr Forget
        ldx slot
        dex
        bpl @slot
        rts
        .assert DEVICES_N * DEV_ROOM <= 128, error, "DrivesInit: X"

; Forget: no folder kept in slot `slot`.
Forget: lda #<zero
        sta r0L
        lda #>zero
        sta r0H
        lda #1
        jsr Ram
        jmp StashRAM

; DriveSwitch: word 0 (the line's only word) a drive's name and ":"? C
; set: no (the line goes on as usual). Else the switch (said when it
; fails), C clear.
DriveSwitch:
        lda argc
        cmp #1
        bne @no
        lda argLo
        sta dp
        lda argHi
        sta dp+1
        jsr Name                ; the name, then ":" and the end
        bcs @no
        lda (dp),y
        cmp #':'
        bne @no
        iny
        lda (dp),y
        bne @no
        jsr Slot
        lda #<buf               ; the folder kept for it
        sta r0L
        lda #>buf
        sta r0H
        lda #0                  ; (a page)
        jsr Ram
        jsr FetchRAM
        lda buf
        beq @root
        jsr Cd                  ; there, if it is still there
        bcc @done
@root:  jsr Root                ; else its root
        jsr Cd
        bcc @done
        ldy #0
        jsr Fail                ; (X: the engine's error, about the word)
@done:  clc
        rts
@no:    sec
        rts

; Cd: FE_CD to buf; then Remember. C set when it failed (X the error).
Cd:     lda #<buf
        sta r0L
        lda #>buf
        sta r0H
        lda #FE_CD
        jsr FileEngine
        txa
        beq :+
        sec
        rts
:       jsr Remember
        clc
        rts

; Root: buf = "/" and the name (Name).
Root:   lda #'/'
        sta buf
        ldx #$FF
@ch:    inx
        lda name,x
        sta buf + 1,x
        bne @ch
        rts

; Remember (after a successful cd): the current folder (Status brings
; pwdBuf up to date) kept for its drive.
Remember:
        jsr Status
        lda #<(pwdBuf + 1)      ; the top name after its "/"
        sta dp
        lda #>(pwdBuf + 1)
        sta dp+1
        jsr Name
        bcs @end
        lda (dp),y              ; (the name ends there: "/" or the end)
        beq :+
        cmp #'/'
        bne @end
:       jsr Slot
        lda #<pwdBuf
        sta r0L
        lda #>pwdBuf
        sta r0H
        lda #0
        jsr Ram
        jmp StashRAM
@end:   rts

; Name: the drive name at (dp) (either case) into name, in small letters;
; Y = the offset past it. A letter a-e, or a storage device as the file
; engine takes them (enginepath.s, Ultimate): "sd...", "usb" and a digit.
; C set when it is none. Destroys A, X.
Name:   ldy #0
        lda (dp),y
        ora #$20                ; (either case; digits keep their value)
        cmp #'a'
        bcc @no
        cmp #'a' + DRIVES_N
        bcs @dev
        sta name
        iny
        lda #0
        sta name + 1
        clc
        rts
@dev:   lda (dp),y              ; as far as its letters and digits go
        ora #$20
        cmp #'0'
        bcc @end
        cmp #'9' + 1
        bcc @in
        cmp #'a'
        bcc @end                ; (":" is one of these; "/" and 0 are below)
        cmp #'z' + 1
        bcs @end
@in:    sta name,y
        iny
        cpy #DEV_ROOM
        bcc @dev
@no:    sec
        rts
@end:   lda #0
        sta name,y
        ldx #1
        lda name
        cmp #'s'
        beq @sd
        cmp #'u'
        bne @no
        lda name + 1
        cmp #'s'
        bne @no
        lda name + 2
        cmp #'b'
        bne @no
        lda name + 3            ; (its port)
        cmp #'0'
        bcc @no
        cmp #'9' + 1
        rts
@sd:    lda name + 1
        cmp #'d'
        bne @no
        clc
        rts

; Slot: slot = the one of the drive in name; a device not seen before gets
; the next, with no folder kept yet. Destroys A, X, Y.
Slot:   lda name + 1
        bne @dev
        lda name                ; a-e
        sec
        sbc #'a'
        sta slot
        rts
@dev:   lda #0
@try:   sta try
        jsr @at
@ch:    lda name,y
        cmp devs,x
        bne @next
        inx
        iny
        cmp #0
        bne @ch
        lda try                 ; it is this one
        clc
        adc #DRIVES_N
        sta slot
        rts
@next:  ldx try
        inx
        txa
        cmp #DEVICES_N
        bcc @try
        ldx devNext             ; a new one
        stx try
        inx
        cpx #DEVICES_N
        bcc :+
        ldx #0
:       stx devNext
        lda try
        jsr @at
@copy:  lda name,y
        sta devs,x
        inx
        iny
        cmp #0
        bne @copy
        lda try
        clc
        adc #DRIVES_N
        sta slot
        jmp Forget
@at:    asl a                   ; X = device A's place in devs, Y = 0
        asl a
        sta at                  ; (* DEV_ROOM: 4 + 8)
        asl a
        adc at
        tax
        ldy #0
        rts
        .assert DEV_ROOM = 12, error, "Slot: 12 bytes a name"

; Ram: r1-r3 for slot `slot` in the REU; r2 = A bytes (0: a page).
Ram:    sta r2L
        lda #0
        sta r1L
        sta r2H
        lda r2L
        bne :+
        inc r2H                 ; (0: 256)
:       lda slot
        clc
        adc #DRV_PAGE
        sta r1H
        lda #DRV_BANK
        sta r3L
        rts

        .segment "DATA"

slot:           .byte 0
try:            .byte 0
at:             .byte 0
devNext:        .byte 0         ; the next new device's place
zero:           .byte 0

        .segment "HIGHBSS"

buf:            .res 256
name:           .res DEV_ROOM + 1       ; Name's answer
devs:           .res DEVICES_N * DEV_ROOM
