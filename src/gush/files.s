; gush: the file commands (docs/design/GUSH.md, "Commands"): cp, mv, rm, mkdir,
; rmdir, cat, more, df. Questions (y, n, a: all) before an overwrite or
; a delete unless -f, read from GEOS's key queue (GetNextChar: a command
; runs inside keyVector, so it cannot wait for the next keyVector call);
; a progress line for copies from 20 blocks on; RUN/STOP stops them. Own
; code.

        .include "geos.inc"
        .include "gush.inc"

        .import ConPut, ConNewLine, conCol
        .import FileEngine, argc, argLo, argHi
        .import ArgR0, PutArg, Print, Say, Fail, FailPath, Decimal, num
        .import CopyTree, DeleteTree, sinkOn, inHandle, ReadIn
        .import pwdBuf, startDrive
        .import FilesOf, NextFile, stopped, Stat
        .importzp filePtr
        .import TextAt, Phrase, SayPhrase, PhStr, PhNum, phW, txBuf
        .export Ov_CmdCp := CmdCp
        .export Ov_CmdMv := CmdMv
        .export Ov_CmdRm := CmdRm
        .export Ov_CmdMkdir := CmdMkdir
        .export Ov_CmdRmdir := CmdRmdir
        .export Ov_CmdCat := CmdCat
        .export Ov_CmdMore := CmdMore
        .export Ov_CmdDf := CmdDf
        .export Ov_AskRun, AskPath, Copy1, func, Options, firstArg, tracks

GetNextChar     = $C2A7         ; GEOS jump table
FC_OVERWRITE    = 1
FC_RAW          = 2
FILE_EXISTS     = $40
INSUFF_SPACE    = 3             ; (the disk driver's: the disk full)
GROW_TRACKS     = 16            ; Grow: the step (GrowText says it)
FE_BAD_PATH     = $49
FE_IS_FOLDER    = $4B
FE_NOT_FOLDER   = $4A
FE_CANCELLED    = $47
PROGRESS_FROM   = 20            ; blocks: from here a progress line
MORE_ROWS       = ROWS_TEXT - 1 ; more: a page, then the question

        .segment "ZEROPAGE"

text:           .res 2          ; cat: the bytes being shown

        .segment "OV1"                 ; (overlay 1, ovl.s)

; --- Options -----------------------------------------------------------------

; Options: the words after the command that start with "-": their letters
; set flagF (f), flagR (r), flagRaw (R: no CVT), flagP (p: parents),
; tracks (t: the next word a number);
; X = the first other word. C set: an unknown option (said).
Options:
        lda #0
        sta flagF
        sta flagR
        sta flagRaw
        sta flagP
        sta tracks
        sta stopped
        sta grown               ; (Grow: none yet in this command)
        ldx #1
@word:  cpx argc
        bcs @end
        jsr Str2
        ldy #0
        lda (str2),y
        cmp #'-'
        bne @end
@ch:    iny
        lda (str2),y
        beq @next
        cmp #'f'
        bne :+
        sta flagF
        jmp @ch
:       cmp #'r'
        bne :+
        sta flagR
        jmp @ch
:       cmp #'R'
        bne :+
        sta flagRaw
        jmp @ch
:       cmp #'p'
        bne :+
        sta flagP
        jmp @ch
:       cmp #'t'
        bne @bad
        inx                     ; -t N
        cpx argc
        bcs @bad
        stx optAt
        jsr Number
        bcs @bad
        sta tracks
        ldx optAt
@next:  inx
        bne @word
@end:   stx firstArg
        clc
        rts
@bad:   ldx #FE_BAD_PATH
        ldy #$FF
        jsr Fail
        sec
        rts

; Number: word X as a number (0-255) in A. C set when it is none or above 255.
Number: jsr Str2
        ldy #0
        sty value
@d:     lda (str2),y
        beq @end
        sec
        sbc #'0'
        cmp #10
        bcs @bad
        sta digit
        lda value               ; value * 10 + digit, above 255 refused
        asl a                   ; (a carry out of any step: -t 256 would
        bcs @bad                ; otherwise be 0, "fit to files"; sweep of
        asl a                   ; the DNP resize, 2026-12-19)
        bcs @bad
        adc value               ; (C clear after each bcs)
        bcs @bad
        asl a
        bcs @bad
        adc digit
        bcs @bad
        sta value
        iny
        bne @d
@end:   tya                     ; (no digits: none)
        beq @bad
        lda value
        clc
        rts
@bad:   sec
        rts

; Str2: str2 = word X. Destroys A.
str2 = text
Str2:   lda argLo,x
        sta str2
        lda argHi,x
        sta str2+1
        rts

; --- Questions ---------------------------------------------------------------

; AskRun (prog.s RunPrg, from the core): Ask with no answer left from the
; command before (its -f, or an "a").
Ov_AskRun:
        pha
        lda #0
        sta flagF
        pla
; Ask: "gush: CMD: " and a question about a word, "remove WORD? (y/n/a) ",
; and a key: C clear for yes (a: yes, and all after it); C set for no.
; With -f or after "a": yes. The language's letters for the three (text
; SH_YNA) answer too. X = the word, A/Y the question (a text with %1). AskPath: the same with the
; name at askName (a path gush made) instead of a word.
Ask:    pha
        lda argLo,x
        sta askName
        lda argHi,x
        sta askName+1
        pla
