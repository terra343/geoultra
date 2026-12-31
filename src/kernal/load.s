; Loading and starting: GetFile, LdFile, LdApplic, LdDeskAcc, RstrAppl,
; StartAppl, EnterDeskTop, FirstInit, Panic, Sleep, CRC. Written from
; the HG2G2022 descriptions; behaviour details (which file types GetFile
; starts, the load options kept across the warm start, record 0 of a
; VLIR file, the deskTop version test, the sleep queue woken from
; MainLoop, Panic's message, the CRC polynomial and start value) follow
; the reassembled GEOS 2.0 kernal, mist64/geos kernal/load/*.s,
; deskacc.s, init/*.s, panic.s, process3*.s, math/crc.s, read as
; behaviour reference only. Own code; checked with tests/conformance/load.py.
;
; Desk accessories swap through REU bank DA_BANK instead of a swap file:
; the memory the accessory loads over and the saved kernal state go to
; the same addresses in that bank.

        .include "geos.inc"
        .include "shell.inc"
        .import guSafe
.if MACHINE = 128
        .import scrRight
.endif
.if MACHINE = 128
        .import CallOut
.endif
        .include "texts.inc"
        .include "hw.inc"
        .include "kcalls.inc"

        .export GetFile, LdFile, LdApplic, LdDeskAcc, RstrAppl, StartAppl
        .import HexText, textLine       ; (textnum.s, gettext.s)
        .import ptrColour, progColours
        .export EnterDeskTop, FirstInit, Panic, Sleep, CRC
        .export SleepTick, WakeSleepers, InitMachine, ExtraColours, SaveJumpTab

JT_START        = $C100         ; the GEOS 2.0 jump table
.if MACHINE = 64
JT_SIZE         = $01D7
.else
JT_SIZE         = $0201         ; (GEOS 128's entries and GetTextGate)
.endif
JT_COPY         = $1000         ; its copy in REU bank 1
        .import FindFile, ReadFile, GetFHdrInfo, CopyFString
        .import SysRAMOp, SaveState, RestoreState, InitGEOEnv
        .import JtRamOp         ; (graphics.s, on the C128 gate128.s)
        .import UseSystemFont, MainLoopCall, KeyReset, DoDlgBox, SetDevice, ovCur, Lend
        .import IrqEntry, NmiEntry, SetPattern, Rectangle, TodMode, OvlCall
        .import OvInitGEOEnv
        .export OvInitMachine, OvInitEnv
        .import taskName
        .import DaBack
        .import daDrive, ScrapFind, SpoolLd, Y2kApp, Y2kDa, y2kOn, drvAnswer, drvKeep
.if MACHINE = 64
        .import wheelsMod, OvlLoad
.endif
        .import WriteBackNow, AppGate, RefusedMsg, ownDesk, FileEngine

DA_BANK         = 18
MAX_SLEEP       = 20
IRQ_LINE        = 250

        .segment "DATA"

loadOpt:        .byte 0         ; r0L, r10L, r7 of the last load call
loadR10:        .byte 0
loadAddr:       .word 0
daStart:        .word 0
daLength:       .word 0
daPC:           .word 0
daSP:           .byte 0
dtDrive:        .byte 0
numSleep:       .byte 0
sleepLo:        .res MAX_SLEEP
sleepHi:        .res MAX_SLEEP
sleepRtnLo:     .res MAX_SLEEP
sleepRtnHi:     .res MAX_SLEEP

        .segment "IOCODE"       ; (under I/O, as in GEOS 2.0)

; GetFile: r6 = name. Starts applications and auto-exec files (LdApplic),
; runs desk accessories (LdDeskAcc), loads anything else (LdFile).
; r0L, r7, r2, r3, r10L as for those. X = error.
GetFile:
        jsr SaveArgs
        jsr ScrapFind       ; (a scrap: the store, scrap.s; then SysFindFile,
                            ; drive E: desk accessories)
        txa
        bne @end
        jsr LoadArgs
        lda #<dirEntryBuf
        sta r9L
        lda #>dirEntryBuf
        sta r9H
        lda dirEntryBuf + OFF_GFILE_TYPE
        ldx #GF_KINDS - 1       ; the type in GfType: its routine through
@kind:  cmp GfType,x            ; the stack (address - 1, rts); none of
        beq @go                 ; them: data, LdFile. (Own form, after
        dex                     ; Beta 4: docs/reference/CLEAN_ROOM.md)
        bpl @kind
        bmi LdFile
@go:    lda GfHi,x
        pha
        lda GfLo,x
        pha
@end:   rts

GfType: .byte AUTO_EXEC, APPLICATION, DESK_ACC
GF_KINDS = * - GfType
GfLo:   .byte <(LdApplic - 1), <(LdApplic - 1), <(LdDeskAcc - 1)
GfHi:   .byte >(LdApplic - 1), >(LdApplic - 1), >(LdDeskAcc - 1)

; LdFile: r9 = directory entry. Loads the file (record 0 of a VLIR file)
; at its header's load address, or at r7 when bit 0 of the last load
; options was set. X = error; r7 = end of the data.
LdFile: jsr GetFHdrInfo
        txa
        bne @end
        lda fileHeader + O_GHSTR_TYPE
        cmp #VLIR
        bne @addr
        jsr ReadBuff            ; GetFHdrInfo left r1 = the index block
        txa
        bne @end
        ldx #INV_RECORD
        lda diskBlkBuf+2
        sta r1L
        beq @end
        lda diskBlkBuf+3
        sta r1H
@addr:  lda loadOpt
        lsr
        bcc @read
        lda loadAddr
        sta r7L
        lda loadAddr+1
        sta r7H
@read:  lda #$FF
        sta r2L
        sta r2H
        jmp SpoolLd             ; (ReadFile, then a printer driver's
@end:   rts                     ; entries caught: spool.s)

; LdApplic: r9 = entry, r0L / r7 / r2 / r3 as GetFile. Loads and starts
; the application; returns only with an error or an own load address.
LdApplic:
        jsr AppGate             ; (X <> 0: refused, sysdrive.s; the GEOS
        txa                     ; 2.0 deskTop calls LdApplic directly)
        bne @end
        jsr SaveArgs
.if MACHINE = 128
        jsr ModeGate            ; (after SaveArgs: GetFHdrInfo sets r7)
        bne @fail
.endif
        lda #0                  ; (no century scan while it loads, until
        sta y2kOn               ; Y2kApp knows the program)
        jsr LdFile
        txa
        bne @fail
        jsr Y2kApp              ; a listed program: its century (issue #10)
        ldx #0                  ; (X = 0 again: LdFile's, returned below
        lda loadOpt             ; with an own load address)
        lsr
        bcs @end
        jsr LoadArgs
        lda fileHeader + O_GHST_VEC
        sta r7L
        lda fileHeader + O_GHST_VEC + 1
        sta r7H
        jmp StartAppl
@end:   rts
@fail:  ldy #0                  ; not loaded: AppGate's name for the task
        sty taskName            ; taken back (the caller that gets the error
        rts                     ; is the desktop, whose name is empty; the
                                ; user's hand test 2026-12-05: a failed start
                                ; left the desktop's task named geoPaint)

        .segment "KCODE"

.if MACHINE = 128
; ModeGate: r9 = a program's entry: X = 0 when its header lets it run on this
; screen, else INCOMPATIBLE (or the disk's error); Z as X. r1 as GetFHdrInfo.
; Flags at $60: bit 7 not in 40 columns (or not on a C128), bit 6 also in 80.
O_128_FLAGS     = $60
INCOMPATIBLE    = 14
ModeGate:
        jsr GetFHdrInfo
        txa
        bne @end
        lda fileHeader + O_128_FLAGS
        bit graphMode
        bpl @narrow
        asl a                   ; 80 columns: bit 6 set
        eor #$80
@narrow:
        and #$80
        beq @end
        ldx #INCOMPATIBLE
@end:   txa
        rts
.endif

; SaveArgs: keep r0L, r10L, r7; with bit 7 or 6 of r0L the data disk and
; file names (r2, r3) to dataDiskName and dataFileName.
SaveArgs:
        lda r7L
        sta loadAddr
        lda r7H
        sta loadAddr+1
        lda r10L
        sta loadR10
        lda r0L
        sta loadOpt
        and #$C0
        beq @end
        lda #<dataDiskName
        sta r4L
        lda #>dataDiskName
        sta r4H
        ldx #r2
        jsr @copy
        lda #<dataFileName
        sta r4L
        lda #>dataFileName
        sta r4H
        ldx #r3
@copy:  ldy #r4
        lda #16
        jmp CopyFString
@end:   rts

; LoadArgs: r10L, r0L (r7 with bit 0) back; r2 / r3 = the name buffers.
LoadArgs:
        lda loadR10
        sta r10L
        lda loadOpt
        sta r0L
        lsr
        bcc @names
        lda loadAddr
        sta r7L
        lda loadAddr+1
        sta r7H
@names: lda #<dataDiskName
        sta r2L
        lda #>dataDiskName
        sta r2H
        lda #<dataFileName
        sta r3L
        lda #>dataFileName
        sta r3H
        rts

; StartAppl: r7 = start address, r0L / r2 / r3 / r10L passed on. Warm
; start, then the application from MainLoop. Does not return.
StartAppl:
        sei
        cld
        ldx #$FF
        txs
        jsr SaveArgs
        jsr RepairJumpTab       ; (destroys r0-r3: LoadArgs sets them)
        jsr InitMachine
        jsr UseSystemFont
        jsr Lend                ; its REU from the pool (lend.s; before
        jsr LoadArgs            ; LoadArgs: it destroys r0-r3)
        jsr RomFiles
        ldx #NO_MODULE          ; the slot as empty: with the stack reset no
        stx ovCur               ; module runs any more (else the last one,
                                ; InitMachine's 100, was fetched back after
                                ; each of the program's overlay calls: two
                                ; loads per file engine call; issue #28)
.if MACHINE = 64
        lda wheelsMod           ; (none, but for a program in Wheels mode:
        jsr OvlLoad             ; wheels.s)
.endif
        lda loadAddr
        ldx loadAddr+1
        jmp MainLoopCall
NO_MODULE       = $FF           ; (overlay.s)

; Jump table repair: SaveJumpTab (cold start) keeps the jump table in REU
; bank 1; RepairJumpTab (StartAppl, EnterDeskTop) puts it back, so that a
; program that changed it (a buggy one, or one that sabotages the system
; when it finds a foreign serial number) cannot break the next ones.
; Destroy r0-r3, A, X, Y.
SaveJumpTab:
        ldy #REU_STASH
        .byte $2C               ; (skips the next ldy)
RepairJumpTab:
        ldy #REU_FETCH
        lda #<JT_START
        sta r0L
        lda #>JT_START
        sta r0H
        lda #<JT_COPY
        sta r1L
        lda #>JT_COPY
        sta r1H
        lda #<JT_SIZE
        sta r2L
        lda #>JT_SIZE
        sta r2H
        lda #1                  ; SYS_BANK
        sta r3L
        jmp JtRamOp             ; (also BitmapUp's stores back)

        .segment SEG_DLG         ; (under I/O, as in GEOS 2.0)

; LdDeskAcc: r9 = entry, r10L passed on. Saves what the accessory loads
; over and the kernal state to REU bank DA_BANK, runs it; returns when it
; calls RstrAppl. X = error.
        PORT128 "LdDeskAcc: as LdApplic; desk accessories up to 24 KB"
LdDeskAcc:
        lda r10L
        sta loadR10
.if MACHINE = 64
        jsr GetFHdrInfo
        txa
.else
        jsr ModeGate            ; (that, and its flags)
.endif
        bne @end
        lda r1L                 ; data start
        pha
        lda r1H
        pha
        lda fileHeader + O_GHST_ADDR
        sta daStart
        lda fileHeader + O_GHST_ADDR + 1
        sta daStart+1
        sec
        lda fileHeader + O_GHEND_ADDR
        sbc daStart
        sta daLength
        lda fileHeader + O_GHEND_ADDR + 1
        sbc daStart+1
        sta daLength+1
        ldy #REU_STASH
        jsr SwapArea
        jsr SaveState
        ldy #REU_STASH
        jsr SwapState
        pla
        sta r1H
        pla
        sta r1L
        pla                     ; return address of the caller
        sta daPC
        pla
        sta daPC+1
        tsx
        stx daSP
        lda daStart
        sta r7L
        lda daStart+1
        sta r7H
        lda #$FF
        sta r2L
        sta r2H
        jsr ReadFile
        txa
        bne RstrAppl
        lda drvAnswer           ; no drive letters of the program's in the
        sta drvKeep             ; accessory's file boxes (issue #62;
        lda #0                  ; back in RstrAppl)
        sta drvAnswer
        sta daDrive             ; (left by one that ended in EnterDeskTop)
        jsr Y2kDa               ; a known version's century (issue #10), and
                                ; letters of its own (docfold.s DaDrives)
        jsr UseSystemFont
        jsr InitEnv
        lda loadR10
        sta r10L
        lda fileHeader + O_GHST_VEC
        ldx fileHeader + O_GHST_VEC + 1
        jmp MainLoopCall
@end:   rts

; RstrAppl: back from a desk accessory to the application, as it was
; before LdDeskAcc (X = 0 to the caller). Does not return.
RstrAppl:
        jsr DaBack              ; the program's drive letters and drive again
        ldy #REU_FETCH
        jsr SwapArea
        ldy #REU_FETCH
        jsr SwapState
        jsr RestoreState
        ldx daSP
        txs
        lda daPC+1
        pha
        lda daPC
        pha
        ldx #0
        rts

; SwapArea / SwapState: Y = REU command; the accessory's area / the
; saved kernal state between memory and the same addresses in DA_BANK.
SwapArea:
        lda daStart
        sta r0L
        lda daStart+1
        sta r0H
        lda daLength
        sta r2L
        lda daLength+1
        sta r2H
        jmp Swap
SwapState:
        lda #<dlgBoxRamBuf
        sta r0L
        lda #>dlgBoxRamBuf
        sta r0H
        lda #<TOT_SRAM_SAVED
        sta r2L
        lda #>TOT_SRAM_SAVED
        sta r2H
Swap:   lda r0L
        sta r1L
        lda r0H
        sta r1H
        lda #DA_BANK
        sta r3L
        jmp SysRAMOp

        .segment "KCODE"

; RomFiles: the ROM's KERNAL has no file open, no byte waiting for the serial
; bus (C3PO, $94), takes its input from the keyboard and prints on the
; screen, as GEOS 2.0 leaves it: our desktop's own variables lie there, and
; GeoDOS 64's OPEN failed or waited for ever. Destroys A, X.
.if MACHINE = 64
        .segment "CODE"         ; (each machine: where there is room)
.endif
RomFiles:
        lda #0
        ldx #ROM_ZP_SIZE - 1
@zp:    sta ROM_ZP,x
        dex
        bpl @zp
        lda #3
        sta ROM_DFLTO
        rts
        .segment "KCODE"

; InitMachine: hardware and GEOS variables to the warm-start state;
; InitEnv: only the GEOS environment part. Their work in module 100
; (entries 9 and 12, OvInitMachine and OvInitEnv below: moved out of
; resident code 2026-11-25 for room; never called with the ROM in or from
; the interrupt). Destroy A, X, Y, r0-r2.
InitMachine:
        jsr OvlCall
        .byte 100, 9
InitEnv:
        jsr OvlCall
        .byte 100, 12

        .segment "CODE"

; ExtraColours: the colour bytes after the colour matrix ($8FE8-$8FF0)
; that the deskTop and the pad colour manager read, with GEOS 2.0's
; start values (measured).
        PORT128 "colour matrix ($8C00): VDC attributes in 80 columns"
ExtraColours:
        ldx #7
        lda #$BB
@pad:   sta COLOR_MATRIX + $3E8,x
        dex
        bpl @pad
        lda #$BF
        sta COLOR_MATRIX + $3F0
        rts

        .segment "CODE"

; Sleep: r0 = frames. Returns to the caller's caller now; the caller
; continues after its jsr Sleep from MainLoop when the time is up. With
; MAX_SLEEP sleepers already waiting the caller simply continues. Destroys
; A, X, Y. Own design (clean-room rewrite, 2026-11-20): the entry is
; filled first and then made visible to SleepTick by one inc (a single
; instruction, so the interrupt never sees half an entry); the caller's
; return address is read off the stack, then dropped.
Sleep:  ldy numSleep
        cpy #MAX_SLEEP
        bcs @full
        tsx                     ; the caller's return address: $0101,x/$0102,x
        lda $0102,x
        sta sleepRtnHi,y
        lda $0101,x
        sta sleepRtnLo,y
        lda r0H
        sta sleepHi,y
        lda r0L
        sta sleepLo,y
        inc numSleep            ; (now SleepTick counts it down)
        pla                     ; the caller's return address dropped:
        pla                     ; back to the caller's caller
@full:  rts

; SleepTick (interrupt level): count the sleepers down.
SleepTick:
        ldx numSleep
        beq @end
@each:  dex
        bmi @end
        lda sleepLo,x
        ora sleepHi,x
        beq @each
        lda sleepLo,x
        bne @low
        dec sleepHi,x
@low:   dec sleepLo,x
        jmp @each
@end:   rts

; WakeSleepers (MainLoop): continue every sleeper whose time is up.
WakeSleepers:
        ldx numSleep
@each:  dex
        bmi @end
        lda sleepLo,x
        ora sleepHi,x
        bne @each
        lda sleepRtnLo,x        ; the jsr's return address + 1
        clc
        adc #1
        sta r0L
        lda sleepRtnHi,x
        adc #0
        sta r0H
        txa
        pha
        php                     ; remove the entry
        sei
@close: inx
        cpx numSleep
        beq @closed
        lda sleepLo,x
        sta sleepLo-1,x
        lda sleepHi,x
        sta sleepHi-1,x
        lda sleepRtnLo,x
        sta sleepRtnLo-1,x
        lda sleepRtnHi,x
        sta sleepRtnHi-1,x
        jmp @close
@closed:
        dec numSleep
        plp
        jsr @call
        pla
        tax
        jmp @each
@call:  CALLOUT r0
@end:   rts

; --- Overlay module 0 stubs (src/kernal/overlay.s) -----------------------

        .segment "CODE"

EnterDeskTop:
        jsr OvlCall
        .byte 0, 0
FirstInit:
        jsr OvlCall
        .byte 0, 3
CRC:    jsr OvlCall
        .byte 0, 9

; Panic (BRKVector): the BRK address + 2 on the stack (taken here, before
; the overlay call adds its own frame); the message is in the overlay.
Panic:  pla
        sec
        sbc #2
        sta r0L
        pla
        sbc #0
        sta r0H
        jsr OvlCall
        .byte 0, 6

; --- Overlay module 0: run in the slot at $9D80 ---------------------------

        .segment "OVL0"

        jmp OvEnterDeskTop      ; entry 0
        jmp OvFirstInit         ; entry 3
        jmp PanicMsg            ; entry 6
        jmp OvCRC               ; entry 9

; FirstInit: InitMachine plus the cold-start colours. Destroys A, X, Y,
; r0-r2. (The 1351 driver does not use the mouse speed variables.)
OvFirstInit:
        sei
        cld
        jsr InitMachine
        lda #<EnterDeskTop
        sta EnterDeskTopVec+1
        lda #>EnterDeskTop
        sta EnterDeskTopVec+2
        lda progColours         ; the programs' colours (info.s: dark grey
        sta screencolors        ; on light grey unless the desktop's theme
                                ; says programs=)
        ldx #0
@col:   sta COLOR_MATRIX,x
        sta COLOR_MATRIX+$100,x
        sta COLOR_MATRIX+$200,x
        sta COLOR_MATRIX+$2E8,x
        inx
        bne @col
        jsr ExtraColours
        lda #RAM_IO
        sta CPU_PORT
        lda ptrColour           ; the pointer and the prompt in the user's
        sta vicSpr0Color        ; pointer colour (info.s; blue unless
                                ; [system] pointercolour=), border black
        sta vicSpr0Color+1
        lda #0
        sta vicBorder
        lda #RAM_ALL
        sta CPU_PORT
        rts

AutoNext:
        jsr OvlCall
        .byte 92, 3
EnterDeskTopVec = $C22C         ; the jump table entry (jmp EnterDeskTop)
FE_RUNSYS       = 22            ; (engine.inc: an application from drive E)
APP_RAM         = $0400

; EnterDeskTop: warm start and load the desktop ("DESK TOP", version 1.5
; or higher) from the current drive, else from the others; asks for it
; while none is found. Does not return.
OvEnterDeskTop:
        sei
        cld
        ldx #$FF
        txs
        jsr WriteBackNow        ; changed drives to their images first
        jsr DrvBack             ; drive B swapped back (drvswap.s)
        jsr RepairJumpTab
        jsr InitMachine
        jsr Background
        jsr RefusedMsg          ; an application refused: why (sysdrive.s)
        lda #0                  ; (the task's name: the desktop's, task.s)
        sta taskName
        jsr AutoNext            ; the cold start's auto-execs: the next one
                                ; (no return while one starts; module 92)
        lda guSafe              ; start=gush, and the desktop not asked for
        and #SHELL_ON           ; (#81): gush; back when it cannot start
        beq @desk
        ldx #GUSH_LEN
@gush:  lda gushName,x
        sta APP_RAM,x
        dex
        bpl @gush
        jsr RunSys
@desk:  bit ownDesk             ; GeoUltra's desktop (sysdrive.s ownDesk)
        bpl @old                ; from drive E (FE_RUNSYS); back only
        ldx #OWN_LEN            ; when it cannot start: then GEOS 2.0's
@name:  lda ownName,x           ; deskTop of the boot disk as a last
        sta APP_RAM,x           ; resort (no option any more)
        dex
        bpl @name
        jsr RunSys
@old:   lda curDrive
        sta dtDrive
@try:   lda dtDrive             ; the current drive first, then 8-11
        jsr TryDesk
        ldy #8
@other: tya
        pha
        cmp dtDrive
        beq @next
        ldx driveType-8,y
        beq @next
        jsr TryDesk
@next:  pla
        tay
        iny
        cpy #12
        bne @other
        jsr BoxColours
        lda #<deskDlg
        sta r0L
        lda #>deskDlg
        sta r0H
        jsr DoDlgBox
        jmp @try

; RunSys: the program at APP_RAM started from drive E; back only with an
; error. (The name is in application memory: this module's bytes are gone
; once the engine's modules use the slot, and the area is free here: a new
; program is about to load.)
RunSys: lda #<APP_RAM
        sta r0L
        lda #>APP_RAM
        sta r0H
        lda #FE_RUNSYS
        jmp FileEngine

; DrvBack: drive B and a document's drive swapped back when a program
; started with a document ran with them swapped (module 118).
DrvBack:
        jsr OvlCall
        .byte 118, 3

; TryDesk: A = drive. Starts the desktop on it if there is one; returns
; otherwise.
TryDesk:
        jsr SetDevice
        jsr OpenDisk
        txa
        bne @end
        sta r0L
        lda #<deskName
        sta r6L
        lda #>deskName
        sta r6H
        jsr FindFile
        txa
        bne @end
        lda #<dirEntryBuf
        sta r9L
        lda #>dirEntryBuf
        sta r9H
        jsr GetFHdrInfo
        txa
        bne @end
        lda fileHeader + O_GHFNAME + 13 ; "V1.5" or higher
        cmp #'1'
        bcc @end
        bne @load
        lda fileHeader + O_GHFNAME + 15
        cmp #'5'
        bcc @end
@load:  lda #0
        sta r0L
        jsr SaveArgs
        jmp LdApplic
@end:   rts

; Background: the screen in the desktop pattern.
Background:
        lda #2
        jsr SetPattern
        lda #0
        sta r2L
        sta r3L
        sta r3H
        lda #SC_PIX_HEIGHT - 1
        sta r2H
        lda SCR_RIGHT
        sta r4L
        lda SCR_RIGHT_HI
        sta r4H
        jmp Rectangle

deskName:
        .byte "DESK TOP", 0
gushName:
        .byte "gush", 0
GUSH_LEN        = * - gushName - 1
ownName:
        .byte "GeoUltra Desktop", 0
OWN_LEN         = * - ownName - 1
deskDlg:
        .byte DEF_DB_POS | 1
        .byte DBTXTSTR, TXT_LN_X, TXT_LN_1_Y + 6
        .word TX_BASE + T_DESK_1
        .byte DBTXTSTR, TXT_LN_X, TXT_LN_2_Y + 6
        .word TX_BASE + T_DESK_2
        .byte OK, DBI_X_2, DBI_Y_2
        .byte 0

; PanicMsg: r0 = the address of the BRK. Shows "System error near
; $xxxx"; OK goes to the desktop. The BRK may have come with the I/O
; area mapped; GetText lies under it.
PanicMsg:
        lda #RAM_ALL
        sta CPU_PORT
        lda #<T_PANIC
        ldx #>T_PANIC
        jsr HexText             ; (textnum.s)
        jsr BoxColours
        lda #<panicDlg
        sta r0L
        lda #>panicDlg
        sta r0H
        jsr DoDlgBox
        jmp EnterDeskTop

; BoxColours: the colour cells under the box in the programs' colours
; (dlgcolour.inc, in module 129 for room; the user's hand test of Beta
; 2, issue #18: the desktop's headings showed through the System error
; box). Not given back: both boxes end in EnterDeskTop or a new start.
; Destroys A, X, Y, r1.
BoxColours:
        jsr OvlCall
        .byte 129, 3

panicDlg:
        .byte DEF_DB_POS | 1
        .byte DBTXTSTR, TXT_LN_X, TXT_LN_1_Y + 6
        .word textLine          ; (HexText)
        .byte OK, DBI_X_2, DBI_Y_2
        .byte 0

; CRC: CRC-16 (polynomial $1021, start $FFFF, high bit first) of r1 bytes
; from r0 in r2 (at least one byte: r1 is counted down after each, as
; HG2G's CRC). Destroys A, X, Y, r0, r1. Own design (clean-room rewrite,
; 2026-11-20): the byte-at-a-time form of the checksum (each byte xored
; into the high half, then eight shifts), not the bit-serial one.
OvCRC:  lda #$FF
        sta r2L
        sta r2H
@byte:  ldy #0
        lda (r0),y              ; the byte into the high half
        eor r2H
        sta r2H
        ldx #8
@shift: asl r2L                 ; one shift; the polynomial when a 1 left
        rol r2H
        bcc @nopoly
        lda r2H
        eor #>$1021
        sta r2H
        lda r2L
        eor #<$1021
        sta r2L
@nopoly:
        dex
        bne @shift
        inc r0L                 ; the next byte
        bne @left
        inc r0H
@left:  lda r1L                 ; r1 - 1; on while not 0
        bne @dec
        dec r1H
@dec:   dec r1L
        lda r1L
        ora r1H
        bne @byte
        rts

; Module 100 is dialog.s's (its entry table first: dialog.o links before
; load.o, the Makefile's alphabetical wildcard); this part follows it.
        .segment "OVL100"
; OvInitMachine (module 100, entry 9: InitMachine; OvInitEnv entry 12):
; hardware and GEOS variables to the warm-start state (VIC,
; CIAs, keyboard, vectors, environment; mouse off until the application
; starts it). Destroys A, X, Y, r0-r2.
        PORT128 "InitMachine: 2 MHz in 80 columns"
OvInitMachine:
        lda #RAM_IO
        sta CPU_PORT
        lda #$7F                ; no CIA interrupts
        sta cia1Icr
        sta cia2Icr
        lda cia1Icr
        lda cia2Icr
        lda cia2DdrA            ; VIC-II bank 2
        ora #$03
        sta cia2DdrA
        lda cia2PortA
        and #$FC
        ora #$01
        sta cia2PortA
        lda #$3B                ; bitmap mode, raster IRQ in the lower border
.if MACHINE = 128
        bit graphMode           ; (80 columns: the VIC-II's picture stays off)
        bpl :+
        lda #$2B
:
.endif
        sta vicCtrl1
        lda #$08
        sta vicCtrl2
        lda #$38
        sta vicMemPtr
        lda #IRQ_LINE
        sta vicRaster
        lda #$01
        sta vicIrqMask
        sta vicIrq
        lda #0
        sta vicSprMulti
        sta $D017
        sta $D01D
        sta $D01B               ; sprite priority
        ldx #$10                ; sprite positions and their x bit 8
@spr:   sta $D000,x
        dex
        bpl @spr
        lda #$01                ; only sprite 0 (the mouse pointer) on, as
        sta vicSprEnable        ; GEOS 2.0's VIC table (mist64/geos
                                ; kernal/hw1a.s, behaviour only): geoWrite
                                ; left its sprite 6 over the deskTop
        lda #<IrqEntry
        sta $FFFE
        lda #>IrqEntry
        sta $FFFF
        lda #<NmiEntry
        sta $FFFA
        lda #>NmiEntry
        sta $FFFB
        jsr TodMode
        lda #RAM_ALL
        sta CPU_PORT
.if MACHINE = 128
        .import FarToB0, B0_Restore
        jsr @show               ; (the VDC's registers: VDC Solitaire, VDC Tet
.endif                          ; and MahJong VDC leave some changed)
        jsr KeyReset
.if MACHINE = 128
        lda #1                  ; as GEOS 128 leaves them after its start: the
        sta ROM_BA              ; KERNAL's LOAD and SAVE in the program's block,
        lda #0                  ; a file's name in block 0 (a program with its
        sta ROM_FNBANK          ; name in block 1 sets that one itself)
.endif
        lda #0
        sta numSleep
.if MACHINE = 128
        beq OvInitEnv           ; (always)
@show:  jsr FarToB0
        .addr B0_Restore - 1
.endif
OvInitEnv:
        jsr OvInitGEOEnv        ; (in this module: dialog.s)
        lda #0                  ; as GEOS 2.0: the application turns the
        sta mouseOn             ; mouse on (menus, icons)
        lda #<mousePicData
        sta msePicPtr
        lda #>mousePicData
        sta msePicPtr+1
.if MACHINE = 128
        .import glassTill       ; (an hourglass the last program left:
        lda #1                  ; its end at MainLoop, irq.s Sprites80)
        sta glassTill
        .import boxState        ; (ENTER and ESC: irq.s BoxKey)
        lda #0
        sta boxState
.endif
        lda #<Panic
        sta BRKVector
        lda #>Panic
        sta BRKVector+1
        ldx #7                  ; sprite n picture at SPRITE_PICS + 64 n
@spr:   txa
        clc
        adc #(SPRITE_PICS - $8000) / 64
        sta COLOR_MATRIX + $3F8,x
        dex
        bpl @spr
        rts
