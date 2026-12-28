; Dialog boxes: DoDlgBox and RstrFrmDialogue. Written from HG2G2022
; chapter 8 ("Dialog Box") and chapter 19 (dlgBoxRamBuf, the default
; environment); behaviour details (order of the steps, r5-r10 kept for the
; commands, the shadow box offset by one card, the dialog's icon table,
; RETURN for OK, the recovery on exit) follow the reassembled GEOS 2.0
; kernal, mist64/geos kernal/dlgbox/*.s, read as behaviour reference
; only. Own code and data layout; the system icons are GeoUltra's own
; (tools/dev/mkicons.py). Checked with tests/conformance/dialog.py.
;
; DBGETFILES: the file list box; its layout (124 x 88 pixels, five rows
; of 14, up to 15 files, the arrows from six files on, a name already in
; the buffer selected) and the selection rules follow GEOS 2.0, mist64/geos
; kernal/dlgbox/dlgbox1h.s and dlgbox1j.s, read as behaviour reference
; only; own code and own arrow icon.

        .include "geos.inc"
.if MACHINE = 128
        .import scrRight
.endif
.if MACHINE = 128
        .import CallOut
.endif
        .include "texts.inc"
        .include "hw.inc"
        .include "filebox.inc"

        .export DoDlgBox, RstrFrmDialogue, SaveState, RestoreState, InitGEOEnv
        .export gfLeft, gfTop, dbIndex, gfDrvOn                  ; (module 87,
                                                                 ; drvlist.s)
        .export DbGetFiles, gfDrvPick, gfName, DlgRect, IconAt, arrowPic
        .export gfFound, gfFirst, gfSel, gfDirs, gfUp, gfType, gfCls
        .export gfRows, gfGen, gfEnt, gfN, gfRow, gfHold
        .export GfRead, GfDraw, GfInvert, GfCopy, GfFindSel, GfLetters
        .export GfLetterPress, GfPress, GfArrow, GfKeys, GfOpen, DbKey
        .export GfFetch, GfStash, GfBoxRect, GfRowRect, GenRegs, Fresh
        .export GfCount, NewGen, GfInsert, gfKey, gfLo, gfHi, gfC, gfSmall
        .export boxOpts, dbGrow, sStamp, infoBuf, gfArrows, gfTyped, gfTypeN, gfTypeT
        .import TextNum                 ; (textnum.s)
        .import PutDecimal
        .import SysRAMOp
        .import OvTextPrompt, OvInitMachine, OvInitEnv
        .export OvInitGEOEnv
        .import OvlCall
        .import DoIcons, StartMouseMode, UseSystemFont, PutString
        .import SetPattern, Rectangle, FrameRectangle, RecoverRectangle
        .import InterruptMain, MainLoop, GraphicsString, GetString
        .import SysIconOK, SysIconCANCEL, SysIconYES, SysIconNO
        .import SysIconOPEN, SysIconDISK
        .import FindFTypes, IsMseInRegion, InvertRectangle, HorizontalLine
        .import CopyString, CmpString, folderT, folderS
        .import __KSTATE_RUN__, __KSTATE_SIZE__

; dlgBoxRamBuf: zero page $22-$38, globals $849B-$84C0, the active icon
; table, the kernal state block (KSTATE), the sprites.
SAVE_ZP         = dlgBoxRamBuf
SAVE_GL         = SAVE_ZP + 23
SAVE_IC         = SAVE_GL + 38
SAVE_KS         = SAVE_IC + 2
SAVE_SPR        = SAVE_KS + __KSTATE_SIZE__
SPR_PTRS        = COLOR_MATRIX + $3F8
SPR_SAVED       = 8 + 17 + 1 + 1 + 3 + 2 + 8
        .assert __KSTATE_SIZE__ < 256, lderror, "KSTATE larger than 255 bytes"
        .assert SAVE_SPR + SPR_SAVED <= dlgBoxRamBuf + TOT_SRAM_SAVED, lderror, "dlgBoxRamBuf overflow"

MAX_DB_ICONS    = 8

        .segment "DATA"

dlgParams:      .res 12         ; r5-r10, kept for every command
dlgCallerPC:    .res 2
dlgCallerSP:    .res 1
dbCmd:          .res 1
dbIndex:        .res 1
dbPort:         .res 1
dbIconCmd:      .res MAX_DB_ICONS
dbIconTab:      .res 4 + MAX_DB_ICONS * OFF_I_NEXT
gfLeft:         .word 0         ; DBGETFILES: the box's left edge
gfTop:          .byte 0         ; and top
gfName:         .word 0         ; the caller's name buffer (r5)

        .segment "RODATA"

sysIconLo:
        .byte <SysIconOK, <SysIconCANCEL, <SysIconYES, <SysIconNO
        .byte <SysIconOPEN, <SysIconDISK
sysIconHi:
        .byte >SysIconOK, >SysIconCANCEL, >SysIconYES, >SysIconNO
        .byte >SysIconOPEN, >SysIconDISK
cmdLo:  .byte <DbSysIcon, <DbSysIcon, <DbSysIcon, <DbSysIcon, <DbSysIcon, <DbSysIcon
        .byte <DbNone, <DbNone, <DbNone, <DbNone
        .byte <DbTxtStr, <DbVarStr, <DbGetString, <DbSysOpv, <DbGrphStr
        .byte <DbGetFiles, <DbOpVec, <DbUsrIcon, <DbUsrRout
cmdHi:  .byte >DbSysIcon, >DbSysIcon, >DbSysIcon, >DbSysIcon, >DbSysIcon, >DbSysIcon
        .byte >DbNone, >DbNone, >DbNone, >DbNone
        .byte >DbTxtStr, >DbVarStr, >DbGetString, >DbSysOpv, >DbGrphStr
        .byte >DbGetFiles, >DbOpVec, >DbUsrIcon, >DbUsrRout
LAST_CMD        = DB_USR_ROUT
defaultPos:
        .byte DEF_DB_TOP, DEF_DB_BOT
.if MACHINE = 64
        .word DEF_DB_LEFT, DEF_DB_RIGHT
.else                           ; ($8000: DOUBLE_W)
        .word $8000 | DEF_DB_LEFT, $8000 | DEF_DB_RIGHT
.endif

        .segment "CODE"

; DoDlgBox: r0 = dialog definition; r5-r10 parameters for its commands.
; Returns r0L = the icon or command that ended it (sysDBData).
DoDlgBox:
        lda r0L
        sta DBoxDesc
        lda r0H
        sta DBoxDesc+1
        jsr SaveParams
        jsr SaveState
        jsr InitGEOEnv
        lda #0
        sta sysDBData
        php                     ; only the pointer sprite
        sei
        ldx CPU_PORT
        lda #RAM_IO
        sta CPU_PORT
        lda #$01
        sta vicSprEnable
        stx CPU_PORT
        plp
        jsr DrawDlgBox
        lda #0
        sta r11L
        sta r11H
        clc
        jsr StartMouseMode
        jsr UseSystemFont
        ldy #0                  ; commands start after the position
        lda (DBoxDesc),y
        asl a                   ; (C: bit 7, the default position)
        ldy #7
        bcc @next
        ldy #1
@next:  sty dbIndex
        lda (DBoxDesc),y
        beq @end
        cmp #LAST_CMD + 1
        bcc :+
        and #$3F                ; DBGETFILES with MegaPatch 3's flags (bit
        cmp #DBGETFILES         ; 6 a drive icon, bit 7 a partition icon;
        bne @end                ; its geoWrite and geoPaint use them; the
:       sta dbCmd               ; user's test 2026-11-13): the plain list,
                                ; the flags not drawn. Own code; the bits
                                ; from MegaPatch's symbol table (area6510,
                                ; SymbTab_1)
        inc dbIndex
        jsr LoadParams
        ldx dbCmd
        lda cmdLo-1,x
        sta @call+1
        lda cmdHi-1,x
        sta @call+2
@call:  jsr $FFFF
        ldy dbIndex
        bne @next               ; (always: past the position byte)
@end:   lda dbIconTab           ; the dialog's icons
        beq @run
        lda #<dbIconTab
        sta r0L
        lda #>dbIconTab
        sta r0H
        jsr DoIcons
@run:   pla                     ; RstrFrmDialogue returns to our caller
        sta dlgCallerPC
        pla
        sta dlgCallerPC+1
        tsx
        stx dlgCallerSP
        jmp MainLoop

; RstrFrmDialogue: restore the system state, recover the dialog's area
; (shadow first) and return from DoDlgBox with r0L = sysDBData.
RstrFrmDialogue:
        jsr RestoreState
        jsr RestoreBox          ; (module 11)
        lda sysDBData
        sta r0L
        ldx dlgCallerSP
        txs
        lda dlgCallerPC+1
        pha
        lda dlgCallerPC
        pha
        rts

; r2-r4 = the dialog's rectangle, every coordinate + A.
DlgRect:
        sta dbPort
        ldy #0
        lda (DBoxDesc),y
        bmi @default
        ldx #0
        iny
@copy:  lda (DBoxDesc),y
        sta r2,x
        iny
        inx
        cpx #6
        bne @copy
        beq @add
@default:
        ldx #5
@def:   lda defaultPos,x
        sta r2,x
        dex
        bpl @def
@add:   clc
        lda r2L
        adc dbPort
        sta r2L
        clc
        lda r2H
        adc dbPort
        sta r2H
        clc
        lda r3L
        adc dbPort
        sta r3L
        bcc @r4
        inc r3H
@r4:    clc
        lda r4L
        adc dbPort
        sta r4L
        bcc @end
        inc r4H
@end:
.if MACHINE = 128
        .import NormR3R4
        jmp NormR3R4            ; (GEOS 128: DOUBLE_W; the default box's too)
.else
        rts
.endif

; --- Commands: entered with Y = dbIndex at the command's first data byte

DbNone: rts

; OK..DISK: .byte x card, y offset. OK also makes RETURN press it.
DbSysIcon:
        lda dbCmd
        cmp #OK
        bne @icon
        lda keyVector
        ora keyVector+1
        bne @icon
        lda #<DbKey
        sta keyVector
        lda #>DbKey
        sta keyVector+1
@icon:  ldx dbCmd
        lda sysIconLo-1,x
        sta r5L
        lda sysIconHi-1,x
        sta r5H
.if MACHINE = 64
        lda #SYSDBI_WIDTH
.else
        lda #SYSDBI_WIDTH | $80 ; (DOUBLE_B: twice as wide in 80 columns)
.endif
        sta r6L
        lda #SYSDBI_HEIGHT
        sta r6H
        lda #<DbSysIconPress
        sta r7L
        lda #>DbSysIconPress
        sta r7H
        jmp AddIcon

; DBUSRICON: .byte x card, y offset, .word table (.word picture, .word 0,
; .byte width, height, .word routine).
DbUsrIcon:
        ldy dbIndex
        iny
        iny
        lda (DBoxDesc),y
        sta r8L
        iny
        lda (DBoxDesc),y
        sta r8H
        ldy #0
        lda (r8),y
        sta r5L
        iny
        lda (r8),y
        sta r5H
        ldy #4
        lda (r8),y
        sta r6L
        iny
        lda (r8),y
        sta r6H
        iny
        lda (r8),y
        sta r7L
        iny
        lda (r8),y
        sta r7H
        jsr AddIcon
        inc dbIndex             ; past the table pointer
        inc dbIndex
        rts

; Add an icon at the command's x card and y offset: r5 = picture,
; r6L/r6H = width/height, r7 = routine. Advances dbIndex past x and y.
AddIcon:
        lda #0
        jsr DlgRect
        lda r3H                 ; x card = left / 8 + offset
        lsr
        lda r3L
        ror
        lsr
        lsr
        ldy dbIndex
.if MACHINE = 64
        clc
        adc (DBoxDesc),y
.else
        sta r8L
        lda (DBoxDesc),y
        jsr BoxX
        clc
        adc r8L
.endif
        sta r8L
        iny
        lda r2L
        clc
        adc (DBoxDesc),y
        sta r8H
        inc dbIndex
        inc dbIndex

; IconAt: as AddIcon at x card r8L, y r8H.
IconAt: ldx dbIconTab
        cpx #MAX_DB_ICONS
        bcs @skip
        lda dbCmd               ; remember what the icon is
        sta dbIconCmd,x
        txa                     ; X = entry offset
        asl
        asl
        asl
        clc
        adc #4
        tax
        lda r5L
        sta dbIconTab+OFF_I_PIC,x
        lda r5H
        sta dbIconTab+OFF_I_PIC+1,x
        lda r8L
        sta dbIconTab+OFF_I_X,x
        lda r8H
        sta dbIconTab+OFF_I_Y,x
        lda r6L
        sta dbIconTab+OFF_I_WIDTH,x
        lda r6H
        sta dbIconTab+OFF_I_HEIGHT,x
        lda r7L
        sta dbIconTab+OFF_I_EVENT,x
        lda r7H
        sta dbIconTab+OFF_I_EVENT+1,x
        inc dbIconTab
@skip:  rts

; A system icon was clicked: its number ends the dialog.
DbSysIconPress:
        ldx r0L
        lda dbIconCmd,x
        .export DbCommand, dbIconTab, dbIconCmd
DbCommand:                      ; (GfPress: a double click, A = OPEN)
        cmp #OPEN               ; OPEN on a folder row: into the folder,
        bne @close              ; the dialog stays
        jsr GfOpen
        bcc @close
        rts
@close: sta sysDBData
        jmp RstrFrmDialogue

; RETURN presses OK; a box without OK (a file box with OPEN, as
; geoWrite's) its OPEN (the user's hand test of 2026-12-18: RETURN did
; nothing there). keyVector of a dialog with OK or a file list
; (filebox.s, OvGetFiles).
DbKey:
        GATED
        jsr GfKeys               ; a file list's keys first (module 162:
        bcs @end                ; C set when taken; RETURN on a folder row)
        lda keyData
        cmp #CR
        bne @end
        lda #OK
        jsr @has
        beq @press
        lda #OPEN
        jsr @has
        bne @end
@press: jmp DbCommand
@has:   ldx dbIconTab           ; Z set when a system icon A is in the box
@icon:  dex
        bmi @end                ; (X = $FF: Z clear)
        cmp dbIconCmd,x
        bne @icon
@end:   rts

; DBTXTSTR: .byte x, y, .word text.
DbTxtStr:
        jsr TextPos
        lda (DBoxDesc),y
        sta r0L
        iny
        lda (DBoxDesc),y
        sta r0H
        iny
        sty dbIndex
        jmp PutString

; DBVARSTR: .byte x, y, zero page register holding the text pointer.
DbVarStr:
        jsr TextPos
        lda (DBoxDesc),y
        tax
        iny
        sty dbIndex
        lda $00,x
        sta r0L
        lda $01,x
        sta r0H
        jmp PutString

.if MACHINE = 128
; BoxX: A = an x offset in the box; out: A, X (high) = the same on this
; screen: doubled in 80 columns in a box with DOUBLE_W (the default one has
; it). Keeps Y.
        .segment SEG_SMALL
BoxX:   ldx #0
        bit graphMode
        bpl @end
        pha
        tya
        pha
        ldy #0
        lda (DBoxDesc),y
        bmi @wide
        ldy #4                  ; the left side's high byte
        lda (DBoxDesc),y
@wide:  asl a                   ; (C: doubled)
        pla
        tay
        pla
        bcc @end
        asl a
        bcc @end
        inx
@end:   rts
        .segment "CODE"
.endif

; r11 = left + x, r1H = top + y of the command; Y after them.
TextPos:
        lda #0
        jsr DlgRect
        ldy dbIndex
        lda (DBoxDesc),y
.if MACHINE = 64
        clc
        adc r3L
        sta r11L
        lda r3H
        adc #0
        sta r11H
.else
        jsr BoxX
        clc
        adc r3L
        sta r11L
        txa
        adc r3H
        sta r11H
.endif
        iny
        lda (DBoxDesc),y
        clc
        adc r2L
        sta r1H
        iny
        rts

; DBGETSTRING: .byte x, y (top of the characters), register holding the
; buffer pointer, maxChars. RETURN ends the dialog with DBGETSTRING.
DbGetString:
        jsr TextPos
        lda (DBoxDesc),y
        tax
        lda $00,x
        sta r0L
        lda $01,x
        sta r0H
        iny
        lda (DBoxDesc),y
        sta r2L
        iny
        sty dbIndex
        lda #<DbStringDone
        sta keyVector
        lda #>DbStringDone
        sta keyVector+1
        lda #0
        sta r1L
        jmp GetString
DbStringDone:
        GATED
        lda #DBGETSTRING
        sta sysDBData
        jmp RstrFrmDialogue

; DBGRPHSTR: .word graphics string, drawn now.
DbGrphStr:
        ldy dbIndex
        lda (DBoxDesc),y
        sta r0L
        iny
        lda (DBoxDesc),y
        sta r0H
        inc dbIndex
        inc dbIndex
        jmp GraphicsString
; DBGETFILES (issue #62; filebox.s, modules 152-162; docs/design/
; FILEBOX.md): the box is set up, read and drawn by the modules; what
; stays resident: the entry, the vectors' stubs (a vector never points
; into a module), the helpers the modules share, and the variables.
        .segment SEG_DLG               ; (runs with $01 = $30, as the
                                        ; dialog's commands)
DbGetFiles:
        jsr OvlCall
        .byte 152, 0
GfOpen:                         ; DbCommand, A = OPEN: C set when a
        jsr OvlCall             ; folder was entered (A kept)
        .byte 152, 3
GfKeys:                         ; keyVector, DbKey: the list's keys, C set
        jsr OvlCall             ; when taken
        .byte 162, 0
GfRead:                         ; the folder into the REU (gfType, gfCls)
        jsr OvlCall
        .byte 153, 0
GfDraw:                         ; the rows, the selection, fileTrScTab
        jsr OvlCall
        .byte 154, 0
GfInvert:                       ; the selected row inverted
        jsr OvlCall
        .byte 154, 3
GfCopy:                         ; the selected name to the caller's buffer,
        jsr @copy               ; then the taller box's info line
        lda gfRows
        cmp #GF_TALL_ROWS
        bne @end
        jsr OvlCall             ; (the last step: OvlCall returns from
        .byte 160, 0            ; GfCopy)
@copy:  jsr OvlCall
        .byte 154, 6
@end:   rts
GfFindSel:                      ; the buffer's name selected, in view
        jsr OvlCall
        .byte 154, 9
GfInsert:                       ; gfEnt as entry gfFound, into the index
        jsr OvlCall
        .byte 156, 0

; GfFetch: the entry at place A/X (low, high) of the list into gfEnt,
; through the index (GF_IDX: an entry's number per place; module 156
; keeps it sorted). GfStash: gfEnt to entry number A/X (its place in
; bank 17, not through the index). Destroys A, X, Y, r0-r3L.
GfFetch:
        sta r1L                 ; r1 = GF_IDX + 2 * place
        stx r1H
        asl r1L
        rol r1H
        clc
        lda r1L
        adc #<GF_IDX
        sta r1L
        lda r1H
        adc #>GF_IDX
        sta r1H
        jsr EntBuf
        lda #2
        jsr GfRegs
        ldy #$91
        jsr SysRAMOp            ; (the number into gfEnt's first bytes)
        lda gfEnt
        ldx gfEnt+1
        jsr GfAddr
        ldy #$91
        jmp SysRAMOp
GfStash:
        jsr GfAddr
        ldy #$90
        jmp SysRAMOp
GfAddr: sta r1L                 ; r1 = n * 32
        stx r1H
        ldx #5
@mul:   asl r1L
        rol r1H
        dex
        bne @mul
        jsr EntBuf
        lda #GF_ELEN
        bne GfRegs              ; (always)
EntBuf: lda #<gfEnt             ; r0 = gfEnt
        sta r0L
        lda #>gfEnt
        sta r0H
        rts
; GenRegs: r0-r3L for the generation byte (gfGen <-> bank 17's).
GenRegs:
        lda #<GF_GEN
        sta r1L
        lda #>GF_GEN
        sta r1H
        lda #<gfGen
        sta r0L
        lda #>gfGen
        sta r0H
        lda #1
GfRegs: sta r2L
        lda #0
        sta r2H
        lda #GF_BANK
        sta r3L
        rts

; Fresh (a press, an arrow, a key): when another box (another task's)
; read into bank 17 meanwhile, this one reads its folder again and keeps
; the selected name. Destroys A, X, Y, r0-r11.
Fresh:  lda gfGen
        pha
        jsr GenRegs
        ldy #$91
        jsr SysRAMOp            ; (into gfGen)
        pla
        cmp gfGen
        sta gfGen
        beq @end
        jsr GfRead
        jsr GfFindSel
        jsr GfDraw
@end:   rts

; GfBoxRect: r2L/r2H = top/bottom, r3/r4 = left/right of the box.
GfBoxRect:
        lda gfLeft
        sta r3L
        clc
.if MACHINE = 64
        adc #124
.else
        adc gfW
.endif
        sta r4L
        lda gfLeft+1
        sta r3H
        adc #0
        sta r4H
        lda gfTop
        sta r2L
        clc
        adc #GF_BOX_H
        clc
        adc dbGrow              ; (the taller box: 56 lower)
        sta r2H
        rts

; GfRowRect: A = row -> r2-r4 = the row inside the frame.
GfRowRect:
        pha
        jsr GfBoxRect
        pla
        tax
        lda r2L
@row:   dex
        bmi @set
        clc
        adc #GF_ROW
        bne @row
@set:   sta r2L
        clc
        adc #GF_ROW
        sta r2H
        inc r2L
        dec r2H
        inc r3L
        bne @r4
        inc r3H
@r4:    lda r4L
        bne @dec
        dec r4H
@dec:   dec r4L
        rts

; Count: "reading... n" in the first row (n = gfFound). Keeps r5
; (Rectangle destroys r5-r8, as GEOS 2.0's).
GfCount:
        lda r5L
        pha
        lda r5H
        pha
        jsr @show
        pla
        sta r5H
        pla
        sta r5L
        rts
@show:  lda #0
        jsr SetPattern
        lda #0
        jsr GfRowRect
        jsr Rectangle
        lda r3L
        sta r11L
        lda r3H
        sta r11H
        lda r2L
        clc
        adc #9
        sta r1H
        lda gfFound
        sta r0L
        lda gfFound+1
        sta r0H
        lda #<T_BOX_READING
        ldx #>T_BOX_READING
        jmp TextNum             ; (textnum.s)

; NewGen: bank 17's generation byte + 1 (skipping 0), this box's copy
; (gfGen).
NewGen: jsr GenRegs
        ldy #$91
        jsr SysRAMOp
        inc gfGen
        bne @set                ; (never 0: the cold start's, mount.s Keep)
        inc gfGen
@set:   jsr GenRegs
        ldy #$90
        jmp SysRAMOp

        .segment "IODATA"

gfFound:        .word 0         ; entries in the list
gfFirst:        .word 0         ; the entry in the first row
gfSel:          .word 0         ; the selected entry
gfDirs:         .word 0         ; rows of ".." and folders at the top
gfN:            .word 0         ; the modules' work
gfUp:           .byte 0         ; 1: ".." is row 0
gfType:         .byte 0         ; the dialog's FindFTypes arguments
gfCls:          .word 0
gfRows:         .byte 0         ; the rows shown
gfRow:          .byte 0         ; the modules' work
gfHold:         .byte 0
gfKey:          .res 17         ; module 156: the new entry's sort key
gfLo:           .word 0         ; module 156: the search, the shift
gfHi:           .word 0
gfC:            .byte 0
gfSmall:        .byte 0         ; 1: the shift through gfEnt (FindFTypes'
                                ; names are in fileTrScTab), else fileTrScTab
infoBuf:        .res 12         ; module 160: the taller box's date text
.if MACHINE = 128
        .export gfW, gfArX, BoxX
gfW:            .byte 0         ; the list's width: 124, or 248 (bit 7) in
gfArX:          .word 0         ; 80 columns when doubled; the arrows' x
.endif
gfArrows:       .byte 0         ; 1: the list's arrows drawn (module 152;
                                ; module 161 takes presses on them)
gfTyped:        .res 3          ; module 162: the letters typed (upper case)
gfTypeN:        .byte 0         ; how many
gfTypeT:        .byte 0         ; frameCount at the last one

; The arrows (own design): the top, a page up, up, down, a page down, the
; end; six parts of 10 px in 64 x 12 (the user, 2026-12-16: page keys as
; in Spike Dethman's geoPack), compacted: two runs of 48 bytes.
arrowPic:
        .byte $B0
        .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $F8, $80, $20, $08, $02
        .byte $00, $80, $20, $08, $BF, $A1, $08, $02, $38, $BF, $A3, $88
        .byte $80, $23, $88, $42, $38, $9F, $23, $88, $84, $27, $C8, $E2
        .byte $38, $8E, $2F, $E8, $8E, $2F, $E9, $F2, $FE, $84, $27, $C8
        .byte $B0
        .byte $9F, $21, $0B, $FA, $7C, $BF, $A3, $88, $BF, $A3, $88, $E2
        .byte $38, $9F, $21, $08, $8E, $27, $C8, $E2, $10, $8E, $20, $08
        .byte $8E, $2F, $E8, $E2, $00, $84, $2F, $E8, $80, $20, $08, $02
        .byte $00, $80, $20, $08, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $F8
        .assert * - arrowPic = 98, error, "arrowPic: filebox.s ARROW_BYTES"

        .segment "KEXT"                 ; space: see ARCHITECTURE.md

; GfPress (otherPressVec): the file box's press, in module 155 (OvGfPress);
; its answer ends the dialog here, outside the overlay (DbCommand and
; RstrFrmDialogue leave through the dialog's stack, which an overlay's
; frame must not be on).
GfPress:
        GATED
        jsr GfPressOv
        beq @end                ; (nothing)
        bmi @drive
        jmp DbCommand           ; (A = OPEN, or a changed program's Drive
                                ; answer, drvlist.s: it ends the dialog)
@drive: sta sysDBData           ; (a drive letter, $88-$8B; geoPaint's
        jmp RstrFrmDialogue     ; Drive answer $FF)
@end:   rts
GfPressOv:
        jsr OvlCall
        .byte 155, 0

; GfLetters, GfLetterPress: the file box's drive letters (module 87,
; drvlist.s; the user, 2026-11-13).
GfLetters:
        jsr OvlCall
        .byte 87, 0
gfDrvOn:        .byte 0         ; module 87: the box asked for drive
                                ; letters (MegaPatch's DBSETDRVICON, $40)
gfDrvPick:      .byte 0         ; module 87: a letter's answer ($88-$8B)
GfLetterPress:
        jsr OvlCall
        .byte 87, 3

; GfArrow: the arrows (a picture, module 161; KEXT is full).
GfArrow:                        ; (module 155's press in the strip: the
        jsr OvlCall             ; arrows, C set when they took it)
        .byte 161, 0

        .segment "CODE"

; The file box's REU buffers: not at $D000-$DFFF (IODATA), where the
; REU's DMA meets the I/O chips (SysRAMOp banks I/O in).
gfEnt:          .res GF_ELEN    ; an entry (GfFetch, GfStash)
gfGen:          .byte 0         ; the generation this box read
boxOpts:        .byte 0         ; the file boxes' settings (module 157):
                                ; bit 7 [system] boxsort=off, bit 6
                                ; boxrows=5 (GEOS 2.0's 5-row box)
dbGrow:         .byte 0         ; the dialog grown for a taller list: 0 or
                                ; GF_GROW (module 158's Plan, at DoDlgBox;
                                ; module 11 draws it, GfBoxRect, module 87)
sStamp:         .byte 0         ; the stamp of the strip this dialog saved
                                ; (module 158; bank 17's GF_SGEN)

; The taller box (modules 158, 159), from module 11: Plan and Save at
; the dialog's drawing (dbGrow, the strip saved), Strip after its
; recovery.
.if ::MACHINE = 64                      ; (C128: in module 11, below)
TallPlan:
        jsr OvlCall
        .byte 158, 0
TallSave:
        jsr OvlCall
        .byte 159, 0
TallStrip:
        jsr OvlCall
        .byte 159, 3
.endif

; DBSYSOPV: a press outside the icons ends the dialog with DBSYSOPV.
DbSysOpv:
        lda #<DbOtherPress
        sta otherPressVec
        lda #>DbOtherPress
        sta otherPressVec+1
        rts
DbOtherPress:
        GATED
        lda mouseData
        bmi @end
        lda #DBSYSOPV
        sta sysDBData
        jmp RstrFrmDialogue
@end:   rts

; DBOPVEC: .word routine for presses outside the icons.
DbOpVec:
        ldy dbIndex
        lda (DBoxDesc),y
        sta otherPressVec
        iny
        lda (DBoxDesc),y
        sta otherPressVec+1
        inc dbIndex
        inc dbIndex
        rts

; DB_USR_ROUT: .word routine, called now (before the icons are drawn).
DbUsrRout:
        ldy dbIndex
        lda (DBoxDesc),y
        sta usrRout
        iny
        lda (DBoxDesc),y
        sta usrRout+1
        inc dbIndex
        inc dbIndex
.if MACHINE = 64
usrRout = * + 1
        jmp $FFFF
.else
        jsr CallOut
        .addr usrRout
usrRout:        .word 0
.endif

; --- State --------------------------------------------------------------

SaveParams:
        ldx #11
@copy:  lda r5,x
        sta dlgParams,x
        dex
        bpl @copy
        rts
LoadParams:
        ldx #11
@copy:  lda dlgParams,x
        sta r5,x
        dex
        bpl @copy
        rts

; SaveState / RestoreState: the kernal state around a dialog box or a desk
; accessory (overlay module 11; they save and restore what DoDlgBox and
; LdDeskAcc must keep).
SaveState:
        jsr OvlCall
        .byte 11, 0
RestoreState:
        jsr OvlCall
        .byte 11, 3
DrawDlgBox:                     ; the box drawn, and taken away again
        jsr OvlCall             ; (module 11: once per dialog box)
        .byte 11, 6
RestoreBox:
        jsr OvlCall
        .byte 11, 9

; InitGEOEnv: the default environment of a dialog box; its work in
; module 100 (entry 6, OvInitGEOEnv: moved out of resident code
; 2026-11-25 for room). Destroys A, X.
InitGEOEnv:
        jsr OvlCall
        .byte 100, 6

        .segment "OVL11"                ; overlay module 11: dialog state

        jmp OvSaveState         ; entry 0
        jmp OvRestoreState      ; entry 3
        jmp OvDrawDlgBox        ; entry 6
        jmp OvRestoreBox        ; entry 9
        jmp OvGone              ; entry 12 (unused)

; (entry 12 was the file box's arrows: module 155 since 2026-12-16, #62)
OvGone: rts

; The box on the foreground screen: shadow (one card right and down) in
; the pattern of the position byte, white area, frame.
OvDrawDlgBox:
.if MACHINE = 128
        .import boxState
        lda boxState            ; a box is open: GeoUltra's own when its program
        and #BOX_TEXT           ; fetched one of GeoUltra's texts for it, or as
        asl a                   ; soon as it draws one (irq.s boxState)
        ora #BOX_OPEN
        sta boxState
.endif
        jsr TallPlan            ; (module 158: dbGrow, the strip measured)
        jsr TallSave            ; (module 159: the strip saved)
        lda #ST_WR_FORE
        sta dispBufferOn
        ldy #0
        lda (DBoxDesc),y
        and #$1F
        beq @box
        jsr SetPattern
        lda #8
        jsr GrowRect
        jsr Rectangle
@box:   lda #0
        jsr SetPattern
        lda #0
        jsr GrowRect
        lda r4L
        sta rightMargin
        lda r4H
        sta rightMargin+1
        jsr Rectangle
        lda #0
        jsr GrowRect
        lda #$FF
        jsr FrameRectangle
        lda #0
        sta dbIconTab
        sta dbIconTab+1
        sta dbIconTab+2
        sta dbIconTab+3
        rts

; RstrFrmDialogue's part: the dialog's area recovered, shadow first
; (RecoverVector, or pattern 0).
OvRestoreBox:
        ldy #0
.if MACHINE = 128
        sty boxState
.endif
        lda (DBoxDesc),y
        and #$1F
        beq @box
        lda #8
        jsr DlgRect
        jsr Recover
@box:   lda #0
        jsr DlgRect
        jsr Recover
        lda dbGrow              ; the taller box: the strip below the
        beq @end                ; dialog's own area put back (module 158)
        jsr TallStrip
        lda #0
        sta dbGrow
@end:   rts

; GrowRect: DlgRect (A added), the bottom dbGrow lower (the taller box).
GrowRect:
        jsr DlgRect
        clc
        lda r2H
        adc dbGrow
        sta r2H
        rts
.if ::MACHINE = 128
TallPlan:
        jsr OvlCall
        .byte 158, 0
TallSave:
        jsr OvlCall
        .byte 159, 0
TallStrip:
        jsr OvlCall
        .byte 159, 3
.endif

Recover:
        lda RecoverVector
        ora RecoverVector+1
        bne @vector
        lda #0
        jsr SetPattern
        jmp Rectangle
@vector:
        CALLOUT RecoverVector


; Save zero page $22-$38, the globals $849B-$84C0, the icon table, the
; kernal state block and the sprites into dlgBoxRamBuf.
OvSaveState:
        ldx #22
@zp:    lda curPattern,x
        sta SAVE_ZP,x
        dex
        bpl @zp
        ldx #37
@gl:    lda appMain,x
        sta SAVE_GL,x
        dex
        bpl @gl
        lda IconDescVec
        sta SAVE_IC
        lda IconDescVec+1
        sta SAVE_IC+1
        ldx #0
@ks:    cpx #<__KSTATE_SIZE__
        beq @spr
        lda __KSTATE_RUN__,x
        sta SAVE_KS,x
        inx
        bne @ks
@spr:   ldx #7
@ptr:   lda SPR_PTRS,x
        sta SAVE_SPR,x
        dex
        bpl @ptr
        php
        sei
        lda CPU_PORT
        sta dbPort
        lda #RAM_IO
        sta CPU_PORT
        ldx #16
@pos:   lda vicSpr0X,x
        sta SAVE_SPR+8,x
        dex
        bpl @pos
        lda vicSprEnable
        sta SAVE_SPR+25
        lda $D017               ; double height
        sta SAVE_SPR+26
        ldx #2
@prio:  lda $D01B,x             ; priority, multicolour, double width
        sta SAVE_SPR+27,x
        dex
        bpl @prio
        ldx #9
@col:   lda $D025,x             ; multicolours and sprite colours
        sta SAVE_SPR+30,x
        dex
        bpl @col
        lda dbPort
        sta CPU_PORT
        plp
        jsr OvlCall             ; (the state saved: a refusal of the serial
        .byte 127, 3            ; number noted, serials.s; a tail call)

        PORT128 "dialog state: soft sprites in 80 columns; boxes placed by graphMode"
OvRestoreState:
        php
        sei
        ldx #22
@zp:    lda SAVE_ZP,x
        sta curPattern,x
        dex
        bpl @zp
        ldx #37
@gl:    lda SAVE_GL,x
        sta appMain,x
        dex
        bpl @gl
        lda SAVE_IC
        sta IconDescVec
        lda SAVE_IC+1
        sta IconDescVec+1
        ldx #0
@ks:    cpx #<__KSTATE_SIZE__
        beq @spr
        lda SAVE_KS,x
        sta __KSTATE_RUN__,x
        inx
        bne @ks
@spr:   ldx #7
@ptr:   lda SAVE_SPR,x
        sta SPR_PTRS,x
        dex
        bpl @ptr
        lda CPU_PORT
        sta dbPort
        lda #RAM_IO
        sta CPU_PORT
        ldx #16
@pos:   lda SAVE_SPR+8,x
        sta vicSpr0X,x
        dex
        bpl @pos
        lda SAVE_SPR+25
        sta vicSprEnable
        lda SAVE_SPR+26
        sta $D017
        ldx #2
@prio:  lda SAVE_SPR+27,x
        sta $D01B,x
        dex
        bpl @prio
        ldx #9
@col:   lda SAVE_SPR+30,x
        sta $D025,x
        dex
        bpl @col
        lda dbPort
        sta CPU_PORT
        plp
        rts

        .segment "OVL100"

        jmp OvGone100           ; entry 0 (unused)
        jmp OvTextPrompt        ; entry 3 (InitTextPrompt, getstring.s: its
                                ; code follows this module's, as getstring.o
                                ; links after dialog.o)
        jmp OvInitGEOEnv        ; entry 6 (InitGEOEnv, below)
        jmp OvInitMachine       ; entry 9 (InitMachine, load.s: after this
        jmp OvInitEnv           ; entry 12  module's code, as load.o links
                                ; after dialog.o; InitEnv, load.s)

; (entry 0 was the file box's press: module 155 since 2026-12-16, #62)
OvGone100: rts

; OvInitGEOEnv (module 100, entry 6: InitGEOEnv): the default environment of a dialog box (HG2G2022 chapter 14, "Dialog
; Box and Auto Exec Configuration"): plain text, both buffers, mouse
; and icons on, full-screen window and limits, vectors empty
; except intTopVector and RecoverVector, no processes, menus or icons.
OvInitGEOEnv:
        php                     ; no IRQ while intTopVector is cleared
        sei                     ; (geoWrite 2.0 calls this with IRQs on)
        lda #SET_PLAINTEXT
        sta currentMode
        lda #ST_WR_FORE | ST_WR_BACK
        sta dispBufferOn
        lda #MOUSEON_BIT | ICONSON_BIT  ; menus off: measured on GEOS 2.0
        sta mouseOn                     ; (HG2G2022's table says %11100000)
        lda #0
        sta windowTop
        sta leftMargin
        sta leftMargin+1
        sta pressFlag
        sta IconDescVec
        sta IconDescVec+1
        lda #SC_PIX_HEIGHT - 1
        sta windowBottom
        lda SCR_RIGHT
        sta rightMargin
        lda SCR_RIGHT_HI
        sta rightMargin+1
        ldx #37                 ; globals: all zero, then the defaults
        lda #0
@gl:    sta appMain,x
        dex
        bpl @gl
        ldx #0                  ; kernal state: no menus, processes, icons
@ks:    cpx #<__KSTATE_SIZE__
        beq @defs
        sta __KSTATE_RUN__,x
        inx
        bne @ks
@defs:  lda #<InterruptMain
        sta intTopVector
        lda #>InterruptMain
        sta intTopVector+1
        lda #<RecoverRectangle
        sta RecoverVector
        lda #>RecoverRectangle
        sta RecoverVector+1
        lda #SELECTION_DELAY
        sta selectionFlash
        lda #ST_FLASH
        sta iconSelFlag
        lda #SC_PIX_HEIGHT - 1
        sta mouseBottom
        lda SCR_RIGHT
        sta mouseRight
        lda SCR_RIGHT_HI
        sta mouseRight+1
        plp
        rts
