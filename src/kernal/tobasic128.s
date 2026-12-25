; ToBASIC on the C128: GEOS left for BASIC 7.0 (module 178, called by
; module 128, tobasic.s, once the drives are written back and the program,
; if any, is staged in the REU).
; The C128 is started as by a reset, with the KERNAL's own routines; the
; machine, the ROM's routines and its variables as described in "Mapping
; the Commodore 128" (Ottis R. Cowper; RESET, PHOENIX, KYNDX, IMAIN).
; Own code. Two places are hooked on the way:
; - IOPEN: PHOENIX's OPEN for the boot sector of the disk in drive 8 fails
;   at once (no boot, no waiting for a drive), and BASIC's vectors are set
;   by then: IMAIN's turn;
; - IMAIN, BASIC's main loop, the first time: the program from the REU into
;   place, its lines linked, and the command "typed": the KERNAL reads it
;   as the string of a function key.
; A reset starts GeoUltra again (its cartridge), as a RESTORE on the C64.

.if MACHINE = 128

        .include "geos.inc"
        .include "hw.inc"

        .import basicBuf

basicAddr       = basicBuf + 52 ; (tobasic.s: where, from, how many, the bank)

COMMON_LOW      = %00000111     ; mmuRam: $0000-$3FFF is block 0's
STAGE           = $0C00         ; the RS-232 buffers: 512 bytes in block 0
                                ; that nothing uses on the way
MMU_TABLE       = $E04B         ; KERNAL: the MMU's registers after a reset
RAM_CODE        = $E0CD         ; its routines in RAM, in both blocks
JSWAPPER        = $FF5F         ; the other screen
CINT            = $FF81
IOINIT          = $FF84
RAMTAS          = $FF87
RESTOR          = $FF8A
JLNKPRG         = $AF87         ; BASIC: the program's lines linked
mmuRegs         = $D500
RAM0            = %00111111     ; mmuConfig: block 0, no ROM, no I/O
KYNDX           = $D1           ; a function key's string: characters left,
KEYIDX          = $D2           ; the next one's place in PKYDEF
MODE            = $D7           ; bit 7: 80 columns
IMAIN           = $0302
IOPEN           = $031A
INIT_STATUS     = $0A04
ROM_IDS         = $0AC1         ; 4: function ROMs to start
SYSTEM_VECTOR   = $0A00
PKYDEF          = $100A         ; the function keys' strings, 246 bytes
KEY_AT          = 246 - 42      ; the last 42: free with BASIC's own keys
TEXT_TOP        = $1210         ; the program's end
BASIC_START     = $1C01
CMD_MAX         = 40

        .segment "OVL178"

; OvStart (entry 0): r0 = the command (0 at its end, at most 40
; characters), basicAddr.. = the staged program (length 0: none). Does not
; return.
OvStart:
        sei
        lda #RAM_IO
        sta CPU_PORT
        ldy #0                  ; the command to basicBuf (it may lie below
@take:  lda (r0),y              ; $4000, out of sight soon)
        sta basicBuf,y
        beq :+
        iny
        cpy #CMD_MAX
        bne @take
        lda #0
        sta basicBuf,y
:       ldx graphMode           ; (GEOS's zero page: gone soon)
        lda #COMMON_LOW
        sta mmuRam
        stx stageEnd + sWide
        ldy #0
@code:  lda StageCode,y
        sta STAGE,y
        iny
        cpy #<(stageEnd - STAGE)
        bne @code
        .assert stageEnd - STAGE < 256, error, "OvStart: one page"
        ldy #6
@prog:  lda basicAddr,y
        sta stageEnd + sAddr,y
        dey
        bpl @prog
        ldy #CMD_MAX
@cmd:   lda basicBuf,y
        sta stageEnd + sCmd,y
        dey
        bpl @cmd
        jmp STAGE

; The rest runs at STAGE, the variables behind it.
sWide           = 0
sOpen           = 1             ; IOPEN's and IMAIN's own values
sMain           = 3
sAddr           = 5             ; as basicAddr on (7 bytes)
sLen            = sAddr + 4
sBank           = sAddr + 6
sCmd            = 12            ; CMD_MAX + 1

StageCode:
        .org STAGE
        lda #0                  ; block 0, the ROMs and I/O; 1 MHz
        sta mmuConfig
        sta $D030
        ldx #$FF
        txs
        cld
        ldx #10                 ; as RESET
:       lda MMU_TABLE,x
        sta mmuRegs,x
        dex
        bpl :-
        lda #0
        sta INIT_STATUS
        jsr RAM_CODE
        lda #0
        ldx #3
:       sta ROM_IDS,x
        dex
        bpl :-
        jsr IOINIT
        jsr RAMTAS
        jsr RESTOR
        jsr CINT
        lda MODE                ; the screen GEOS was on, whatever the
        eor stageEnd + sWide    ; 40/80 key says
        bpl :+
        jsr JSWAPPER
:       ldx #1
@open:  lda IOPEN,x
        sta stageEnd + sOpen,x
        lda OpenHook,x
        sta IOPEN,x
        dex
        bpl @open
        cli
        jmp (SYSTEM_VECTOR)     ; BASIC's cold start

OpenHook:       .word Open
MainHook:       .word Main

; Open (IOPEN, once): "device not present"; IMAIN hooked.
Open:   ldx #1
:       lda stageEnd + sOpen,x
        sta IOPEN,x
        lda IMAIN,x
        sta stageEnd + sMain,x
        lda MainHook,x
        sta IMAIN,x
        dex
        bpl :-
        lda #5
        sec
        rts

; Main (IMAIN, once).
Main:   ldx #1
:       lda stageEnd + sMain,x
        sta IMAIN,x
        dex
        bpl :-
        lda stageEnd + sLen
        ora stageEnd + sLen + 1
        beq @type
        sei
        ldx #3                  ; the program: to block 0 (mmuRam bits 6-7)
:       lda stageEnd + sAddr,x  ; under the ROMs, so the DMA starts with
        sta reuC64,x            ; the write to mmuConfig
        dex
        bpl :-
        lda stageEnd + sBank
        sta reuAddr+2
        lda stageEnd + sLen
        sta reuLen
        lda stageEnd + sLen + 1
        sta reuLen+1
        lda #0
        sta reuCtrl
        lda #REU_FETCH_FF00
        sta reuCmd
        lda #RAM0
        sta mmuConfig
        lda #0
        sta mmuConfig
        cli
        ldx stageEnd + sAddr
        ldy stageEnd + sAddr + 1
        cpx #<BASIC_START
        bne @type
        cpy #>BASIC_START
        bne @type
        clc                     ; a BASIC program: its end, its lines
        txa
        adc stageEnd + sLen
        sta TEXT_TOP
        tya
        adc stageEnd + sLen + 1
        sta TEXT_TOP+1
        jsr JLNKPRG
@type:  ldx #0
:       lda stageEnd + sCmd,x
        beq @typed
        sta PKYDEF + KEY_AT,x
        inx
        bne :-
@typed: txa
        beq @none
        lda #CR
        sta PKYDEF + KEY_AT,x
        lda #KEY_AT
        sta KEYIDX
        inx
        stx KYNDX
@none:  jmp (IMAIN)
stageEnd:
        .reloc

.endif
