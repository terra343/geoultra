; Cold start: hardware, screen, mouse pointer, IRQ, then EnterDeskTop
; (GeoUltra's desktop; gush with start=gush). Runs
; once from $4E80 (segment INIT, loaded by the boot ROM; applications
; overwrite it later), so cold-start-only code costs no kernal space.

        .include "geos.inc"
        .include "shell.inc"
.if MACHINE = 128
        .import scrRight
.endif
.if MACHINE = 128
        .include "vdc.inc"      ; (hw.inc in it)
.else
        .include "hw.inc"
.endif

        .import InterruptMain, DefMouseVector, DefFaultVector
        .import pointerPic, UseSystemFont, RecoverRectangle
        .import sysFlgCopy, DiskInit, ClockInit
        .import SafeStart
        .include "startpic.inc"
        .import MountAll, SerialFromDisk, TurboInit, SaveJumpTab, HibResumeOvl, RtcClockOvl
        .import autoIdx, OvlCall, nationality
        .import PointerInit
        .import SysRAMOp, LEND_TABLE
        .importzp LEND_LEN
        .export ColdStart, StartState, StartSay, StartClear
        .import startGush, FileEngine, guSafe
.if MACHINE = 128
        .import KcSetup
.endif

DEFAULT_COLORS  = $BF             ; dark grey pixels on light grey
DEFAULT_BORDER  = $0F             ; light grey
POINTER_COLOR   = $06             ; blue
IRQ_LINE        = 250             ; lower border
EnterDeskTop    = $C22C           ; GEOS jump table

        .segment "INIT"

; ColdStart: A = START_MARK, Y = START_MARK2: the boot ROM's picture is on
; the screen (X: bit 6, C128, in colour); it stays until the desktop comes.
ColdStart:                      ; $4E80: the boot ROM jumps here
        .assert ColdStart = $4E80, lderror, "ColdStart must start INIT"
        sei
        cld
        cmp #START_MARK
        bne :+
        cpy #START_MARK2
        bne :+
        txa
        ora #PIC_ON
        sta StartState
:       ldx #$FF
        txs
        lda #RAM_IO
        sta CPU_PORT
        lda #$7F                ; no CIA interrupts
        sta cia1Icr
        sta cia2Icr
        lda cia1Icr
        lda cia2Icr

.if MACHINE = 64
; The C64's KERNAL as GEOS 2.0 leaves it, which starts from BASIC: programs
; call its OPEN, CHKIN or LISTEN themselves. The boot loader's code lies in
; pages 2 and 3, so these are cleared (among them ENABL, $02A1: LISTEN
; waits in $F0A4 until it is 0, #32) and the vectors $0314-$0333 come from
; the ROM's table (not by its RESTOR, which writes to the RAM below the ROM
; too). Its zero page: StartAppl (load.s).
        ldx #0
        txa
@low:   sta $0200,x
        sta $0300,x
        inx
        bne @low
        ldx #ROM_IO
        stx CPU_PORT
        ldx #$1F
@vec:   lda ROM_VECTORS,x
        sta IRQ_VECTOR,x
        dex
        bpl @vec
        lda #RAM_IO
        sta CPU_PORT
.else                           ; the C128's: kcall128.s, in block 0's page 2
        lda #%01000101          ; mmuRam: 4 KB common at the bottom
        sta mmuRam
        jsr KcSetup
        lda #%01000000
        sta mmuRam
.endif

        lda #0                  ; clear r0-r15, kernal zero page, a2-a9
        ldx #$7D
@zp:    sta $02,x
        dex
        bpl @zp
        tax                     ; clear the variables $8400-$88FF
@vars:  sta $8400,x
        sta $8500,x
        sta $8600,x
        sta $8700,x
        sta $8800,x
        inx
        bne @vars

        lda cia2DdrA            ; VIC-II bank 2 ($8000-$BFFF)
        ora #$03
        sta cia2DdrA
        lda cia2PortA
        and #$FC
        ora #$01
        sta cia2PortA
        lda #$3B                ; bitmap mode, 25 rows, display on
        sta vicCtrl1
        lda #$08                ; hires, 40 columns
        sta vicCtrl2
        lda #$38                ; colour matrix $8C00, bitmap $A000
        sta vicMemPtr
        lda #DEFAULT_BORDER
        sta vicBorder
        lda #DEFAULT_COLORS
        sta screencolors

        ldx #62                 ; mouse pointer: sprite 0 from $8A00,
@spr:   lda pointerPic,x        ; and mousePicData, where MainLoop takes
        sta SPRITE_PICS,x       ; it from (irq.s PtrPic)
        sta mousePicData,x
        dex
        bpl @spr
        lda #(SPRITE_PICS - $8000) / 64
        sta COLOR_MATRIX + $3F8
        lda #POINTER_COLOR
        sta vicSpr0Color
        lda #0
        sta vicSprMulti
        ldx #7                  ; sprite n picture at SPRITE_PICS + n * 64
@sprp:  txa
        clc
        adc #(SPRITE_PICS - $8000) / 64
        sta COLOR_MATRIX + $3F8,x
        dex
        bpl @sprp
        lda #$01
        sta vicSprEnable

.if MACHINE = 128
        lda #RAM_ALL            ; the display key's screen (after the VIC-II's
        sta CPU_PORT            ; registers: it blanks the VIC-II in 80 columns)
        lda #VDC_POLAR          ; (GEOS 128's own: vdc.inc)
        sta scr80polar
        lda #MONO_COLORS
        sta scr80colors
        lda StartState
        jsr StartScreen
        lda #RAM_IO
        sta CPU_PORT
