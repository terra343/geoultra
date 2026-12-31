; Information block at $C000 and the trap for unimplemented jump table
; entries.

        .include "geos.inc"
        .include "hw.inc"
        .include "reumap.inc"

        .import ExtTable, drvFlags
        .export Trap, sysFlgCopy, BootGEOS, basicBuf, guMouse2, ptrColour
        .export progColours, guClockFresh, guPrnFast, guHibOld, guSafe, guTaskBack
        .export nationality             ; (mount.s: charset=de, #32)
        .export guNoHome, guLang, guDates, guDecimal, guHours, driveLimit
        .import GetNextChar
        .export NextCharGate
.if MACHINE = 64
        .import GetText
.else
        .import GetTextGate, VecGate, OpenRecordFile, OpenFound
        .export OpenGate
GetText         = GetTextGate           ; (the jump table's last entry)
.endif

        .segment "INFO"
        .org $C000                      ; fixed addresses in this block

BootGEOS:       jmp Reboot              ; $C000: back from BASIC (RESTORE too)
ResetHandle:    jmp Reboot              ; $C003: the cold start is not resident
bootName:       .byte "GEOS BOOT"       ; $C006, what applications test
        .export version
version:        .byte $20               ; $C00F: GEOS 2.0 interface
nationality:    .byte 0                 ; $C010: English
sysVersion:     .byte 0                 ; $C011
sysFlgCopy:     .byte 0                 ; $C012
.if MACHINE = 64
c128Flag:       .byte 0                 ; $C013: C64
.else
c128Flag:       .byte $80               ; $C013: C128
.endif
                .res 4, 0
dateCopy:       .res 3                  ; $C018: year, month, day

; Reboot: GeoUltra again from the cartridge (its boot ROM copies the
; system from ROM to the REU and starts it; mounted REU drives stay).
Reboot: sei
.if MACHINE = 64
        lda #ROM_ALL
        sta CPU_PORT
        lda #MB_ON8K
        sta mbCtrl
        jmp ($8000)                     ; the cartridge's cold start
.else
        lda #RAM_ALL
        sta CPU_PORT
        jmp CartStart
.endif

basicBuf:       .res 59                 ; ToBASIC: command, saved bytes,
                                        ; a staged program (tobasic.s)
.if MACHINE = 128
; OpenGate: the jump table's OpenRecordFile on the C128, in place of the
; `jsr IoGate` the others have. geoPublish 1.0 adds 14 to the address in the
; table ($C275), calls it and takes the 14 off again: on GEOS 2.0's kernal,
; and on our C64's (vlir.s), that skips the search for the file, whose entry
; it has put in dirEntryBuf itself (r5, r1). So 14 bytes on the same must
; begin here. Here, as this page is there in every configuration.
OpenGate:       jsr VecGate
                jmp OpenRecordFile
                .res OPEN_FOUND - (* - OpenGate), 0
                jsr VecGate
                jmp OpenFound
.endif
; NextCharGate: the jump table's GetNextChar. geoBASIC 1.0 takes the address
; at the entry's target + 5 for a routine (GetNextChar, keyboard.s) and the
; one at + 3 in that for the key queue's first variable, and writes there: so
; the `jmp` must be 4 bytes from here (its code read for this, 2026-12-27).
NextCharGate:
.if MACHINE = 64
                .res 4, $EA             ; nop
.else
                jsr VecGate
                nop
.endif
                jmp GetNextChar
                .assert * - NextCharGate = 7, error, "NextCharGate: geoBASIC's jmp at + 4"
.if MACHINE = 64
                .res $C0E0 - *, 0
.else                                   ; (between them INFOCODE: machine.inc
                .reloc                  ; SEG_INFO; the linker keeps $C0E0)
                .segment "INFOSIG"
                .org $C0E0
.endif
guSignature:    .byte "GU"              ; $C0E0: GeoUltra present
guVersion:      .byte VERSION_MAJOR, VERSION_MINOR
                                        ; $C0E2: major, minor (the Makefile)
guExtTable:     .word ExtTable          ; $C0E4: extension jump table (folders.s)
guMouse2:       .byte $80               ; $C0E6: the right mouse button (the 1351
                                        ; driver): bit 7 clear while held, bit 6
                                        ; set at each press (the reader clears it);
                                        ; bit 2, 3: the wheel clicked up, down
                                        ; (MainLoop takes it: WheelCheck)
guDrvFlags:     .word drvFlags          ; $C0E7: drives A-D's flags (drvflags.inc;
                                        ; the desktop's write-back warning)
guNoHome:       .byte 0                 ; $C0E9: 1 when a device was there but no
                                        ; GEOULTRA folder (mount.s FindHome): the
                                        ; desktop asks to make one (note.s)
driveLimit:     .byte REU_LEGACY + 1    ; $C0EA: a drive's REU banks end below
                                        ; this - 1 (spool.s Init: legacyFirst
                                        ; + 1, reu=); gush's free reads it
guText:         .word GetText           ; $C0EB: a text by its number (gettext.s)
guLang:         .byte REU_TEXTS         ; $C0ED: the bank of the language's texts
                                        ; ([system] language=; mount.s)
guDates:        .byte 0                 ; $C0EE: how dates are shown (dates=):
                                        ; 0 12 Nov 1986, 1 12.11.1986,
                                        ; 2 1986-11-12, 3 11/12/1986
guDecimal:      .byte '.'               ; $C0EF: the sign in 1.5 (decimal=)
guHours:        .byte 0                 ; $C0F0: how times are shown (hours=):
                                        ; 0 21:42, $80 9:42 pm
                .res $C0F1 - *, 0
trapAddress:    .word 0                 ; $C0F1: entry hit by Trap
ptrColour:      .byte 6                 ; $C0F3: the pointer's colour (blue;
                                        ; pointer.s sets it, load.s's module 0
                                        ; gives it at each program's start)
progColours:    .byte $BF               ; $C0F4: programs' colours (ink << 4 |
                                        ; paper; FirstInit gives them; the
                                        ; desktop's theme, programs=, sets it)
guBuild:        .byte VERSION_PATCH     ; $C0F5: the patch number, then the
                .byte BUILD_YEAR, BUILD_MONTH, BUILD_DAY, BUILD_HOUR, BUILD_MINUTE
                                        ; build's time stamp (the year from
                                        ; 2000; the Makefile): GeoUltra info
guClockFresh:   .byte 0                 ; $C0FB: 1 when the cold start took
                                        ; the time from the Ultimate's clock
                                        ; (hibernate.s RtcClock) and nothing
                                        ; set it since (FE_SETTIME clears it):
                                        ; the desktop then adds SETTINGS.INI's
                                        ; [time] adjust= (the user, 2026-11-13)
guPrnFast:      .byte 0                 ; $C0FC: bit 7: GeoUltra's printer
                                        ; drivers (src/printer/prnserial.inc)
                                        ; send at the faster bus timing the
                                        ; Ultimate's printer takes ([print]
                                        ; fastbus=on, mount.s module 121;
                                        ; the user, 2026-11-19)
