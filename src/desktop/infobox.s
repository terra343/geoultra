; GeoUltra Desktop: Info and validate disk (overlay 10, ovl.s; moved out
; of overlay 7, ctxmenu.s, on 2026-12-17 when the context menu got its
; submenus: the user's choice, the icon cache gave the 4 KB). Info shows
; an entry's name, kind, size, date and GEOS class in a dialog (FE_STAT,
; so an Ultimate file's real size too); a GEOS file the full box (#60).
; Validate checks a disk (Super Validate 64/128's checks and reports, by
; Paul B. Murdaugh, with his permission). Own code.

        .include "geos.inc"
        .include "desktop.inc"

        .import Dialog, FileEngine, entryInfo, entryName
        .import EntryR0, MenuCells, ShadowCells, BusyPause, BusyResume
        .import px0, px1, py0, py1
        .import cur, count, Fetch, IsDotDot, path
        .import Busy, Idle, Refresh
        .export Ov_Info, Ov_Validate
Ov_Info = Info

LINE_LEN        = 40            ; an Info line, at most
FULL_T          = 24
FULL_B          = 175
FULL_L          = 32
FULL_R          = 287
COM_TOP         = 90
COM_DY          = 11
COM_LINES       = 3
COM_W           = FULL_R - FULL_L - 24 ; a comment line's pixels
HDR_ICON        = 4             ; the header: its icon (a $BF packet),
HDR_AUTHOR      = $61           ; an application's author, a document's
HDR_PARENT      = $75           ; program (20 bytes each)
VR_WHAT         = 0             ; FE_VALIDATE's report (engine.inc)
VR_WHY          = 1
VR_T            = 2
VR_PT           = 4
VR_REC          = 6
VR_PAGE         = 7
VR_NAME         = 8
VR_FILES        = 25
VR_BLOCKS       = 27
VR_FREED        = 29
VR_ALLOC        = 31
VR_LEN          = 33
VE_OPEN         = 1
VE_DIRPAGE      = 3
VE_RECORD       = 6
NAME_SHOWN      = 26            ; Info's name: its first characters (bold,
                                ; within the dialog's 176 pixels)
O_CLASS         = $4D           ; a file header's class (permanent name)
APPL_DATA       = 7             ; GEOS file type
line1           = infoLine1     ; the dialog's lines, in APP_SPARE (desktop.inc;
line2           = infoLine2     ; the segment SPARE, desktop.cfg; line6 is the
line3           = infoLine3     ; overlay's); their labels named apart from
line4           = infoLine4     ; other files' line1-4 for the tests
line5           = infoLine5

        .segment "OV10"

; --- Info ----------------------------------------------------------------

; Info (the context menu, the toolbar's info button): the entry under
; the cursor in a dialog: its name, kind, size, date and GEOS class
; (FE_STAT: the size an Ultimate listing leaves out too). A GEOS file:
; the full box (#60) with its icon, author or program and comment, from
; the header FE_STAT left in fileHeader. Nothing for ".." or an empty
; folder.
Info:   lda count
        ora count+1
        beq @end
        lda cur
        ldx cur+1
        jsr Fetch
        jsr IsDotDot
        beq @end
        ldx #0                  ; line1: the name in bold (cut to fit)
        lda #BOLDON
        sta line1
@name:  lda entryName,x
        beq @named
        sta line1 + 1,x
        inx
        cpx #NAME_SHOWN
        bcc @name
@named: lda #PLAINTEXT
        sta line1 + 1,x
        lda #0
        sta line1 + 2,x
        jsr EntryR0             ; (a "/" in the name: #26)
        lda #<info
        sta r1L
        lda #>info
        sta r1H
        lda #0
        sta r2L
        sta r2H
        lda #FE_STAT
        jsr FileEngine
        txa
        sta vErr                ; (Validate's: free here; Full needs 0)
        beq :+
        ldx #INFO_LEN - 1       ; (it failed: what the listing said)
@copy:  lda entryInfo,x
        sta info,x
        dex
        bpl @copy
:       jsr KindLine
        jsr SizeLine
        jsr DateLine
        jsr ClassLine
        lda info + FI_KIND
        cmp #K_GEOS
        bne :+
        lda vErr                ; (FE_STAT failed: fileHeader is another
        beq Full                ; file's, the small box)
:       lda #<infoDlg
        sta r0L
        lda #>infoDlg
        sta r0H
        jmp Dialog
@end:   rts

; Full: a GEOS file's full Info box (#60): the lines above, line6 its
; author (an application's, header $61) or its program (a document's,
; $75), the comment wrapped (Wrap); the box larger than DEF_DB_POS, its
; colour cells as theme.s Dialog sets them for that one.
Full:   jsr ByLine
        jsr Wrap
        lda #FULL_L / 8
        sta px0
        lda #(FULL_R + 8) / 8
        sta px1
        lda #FULL_T / 8
        sta py0
        lda #(FULL_B + 8) / 8
        sta py1
        jsr MenuCells
        jsr BusyPause
        lda #<fullDlg
        sta r0L
        lda #>fullDlg
        sta r0H
        jsr DoDlgBox
        jsr BusyResume
        lda #FULL_L / 8
        sta px0
        lda #(FULL_R + 8) / 8
        sta px1
        lda #FULL_T / 8
        sta py0
        lda #(FULL_B + 8) / 8
        sta py1
        jmp ShadowCells

; ByLine: line6 = "Author: " and header $61 (an application's author),
; for a document (APPL_DATA) "Program: " and $75 (the program that made
; it); empty when the field is.
ByLine: ldy #0
        sty line6
        ldx #HDR_AUTHOR
        lda #<AuthorWord
        sta r0L
        lda #>AuthorWord
        sta r0H
        lda info + FI_GTYPE
        cmp #APPL_DATA
        bne :+
        ldx #HDR_PARENT
        lda #<ProgWord
        sta r0L
        lda #>ProgWord
        sta r0H
:       lda fileHeader,x        ; (empty: no line)
        cmp #' ' + 1
        bcc @end
@w:     lda (r0),y
        beq @name
        sta line6,y
        iny
        bne @w
@name:  lda #20                 ; (the field: 20 bytes)
        sta tmpY
@ch:    lda fileHeader,x
        cmp #' '                ; (a control character or 0: its end)
        bcc @zero
        sta line6,y
        iny
        inx
        dec tmpY
        bne @ch
@zero:  lda #0
        sta line6,y
@end:   rts

; Wrap: the comment (header $A0-$FF, its last byte made 0) in COM_LINES
; lines of COM_W pixels at most, broken at a space (in a long word at a
; character, which is lost): the break becomes 0 in fileHeader itself
; (FE_STAT's copy, not written back), each line's start goes into
; fullDlg. Control characters become spaces.
Wrap:   ldx #COM_LINES - 1      ; no lines yet
@none:  stx wl
        lda #<Nothing
        ldy #>Nothing
        jsr Store
        ldx wl
        dex
        bpl @none
        lda #0
        sta fileHeader + $FF
        sta wl
        ldx #O_GHINFO_TXT
@line:  lda fileHeader,x
        beq @end
        stx ls
        lda #0
        sta ww
        lda #$FF                ; (no space yet; $FF holds the end)
        sta sp
@ch:    lda fileHeader,x
        beq @last
        cmp #' '
        bcs :+
        lda #' '
        sta fileHeader,x
:       cmp #' '
        bne :+
        stx sp
:       stx tmpX
        jsr GetCharWidth
        ldx tmpX
        clc
        adc ww
        bcs @break
        cmp #COM_W
        bcs @break
        sta ww
        inx
        bne @ch
@last:  jsr StoreLs
@end:   rts
@break: ldy sp                  ; at the line's last space, else here
        cpy #$FF
        beq :+
        tya
        tax
:       lda #0
        sta fileHeader,x
        jsr StoreLs
        inx
        inc wl
        lda wl
        cmp #COM_LINES
        bcc @line
        rts

; StoreLs: line wl starts at fileHeader + ls. Store: at A/Y. Keeps X.
StoreLs:
        lda ls
        ldy #>fileHeader
Store:  stx tmpX                ; (X kept: through tmpX)
        ldx wl
        pha
        lda ComOff,x
        tax
        pla
        sta fullDlg,x
        tya
        sta fullDlg + 1,x
        ldx tmpX
        rts

; InfoArt (fullDlg's DB_USR_ROUT): the file's icon at the box's top left
; (when the header has one: a $BF packet, as iconview.s checks) and the
; comment's frame.
InfoArt:
        lda fileHeader + HDR_ICON
        cmp #$BF
        bne @frame
        lda #<(fileHeader + HDR_ICON)
        sta r0L
        lda #>(fileHeader + HDR_ICON)
        sta r0H
        lda #(FULL_L + 8) / 8
        sta r1L
        lda #FULL_T + 6
        sta r1H
        lda #3
        sta r2L
        lda #21
        sta r2H
        jsr BitmapUp
@frame: lda #FULL_T + COM_TOP
        sta r2L
        lda #FULL_T + COM_TOP + COM_LINES * COM_DY + 4
        sta r2H
        lda #<(FULL_L + 6)
        sta r3L
        lda #>(FULL_L + 6)
        sta r3H
        lda #<(FULL_R - 6)
        sta r4L
        lda #>(FULL_R - 6)
        sta r4H
        lda #$FF
        jmp FrameRectangle

; KindLine: line2 = "Kind: " and the entry's kind (GEOS files: by their
; GEOS type).
KindLine:
        lda #0                  ; (into line2)
        sta which
        ldy #0
        lda #<KindWord
        ldx #>KindWord
        jsr Cat
        ldx info + FI_KIND
        cpx #K_GEOS
        bne @kind
        lda info + FI_GTYPE     ; a GEOS file: its GEOS type's name
        cmp #GTYPES_N
        bcc :+
        lda #0
:       tax
        lda GLo,x
        pha
        lda GHi,x
        tax
        pla
        jmp CatEnd
@kind:  cpx #KINDS_N
        bcc :+
        ldx #KINDS_N - 1
:       lda KLo,x
        pha
        lda KHi,x
        tax
        pla
        jmp CatEnd

; SizeLine: line3 = "Size: " and the size: blocks on GEOS drives (and
; KB), bytes on the Ultimate (KB from 64 KB); empty for folders and
; drives.
SizeLine:
        lda #1                  ; (into line3)
        sta which
        ldy #0
        lda info + FI_KIND
        cmp #K_GEOS
        beq @blocks
        cmp #K_CBM
        beq @blocks
        cmp #K_UFILE
        beq @bytes
        jmp Empty
@blocks:
        jsr SizeWord
        lda info + FI_SIZE
        ldx info + FI_SIZE + 1
        jsr Decimal
        lda #<BlocksWord
        ldx #>BlocksWord
        jmp CatEnd
@bytes: jsr SizeWord
        lda info + FI_SIZE + 2  ; from 64 KB: in KB (bytes / 1024)
        ora info + FI_SIZE + 3
        bne @kb
        lda info + FI_SIZE
        ldx info + FI_SIZE + 1
        jsr Decimal
        lda #<BytesWord
        ldx #>BytesWord
        jmp CatEnd
@kb:    lda info + FI_SIZE + 1  ; bytes 1-3 >> 2
        sta numL
        lda info + FI_SIZE + 2
        sta numH
        lda info + FI_SIZE + 3
        lsr a
        ror numH
        ror numL
        lsr a
        ror numH
        ror numL
        lda numL
        ldx numH
        jsr Decimal
        lda #<KBWord
        ldx #>KBWord
        jmp CatEnd

; SizeWord: "Size: " into line3 (Y on).
SizeWord:
        lda #<SizeText
        ldx #>SizeText
        jmp Cat

; DateLine: line4 = "Date: 12 Nov 1986  21:42" for GEOS files (as their
; directory entry has it), else empty.
; Empty4: line4 empty (DateLine: no date).
Empty4: lda #0
        sta line4
        rts
DateLine:
        ldy #0
        lda info + FI_KIND
        cmp #K_GEOS
        bne Empty4
        lda info + FI_DATE + 1  ; (a month 1-12, else no date)
        beq Empty4
        cmp #13
        bcs Empty4
        lda #<DateWord
        ldx #>DateWord
        jsr Cat4
        lda info + FI_DATE + 2  ; day
        ldx #0
        jsr Dec4
        lda #' '
        jsr Put4
        lda info + FI_DATE + 1  ; month: its three letters ((m - 1) * 3)
        sec
        sbc #1
        sta tmpX
        asl a
        adc tmpX
        tax
        lda MonN,x
        jsr Put4
        lda MonN + 1,x
        jsr Put4
        lda MonN + 2,x
        jsr Put4
        lda #' '
        jsr Put4
        lda info + FI_DATE      ; year: 19yy from 80, else 20yy
        cmp #80
        lda #<1900
        ldx #>1900
        bcs :+
        lda #<2000
        ldx #>2000
:       clc
        adc info + FI_DATE
        bcc :+
        inx
:       jsr Dec4
        lda #' '
        jsr Put4
        jsr Put4
        lda info + FI_DATE + 3  ; hour, minute
        ldx #0
        jsr Dec4
        lda #':'
        jsr Put4
        lda info + FI_DATE + 4
        cmp #10
        bcs :+
        pha
        lda #'0'
        jsr Put4
        pla
:       ldx #0
        jsr Dec4
        lda #0
        sta line4,y
        rts

; ClassLine: line5 = "Class: " and a GEOS file's permanent name (its
; header's class, cut at its first zero or 20 characters), else empty.
ClassLine:
        lda #0
        sta line5
        lda info + FI_KIND
        cmp #K_GEOS
        bne @end
        ldy #0
        ldx #0
@w:     lda ClassWord,x
        beq @name
        sta line5,y
        inx
        iny
        bne @w
@name:  ldx #0
@ch:    lda fileHeader + O_GHFNAME,x
        beq @zero
        cmp #' '                ; (control characters: not shown)
        bcc @zero
        sta line5,y
        iny
        inx
        cpx #20
        bcc @ch
@zero:  lda #0
        sta line5,y
@end:   rts

; Empty: line3 empty.
Empty:  lda #0
        sta line3
        rts

; Cat: the text at A/X into line2 or line3 (which) from Y; CatEnd: the
; same, then its end. Y on.
Cat:    sta r0L
        stx r0H
        sty tmpY
        ldy #0
@ch:    lda (r0),y
        beq @end
        sty r1L
        ldy tmpY
        jsr PutL
        inc tmpY
        ldy r1L
        iny
        bne @ch
@end:   ldy tmpY
        rts
CatEnd: jsr Cat
        lda #0
        jmp PutL

; PutL: A into the line being built (line2 while which is 0, else
; line3) at Y. Keeps A, Y.
PutL:   ldx which
        beq :+
        sta line3,y
        rts
:       sta line2,y
        rts

; Cat4, Put4, Dec4: the same into line4.
Cat4:   sta r0L
        stx r0H
        sty tmpY
        ldy #0
@ch:    lda (r0),y
        beq @end
        sty r1L
        ldy tmpY
        sta line4,y
        inc tmpY
        ldy r1L
        iny
        bne @ch
@end:   ldy tmpY
        rts
Put4:   sta line4,y
        iny
        rts
Dec4:   jsr Digits
        ldx #0
@c:     lda digits,x
        beq @end
        jsr Put4
        inx
        bne @c
@end:   rts

; Decimal: A/X in decimal into the line being built (PutL) at Y; Y on.
Decimal:
        jsr Digits
        ldx #0
@c:     lda digits,x
        beq @end
        stx tmpX
        jsr PutL
        ldx tmpX
        iny
        inx
        bne @c
@end:   rts

; --- Validate disk (issue #11) -------------------------------------------

; Ov_Validate (geos > GeoUltra > validate disk; the context menu): the
; disk of the drive under the cursor (an entry of "/"), else of the
; current folder's drive, checked by FE_VALIDATE (src/kernal/enginevalid.s)
; with the hourglass; the report in Info's dialog: all well, the files
; and blocks and what the BAM written anew freed and took; an error, the
; file, the part, what is wrong with which block and the block before it
; (Super Validate 64/128's reports, by Paul B. Murdaugh, with his
; permission). The list read again after a BAM was written (Refresh,
; resident; the last call, as overlay code may not return into it).
Ov_Validate:
        jsr GotoFirstMenu
        jsr DiskPath
        lda #<vRep
        sta r1L
        lda #>vRep
        sta r1H
        jsr Busy
        lda #FE_VALIDATE
        jsr FileEngine
        jsr Idle                ; (keeps X: the error)
        stx vErr
        jsr Clear5
        lda vErr
        bne @fail
        lda vRep + VR_WHAT
        beq @ok
        jmp VBad
@fail:  jsr Title
        lda #1
        jsr Line
        ldx #3                  ; the error's words (the last: any other)
        lda vErr
:       cmp ErrOf,x
        beq :+
        dex
        bne :-
:       lda ErrLo,x
        pha
        lda ErrHi,x
        tax
        pla
        jsr VCat
        jmp Show
@ok:    jsr Title
        lda #1                  ; "3 files, 107 blocks in use"
        jsr Line
        ldx #VR_FILES
        lda #<TFile
        ldy #>TFile
        jsr Count
        lda #<TCOMMA
        ldx #>TCOMMA
        jsr VCat
        ldx #VR_BLOCKS
        jsr Blocks
        lda #<TINUSE
        ldx #>TINUSE
        jsr VCat
        lda #2
        jsr Line
        lda #<TANEW
        ldx #>TANEW
        jsr VCat
        lda #3                  ; "1 block freed, 0 taken"
        jsr Line
        ldx #VR_FREED
        jsr Blocks
        lda #<TFREED
        ldx #>TFREED
        jsr VCat
        ldx #VR_ALLOC
        jsr Word
        lda #<TTAKEN
        ldx #>TTAKEN
        jsr VCat
        jsr Show
        jmp Refresh

; VBad: an error's report (the disk left as it was).
VBad:   cmp #VE_OPEN
        bne :+
        jsr Title
        lda #1
        jsr Line
        lda #<TOPEN
        ldx #>TOPEN
        jsr VCat
        jmp @left
:       lda vRep + VR_NAME      ; line 1: the file's name in bold, else the title
        bne :+
        jsr Title
        jmp @what
:       lda #0
        jsr Line
        lda #BOLDON
        jsr VCh
        lda #<(vRep + VR_NAME)
        ldx #>(vRep + VR_NAME)
        jsr VCat
@what:  lda #1                  ; line 2: the part
        jsr Line
        ldx vRep + VR_WHAT
        lda WhatLo-2,x
        pha
        lda WhatHi-2,x
        tax
        pla
        jsr VCat
        lda vRep + VR_WHAT
        cmp #VE_DIRPAGE
        bne :+
        lda vRep + VR_PAGE
        ldx #0
        jsr VNum
:       lda vRep + VR_WHAT
        cmp #VE_RECORD
        bne :+
        lda vRep + VR_REC
        ldx #0
        jsr VNum
:       lda #<TISBAD
        ldx #>TISBAD
        jsr VCat
        lda #2                  ; line 3: what is wrong with which block
        jsr Line
        ldx vRep + VR_WHY
        lda WhyLo-1,x
        pha
        lda WhyHi-1,x
        tax
        pla
        jsr VCat
        ldx #VR_T
        jsr VBlock
        ldx vRep + VR_WHY
        lda Why2Lo-1,x
        pha
        lda Why2Hi-1,x
        tax
        pla
        jsr VCat
        lda #3                  ; line 4: the block before it
        jsr Line
        lda vRep + VR_PT
        beq :+
        lda #<TBEFORE
        ldx #>TBEFORE
        jsr VCat
        ldx #VR_PT
        jsr VBlock
        jmp @left
:       lda #<TNONE
        ldx #>TNONE
        jsr VCat
@left:  lda #4                  ; line 5
        jsr Line
        lda #<TLEFT
        ldx #>TLEFT
        jsr VCat
        ; fall through
; Show: Info's dialog with the five lines.
Show:   lda #<infoDlg
        sta r0L
        lda #>infoDlg
        sta r0H
        jmp Dialog

; Clear5: the five lines empty. Destroys A.
Clear5: lda #0
        sta line1
        sta line2
        sta line3
        sta line4
        sta line5
        rts

; Title: line 1 = "validate disk" in bold.
Title:  lda #0
        jsr Line
        lda #BOLDON
        jsr VCh
        lda #<VTitle
        ldx #>VTitle
        jmp VCat

; Line: r14 = line A's start (0-4), vAt = 0.
Line:   tax
        lda LineLo,x
        sta r14L
        lda LineHi,x
        sta r14H
        lda #0
        sta vAt
        rts

; VCh: A added to the line (and its end). VCat: the text at A/X.
; Destroy A, X, Y.
VCh:    ldy vAt
        sta (r14),y
        iny
        sty vAt
        lda #0
        sta (r14),y
        rts
VCat:   sta r0L
        stx r0H
        lda #0
        sta vI
@ch:    ldy vI
        lda (r0),y
        beq @end
        jsr VCh
        inc vI
        bne @ch
@end:   rts

; VNum: A/X in decimal added. Word: the report's word at X.
VNum:   jsr Digits
        ldx #0
@c:     lda digits,x
        beq @end
        stx vI
        jsr VCh
        ldx vI
        inx
        bne @c
@end:   rts
Word:   lda vRep,x
        pha
        lda vRep + 1,x
        tax
        pla
        jmp VNum

; Count: the report's word at X and the noun A/Y, plural unless it is 1.
; Blocks: the noun "block". VBlock: the report's T/S at X.
Blocks: lda #<TBlock
        ldy #>TBlock
Count:  sta vNoun
        sty vNoun+1
        stx vI2
        jsr Word
        lda vNoun
        ldx vNoun+1
        jsr VCat
        ldx vI2
        lda vRep + 1,x
        bne :+
        lda vRep,x
        cmp #1
        beq @one
:       lda #'s'
        jmp VCh
@one:   rts
VBlock: stx vI2
        lda vRep,x
        ldx #0
        jsr VNum
        lda #'/'
        jsr VCh
        ldx vI2
        lda vRep + 1,x
        ldx #0
        jmp VNum

LineLo: .byte <line1, <line2, <line3, <line4, <line5
LineHi: .byte >line1, >line2, >line3, >line4, >line5
; the parts (VE_BORDER 2 to VE_FOLDER 8), the errors (VW_LINK 1 to
; VW_DEEP 4) and their ends; FileEngine's errors (0: any other)
WhatLo: .byte <W2, <W3, <W4, <W5, <W6, <W7, <W8
WhatHi: .byte >W2, >W3, >W4, >W5, >W6, >W7, >W8
WhyLo:  .byte <Y1, <Y2, <Y2, <Y4
WhyHi:  .byte >Y1, >Y2, >Y2, >Y4
Why2Lo: .byte <Z1, <Z2, <Z3, <TEND
Why2Hi: .byte >Z1, >Z2, >Z3, >TEND
ErrOf:  .byte 0, FE_NOT_SUPPORTED, WR_PR_ON, INSUFF_SPACE
ErrLo:  .byte <EDISK, <ENOTGEOS, <ELOCK, <ENOREU
ErrHi:  .byte >EDISK, >ENOTGEOS, >ELOCK, >ENOREU
W2:     .byte "the border block", 0
W3:     .byte "directory page ", 0
W4:     .byte "its header block", 0
W5:     .byte "its VLIR index", 0
W6:     .byte "VLIR record ", 0
W7:     .byte "the file", 0
W8:     .byte "the folder's header", 0
TISBAD: .byte " is bad", 0
Y1:     .byte "a link to ", 0
Y2:     .byte "block ", 0
Y4:     .byte "folders too deep at ", 0
Z1:     .byte ", off the disk", 0     ; (the longest line: "a link to
                                ; 255/255, off the disk", 31 characters
                                ; fit the box)
Z2:     .byte " cannot be read", 0
Z3:     .byte " is used twice", 0
TEND:   .byte 0
TBEFORE: .byte "the block before it: ", 0
TNONE:  .byte "no block before it", 0
TLEFT:  .byte "the disk is left as it was", 0
TOPEN:  .byte "the disk cannot be opened", 0
TCOMMA: .byte ", ", 0
TINUSE: .byte " in use", 0
TANEW:  .byte "the BAM written anew:", 0
TFREED: .byte " freed, ", 0
TTAKEN: .byte " taken", 0
ENOTGEOS: .byte "only drives A-D can be checked", 0
ELOCK:  .byte "drive E cannot be changed", 0
ENOREU: .byte "no REU bank free for the check", 0
EDISK:  .byte "a disk error", 0
TFile:  .byte " file", 0
TBlock: .byte " block", 0
VTitle: .byte "validate disk", 0  ; (the report's title: the menus' words)

        .include "digits.inc"   ; (Digits: shared with about.s)

; DiskPath: the drive a disk action is for: r0 = the list's folder
; (path), DISK_PATH = "/" and its drive's letter ("/" alone in "/"); in
; "/" with the cursor on a drive's entry, that drive: r0 = DISK_PATH =
; "/" and its letter. Destroys A, X, Y.
DiskPath:
        lda #<path
        sta r0L
        lda #>path
        sta r0H
        lda path + 1            ; (0 in "/")
        bne @set
        lda count
        ora count+1
        beq @set                ; (A = 0)
        lda cur
        ldx cur+1
        jsr Fetch
        lda entryInfo + FI_KIND
        cmp #K_DRIVE
        bne @root
        lda #<DISK_PATH
        sta r0L
        lda #>DISK_PATH
        sta r0H
        lda entryName
        .byte $2C               ; (bit abs: skips the next lda)
@root:  lda #0
@set:   sta DISK_PATH + 1
        lda #'/'
        sta DISK_PATH
        lda #0
        sta DISK_PATH + 2
        rts

KindWord:       .byte "Kind: ", 0
SizeText:       .byte "Size: ", 0
DateWord:       .byte "Date: ", 0
ClassWord:      .byte "Class: ", 0
BlocksWord:     .byte " blocks", 0
BytesWord:      .byte " bytes", 0
KBWord:         .byte " KB", 0
; the kinds (FE_STAT's info: 0 root, 1 drive, 2 folder, 3 GEOS file,
; 4 CBM file, 5 Ultimate file, 6 Ultimate folder)
K0:     .byte "all drives", 0
K1:     .byte "drive", 0
K2:     .byte "folder", 0
K3:     .byte "GEOS file", 0
K4:     .byte "CBM file", 0
K5:     .byte "file on the Ultimate", 0
K6:     .byte "folder on the Ultimate", 0
KINDS_N = 7
KLo:    .byte <K0, <K1, <K2, <K3, <K4, <K5, <K6
KHi:    .byte >K0, >K1, >K2, >K3, >K4, >K5, >K6
; the GEOS types' names (HG2G: 0 non-GEOS ... 15 INPUT_128)
GTYPES_N = 16
GLo:    .byte <G0, <G1, <G2, <G3, <G4, <G5, <G6, <G7, <G8, <G9, <G10, <G11, <G12, <G13, <G14, <G15
GHi:    .byte >G0, >G1, >G2, >G3, >G4, >G5, >G6, >G7, >G8, >G9, >G10, >G11, >G12, >G13, >G14, >G15
G0:     .byte "GEOS file", 0
G1:     .byte "BASIC program", 0
G2:     .byte "machine code program", 0
G3:     .byte "data file", 0
G4:     .byte "system file", 0
G5:     .byte "desk accessory", 0
G6:     .byte "GEOS application", 0
G7:     .byte "GEOS document", 0
G8:     .byte "font", 0
G9:     .byte "printer driver", 0
G10:    .byte "input driver", 0
G11:    .byte "disk driver", 0
G12:    .byte "boot file", 0
G13:    .byte "temporary file", 0
G14:    .byte "auto-exec program", 0
G15:    .byte "input driver (128)", 0
MonN:   .byte "JanFebMarAprMayJunJulAugSepOctNovDec"

; Info's dialog: the name in bold, then four lines (measured: a line
; holds LINE_LEN characters, the dialog's text 176 pixels).
infoDlg:
        .byte DEF_DB_POS | 1
        .byte DBTXTSTR, TXT_LN_X, 14
        .word line1
        .byte DBTXTSTR, TXT_LN_X, 26
        .word line2
        .byte DBTXTSTR, TXT_LN_X, 38
        .word line3
        .byte DBTXTSTR, TXT_LN_X, 50
        .word line4
        .byte DBTXTSTR, TXT_LN_X, 62
        .word line5
        .byte OK, DBI_X_2, DBI_Y_2
        .byte 0

; The full Info box (#60): FULL_T-FULL_B x FULL_L-FULL_R; the icon at
; the top left, the name and kind beside it, the other lines below, the
; comment in a frame (COM_TOP below the box's top), OK under it.
fullDlg:
        .byte 1                 ; (its shadow's pattern; bit 7 clear: the
        .byte FULL_T, FULL_B    ; box's place follows)
        .word FULL_L, FULL_R
        .byte DB_USR_ROUT
        .word InfoArt
        .byte DBTXTSTR, 40, 14
        .word line1
        .byte DBTXTSTR, 40, 26
        .word line2
        .byte DBTXTSTR, 8, 46
        .word line3
        .byte DBTXTSTR, 8, 58
        .word line4
        .byte DBTXTSTR, 8, 70
        .word line5
        .byte DBTXTSTR, 8, 82
        .word line6
        .byte DBTXTSTR, 12, COM_TOP + COM_DY - 1
com1:   .word Nothing
        .byte DBTXTSTR, 12, COM_TOP + 2 * COM_DY - 1
com2:   .word Nothing
        .byte DBTXTSTR, 12, COM_TOP + 3 * COM_DY - 1
com3:   .word Nothing
        .byte OK, (FULL_R - FULL_L) / 8 - 7, FULL_B - FULL_T - 22
        .byte 0
ComOff: .byte com1 - fullDlg, com2 - fullDlg, com3 - fullDlg
        .assert * - ComOff = COM_LINES, error, "ctxmenu.s: a place per comment line"
Nothing:        .byte 0
AuthorWord:     .byte "Author: ", 0
ProgWord:       .byte "Program: ", 0

; Scratch (overlay data: fetched anew with the overlay; the dialogs run
; while it is in)
which:  .res 1
tmpX:   .res 1
tmpY:   .res 1
numL:   .res 1
numH:   .res 1
lead:   .res 1
digit:  .res 1
digits: .res 6
vRep:   .res VR_LEN             ; Validate: FE_VALIDATE's report
vErr:   .res 1                  ; Validate: FileEngine's error
vAt:    .res 1                  ; Validate: the place in the line
vI:     .res 1
vI2:    .res 1
vNoun:  .res 2
info:   .res INFO_LEN
line6:  .res LINE_LEN

wl:     .res 1                  ; Wrap: the line, its start, its width,
ls:     .res 1                  ; its last space
ww:     .res 1
sp:     .res 1

        .segment "SPARE"        ; ($7F40-$7FFF, desktop.cfg)
infoLine1:      .res NAME_SHOWN + 3
infoLine2:      .res LINE_LEN
infoLine3:      .res LINE_LEN
infoLine4:      .res LINE_LEN
infoLine5:      .res LINE_LEN
        .assert infoLine1 = APP_SPARE && DISK_PATH = APP_SPARE, error, "SPARE: at APP_SPARE"

