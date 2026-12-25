; gush: running a command line and the commands (docs/design/GUSH.md,
; "Commands"): exit, clear, echo, pwd, cd here; the file commands
; in files.s, ls in ls.s. Own code.

        .include "geos.inc"
        .include "gush.inc"

        .import ConPut, ConPuts, ConNewLine, ConClear, conCol
        .import FileEngine, Status, pwdBuf, startDrive, RunPrg, KeysSetting
        .import Parse, argc, argLo, argHi
        .import CmdLs, CmdAlias, CmdUnalias
        .import TextAt, SayPhrase, PhStr, PhNum
        .export PhWord, ToDesktop
        .export Run, ArgR0, PutArg, Print, Say, Gush, FreshLine, Fail, FailPath, Decimal, num
        .import CmdCp, CmdMv, CmdRm, CmdMkdir, CmdRmdir, CmdCat, CmdMore, CmdDf
        .import CmdValidate
        .import RunDoc, appName
        .import StartProgram, CmdMount, CmdUmount, CmdResize, CmdMkimg, CmdFree
        .import CmdTurbo, CmdDate, CmdReboot, CmdNtp, CmdSet, CmdUnset
        .import VarSet, varName, IsNameChar, Redirect, EndRedirect, sinkPause
        .export status, failed, Commands
        .import RunScript, CmdSource, depth, exitReq, exitStatus, prog
        .import CmdTest, CmdBracket, CmdRead, CmdTrue, CmdFalse, HistSave
        .import RunModule, CmdIfconfig, CmdWget, DriveSwitch, Remember
        .import CmdHistory, VarFind

EnterDeskTop    = $C22C         ; GEOS jump table

        .segment "ZEROPAGE"

str:            .res 2          ; a text being printed
cmdPtr:         .res 2          ; Run: the command table's entry

        .segment "CODE"

; Run: the line in lineBuf: its words (Parse); leading NAME=value words
; set those variables (Assign: they stay set, unlike sh's for one
; command); the first word left is a command. status ($?): 1 when the
; line failed (an error said), else 0.
Run:    lda #0
        sta failed
        sta sinkPause
        jsr Line
        jsr EndRedirect         ; (a file written: closed)
        lda failed
        sta status
        rts
Line:   jsr Parse
        bcc :+
        inc failed
        ldtext T_SH_TOOMANY
        jmp Say
:       jsr Assign
        jsr Redirect            ; > >> <: files opened, words taken off
        bcc :+
        rts
:       lda argc
        bne :+
        rts
:       jsr DriveSwitch         ; "b:": a drive (drives.s)
        bcs :+
        rts
:
        lda #<Commands          ; the commands, one by one (through a
        sta cmdPtr              ; pointer: the table is over 256 bytes
        lda #>Commands          ; since resize, 2026-12-17)
        sta cmdPtr+1
        lda argLo               ; word 0
        sta str
        lda argHi
        sta str+1
@cmd:   ldy #0
        lda (cmdPtr),y
        beq @unknown
@ch:    lda (cmdPtr),y
        cmp (str),y
        bne @next
        cmp #0
        beq @found
        iny
        bne @ch
@next:  ldy #$FF                ; past its name, its zero and address
@skip:  iny
        lda (cmdPtr),y
        bne @skip
        tya
        clc
        adc #3
        adc cmdPtr              ; (C clear: a name is short)
        sta cmdPtr
        bcc @cmd
        inc cmdPtr+1
        bcs @cmd                ; (always: inc keeps C)
