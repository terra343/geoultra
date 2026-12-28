; The C128's switches between the program's view of the memory and the
; kernal's (docs/design/C128.md, "The kernal's gates"). Empty for the C64.
;
; A C64 program runs with all RAM visible (CPU_PORT = RAM_ALL), and so does
; the kernal: its patterns, its system font and some of its code lie under
; the I/O area. A program of GEOS 128 runs with I/O visible (RAM_IO). So:
;   - in: an entry of the jump table is `jsr IoGate` (genjumptab.py); the
;     gate shows all RAM of block 1, goes on at the same place of the
;     second table (JumpShadow: `jmp routine`) and gives the caller's
;     configuration back at the end. Inline routines (i_...): IoGateInline
;     and DoInlineReturn (misc.s), because they read their return address.
;   - out: a routine of the program is called through CALLOUT (kernal.inc)
;     with I/O visible again; one of the kernal ($C000 and up) as it is.
; Kernal code in RAM block 0 ($E000-$FEFF, segment B0CODE) sees the program
; and block 1 below $E000, but not block 1's code above (common RAM, 8 KB
; at the top). It is reached through FarToB0 and calls routines of block 1
; through FarToB1, or through the jump table, whose gate shows block 1.
;
; All registers and flags go through, both ways. The work bytes are used
; with interrupts off only: any of this may be called in an interrupt.

        .include "geos.inc"
        .include "hw.inc"

.if MACHINE = 128

        .export VecGate, IoGate, IoGateInline, OvlGate, FarToB0, FarToB1, CallOut, CallOutAX
        .export InlineLeave, InlineLeaveRts, inlPort, inlSP, B0ReadBuff, B0WriteBuff, B0Get1st, B0GetNxt
        .import JumpTable, JumpShadow, OvlCall

RAM_B1          = %01000000     ; mmuRam: no common RAM, VIC-II in block 1
RAM_B0_TOP      = %01001010     ; 8 KB common at the top: block 0's
KERNAL_PAGE     = $C0           ; routines from here on are the kernal's

        .segment "DATA"

gA:     .byte 0
gY:     .byte 0
gP:     .byte 0
gTo:    .word 0                 ; where to go, less 1 (for rts)
gRam:   .byte 0                 ; mmuRam there
outA:   .byte 0
outY:   .byte 0
outP:   .byte 0
outTo:  .word 0
inlPort:.byte 0                 ; the caller's configuration (0: none)
inlSP:  .byte 0                 ; the stack when its inline routine ends
inlX:   .byte 0

        .segment "KCODE"

; IoGate: the entry of a jump table routine (`jsr IoGate` there).
IoGate: php
        sei
        sta gA
        pla
        sta gP
        pla                     ; the entry + 2; its place in the shadow
        clc                     ; table less 1
        adc #<(JumpShadow - JumpTable - 3)
        sta gTo
        pla
        adc #>(JumpShadow - JumpTable - 3)
        sta gTo+1
        lda #RAM_B1
        bne Go                  ; (always)

; VecGate: `jsr VecGate` (macro GATED) at the start of a kernal routine that
; programs find in a vector (keyVector, mouseVector ...) and call with I/O
; visible: what follows runs with all RAM.
VecGate:
        php
        sei
        sta gA
        pla
        sta gP
        pla
        sta gTo
        pla
        sta gTo+1
        lda #RAM_B1

; Go: to gTo + 1 with mmuRam = A and all RAM; its rts comes to Back.
Go:     sta gRam
        jsr Frame
        lda gTo+1
        pha
        lda gTo
        pha
Leave:  lda gP
        pha
        lda gRam
        sta mmuRam
        lda #RAM_ALL
        sta CPU_PORT
        lda gA
        plp
        rts

; Frame: the caller's configuration and Back's address on the stack; I/O
; visible. Destroys A.
Frame:  pla
        sta frLo+1
        pla
        sta frHi+1
        lda CPU_PORT
        pha
        lda #RAM_IO
        sta CPU_PORT
        lda mmuRam
        pha
        lda #>(Back - 1)
        pha
        lda #<(Back - 1)
        pha
frHi:   lda #0
        pha
frLo:   lda #0
        pha
        rts

Back:   php
        sei
        sta gA
        pla
        sta gP
        lda #RAM_IO
        sta CPU_PORT
        pla
        sta mmuRam
        pla
        sta CPU_PORT
        lda gP
        pha
        lda gA
        plp
        rts

; Jump table entries with a gate of their own (genjumptab.py OWN_GATE): the
; table has a `jmp` to it, as GEOS has, so that a program can put the address
; of its own routine there and later the old one back, or call the old one.
.macro  OWNGATE name, routine
        .export .ident(.concat(.string(name), "Gate"))
.ident(.concat(.string(name), "Gate")):
        jsr VecGate
        jmp routine