guHibOld:       .byte 0                 ; $C0FD: bit 7: a hibernated session
                                        ; of another build was set aside as
                                        ; HIBERNAT.OLD at this start
                                        ; (hibresume.s); the desktop says so
                                        ; once and clears it (issue #24)
guSafe:         .byte 0                 ; $C0FE: bit 7: a safe start (CTRL
                                        ; held at the cold start, module 139:
                                        ; defaults for this session); bit 6:
                                        ; the desktop said so (note.s); then
                                        ; #81 (shell.inc SHELL_*; a task
                                        ; has its own): bit 5 start=gush, bit
                                        ; 4 EnterDeskTop starts gush, bit 3
                                        ; gush ran since the cold start
guTaskBack:     .byte 0                 ; $C0FF: $80 set when a task switch
                                        ; comes back to this task (module 169,
                                        ; Resync): drives may be others now;
                                        ; the desktop looks and clears it
        .assert * <= $C100, error, "info.s: the information block reaches the jump table"
        .reloc

        .segment "CODE"

; Unimplemented jump table entry: each one is `jsr Trap`. Stores the
; entry's address at trapAddress and cycles the border colour forever.
Trap:   sei
        pla
        sec
        sbc #2
        sta trapAddress
        pla
        sbc #0
        sta trapAddress+1
        lda #RAM_IO
        sta CPU_PORT
@loop:  inc vicBorder
        jmp @loop

.if MACHINE = 128
        .segment "IOCODE"
; CartStart (Reboot): the cartridge's cold start, whatever ROM bank is
; selected (boot128.s: each has the way to bank 0), through the stack page,
; which is the same in every configuration.
CART_STUB       = $0100
CartStart:
        ldx #cartStubEnd - cartStub - 1
@copy:  lda cartStub,x
        sta CART_STUB,x
        dex
        bpl @copy
        jmp CART_STUB
cartStub:
        lda #MMU_CART
        sta mmuConfig
        jmp $8000
cartStubEnd:
.endif