@found: iny                     ; (Y at the name's zero)
        lda (cmdPtr),y
        sta @go+1
        iny
        lda (cmdPtr),y
        sta @go+2
@go:    jmp $FFFF
@unknown:
        jsr StartProgram        ; a program's name?
        txa
        bne :+
        rts
:       cpy #1                  ; (the document's error)
        bne :+
        jmp Fail
:       cpx #IS_MODULE          ; an external command (module.s)
        bne :+
        jmp RunModule
:       cpx #IS_PRG             ; a PRG on a GEOS drive: in BASIC
        bne :+                  ; (prog.s, asked first)
        jmp RunPrg
:       cpx #IS_SCRIPT          ; a plain file: run as a script
        bne :+
        lda prog
        sta r0L
        lda prog+1
        sta r0H
        ldx #1
        jmp RunScript
:       cpx #STRUCT_MISMAT
        bne @nf
        jsr RunDoc              ; a document: with its program (prog.s)
        bcs @nodoc
        ldy #$FF                ; (it did not start)
        cpx #FILE_NOT_FOUND     ; (gone, or in the root above a folder of a
        bne @fail               ; D64-D81, where GEOS does not look for it;
        jsr Gush                ; X = 0 does not occur: DocFind looks for
        inc failed              ; applications only)
        ldx #0
        jsr PhWord
        lda #<appName           ; its name
        ldy #>appName
        ldx #1
        jsr PhStr
        ldtext T_SH_NOAPP
        jmp SayPhrase
@nodoc: cpx #DOC_SAID           ; (no program for it)
        beq @end
        ldy #$FF                ; (about the document, word 0)
        txa
        bne @fail
        jsr Gush                ; there, but no program
        inc failed
        ldx #0
        jsr PhWord
        ldtext T_SH_NOPROG
        jmp SayPhrase
@nf:    cpx #FILE_NOT_FOUND
        beq @none
@fail:  jmp Fail                ; (Y: the word it is about, or $FF)
@none:  inc failed
        jsr Gush
        ldx #0
        jsr PhWord
        ldtext T_SH_NOTFOUND
        jmp SayPhrase
@end:   rts

; The commands: name, zero, address.
Commands:
        .byte "exit", 0
        .word CmdExit
        .byte "clear", 0
        .word ConClear
        .byte "echo", 0
        .word CmdEcho
        .byte "pwd", 0
        .word CmdPwd
        .byte "cd", 0
        .word CmdCd
        .byte "ls", 0
        .word CmdLs
        .byte "cp", 0
        .word CmdCp
        .byte "mv", 0
        .word CmdMv
        .byte "rm", 0
        .word CmdRm
        .byte "mkdir", 0
        .word CmdMkdir
        .byte "rmdir", 0
        .word CmdRmdir
        .byte "alias", 0
        .word CmdAlias
        .byte "unalias", 0
        .word CmdUnalias
        .byte "cat", 0
        .word CmdCat
        .byte "history", 0
        .word CmdHistory
        .byte "more", 0
        .word CmdMore
        .byte "df", 0
        .word CmdDf
        .byte "validate", 0
        .word CmdValidate
        .byte "mkimg", 0
        .word CmdMkimg
        .byte "mount", 0
        .word CmdMount
        .byte "umount", 0
        .word CmdUmount
        .byte "resize", 0
        .word CmdResize
        .byte "free", 0
        .word CmdFree
        .byte "turbo", 0
        .word CmdTurbo
        .byte "reboot", 0
        .word CmdReboot
        .byte "ntp", 0
        .word CmdNtp
        .byte "date", 0
        .word CmdDate
        .byte "ifconfig", 0
        .word CmdIfconfig
        .byte "wget", 0
        .word CmdWget
        .byte "help", 0
        .word CmdHelp
        .byte "set", 0
        .word CmdSet
        .byte "source", 0
        .word CmdSource
        .byte "test", 0
        .word CmdTest
        .byte "[", 0
        .word CmdBracket
        .byte "read", 0
        .word CmdRead
        .byte "true", 0
        .word CmdTrue
        .byte "false", 0
        .word CmdFalse
        .byte "unset", 0
        .word CmdUnset
        .byte 0

; exit [N]: in a script, the script ends (status N, else 0); else back
; to the desktop.
CmdExit:
        lda depth
        bne :+
