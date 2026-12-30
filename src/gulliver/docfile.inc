; GUlliver: a new GEOS document at the place that was chosen (save.s, paint.s: each has its own copy
; in memory, for they are never there together). The includer gives RECORDS, Head, Type, Parent,
; Author, IconLines with their lengths, and imports FileEngine, place, typed, docDrive, docOpen, oldDrive,
; OwnUrl, IconRow, sp.

SaveFile        = $C1ED         ; GEOS jump table
OpenDisk        = $C2A1
OpenRecordFile  = $C274
AppendRecord    = $C289
BUF             = $6000
O_ICON          = $05           ; a header block's places
O_TYPE          = $44
O_CLASS         = $4D
O_AUTHOR        = $61
O_PARENT        = $75
O_FIRST         = $89
O_HEIGHT        = $90
O_INFO          = $A0
INFO_MAX        = 95

; DocFile: the file `place`, with RECORDS empty records and open, on the last one. C set: an error, A/Y = 0
; (the message for all of these: copy.s).
DocFile:
        lda curDrive
        sta oldDrive
        lda docDrive
        jsr SetDevice
        jsr OpenDisk
        txa
        bne @not
        LoadW r0, place         ; an empty file of that name (one that was there goes): its
        lda #FO_WRITE           ; folder is made the open one by it
        sta r2L
        lda #FE_OPEN
        jsr FileEngine
        cpx #0
        bne @not
        tay
        lda #FE_CLOSE
        jsr FileEngine
        txa
        bne @not
        LoadW r0, place
        LoadW r1, typed         ; (its name as GEOS has it)
        lda #FE_SELECT
        jsr FileEngine
        txa
        bne @not
        LoadW r0, typed
        jsr DeleteFile
        txa
        bne @not
        jsr Header
        LoadW r9, BUF
        lda #0
        sta r10L
        jsr SaveFile
        inc docOpen
        txa
        bne @not
        LoadW r0, typed
        jsr OpenRecordFile
        txa
        bne @not
        lda #RECORDS
        sta lines
@rec:   jsr AppendRecord
        txa
        bne @not
        dec lines
        bne @rec
        clc
        rts
@not:   lda #0                  
        tay
        sec
        rts

; Header: the file's header block in BUF.
Header: ldx #0
        txa
@clear: sta BUF,x
        inx
        bne @clear
        ldx #HEAD_N - 1
@head:  lda Head,x
        sta BUF,x
        dex
        bpl @head
        ldx #62                 ; the icon: a sheet with lines
@icon:  lda IconRow,x
        cpx #3
        bcc @edge
        cpx #60
        bcc :+
@edge:  lda #$FF
:       sta BUF + O_ICON,x
        dex
        bpl @icon
        ldx #ICON_LINES - 1
@line:  ldy IconLines,x
        lda #$9F
        sta BUF + O_ICON,y
        lda #$FF
        sta BUF + O_ICON + 1,y
        lda #$F9
        sta BUF + O_ICON + 2,y
        dex
        bpl @line
        ldx #TYPE_N - 1
@type:  lda Type,x
        sta BUF + O_TYPE,x
        dex
        bpl @type
        ldx #PARENT_N - 1
@parent:
        lda Parent,x
        sta BUF + O_PARENT,x
        dex
        bpl @parent
        ldx #AUTHOR_N - 1
@author:
        lda Author,x
        sta BUF + O_AUTHOR,x
        dex
        bpl @author
.ifdef Pages                    ; (geoWrite's own: the first page is 1, a page's height)
        inc BUF + O_FIRST
        lda #<752
        sta BUF + O_HEIGHT
        lda #>752
        sta BUF + O_HEIGHT + 1
.endif
        jsr OwnUrl              ; its info: where it is from
        ldy #0
@info:  lda (sp),y
        beq @r
        sta BUF + O_INFO,y
        iny
        cpy #INFO_MAX
        bcc @info
@r:     rts

