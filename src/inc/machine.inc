; The machine a source is assembled for: MACHINE = 64 or 128 (ca65 -D
; MACHINE=128; 64 without it, so the programs that share these includes
; need nothing). docs/design/C128.md "The MACHINE switch".
;
; Two marks for what differs, both easy to grep:
;   .if MACHINE = 64 / .else / .endif   code or values of one machine
;                                       (::MACHINE inside a .scope)
;   PORT128 "what"                      a place that does not fit the
;                                       C128 yet: no bytes; with MACHINE =
;                                       128 a warning. `make port128` lists
;                                       them: the work list of the port.
.ifndef MACHINE_INC
MACHINE_INC     = 1
.ifndef MACHINE
MACHINE         = 64
.endif
        .assert MACHINE = 64 || MACHINE = 128, error, "MACHINE must be 64 or 128"

; The home folder on the Ultimate (docs/design/C128.md "Name and folders"):
; each version its own, so one stick serves both. The kernal's homeName
; (mount.s) and every text that names the folder take it from here; a
; buffer for FE_HOME's path has 32 bytes ("/USB0/GEOULTRA128/": 19).
.if MACHINE = 64
.define HOME_NAME       "GEOULTRA"
.else
.define HOME_NAME       "GEOULTRA128"
.endif

; Segments whose place differs (src/kernal/kernal64.cfg, kernal128.cfg):
; SEG_B0_IO, SEG_B0_HI: files' code that the C64 has under I/O or above
; $E000 and the C128 in RAM block 0; SEG_FE, SEG_FF: kernal code that fills
; the C128's room beside the MMU's registers.
.if MACHINE = 64
.define SEG_B0_IO       "IOCODE"
.define SEG_B0_HI       "CODE"
.define SEG_B0_POINTS   "KCODE"
.define SEG_FE          "CODE"
.define SEG_FF          "CODE"
.define SEG_INFO        "CODE"
.define SEG_SMALL       "IOCODE"
.define SEG_DLG         "IOCODE"
.define SEG_DA          "IOCODE"        ; (drvlist.s DaBack)
.define SEG_EXT         "KEXT"
.define SEG_BF          "BFCODE"
.define SEG_CLIP        "KCODE"
.define SEG_PATTERNS    "IODATA"        ; under I/O, as GEOS 2.0's (at $D010)
.else
.define SEG_B0_IO       "B0CODE"
.define SEG_B0_HI       "B0CODE"
.define SEG_B0_POINTS   "B0CODE"
.define SEG_FE          "CODEFE"
.define SEG_FF          "CODEFF"
.define SEG_INFO        "INFOCODE"      ; (the information page's free part)
.define SEG_SMALL       "KCODE"
.define SEG_DLG         "CODE"
.define SEG_DA          "BFCODE"
.define SEG_EXT         "CODE"
.define SEG_BF          "CODE"
.define SEG_CLIP        "CODE"
.define SEG_PATTERNS    "RODATA"        ; seen with I/O, as GEOS 128's
.endif

; SCR_RIGHT, SCR_RIGHT_HI: the screen's last pixel, for lda, cmp ...: the
; C128's kernal has it in scrRight (screen80.s), 319 or 639.
.if MACHINE = 64
.define SCR_RIGHT       #<319
.define SCR_RIGHT_HI    #>319
.else
.define SCR_RIGHT       scrRight
.define SCR_RIGHT_HI    scrRight+1
.endif

; CALLOUT vector: jmp (vector) to a routine of the program, or of the
; kernal; on the C128 with I/O visible for the program's (gate128.s).
.macro  CALLOUT vector
    .if ::MACHINE = 64
        jmp (vector)
    .else
        jsr CallOut
        .addr vector
    .endif
.endmacro

.macro  PORT128 what
    .if ::MACHINE = 128
        .warning .concat("port: ", what)
    .endif
.endmacro
; GATED: at the start of a kernal routine in a vector that programs may
; call themselves (gate128.s VecGate).
.macro  GATED
    .if ::MACHINE = 128
        .import VecGate
        jsr VecGate
    .endif
.endmacro
.endif