AskPath:
        sta askText
        sty askText+1
        lda flagF
        beq :+
        clc
        rts
:       lda #<Gush
        ldy #>Gush
        jsr Print
        ldx #0
        jsr PutArg
        lda #<Colon
        ldy #>Colon
        jsr Print
        lda askName             ; the question, the name in it
        ldy askName+1
        ldx #0
        jsr PhStr
        lda askText
        ldy askText+1
        jsr Phrase
        ldtext T_SH_YNA         ; the language's letters for yes, no, all
        jsr TextAt              ; (in txBuf; y, n and a always work)
@key:   jsr GetNextChar         ; (the IRQ keeps reading the keyboard)
        cmp #0
        beq @key
        cmp #'y'
        beq @yes
        cmp #'n'
        beq @no
        cmp #CR
        beq @no
        cmp #KEY_STOP
        beq @stop
        cmp #'a'
        beq @all
        cmp txBuf
        beq @yes
        cmp txBuf+1
        beq @no
        cmp txBuf+2
        bne @key
@all:   sta flagF               ; all: no more questions
@yes:   jsr ConPut
        jsr ConNewLine
        clc
        rts
@stop:  sta stopped             ; (RUN/STOP: the files after it neither)
@no:    lda #'n'
        jsr ConPut
        jsr ConNewLine
        sec
        rts

; --- cp, mv ------------------------------------------------------------------

; cp [-f] source... target; mv [-f] source... target.
CmdCp:  lda #FE_COPY
        bne CopyMove
CmdMv:  lda #FE_MOVE
CopyMove:
        sta func
        jsr Options
        bcc :+
        rts
:       lda argc                ; at least a source and the target
        sec
        sbc firstArg
        cmp #2
        bcs :+
@args:  ldtext T_SH_CP_ARGS
        jmp Say
