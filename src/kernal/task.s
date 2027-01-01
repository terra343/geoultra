; Task switching (docs/design/DESIGN.md "Task switcher"; the user's decisions of
; 2026-11-14). C= + RUN/STOP, in any application, opens a small popup
; drawn over the screen: the tasks (the current one marked), "new task",
; "close task", "hibernate now", "reboot", "reboot fresh"; RETURN or a click switches, RUN/STOP cancels. A switch
; stashes the VIC's registers and all 64 KB of RAM into the task's REU
; bank (TASK_BANK + n) and fetches another task's: as the kernal's bytes
; are the same in every snapshot, the CPU goes on in the other task's
; copy of this code, which returns to that task as if its own switch
; had just ended. The task table (a slot's use and its application's
; name) lives in REU bank 1; the current task's number and name in RAM
; (each snapshot keeps its own). Resident: the interrupt's check and
; MainLoop's; module 95 the popup, 97 its drawing, 96 the switch and a
; new task, 98 the table and closing; 99, entry 3, CTRL with a cursor key
; or RETURN (KeyPointer).
; Own design and code; the behaviour after MegaPatch 3's TaskManager
; (idea only, docs/design/DESIGN.md).

        .include "geos.inc"
        .include "shell.inc"
        .include "texts.inc"
        .include "hw.inc"

.if MACHINE = 128
        .import hibLimit
.endif
        .import OvlCall, HibTick, RtcCheck, SysRAMOp, EnterDeskTop, DoDlgBox
        .import legacyBase, legacyFirst, taskSlots, SysFindFile, indexTS, vlirDrive, bamDrive
        .import progColours, guSafe
        .include "kcalls.inc"
        .include "engine.inc"
UpdateRecordFile = $C295        ; (jump table)
        .import GetNextChar, Rectangle, FrameRectangle, InvertRectangle
        .import rowsNow, lastKey, repeatCount, QueueKey
K_CBM           = 61            ; (keyboard.s)
        .import PutString, SetPattern, UseSystemFont
        .import KeyReset, frameCount, pointerPic, PtrCopy, FileEngine
.if ::MACHINE = 64
        .import version
.endif
        .export TaskTick, TaskCheck, TaskFind, TaskOpen, taskName, taskCur, taskReq, taskPal

TASK_BANK       = 19            ; slot n's RAM: REU bank 19 + n (ARCHITECTURE.md "REU map")
.if ::MACHINE = 64
TASKS_MAX       = 8
.else
TASKS_MAX       = 4             ; (two banks each: task128.s)
        .include "task128.inc"
        .import NormalizeX, ColorRectangle
BOX_DOUBLE      = $80           ; high byte of an x: DOUBLE_W, ADD1_W (GEOS
BOX_ADD1        = $20           ; 128): twice the pixels in 80 columns
BOX_80          = $0E           ; the VDC's black on light grey
.endif
        .include "reumap.inc"
TABLE           = $1E00         ; REU bank 1: per slot TBL_LEN bytes: used,
TBL_LEN         = 16            ; the name (NAME_LEN, zero-ended)
NAME_LEN        = 13
VICS            = $E400         ; REU bank 1: per slot the VIC's 47 registers
                                ; (48 bytes each, to $E57F)
REQ             = $E600         ; REU bank 1: the path a new task opens
REQ_LEN         = 64            ; (FE_TASK; 0: none)
VIC_LEN         = 47
TBLBUF          = $9F70         ; the slot's scratch: the table's copy
                                ; (TASKS_MAX * TBL_LEN = 128 bytes), then
