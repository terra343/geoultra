; The start picture kept during the cold start: what the boot ROMs
; (src/boot/) tell ColdStart (init.s), and the steps StartSay writes in the
; picture's status line (src/kernal/startpic.s, module 119).
.ifndef STARTPIC_INC
STARTPIC_INC    = 1

START_MARK      = $5B           ; A at ColdStart: the picture is on the screen;
START_MARK2     = $C6           ; Y the second mark; X (C128): PIC_COLOUR, PIC_VDC

; StartState's bits
PIC_ON          = $80           ; the picture is on the screen
PIC_COLOUR      = $40           ; C128: a VDC with 64 KB, the picture its colours
PIC_VDC         = $20           ; C128: the picture is in the VDC's RAM too
PIC_KEEP        = $10           ; C128: not 80 columns, then the key's screen, but
PIC_KEEP80      = $08           ; this one (1: 80 columns), as before a restart
PIC_WISH        = $04           ; C128: SETTINGS.INI's [system] columns= read, and
PIC_WISH80      = $02           ; which (1: 80 columns): twoscreens.s StartMode (#167)
PIC_BOX         = $01           ; no picture; a box is on the empty screen

; The status line in the picture (the boot ROMs check it against
; tools/dev/splash's): x, its first row, the last one is the screen's
START_X         = 80
START_X80       = 128           ; (80 columns)
START_Y         = 188
START_BASE      = 196           ; the text's baseline

; C128: what FE_REBOOT (enginesys.s) leaves in the stack page for the loader
; (load128.s): two marks, then PIC_KEEP and PIC_KEEP80 for the screen in use. A
; restart stayed in 80 columns only with the 40/80 key down (Werner on
; forum64.de, 2026-12-27). A start from power-on or reset follows the key.
KEEP_MARK       = $0120         ; (above CartStart's stub, far below the stack)
KEEP_1          = $47
KEEP_2          = $B8

STEP_WAIT       = 0             ; StartSay's A: waiting for the drives,
STEP_MOUNT      = 1             ; mounting the disks,
STEP_SESSION    = 2             ; loading a hibernated session,
STEP_CLOCK      = 3             ; setting the clock

MOD_START       = 119           ; the module, its entries:
START_END       = 6             ; the screen empty again
START_SAY       = 9
START_CLEAR     = 12            ; the same, always
START_BEGIN     = 15            ; the screen empty when there is no picture
START_KEY       = 18            ; C128: a key of [system] (mount.s SysKeys)

MOD_START128    = 178           ; C128 (twoscreens.s):
START_MODE      = 6             ; graphMode for what comes after the start
START_NOTE      = 9             ; the line on the 40-column screen
.endif