.endmacro
        .import AppFTypes, PutChar, RstrAppl, RstrFrmDialogue, EnterDeskTop
        .segment "BFCODE"               ; ($BF80: below it the 80-column background screen)
        .assert FindFTypesGate >= $A040 + 100*80, lderror, "gate128.s: BFCODE in the 80-column background screen"
        OWNGATE FindFTypes, AppFTypes   ; (as jumptab.txt)
        OWNGATE PutChar, PutChar
        OWNGATE InvertRectangle, InvertRectangle
        OWNGATE RstrAppl, RstrAppl
        OWNGATE RstrFrmDialogue, RstrFrmDialogue
        OWNGATE EnterDeskTop, EnterDeskTop

; BitmapUpGate: geoBASIC 1.0 on a C128 (c128Flag) shows RAM block 0 at
; $C000-$FFFF ($D506 = $xB), takes the two bytes after the first here for
; BitmapUp's address there and searches and changes that (graphics.s
; BitmapLine). So: an instruction with that address, which does nothing; and
; below $C000, where block 1 stays visible (its code read for this,
; 2026-12-27).
        .import G_BitmapUp      ; (the 40 columns' own: B0_BitmapUp only
        .export BitmapUpGate    ; chooses, draw80.s)
BitmapUpGate:
        bit G_BitmapUp
        jsr VecGate
        jmp BitmapUp
        .assert BitmapUpGate < $C000, error, "BitmapUpGate: geoBASIC reads it with block 0 above"
