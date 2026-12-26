; gush, the GeoUltra shell (docs/design/GUSH.md): a GEOS application with a text
; console (console.s), a line editor and commands over the file engine. Step
; 1.3: the frame (screen, status line), the line editor with history
; (edit.s), words and wildcards (parse.s), the commands (cmds.s). Own code.

        .include "geos.inc"
        .include "gush.inc"

        .import ConInit, ConPut, ConNewLine
        .import ConStatus
        .import EdKey, EdPress, Prompt, VarsInit, RunRc, HistLoad
        .import OvlInit, ovlOk, Print, Say, Fail, ArgR0, DrivesInit, Remember
        .import backAt, BackStat
        .import ApiArgc, ApiGetVar, ApiSetVar, ApiReadIn, ApiDecimal, ApiKey, ApiColumn
        .export FileEngine, Status, pwdBuf, startDrive
        .export shownMinute
        .export KeysEnglish, KeysSetting

EnterDeskTop    = $C22C         ; GEOS jump table
StartMouseMode  = $C14E

        .segment "CODE"

Start:  jmp Begin

; The API for external commands (module.s, docs/reference/GUSH_COMMANDS.md): a
; jump table at $0403, which never moves; new entries only at its end
; (and API_VERSION up, module.s).
Api:    jmp ConPut              ; $0403 A: a character (CR: a new line)
        jmp Print               ; $0406 A/Y: a zero-ended text
        jmp ConNewLine          ; $0409 a new line
        jmp FileEngine          ; $040C A: function, Y, r0-r4 (FILE_ENGINE.md)
        jmp Fail                ; $040F X: error, Y: word ($FF: none)
        jmp ArgR0               ; $0412 X: word -> r0
        jmp ApiArgc             ; $0415 -> A: the words
        jmp ApiGetVar           ; $0418 r0: name -> r1: value; C set: none
        jmp ApiSetVar           ; $041B r0: name, r1: value
        jmp ApiReadIn           ; $041E r1, r2 -> r2 read; C set: no input
        jmp ApiDecimal          ; $0421 r0-r1 (32 bits), A: columns
        jmp ApiKey              ; $0424 -> A: a key, waited for
        jmp ApiColumn           ; $0427 A: the cursor to that column (a count)
        .assert Api = $0403, error, "gush's API moved"

Begin:
.if SCREENS
        .import ScreenInit
        jsr ScreenInit          ; (the console for this screen: screen.s)
.endif
        jsr OvlInit             ; (first: dirEntryBuf is gush's entry)
        lda curDrive            ; (cd without a path: its root)
        sta startDrive
        lda guExtTable          ; FileEngine: the extension table + 30
        clc
        adc #FE_ENTRY
        sta feVec
        lda guExtTable+1
        adc #0
        sta feVec+1
        jsr KeysEnglish         ; (the English set while gush runs)
        lda #ST_WR_FORE         ; the foreground only (gush redraws from
        sta dispBufferOn        ; its shadow)
        jsr VarsInit            ; HOME, PATH
        jsr DrivesInit          ; (drives.s: no folder kept per drive yet)
        jsr ConInit
        jsr Remember            ; (the status line; the start folder kept for its drive)
        ldtext T_SH_HELLO
        jsr Say
        lda ovlOk               ; (overlay commands fail without them)
        bne :+
        ldtext T_SH_NOOVL1
        jsr Say
        ldtext T_SH_NOOVL2
        jsr Say
:       jsr HistLoad            ; HOME/gush_history, when there
        jsr RunRc               ; HOME/gushrc, when there
        jsr Prompt
        lda #<EdKey
        sta keyVector
        lda #>EdKey
        sta keyVector+1
        clc                     ; the mouse on, where it is (clicks: the
        jsr StartMouseMode      ; cursor on the line, EdPress)
        lda #<EdPress
        sta otherPressVec
        lda #>EdPress
        sta otherPressVec+1
        lda #<Tick
        sta appMain
        lda #>Tick
        sta appMain+1
        rts                     ; (to MainLoop)

; FileEngine: the engine's entry (A = function, Y = handle, r0-r4).
FileEngine:
        jmp (feVec)

; KeysEnglish / KeysSetting: the keyboard's tables English (gush always
; works with the English character set: | { } ~ stay typable, docs/design/
; GUSH.md "Character set"), or those of [system] charset= again (before
; gush ends or hands over to a program or desk accessory). FE_KEYS
; (locale.s; #32). r2L kept (callers set it before); A, X, Y destroyed.
KeysEnglish:
        lda #0
        beq KeysSet
KeysSetting:
        lda #1
KeysSet:
        ldx r2L
        stx keysR2
        sta r2L
        lda #FE_KEYS
        jsr FileEngine
        lda keysR2
        sta r2L
        rts

; Tick (appMain, every MainLoop pass): the status line again when the
; minute changed.
Tick:   lda minutes
        cmp shownMinute
        beq @end
        jsr Status
@end:   rts

; Status: the status line with the current directory and the time; scrolled
; back: how far (back.s).
Status: lda minutes
        sta shownMinute
        lda backAt              ; (scrolled back: how far, back.s)
        ora backAt+1
        beq :+
        jmp BackStat            ; (overlay 5: never while a command runs, so
                                ; overlay code may call Status: backAt is 0 then)
:
        lda #<pwdBuf
        sta r0L
        lda #>pwdBuf
        sta r0H
        lda #FE_PWD
        jsr FileEngine
        txa
        beq :+
        lda #0                  ; (no engine: no path)
        sta pwdBuf
:       lda #<pwdBuf
        sta r0L
        lda #>pwdBuf
        sta r0H
        jmp ConStatus

        .segment "DATA"

feVec:          .word 0
keysR2:         .byte 0         ; (KeysSet: the caller's r2L)
shownMinute:    .byte $FF
startDrive:     .byte 8

        .segment "BSS"

pwdBuf:         .res 256