P_COUNT         = $9FF0         ; the popup's state (it outlives the
P_SEL           = $9FF1         ; modules' calls: their own bytes are
P_AT            = $9FF2         ; fetched anew after each)
P_CHOICE        = $9FF3
P_TMP           = $9FF4
P_ITEMS         = $9FF5         ; (TASKS_MAX + 2: to $9FFE)
ITEM_NEW        = $80           ; (items: a slot, or these)
ITEM_CLOSE      = $81
ITEM_HIB        = $82           ; (the session's: module 131, Session)
ITEM_REBOOT     = $83
ITEM_FRESH      = $84
ITEMS_MOST      = 9             ; rows the box has
ITEMS_SESSION   = 3             ; (hibernate, reboot, reboot fresh)
BOX_CARD        = 10            ; the popup: cards 10-29, card rows 5-17
BOX_ROW         = 5
BOX_ROWS        = 14
BOX_W           = 20
ROW_H           = 11
FIRST_Y         = BOX_ROW * 8 + 20 ; the first entry's baseline (the ninth ends above the frame)
SCREEN_SAVE     = $D000         ; REU bank 1: the popup's rows of the screen
COLOUR_SAVE     = $E180         ; and their colour cells (after the
                                ; bitmap's BOX_ROWS * 320 bytes); bank 1's
                                ; map: docs/reference/ARCHITECTURE.md ($A000-$BFFF
                                ; is the native BAM's working copy)
SYS_BANK        = 1
.if MACHINE = 64                ; (the C128: task128.inc)
REU_STASH_FF00  = $80           ; execute on a write to $FF00, C64 -> REU (as hibernate.s)
.endif

        .segment "KEXT"

; TaskTick (the interrupt, before HibTick, after KeyScan): C= and RUN/STOP held together (one
; column of the matrix: RUN/STOP row bit 7, C= row bit 5) set taskReq once per press. KeyScan
; reads no keys while a device in port 1 holds lines low, so that is none here either.
; Then the end of a click by CTRL and RETURN (module 99, KeyPointer): when the key is up and
; MainLoop has taken the press.
TaskTick:
        lda rowsNow + K_CBM / 8
        and #$A0
        cmp #$A0                ; C: both held
        lda #0
        ror a
        cmp taskHeld
        beq @click
        sta taskHeld
        tax
        bpl @click
        sta taskReq
@click:
        ldx keyClick
        beq @hib
        ldx lastKey
        inx                     ; ($FF: no key held)
        bne @hib
        lda pressFlag
        and #MOUSE_BIT
        bne @hib
        sta keyClick
        lda #$80
        sta mouseData
        lda pressFlag
        ora #MOUSE_BIT
        sta pressFlag
@hib:   jmp HibTick

; TaskCheck (MainLoop, at its end, never inside a disk call): a request
; goes to module 95 (A = taskReq: $80 the popup, $C0 a new task at
; once, FE_TASK from the desktop; $20 a record of the print queue
; played, spool.s).
        .if MACHINE = 128
        .segment "IOCODE"               ; (the driver area is full there; called from
        .endif                          ; there, too: filebox.s WheelCheck)
TaskCheck:
        jsr RtcCheck            ; (then WbCheck)
        lda taskReq             ; ($80, $C0: the task popup; $20: the print
        beq @r                  ; spooler's playback, spool.s)
        ldx #0
        stx taskReq
        jsr OvlCall             ; (at the routine's end: OvlCall returns
        .byte 95, 0             ; to TaskCheck's caller, as wanted)
@r:     rts
        .segment "KEXT"

; TaskFind (OpenRecordFile, vlir.s): SysFindFile, then a file another
; task has open refused: X = FE_IN_TASK (module 98). (The table's own
; calls: init.s and module 8 call module 98 directly: TaskInit, entry
; 6, the table anew; TaskMany, entry 9, C set with several tasks.)
TaskFind:
        jsr SysFindFile
; TaskOpen (DeleteFile, RenameFile: filewrite.s), after a search: X its
; error, kept; X = 0: the file in dirEntryBuf refused when another task has
; it open, as above. r0-r3, r5 kept.
TaskOpen:
        txa
        bne TaskR
        jsr OvlCall
        .byte 98, 15
TaskR:  rts

taskReq:        .byte 0         ; $80: the popup asked for (TaskTick,
                                ; FE_TASK), $C0: a new task (FE_TASK)
taskHeld:       .byte 0         ; $80: the keys still held
        .segment "DATA"               ; (the driver area is full)
keyClick:       .byte 0         ; not 0: a click by CTRL and RETURN, the key still held
        .segment "KEXT"
taskCur:        .byte 0         ; this snapshot's slot
taskSP:         .byte 0         ; its stack pointer while it is away
taskName:       .res NAME_LEN   ; its application's permanent name (0:
                                ; the desktop; module 15 AppGate, module 0)
taskPal:        .byte 0         ; nonzero: this task set its own palette
                                ; (FE_PALETTE, palette.s; issue #19)

; ======================================================================

        .segment "OVL95"
        .scope Mod95

        jmp Popup               ; entry 0

Switch: jsr OvlCall             ; (module 96: to task A)
        .byte 96, 0
NewTask:
        jsr OvlCall             ; (module 96: a new task; no return)
        .byte 96, 3
Close:  jsr OvlCall             ; (module 98: task A closed)
        .byte 98, 0
Names:  jsr OvlCall             ; (module 98: the table to TBLBUF)
        .byte 98, 3
Draw:   jsr OvlCall             ; (module 97: the popup drawn)
        .byte 97, 0
KeysUp: jsr OvlCall             ; (module 97: the keys let go first)
        .byte 97, 3
ItemsOf:
        jsr OvlCall             ; (module 97: P_ITEMS, P_COUNT, P_SEL)
        .byte 97, 9
Session:
        jsr OvlCall             ; (module 131: item A, hibernate, reboot, fresh)
        .byte 131, 3
Ask:    jsr OvlCall             ; (module 131: "Close this task?"; Z set
        .byte 131, 0            ; for YES)
KeyPtr: jsr OvlCall             ; (module 99: CTRL and a cursor key or RETURN)
        .byte 99, 3
SpoolStep:
        jsr OvlCall             ; (module 109: a record of the print queue
        .byte 109, 0            ; played, spool.s)

; Popup: the screen's rows saved, the list drawn, keys and clicks until
; a choice or RUN/STOP; the screen given back, then the choice done.
Popup:  pha                     ; the spooler's playback: a record each
        jsr SpoolStep           ; pass ($20; with the popup's $80 and a key's
        pla                     ; $40 too: they took the bit's place)
        bmi @open
        asl a                   ; ($40 and a key: CTRL with it)
        bpl :+
        lsr a
        jsr KeyPtr
:       rts                     ; (the playback only)
@open:  and #$40                ; FE_TASK's new task: at once (its path
        beq @menu               ; waits at REQ for the new desktop)
        jsr Names
        jmp NewTask             ; (back in this task later)
@menu:  ldx #$22                ; the drawing state kept ($22-$38: the
@keep:  lda $00,x               ; pattern, the font, the mode, the
        pha                     ; window)
        inx
        cpx #$39
        bne @keep
        lda dispBufferOn
        pha
        lda #ST_WR_FORE
        sta dispBufferOn
        ldy #REU_STASH
        jsr ScreenOp
        jsr Names
        jsr UseSystemFont
        jsr ItemsOf
        lda #<pointerPic        ; the pointer: the design while the popup
        ldx #>pointerPic        ; is open (a program's own, geoPaint's
.if ::MACHINE = 64
        bit version             ; pencil, has its point elsewhere; the
        bvc :+                  ; popup keeps msePicPtr with $22-$38 and
        lda #<mousePicData      ; gives it back; irq.s PtrPic). In Wheels
        ldx #>mousePicData      ; mode (version $41) its entries lie over
:                               ; the design: the program's own (wheels.s)
.endif
        sta msePicPtr
        stx msePicPtr+1
        jsr PtrCopy
        jsr Draw
@loop:  cli
        jsr GetNextChar
        cmp #KEY_STOP
        beq @cancel
        cmp #CR
        beq @choose
        cmp #KEY_UP
        bne :+
        ldx P_SEL
        beq @loop
        dex
        jsr Select
        jmp @loop
:       cmp #KEY_DOWN
        bne @mouse
        ldx P_SEL
        inx
        cpx P_COUNT
        bcs @loop
        jsr Select
        jmp @loop
@mouse: lda pressFlag
        and #MOUSE_BIT
        beq @loop
        lda pressFlag
        and #$FF ^ MOUSE_BIT
        sta pressFlag
        lda mouseData
        bmi @loop               ; (a release)
        jsr ItemUnder
        bcs @cancel             ; (outside: as RUN/STOP)
        sta P_SEL
@choose:
        ldx P_SEL
        lda P_ITEMS,x
        sta P_CHOICE
        jmp @end
@cancel:
        lda #$FF
        sta P_CHOICE
@end:   jsr KeysUp              ; (the chosen task must not see RETURN
        ldy #REU_FETCH          ; still held as a new key: it opened
        jsr ScreenOp            ; the desktop's cursor entry; the user's
                                ; hand test 2026-12-05)
        pla
        sta dispBufferOn
        ldx #$38
@back:  pla
        sta $00,x
        dex
        cpx #$21
        bne @back
        lda P_CHOICE
        cmp #$FF
        beq @done
        cmp #ITEM_NEW
        bne :+
        jsr NoReq               ; (from the popup: nothing to open)
        jmp NewTask
@slot:  cmp taskCur
        beq @done
        jmp Switch              ; (back in this task: its BAM read again,
                                ; Fetch's Resync)
:       cmp #ITEM_CLOSE
        bcc @slot
        beq :+
        jmp Session             ; (its own answer; a tail call)
:       jsr Ask                 ; "Close this task?" (the user, 2026-11-25)
        bne @done
        lda taskCur
        jsr Close               ; (another task: switched to it, no return)
        jmp EnterDeskTop        ; the last one: its program ended, the desktop
@done:  rts

.if ::MACHINE = 128
PicOut: jsr OvlCall             ; (task128.s: the 80-column picture put away
        .byte 177, 0            ; and back)
PicIn:  jsr OvlCall
        .byte 177, 3
NoReq:  jsr OvlCall
        .byte 177, 9
.else
; NoReq: no path waiting for the new task (REQ's first byte 0).
NoReq:  lda #0
        sta P_TMP
        lda #<P_TMP
        sta r0L
        lda #>P_TMP
        sta r0H
        lda #<REQ
        sta r1L
        lda #>REQ
        sta r1H
        lda #1
        sta r2L
        lda #0
        sta r2H
        lda #SYS_BANK
        sta r3L
        ldy #REU_STASH
        jmp SysRAMOp
.endif

; Select: item X instead of P_SEL: the two rows inverted, the rest of the box
; stays (the user, 2026-12-25). Destroys A, X, Y, r2-r4.
Select: lda P_SEL
        stx P_SEL
        jsr @row
        lda P_SEL
@row:   tax                     ; (module 97's ItemBox: the same place)
        lda #FIRST_Y - 8
        clc
@m:     dex
        bmi :+
        adc #ROW_H
        bne @m                  ; (always)
:       sta r2L
        adc #ROW_H - 1
        sta r2H
        lda #BOX_CARD * 8 + 2
        sta r3L
        lda #(BOX_CARD + BOX_W) * 8 - 3
        sta r4L
.if ::MACHINE = 64
        lda #0
        sta r3H
.else
        lda #BOX_DOUBLE         ; (80 columns: twice the pixels)
        sta r3H
        lda #BOX_DOUBLE | BOX_ADD1
.endif
        sta r4H
        jmp InvertRectangle

; ItemUnder: A = the item under the pointer (C clear); C set: none.
ItemUnder:
        lda mouseXPos+1
.if ::MACHINE = 128
        bit graphMode           ; (80 columns: the box is twice as wide)
        bpl :+
        lsr a
        bne @no
        lda mouseXPos
        ror a
        jmp @x
:       cmp #0
.endif
        bne @no
        lda mouseXPos
@x:
        cmp #BOX_CARD * 8
        bcc @no
        cmp #(BOX_CARD + BOX_W) * 8
        bcs @no
        lda mouseYPos
        sec
        sbc #FIRST_Y - 8
        bcc @no
        ldx #0
@d:     cmp #ROW_H
        bcc :+
        sbc #ROW_H
        inx
        bne @d
:       cpx P_COUNT
        bcs @no
        txa
        clc
        rts
@no:    sec
        rts

; ScreenOp: Y = REU command: the popup's card rows of the bitmap and of
; the colour matrix <-> REU bank 1.
ScreenOp:
.if ::MACHINE = 128
        bit graphMode
        bpl :+
        cpy #REU_STASH
        beq PicOut
        bne PicIn               ; (always)
:
.endif
        sty P_TMP
        lda #<($A000 + BOX_ROW * 320)
        sta r0L
        lda #>($A000 + BOX_ROW * 320)
        sta r0H
        lda #<SCREEN_SAVE
        sta r1L
        lda #>SCREEN_SAVE
        sta r1H
        lda #<(BOX_ROWS * 320)
        sta r2L
        lda #>(BOX_ROWS * 320)
        sta r2H
        lda #SYS_BANK
        sta r3L
        jsr SysRAMOp
        lda #<(COLOR_MATRIX + BOX_ROW * 40)
        sta r0L
        lda #>(COLOR_MATRIX + BOX_ROW * 40)
        sta r0H
        lda #<COLOUR_SAVE
        sta r1L
        lda #>COLOUR_SAVE
        sta r1H
        lda #<(BOX_ROWS * 40)
        sta r2L
        lda #>(BOX_ROWS * 40)
        sta r2H
        ldy P_TMP
        jmp SysRAMOp

        .endscope

; ======================================================================

        .segment "OVL97"
        .scope Mod97

        jmp Draw                ; entry 0 (module 95)
        jmp OvKeysUp            ; entry 3 (module 95, the popup's end)
        jmp OvCommit            ; entry 6 (module 96, before a switch)
        jmp Items               ; entry 9 (module 95)

TEXT_X          = BOX_CARD * 8 + 12
KEYS_WAIT       = 100           ; frames at most (a key stuck: on anyway)

; OvCommit: an open VLIR file's changes to disk, as UpdateRecordFile (it
; stays open, and locked for the other tasks: NameOp), on the file's own
; drive: the program may have made another one current. When it has read
; another drive's header and BAM too (bamDrive), the file's drive's are
; read first and the other's again afterwards: UpdateRecordFile writes
; what is in memory, which put B's header on C (tests/engine/taskbam.py).
; Errors are ignored: the switch goes on (the application sees them at
; its next call). Destroys A, X, Y, r1, r4, r5.
OvCommit:
        lda indexTS
        beq @end                ; (none open)
        lda fileWritten
        beq @end                ; (nothing changed)
        lda curDrive
        pha
        lda bamDrive
        pha
        lda vlirDrive
        sta curDrive
        cmp bamDrive
        beq @own
        jsr GetDirHead
        txa
        bne @back               ; (not readable: nothing written)
@own:   jsr UpdateRecordFile
@back:  pla
        beq @cur                ; (no BAM read yet)
        cmp vlirDrive
        beq @cur
        sta curDrive
        jsr GetDirHead
@cur:   pla
        sta curDrive
@end:   rts

; OvKeysUp: until no key and no button of port 1 is held (the keyboard
; matrix with all columns driven), at most KEYS_WAIT frames; then the
; key queue emptied (KeyReset). The key that chose an item is otherwise
; still down when the chosen task runs on, and its keyboard state (as it
; was put away) takes it for a new key. Destroys A, X.
OvKeysUp:
        lda frameCount
        clc
        adc #KEYS_WAIT
        sta kuEnd
@w:     lda CPU_PORT
        pha
        lda #RAM_IO
        sta CPU_PORT
        lda #0
        sta $DC00
        ldx $DC01
        lda #$FF
        sta $DC00
        pla
        sta CPU_PORT
        cpx #$FF
        beq @up
        lda frameCount
        cmp kuEnd
        bne @w
@up:    jmp KeyReset
kuEnd:  .byte 0

; Items: P_ITEMS, P_COUNT and P_SEL (the current task) from TBLBUF: each
; used slot, new (not when all are used), close; hibernate, reboot and reboot fresh while the box has
; room (up to four tasks).
Items:  ldx #0
        stx P_COUNT
        stx P_SEL
@slot:  stx P_AT
        txa
        asl a
        asl a
        asl a
        asl a
        tay
        lda TBLBUF,y            ; (its used byte)
        beq :+
        txa
        cmp taskCur
        jsr @add
        bne :+
        dex
        stx P_SEL               ; (the current one selected)
:       ldx P_AT
        inx
        cpx #TASKS_MAX
        bcc @slot
.if ::MACHINE = 64
        cpx P_COUNT             ; (X = TASKS_MAX. All in use: no room for
                                ; another, nor for a tenth row in the box)
        beq @close
.endif
        lda #ITEM_NEW
        jsr @add
        cpx #2                  ; one task, the desktop: nothing to close
        bne @close              ; (its name empty; the user, 2026-11-25)
        lda taskCur
        asl a
        asl a
        asl a
        asl a
        tay
        lda TBLBUF + 1,y
        beq @session
@close: lda #ITEM_CLOSE
        jsr @add
@session:
.if ::MACHINE = 64               ; (the C128: four tasks at most)
        cpx #ITEMS_MOST - ITEMS_SESSION + 1
        bcs @end
.endif
        lda #ITEM_HIB
        jsr @add
        lda #ITEM_REBOOT
        jsr @add
        lda #ITEM_FRESH
@add:   php                     ; (keeps A and Z; X = the count after it)
        ldx P_COUNT
        sta P_ITEMS,x
        inx
        stx P_COUNT
        plp
@end:   rts

; Draw: the box (its cells dark grey on light grey), its frame, the
; title, each item (the current task with a "*"), the selection
; inverted. The table in TBLBUF, the items in P_ITEMS.
Draw:
.if ::MACHINE = 128
        jsr Box                 ; the colours of either screen
        ldx #r3
        jsr NormalizeX
        ldx #r4
        jsr NormalizeX
        lda #$BF
        bit graphMode
        bpl :+
        lda #BOX_80
:       jsr ColorRectangle
.else
        lda #<(COLOR_MATRIX + BOX_ROW * 40 + BOX_CARD)
        sta r0L
        lda #>(COLOR_MATRIX + BOX_ROW * 40 + BOX_CARD)
        sta r0H
        ldx #BOX_ROWS
@cr:    ldy #BOX_W - 1
        lda #$BF
@cc:    sta (r0),y
        dey
        bpl @cc
        lda r0L
        clc
        adc #40
        sta r0L
        bcc :+
        inc r0H
:       dex
        bne @cr
.endif
        lda #0
        jsr SetPattern
        jsr Box
        jsr Rectangle
        lda #$FF
        jsr FrameRectangle
        lda #<(TX_BASE + T_TASK_TITLE)
        sta r0L
        lda #>(TX_BASE + T_TASK_TITLE)
        sta r0H
        lda #BOX_ROW * 8 + 9
        jsr TextAt
        ldx #0
@item:  stx P_AT
        lda P_ITEMS,x
        bmi @word
        asl a                   ; its name in TBLBUF (after the used byte)
        asl a
        asl a
        asl a                   ; (C clear)
        adc #<(TBLBUF + 1)
        sta r0L
        lda #>(TBLBUF + 1)
        .assert >(TBLBUF + 1) = >(TBLBUF + TASKS_MAX * TBL_LEN), error, "task.s: the names across a page"
        sta r0H
        ldy #0                  ; an empty name: the desktop
        lda (r0),y
        bne @name
        lda #<(TX_BASE + T_TASK_DESKTOP)
        ldx #>(TX_BASE + T_TASK_DESKTOP)
        bne @wset
@word:  asl a                   ; (ITEM_NEW and up)
        tax
        lda WordT,x
        pha
        lda WordT + 1,x
        tax
        pla
@wset:  sta r0L
        stx r0H
@name:  lda P_AT
        jsr ItemY
        jsr TextAt
        ldx P_AT
        lda P_ITEMS,x
        cmp taskCur
        bne :+
        lda #<MarkT             ; (the current one)
        sta r0L
        lda #>MarkT
        sta r0H
        lda P_AT
        jsr ItemY
        ldx #TEXT_X - 7
        jsr TextX
:       ldx P_AT
        cpx P_SEL
        bne :+
        txa
        jsr ItemBox
        jsr InvertRectangle
:       ldx P_AT
        inx
        cpx P_COUNT
        bcc @item
        rts

; TextAt: the text at r0, baseline A, at TEXT_X. TextX: at x X.
TextAt: ldx #TEXT_X
TextX:  sta r1H
        stx r11L
        lda #0
        sta r11H
.if ::MACHINE = 128
        bit graphMode
        bpl :+
        asl r11L
        rol r11H
:
.endif
        jmp PutString

; ItemY: A = item A's baseline.
ItemY:  tax
        lda #FIRST_Y
@m:     dex
        bmi @end
        clc
        adc #ROW_H
        bne @m
@end:   rts

; ItemBox: r2-r4 = item A's row.
ItemBox:
        jsr ItemY
        sec
        sbc #8
        sta r2L
        clc
        adc #ROW_H - 1
        sta r2H
        lda #BOX_CARD * 8 + 2
        sta r3L
        lda #(BOX_CARD + BOX_W) * 8 - 3
        sta r4L
.if ::MACHINE = 64
        lda #0
        sta r3H
        sta r4H
.else
        lda #BOX_DOUBLE         ; (80 columns: twice the pixels)
        sta r3H
        lda #BOX_DOUBLE | BOX_ADD1
        sta r4H
.endif
        rts

; Box: r2-r4 = the popup.
Box:    lda #BOX_ROW * 8
        sta r2L
        lda #(BOX_ROW + BOX_ROWS) * 8 - 1
        sta r2H
        lda #BOX_CARD * 8
        sta r3L
        lda #(BOX_CARD + BOX_W) * 8 - 1
        sta r4L
.if ::MACHINE = 64
        lda #0
        sta r3H
        sta r4H
.else
        lda #BOX_DOUBLE         ; (80 columns: twice the pixels)
        sta r3H
        lda #BOX_DOUBLE | BOX_ADD1
        sta r4H
.endif
        rts

MarkT:          .byte "*", 0
WordT:          .word TX_BASE + T_TASK_NEW, TX_BASE + T_TASK_CLOSE
                .word TX_BASE + T_SYS_HIB, TX_BASE + T_SYS_REBOOT
                .word TX_BASE + T_SYS_FRESH

        .endscope

; ======================================================================

        .segment "OVL96"
        .scope Mod96

        jmp Switch              ; entry 0 (module 95: to slot A)
        jmp NewTask             ; entry 3 (module 95)
        jmp FetchTo             ; entry 6 (module 98: slot A's RAM, no return)

; Switch: to slot A: this task's name to the table, its VIC registers and
; its RAM to its bank (Away); then the other's RAM fetched (Fetch): the
; CPU goes on in the other task's copy of this code, takes that task's
; stack pointer and returns from that task's own Switch (or NewTask).
; Away must be called from this module directly: the stack below its
; pushes is what Fetch returns through. The palette (issue #19): the
; Ultimate's own while this task is away (PalLeave), the arriving task's
; own after Fetch (PalArrive). PalLeave and Commit first: a nested
; overlay call fetches this module's bytes anew, target included.
.if ::MACHINE = 64
Switch: jsr PalLeave            ; (A kept)
        pha
        jsr Commit
        pla
        sta target
        jsr Away
        jmp Fetch
.else
; The C128's: what a task is, is put away and fetched by the modules 177
; and 178 (task128.s). SnapOut returns 0, and 1 once more when another task
; has switched back to this one. The target is on the stack: nested overlay
; calls fetch this module's variables anew.
Switch: jsr PalLeave            ; (A kept)
        pha
        jsr Commit
        lda CPU_PORT
        pha
        php
        sei
        jsr Away
        bne Back
        jsr Target
        ; (falls into SnapIn)

SnapIn: jsr OvlCall             ; (slot A's session; no return here)
        .byte 178, 3
SnapOut:
        jsr OvlCall
        .byte 178, 0
PicOut: jsr OvlCall
        .byte 177, 0
PicArrive:
        jsr OvlCall
        .byte 177, 6

; Target: A = the slot below the flags, the CPU port and a return address.
Target: tsx
        lda $0105,x
        rts

; Back: this task again: its VIC-II registers, its screen, its flags and
; CPU port, then as on the C64.
Back:   lda taskCur
        ldy #REU_FETCH
        jsr VicOp
        jsr PicArrive
        plp
        pla
        sta CPU_PORT
        pla
        jsr Resync
        jmp PalArrive

; Away: this task's name to its table entry, its VIC-II registers, picture
; and memory to its slot. A (and Z): SnapOut's. Interrupts off.
Away:   lda taskCur
        jsr NameOp
        lda taskCur
        ldy #REU_STASH
        jsr VicOp
        jsr PicOut
        lda taskCur
        jmp SnapOut
.endif

PalLeave:
        jsr OvlCall             ; (module 149, palette.s)
        .byte 149, 3
PalArrive:
        jsr OvlCall             ; (module 149: its rts returns from Fetch's
        .byte 149, 6            ; caller, as Fetch's own rts did)

; Commit (module 173, taskcwd.s, which goes on to module 97): the current
; folder kept for this task, an open VLIR file's changes to disk. This
; module's variables are lost (a nested overlay call).
Commit: jsr OvlCall
        .byte 173, 0

; FetchTo (closing the current task, module 98): slot A's RAM fetched;
; this task is not stashed (no return).
FetchTo:
        jsr PalLeave            ; (the closed task's palette away; A kept)
.if ::MACHINE = 128
        sei
        jmp SnapIn
.else
        sta target
        sei
        ; (falls into Fetch)

; Fetch (interrupts off): slot target's RAM fetched inline (a subroutine
; could not return: the stack changes under it), then its stack, its
; VIC registers, its flags and CPU port (Away's), back to its caller.
Fetch:  lda target
        clc
        adc #TASK_BANK
        tax
        lda #RAM_IO
        sta CPU_PORT
        lda #0
        sta reuC64
        sta reuC64+1
        sta reuAddr
        sta reuAddr+1
        sta reuLen
        sta reuLen+1
        sta reuCtrl
        stx reuAddr+2
        lda #REU_FETCH_FF00
        sta reuCmd
        lda #RAM_ALL
        sta CPU_PORT
        lda REU_TRIGGER
        sta REU_TRIGGER
        ldx taskSP              ; (the other task's RAM from here on)
        txs
        lda taskCur
        ldy #REU_FETCH
        jsr VicOp
        plp
        pla
        sta CPU_PORT
        jsr Resync              ; (the drives and the BAM as they are now,
        jmp PalArrive           ; #91, #95; and back to the caller)
.endif

; Resync: module 173 (taskcwd.s: this task's current folder back), which
; goes on to module 169 (enginecompact.s): the drives' state from the REU
; mount table; this task's snapshot holds it as it was when it left, and
; drives may have been mounted, resized or moved together meanwhile.
Resync: jsr OvlCall
        .byte 173, 3

.if ::MACHINE = 64
; Away: this task's name to its table entry; its CPU port and flags
; pushed and its stack pointer kept (Fetch takes them back), its VIC
; registers and RAM stashed to its slot. Interrupts off from here.
Away:   pla                     ; (our return address: kept across)
        sta ret
        pla
        sta ret+1
        lda CPU_PORT
        pha
        php
        sei
        tsx
        stx taskSP
        lda taskCur             ; its name to the table
        jsr NameOp
        lda taskCur
        ldy #REU_STASH
        jsr VicOp
        lda taskCur             ; all 64 KB to its bank
        clc
        adc #TASK_BANK
        tax
        lda #RAM_IO
        sta CPU_PORT
        lda #0
        sta reuC64
        sta reuC64+1
        sta reuAddr
        sta reuAddr+1
        sta reuLen
        sta reuLen+1
        sta reuCtrl
        stx reuAddr+2
        lda #REU_STASH_FF00
        sta reuCmd
        lda #RAM_ALL
        sta CPU_PORT
        lda REU_TRIGGER
        sta REU_TRIGGER
        lda #RAM_IO
        sta CPU_PORT
        lda ret+1
        pha
        lda ret
        pha
        rts
.endif

; NewTask: a free slot (the table in TBLBUF, Names done by module 95)
; used: this task stashed, the desktop started in the new one (no
; return here: this task resumes by returning from NewTask's caller).
; None free: back.
NewTask:
        jsr PalLeave            ; (both first: see Switch; the palette
        jsr Commit              ; back on @none)
        ldx #0
        lda legacyFirst
        sta base                 ; (slot X's legacy area: + X * size)
@f:     cpx taskSlots           ; (tasks=, and while the areas fit below
        bcs @none               ; bank 256)
        lda base
        clc
        adc ramExpSize
        bcc :+
        bne @none               ; (past bank 255)
:       txa
        asl a
        asl a
        asl a
        asl a
        tay
        lda TBLBUF,y
        beq @got
        lda base
        clc
        adc ramExpSize
        sta base
        inx
        cpx #TASKS_MAX
        bcc @f
@none:  jmp PalArrive
@got:
.if ::MACHINE = 64
        stx target
        jsr Away
.else
        txa                     ; (as Switch; P_TMP outlives the calls)
        pha
        lda base
        sta P_TMP
        lda CPU_PORT
        pha
        php
        sei
        jsr Away
        beq :+
        jmp Back
:       jsr Target
        sta target
        lda P_TMP
        sta base
        lda #RAM_ALL            ; (the kernal's own configuration)
        sta CPU_PORT
.endif
        lda #0                  ; (the new one: no file open, no name, no
        sta indexTS             ; palette of its own: its desktop sets the
        sta taskName            ; theme's)
        sta taskPal
        lda base                 ; its own legacy REU area (reu.s)
        sta legacyBase
        lda target              ; the new one: used
        sta taskCur
        jsr NameOp
        lda guSafe              ; (its desktop, also with start=gush; #81)
        and #$FF - SHELL_ON
        sta guSafe
        cli
        jmp EnterDeskTop

; NameOp: slot A in the table (REU bank 1): used, with this task's name.
NameOp: asl a
        asl a
        asl a
        asl a
        clc
        adc #<TABLE
        sta r1L
        lda #>TABLE
        sta r1H
        lda #1                  ; used; with a VLIR file open: $80 + its
        ldx indexTS             ; drive, its index block in the last two
        beq :+                  ; bytes (module 98, Locked)
        lda vlirDrive
        ora #$80
:       sta nameBuf
        lda indexTS
        sta nameBuf + TBL_LEN - 2
        lda indexTS+1
        sta nameBuf + TBL_LEN - 1
        ldx #NAME_LEN - 1
@c:     lda taskName,x
        sta nameBuf + 1,x
        dex
        bpl @c
        lda #<nameBuf
        sta r0L
        lda #>nameBuf
        sta r0H
        lda #TBL_LEN
        sta r2L
        lda #0
        sta r2H
        lda #SYS_BANK
        sta r3L
        ldy #REU_STASH
        jmp SysRAMOp

; VicOp: A = slot, Y = REU command: the VIC's registers <-> its place in
; REU bank 1 (I/O in meanwhile).
VicOp:  sty tmp
        asl a                   ; * 48: * 16 * 3
        asl a
        asl a
        asl a
        sta r1L
        asl a
        clc
        adc r1L
        clc
        adc #<VICS
        sta r1L
        lda #>VICS
        adc #0
        sta r1H
        lda #<$D000
        sta r0L
        lda #>$D000
        sta r0H
        lda #VIC_LEN
        sta r2L
        lda #0
        sta r2H
        lda #SYS_BANK
        sta r3L
        lda CPU_PORT
        pha
        lda #RAM_IO
        sta CPU_PORT
        ldy tmp
        jsr SysRAMOp
        pla
        sta CPU_PORT
        rts

target:         .byte 0
.if ::MACHINE = 64
ret:            .word 0
.endif
tmp:            .byte 0
base:           .byte 0         ; (NewTask: the slot's legacy area)
nameBuf:        .res ::TBL_LEN

        .endscope

; ======================================================================

        .segment "OVL98"
        .scope Mod98

        jmp Close               ; entry 0 (module 95: slot A closed)
        jmp Names               ; entry 3 (module 95: the table to TBLBUF)
        jmp Init                ; entry 6 (TaskInit)
        jmp Many                ; entry 9 (TaskMany)
        jmp Locked              ; entry 12 (the file engine: locked, or
                                ; open in another task)
        jmp InTask              ; entry 15 (TaskFind, module 54: open in
                                ; another task)

FetchTo:
        jsr OvlCall             ; (module 96: slot A's RAM; no return)
        .byte 96, 6

; Close: slot A closed. The current task: another used slot's RAM
; fetched (the last one stays); another slot: only freed.
Close:  sta target
        jsr Names
        lda target
        cmp taskCur
        beq @self
        jmp Free
@self:  ldx #0                  ; another used slot
@o:     cpx taskCur
        beq @next
        txa
        jsr Entry
        ldy #0
        lda (r0),y
        bne @got
@next:  inx
        cpx #TASKS_MAX
        bcc @o
        rts                     ; (the last one: stays)
@got:   txa                     ; (on the stack: Free's nested overlay
        pha                     ; call, lend.s, fetches this module anew)
        lda taskCur
        jsr Free
        pla
        jmp FetchTo

.if ::MACHINE = 64
        .import LendFree
.else
LendFree:                               ; (lend.s; a stub may lie in the module
        jsr OvlCall                     ; that calls it)
        .byte 151, 3
.endif

; Free: slot A's used byte 0 in the table; what its program borrowed
; back to the pool (lend.s, a nested overlay call: module variables set
; before Free are lost after it).
Free:   pha
        tax
        jsr LendFree
        pla
        jsr EntryReu
        lda #0
        sta TBLBUF
        lda #1
        sta r2L
        ldy #REU_STASH
        jmp TblOp

; EntryReu: r1 = slot A's entry in REU bank 1.
EntryReu:
        asl a
        asl a
        asl a
        asl a
        clc
        adc #<TABLE
        sta r1L
        lda #>TABLE
        sta r1H
        rts

; TblOp: Y = REU command, r1, r2L set: TBLBUF <-> REU bank 1.
TblOp:  lda #<TBLBUF
        sta r0L
        lda #>TBLBUF
        sta r0H
TblOp1: lda #0
        sta r2H
        lda #SYS_BANK
        sta r3L
        jmp SysRAMOp

; Names: the whole table to TBLBUF (the current task: used, its own
; name from RAM).
Names:  lda #<TABLE
        sta r1L
        lda #>TABLE
        sta r1H
        lda #TASKS_MAX * TBL_LEN
        sta r2L
        ldy #REU_FETCH
        jsr TblOp
        lda taskCur
        jsr Entry
        ldy #NAME_LEN
@c:     lda taskName - 1,y
        sta (r0),y
        dey
        bne @c
        lda #1
        sta (r0),y
        rts

; Entry: r0 = slot A's entry in TBLBUF.
Entry:  asl a
        asl a
        asl a
        asl a
        clc
        adc #<TBLBUF
        sta r0L
        lda #>TBLBUF
        adc #0
        sta r0H
        rts

; Init: the table cleared, the current task the only one, no request (REQ).
Init:   ldx #TASKS_MAX * TBL_LEN - 1
        lda #0
@z:     sta TBLBUF,x
        dex
        bpl @z
        lda taskCur             ; (its used byte and name)
        jsr Entry
        ldy #NAME_LEN
@c:     lda taskName - 1,y
        sta (r0),y
        dey
        bne @c
        lda #1
        sta (r0),y
        lda #<TABLE
        sta r1L
        lda #>TABLE
        sta r1H
        lda #TASKS_MAX * TBL_LEN
        sta r2L
        ldy #REU_STASH
        jsr TblOp
        lda #0                  ; no path waiting for a new task either:
        sta TBLBUF              ; after power-on the REU holds noise, and
        lda #<REQ               ; the desktop took it for one (#55)
        sta r1L
        lda #>REQ
        sta r1H
        lda #1
        sta r2L
        ldy #REU_STASH
        jmp TblOp

; Many: C set when more than one slot is used; A = the span, the
; highest used slot + 1 (hibernation saves slots 0 to span - 1), X =
; their legacy REU banks (span * ramExpSize).
Many:   jsr Names
        ldx #0
        stx tmp
@c:     txa
        jsr Entry
        ldy #0
        lda (r0),y
        beq :+
        inc tmp
        stx target              ; (the highest used one)
:       inx
        cpx #TASKS_MAX
        bcc @c
        ldx target
        inx
        stx target
        lda #0                  ; X: the span's legacy banks
@l:     clc
        adc ramExpSize
        dex
        bne @l
        tax
        lda tmp
        cmp #2
        lda target              ; (A: the span; C as above)
        rts

; Locked: dirEntryBuf's file write-protected (X = WR_PR_ON) or open in
; another task (InTask). InTask: X = FE_IN_TASK when another slot's
; entry holds a VLIR file open on curDrive whose index block is the
; entry's first block (NameOp); else X = 0. r0-r3 kept.
Locked: ldx #WR_PR_ON
        lda dirEntryBuf
        and #$40
        beq InTask
        rts
InTask: ldx #7
@sv:    lda r0L,x
        sta regs,x
        dex
        bpl @sv
        lda #0
        sta tmp
@s:     lda tmp
        cmp taskCur
        beq @n
        jsr EntryReu
        lda #<lockBuf
        sta r0L
        lda #>lockBuf
        sta r0H
        lda #TBL_LEN
        sta r2L
        ldy #REU_FETCH
        jsr TblOp1
        lda lockBuf
        bpl @n
        and #$7F
        cmp curDrive
        bne @n
        lda lockBuf + TBL_LEN - 2
        cmp dirEntryBuf + OFF_DE_TR_SC
        bne @n
        lda lockBuf + TBL_LEN - 1
        cmp dirEntryBuf + OFF_DE_TR_SC + 1
        bne @n
        ldx #FE_IN_TASK
        bne @out
@n:     inc tmp
        lda tmp
        cmp #TASKS_MAX
        bcc @s
        ldx #0
@out:   ldy #7
@rs:    lda regs,y
        sta r0L,y
        dey
        bpl @rs
        txa                     ; (Z as X, as after the engine's txa)
        rts

target:         .byte 0
tmp:            .byte 0
regs:           .res 8
lockBuf:        .res ::TBL_LEN

        .endscope

; ======================================================================

        .segment "OVL99"
        .scope Mod99

        jmp FeTask              ; entry 0 (FE_TASK, the file engine)
        jmp KeyPointer          ; entry 3

; KeyPointer (entry 3, from module 95): A = $40 + a key held with CTRL (keyboard.s KeyPost). A
; cursor key moves the pointer, two dots, eight while it repeats (in 80 columns twice as far
; to the sides); RETURN is the left button, held as long as the key. Any other key goes on to
; the program. For who has no mouse at hand (the user, 2026-12-31). Destroys A, X, Y.
STEP            = 2
STEP_FAST       = 8
REPEAT_RATE     = 3             ; (keyboard.s)
KeyPointer:
        and #$1F
        ldy #STEP
        ldx repeatCount
        cpx #REPEAT_RATE + 1
        bcs :+
        ldy #STEP_FAST
:       sty step
        php
        sei
        cmp #CR
        beq @click
        cmp #KEY_UP
        beq @up
        cmp #KEY_DOWN
        beq @down
        cmp #KEY_LEFT
        beq @left
        cmp #KEY_RIGHT
        beq @right
        jsr QueueKey
@end:   plp
        rts
@click: bit mouseOn             ; (no pointer: nothing to click with)
        bpl @end
        lda keyClick
        bne @end                ; (the key repeats: still held)
        sta mouseData
        inc keyClick
        lda pressFlag
        ora #MOUSE_BIT
        sta pressFlag
        plp
        rts
@up:    lda mouseYPos           ; past an edge as the mouse's driver does it:
        sec                     ; $FF, off the top; the kernal puts it right
        sbc step
        bcs @y
        lda #$FF
        bne @y                  ; (always)
@down:  lda mouseYPos
        clc
        adc step
        cmp #SC_PIX_HEIGHT
        bcc @y
        lda #SC_PIX_HEIGHT
@y:     sta mouseYPos
        plp
        rts
@left:  jsr Wide
        lda mouseXPos
        sec
        sbc step
        sta mouseXPos
        bcs @end
        dec mouseXPos+1
        plp
        rts
@right: jsr Wide
        clc
        adc mouseXPos
        sta mouseXPos
        bcc @end
        inc mouseXPos+1
        plp
        rts

; Wide: A = step, doubled in 80 columns.
Wide:
.if ::MACHINE = 128
        bit graphMode
        bpl :+
        asl step
:
.endif
        lda step
        rts
step:   .byte 0

; FE_TASK (docs/design/FILE_ENGINE.md): Y = 0: A = the tasks running. 1: the
; popup asked for (it opens at MainLoop's end, outside the engine call:
; it would use the engine's work area). 2: a new task that opens the
; path at r0 (the desktop's "open in new task"; FE_NO_TASK when no slot
; is free). 3: the path waiting for this new task to r0 (REQ_LEN bytes;
; A = its first byte, 0: none), then no longer waiting. 4: the path at r0
; left for the next desktop that starts, in this task (the desktop's
; ModeGo, C128). X = 0 or the error. Not through module 98: its table copy (TBLBUF) lies in the
; engine's work area.
FeTask: cpy #1
        bcc Count
        bne @new
        lda #$80
        sta taskReq
        bne @ok                 ; (always)
@new:   cpy #3
        beq @take
        bcs @leave
        jsr Count               ; 2: a free slot?
        sta tmp
        jsr Usable
        cmp tmp
        bcc @full
        beq @full
        lda #$C0
        sta taskReq
@leave: ldy #REU_STASH          ; the path to REQ
        jsr ReqOp
@ok:    ldx #0
        rts
@full:  ldx #FE_NO_TASK
        rts
@take:  ldy #REU_FETCH
        jsr ReqOp
        lda #0                  ; no longer waiting
        sta tmp
        lda #<tmp
        sta r0L
        lda #>tmp
        sta r0H
        lda #1
        sta r2L
        ldy #REU_STASH
        jsr Sys
        lda argR0
        sta r0L
        lda argR0+1
        sta r0H
        ldy #0
        lda (r0),y
        ldx #0
        rts

; ReqOp: Y = REU command: the caller's r0 (REQ_LEN bytes) <-> REQ.
ReqOp:  lda argR0
        sta r0L
        lda argR0+1
        sta r0H
        lda #REQ_LEN
        sta r2L
Sys:    lda #<REQ
        sta r1L
        lda #>REQ
        sta r1H
        lda #0
        sta r2H
        lda #SYS_BANK
        sta r3L
        jmp SysRAMOp

; Count: A = the slots in use (each entry's first byte), X = 0.
Count:  lda #0
        sta tmp
        sta slot
@s:     lda slot
        asl a
        asl a
        asl a
        asl a
        sta r1L
        lda #>TABLE
        sta r1H
        lda #<used
        sta r0L
        lda #>used
        sta r0H
        lda #1
        sta r2L
        lda #0
        sta r2H
        lda #SYS_BANK
        sta r3L
        ldy #REU_FETCH
        jsr SysRAMOp
        lda used
        beq :+
        inc tmp
:       inc slot
        lda slot
        cmp #TASKS_MAX
        bcc @s
        lda tmp
        ldx #0
        rts

; Usable: A = the slots that can be used: up to taskSlots, while their
; legacy areas fit below bank 256 (as module 96's NewTask).
Usable: ldx #0
        lda legacyFirst
@u:     cpx taskSlots
        bcs @end
        clc
        adc ramExpSize
        bcc :+
        bne @end                ; (past bank 255)
:       inx
        cpx #TASKS_MAX
        bcc @u
@end:   txa
        rts

tmp:            .byte 0
slot:           .byte 0
used:           .byte 0

        .endscope

; ======================================================================

        .segment "OVL131"               ; overlay module 131: the close
        .scope Mod131                   ; question (module 95's Ask), and
                                        ; Session: hibernate now, reboot

        jmp AskClose            ; entry 0

        ; entry 3 (falls into Session)

; Session: item A, "hibernate now", "reboot" or "reboot fresh", as the desktop's GeoUltra
; menu (desktop.s Ov_MHibernate, Ov_MReboot, Ov_MFresh; FE_REBOOT, enginesys.s): the
; session saved and "you can switch off now", or resumed by the restart. A
; resume comes back here too (A = 1): nothing to show. An error: a box.
; "Fresh" drops the session, all tasks, so it asks first.
Session:
        cmp #ITEM_FRESH
        bne :+
        ldy #fresh - templates
        jsr AskBox
        bne @end                ; (not Yes)
        lda #ITEM_FRESH
:       eor #$FF                ; Y = 2: saved, 1: saved and restarted,
        sec                     ; 0: restarted afresh
        adc #ITEM_FRESH
        tay
        lda #FE_REBOOT
        jsr FileEngine
        ldy #notSaved - templates
        cpx #0
        bne AskBox
        tax
        bne @end
        ldy #saved - templates
        bne AskBox              ; (always)
@end:   rts

; AskClose: "Close this task?", the current task's program (TBLBUF, the
; table's copy; "the desktop" when its name is empty), "Changes not saved
; are lost.", YES and NO. Z set for YES. Built in the stack page above the
; stack pointer, as sysdrive.s OvRefused: DoDlgBox calls overlays, which
; replace this module's bytes. The screen under the box kept and given
; back here, and RecoverVector a no-op meanwhile: DoDlgBox's own recovery
; called the program's RecoverVector (geoWrite's redraw, which needs its
; own state) from the popup, and after No the box stayed and GeoUltra was
; unstable (the user's hand test 2026-11-27; module 131 since then, with
; this). Destroys A, X, Y, r0-r4. AskBox: the box at templates + Y the same
; way (only the first one has a name).
AskClose:
        ldy #0
AskBox: sty askAt
.if ::MACHINE = 128
        lda hibLimit            ; no automatic save while the box is open: it
        pha                     ; would put the picture with the box where
        lda #0                  ; DlgScreen keeps the one without (slot bank
        sta hibLimit            ; B, task128.s Out)
.endif
        lda RecoverVector       ; the program's recovery set aside
        pha
        lda RecoverVector+1
        pha
        lda #<NoRecover
        sta RecoverVector
        lda #>NoRecover
        sta RecoverVector+1
        lda askAt               ; (a nested call takes this module's bytes)
        pha
        ldy #REU_STASH          ; the screen under the box kept
        jsr DlgScreen
        jsr DlgColours          ; its cells in the programs' colours (the
                                ; desktop's showed through; given back
                                ; with the screen below)
        pla
        sta askAt
        tsx                     ; ASK_LEN bytes of stack room
        txa
        sec
        sbc #ASK_LEN
        tax
        txs
        inx
        stx r0L                 ; r0 = the block ($0100 + SP + 1)
        lda #>$0100
        sta r0H
        ldx askAt
        ldy #0
@copy:  lda templates,x
        sta (r0),y
        inx
        iny
        cpy #ASK_FIXED
        bcc @copy
        lda askAt
        bne @ask
        lda taskCur             ; the name after the fixed part
        asl a
        asl a
        asl a
        asl a
        tax
        ldy #ASK_FIXED
@name:  lda TBLBUF + 1,x
        sta (r0),y
        beq @named
        inx
        iny
        cpy #ASK_FIXED + NAME_LEN
        bcc @name
        lda #0
        sta (r0),y
@named: cpy #ASK_FIXED          ; empty: "the desktop", by its number as
        beq @ask                ; the template has it
        ldy #ASK_NAME           ; else its place in the copy (the block
        clc                     ; ends at most at $01FF: no carry)
        lda r0L
        adc #ASK_FIXED
        sta (r0),y
        iny
        lda #>$0100
        sta (r0),y
@ask:   jsr DoDlgBox
        tsx                     ; the room given back
        txa
        clc
        adc #ASK_LEN
        tax
        txs
        lda r0L
        pha
        ldy #REU_FETCH          ; the screen given back
        jsr DlgScreen
        pla
        tax
        pla                     ; the program's recovery again
        sta RecoverVector+1
        pla
        sta RecoverVector
.if ::MACHINE = 128
        pla
        sta hibLimit
.endif
        cpx #YES
        rts

askAt:          .byte 0
templates:
askTemplate:    .byte DEF_DB_POS | 1
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_1_Y + 6
                .word TX_BASE + T_TASK_ASK_1
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_2_Y + 6
ASK_NAME        = * - askTemplate
                .word TX_BASE + T_TASK_ASK_DESK
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_3_Y + 6
                .word TX_BASE + T_TASK_ASK_2
                .byte YES, DBI_X_0, DBI_Y_2
                .byte NO, DBI_X_2, DBI_Y_2
                .byte 0
ASK_FIXED       = * - askTemplate
ASK_LEN         = ASK_FIXED + NAME_LEN + 1

saved:          .byte DEF_DB_POS | 1    ; (desktop.s SavedDlg, FailDlg)
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_1_Y + 6
                .word TX_BASE + T_SAVED_1
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_2_Y + 6
                .word TX_BASE + T_SAVED_2
                .byte OK, DBI_X_2, DBI_Y_2
                .byte 0
fresh:          .byte DEF_DB_POS | 1    ; (FreshDlg)
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_1_Y + 6
                .word TX_BASE + T_FRESH_1
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_2_Y + 6
                .word TX_BASE + T_FRESH_2
                .byte YES, DBI_X_0, DBI_Y_2
                .byte NO, DBI_X_2, DBI_Y_2
                .byte 0
notSaved:       .byte DEF_DB_POS | 1
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_1_Y + 6
                .word TX_BASE + T_NOT_SAVED_1
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_2_Y + 6
                .word TX_BASE + T_NOT_SAVED_2
                .byte OK, DBI_X_2, DBI_Y_2
                .byte 0

        .include "dlgcolour.inc"

; DlgScreen: Y = REU_STASH or REU_FETCH: card rows DLG_ROW to DLG_ROW +
; BOX_ROWS - 1 of the bitmap and their colour cells to or from the
; popup's save area (free again: the popup gave its rows back before the
; question). Those rows hold a DEF_DB_POS dialog with its shadow (y 32 to
; 135). Destroys A, X, r0-r3.
DLG_ROW         = 4
DlgScreen:
.if ::MACHINE = 128
        bit graphMode
        bpl :++
        cpy #REU_STASH
        bne :+
        jsr OvlCall             ; (task128.s: the whole picture; a tail
        .byte 177, 0            ; call: it returns to DlgScreen's caller)
:       jsr OvlCall
        .byte 177, 3
:
.endif
        sty P_TMP
        lda #<($A000 + DLG_ROW * 320)
        sta r0L
        lda #>($A000 + DLG_ROW * 320)
        sta r0H
        lda #<SCREEN_SAVE
        sta r1L
        lda #>SCREEN_SAVE
        sta r1H
        lda #<(BOX_ROWS * 320)
        sta r2L
        lda #>(BOX_ROWS * 320)
        sta r2H
        lda #SYS_BANK
        sta r3L
        jsr SysRAMOp
        lda #<(COLOR_MATRIX + DLG_ROW * 40)
        sta r0L
        lda #>(COLOR_MATRIX + DLG_ROW * 40)
        sta r0H
        lda #<COLOUR_SAVE
        sta r1L
        lda #>COLOUR_SAVE
        sta r1H
        lda #<(BOX_ROWS * 40)
        sta r2L
        lda #>(BOX_ROWS * 40)
        sta r2H
        ldy P_TMP
        jmp SysRAMOp

        .endscope

        .segment "KCODE"

; NoRecover: RecoverVector while the close question is shown (module 131
; gives the screen back itself). Resident: DoDlgBox calls it while its
; own modules are in the slot.
NoRecover:
        rts
