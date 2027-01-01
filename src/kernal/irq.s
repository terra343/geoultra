; Interrupt handler, InterruptMain and MainLoop.

        .include "geos.inc"
.if MACHINE = 128
        .import CallOut
.endif
        .include "hw.inc"

        .export IrqEntry, NmiEntry, InterruptMain, MainLoop, frameCount
        .export MainLoopCall, PtrDX, PtrDY, ptrOffX, ptrOffY, PtrCopy, PtrCmp, SafeStart
        .import OvlCall, HideQ
        .import pointerPic
        .import KeyScan, GetNextChar, ProcessTimers, RunProcesses
        .import SleepTick, WakeSleepers, CallRoutine, TimeUpdate, AlarmTick
        .import TaskTick, WheelCheck
        .import MenuTick, CheckMousePos, IconTick, PromptTick, GetRandom

        .segment "DATA"

irqSaveRegs:    .res 32         ; r0-r15 during the IRQ
irqSavePort:    .res 1
frameCount:     .res 1          ; counts frames (IRQs)
ptrFrame:       .res 1          ; PtrPic: the frame it last copied in
ptrOffX:        .byte 24, 24    ; PosPointer's offsets: [0] another picture
ptrOffY:        .byte 50, 50    ; than the design (hot spot top left, as
                                ; GEOS 2.0), [1] the design's (pointer.s)

        .segment "CODE"

.if MACHINE = 64
; Hardware IRQ (raster, once per frame). Saves A, X, Y, the CPU port and
; r0-r15, calls intTopVector (InterruptMain) and intBotVector.
IrqEntry:
        pha
        txa
        pha
        tsx                     ; BRK: the B flag in the pushed status
        lda $0103,x
        and #$10
        beq @irq
        pla                     ; as GEOS 2.0: X back, A and the status
        tax                     ; dropped, BRKVector finds the BRK
        pla                     ; address + 2
        pla
        jmp (BRKVector)
@irq:   tya
        pha
        lda CPU_PORT
        sta irqSavePort
        lda #RAM_IO
        sta CPU_PORT
        lda vicIrq
        sta vicIrq
.else
        .segment "IRQ128"

; The C128's interrupt entry ($FF05), the same bytes in both RAM blocks:
; whatever was visible, block 1 and I/O for the handler, and back.
; `make NMISTOP=1` (a build for tests, a tree of its own): RESTORE comes here
; too, with the decimal flag as its mark, and IrqMain stands still at 1 MHz
; (after a BRK, or before a REU copy with a wrong length: ReuChk), where the memory can be read through the Ultimate: where
; was a program that hangs? (tools/dev/hangread.py) A program that is
; interrupted while it calculates in decimal stops as well.
.ifdef NMISTOP
NmiEntry:
        sed
.endif
IrqEntry:
        pha
        txa
        pha
        tya
        pha
        lda CPU_PORT
        pha
        lda #RAM_IO
        sta CPU_PORT
        lda mmuRam
        pha
        lda #%01000000          ; no common RAM: block 1 from here on
        sta mmuRam
        jmp IrqMain
IrqExit:
        pla
        sta mmuRam              ; (perhaps block 0 from here on)
        pla
        sta CPU_PORT
        pla
        tay
        pla
        tax
        pla
.ifndef NMISTOP
NmiEntry:
.endif
        rti

        .segment "CODE"

