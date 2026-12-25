; GeoUltra Settings: the REU and Tasks pages (overlay 6, ovl.s;
; docs/design/SETTINGS.md; the user's decisions of 2026-11-14 and
; 2026-12-13). The REU page: a map of the 16 MB REU as a 16 x 16 grid,
; one 8 x 8 cell per 64 KB bank coloured by its use (the system and its
; fonts, drives A-D, the file engine, the tasks' own REU, the print
; queue, free; banks not in use hatched), a legend beside it, and two
; steppers: the area for programs' REU and the print queue at the top
; ([system] reu=4-8 MB, 6 by default; the drives get the rest, said
; beside it) and the print queue's part of it that is never lent (spool=
; 128 KB-2 MB, 1 MB by default). The Tasks page: the task slots (tasks=
; 1-8), each slot's own REU (legacy= 512 KB-4 MB) and a program's REU at
; most with what it borrows from the area while it runs (reumax=
; 512 KB-4 MB, 2 MB by default; the kernal's lend.s). The slots' own REU
; and the queue's part must fit the area; everything from the next
; fresh start (the kernal's mount.s and spool.s read it). Own design and
; code.

        .include "geos.inc"
        .include "engine.inc"
        .include "settings.inc"
        .include "texts.inc"

        .import ButtonDraw, OnButton, IniFind, IniSet, IniDel, dirty, NoRoom
        .import FileEngine, UseSettings
        .import Phrase, Arg, Notes, TextWidth
        .importzp vp
        .export Ov_ReuDraw, Ov_ReuPress, Ov_TasksDraw, Ov_TasksPress

GRID_CARD       = PAGE_CARD + 1 ; the grid: cards 12-27, rows 2-17
GRID_ROW        = 2
LEG_CARD        = GRID_CARD + 17 ; the legend: a colour cell, its text
LEG_X           = (LEG_CARD + 1) * 8 + 3
STEP_Y          = 156           ; the REU page's steppers' baselines: the
STEP2_Y         = 170           ; area, then the queue (the page's presses
                                ; end at y 171, its line at 176)
SPOOL_BANK      = 27            ; the queue: banks 27-28, then the top
COL_SPOOL       = 14            ; light blue
SPOOL_N         = 5             ; its part never lent: 128 KB to 2 MB
COL_SYS         = 11            ; dark grey
COL_LEGACY      = 7             ; yellow
COL_FREE        = 1             ; white
HATCH           = $80           ; (in a bank's use: not in use)
TASKS_MAX       = 8             ; task slots; on the C128 four, with two
TASKS_MAX_128   = 4             ; memory banks each (the kernal's task128.s)
c128Flag        = $C013         ; the info block: $80 on a C128
AREA_N          = REU_AREA_MAX - REU_AREA_MIN + 1
DEF_AREA        = REU_AREA_MB - REU_AREA_MIN ; (areas: 0-4, 4-8 MB)
DEF_TASKS       = 4             ; the keys left out: 4 slots of 512 KB,
DEF_SIZE        = 0             ; a program up to 2 MB, the queue's 1 MB
DEF_MAX         = 2             ; (the kernal's defaults: reu.s,
DEF_SPOOL       = 3             ; spool.s; sizes 0-3: 8 << n banks)
PATTERN_HALF    = 2             ; GEOS's 50% pattern
V_AREA          = 0             ; the values: vals + V_* (area, tasks,
V_TASKS         = 1             ; size, maxi, spool)
V_SIZE          = 2
V_MAX           = 3
V_SPOOL         = 4
V_N             = 5
guDecimal       = $C0EF         ; the info block: the sign in 7.3 (gettext.s)

.if COLS80
        .import flushDue
.endif
        .segment "OV6"

; Ov_ReuDraw: the values read, the grid, the legend, the steppers.
Ov_ReuDraw:
        jsr ReadVals
        jsr Map
        jsr Grid
        jsr Legend
        jsr Place
        lda #<ReuBtns
        ldx #>ReuBtns
        ldy #REU_BTNS
        jsr Buttons
        lda #<(TX_BASE + T_REU_AREA)
        ldx #>(TX_BASE + T_REU_AREA)
        ldy #STEP_Y
        jsr AtLabel
        lda #<(TX_BASE + T_REU_QUEUE)
        ldx #>(TX_BASE + T_REU_QUEUE)
        ldy #STEP2_Y
        jsr AtLabel
        lda #<(TX_BASE + T_REU_NEVER_LENT)
        ldx #>(TX_BASE + T_REU_NEVER_LENT)
        ldy #STEP2_Y
        jsr AtRight
        jmp ReuValues

; Place: dx = how far the steppers and what is right of them move for their
; labels (0 when these fit before them), labelX = the labels' x (then at
; the page's edge); the buttons' records with it (fetched anew with the
; overlay: always from their first places). Destroys A, X, Y, r0.
Place:  lda #<(TX_BASE + T_REU_AREA)
        ldx #>(TX_BASE + T_REU_AREA)
        jsr @width
        sta tmp
        lda #<(TX_BASE + T_REU_QUEUE)
        ldx #>(TX_BASE + T_REU_QUEUE)
        jsr @width
        cmp tmp                 ; the wider one
        bcs :+
        lda tmp
:       cmp #MINUS_X - LABEL_X - 2
        bcc @end                ; (they fit)
        ldx #LABEL_LEFT
        stx labelX
        clc
        adc #<(LABEL_LEFT + 3 - MINUS_X)
        bpl :+
        lda #0
:       sta dx
        clc
        adc #<MINUS_X
        sta BAreaDn
        sta BSpoolDn
        lda dx
        clc
        adc #<PLUS_X
        sta BAreaUp
        sta BSpoolUp
@end:   rts
@width: sta r0L
        stx r0H
        jmp TextWidth
        .assert MINUS_X < 256 && PLUS_X + 30 < 256, error, "preu.s: the steppers in the first 256 pixels"

; Ov_ReuPress: the area's or the queue's [-] or [+]: changed when the
; slots' own REU and the queue's part still fit, written, drawn again.
Ov_ReuPress:
        jsr Place
        lda #<ReuBtns
        ldx #>ReuBtns
        ldy #REU_BTNS
        jsr Pressed
        bcs @end
        tax                     ; 0 area -, 1 area +, 2 queue -, 3 +
        lda AreaOps,x           ; (the variable and the step)
        jsr Step
        bcs @end
        jsr WriteVals
        jmp Ov_ReuDraw
@end:   rts

; Ov_TasksDraw: the three steppers and the notes.
Ov_TasksDraw:
        jsr ReadVals
        lda #<TaskBtns
        ldx #>TaskBtns
        ldy #TASK_BTNS
        jsr Buttons
        ldx #2
@l:     stx at
        lda TLabelLo,x
        pha
        lda TLabelHi,x
        tax
        pla
        jsr TaskLabel
        ldx at
        dex
        bpl @l
        lda #<TaskNotes
        ldx #>TaskNotes
        jsr Notes
        jmp TaskValues

; Ov_TasksPress: a stepper's [-] or [+].
Ov_TasksPress:
        lda #<TaskBtns
        ldx #>TaskBtns
        ldy #TASK_BTNS
        jsr Pressed
        bcs @end
        tax                     ; 0/1 tasks, 2/3 own REU, 4/5 at most
        lda TaskOps,x
        jsr Step
        bcs @end
        jsr WriteVals
        jmp Ov_TasksDraw
@end:   rts

; Step: A = a stepper's operation: bits 0-2 the variable (vals + n),
; bit 7 up (else down). The value moved by one within its range (VMin,
; VMax per variable); C set when it stayed (at its end, or the slots'
; own REU and the queue's part would no longer fit the area). An own REU
; above "at most" lifts that too; "at most" below the own REU stays.
Step:   pha
        and #7
        tax
        stx which
        pla
        bmi @up
        lda vals,x
        cmp VMin,x
        beq @no
        dec vals,x
        jmp @check
@up:    lda vals,x
        cmp VMax,x
        beq @no
        inc vals,x
@check: jsr Fits
        bcs @undo
        lda size                ; at most >= own
        cmp maxi
        bcc @ok
        beq @ok
        ldx which
        cpx #V_MAX
        beq @undo
        sta maxi                ; (an own REU above it lifts it)
@ok:    clc
        rts
@undo:  jsr ReadVals            ; (as it was)
@no:    sec
        rts

; Fits: C clear when the slots' own REU (size x tasks) and the queue's
; part that is never lent (spool) fit the area (areaBanks).
Fits:   jsr Areas
        jsr Used
        bcs @no                 ; (more than 255 banks)
        ldx spool
        clc
        adc SpoolBanks,x
        bcs @no
        sec
        sbc #2                  ; (its own two banks are outside the area)
        clc                     ; (C clear: used <= the area's banks)
        sbc areaBanks
        rts
@no:    sec
        rts

; Areas: legFirst and areaBanks from area (0-4: 4-8 MB).
Areas:  lda area
        clc
        adc #REU_AREA_MIN
        asl a
        asl a
        asl a
        asl a
        sta areaBanks
        eor #$FF
        clc
        adc #1
        sta legFirst
        rts

; Used: A = the slots' own banks: (8 << size) * tasks; C set over 255.
Used:   ldx size
        lda #8
@s:     dex
        bmi :+
        asl a
        bne @s
:       sta tmp
        lda #0
        ldx tasks
@t:     clc
        adc tmp
        bcs @end
        dex
        bne @t
@end:   rts

; ReadVals: area, tasks, size, maxi and spool from SETTINGS.INI [system]
; (missing or other: the defaults); a hand-made file beyond the area:
; fewer slots until it fits.
ReadVals:
        jsr UseSettings
        bit c128Flag            ; (one Settings for both machines)
        bpl :+
        lda #TASKS_MAX_128
        sta VMax + V_TASKS
:       ldx #V_N - 1
@d:     lda VDef,x
        sta vals,x
        dex
        bpl @d
        lda #<KReu              ; reu=4-8 (MB, one digit)
        ldx #>KReu
        jsr Key
        jsr IniFind
        bcs @tasks
        ldy #0
        lda (r2),y
        sec
        sbc #'0' + REU_AREA_MIN
        cmp #AREA_N
        bcs @tasks
        sta area
@tasks: lda #<KTasks
        ldx #>KTasks
        jsr Key
        jsr IniFind
        bcs @size
        ldy #0
        lda (r2),y
        sec
        sbc #'1'
        cmp VMax + V_TASKS
        bcs @size
        adc #1
        sta tasks
@size:  lda #<KLegacy           ; legacy=, reumax=: 512, 1024, 2048, 4096
        ldx #>KLegacy           ; by the first digit
        jsr Key
        ldy #V_SIZE
        jsr SizeVal
        lda #<KReuMax
        ldx #>KReuMax
        jsr Key
        ldy #V_MAX
        jsr SizeVal
        lda #<KSpool            ; spool=: 128, 256, 512, 1024, 2048 KB by
        ldx #>KSpool            ; its first and fourth characters, as the
        jsr Key                 ; kernal (spool.s)
        jsr IniFind
        bcs @fit
        ldy #0
        lda (r2),y
        ldx #2
@sd:    cmp SpoolDigit,x
        beq @sg
        dex
        bpl @sd
        bmi @fit
@sg:    ldy #3
        lda (r2),y
        cmp #'0'
        bcc :+
        cmp #'9' + 1
        bcs :+
        inx
        inx
        inx
:       cpx #SPOOL_N
        bcs @fit
        stx spool
@fit:   jsr Fits
        bcc @end
        dec tasks
        bne @fit
        inc tasks
@end:   jmp Areas

; SizeVal: the key in r0/r1 found: vals + Y = its size (0-3) by the
; first digit (512, 1024, 2048, 4096); else as it was.
SizeVal:
        sty which
        jsr IniFind
        bcs @end
        ldy #0
        lda (r2),y
        ldx #3
@d:     cmp SizeDigit,x
        beq @got
        dex
        bpl @d
        rts
@got:   txa
        ldx which
        sta vals,x
@end:   rts

; WriteVals: every key in the text, a default as no key; dirty.
WriteVals:
        ldx #V_N - 1
@k:     stx at
        lda KeyLo,x
        pha
        lda KeyHi,x
        tax
        pla
        jsr Key
        ldx at
        lda vals,x
        cmp VDef,x
        beq @del
        jsr ValText             ; r2 = the value's text
        jsr IniSet
        bcs @room
        jmp @next
@del:   jsr IniDel
@next:  ldx at
        dex
        bpl @k
        lda #1
        sta dirty
        rts
@room:  jmp NoRoom

; ValText: r2 = variable X's value as SETTINGS.INI has it.
ValText:
        lda vals,x
        cpx #V_AREA
        bne :+
        clc                     ; reu=: one digit
        adc #'0' + REU_AREA_MIN
        bne @digit
:       cpx #V_TASKS
        bne :+
        clc
        adc #'0'
@digit: sta digit
        lda #<digit
        ldy #>digit
        bne @r
:       tay
        cpx #V_SPOOL
        beq @spool
        lda SizeLo,y            ; legacy=, reumax=
        pha
        lda SizeHi,y
        tay
        pla
        jmp @r
@spool: lda SpoolKbLo,y
        pha
        lda SpoolKbHi,y
        tay
        pla
@r:     sta r2L
        sty r2H
        rts

; Key: r0 = "system", r1 = the key at A/X.
Key:    sta r1L
        stx r1H
        lda #<SSystem
        sta r0L
        lda #>SSystem
        sta r0H
        rts

; Buttons: the Y buttons of the table at A/X drawn.
Buttons:
        sta vp
        stx vp+1
        dey
@b:     sty at
        tya
        asl a
        tay
        lda (vp),y
        pha
        iny
        lda (vp),y
        tax
        pla
        jsr ButtonDraw
        ldy at
        dey
        bpl @b
        rts

; Pressed: C clear and A = the index of the button of the table at A/X
; (Y of them) under the pointer; else C set.
Pressed:
        sta vp
        stx vp+1
        dey
@b:     sty at
        tya
        asl a
        tay
        lda (vp),y
        pha
        iny
        lda (vp),y
        tax
        pla
        jsr OnButton
        bcc @hit
        ldy at
        dey
        bpl @b
        sec
        rts
@hit:   lda at
        rts

; Map: use = each bank's colour (HATCH: not in use): the system and its
; fonts, the engine, the tasks' own REU by size x tasks, the queue in the
; rest of the area, the drives' area free, then the drives
; A-D over it (ramBase; a native drive's tracks from FE_MOUNTINFO).
Map:    jsr Used
        sta tmp                 ; (the legacy banks in use)
        ldx #0
@bank:  lda #COL_SYS            ; the system, its fonts and the engine's
        cpx #REU_DRIVES_FIRST   ; listings (one colour: the legend's last
        bcc @set                ; entry kept above the steppers)
        lda #COL_FREE           ; the drives' area
        cpx legFirst
        bcc @set
        txa                     ; (its place in the legacy area)
        sec
        sbc legFirst
        cmp tmp
        lda #COL_LEGACY
        bcc @set
        ora #HATCH
@set:   sta use,x
        inx
        bne @bank
        lda #COL_SPOOL          ; the spooler: 27-28 and the rest from
        sta use + SPOOL_BANK    ; bank 255 down, in the legacy area the
        sta use + SPOOL_BANK + 1 ; task slots leave free (tmp: the banks
        lda areaBanks           ; they use), as the kernal places it at
        sec                     ; the start: all of the pool (programs
        sbc tmp                 ; borrow from it while they run: lend.s)
        bcc @drives             ; (no room)
        tay
        beq @drives
        ldx #255
        lda #COL_SPOOL
@sp:    sta use,x
        dex
        dey
        bne @sp
@drives:
        ldx #3                  ; the drives
@drive: stx drv
        lda driveType,x         ; (REU drives only: a real drive's
        bpl @next               ; ramBase means nothing)
        and #$0F
        beq @next
        cmp #DRV_NATIVE
        bne @fixed
        jsr Tracks              ; (A: its tracks, a bank each)
        jmp @mark
@fixed: tay
        lda TypeBanks,y
@mark:  sta tmp
        ldx drv
        ldy ramBase,x
        lda DriveCol,x
@m:     sta use,y
        iny
        beq @next               ; (not past bank 255)
        dec tmp
        bne @m
@next:  ldx drv
        dex
        bpl @drive
        rts

; Tracks: A = drive drv's tracks (FE_MOUNTINFO; 0 on an error).
Tracks: lda drv
        clc
        adc #'a'
        sta drvPath + 1
        lda #<drvPath
        sta r0L
        lda #>drvPath
        sta r0H
        lda #<info
        sta r1L
        lda #>info
        sta r1H
        lda #FE_MOUNTINFO
        jsr FileEngine
        lda r3L
        cpx #0
        beq :+
        lda #0
:       rts

; Grid: the banks' cells coloured (16 rows of 16 from GRID_CARD,
; GRID_ROW), the legacy banks not in use hatched, a frame round it.
Grid:
.if COLS80
        ldy #1                  ; (wide.s Flush)
        sty flushDue
.endif
        lda #<(COLOR_MATRIX + GRID_ROW * 40 + GRID_CARD)
        sta vp
        lda #>(COLOR_MATRIX + GRID_ROW * 40 + GRID_CARD)
        sta vp+1
        ldx #0
@bank:  lda use,x
        and #$0F
        sta tmp
        lda use,x
        bpl :+
        lda #COL_SYS            ; (hatched: dark grey on the legacy colour)
        asl a
        asl a
        asl a
        asl a
        ora tmp
        jmp @put
:       lda tmp                 ; (the paper; the ink the same)
        asl a
        asl a
        asl a
        asl a
        ora tmp
@put:   pha
        txa
        and #$0F
        tay
        pla
        sta (vp),y
        txa
        and #$0F
        cmp #$0F
        bne @on
        lda vp                  ; (a row done: the next one)
        clc
        adc #40
        sta vp
        bcc @on
        inc vp+1
@on:    inx
        bne @bank
        lda #PATTERN_HALF       ; the hatch over the cells not in use
        jsr SetPattern
        ldx #0
@h:     lda use,x
        bpl @hn
        stx at
        jsr CellBox
        jsr Rectangle
        ldx at
@hn:    inx
        bne @h
        lda #GRID_ROW * 8 - 1   ; the frame
        sta r2L
        lda #(GRID_ROW + 16) * 8
        sta r2H
        lda #<(GRID_CARD * 8 - 1)
        sta r3L
        lda #>(GRID_CARD * 8 - 1)
        sta r3H
        lda #<((GRID_CARD + 16) * 8)
        sta r4L
        lda #>((GRID_CARD + 16) * 8)
        sta r4H
        lda #$FF
        jmp FrameRectangle

; CellBox: r2-r4 = bank X's cell.
CellBox:
        txa
        lsr a
        lsr a
        lsr a
        lsr a
        clc
        adc #GRID_ROW
        asl a
        asl a
        asl a
        sta r2L
        clc
        adc #7
        sta r2H
        txa
        and #$0F
        clc
        adc #GRID_CARD
        asl a
        asl a
        asl a
        sta r3L
        lda #0
        sta r3H
        sta r4H
        lda r3L
        clc
        adc #7
        sta r4L
        rts

; Legend: a colour cell and a name per kind, every other cell row.
Legend: ldx #LEGEND_N - 1
@l:     stx at
        txa
        asl a                   ; its row: GRID_ROW + 2 * index
        adc #GRID_ROW
        sta tmp
        tay                     ; its colour cell
        lda RowLo,y
        sta vp
        lda RowHi,y
        sta vp+1
        ldy #LEG_CARD
        lda LegCol,x
        sta (vp),y
        lda tmp                 ; its name
        asl a
        asl a
        asl a
        adc #7
        sta r1H
        ldx at
        lda LegLo,x
        sta r0L
        lda LegHi,x
        sta r0H
        bne :+
        txa                     ; (a drive: "drive A")
        clc
        adc #'A' - 1
        sta digit
        jsr ArgDigit
        lda #<T_REU_DRIVE
        ldx #>T_REU_DRIVE
        jsr Phrase
:       lda #<LEG_X
        sta r11L
        lda #>LEG_X
        sta r11H
        jsr PutString
        ldx at
        dex
        bpl @l
        rts


; ReuValues: the area (and the drives' share beside it) and the queue's
; part between their buttons.
ReuValues:
        lda #STEP_Y
        jsr ClearVal
        lda areaBanks
        jsr BankText
        ldy #STEP_Y
        jsr AtValue
        jsr DrivesText          ; "drives 7.3 MB"
        ldy #STEP_Y
        jsr AtRight
        lda #STEP2_Y
        jsr ClearVal
        ldx spool
        lda SpoolBanks,x
        jsr BankText
        ldy #STEP2_Y
        jmp AtValue

; BankText: r0 and A/X = A banks of 64 KB as a text: "512 KB" (2, 4 or 8
; banks) or "1 MB" (16 and up).
BankText:
        cmp #16
        bcc @kb
        lsr a
        lsr a
        lsr a
        lsr a
        ora #'0'
        sta digit
        jsr ArgDigit
        lda #<T_REU_MB
        ldx #>T_REU_MB
        jmp Phrase
@kb:    lsr a                   ; (2, 4, 8: 0, 1, 2)
        lsr a
        tax
        lda SpoolKbLo,x
        ldy SpoolKbHi,x
        ldx #0
        jsr Arg
        lda #<T_REU_KB
        ldx #>T_REU_KB
        jmp Phrase

; ArgDigit: digit is %1 of the next Phrase.
ArgDigit:
        lda #<digit
        ldy #>digit
        ldx #0
        jmp Arg

; DrivesText: r0 and A/X = "drives N.N MB", the banks below the area less
; the fixed ones (reumap.inc), 16 banks a MB, tenths cut.
DrivesText:
        lda legFirst
        sec
        sbc #REU_DRIVES_FIRST
        pha
        lsr a
        lsr a
        lsr a
        lsr a
        clc
        adc #'0'
        sta mbText
        lda guDecimal
        sta mbText + 1
        pla
        and #$0F                ; (tenths: n * 10 / 16)
        sta tmp
        asl a
        asl a
        adc tmp                 ; (n * 5; C clear: at most 75)
        lsr a
        lsr a
        lsr a
        clc
        adc #'0'
        sta mbText + 2
        lda #<mbText
        ldy #>mbText
        ldx #0
        jsr Arg
        lda #<T_REU_DRIVES
        ldx #>T_REU_DRIVES
        jmp Phrase

; TaskValues: the three values on the Tasks page.
TaskValues:
        ldx #2
@v:     stx at
        lda TRowY,x
        jsr ClearValT
        ldx at
        lda vals + V_TASKS,x
        cpx #0
        bne @size
        clc                     ; tasks: a digit
        adc #'0'
        sta digit
        lda #<digit
        ldx #>digit
        bne @put
@size:  tay                     ; 8 << n banks
        lda #8
@shift: dey
        bmi :+
        asl a
        bne @shift
:       jsr BankText
@put:   sta r0L
        stx r0H
        lda #<(T_VAL_X + 2)
        sta r11L
        lda #>(T_VAL_X + 2)
        sta r11H
        ldx at
        lda TRowY,x
        sta r1H
        jsr PutString
        ldx at
        dex
        bpl @v
        rts

; ClearVal (REU page, baseline A), ClearValT (Tasks page): a value's
; place cleared.
ClearVal:
        pha
        lda dx
        clc
        adc #<(PLUS_X - 2)
        tay
        lda dx
        clc
        adc #<VAL_X
        tax
        pla
        jmp Clear
ClearValT:
        ldx #<T_VAL_X
        ldy #<(T_PLUS_X - 2)
Clear:  stx r3L
        sty r4L
        sec
        sbc #9
        sta r2L
        clc
        adc #11
        sta r2H
        lda #0
        sta r3H
        sta r4H
        jsr SetPattern          ; (A = 0)
        jmp Rectangle
        .assert PLUS_X < 256 && T_PLUS_X < 256, error, "preu.s: the values in the first 256 pixels"

; AtLabel / AtValue / AtRight: the text at A/X on baseline Y, at the
; REU page's label, value or right-hand place.
AtLabel:
        sta r0L
        lda labelX
        bne At                  ; (always)
AtValue:
        sta r0L
        lda #<(VAL_X + 2)
        bne AtDx                ; (always)
AtRight:
        sta r0L
        lda #<RIGHT_X
AtDx:   clc
        adc dx
At:     sta r11L
        lda #0
        sta r11H
        stx r0H
        sty r1H
        jmp PutString
        .assert RIGHT_X + 30 < 256, error, "preu.s: the right-hand texts in the first 256 pixels"

; TaskLabel: the Tasks page's label at A/X on row at.
TaskLabel:
        sta r0L
        stx r0H
        lda #<T_LABEL_X
        sta r11L
        lda #>T_LABEL_X
        sta r11H
        ldx at
        lda TRowY,x
        sta r1H
        jmp PutString

; --- data

LABEL_X         = GRID_CARD * 8
LABEL_LEFT      = PAGE_LEFT + 2 ; (labels too wide for their place: Place)
MINUS_X         = LABEL_X + 40   ; ("Queue", the widest label)
VAL_X           = MINUS_X + 16
PLUS_X          = VAL_X + 44
RIGHT_X         = PLUS_X + 20
T_LABEL_X       = PAGE_LEFT + 6
T_MINUS_X       = T_LABEL_X + 60 ; ("At most", the widest label)
T_VAL_X         = T_MINUS_X + 16
T_PLUS_X        = T_VAL_X + 48
T_ROW           = PAGE_TOP + 22  ; the Tasks page's rows' baselines
T_DY            = 20
TRowY:          .byte T_ROW, T_ROW + T_DY, T_ROW + 2 * T_DY
        .assert T_PLUS_X + 14 < 318 && RIGHT_X + 64 < 318, error, "the steppers fit the page"

; The values: vals + V_*; their range, default and key.
vals:
area:           .byte 0         ; 0-4: 4-8 MB (reu=)
tasks:          .byte 4         ; 1-8 (tasks=)
size:           .byte 0         ; 0-3: 512 KB, 1, 2, 4 MB (legacy=)
maxi:           .byte 2         ; 0-3: as size (reumax=)
spool:          .byte 3         ; 0-4: 128, 256, 512 KB, 1, 2 MB (spool=)
VMin:           .byte 0, 1, 0, 0, 0
VMax:           .byte AREA_N - 1, TASKS_MAX, 3, 3, SPOOL_N - 1
VDef:           .byte DEF_AREA, DEF_TASKS, DEF_SIZE, DEF_MAX, DEF_SPOOL
KeyLo:          .byte <KReu, <KTasks, <KLegacy, <KReuMax, <KSpool
KeyHi:          .byte >KReu, >KTasks, >KLegacy, >KReuMax, >KSpool
UP              = $80
AreaOps:        .byte V_AREA, V_AREA | UP, V_SPOOL, V_SPOOL | UP
TaskOps:        .byte V_TASKS, V_TASKS | UP, V_SIZE, V_SIZE | UP, V_MAX, V_MAX | UP

REU_BTNS        = 4
ReuBtns:        .word BAreaDn, BAreaUp, BSpoolDn, BSpoolUp
BAreaDn:        .word MINUS_X
                .byte STEP_Y - 9, 14
                .word TMinus
BAreaUp:        .word PLUS_X
                .byte STEP_Y - 9, 14
                .word TPlus
BSpoolDn:       .word MINUS_X
                .byte STEP2_Y - 9, 14
                .word TMinus
BSpoolUp:       .word PLUS_X
                .byte STEP2_Y - 9, 14
                .word TPlus
TASK_BTNS       = 6
TaskBtns:       .word BTasksDn, BTasksUp, BSizeDn, BSizeUp, BMaxDn, BMaxUp
BTasksDn:       .word T_MINUS_X
                .byte T_ROW - 9, 14
                .word TMinus
BTasksUp:       .word T_PLUS_X
                .byte T_ROW - 9, 14
                .word TPlus
BSizeDn:        .word T_MINUS_X
                .byte T_ROW + T_DY - 9, 14
                .word TMinus
BSizeUp:        .word T_PLUS_X
                .byte T_ROW + T_DY - 9, 14
                .word TPlus
BMaxDn:         .word T_MINUS_X
                .byte T_ROW + 2 * T_DY - 9, 14
                .word TMinus
BMaxUp:         .word T_PLUS_X
                .byte T_ROW + 2 * T_DY - 9, 14
                .word TPlus
TMinus:         .byte "-", 0
TPlus:          .byte "+", 0
TLabelLo:       .byte <(TX_BASE + T_TSK_TASKS), <(TX_BASE + T_TSK_OWN), <(TX_BASE + T_TSK_MOST)
TLabelHi:       .byte >(TX_BASE + T_TSK_TASKS), >(TX_BASE + T_TSK_OWN), >(TX_BASE + T_TSK_MOST)
NOTE_Y0         = T_ROW + 3 * T_DY + 6
TaskNotes:      .byte PAGE_LEFT + 4, NOTE_Y0, 11, 0 ; (Notes; four lines in all)
                .byte 178
                .word NOTE_MORE | T_TSK_NOTE_OWN, NOTE_MORE | T_TSK_NOTE_OWN2, T_TSK_NOTE_OWN3
                .byte 178
                .word T_TSK_NOTE_START
                .byte 0
mbText:         .byte "0.0", 0  ; (DrivesText)
dx:             .byte 0         ; (Place)
labelX:         .byte LABEL_X
KReu:           .byte "reu", 0
KReuMax:        .byte "reumax", 0
KSpool:         .byte "spool", 0
KLegacy:        .byte "legacy", 0
KTasks:         .byte "tasks", 0
SSystem:        .byte "system", 0
SpoolDigit:     .byte "125"                     ; (as the kernal's spool.s)
SpoolBanks:     .byte 2, 4, 8, 16, 32
SpoolKbLo:      .byte <V128, <V256, <V512, <V1024, <V2048
SpoolKbHi:      .byte >V128, >V256, >V512, >V1024, >V2048
V128:           .byte "128", 0
V256:           .byte "256", 0
V512:           .byte "512", 0
SizeDigit:      .byte "5124"
SizeLo:         .byte <V512, <V1024, <V2048, <V4096
SizeHi:         .byte >V512, >V1024, >V2048, >V4096
V1024:          .byte "1024", 0
V2048:          .byte "2048", 0
V4096:          .byte "4096", 0
TypeBanks:      .byte 0, 3, 6, 13       ; none, 1541, 1571, 1581 (mount.s)
DriveCol:       .byte 2, 5, 6, 4        ; A red, B green, C blue, D purple
LEGEND_N        = 8             ; (rows 2-16: above the steppers' row)
LegCol:         .byte COL_SYS << 4 | COL_SYS, $22, $55, $66, $44
                .byte COL_LEGACY << 4 | COL_LEGACY
                .byte COL_SPOOL << 4 | COL_SPOOL, COL_FREE << 4 | COL_FREE
; (high byte 0: a drive's, Legend)
LegLo:          .byte <(TX_BASE + T_REU_L_SYSTEM), 0, 0, 0, 0
                .byte <(TX_BASE + T_REU_L_TASKS), <(TX_BASE + T_REU_L_QUEUE), <(TX_BASE + T_REU_L_FREE)
LegHi:          .byte >(TX_BASE + T_REU_L_SYSTEM), 0, 0, 0, 0
                .byte >(TX_BASE + T_REU_L_TASKS), >(TX_BASE + T_REU_L_QUEUE), >(TX_BASE + T_REU_L_FREE)
RowLo:          .repeat 25, i
                .byte <(COLOR_MATRIX + i * 40)
                .endrepeat
RowHi:          .repeat 25, i
                .byte >(COLOR_MATRIX + i * 40)
                .endrepeat
drvPath:        .byte "/a", 0
digit:          .byte "8", 0

at:             .byte 0
which:          .byte 0
drv:            .byte 0
tmp:            .byte 0
legFirst:       .byte REU_LEGACY    ; the area's first bank (Areas)
areaBanks:      .byte 256 - REU_LEGACY ; and its banks
info:           .res 64         ; FE_MOUNTINFO's path (not used)
use:            .res 256        ; each bank's colour (HATCH: not in use)
