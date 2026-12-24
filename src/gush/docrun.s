; gush: a document's name starts its program (docs/design/GUSH.md, "Starting
; programs"; overlay 3, ovl.s; #83; geoShell has the idea, none of its code
; or texts is used). The search is the desktop's (src/inc/appfind.inc): the
; program whose class the document's header names, the newest on any drive.
; prog.s RunDoc starts it. Own code.

        .include "geos.inc"
        .include "gush.inc"

        .import FileEngine, prog, progInfo, docDrive, docShort, appName
        .import argc, pwdBuf, failed, Gush, PhWord, PhStr, SayPhrase
        .export Ov_DocFind := DocFind

SetDevice       = $C2B0         ; GEOS jump table
OpenDisk        = $C2A1
FindFTypes      = $C23B
INFO_LEN        = 16
CLASS_LEN       = 12
O_GHP_FNAME     = $75           ; a document's parent application's name

        .segment "OV3"                 ; (overlay 3, ovl.s)

; DocFind (prog.s RunDoc, right after Try found a file that is no program:
; prog, progInfo and fileHeader are its): C clear: a document, its program
; found: appName, docShort and docDrive set, the program's drive and folder
; current. C set: X = DOC_NONE (no document), DOC_SAID (no program for it,
; said) or the error about word 0. Destroys A, Y, r0-r15.
DocFind:
        lda progInfo + FI_KIND
        cmp #K_GEOS
        bne @none
        ldy #CLASS_LEN - 1
@class: lda fileHeader + O_GHP_FNAME,y
        sta appClass,y
        dey
        bpl @class
        lda appClass            ; (no parent named)
        cmp #' ' + 1
        bcc @none
        cmp #127
        bcs @none
        ldx #ERR_WORDS          ; (nothing goes with a document)
        lda argc
        cmp #2
        bcs @end                ; (C set)
        lda prog                ; its drive and folder current
        ldy prog+1
        jsr SelectAt
        bcs @end
        lda curDrive
        sta docDrive
        jsr DocPath
        bcs @end
        jsr AppFind
        bcs @noapp
        jsr Select              ; the search moved them
        bcs @end
        jsr AppGo               ; then the program's
        clc
@end:   rts
@none:  ldx #DOC_NONE
        sec
        rts
@noapp: jsr Select
        inc failed
        jsr Gush
        ldx #0
        jsr PhWord
        ldx #CLASS_LEN          ; (its class without the spaces after it)
@trim:  dex
        lda appClass,x
        cmp #' '
        beq @trim
        lda #0
        sta appClass + 1,x
        lda #<appClass
        ldy #>appClass
        ldx #1
        jsr PhStr
        ldtext T_SH_NOAPP
        jsr SayPhrase
        ldx #DOC_SAID
        sec
        rts

; Select: the document (its path from "/" in pwdBuf): its drive and folder
; current, its short name in docShort (FE_SELECT). SelectAt: the path at A/Y.
; C set: X = the error. Destroy A, Y, r0-r15.
Select: lda #<pwdBuf
        ldy #>pwdBuf
SelectAt:
        sta r0L
        sty r0H
        lda #<docShort
        sta r1L
        lda #>docShort
        sta r1H
        lda #FE_SELECT
        jsr FileEngine
        cpx #1
        rts

; DocPath: pwdBuf (the status line's, made anew each time) = the document's
; path from "/": prog, after gush's folder when it is relative, its "." and
; ".." worked out (Above compares folders' names); path = its first
; PATH_SEEN bytes, for Above. (FE_PWD, gush's folder, does not follow
; FE_SELECT.) C set: X = the error. Destroys A, Y, r0.
DocPath:
        lda #0
        sta pwdBuf
        jsr ProgR0
        lda (r0),y
        cmp #'/'
        beq @start
        lda #<pwdBuf
        sta r0L
        lda #>pwdBuf
        sta r0H
        lda #FE_PWD
        jsr FileEngine
        cpx #1
        bcs @end
@start: ldx #$FF                ; X: pwdBuf's end, without a "/" there
@pwd:   inx
        lda pwdBuf,x
        bne @pwd
        cpx #1                  ; ("/" alone)
        bne :+
        dex
:       jsr ProgR0
@part:  lda (r0),y              ; the next part of prog
        beq @seen
        cmp #'/'
        bne :+
        iny
        bne @part
:       cmp #'.'
        bne @copyit
        iny
        lda (r0),y
        beq @seen               ; ("." the last)
        cmp #'/'
        beq @part               ; (".": nothing)
        cmp #'.'
        bne @dot
        iny
        lda (r0),y
        beq @up
        cmp #'/'
        beq @up
        dey                     ; (a name that starts with "." or "..")
@dot:   dey
@copyit:
        lda #'/'
@put:   sta pwdBuf,x
        inx
        beq @long
        lda (r0),y
        beq @seen
        cmp #'/'
        beq @part
        iny
        bne @put
@long:  ldx #BFR_OVERFLOW       ; (longer than any path)
        sec
@end:   rts
@up:    cpx #0                  ; "..": back over the last part
        beq @part
        dex
        lda pwdBuf,x
        cmp #'/'
        bne @up
        beq @part               ; (always)
@seen:  lda #0
        sta pwdBuf,x
        ldy #PATH_SEEN - 1
@copy:  lda pwdBuf,y
        sta path,y
        dey
        bpl @copy
        clc
        rts

; ProgR0: r0 = prog, Y = 0. Destroys A.
ProgR0: lda prog
        sta r0L
        lda prog+1
        sta r0H
        ldy #0
        rts

        .include "appfind.inc"

appClass:       .res CLASS_LEN + 1      ; (its last byte stays 0)
path:           .res PATH_SEEN