; BRK, as the C64's. BRKVector's handler gets block 1 with the I/O area, a
; GEOS program's usual view, whatever was set at the BRK (dropped here), and
; not the frame GEOS 128 leaves on the stack (docs/design/C128.md).
.ifdef NMISTOP                  ; (the stack and the zero page to where the
        .export ReuChk          ; Ultimate sees them, HANG_COPY; its room and
IrqBrk: lda #0                  ; ReuChk's: hibernate.s HibTick is short then)
        sta vicSpeed
        jmp IrqDump
        .segment "KCODE"
IrqDump:
        lda #RAM_ALL
        sta CPU_PORT
        jmp HangCopy
IrqStop:                        ; (hangread.py finds the copy, not this)
        lda #RAM_IO
        sta CPU_PORT
@stop:  jmp @stop

; ReuChk (ReuGo): a copy that would run past $FFFF stops the machine before it
; starts (the rubbish at $0000-$063F, 2026-12-25). C = 2 MHz. Destroys A.
ReuChk: clc
        lda reuC64
        adc reuLen
        lda reuC64+1
        adc reuLen+1
        bcc :+
        brk
:       lda vicSpeed
        lsr a
        rts

        .segment "IOCODE"
HANG_COPY       = $7000         ; zero page, stack, stack pointer
HangCopy:
        tsx
        stx HANG_COPY + $0200
        ldx #0
@copy:  lda $00,x
        sta HANG_COPY,x
        lda $0100,x
        sta HANG_COPY + $0100,x
        inx
        bne @copy
        jmp IrqStop
        .segment "CODE"
.else
IrqBrk: pla
        pla
        pla
        tay
        pla
        tax
        pla
        pla
        jmp (BRKVector)
.endif
IrqMain:
.ifdef NMISTOP
        php                     ; (CODE's last six bytes)
        pla
        and #$08
        bne IrqBrk
.endif
        tsx
        lda $0106,x             ; the pushed status: BRK?
        and #$10
        bne IrqBrk
        jsr IrqSlow
        lda inlPort             ; (an inline routine interrupted, gate128.s:
        pha                     ; the program's interrupt routine may call
        lda inlSP               ; another one)
        pha
.endif
        ldx #31
@save:  lda r0,x
        sta irqSaveRegs,x
        dex
        bpl @save
        jsr CallTop
        lda intBotVector
        ora intBotVector+1
        beq @rest
        jsr CallBot
@rest:  ldx #31
@load:  lda irqSaveRegs,x
        sta r0,x
        dex
        bpl @load
.if MACHINE = 64
        lda irqSavePort
        sta CPU_PORT
        pla
        tay
        pla
        tax
        pla
NmiEntry:
        rti
.else
        pla
        sta inlSP
        pla
        sta inlPort
        jmp IrqFast

        .import inlPort, inlSP
        .export ReuGo, ReuGoFF00
        .segment "DATA"
irqSpeed:       .byte 0         ; vicSpeed of what was interrupted

; 2 MHz in 80 columns (screen80.s LoShow), as GEOS 128 has it (mist64/geos,
; behaviour only): 1 MHz for interrupts, the REU and the serial bus (reudrv.s
; InitForIO).
        .segment "KCODE"

; IrqSlow, IrqFast (IrqMain): the raster interrupt seen, 1 MHz; and as it was.
IrqSlow:
        lda vicIrq
        sta vicIrq
        lda vicSpeed
        sta irqSpeed
        lda #0
        sta vicSpeed
        rts
IrqFast:
        lda irqSpeed
        sta vicSpeed
        jmp IrqExit

; ReuGo (REU_RUN, hw.inc): A to the REU's command register at 1 MHz.
; Destroys nothing, the flags neither.
ReuGo:  php
        pha
.ifdef NMISTOP
        jsr ReuChk
.else
        lda vicSpeed
        lsr a                   ; C = 2 MHz
.endif
        lda #0
        sta vicSpeed
        pla
        sta reuCmd
        bcc :+
        inc vicSpeed            ; (reads $FC: bit 1, the VIC's test, stays 0)
:       plp
        rts

; ReuGoFF00 (REU_RUN_FF00): the same for a DMA under the I/O area, which the
; write to $FF00 that hides it starts. Destroys A, C.
ReuGoFF00:
        sta reuCmd
        lda vicSpeed
        lsr a
        lda #0
        sta vicSpeed
        lda #RAM_ALL
        sta CPU_PORT
        lda #RAM_IO
        sta CPU_PORT
        bcc :+
        inc vicSpeed
:       rts

        .segment "CODE"
.endif

CallTop:
        jmp (intTopVector)
CallBot:
        jmp (intBotVector)

; Jump table InterruptMain: the kernal's own per-frame work. Runs with
; I/O banked in. The input driver reads the pots first, while port 1 is
; still selected from the previous frame; the keyboard scan selects it
; again at its end.
InterruptMain:
        inc frameCount
        lda dblClickCount       ; double-click window
        beq @dbl
        dec dblClickCount
@dbl:
        bit mouseOn
        bpl @keys
        jsr UpdateMouse
        jsr CheckMousePos
        jsr PosPointer
@keys:  jsr KeyScan
        PORT128 "InterruptMain: SetMouse after the keyboard scan"
        jsr PromptTick
        jsr ProcessTimers
        jsr SleepTick
        jsr AlarmTick
        jsr TaskTick            ; (C= + RUN/STOP; then HibTick, WbTick)
        jmp GetRandom

; Position sprite 0 (the pointer) at mouseXPos/mouseYPos. The offsets'
; operands (PtrDX, PtrDY: 24 and 50, less the pointer design's hot spot)
; are set by pointer.s (module 86) and put back by sprites.s DrawSprite.
        PORT128 "PosPointer: the soft pointer in 80 columns"
PosPointer:
        lda mouseXPos
        clc
PtrDX = * + 1
        adc #24
        sta vicSpr0X
        lda mouseXPos+1
        adc #0
        and #$01
        sta r0L
        lda vicSprXMsb
        and #$FE
        ora r0L
        sta vicSprXMsb
        lda mouseYPos
        clc
PtrDY = * + 1
        adc #50
        sta vicSpr0Y
        rts

; Jump table MainLoop: appMain, then input events, then processes. Like
; GEOS 2.0 it enables interrupts on every pass (a routine may have been
; entered with them off, e.g. DoDlgBox).
; MainLoopCall: A/X = a routine to call first (an application's start). After
; it the image that the program came from (FE_RUNSYS with a path) is put away.
.if MACHINE = 128
        .segment "KEXT"                 ; (CODE is full)
MainLoopCall:
        jsr CallRoutine
        jsr HideQ
        jmp MainLoop
        .segment "CODE"
.else
MainLoopCall:
        jsr CallRoutine
        jsr HideQ                       ; (sysdrive.s)
.endif
MainLoop:
        cli
.if MACHINE = 128
        lda #RAM_ALL            ; (entered from a program: I/O visible)
        sta CPU_PORT
.endif
        lda appMain
        ora appMain+1
        beq @input
        jsr CallApp
@input: jsr PtrPic
        jsr HandleInput
        jsr MenuTick
        jsr IconTick
        jsr RunProcesses
        jsr WakeSleepers
        jsr TimeUpdate
.if MACHINE = 128
        jsr Sprites80           ; (the soft pointer)
.endif
        jsr WheelCheck          ; (the mouse's wheel; then TaskCheck: the task
                                ; popup, RtcCheck, WbCheck)
        jmp MainLoop

.if MACHINE = 128
        .import FarToB0, B0_Sprites80
        .export Sprites80, Pointer80, glassTill
        .segment "DATA"
glassTill:      .byte 0         ; 1: the kernal's hourglass (busy.s KGlass)
                                ; until MainLoop runs again

        .segment "KCODE"
; Sprites80 (MainLoop, and the extension + 35): the soft pointer and sprites
; as they have to be now. Pointer80 (+ 40): that, with A = VP_GLASS or VP_OWN
; (hw128.inc): the pointer an hourglass, or its own picture again. In 40
; columns nothing. Destroy A, X, Y.
Sprites80:
        lda #0
        lsr glassTill
        bcc Pointer80
        lda #VP_OWN
Pointer80:
        bit graphMode
        bpl :+
        jsr FarToB0
        .addr B0_Sprites80 - 1
:       rts
        .segment "CODE"
.endif

CallApp:
        CALLOUT appMain

; Dispatch the events the interrupt level flagged in pressFlag.
HandleInput:
        lda pressFlag
        and #INPUT_BIT
        beq @mouse
        lda #<~INPUT_BIT
        jsr ClearPress
        lda inputVector
        ora inputVector+1
        beq @mouse
        jsr CallInput
@mouse: lda pressFlag
        and #MOUSE_BIT
        beq @key
        lda #<~MOUSE_BIT
        jsr ClearPress
        lda mouseVector
        ora mouseVector+1
        beq @key
        jsr CallMouse
@key:   lda pressFlag
        and #KEYPRESS_BIT
        beq @fault
        jsr GetNextChar
        beq @fault
.if MACHINE = 128
        jsr BoxKey
.else
        sta keyData
.endif
        lda keyVector
        ora keyVector+1
        beq @fault
        jsr CallKey
@fault: lda faultData           ; a mouse fault from the interrupt level
        beq @end
        lda mouseFaultVec
        ora mouseFaultVec+1
        beq @clear
        jsr CallFault
@clear: lda #0                  ; the interrupt level sets it again while
        sta faultData           ; the pointer stays off
@end:   rts

CallKey:
        CALLOUT keyVector
CallFault:
        CALLOUT mouseFaultVec

; pressFlag &= A, safe against the IRQ setting other bits meanwhile.
ClearPress:
        php
        sei
        and pressFlag
        sta pressFlag
        plp
        rts

CallInput:
        CALLOUT inputVector
CallMouse:
        CALLOUT mouseVector

.if MACHINE = 128
        .import DbCommand, dbIconTab, dbIconCmd
        .export boxState
        .segment "DATA"
boxState:       .byte 0         ; BOX_OPEN: a dialog box is open (dialog.s);
                                ; BOX_OWN: GeoUltra's own (dialog.s, gettext.s);
                                ; BOX_TEXT: a text of GeoUltra's fetched since
                                ; the program's start (load.s InitEnv: 0) or
                                ; its last box: only its own programs do
        .segment "IOCODE"
; GetTextOwn: the info block's guText, for programs: GetText, and BOX_TEXT.
        .import GetText
        .export GetTextOwn
GetTextOwn:
        pha
        lda boxState
        ora #BOX_TEXT
        sta boxState
        pla
        jmp GetText

; BoxKey: keyData = the key A. In GeoUltra's own dialog boxes the keypad's
; ENTER is RETURN, and ESC presses Cancel; programs' boxes get the keys as
; they are, as from GEOS 128 (the user, 2026-12-25). Destroys A, X.
BoxKey:
        sta keyData
        bit boxState
        bpl @end
        cmp #KEY_ENTER
        bne @esc
        lda #CR
        sta keyData
@end:   rts
@esc:   cmp #KEY_ESC
        bne @end
        lda #CANCEL
        ldx dbIconTab           ; the box's icons
@icon:  dex
        bmi @end                ; (none)
        cmp dbIconCmd,x
        bne @icon
        jmp DbCommand           ; (does not come back here)
.endif

        .segment "CODE"

; PtrPic (MainLoop, while the mouse is on): sprite 0's picture from
; msePicPtr, as GEOS 2.0 draws it on every pass (mist64/geos mouse2.s
; ProcessMouse, behaviour only): mousePicData holds the design (init.s,
; pointer.s) unless a program wrote its own there (the Preference
; Manager, issue #15) or pointed msePicPtr elsewhere. The design's hot
; spot only for the design's own picture. Once a frame (the VIC shows
; it once; on every pass it took MainLoop ~1.4 ms at 1 MHz). The copy
; (PtrCopy) in IOCODE for room, so with $01 = $30 for it, the program's
; value given back (geoCalc runs MainLoop with I/O on now and then: its
; column pointer stayed; Bruce Thomas's test of 2026-12-05).
; Destroys A, X, Y.
PtrPic: bit mouseOn
        bpl @end
        lda frameCount
        cmp ptrFrame
        beq @end
        sta ptrFrame
        lda CPU_PORT
        pha
        lda #RAM_ALL
        sta CPU_PORT
        jsr PtrCopy
        pla
        sta CPU_PORT
@end:   rts

; SafeStart (init.s): module 139, the safe start.
SafeStart:
        jsr OvlCall
        .byte 139, 0

        .segment SEG_SMALL

PtrCopy:
        ldx #1                  ; (1: the design, until a byte differs)
        ldy #62
PtrByte:
        lda (msePicPtr),y
        sta SPRITE_PICS,y
PtrCmp: cmp pointerPic,y        ; (Wheels mode puts mousePicData here,
        beq :+                  ; wheels.s: its entries lie over pointerPic)
        ldx #0
:       dey
        bpl PtrByte
        lda ptrOffX,x
        sta PtrDX
        lda ptrOffY,x
        sta PtrDY
        rts
