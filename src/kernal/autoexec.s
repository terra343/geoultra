; Auto-exec files at the cold start (the user's decisions of 2026-11-14;
; docs/design/DESIGN.md): SETTINGS.INI [system] autoexec=/a/CONFIGURE
; lines (a path with its drive and folder), run in that order at a fresh
; cold start only (not after a resumed session: HibResume does not
; return then), skipped while SHIFT is held (C= is the resume's own key:
; a fresh start with the auto-execs). As GEOS 2.0's boot (HG2G): each
; is started with GetFile (LdApplic) with firstBoot FALSE and ends with
; EnterDeskTop, which continues with the next one (module 0,
; OvEnterDeskTop, calls AutoNext first); after the last one firstBoot is
; TRUE and the desktop starts. The list is kept in REU bank 1 at
; AUTO_LIST (AUTO_MAX paths of AUTO_LEN bytes, an empty one after the
; last), autoIdx (resident, sysdrive.s) the next one ($FF: none
; running). Modules 92 and 93 (the file read). Own code.

        .include "geos.inc"
        .include "hw.inc"
        .include "kcalls.inc"
        .include "engine.inc"

.if MACHINE = 64
TASKS_MOST      = 8             ; (task.s TASKS_MAX)
.else
TASKS_MOST      = 4
.endif
        .import SysRAMOp, autoIdx, FileEngine, GetFile, OvlCall, taskSlots, SpoolInit, guSafe