; What a program made with geoBASIC looks for from here on (2.0's BitmapUp:
; jsr BitmapLine / inc r1H, and there sta (r5),y / sta (r6),y): it changes the
; two stores, for pictures that let the background through, and knows block 1
; only. Never run: such pictures cover the background here, and nothing is
; damaged (y2k.s BasicApp, #158).
        .export BasicStores
        jsr BasicStores
        inc r1H
BasicStores:
        sta (r5),y
        sta (r6),y

; JtRamOp (RepairJumpTab's and SaveJumpTab's transfer, load.s): SysRAMOp,
; then BitmapLine's two stores in block 0 as built, as the C64's
; (graphics.s). X from SysRAMOp; destroys A, Y.
        .import SysRAMOp, bmStore1, bmStore2
        .export JtRamOp
JtRamOp:
        jsr SysRAMOp
        php
        sei
        lda CPU_PORT
        pha
        lda #RAM_IO
        sta CPU_PORT
        lda #RAM_B0_TOP
        sta mmuRam
        lda #$91                ; sta (zp),y
        sta bmStore1
        lda #r6
        sta bmStore2+1
        lda #RAM_B1
        sta mmuRam
        pla
        sta CPU_PORT
        plp
        rts

        .segment "KCODE"
; FarToB0, FarToB1: `jsr FarToB0`, `.addr routine - 1`: the routine in
; block 0 (in block 1, from block 0) in the place of this jsr's routine.
FarToB1:
        php
        sei
        sta gA
        lda #RAM_B1
        bne Far                 ; (always)
FarToB0:
        php
        sei
        sta gA
        lda #RAM_B0_TOP
Far:    sta gRam
        sty gY
        pla
        sta gP
        pla
        sta @from+1
        pla
        sta @from+2
        ldy #2
@from:  lda $FFFF,y
        sta gTo-1,y
        dey
        bne @from
        ldy gY
        lda gRam
        jmp Go

; OvlGate: as OvlCall (overlay.s), for the extension jump table: the
; program calls it with I/O visible.
OvlGate:
        php
        sei
        sta gA
        pla
        sta gP
        pla
        sta gTo
        pla
        sta gTo+1
        jsr Frame
        lda gTo+1               ; the stub's address, which OvlCall reads
        pha
        lda gTo
        pha
        lda #>(OvlCall - 1)
        pha
        lda #<(OvlCall - 1)
        pha
        lda #RAM_B1
        sta gRam
        jmp Leave

; IoGateInline: the entry of an inline routine (i_...): all RAM, and the
; caller's configuration kept for DoInlineReturn.
IoGateInline:
        php
        sei
        sta gA
        stx inlX
        pla
        sta gP
        pla
        clc
        adc #<(JumpShadow - JumpTable - 3)
        sta gTo
        pla
        adc #>(JumpShadow - JumpTable - 3)
        sta gTo+1
        tsx                     ; the stack without the caller's address
        inx
        inx
        stx inlSP
        ldx inlX
        lda CPU_PORT
        sta inlPort
        lda gTo+1
        pha
        lda gTo
        pha
        lda gP
        pha
        lda #RAM_ALL
        sta CPU_PORT
        lda gA
        plp
        rts

; InlineLeave (DoInlineReturn, jsr with the status below the return
; address), InlineLeaveRts (graphics.s's InlineReturn: no status): the
; configuration back when this is the inline routine that came through the
; gate. Destroys A.
InlineLeave:
        stx inlX
        tsx
        inx                     ; (the status)
        bne Leaving             ; (always)
InlineLeaveRts:
        stx inlX
        tsx
Leaving:
        inx                     ; (the jsr)
        inx
        lda inlPort
        beq @other
        cpx inlSP
        bne @other
        sta CPU_PORT
        lda #0
        sta inlPort
@other: ldx inlX
        rts

; CallOut: `jsr CallOut`, `.addr vector` (CALLOUT): the routine whose address
; is in `vector` is called as `jsr` would (a tail call), a program's with I/O
; visible, one of the kernal ($C000 and up) as it is; it returns to CALLOUT's
; caller. All registers and flags go through, both ways. The frame's interrupt
; comes through here too: the work bytes are used with interrupts off, and the
; routine is reached by an rti from the stack (until 2026-12-25 an interrupt
; in between could change the address: the wrong routine ran). An inline
; routine's pair (inlPort, inlSP): irq.s IrqMain keeps it.
; With I/O visible already (a program's own CallRoutine) nothing is left on the
; stack, as GEOS's jump leaves nothing: the routine may drop its caller's
; return address (programs made with geoBASIC do, #158).
CallOut:
        php
        sei
        sta outA
        sty outY
        pla
        sta outP
        pla
        sta @from+1
        pla
        sta @from+2
        ldy #1
@from:  lda $FFFF,y             ; the vector's address
        sta @low+1-1,y
        cpy #2
        iny
        bcc @from
        ldy #1
        lda @low+2
        sta @high+2
        lda @low+1
        sta @high+1
@low:   lda $FFFF
        sta outTo
@high:  lda $FFFF,y
Out:    sta outTo+1
        cmp #KERNAL_PAGE
        bcs @jump
        lda CPU_PORT
        cmp #RAM_IO
        beq @jump
        pha
        lda #RAM_IO
        sta CPU_PORT
        lda #>(OutBack - 1)
        pha
        lda #<(OutBack - 1)
        pha
@jump:  lda outTo+1
        pha
        lda outTo
        pha
        lda outP
        pha
        ldy outY
        lda outA
        rti
OutBack:
        php
        sei
        sta outA
        pla
        sta outP
        pla
        sta CPU_PORT
        lda outP
        pha
        lda outA
        plp
        rts

; CallOutAX (CallRoutine): the routine at A/X.
CallOutAX:
        php
        sei
        sta outTo
        sta outA
        sty outY
        pla
        sta outP
        txa
        jmp Out

        .segment "CODE"

; The routines in block 0, for block 1: a stub each.
.macro  INB0 name
        .import .ident(.concat("B0_", .string(name)))
        .export name
name:   jsr FarToB0
        .addr .ident(.concat("B0_", .string(name))) - 1
.endmacro
        .segment "IOCODE"       ; the file routines': under I/O, for callers
                                ; with all RAM only (the gate, the kernal)
        INB0 OpenRecordFile
        INB0 OpenFound
        INB0 CloseRecordFile
        INB0 UpdateRecordFile
        INB0 NextRecord
        INB0 PreviousRecord
        INB0 PointRecord
        INB0 DeleteRecord
        INB0 InsertRecord
        INB0 AppendRecord
        INB0 ReadRecord
        INB0 WriteRecord
        INB0 FindFile
        INB0 ReadFile
        INB0 ReadByte
        INB0 FollowChain
        INB0 GetFHdrInfo
        INB0 FindFTypes
        INB0 ClassMatch
        INB0 WriteFile
        INB0 SaveFile
        INB0 SetGDirEntry
        INB0 BldGDirEntry
        INB0 FreeFile
        INB0 DeleteFile
        INB0 FastDelFile
        INB0 RenameFile
        INB0 FreeChain
        INB0 CopyDate
        INB0 TempHideMouse      ; (screen80.s)
        INB0 HideOnlyMouse
        INB0 SetMsePic
        INB0 SetNewMode
        INB0 NormalizeX
        INB0 ColorCard
        INB0 ColorRectangle
        INB0 DoBOp
        INB0 MoveBData
        INB0 SwapBData
        INB0 VerifyBData
        INB0 AccessCache
        .segment "CODE"
        INB0 SetColorMode
        INB0 GetText
        INB0 SetPattern
        INB0 GetScanLine        ; (block 1 has its own for 40 columns, text.s)
        INB0 HorizontalLine
        INB0 VerticalLine
        INB0 Rectangle
        INB0 FrameRectangle
        INB0 InvertLine
        INB0 RecoverLine
        INB0 InvertRectangle
        INB0 RecoverRectangle
        INB0 ImprintRectangle
        INB0 BitmapUp
        INB0 BitmapClip
        INB0 BitOtherClip
        INB0 DrawPoint
        INB0 TestPoint
        INB0 DrawLine

        .segment "B0CODE"

; Routines of block 1, for the code in block 0.
.macro  INB1 name, routine
        .import routine
name:   jsr FarToB1
        .addr routine - 1
.endmacro
        .export B0TaskFind, B0SysFTypes, B0LoadScan, B0SysRAMOp
        INB1 B0TaskFind, TaskFind
        INB1 B0SysFTypes, SysFTypes
        INB1 B0LoadScan, LoadScan
        INB1 B0SysRAMOp, SysRAMOp

; The disk driver's own entries, for the code in block 0 (kcalls.inc).
B0ReadBuff:
        jsr FarToB1
        .addr $903C - 1
B0WriteBuff:
        jsr FarToB1
        .addr $903F - 1
B0Get1st:
        jsr FarToB1
        .addr $9030 - 1
B0GetNxt:
        jsr FarToB1
        .addr $9033 - 1
.endif