.endif
        lda #0                  ; mouse limits: the whole screen
        sta mouseTop
        sta mouseLeft
        sta mouseLeft+1
        lda #SC_PIX_HEIGHT - 1
        sta mouseBottom
        lda SCR_RIGHT
        sta mouseRight
        lda SCR_RIGHT_HI
        sta mouseRight+1
        jsr InitMouse
        lda #MOUSEON_BIT
        sta mouseOn

        lda #<InterruptMain
        sta intTopVector
        lda #>InterruptMain
        sta intTopVector+1
        lda #<DefMouseVector
        sta mouseVector
        lda #>DefMouseVector
        sta mouseVector+1
        lda #<DefFaultVector
        sta mouseFaultVec
        lda #>DefFaultVector
        sta mouseFaultVec+1
        lda #<RecoverRectangle  ; defaults from HG2G2022 chapter 14
        sta RecoverVector
        lda #>RecoverRectangle
        sta RecoverVector+1
        lda #8                  ; applications see 512 KB of REU (legacy view)
        sta ramExpSize
        lda #$80                ; MoveData by REU DMA
        sta sysRAMFlg
        sta sysFlgCopy
        lda #SELECTION_DELAY
        sta selectionFlash
        lda #ST_FLASH
        sta iconSelFlag

        lda #ST_WR_FORE | ST_WR_BACK
        sta dispBufferOn
        jsr StartBegin          ; (no picture: the empty screen now)

        lda #IRQ_LINE           ; raster IRQ once per frame
        sta vicRaster
        lda vicCtrl1
        and #$7F
        sta vicCtrl1
        lda #$01
        sta vicIrqMask
        sta vicIrq
        jsr ClockInit
        jsr MountAll            ; images from MOUNTS.INI (Ultimate only)
        jsr SafeStart           ; CTRL held: the defaults (module 139)
        jsr TurboInit           ; the U64 at full speed
        jsr LendClear           ; (before a resume, which brings its own)
        jsr HibResumeOvl        ; a hibernated session: resumed (no return)
        jsr LendClear           ; (again: a broken file's bank 1 may be in)
        jsr RtcClockOvl         ; the date and time from the Ultimate
        jsr PointerInit         ; SETTINGS.INI's pointer design (mount.s)
        lda #RAM_ALL            ; from here on the font under I/O is visible
        sta CPU_PORT
        PORT128 "cold start: rightMargin and mouseRight 639 in 80 columns"
        lda #0                  ; text: whole screen, plain style
        sta windowTop
        sta leftMargin
        sta leftMargin+1
        sta currentMode
        lda #SC_PIX_HEIGHT - 1
        sta windowBottom
        lda SCR_RIGHT
        sta rightMargin
        lda SCR_RIGHT_HI
        sta rightMargin+1
        jsr UseSystemFont
        jsr DiskInit            ; drives from the REU mount table
        lda nationality         ; charset=de (read by DiskInit): the German
        beq :+                  ; keyboard (locale.s; #32)
        jsr LocaleGerman
:       jsr LangFont            ; the letters of GeoUltra's language
        jsr SerialFromDisk      ; the user's GEOS serial, when a boot disk is in
        jsr SaveJumpTab         ; the copy that StartAppl/EnterDeskTop restore
        cli
        lda #STEP_CLOCK
        jsr StartSay
        lda #0                  ; SETTINGS.INI [time] ntp=: the clocks from
        sta r0L                 ; that server (FE_NTP; without one the Ultimate's,
        sta r0H                 ; errors left: the Ultimate's clock stays)
        lda #FE_NTP
        jsr FileEngine
        jsr TaskInit            ; (task.s: this the only task)
        jsr StartEnd            ; the picture's end
        jsr AutoStart           ; SETTINGS.INI autoexec=: run first, then the
        bit startGush           ; desktop (module 92; EnterDeskTop goes on
        bpl @loop               ; with them); start=gush: gush instead of
        lda guSafe              ; the desktop, now and after a program
        ora #SHELL_SET | SHELL_ON ; (#81; load.s; after AutoStart, which
        sta guSafe              ; takes guSafe as "SHIFT held")
@loop:  jmp EnterDeskTop          ; (no return)

StartState:     .byte 0         ; the start picture (startpic.inc, PIC_*)

StartSay:                       ; (startpic.s, module 119: these four)
        jsr OvlCall
        .byte MOD_START, START_SAY
StartEnd:
        jsr OvlCall
        .byte MOD_START, START_END
StartClear:
        jsr OvlCall
        .byte MOD_START, START_CLEAR
StartBegin:
        jsr OvlCall
        .byte MOD_START, START_BEGIN
AutoStart:
        jsr OvlCall
        .byte 92, 0
TaskInit:                       ; (task.s, module 98: the table anew)
        jsr OvlCall
        .byte 98, 6
LangFont:                       ; (gettext.s, module 170)
        jsr OvlCall
        .byte 170, 3
LocaleGerman:                   ; (locale.s, module 140: the German keyboard)
        jsr OvlCall
        .byte 140, 0
FE_NTP          = 29


        .segment "INIT"

; LendClear: the lending table in REU bank 1 (lend.s) emptied: no task
; has borrowed anything at a cold start. The REU keeps its contents over
; a reboot on the Ultimate (VICE starts with it empty), so an earlier
; session's entries looked lent: hibernation saved almost the whole
; area, 6.4 MB instead of 1.5 (hibtasku64 on the U64, 2026-12-16), and
; Lend found that room taken. FE_MAGIC the same way. Destroys A, Y, r0-r3.
LendClear:
        lda #<lendZero
        sta r0L
        lda #>lendZero
        sta r0H
        lda #<LEND_TABLE
        sta r1L
        lda #>LEND_TABLE
        sta r1H
        lda #<LEND_LEN
        sta r2L
        lda #0
        sta r2H
        lda #1                  ; (the system bank)
        sta r3L
        ldy #REU_STASH
        jsr SysRAMOp            ; (r0-r3 kept)
        lda #<FE_MAGIC          ; the file engine's state too, made anew at
        sta r1L                 ; its first call: the last session's folder
        lda #>FE_MAGIC          ; was opened, on a drive no longer mounted,
        sta r1H                 ; and its files were still open (2026-12-24)
        ldy #REU_STASH
        jmp SysRAMOp
FE_MAGIC        = $C000         ; (engine.inc)
lendZero:       .res 16, 0
        .assert LEND_LEN = 16, lderror, "init.s: lendZero is not lend.s's table length"

.if MACHINE = 128
        .segment "INIT"
        .import FarToB0, B0_StartScreen
        .export StartScreen
StartScreen:                    ; A = StartState (screen80.s, LoStart)
        jsr FarToB0
        .addr B0_StartScreen - 1
.endif