firstBoot       = $88C5         ; GEOS: FALSE while the boot runs auto-execs
AUTO_LIST       = $1C00         ; REU bank 1: the list (free up to $1FFF)
AUTO_LEN        = 64            ; a path and its zero
AUTO_MAX        = 8
TEXT            = $4000         ; SETTINGS.INI's text at the cold start
TEXT_MAX        = $0C00         ; (free then: mount.s's buffers)
APP_RAM         = $0400         ; a path and a short name while one starts
SHORT           = APP_RAM + AUTO_LEN

        .segment "OVL92"
        .scope Mod92

        jmp AutoStart           ; entry 0 (the cold start, init.s)
        jmp AutoNext            ; entry 3 (module 0, OvEnterDeskTop)

ReadIni:
        jsr OvlCall             ; (module 93: SETTINGS.INI into TEXT)
        .byte 93, 0

; AutoStart (the cold start's end, a fresh start): firstBoot TRUE; unless
; SHIFT is held, SETTINGS.INI's autoexec= paths to the list (tasks= read
; always), and with
; one or more autoIdx 0 and firstBoot FALSE (EnterDeskTop starts them).
AutoStart:
        lda #$FF
        sta autoIdx
        sta firstBoot
        lda CPU_PORT            ; SHIFT held (either): none (C= is the
        pha                     ; resume's key; the user, 2026-11-14)
        lda #RAM_IO
        sta CPU_PORT
        ldx guSafe              ; (X: the SHIFT keys held; a safe start
                                ; counts as held: $80, safe.s)
        lda #$FD                ; left SHIFT: column 1, row bit 7
        sta $DC00
        lda $DC01
        bmi :+
        inx
:       lda #$BF                ; right SHIFT: column 6, row bit 4
        sta $DC00
        lda $DC01
        and #$10
        bne :+
        inx
:       lda #$FF
        sta $DC00
        pla
        sta CPU_PORT
        stx shift
        jsr ReadIni
        bcs @end
        jsr Parse               ; (tasks= too: read with SHIFT held)
        lda shift
        bne @end
        lda count
        beq @end
        cmp #AUTO_MAX           ; (an empty entry after the last one)
        bcs :+
        lda #0
        sta APP_RAM
        lda #REU_STASH
        jsr ListOp
:       lda #0
        sta autoIdx
        sta firstBoot
@end:   lda spoolD1             ; the spooler's banks (spool.s; at the
        ldx spoolD4             ; end: a nested module reloads this one's
        jmp SpoolInit           ; bytes, count among them)

; Parse: the [system] section's tasks= to taskSlots, its autoexec=
; lines (keys in any case) to the list in their order, count of them (AUTO_MAX at most; a path longer
; than AUTO_LEN - 1 left out).
Parse:  lda #0
        sta count
        sta inSys
        lda #<TEXT
        sta r0L
        lda #>TEXT
        sta r0H
@line:  ldy #0
        lda (r0),y
        bne :+
        rts
:       cmp #'['
        bne @key
        ldx #SysKey - Keys      ; "[system]"
        jsr Match
        lda #0
        bcs :+
        lda #1
:       sta inSys
        jmp @skip
@key:   lda inSys
        beq @skip
        ldx #AutoKey - Keys     ; "autoexec="
        jsr Match
        bcc @auto
        ldx #TasksKey - Keys    ; "tasks=": the task slots, 1-8 (reu.s
        jsr Match               ; taskSlots, task.s; Settings' REU page)
        bcs @spool
        lda (r0),y
        sec
        sbc #'1'
        cmp #TASKS_MOST
        bcs @skip
        adc #1
        sta taskSlots
        bne @skip               ; (always)
@spool: ldx #SpoolKey - Keys    ; "spool=" KB: 128, 256, 512 (3 digits),
        jsr Match               ; 1024, 2048 (4): the spooler's banks
        bcs @skip               ; (spool.s; Settings' REU page): its
        lda (r0),y              ; first and fourth characters (module
        sta spoolD1             ; 105 makes the size of them)
        iny
        iny
        iny
        lda (r0),y
        sta spoolD4
        jmp @skip
@auto:  jsr Take                ; (Y at the value)
@skip:  ldy #0                  ; the line's end, then past its LF: r0
@s:     lda (r0),y              ; itself moved on (a line of 256 bytes or
        beq @next               ; more wrapped Y and the start hung: the
        inc r0L                 ; robustness test s12u64.py, 2026-12-10)
        bne :+
        inc r0H
:       cmp #10
        bne @s
@next:  jmp @line

; Match: C clear when the line at r0 starts with Keys + X (any case); Y
; after it.
Match:  ldy #0
@c:     lda Keys,x
        beq @yes
        lda (r0),y
        cmp #'A'
        bcc :+
        cmp #'Z' + 1
        bcs :+
        ora #$20
:       cmp Keys,x
        bne @no
        inx
        iny
        bne @c
@yes:   clc
        rts
@no:    sec
        rts

; Take: the value at r0 + Y (to CR, LF or the end) as the list's next
; path (stashed at AUTO_LIST + count * AUTO_LEN).
Take:   lda count
        cmp #AUTO_MAX
        bcs @end
        ldx #0
@c:     lda (r0),y
        beq @put
        cmp #13
        beq @put
        cmp #10
        beq @put
        sta APP_RAM,x
        iny
        inx
        cpx #AUTO_LEN - 1
        bcc @c
        rts                     ; (too long: left out)
@put:   cpx #0
        beq @end
        lda #0
        sta APP_RAM,x
        lda r0L                 ; (Parse's place in the text: ListOp
        pha                     ; sets r0)
        lda r0H
        pha
        lda #REU_STASH
        jsr ListOp
        pla
        sta r0H
        pla
        sta r0L
        inc count
@end:   rts

; ListOp: A = REU command: APP_RAM <-> list entry count (AUTO_LEN bytes).
; Destroys A, X, Y, r0-r3L.
ListOp: tay
        lda count
        lsr a                   ; * 64: (count >> 2) high, (count << 6) low
        lsr a
        clc
        adc #>AUTO_LIST
        sta r1H
        lda count
        asl a
        asl a
        asl a
        asl a
        asl a
        asl a
        sta r1L
        lda #<APP_RAM
        sta r0L
        lda #>APP_RAM
        sta r0H
        lda #AUTO_LEN
        sta r2L
        lda #0
        sta r2H
        lda #1                  ; (REU bank 1)
        sta r3L
        jmp SysRAMOp
        .assert <AUTO_LIST = 0 && AUTO_LEN = 64, error, "ListOp: whole pages, 64 a path"

; AutoNext (OvEnterDeskTop, before the desktop): while the list runs
; (autoIdx not $FF), its next path's drive and folder made current
; (FE_SELECT) and the file started (GetFile: it does not return); a
; path not found or a start that fails: the next. After the last one:
; autoIdx $FF, firstBoot TRUE, back (the desktop starts).
AutoNext:
        lda autoIdx
        cmp #AUTO_MAX
        bcs @done
        sta count
        inc autoIdx
        lda #REU_FETCH          ; its path to APP_RAM
        jsr ListOp
        lda APP_RAM
        beq @done               ; (the list's end: an empty entry)
        lda #<APP_RAM
        sta r0L
        lda #>APP_RAM
        sta r0H
        lda #<SHORT
        sta r1L
        lda #>SHORT
        sta r1H
        lda #FE_SELECT
        jsr FileEngine
        txa
        bne AutoNext            ; (not there: the next)
        lda #<SHORT
        sta r6L
        lda #>SHORT
        sta r6H
        lda #0
        sta r0L
        jsr GetFile             ; (an auto-exec: no return)
        jmp AutoNext            ; (it could not start: the next)
@done:  lda #$FF
        sta autoIdx
        sta firstBoot
        rts

Keys:
SysKey:         .byte "[system]", 0
AutoKey:        .byte "autoexec=", 0
TasksKey:       .byte "tasks=", 0
SpoolKey:       .byte "spool=", 0
spoolD1:        .byte 0             ; spool='s first and fourth character
spoolD4:        .byte 0             ; (0: none, the default 128 KB)
shift:          .byte 0
count:          .byte 0
inSys:          .byte 0

        .endscope

        .segment "OVL93"
        .scope Mod93

; The cold start only: the application memory is free.
PTR_TEXT        = $0800         ; a pointer file: its text, then what
PTR_MAX         = 1024          ; FE_POINTER makes of it (1024 + 66 bytes)
name            = $0C80         ; the pointer's name (NAME_LEN)
NAME_LEN        = 16
; Kept across the file engine's calls, which fetch this module anew:
handle          = $0C90
error           = $0C91
inSect          = $0C92
        .assert name >= PTR_TEXT + PTR_MAX + 66, error, "autoexec.s: PTR_TEXT and name"

        jmp ReadIni             ; entry 0 (module 92)

; ReadIni: SETTINGS.INI (the home folder's) into TEXT, zero-ended, and its
; pointer= when that names a file. C set when it cannot be read.
ReadIni:
        lda #>TEXT
        jsr Home
        bcs @end
        ldx #IniName - Names
        jsr Add
        lda #>TEXT
        ldx #>TEXT_MAX
        jsr ReadFile
        bcs @end
        bit guSafe              ; (a safe start: the built-in pointer)
        bmi :+
        jsr OwnPointer
:       clc
@end:   rts

; OwnPointer: [system] pointer=NAME in TEXT (a name starts with a letter;
; a number is a built-in design, mount.s): POINTERS/NAME.ini in use. A
; file missing or damaged: the pointer stays the classic arrow.
OwnPointer:
        lda #0
        sta inSect
        lda #<TEXT
        sta r0L
        lda #>TEXT
        sta r0H
@line:  ldy #0
        lda (r0),y
        beq @end
        cmp #'['
        bne :+
        ldx #SysName - Names
        jsr Match
        ror inSect              ; (bit 7 clear: in [system])
        lda #$40                ; (bit 6: a section was seen)
        ora inSect
        sta inSect
        bne @skip
:       bit inSect
        bmi @skip
        bvc @skip
        ldx #PtrName - Names
        jsr Match
        bcc @found
@skip:  ldy #0
@s:     lda (r0),y
        beq @end
        inc r0L
        bne :+
        inc r0H
:       cmp #10
        bne @s
        beq @line
@end:   rts

@found: lda (r0),y
        cmp #'A'
        bcc @end
        ldx #0
@n:     lda (r0),y
        cmp #' '
        bcc @named
        sta name,x
        iny
        inx
        cpx #NAME_LEN
        bcc @n
        rts                     ; (too long: none)
@named: lda #0
        sta name,x
        lda #>PTR_TEXT
        jsr Home
        bcs @end
        ldx #Folder - Names
        jsr Add
        ldx #0
@c:     lda name,x
        beq @ext
        sta (r0),y
        iny
        inx
        bne @c
@ext:   ldx #Ext - Names
        jsr Add
        lda #>PTR_TEXT
        ldx #>PTR_MAX
        jsr ReadFile
        bcs @end
        lda #<PTR_TEXT
        sta r0L
        lda #>PTR_TEXT
        sta r0H
        lda #$FE                ; (a pointer file's text; the colour is
        sta r2L                 ; pointercolour='s)
        lda #$FF
        sta r2H
        lda #FE_POINTER
        jmp FileEngine

; Home: the home folder's path at page A; r0 = there, Y at its end. C set:
; none.
Home:   sta r1H
        pha
        ldy #0
        sty r1L
        tya
        sta (r1),y
        lda #FE_HOME
        jsr FileEngine
        pla
        sta r0H
        lda #0
        sta r0L
        cpx #1                  ; (C set: an error)
        bcs @end
        ldy #$FF
@e:     iny
        lda (r0),y
        bne @e
        clc
@end:   rts

; Add: Names + X and its zero to r0 + Y; Y at the zero.
Add:    lda Names,x
        sta (r0),y
        beq @end
        inx
        iny
        bne Add
@end:   rts

; Match: C clear when the line at r0 starts with Names + X (any case), Y
; after it.
Match:  ldy #0
@c:     lda Names,x
        beq @yes
        lda (r0),y
        cmp #'A'
        bcc :+
        cmp #'Z' + 1
        bcs :+
        ora #$20
:       cmp Names,x
        bne @no
        inx
        iny
        bne @c
@yes:   clc
        rts
@no:    sec
        rts

; ReadFile: the file named at page A read over its name, at most X pages
; less a byte, zero-ended. C set: not read.
ReadFile:
        sta r0H
        pha
        txa
        pha
        lda #0
        sta r0L
        lda #FO_READ
        sta r2L
        lda #FE_OPEN
        jsr FileEngine
        sta handle
        pla
        tay
        dey                     ; (r2 = X pages less a byte)
        sty r2H
        pla
        cpx #1
        bcs @end
        sta r1H
        pha
        lda #$FF
        sta r2L
        lda #0
        sta r1L
        ldy handle
        lda #FE_READ
        jsr FileEngine
        stx error
        pla                     ; the end: zero
        clc
        adc r2H
        sta r0H
        lda #0
        sta r0L
        ldy r2L
        sta (r0),y
        ldy handle
        lda #FE_CLOSE
        jsr FileEngine
        lda error
        cmp #1
@end:   rts

Names:
IniName:        .byte "SETTINGS.INI", 0
SysName:        .byte "[system]", 0
PtrName:        .byte "pointer=", 0
Folder:         .byte "POINTERS/", 0
Ext:            .byte ".ini", 0

        .endscope