:       ldx argc
        dex
        stx targetAt
        jsr ArgR0               ; (a pattern as the target: too many matches
        ldy #0                  ; for one folder; ArgR0 keeps X)
        lda (r0),y
        cmp #GLOB_MARK
        beq @args
        ldx targetAt
        dex                     ; several files (words, or a pattern's): only
        cpx firstArg            ; into a folder, or each goes over the one
        bne @many               ; before (mv -f: only the last kept)
        jsr ArgR0
        ldy #0
        lda (r0),y
        cmp #GLOB_MARK
        bne @start
@many:  ldx targetAt
        jsr ArgR0
        jsr Stat
        bcs @start
        ldx #FE_NOT_FOLDER
        ldy targetAt
        jmp Fail
@start: ldx firstArg
@each:  stx srcAt
        jsr FilesOf             ; one source (a pattern's files, globs.s):
        bcs @next               ; copied or moved
@file:  ldx targetAt
        lda argLo,x
        sta r1L
        lda argHi,x
        sta r1H
        jsr Copy1
        cpx #FE_IS_FOLDER       ; a folder: with -r, cp copies it whole
        bne @more
        lda flagR
        beq @fail
        lda func
        cmp #FE_COPY
        bne @fail
        jsr FileR0
        ldx targetAt
        lda argLo,x
        sta r1L
        lda argHi,x
        sta r1H
        jsr CopyTree
        jmp @more
@fail:  ldx #FE_IS_FOLDER
        jsr FailFile
@more:  jsr NextFile
        bcc @file
@next:  ldx srcAt
        inx
        lda stopped
        bne @end
        cpx targetAt
        bcc @each
@end:   rts

; FileR0: r0 = the file at hand (globs.s). FailFile: error X about it said.
FileR0: lda filePtr
        sta r0L
        lda filePtr+1
        sta r0H
        rts
FailFile:
        lda filePtr
        ldy filePtr+1
        jmp FailPath

; Copy1: func (FE_COPY, FE_MOVE) of the path at r0 to the one at r1,
; with the progress line; there already: asked (unless -f), then again
; with FC_OVERWRITE. Errors said, except FE_IS_FOLDER (X, for cp -r).
; X = the error (0: done, or answered no).
Copy1:  lda r0L
        sta src
        sta askName
        lda r0H
        sta src+1
        sta askName+1
        lda r1L
        sta dst
        lda r1H
        sta dst+1
        lda #0
        sta overwrite
@again: lda src
        sta r0L
        lda src+1
        sta r0H
        lda dst
        sta r1L
        lda dst+1
        sta r1H
        lda flagF               ; -f: overwrite without asking
        ora overwrite
        beq :+
        lda #FC_OVERWRITE
:       ldx flagRaw             ; -R: raw, no CVT
        beq :+
        ora #FC_RAW
:       sta r2L
        lda #<Progress
        sta r3L
        lda #>Progress
        sta r3H
        lda #0
        sta shown
        lda func
        jsr FileEngine
        jsr EndProgress
        txa
        beq @end
        cpx #FE_IS_FOLDER
        beq @end
        cpx #FILE_EXISTS        ; there already: asked
        bne @fail
        lda overwrite
        bne @fail
        ldtext T_SH_Q_OVERWRITE
        jsr AskPath
        ldx #0
        bcs @end
        lda #1
        sta overwrite
        bne @again
@fail:  cpx #FE_CANCELLED       ; RUN/STOP: the files after it neither
        bne :+
        stx stopped
:       cpx #INSUFF_SPACE       ; the target drive full: a DNP drive
        bne :+                  ; grown when the user says so, and tried
        jsr Grow                ; again (nothing was written: FE_COPY
        bcc @again              ; checks the room first)
:       lda src
        ldy src+1
        jsr FailPath
        ldx #0                  ; (said)
@end:   rts

; Grow (Copy1, INSUFF_SPACE; the user's decision of 2026-12-17: ask,
; then grow): the target's drive (dst's, or the current directory's for
; a relative target) a DNP drive A-D, not gush's own, with room for
; GROW_TRACKS more: "add 16 tracks to the full drive /d? (y/n/a)" (-f
; or a: yes without asking, for the first grow of a command only). Yes: FE_RESIZE, C clear. Otherwise C set,
; X the error to say (INSUFF_SPACE; the resize's, ERR_NO_ROOM for its
; REU full). Uses pwdBuf (the
; status line's: made anew each time) as FE_MOUNTINFO's buffer.
Grow:   lda dst
        sta r0L
        lda dst+1
        sta r0H
        ldy #0
        lda (r0),y
        cmp #'/'
        beq @abs
        lda #<pwdBuf            ; relative: the current directory's drive
        sta r0L
        lda #>pwdBuf
        sta r0H
        lda #FE_PWD
        jsr FileEngine
        txa
        bne @no
        tay                     ; (Y = 0)
@abs:   iny
        lda (r0),y              ; "/d", "/d/..."
        sta growPath + 1
        ora #$20
        sec
        sbc #'a'
        cmp #4
        bcs @no
        adc #8                  ; (C clear)
        cmp startDrive
        beq @no
        iny
        lda (r0),y
        beq :+
        cmp #'/'
        bne @no
:       jsr GrowR0
        lda #<pwdBuf
        sta r1L
        lda #>pwdBuf
        sta r1H
        lda #FE_MOUNTINFO
        jsr FileEngine
        txa
        bne @no
        lda r2L
        cmp #DRV_NATIVE
        bne @no
        lda r3L                 ; (at most 255 tracks)
        cmp #256 - GROW_TRACKS
        bcs @no
        adc #GROW_TRACKS
        sta growTo
        lda #<growPath
        sta askName
        lda #>growPath
        sta askName+1
        jsr GrowAsk
        lda src                 ; (askName: Copy1's question's again)
        sta askName
        lda src+1
        sta askName+1
        bcs @no
        jsr GrowR0
        lda growTo
        sta r2L
        lda #FE_RESIZE
        jsr FileEngine
        lda #1                  ; (tried: the next grow asks)
        cpx #INSUFF_SPACE       ; (the resize's: no room in the REU, not
        bne @tried              ; on the disk)
        lda #$80                ; (then no more questions in this command:
        ldx #ERR_NO_ROOM        ; hand test 11, 2026-12-19)
@tried: sta grown
@done:  cpx #1                  ; (C clear for 0)
        rts
@no:    ldx #INSUFF_SPACE
        bne @done               ; (always)

; GrowAsk (Grow): "add 16 tracks to ...? (y/n/a)" (GROW_TRACKS in SH_Q_GROW); C set for no. -f or
; a skip the first question of a command only: after one grow it asks
; again (the user, 2026-12-19: a copy that fills the drive again must
; not grow it unasked, step by step, until the REU is full). flagF is
; put back afterwards (an "a" given now keeps it set). A grow refused for
; want of REU room (grown bit 7) is not offered again in the same
; command: C set without a question. Destroys A, X, Y.
; In the core for room (OV1 is full); called only from OV1's Grow, so
; AskPath (OV1) is in memory.
        .segment "CODE"
GrowAsk:
        bit grown               ; (the REU full already: no)
        bpl :+
        sec
        rts
:       lda flagF
        pha
        lda grown
        beq :+
        lda #0
        sta flagF
:       ldtext T_SH_Q_GROW
        jsr AskPath
        pla                     ; (C kept: AskPath's answer)
        ora flagF
        sta flagF
        rts
        .segment "OV1"

; GrowR0: r0 = growPath.
GrowR0: lda #<growPath
        sta r0L
        lda #>growPath
        sta r0H
        rts

; Progress (the engine's progress routine, r4 = blocks done): from
; PROGRESS_FROM blocks on, the count on its line; RUN/STOP stops (C set).
; It must not call the engine.
Progress:
        lda r4H
        bne @show
        lda r4L
        cmp #PROGRESS_FROM
        bcc @key
@show:  lda #0                  ; the line anew: "  N blocks"
        sta conCol
        lda #1
        sta shown
        lda r4L
        ldy r4H
        ldx #0
        jsr PhNum
        lda #8
        sta phW
        ldtext T_SH_CP_BLOCKS
        jsr Phrase
@key:   jsr GetNextChar
        cmp #KEY_STOP
        beq @stop
        clc
        rts
@stop:  sec
        rts

; EndProgress: a progress line ended. X kept.
EndProgress:
        lda shown
        beq @end
        txa
        pha
        jsr ConNewLine
        pla
        tax
@end:   rts

; --- rm, mkdir, rmdir --------------------------------------------------------

; rm [-f] [-r] path...: each deleted, asked first; with -r a folder
; with everything in it (tree.s).
CmdRm:  jsr Options
        bcs @end
        ldx firstArg
@each:  cpx argc
        bcs @end
        stx srcAt
        jsr FilesOf             ; (a pattern's files, globs.s)
        bcs @next
@file:  lda filePtr
        sta askName
        lda filePtr+1
        sta askName+1
        ldtext T_SH_Q_REMOVE
        jsr AskPath
        bcs @more
        jsr FileR0
        lda #FE_DELETE
        jsr FileEngine
        cpx #FE_IS_FOLDER       ; a folder: with -r, everything in it
        bne @said
        lda flagR
        beq @said
        jsr FileR0
        jsr DeleteTree          ; (its errors said as they come)
        jmp @more
@said:  txa
        beq @more
        jsr FailFile
@more:  jsr NextFile
        bcc @file
@next:  ldx srcAt
        inx
        lda stopped
        beq @each
@end:   rts

; mkdir [-p] [-t N] path...: folders (on a 1581: partitions of N
; tracks); with -p the missing folders above each made too, and one
; there already is no error.
CmdMkdir:
        lda #FE_MKDIR
        bne Each
; rmdir [-f] path...: empty folders removed; one on the Ultimate that
; holds only hidden files (names starting with ".", which no listing
; shows; issue #53) with them after a question (-f: without asking).
CmdRmdir:
        lda #FE_RMDIR
; Each: function A for every path word (r2L = tracks).
Each:   sta func
        jsr Options
        bcs @end
        ldx firstArg
@each:  cpx argc
        bcs @end
        stx srcAt
        jsr ArgR0
        lda flagP               ; mkdir -p: the folders above first
        beq @one
        lda func
        cmp #FE_MKDIR
        bne @one
        jsr Parents
@one:   lda tracks
        sta r2L
        lda func
        jsr FileEngine
        lda flagP               ; (-p: there already is no error)
        beq :+
        cpx #FILE_EXISTS
        bne :+
        ldx #0
:       cpx #FE_HIDDEN
        bne @said
        ldx srcAt               ; "delete the hidden files in path?"
        ldtext T_SH_Q_HIDDEN
        jsr Ask
        ldx #FE_HIDDEN
        bcs @said
        ldx srcAt
        jsr ArgR0
        lda #FE_RMHIDDEN
        jsr FileEngine
@said:  txa
        beq @next
        ldy srcAt
        jsr Fail
@next:  ldx srcAt
        inx
        bne @each
@end:   rts

; Parents: mkdir -p: for the path at r0, each folder above it made
; (each "/" after the first character cut there for a moment; errors
; are left to the whole path's own FE_MKDIR, a drive or one there
; already among them). r0 kept.
Parents:
        lda r0L
        sta str2
        lda r0H
        sta str2+1
        ldy #0
@ch:    iny
        lda (str2),y
        beq @end
        cmp #'/'
        bne @ch
        sty partEnd
        lda #0
        sta (str2),y
        lda str2
        sta r0L
        lda str2+1
        sta r0H
        lda tracks
        sta r2L
        lda #FE_MKDIR
        jsr FileEngine          ; (errors: ignored, above)
        ldy partEnd
        lda #'/'
        sta (str2),y
        bne @ch
@end:   lda str2
        sta r0L
        lda str2+1
        sta r0H
        rts

; --- cat, more ---------------------------------------------------------------

; cat path...; more path... (a page at a time: SPACE a page, RETURN a
; line, q stops; not when the output goes to a file). Without a path:
; the input file (< file), if any.
CmdMore:
        lda #1
        bit sinkOn
        bpl Show
CmdCat: lda #0
Show:   sta paging
        lda #0
        sta pageRows
        lda argc
        cmp #2
        bcs @paths
        lda inHandle            ; no path: the input (none: nothing)
        cmp #$FF
        beq @end
        sta handle
        jsr ShowHandle
        jmp @end
@paths: ldx #1
@each:  cpx argc
        bcs @end
        stx srcAt
        jsr ArgR0
        lda #FO_READ
        sta r2L
        lda #FE_OPEN
        jsr FileEngine
        sta handle
        txa
        beq @read
        ldy srcAt
        jsr Fail
        jmp @next
@read:  jsr ShowHandle
        ldy handle
        lda #FE_CLOSE
        jsr FileEngine
@next:  ldx srcAt
        inx
        bne @each
@end:   lda conCol
        beq :+
        jmp ConNewLine
:       rts

; ShowHandle: the open file `handle` shown to its end (or q).
ShowHandle:
@read:  lda #<readBuf
        sta r1L
        lda #>readBuf
        sta r1H
        lda #0
        sta r2L
        lda #1
        sta r2H
        ldy handle              ; (a file, or a pipe: redir.s)
        jsr ReadIn
        txa
        bne @close
        lda r2L                 ; (the bytes read: at most 256)
        sta count
        lda r2H
        beq :+
        lda #0                  ; (256: all of the buffer)
        sta count
        lda #1
:       ora count
        beq @close              ; nothing more
        jsr Bytes
        bcs @close              ; (q)
        lda r2H
        bne @read
        lda r2L
        bne @read
@close: rts

; Bytes: count bytes of readBuf (0: 256) shown: CR a new line, LF and
; other control characters left out, TAB a space, beyond ASCII a dot. C
; set: stop (more: q).
Bytes:  ldy #0
@byte:  sty pos
        lda readBuf,y
        cmp #CR
        beq @nl
        cmp #9
        bne :+
        lda #' '
:       cmp #' '
        bcc @skip
        cmp #127
        bcc @put
        beq @dot
        cmp #129 + 7            ; a language's letters (129 up, its own
        bcs @dot                ; output in a file among them): shown when
        ldx guLang              ; that language is in use
        cpx #REU_TEXTS_EN
        bne @put
@dot:   lda #'.'
@put:   ldx conCol              ; (a full row: a new line, counted)
        cpx #COLS - 1
        bcc :+
        jsr ConPut
        jsr Page
        bcs @end
        jmp @skip
:       jsr ConPut
        jmp @skip
@nl:    jsr ConNewLine
        jsr Page
        bcs @end
@skip:  ldy pos
        iny
        cpy count
        bne @byte
        clc
@end:   rts

; Page: more: after MORE_ROWS lines the question; C set for q.
Page:   lda paging
        beq @go
        inc pageRows
        lda pageRows
        cmp #MORE_ROWS
        bcc @go
        ldtext T_SH_MORE
        jsr Print
        lda conCol              ; (its columns, to wipe it)
        sta moreLen
@key:   jsr GetNextChar
        cmp #' '
        beq @page
        cmp #CR
        beq @line
        cmp #'q'
        beq @quit
        cmp #KEY_STOP
        beq @quit
        bne @key
@page:  lda #0
        sta pageRows
        beq @clear
@line:  lda #MORE_ROWS - 1
        sta pageRows
@clear: lda #0                  ; the question off its line
        sta conCol
        ldx moreLen
@sp:    lda #' '
        stx pos2
        jsr ConPut
        ldx pos2
        dex
        bne @sp
        lda #0
        sta conCol
@go:    clc
        rts
@quit:  jsr ConNewLine
        sec
        rts

; --- df ----------------------------------------------------------------------

; df [path]: blocks free and in all (GEOS drives).
CmdDf:  lda argc
        cmp #2
        bcs @path
        lda #<Dot
        sta r0L
        lda #>Dot
        sta r0H
        jmp @go
@path:  ldx #1
        jsr ArgR0
@go:    lda #FE_DF
        jsr FileEngine
        txa
        beq @show
        ldy #1
        lda argc
        cmp #2
        bcs :+
        ldy #$FF
:       jmp Fail
@show:  lda r1L                 ; free
        ldy r1H
        ldx #0
        jsr PhNum
        lda r2L                 ; in all
        ldy r2H
        ldx #1
        jsr PhNum
        ldtext T_SH_DF
        jmp SayPhrase

Gush:           .byte "gush: ", 0
Colon:          .byte ": ", 0

        .segment "DATA"         ; (the core's: overlay 1 is full)
growPath:       .byte "/?", 0   ; Grow: the full drive
growTo:         .byte 0
grown:          .byte 0         ; Grow: 1 once a grow ran in this
                                ; command, $80 when it found the REU
                                ; full (Options clears it)
        .segment "OV1"
Dot:            .byte ".", 0

        .segment "OV1"

flagF:          .byte 0
flagR:          .byte 0
flagRaw:        .byte 0
flagP:          .byte 0
partEnd:        .byte 0
tracks:         .byte 0
optAt:          .byte 0
firstArg:       .byte 0
value:          .byte 0
digit:          .byte 0
askName:        .word 0
askText:        .word 0
src:            .word 0
dst:            .word 0
func:           .byte 0
targetAt:       .byte 0
srcAt:          .byte 0
overwrite:      .byte 0
shown:          .byte 0
paging:         .byte 0
pageRows:       .byte 0
handle:         .byte 0
count:          .byte 0
pos:            .byte 0
pos2:           .byte 0
moreLen:        .byte 0         ; (the question's columns)

        .segment "BSS"

readBuf:        .res 256
