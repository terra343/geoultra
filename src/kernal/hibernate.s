; Hibernation (docs/design/DESIGN.md, "Hibernation"; docs/reference/ARCHITECTURE.md): the
; running session to GEOULTRA/HIBERNAT.BIN on the Ultimate and back.
;
; Suspend (overlay module 8, entry 0): the drives are written back first;
; the chip state goes into RAM variables, Snap copies all 64 KB of RAM to
; REU bank hibBank (the current task's, 19 + taskCur); then the file gets
; bank 1 (system, with a header at $0400), the task banks 19 to 19 +
; span - 1, bank 18 (desk accessory swap) and the tasks' legacy REU from
; bank 192 (span * ramExpSize banks). HibResume (entry 3, from the cold start after
; the mounts): with a valid file (signature, the same kernal, the same
; images; those in other REU banks now are loaded again, hibmoved.s) and C= not held, the banks are loaded back, the file is
; deleted (a later unplanned power-off must not bring back an old state)
; and Resume copies the RAM back in one DMA. The file's parts: module
; 115 (also the print queue: banks 27-28 and, with records in it, its
; extra banks). The CPU then continues in
; Resume, whose bytes are the same in the snapshot (same kernal), takes
; the saved stack pointer and returns from Snap a second time, with A = 1:
; Suspend's resumed path restores the chips and returns to its caller.

        .include "geos.inc"
        .include "hw.inc"
        .include "kcalls.inc"
        .include "sysdrive.inc"

        .export HibSuspend, HibResumeOvl, HibTick, hibResumed
        .export hibState, RtcClockOvl, hibLimit, RtcCheck, hibIdle
.if MACHINE = 64                ; (the C128: task128.s)
        .export Resume, hibSP, hibBank
.else
        .include "task128.inc"
.endif
        .import taskCur, taskReq
.if MACHINE = 64
hibBank         = ramBank + 1   ; RamSetup's bank: 19 + the current task
.endif
        .import guClockFresh, guPrnFast    ; (info.s, $C0FB, $C0FC)
        .import fontsOn, boxOpts       ; (boxOpts: dialog.s, the file boxes)
        .import WbTick, wbPending
        .import KGlass
        .import OvlCall, uciPresent, WriteBackNow, TodMode, WbCheck, turboNow
        .import Begin, Put, Simple, cmdLen, dmaCmd, DmaGo, UciReply, replyEnd
        .import imgFlags, spoolBase, spoolExtra, SysRAMOp, legacyFirst

WR_VER_ERR      = $25           ; (as the disk driver: write failed)

hour            = $8519         ; GEOS 2.0's time: hour, minutes, seconds
HIB_RAM         = 19            ; task slot 0's bank (slot n: 19 + n)
HIB_SCRATCH     = 20            ; checks at resume
SYS_BANK        = 1
GU_VERSION      = $C0E2         ; (info.s: major, minor; $C0F5 the patch)
GU_PATCH        = $C0F5
HEADER          = $0400         ; in bank 1: signature, fingerprint
cmdBuf          = $9F70         ; (writeback.s's: its Begin, Put, Simple)
TARGET_DOS      = $01
DOS_OPEN        = $02
DOS_CLOSE       = $03
DOS_SEEK        = $06
DOS_DELETE      = $09
DOS_CD          = $11
DOS_LOAD_REU    = $21
DOS_SAVE_REU    = $22
DOS_GET_TIME    = $26
.if MACHINE = 64                ; (the C128: task128.inc)
REU_STASH_FF00  = $80           ; execute on a write to $FF00, C64 -> REU
.endif
BUF             = $4000         ; cold start: free (TEXT of mount.s)

        .segment "DATA"

.if MACHINE = 64
hibSP:          .byte 0         ; stack pointer inside Snap
.endif
hibResumed:     .byte 0         ; 1 after Resume
hibState:       .byte 0         ; bit 7: changed since the last save,
                                ; bit 6: a save is due (module 1)
hibIdle:        .word 0         ; frames without input since a change

        .segment "CODE"

hibLimit:       .byte IDLE_HI       ; SETTINGS.INI [system] hibernate=

HibSuspend:                     ; X = 0 or an error
        jsr OvlCall
        .byte 8, 0
HibResumeOvl:                   ; returns only when nothing is resumed
        jsr OvlCall
        .byte 9, 0
RtcClockOvl:                    ; (module 10)
        jsr OvlCall
        .byte 10, 3

; RtcCheck (MainLoop, then WbCheck): while the Ultimate's clock was not
; set yet (RtcClock), it is asked again once a minute.
RtcCheck:
        bit rtcRetry
        bpl @end
        lda $851A               ; minutes
        cmp rtcMinute
        beq @end
        sta rtcMinute
        php
        sei
        lda CPU_PORT
        pha
        lda #RAM_IO
        sta CPU_PORT
        jsr RtcClockOvl
        pla
        sta CPU_PORT
        plp
@end:   jmp WbCheck

        .segment "DATA"
rtcRetry:       .byte 0         ; $80: the Ultimate's clock not set yet
rtcMinute:      .byte $FF
.if MACHINE = 128
hibWord:        .res 2
.endif
        .segment "CODE"

.if MACHINE = 128
; HibHead (Suspend; reuAddr+1 and dmaCmd set): header + 6 the fingerprint
; r2, + 14 the release. Not from the zero page, as the C64 does: DMA
; reaches RAM block 1 and the zero page is block 0's; and no room there.
HibHead:
        lda r2L
        sta hibWord
        lda r2H
        sta hibWord+1
        lda #<(HEADER + 6)
        sta reuAddr
        lda #<hibWord
        ldx #>hibWord
        ldy #2
        jsr DmaGo
        lda #<(HEADER + 14)
        ldx #<GU_VERSION
        ldy #2
        jsr @ver
        lda #<(HEADER + 16)
        ldx #<GU_PATCH
        ldy #1
@ver:   sta reuAddr
        txa
        ldx #>GU_VERSION
        jmp DmaGo
.endif

.if MACHINE = 64
        .segment "BFCODE"       ; $BF40 area (not after the RAM copy)

; Snap: RAM -> REU bank hibBank (the current task's: 19 + taskCur). Returns A = 0; after a resume it returns
; once more, with A = 1. Interrupts off. Destroys X.
Snap:   tsx
        stx hibSP
        lda #0
        sta hibResumed
        ldy #REU_STASH_FF00
        jsr RamDma
        lda hibResumed
        rts

; RamDma: Y = REU command for all 64 KB; RamSetup only sets it up and
; leaves all RAM visible for the $FF00 write.
RamDma: jsr RamSetup
        lda REU_TRIGGER
        sta REU_TRIGGER
        lda #RAM_IO
        sta CPU_PORT
        rts
RamSetup:
        lda #RAM_IO
        sta CPU_PORT
        ldx #reuCtrl - reuC64   ; all 0 (length 0: 65536 bytes) but the bank
        lda #0
@zero:  sta reuC64,x
        dex
        bpl @zero
ramBank:                        ; (hibBank: the operand, set by modules
        lda #HIB_RAM            ; 8 and 9 to the current task's bank)
        sta reuAddr+2
        sty reuCmd
        lda #RAM_ALL
        sta CPU_PORT
        rts
.endif

        .segment "KCODE"

; HibTick (interrupt, then WbTick): input (a key or a mouse button) marks
; the session changed and restarts the count; after IDLE_HI * 256 frames
; (30 s; SETTINGS.INI [system] hibernate=, 0 off) without input a save is
; due: the write-back path runs it
; from MainLoop (WbCheck, module 1). Destroys A.
IDLE_HI         = 6             ; 6 * 256 frames: about 30 s (PAL)
HibTick:
.ifndef NMISTOP                 ; (that build has no automatic saves: irq.s)
        lda pressFlag           ; keys and buttons (pointer moves alone
        and #KEYPRESS_BIT | MOUSE_BIT   ; change nothing; the 1351 jitters)
        beq @quiet
        lda #0
        sta hibIdle
        sta hibIdle+1
        lda #$80
        sta hibState
        bne @wb
@quiet: lda hibLimit            ; 0: automatic saves off
        beq @wb
        bit hibState
        bpl @wb
        inc hibIdle
        bne @wb
        inc hibIdle+1
        lda hibIdle+1
        cmp hibLimit
        bne @wb
        lda #$40                ; due (no longer counting)
        sta hibState
        sta wbPending
@wb:
.endif
        jmp WbTick

.if MACHINE = 64
        .segment "KEXT"         ; (these bytes run on after the RAM copy:
                                ; the same build, checked by BUILD_ID)

; Resume: REU bank hibBank (module 9: the saved task's) -> RAM, then on as after Snap (never returns).
Resume: sei
        ldy #REU_FETCH_FF00
        jsr RamSetup
        lda REU_TRIGGER         ; (all RAM: keep the byte at $FF00)
        sta REU_TRIGGER         ; the whole RAM, this code included
        lda #RAM_IO             ; (same bytes as before: same kernal)
        sta CPU_PORT
        ldx hibSP
        txs
        lda #1
        sta hibResumed
        rts                     ; from Snap, in the restored session
.endif

        .segment "OVL8"

        jmp Suspend             ; entry 0

HIB_SUSPEND     = 1
        .include "hibshared.inc"

TaskMany:                       ; (task.s, module 98: A = the slots in
        jsr OvlCall             ; use, up to the highest used one, X =
                                ; their legacy REU banks)
        .byte 98, 9
PartsSave:                      ; (module 115: every part; X = 0 or
        jsr OvlCall             ; WR_VER_ERR)
        .byte 115, 0
SpoolPlan:                      ; (module 115: HP + 3)
        jsr OvlCall
        .byte 115, 3

hibErr:         .byte 0
.if MACHINE = 128
SnapOut:                        ; (task128.s; this module is new after each)
        jsr OvlCall
        .byte 178, 0
PicOut: jsr OvlCall
        .byte 177, 0
PicArrive:
        jsr OvlCall
        .byte 177, 6
.endif

; Suspend: X = 0, or DEV_NOT_FOUND (no Ultimate) / an error of the file.
Suspend:
        ldx #DEV_NOT_FOUND
        lda uciPresent
        bne @go
        rts
@go:    jsr KGlass              ; (busy.s: the hourglass while it saves, #17)
        jsr WriteBackNow        ; the drives' changes go to their images
        jsr Parts               ; (after the nested calls: this module's
                                ; bytes hold the parts from here on)
        lda CPU_PORT
        pha
        lda #RAM_IO
        sta CPU_PORT
        lda #REU_STASH          ; chip state to bank 1
        sta dmaCmd
        jsr ChipDma
        php
        sei
.if MACHINE = 64
        jsr Snap
        bne Resumed
.else
        jsr PicOut              ; (the 80-column picture, then the memory;
        lda #0
        sta hibResumed
        lda taskCur             ; a resume returns here with 1)
        jsr SnapOut
        beq :+
        jmp Resumed
:
.endif
        plp
        lda #WR_VER_ERR         ; until the file is complete
        sta hibErr
        jsr Fingerprint         ; header: signature and fingerprint to
        lda #<HEADER            ; bank 1 at HEADER (in the file's part 0)
        sta reuAddr
        lda #>HEADER
        sta reuAddr+1
        lda #<signature
        ldx #>signature
        ldy #6
        jsr DmaGo
.if MACHINE = 64
        lda #<(HEADER + 6)
        sta reuAddr
        lda #<r2
        ldx #>r2
        ldy #2
        jsr DmaGo
.else
        jsr HibHead             ; (with the release, below)
.endif
        lda #<(HEADER + 8)      ; the parts' sizes: header + 8 to + 12
        sta reuAddr
        lda #<HP
        ldx #>HP
        ldy #HP_LEN
        jsr DmaGo
.if MACHINE = 64
        lda GU_VERSION          ; the release (major, minor, patch) at
        sta r2L                 ; header + 14 to + 16 (issue #24: an old
        lda GU_VERSION+1        ; session's version for a note; the
        sta r2H                 ; build ID decides the resume)
        lda GU_PATCH
        sta r3L
        lda #<(HEADER + 14)
        sta reuAddr
        lda #<r2
        ldx #>r2
        ldy #3
        jsr DmaGo
.endif
        jsr HomeCD
        bne @fail
        lda #DOS_OPEN
        ldx #$0A                ; write, created or overwritten
        jsr NameCmd
        bne @fail
        lda #DOS_SAVE_REU
        jsr PartsSave
        stx hibErr              ; (this module's bytes are new after it)
@close: lda #DOS_CLOSE
        jsr Begin
        jsr Simple
@fail:  pla
        sta CPU_PORT
        ldx hibErr
        rts

; The session continues here after a resume (interrupts off, the P pushed
; before Snap on the stack): chips back, clock read anew, back to the
; caller of Suspend with X = 0.
Resumed:
.if MACHINE = 128
        lda #1                  ; (the C64's Resume does it)
        sta hibResumed
.endif
        lda #$7F
        sta $DC0D
        sta $DD0D
        lda $DC0D
        lda $DD0D
        lda #$FF
        sta $DC02
        lda #0
        sta $DC03
        lda #REU_FETCH
        sta dmaCmd
        jsr ChipDma
        lda #<COLD_KEYS         ; the cold start's fontsOn, guPrnFast and
        sta reuAddr             ; boxOpts (this boot's FONTS.DNP and
        lda #>COLD_KEYS         ; SETTINGS.INI, not the saved session's:
        sta reuAddr+1           ; mount.s module 122 Keep; bank COLD_BANK,
        lda #0                  ; as bank 1 comes from the file). DmaGo
        sta dmaCmd              ; with command 0 only sets the registers
        lda #<coldKeys          ; (its bank is SYS_BANK): the bank set
        ldx #>coldKeys          ; after it, then the fetch started
        ldy #COLD_N
        jsr DmaGo
        lda #COLD_BANK
        sta reuAddr+2
        lda #REU_FETCH
        sta dmaCmd
        REU_RUN
        lda coldKeys
        sta fontsOn
        lda coldKeys+1
        sta guPrnFast
        lda coldKeys+2
        sta boxOpts
        lda #$0F
        sta $D019               ; no pending VIC interrupt
        jsr TodMode             ; the TOD on again: the Ultimate's time
        lda turboNow            ; the session's turbo speed
        cmp #$FF
        beq @speed
        sta $D031
@speed: jsr RtcClockOvl         ; (else the session's)
.if MACHINE = 128
        jsr PicArrive           ; (its screen, 40 or 80 columns)
.endif
        plp
        pla
        sta CPU_PORT
        lda taskReq             ; a print queue's next pass asked for:
        ora #$20                ; the session may have been saved while
        sta taskReq             ; none was asked for, and the playback
                                ; stood still after the resume (the
                                ; user's U64, 2026-11-18: "print 3%";
                                ; an empty queue: the pass does nothing)
        ldx #0
        stx imgFlags            ; (a disk image's copy in the REU: not
        rts                     ; in the file, gone)

coldKeys:       .res COLD_N     ; (Resumed: COLD_KEYS read; no nested call
                                ; before they are used)

.if ::MACHINE = 64
        .import LendTop
.else
LendTop:                                ; (lend.s; a stub may lie in the module
        jsr OvlCall                     ; that calls it)
        .byte 151, 6
.endif

; Parts: the tasks in use (module 98): the snapshot into the current
; task's bank, the file's parts and header bytes for every slot up to
; the highest used one and their legacy REU areas (task.s, reu.s).
Parts:  jsr TaskMany
        sta HP + 1
        txa                     ; (and what the programs borrowed: lend.s)
        jsr LendTop
        sta HP + 2
        jsr SpoolPlan
        lda taskCur
        sta HP
.if MACHINE = 64
        clc
        adc #HIB_RAM
        sta hibBank
.endif
        rts


        .segment "OVL10"
        .scope Mod10            ; (its own cmdBuf, cmdLen for uci.inc)

        jmp TodSet              ; entry 0
        jmp RtcClock            ; entry 3

; RtcClock (I/O on): date and time from the Ultimate's real-time clock
; (DOS command $26: "yyyy/mm/dd hh:mm:ss"), then the TOD from it; without
; an answer the TOD from the time already in the variables. r0 kept (a
; resumed session goes on after it).
RtcClock:
        lda uciPresent
        bne @ask
@none:  jmp TodSet
@ask:   lda r0L
        pha
        lda r0H
        pha
        lda #TARGET_DOS
        sta cmdBuf
        lda #DOS_GET_TIME
        sta cmdBuf+1
        lda #2
        sta cmdLen
        lda #<rtcText           ; the answer, at most 32 characters (the
        sta r0L                 ; status is not needed: the text is
        lda #>rtcText           ; checked instead)
        sta r0H
        lda #<(rtcText + 32)
        sta dataEnd
        lda #>(rtcText + 32)
        sta dataEnd+1
        jsr UciCommand
        lda r0L                 ; its length
        sec
        sbc #<rtcText
        tax
        pla
        sta r0H
        pla
        sta r0L
        cpx #19
        bcc @none
        lda rtcText+4
        cmp #'/'
        bne @none
        lda rtcText+2           ; before 2026: the clock is not set yet
        cmp #'2'                ; (the U64 at power-on, until it has the
        bcc @unset              ; network time: 2025/01/11 seen); the time
        bne @set                ; already there goes on, asked again later
        lda rtcText+3           ; (RtcCheck)
        cmp #'6'
        bcs @set
@unset: lda #$80
        sta rtcRetry
        bne @none
@set:   lda #0
        sta rtcRetry
        lda #1                  ; (the desktop adds [time] adjust=)
        sta guClockFresh
        ldx #5                  ; yy mm dd hh mm ss -> year .. seconds
@field: ldy rtcAt,x
        lda rtcText,y
        sec
        sbc #'0'
        sta @ten+1
        asl                     ; tens * 10
        asl
        clc
        adc @ten+1
        asl
        sta @ten+1
        lda rtcText+1,y
        sec
        sbc #'0'
        clc
@ten:   adc #0
        sta $8516,x             ; year, month, day, hour, minutes, seconds
        dex
        bpl @field
        ; (falls into TodSet)


; TodSet: the CIA 1 time-of-day clock from hour (0-23), minutes, seconds
; (12-hour BCD with the PM bit; the time of the session goes on from the
; suspend, the clock not yet being read from the Ultimate).
TodSet: lda $DC08               ; the tenths: releases a latch left by an
                                ; earlier read of the hours (ClockInit), or
                                ; TimeUpdate would see the old AM/PM
        lda #0                  ; writes set the clock, not the alarm
        sta $DC0F
        lda hour
        ldx #0                  ; X = PM bit
        cmp #12
        bcc @am
        ldx #$80
        sbc #12
@am:    cmp #0
        bne @bcd
        lda #12                 ; 0 and 12 are 12 on the TOD
@bcd:   jsr ToBCD
        stx @pm+1
@pm:    ora #0
        cmp #$12                ; 12 (AM or PM): a 6526 flips AM/PM when 12
        beq @twelve             ; is written, so the other half first, as
        cmp #$92                ; ClockInit does
        bne @write
@twelve:
        eor #$80
        sta $DC0B               ; (stops the clock until the tenths)
        eor #$80
        cmp $DC0B               ; not flipped: a CIA without the quirk
        beq @min
@write: sta $DC0B
@min:   lda $851A               ; minutes
        jsr ToBCD
        sta $DC0A
        lda $851B               ; seconds
        jsr ToBCD
        sta $DC09
        lda #0
        sta $DC08               ; tenths: the clock runs
        rts

rtcAt:  .byte 2, 5, 8, 11, 14, 17
rtcText:        .res 32

UCI_STAT_MAX    = 2             ; (module variables: no nested overlay call)
cmdBuf:         .res 2
cmdLen:         .res 1
statBuf:        .res UCI_STAT_MAX + 1
dataEnd:        .res 2
        .include "uci.inc"

; ToBCD: A (0-59) -> BCD. Destroys Y.
ToBCD:  ldy #$FF
@ten:   iny
        sec
        sbc #10
        bcs @ten
        adc #10
        sta @one+1
        tya
        asl
        asl
        asl
        asl
@one:   ora #0
        rts

        .endscope

; ======================================================================

        .segment "OVL115"
        .scope Mod115

        jmp Parts               ; entry 0 (modules 8 and 9)
        jmp Plan                ; entry 3 (module 8)

HIB_PARTS       = 1
        .include "hibshared.inc"

SPOOL_BANK      = 27            ; the print queue (spool.s)
QHEAD           = $E700
Q_HEAD          = 4

; Parts: A = DOS_SAVE_REU / DOS_LOAD_REU: every part that has banks (the
; sizes from HP), each at its place in the file (the offsets follow
; from the sizes). X = 0, or WR_VER_ERR when one failed.
Parts:  sta cmd
        cmp #DOS_LOAD_REU       ; a resume: the session's split must be
        bne :+                  ; this one (reu=), else X = $80: another
        lda HP + 5              ; build's, set aside (hibresume.s)
        cmp legacyFirst
        beq :+
        ldx #$80
        rts
:       lda legacyFirst         ; (reu=: the area's first bank)
        sta partBank + 4
        lda HP + 1
        sta partCount + 2
.if ::MACHINE = 128
        sta partCount + 7
.endif
        lda HP + 2
        sta partCount + 4
        lda HP + 3
        sta partCount + 6
        lda HP + 4
        sta partBank + 6
        ldx #0                  ; the offsets
@at:    lda partAt,x
        clc
        adc partCount,x
        sta partAt + 1,x
        inx
        cpx #PARTS - 1
        bne @at
        ldx #0                  ; saving: first to last; loading: from the
        lda cmd                 ; last one on, so that a file cut short (the
        cmp #DOS_LOAD_REU       ; power gone before the stick had it, or in
        bne @part               ; the middle of its deletion: the user's C128,
        ldx #PARTS - 1          ; 2026-12-25) is seen before anything of this
@part:  stx partIdx             ; session is written over
        lda partCount,x
        beq @next
        lda cmd
        jsr PartCmd
        bne @fail
@next:  ldx partIdx
        lda cmd
        cmp #DOS_LOAD_REU
        beq @down
        inx
        cpx #PARTS
        bne @part
        ldx #0
        rts
@down:  dex
        bpl @part
        ldx #0
        rts
@fail:  ldx #WR_VER_ERR
        rts

; Plan: HP + 3 = the print queue's extra banks to save: all of them
; while records are in the queue (head and tail apart), else none (its
; banks 27-28 always: the driver's work area between calls).
Plan:   lda #<qPos
        sta r0L
        lda #>qPos
        sta r0H
        lda #<(QHEAD + Q_HEAD)
        sta r1L
        lda #>(QHEAD + Q_HEAD)
        sta r1H
        lda #6
        sta r2L
        lda #0
        sta r2H
        lda #SYS_BANK
        sta r3L
        ldy #REU_FETCH
        jsr SysRAMOp
        ldx #2
@c:     lda qPos,x
        cmp qPos + 3,x
        bne @full
        dex
        bpl @c
        lda #0
        beq @set
@full:  lda spoolExtra
@set:   sta HP + 3
        lda spoolBase
        sta HP + 4
        lda legacyFirst         ; (the split: hibresume.s, Parts)
        sta HP + 5
        rts

; PartCmd: A = DOS_SAVE_REU / DOS_LOAD_REU for part partIdx: SEEK to its
; place in the file, then the transfer. Z set on "00" and when all of it
; came: the Ultimate says "00" for a short one too, only its reply
; ("$ 10000 BYTES LOADED ...") tells. r0 kept (Suspend goes on after it).
PartCmd:
        pha
        lda #DOS_SEEK
        jsr Begin
        ldy partIdx
        lda partAt,y
        ldx #0
        jsr PutLong
        jsr Simple
        beq @move
        pla
        lda #1                  ; Z clear: failed
        rts
@move:  pla
        jsr Begin
        ldy partIdx
        lda partBank,y          ; REU address: bank, 0
        ldx #0
        jsr PutLong
        ldy partIdx
        lda partCount,y         ; length: banks * 64 KB
        ldx #0
        jsr PutLong
        lda r0L
        pha
        lda r0H
        pha
        lda #<reply
        sta r0L
        lda #>reply
        sta r0H
        lda #<(reply + REPLY_LEN)
        sta replyEnd
        lda #>(reply + REPLY_LEN)
        sta replyEnd+1
        lda #0                  ; (no reply: no match)
        sta reply + 1
        jsr UciReply
        php                     ; (Z: "00")
        pla
        tax
        pla
        sta r0H
        pla
        sta r0L
        txa
        pha
        plp
        bne @end
        ldy partIdx             ; the reply's digits 1 and 2: the banks
        lda partCount,y
        lsr a
        lsr a
        lsr a
        lsr a
        ldy #1
        jsr Digit
        bne @end
        ldy partIdx
        lda partCount,y
        and #$0F
        ldy #2
        jsr Digit
@zero:  bne @end                ; 3 to 6: zeros
        iny
        cpy #REPLY_LEN
        beq @end
        lda #0
        jsr Digit
        jmp @zero
@end:   rts

; Digit: Z set when the reply's character Y is the hex digit A (0-15; a
; zero in front may be a space). Destroys A, X.
Digit:  tax
        lda reply,y
        cmp #' '
        bne :+
        lda #'0'
:       cmp hexDigits,x
        rts
hexDigits:      .byte "0123456789abcdef"
REPLY_LEN       = 7             ; "$", six digits
reply:          .res REPLY_LEN

; REU bank, number of banks (the task banks, the legacy REU and the
; queue's extra banks set from HP), file offset (in 64 KB units: Parts).
.if ::MACHINE = 64
partBank:       .byte SYS_BANK, 29, HIB_RAM, 18, REU_LEGACY, SPOOL_BANK, 0
partCount:      .byte 1, 2, 1, 1, 8, 2, 0
partAt:         .byte 0, 0, 0, 0, 0, 0, 0
PARTS           = 7
.else                           ; (the last: the slots' second banks)
partBank:       .byte SYS_BANK, 29, HIB_RAM, 18, REU_LEGACY, SPOOL_BANK, 0, TASK_BANK_B
partCount:      .byte 1, 2, 1, 1, 8, 2, 0, 1
partAt:         .byte 0, 0, 0, 0, 0, 0, 0, 0
PARTS           = 8
.endif
cmd:            .byte 0
partIdx:        .byte 0
qPos:           .res 6          ; the queue's head, tail

        .endscope
