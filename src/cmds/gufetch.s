; gufetch: the system at a glance, an external gush command in /e/bin
; (docs/design/PHASES.md: the user's decisions of 2026-11-26; issue-free
; roadmap item). A small logo of gush's own characters beside the lines
; (text, so `gufetch > file` works); `gufetch -s` the lines alone, for
; scripts. The lines: GeoUltra's version and build, the machine (the
; Ultimate's product name: hardware information, control target $28),
; the speed (FE_TURBO), the REU, drives a-e (FE_MOUNTINFO, FE_DF), the
; tasks (FE_TASK), the print queue (FE_SPOOL), the desktop's theme and
; the NTP server (SETTINGS.INI), net0's address and the date and time.
; Not shown: the Ultimate's firmware version (the Command Interface has
; no command for it) and the time since the cold start (no room left in
; the kernal's resident part for a counter). Own code, GeoUltra.

; Also the lines of the desktop's "system" screen: src/tools/gusystem.s includes
; this file with GU_SYSTEM defined and has gush's calls of its own.

.ifndef GU_SYSTEM
        .include "geos.inc"
        .include "gushapi.inc"
.else
FE_OPEN         = 13            ; (gushapi.inc's)
FE_READ         = 14
FE_CLOSE        = 4
FO_READ         = 0
.endif

FE_DF           = 16
FE_MOUNTINFO    = 23
FE_TURBO        = 25
FE_HOME         = 26
FE_UCI          = 30
FE_TASK         = 32
FE_SPOOL        = 33
ERR_WORDS       = $F9           ; (gush.inc: the wrong words for the command)
U_CONTROL       = 4             ; the Ultimate's targets and commands
C_HWINFO        = $28
U_NET           = 3
N_IPADDR        = $05
.ifndef GU_SYSTEM
c128Flag        = $C013         ; bit 7, a C128
graphMode       = $3F           ; GEOS 128: bit 7, 80 columns
.endif
GU_VERSION      = $C0E2         ; (kernal info.s: major, minor)
GU_BUILD        = $C0F5         ; (patch; year from 2000, month, day, hour,
                                ; minute)
LOGO_W          = 14            ; the logo's columns (with its gap)
LINE_MAX        = 64            ; a SETTINGS.INI line kept
.ifdef GU_SYSTEM
NAME_W          = 24
.else
NAME_W          = 10            ; an image's name shown, at most (a
                                ; drive's line: "drive c  " 9, "native " 7,
                                ; the name and "~" 11, " " 1, 5 digits,
                                ; " free" 5: 38; 11 wrapped on the U64,
                                ; the user's screenshot 2026-12-10)
.endif
CHUNK           = 256

        .segment "ZEROPAGE"

tp:             .res 2          ; a text being printed or compared

        .segment "CODE"

.ifndef GU_SYSTEM
        .byte "GCMD", GU_API_VERSION
        jmp Main

; Main: the lines, with the logo or (-s) without.
Main:   lda #0
        sta short
        sta row
        sta elite
        jsr GU_ARGC
        cmp #1
        beq @go
        cmp #2
        bne @words
        ldx #1
        jsr GU_ARG
        ldy #0
        lda (r0),y
        cmp #'-'
        bne @words
        iny
        lda (r0),y
        cmp #'s'
        bne @words
        iny
        lda (r0),y
        bne @words
        inc short
@go:    jsr Settings
        jsr Title
        jsr Build
        jsr Machine
        jsr Speed
        jsr Memory
        jsr Drives
        jsr Tasks
        jsr Queue
        jsr Theme
        jsr Address
        jsr When
        jsr Ntp
        clc
        rts
@words: ldx #ERR_WORDS
        ldy #$FF
        jsr GU_FAIL
        sec
        rts
.endif

; --- the lines ---------------------------------------------------------

; Title: "GeoUltra 0.9.2".
Title:  lda #<TitleT
        ldy #>TitleT
        jsr Label
        lda GU_VERSION
        jsr Num
        jsr Dot
        lda GU_VERSION+1
        jsr Num
        jsr Dot
        lda GU_BUILD
        jsr Num
        jmp GU_NEWLINE

; Build: "build    2026-12-10 14:02".
Build:  lda #<(TX_BASE + T_SH_F_BUILD)
        ldy #>(TX_BASE + T_SH_F_BUILD)
        jsr Start
        ldx #1
        jsr Stamp
        jmp GU_NEWLINE

; Machine: the Ultimate's product name, or none.
Machine:
        lda #<(TX_BASE + T_SH_F_MACHINE)
        ldy #>(TX_BASE + T_SH_F_MACHINE)
        jsr Start
        lda #U_CONTROL
        sta cmd
        lda #C_HWINFO
        sta cmd+1
        lda #0
        sta cmd+2
        lda #3
        jsr Uci
        bcc :+
        lda #<(TX_BASE + T_SH_F_NOULT)
        ldy #>(TX_BASE + T_SH_F_NOULT)
        jmp Say
:       lda #<reply
        ldy #>reply
        jmp Say

; Speed: "N MHz" (the U64's step; the Elite II's table when the product
; name has "-II"); 1 or, in 80 columns, 2 MHz without turbo registers.
Speed:  lda #<(TX_BASE + T_SH_F_SPEED)
        ldy #>(TX_BASE + T_SH_F_SPEED)
        jsr Start
        lda #$FF
        sta r2L
        lda #FE_TURBO
        jsr GU_FILEENGINE
        cpx #0
        beq @turbo
        lda #1                  ; (a C128: 2 MHz with the 80-column screen)
        bit c128Flag
        bpl @mhz
        bit graphMode
        bpl @mhz
        lda #2
        bne @mhz                ; (always)
@turbo: ldx r1L
        lda MhzU64,x
        bit elite
        bpl @mhz
        lda MhzE2,x
@mhz:   jsr Num
        lda #<MhzT
        ldy #>MhzT
        jmp Say

; Memory: "REU 16 MB; programs N KB" (the REU GeoUltra requires; the
; size programs see, ramExpSize banks of 64 KB).
Memory: lda #<(TX_BASE + T_SH_F_MEMORY)
        ldy #>(TX_BASE + T_SH_F_MEMORY)
        jsr Start
        lda #<(TX_BASE + T_SH_F_REU)
        ldy #>(TX_BASE + T_SH_F_REU)
        jsr Out                 ; (up to its %1)
        lda ramExpSize          ; * 64
        sta r0L
        lda #0
        ldx #6
@x64:   asl r0L
        rol a
        dex
        bne @x64
        sta r0H
        lda #0
        sta r1L
        sta r1H
        lda #0
        jsr GU_DECIMAL
        jsr Tail
        jmp GU_NEWLINE

; Drives: a line for each of a-d ("drive a  1581 name.d81 N free", or
; empty) and e (the system disk). Each line fits beside the logo (38
; columns: LINE_W).
Drives: lda #'a'
        sta drive
@d:     jsr OneDrive
        inc drive
        lda drive
        cmp #'e'
        bcc @d
        jsr DriveLabel
        lda #<(TX_BASE + T_SH_F_SYSTEM)
        ldy #>(TX_BASE + T_SH_F_SYSTEM)
        jsr Out
        jmp Free

; DriveLabel: the line begun with "drive x  ".
DriveLabel:
        lda #<(TX_BASE + T_SH_F_DRIVE)
        ldy #>(TX_BASE + T_SH_F_DRIVE)
        jsr Label               ; "drive %1  "
        lda drive
        jsr GU_PUTC
.ifdef GU_SYSTEM
        jsr Tail
        jmp Column
.else
        jmp Tail
.endif

OneDrive:
        jsr DriveLabel
        jsr Path
        lda #<reply
        sta r1L
        lda #>reply
        sta r1H
        lda #FE_MOUNTINFO
        jsr GU_FILEENGINE
        txa
        beq :+
        lda #<(TX_BASE + T_SH_F_EMPTY)
        ldy #>(TX_BASE + T_SH_F_EMPTY)
        jmp Say
:       lda r2L                 ; its type
        and #$0F
        cmp #DRV_NATIVE + 1
        bcc :+
        lda #0
:       tax
        lda TypeLo,x
        ldy TypeHi,x
        jsr Out
        lda #' '
        jsr GU_PUTC
        jsr ImageName           ; (none: VICE's own drives)
        ; (falls into Free)

; Free: "N free" (blocks) of drive `drive` (FE_DF), and the line's end.
Free:   jsr Path
        lda #FE_DF
        jsr GU_FILEENGINE
        txa
        bne @nl
        lda #<(TX_BASE + T_SH_F_FREE)
        ldy #>(TX_BASE + T_SH_F_FREE)
        jsr Out                 ; ("%1 free"; keeps r1)
        lda r1L
        sta r0L
        lda r1H
        sta r0H
        lda #0
        sta r1L
        sta r1H
        jsr GU_DECIMAL
        jsr Tail
@nl:    jmp GU_NEWLINE

; ImageName: the mounted image's last path part (in reply), NAME_W
; characters at most ("~" for the rest), and a space; nothing without
; one.
ImageName:
        ldx #0
        ldy #0
@end:   lda reply,x             ; Y = after the last "/"
        beq @got
        inx
        cmp #'/'
        bne @end
        txa
        tay
        jmp @end
@got:   lda reply,y
        beq @none
        ldx #0
@c:     lda reply,y
        beq @r
        cpx #NAME_W
        bcc :+
        lda #'~'
        jsr GU_PUTC
        jmp @r
:       stx tmp
        sty tmp2
        jsr GU_PUTC
        ldx tmp
        ldy tmp2
        inx
        iny
        bne @c
@r:     lda #' '
        jmp GU_PUTC
@none:  rts

; Path: r0 = "/" and the drive letter.
Path:   lda drive
        sta pathBuf+1
        lda #<pathBuf
        sta r0L
        lda #>pathBuf
        sta r0H
        rts

; Tasks: the tasks running.
Tasks:  lda #<(TX_BASE + T_SH_F_TASKS)
        ldy #>(TX_BASE + T_SH_F_TASKS)
        jsr Start
        ldy #0
        lda #FE_TASK
        jsr GU_FILEENGINE
        jsr Num
        jmp GU_NEWLINE

; Queue: "nothing" or "N jobs waiting".
Queue:  lda #<(TX_BASE + T_SH_F_PRINTING)
        ldy #>(TX_BASE + T_SH_F_PRINTING)
        jsr Start
        lda #<reply
        sta r0L
        lda #>reply
        sta r0H
        ldy #4
        lda #FE_SPOOL
        jsr GU_FILEENGINE
        cpx #0
        bne @none
        tax
        beq @none
        pha                     ; "%1 job waiting", "%1 jobs waiting"
        cmp #1
        bne :+
        lda #<(TX_BASE + T_SH_F_JOB)
        ldy #>(TX_BASE + T_SH_F_JOB)
        bne @say                ; (always)
:       lda #<(TX_BASE + T_SH_F_JOBS)
        ldy #>(TX_BASE + T_SH_F_JOBS)
@say:   jsr Out
        pla
        jsr Num
        jsr Tail
        jmp GU_NEWLINE
@none:  lda #<(TX_BASE + T_SH_F_NOTHING)
        ldy #>(TX_BASE + T_SH_F_NOTHING)
        jmp Say

; Theme: SETTINGS.INI's [desktop] theme= (the default: GeoUltra).
Theme:  lda #<(TX_BASE + T_SH_F_THEME)
        ldy #>(TX_BASE + T_SH_F_THEME)
        jsr Start
        lda theme
        bne :+
        lda #<DefThemeT
        ldy #>DefThemeT
        jmp Say
:       lda #<theme
        ldy #>theme
        jmp Say

; Ntp: SETTINGS.INI's [time] ntp=, when there is one.
Ntp:    lda ntp
        bne :+
        rts
:       lda #<(TX_BASE + T_SH_F_NTP)
        ldy #>(TX_BASE + T_SH_F_NTP)
        jsr Start
        lda #<ntp
        ldy #>ntp
        jmp Say

.ifndef GU_SYSTEM              ; (there: every interface, all of it)
; Address: net0's address (the network target), or none.
Address:
        lda #<(TX_BASE + T_SH_F_ADDRESS)
        ldy #>(TX_BASE + T_SH_F_ADDRESS)
        jsr Start
        lda #U_NET
        sta cmd
        lda #N_IPADDR
        sta cmd+1
        lda #0
        sta cmd+2
        lda #3
        jsr Uci
        bcs @none
        lda reply
        ora reply+1
        ora reply+2
        ora reply+3
        beq @down
        ldx #0
@b:     stx tmp
        lda reply,x
        jsr Num
        ldx tmp
        inx
        cpx #4
        beq @nl
        stx tmp
        jsr Dot
        ldx tmp
        bne @b
@nl:    jmp GU_NEWLINE
@down:  lda #<(TX_BASE + T_SH_F_DOWN)
        ldy #>(TX_BASE + T_SH_F_DOWN)
        jmp Say
@none:  lda #<(TX_BASE + T_SH_F_NONET)
        ldy #>(TX_BASE + T_SH_F_NONET)
        jmp Say

.endif

; When: GEOS's date and time, "2026-12-10 16:40".
When:   lda #<(TX_BASE + T_SH_F_DATE)
        ldy #>(TX_BASE + T_SH_F_DATE)
        jsr Start
        ldx #0
        jsr Stamp
        jmp GU_NEWLINE

; --- SETTINGS.INI ------------------------------------------------------

; Settings: theme= of [desktop] and ntp= of [time] from SETTINGS.INI in
; the home folder (none: both empty).
Settings:
        lda #0
        sta theme
        sta ntp
        sta lineLen
        sta section
        lda #<reply
        sta r1L
        lda #>reply
        sta r1H
        lda #FE_HOME
        jsr GU_FILEENGINE
        txa
        bne @r
        ldx #0                  ; the home path and the file's name
@h:     lda reply,x
        beq @name
        inx
        bne @h
@name:  ldy #0
@n:     lda IniName,y
        sta reply,x
        beq @open
        inx
        iny
        bne @n
@open:  lda #<reply
        sta r0L
        lda #>reply
        sta r0H
        lda #FO_READ
        sta r2L
        lda #FE_OPEN
        jsr GU_FILEENGINE
        sta handle
        txa
        bne @r
@read:  lda #<buf
        sta r1L
        lda #>buf
        sta r1H
        lda #<CHUNK
        sta r2L
        lda #>CHUNK
        sta r2H
        ldy handle
        lda #FE_READ
        jsr GU_FILEENGINE
        txa
        bne @close
        lda r2L
        ora r2H
        beq @close
        ldy #0
@ch:    lda buf,y
        sty tmp2
        jsr IniChar
        ldy tmp2
        iny
        cpy r2L                 ; (256: r2L 0, Y comes round to it)
        bne @ch
        jmp @read
@close: jsr EndLine
        ldy handle
        lda #FE_CLOSE
        jsr GU_FILEENGINE
@r:     rts

; IniChar: A, the file's next character, into the line; a line's end
; looks at the line.
IniChar:
        cmp #CR
        beq EndLine
        cmp #10
        beq EndLine
        ldx lineLen
        cpx #LINE_MAX
        bcs @r
        sta line,x
        inc lineLen
@r:     rts

; EndLine: the line looked at (a section, or a key wanted in it), then
; emptied.
EndLine:
        ldx lineLen
        lda #0
        sta line,x
        sta lineLen
        lda line
        cmp #'['
        bne @key
        lda #0                  ; [desktop]: 1, [time]: 2, others: 0
        sta section
        lda #<DeskSec
        ldy #>DeskSec
        jsr Same
        bne :+
        lda #1
        sta section
:       lda #<TimeSec
        ldy #>TimeSec
        jsr Same
        bne @r
        lda #2
        sta section
@r:     rts
@key:   lda section
        cmp #1
        bne @time
        lda #<ThemeKey
        ldy #>ThemeKey
        jsr Starts
        bne @r
        sty keyLen
        ldx #<theme
        ldy #>theme
        jmp Value
@time:  cmp #2
        bne @r
        lda #<NtpKey
        ldy #>NtpKey
        jsr Starts
        bne @r
        sty keyLen
        ldx #<ntp
        ldy #>ntp
        jmp Value

; Same: Z set when the line is the text at A/Y (lower case compared as
; is). Starts: Z set when the line starts with it; Y = its length then.
Same:   jsr Starts
        bne @r
        lda line,y
@r:     rts
Starts: sta tp
        sty tp+1
        ldy #0
@c:     lda (tp),y
        beq @yes
        cmp line,y
        bne @r
        iny
        bne @c
@yes:   lda #0                  ; (Z set)
@r:     rts

; Value: the line from Y on (the value after "key=") to the buffer at
; X/Y (VALUE_MAX - 1 characters at most, zero-ended); keyLen = where
; the value starts.
VALUE_MAX       = 24
Value:  stx tp
        sty tp+1
        ldx keyLen              ; (the key's length, from Starts)
        ldy #0
@c:     lda line,x
        beq @end
        cpy #VALUE_MAX - 1
        bcs @end
        sta (tp),y
        inx
        iny
        bne @c
@end:   lda #0
        sta (tp),y
        rts

; --- helpers -----------------------------------------------------------

; Start: a line begun: the logo's row (or its width in spaces, past the
; logo; nothing with -s), then the label at A/Y (Out: a text's number
; too).
.ifdef GU_SYSTEM
Start:  jsr Label               ; (the values in a column)
        jmp Column
Label:  jmp Out
.else
Start:
Label:  pha
        tya
        pha
        lda short
        bne @label
        ldx row
        cpx #LOGO_ROWS
        bcc :+
        ldx #LOGO_ROWS          ; (the empty row)
:       lda LogoLo,x
        ldy LogoHi,x
        jsr GU_PRINT
        inc row
@label: pla
        tay
        pla
        jmp Out
.endif

        .include "gushtext.inc"

; Num: A in decimal.
Num:    sta r0L
        lda #0
        sta r0H
        sta r1L
        sta r1H
        jmp GU_DECIMAL

; Two: A (0-99) as two digits.
Two:    cmp #10
        bcs Num
        pha
        lda #'0'
        jsr GU_PUTC
        pla
        jmp Num

Dot:    lda #'.'
        jmp GU_PUTC

; Stamp: X = 1: the build's time stamp (GU_BUILD + 1), 0: GEOS's date and
; time (year, month, day, hour, minute at $8516): "20YY-MM-DD HH:MM".
Stamp:  lda #<year
        ldy #>year
        cpx #0
        beq :+
        lda #<(GU_BUILD + 1)
        ldy #>(GU_BUILD + 1)
:       sta tp
        sty tp+1
        lda #'2'
        jsr GU_PUTC
        lda #'0'
        jsr GU_PUTC
        ldy #0
@part:  sty tmp
        lda (tp),y
        jsr Two
        ldy tmp
        lda Seps,y
        beq @r
        jsr GU_PUTC
        ldy tmp
        iny
        bne @part
@r:     rts
Seps:   .byte "-- :", 0

; Uci: cmd (A bytes) to the Ultimate, the reply (zero-ended, 63
; characters at most) in reply. C set: no reply (no Command Interface,
; or the Ultimate said no). The product name sets elite when it has
; "-II" (Machine runs first).
Uci:    sta r1L
        lda #<cmd
        sta r0L
        lda #>cmd
        sta r0H
        lda #<reply
        sta r2L
        lda #>reply
        sta r2H
        lda #63
        sta r3L
        lda #0
        sta r3H
        lda #FE_UCI
        jsr GU_FILEENGINE
        txa
        beq :+
        sec
        rts
:       ldx r3L
        lda #0
        sta reply,x
        lda cmd+1
        cmp #C_HWINFO
        bne @ok
        ldx #0
@find:  lda reply,x
        beq @ok
        cmp #'-'
        bne @next
        lda reply+1,x
        cmp #'I'
        bne @next
        lda reply+2,x
        cmp #'I'
        bne @next
        lda #$80
        sta elite
@next:  inx
        bne @find
@ok:    clc
        rts

; --- texts -------------------------------------------------------------

.ifndef GU_SYSTEM
LOGO_ROWS       = 4
Logo0:  .byte "  ___ _   _   ", 0
Logo1:  .byte " / __| | | |  ", 0
Logo2:  .byte "| (_ | |_| |  ", 0
Logo3:  .byte " \___|\___/   ", 0
LogoE:  .byte "              ", 0
LogoLo: .byte <Logo0, <Logo1, <Logo2, <Logo3, <LogoE
LogoHi: .byte >Logo0, >Logo1, >Logo2, >Logo3, >LogoE
        .assert LogoE - Logo3 = LOGO_W + 1, error, "gufetch: the logo's rows differ in width"
.endif

TitleT:         .byte "GeoUltra ", 0
MhzT:           .byte " MHz", 0
DefThemeT:      .byte "GeoUltra", 0
IniName:        .byte "SETTINGS.INI", 0
DeskSec:        .byte "[desktop]", 0
TimeSec:        .byte "[time]", 0
ThemeKey:       .byte "theme=", 0
NtpKey:         .byte "ntp=", 0
T1541:          .byte "1541", 0
T1571:          .byte "1571", 0
T1581:          .byte "1581", 0
TNative:        .byte "native", 0
TypeLo: .byte <(TX_BASE + T_SH_F_OTHER), <T1541, <T1571, <T1581, <TNative
TypeHi: .byte >(TX_BASE + T_SH_F_OTHER), >T1541, >T1571, >T1581, >TNative
MhzU64: .byte 1, 2, 3, 4, 5, 6, 8, 10, 12, 14, 16, 20, 24, 32, 40, 48
MhzE2:  .byte 1, 2, 3, 4, 6, 8, 10, 12, 14, 16, 20, 24, 32, 40, 48, 64
                                ; (gush's turbo, sysset.s)
pathBuf:        .byte "/a", 0

        .segment "BSS"

short:          .res 1          ; nonzero: -s
row:            .res 1          ; the logo's next row
elite:          .res 1          ; $80: an Ultimate 64 Elite II's speeds
drive:          .res 1
handle:         .res 1
tmp:            .res 1
tmp2:           .res 1
section:        .res 1
lineLen:        .res 1
keyLen:         .res 1
cmd:            .res 3
reply:          .res 64
theme:          .res 24
ntp:            .res 24
line:           .res LINE_MAX + 1
buf:            .res CHUNK