; ToDesktop: gush ends (exit, the status line's "x"): the desktop, also with
; start=gush, until gush is started again (#81). No return.
ToDesktop:
        lda GU_SAFE
        and #$FF - SHELL_ON
        sta GU_SAFE
        jsr HistSave            ; (hist.s)
        jsr KeysSetting         ; (charset='s keyboard back, gush.s)
        jmp EnterDeskTop
:       lda #0
        sta exitStatus
        lda argc
        cmp #2
        bcc @end
        ldx #1
        jsr ArgStr
        ldy #0
@digit: lda (str),y             ; (0-255; the digits there)
        sec
        sbc #'0'
        cmp #10
        bcs @end
        pha
        lda exitStatus
        asl
        asl
        adc exitStatus
        asl
        sta exitStatus
        pla
        adc exitStatus
        sta exitStatus
        iny
        bne @digit
@end:   inc exitReq
        rts

; help [command]: the commands, or one command's use. The lines are the
; texts SH_HELP1-7; the uses SH_U_*, each starting with its command's
; name (the same in every language), so it is found in them.
CmdHelp:
        lda argc
        cmp #2
        bcs @one
        lda #<(TX_BASE + T_SH_HELP1)
        sta useNo
@all:   lda useNo
        ldy #>(TX_BASE + T_SH_HELP1)
        jsr Say
        inc useNo
        lda useNo
        cmp #<(TX_BASE + T_SH_HELP7 + 1)
        bne @all
        rts
@one:   ldx #1
        jsr ArgStr
        lda #<(TX_BASE + T_SH_U_CAT)
        sta useNo
@line:  lda useNo
        ldy #>(TX_BASE + T_SH_U_CAT)
        jsr TextAt
        ldy #0
@cmp:   lda (r0),y              ; its name: up to a space or its end
        beq @named
        cmp #' '
        beq @named
        cmp (str),y
        bne @skip
        iny
        bne @cmp
@named: lda (str),y
        bne @skip
        jsr ConPuts             ; this one: printed (r0 as TextAt left it)
        jmp ConNewLine
@skip:  inc useNo               ; the next use
        lda useNo
        cmp #<(TX_BASE + T_SH_U_WGET + 1)
        bne :+
        lda #<(TX_BASE + T_SH_U_ALIAS)  ; (the uses since 2026-12-24)
        sta useNo
:       cmp #<(TX_BASE + T_SH_U_WC + 1)
        bne :+
        lda #<(TX_BASE + T_SH_U_LP)     ; (lp, 2026-12-25)
        sta useNo
:       cmp #<(TX_BASE + T_SH_U_LP + 1)
        bne @line
        jsr Gush
        ldx #1
        jsr PhWord
        ldtext T_SH_NOHELP
        jmp SayPhrase
        .assert >(TX_BASE + T_SH_U_CAT) = >(TX_BASE + T_SH_U_WGET + 1), error, "help: the uses in one page"
        .assert >(TX_BASE + T_SH_U_CAT) = >(TX_BASE + T_SH_U_WC + 1), error, "help: the newer uses in that page"
        .assert >(TX_BASE + T_SH_U_CAT) = >(TX_BASE + T_SH_U_LP + 1), error, "help: lp's use in that page"
        .assert >(TX_BASE + T_SH_HELP1) = >(TX_BASE + T_SH_HELP7 + 1), error, "help: its lines in one page"

; echo [-n] words...: the words, one space between; then a new line,
; not with -n.
CmdEcho:
        lda #0
        sta noNl
        ldx #1
        cpx argc
        bcs @first
        jsr ArgStr              ; "-n" exactly
        ldy #0
        lda (str),y
        cmp #'-'
        bne @first
        iny
        lda (str),y
        cmp #'n'
        bne @first
        iny
        lda (str),y
        bne @first
        inc noNl
        inx
@first: stx firstWord
@word:  cpx argc
        bcs @nl
        cpx firstWord
        beq :+
        lda #' '
        stx wordAt
        jsr ConPut
        ldx wordAt
:       stx wordAt
        jsr PutArg
        ldx wordAt
        inx
        bne @word
@nl:    lda noNl
        bne :+
        jmp ConNewLine
:       rts

CmdPwd: jsr Status
        lda #<pwdBuf
        ldy #>pwdBuf
        jmp Say

; cd [path | -]: the current directory (none: the start drive's root;
; "-": the one before, OLDPWD, then said). The folder left goes to
; OLDPWD.
CmdCd:  jsr Status              ; the folder now, kept for OLDPWD
        ldx #$FF
@keep:  inx
        lda pwdBuf,x
        sta prevBuf,x
        bne @keep
        lda #0
        sta cdBack
        lda argc
        cmp #2
        bcs @path
        lda startDrive          ; "/a" .. "/d"
        clc
        adc #'a' - 8
        sta home+1
        lda #<home
        sta r0L
        lda #>home
        sta r0H
        jmp @go
@path:  ldx #1
        jsr ArgR0
        ldy #0                  ; "-": OLDPWD's value
        lda (r0),y
        cmp #'-'
        bne @go
        iny
        lda (r0),y
        bne @go
        jsr OldPwd
        jsr VarFind
        ldx #FILE_NOT_FOUND     ; (none yet)
        bcs @fail
        inc cdBack
        lda r1L
        sta r0L
        lda r1H
        sta r0H
@go:    lda #FE_CD
        jsr FileEngine
        txa
        beq @ok
@fail:  ldy #1
        jmp Fail
@ok:    jsr OldPwd              ; OLDPWD = the folder left
        lda #<prevBuf
        sta r0L
        lda #>prevBuf
        sta r0H
        jsr VarSet
        jsr Remember            ; (drives.s: kept for "b:"; the status
        lda cdBack              ; line; pwdBuf up to date)
        beq @end
        lda #<pwdBuf            ; (cd -: the folder said)
        ldy #>pwdBuf
        jmp Say
@end:   rts

; OldPwd: varName = "OLDPWD".
OldPwd: ldx #OldPwdLen
@ch:    lda OldPwdName,x
        sta varName,x
        dex
        bpl @ch
        rts
OldPwdName:     .byte "OLDPWD", 0
OldPwdLen       = * - OldPwdName - 1

; Decimal: num (4 bytes) in decimal, right-aligned in A columns.
Decimal:
        sta width
        ldx #0                  ; digits, last first, to digits
@digit: lda #0                  ; num /= 10, the remainder in A
        ldy #32
@bit:   asl num
        rol num+1
        rol num+2
        rol num+3
        rol a
        cmp #10
        bcc :+
        sbc #10
        inc num
:       dey
        bne @bit
        ora #'0'
        sta digits,x
        inx
        lda num
        ora num+1
        ora num+2
        ora num+3
        bne @digit
        stx count
@pad:   lda width               ; spaces first
        cmp count
        beq @out
        bcc @out
        dec width
        lda #' '
        jsr ConPut
        jmp @pad
@out:   ldx count
@put:   dex
        bmi @end
        stx count
        lda digits,x
        jsr ConPut
        ldx count
        jmp @put
@end:   rts

; --- Words, texts, errors ----------------------------------------------------

; ArgStr: str = word X. ArgR0: r0 = word X.
ArgStr: lda argLo,x
        sta str
        lda argHi,x
        sta str+1
        rts
ArgR0:  lda argLo,x
        sta r0L
        lda argHi,x
        sta r0H
        rts

; PhWord: word X as %1 of the next phrase (text.s). Destroys A, X, Y.
PhWord: lda argLo,x
        ldy argHi,x
        ldx #0
        jmp PhStr

; PutArg: word X printed. Destroys A, X, Y.
PutArg: lda argLo,x
        ldy argHi,x
; Print: the zero-ended text at A/Y (low, high), or the text of that
; number (TX_BASE + T_...). Destroys A, X, Y, r0.
Print:  jsr TextAt              ; (a text's number too: text.s)
        jmp ConPuts

; Say: Print and a new line.
Say:    jsr Print
        jmp ConNewLine

; Assign: the leading words of the form NAME=value (NAME: letters,
; digits, "_", not a digit first) set those variables and are taken off
; the words.
Assign: lda #0
        sta done
@word:  ldx done
        cpx argc
        bcs @shift
        lda argLo,x
        sta r0L
        lda argHi,x
        sta r0H
        ldy #0
        lda (r0),y
        cmp #'0'                ; (no digit first)
        bcc :+
        cmp #'9' + 1
        bcc @shift
:       ldy #$FF
@name:  iny
        cpy #17
        bcs @shift
        lda (r0),y
        cmp #'='
        beq @eq
        jsr IsNameChar
        bcc @shift
        sta varName,y
        bcs @name
@eq:    cpy #0
        beq @shift
        lda #0
        sta varName,y
        iny                     ; the value: after the "="
        tya
        clc
        adc r0L
        sta r0L
        bcc :+
        inc r0H
:       jsr VarSet
        inc done
        bne @word
@shift: ldx done                ; the words left, to the front
        beq @end
        ldy #0
@move:  cpx argc
        bcs @count
        lda argLo,x
        sta argLo,y
        lda argHi,x
        sta argHi,y
        inx
        iny
        bne @move
@count: sty argc
@end:   rts

; Gush: "gush: " (an error or a question: its line on the screen even
; when the output goes to a file: sinkPause, redir.s).
Gush:   jsr FreshLine
        lda #1
        sta sinkPause
        lda #<GushColon
        ldy #>GushColon
        jmp Print

; FreshLine: the line on the screen ended, when something is on it (cp's
; count, files.s). X kept.
FreshLine:
        lda conCol
        beq @end
        sta sinkPause           ; (on the screen, not in a file)
        txa
        pha
        jsr ConNewLine
        pla
        tax
@end:   rts

; Fail: "gush: CMD: WORD: TEXT" for error X; Y = the word (its number,
; $FF: none) the error is about. FailPath: the same about the text at
; A/Y (a path gush made). Destroys A, X, Y.
Fail:   inc failed              ; ($?: the line failed)
        stx error
        sty errWord
        jsr Gush
        ldx #0                  ; the command
        jsr PutArg
        lda #<Colon
        ldy #>Colon
        jsr Print
        ldx errWord
        bmi ErrText
        jsr PutArg
        jmp ErrColon
FailPath:
        inc failed
        stx error
        sta errPath
        sty errPath+1
        jsr Gush
        ldx #0
        jsr PutArg
        lda #<Colon
        ldy #>Colon
        jsr Print
        lda errPath
        ldy errPath+1
        jsr Print
ErrColon:
        lda #<Colon
        ldy #>Colon
        jsr Print
; ErrText: error's text and a new line.
ErrText:
        ldx #0                  ; the error's text
@find:  lda ErrCodes,x
        beq @other
        cmp error
        beq @found
        inx
        bne @find
@found: txa                     ; its text: SH_E_*, in ErrCodes' order
        clc
        adc #<(TX_BASE + T_SH_E_SPACE)
        ldy #>(TX_BASE + T_SH_E_SPACE)
        jmp Say
@other: lda error
        ldy #0
        ldx #0
        jsr PhNum
        ldtext T_SH_ERROR
        jmp SayPhrase

ErrCodes:
        .byte 3, 5, 13, $26, $40, $41, $47, $49, $4A, $4B, $4E, $4F, $50, $54, $F3, $F4
        .byte $F5, $F6, $F7
        .byte $F8
        .byte $F9, $FA
        .byte $FB, $FC, $FD, $FE, $FF, ERR_MODULE, ERR_URL, ERR_HTTP
        .byte ERR_TIMEOUT, ERR_TRACKS, 0
ErrCodesEnd:
        .assert ErrCodesEnd - ErrCodes - 1 = T_SH_E_TRACKS - T_SH_E_SPACE + 1, error, "a text for each error code"
        .assert >(TX_BASE + T_SH_E_SPACE) = >(TX_BASE + T_SH_E_TRACKS), error, "the errors' texts in one page"

GushColon:      .byte "gush: ", 0
Colon:          .byte ": ", 0

        .segment "DATA"

home:           .byte "/a", 0
failed:         .byte 0         ; Run: the line failed
status:         .byte 0         ; $?: the last line's
done:           .byte 0         ; Assign: words taken
wordAt:         .byte 0
firstWord:      .byte 0
useNo:          .byte 0         ; help: the text's low byte
noNl:           .byte 0
cdBack:         .byte 0
width:          .byte 0
count:          .byte 0
error:          .byte 0
errWord:        .byte 0
errPath:        .word 0
num:            .res 4
digits:         .res 10

        .segment "HIGHBSS"

prevBuf:        .res 256        ; cd: the folder left, for OLDPWD
