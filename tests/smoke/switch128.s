; switch128.s - does the memory map of GeoUltra128 work as decided
; (docs/design/C128.md, "The switch to block 0, tried")? A program of its
; own in a function ROM for x128 (tests/smoke/c128.py, make test-c128),
; started by the cartridge's start-up (src/boot/boot128.s) in place of the
; test screen.
;
; The set-up is the system's: the program in RAM block 1, zero page and
; stack in block 0, a "kernal" from $C000 in both blocks. Same address in
; both blocks (the same bytes): the stubs at STUBS and the interrupt entry
; at IRQ_ENTRY. At FAR a different routine in each block. 16 KB of common
; RAM at the top show block 0's $C000-$FFFF; below it all stays block 1.
;
; Results at RESULTS in RAM block 1:
;   +0  "SW128"
;   +5  tests done (TESTS_ALL at the end)
;   +6  FAR without the switch: the marker of the routine that ran
;   +7  FAR through the stub: its marker
;   +8  through the stub: bytes of the program's memory read wrong
;   +9  bytes that block 0 wrote and block 1 has (PAGES when right)
;   +10 the same bytes in RAM block 0: how many were changed (0)
;   +11 calls under interrupts that went wrong (0)
;   +12 interrupts that came while switched (word)
;   +14 interrupts that came while not switched (word)
;   +16 interrupts that did not see block 1 (0)
;   +17 ROM at $C000-$FFFF only: the marker of the ROM's routine
;   +18 ROM: bytes of the program's memory at $4000-$BFFF read wrong
;   +19 ROM: bytes the routine wrote that block 1 has (PAGES when right)
;   +20 ROM: bytes of the page at $E000 read wrong
;   +21 cycles of a call and return without the switch (jsr, rts)
;   +22 cycles of the same through the stub

        .include "hw.inc"

        .export Program

RESULTS         = $1C00
RES_DONE        = RESULTS + 5
RES_PLAIN       = RESULTS + 6
RES_SWITCHED    = RESULTS + 7
RES_READ        = RESULTS + 8
RES_WRITTEN     = RESULTS + 9
RES_BLOCK0      = RESULTS + 10
RES_IRQ_WRONG   = RESULTS + 11
RES_IRQ_FAR     = RESULTS + 12
RES_IRQ_NEAR    = RESULTS + 14
RES_IRQ_BLOCK   = RESULTS + 16
RES_ROM         = RESULTS + 17
RES_ROM_READ    = RESULTS + 18
RES_ROM_WRITTEN = RESULTS + 19
RES_ROM_HIGH    = RESULTS + 20
RES_CYC_PLAIN   = RESULTS + 21
RES_CYC_FAR     = RESULTS + 22
TESTS_ALL       = 5

; The MMU's values (mmuRam: the VIC-II stays in block 1, bit 6)
RAM_BLOCK0      = %00111110     ; mmuConfig: block 0 and I/O
RAM_BLOCK1      = RAM_IO        ; block 1 and I/O ($7E)
ROM_HIGH        = %01101110     ; block 1 to $BFFF, external function ROM
                                ; from $C000, I/O
COMMON_OFF      = %01000000
COMMON_TOP_16K  = %01001011

STUBS           = $C100         ; same bytes in both blocks
FAR             = $C200         ; a routine of its own in each block
FAR_RTS         = $C2F0         ; only an rts in each
IRQ_ENTRY       = $FF05         ; same bytes in both blocks
CPU_VECTORS     = $FFFA
ROM_ROUTINE     = $C000
ROM_PAGE        = $E000
SLOT            = $9D80         ; the caller of the ROM: below $C000

MARK_BLOCK0     = $B0
MARK_BLOCK1     = $B1
MARK_ROM        = $C5

; Pages of the program's memory: the pattern lo ^ hi ^ key
KEY_BLOCK0      = $C3
KEY_BLOCK1      = $5A
KEY_WRITTEN     = $99
WRITE_AT        = $80           ; the byte in each page that is written

IRQ_CYCLES      = 397           ; between two interrupts
ROUNDS          = 8             ; of all pages, with interrupts
CIA_IRQ_TIMER   = $81
CIA_IRQS_OFF    = $7F
CIA_TIMER_RUN   = $11           ; load, start, continuous
CIA_TIMER_ONCE  = $19           ; load, start, one-shot
CIA_TIMER_STOP  = $08
cia1TimerA      = $DC04
cia2TimerA      = $DD04

; Zero page (block 0's in every configuration)
ptr             = $02
key             = $04
wrong           = $05
index           = $06
round           = $07
src             = $08
dst             = $0A
FarPut          = $80           ; code, below

; Test a page: input A = page; its bytes against the pattern of block 1,
; then the byte at WRITE_AT written. Output: A = mark, X = wrong bytes.
.macro  TestPage mark
        .local @byte, @right
        sta ptr+1
        ldy #0
        sty ptr
        ldx #0
@byte:  tya
        eor ptr+1
        eor #KEY_BLOCK1
        cmp (ptr),y
        beq @right
        inx
@right: iny
        bne @byte
        ldy #WRITE_AT
        lda ptr+1
        eor #KEY_WRITTEN
        sta (ptr),y
        lda #mark
        rts
.endmacro

        .segment "PROGRAM"

; Program: started in block 0; puts everything in place, goes on in block
; 1. Does not return.
Program:
        sei
        lda #RAM_BLOCK0
        sta mmuConfig
        lda #COMMON_OFF
        sta mmuRam
        lda #0                  ; no picture: no cycles taken from the CPU
        sta vicCtrl1

        ldx #farPutEnd - farPutCode - 1
@zp:    lda farPutCode,x
        sta FarPut,x
        dex
        bpl @zp

        ldx #0                  ; the parts of the "kernal"
@part:  lda parts,x             ; block, from, to: 5 bytes
        bmi @parts
        sta key
        lda parts+1,x
        sta src
        lda parts+2,x
        sta src+1
        lda parts+3,x
        sta dst
        lda parts+4,x
        sta dst+1
        txa
        pha
        ldy parts+5,x
@copy:  dey
        lda (src),y
        ldx key
        jsr FarPut
        cpy #0
        bne @copy
        pla
        clc
        adc #6
        tax
        bne @part
@parts:
        lda #>Program           ; the program itself to block 1
        sta src+1
        sta dst+1
        ldy #0
        sty src
        sty dst
@page:  lda (src),y
        ldx #RAM_BLOCK1
        jsr FarPut
        iny
        bne @page
        inc src+1
        inc dst+1
        lda dst+1
        cmp #>(ProgramEnd + $FF)
        bne @page

        lda #RAM_BLOCK0
        ldy #KEY_BLOCK0
        jsr FillPages
        lda #RAM_BLOCK1
        ldy #KEY_BLOCK1
        jsr FillPages

        lda #RAM_BLOCK1         ; from here in block 1 (the same bytes)
        sta mmuConfig
        lda #0
        ldx #31
@clear: sta RESULTS,x
        dex
        bpl @clear
        ldx #4
@magic: lda magic,x
        sta RESULTS,x
        dex
        bpl @magic

; 1: the switch, and what the routine in block 0 reads and writes
        lda pages
        jsr FAR
        sta RES_PLAIN
        jsr FillBlock1
        ldx #0
@far:   stx index
        lda pages,x
        jsr CallFar
        sta RES_SWITCHED
        txa
        clc
        adc RES_READ
        sta RES_READ
        ldx index
        inx
        cpx #PAGES
        bne @far
        jsr CountWritten
        sta RES_WRITTEN
        lda #RAM_BLOCK0
        sta mmuConfig
        jsr CountWritten
        ldx #RAM_BLOCK1
        stx mmuConfig
        sta RES_BLOCK0
        inc RES_DONE

; 2: under interrupts, switched and plain calls in turn
        lda #<IRQ_CYCLES
        sta cia1TimerA
        lda #>IRQ_CYCLES
        sta cia1TimerA+1
        lda #CIA_IRQ_TIMER
        sta cia1Icr
        lda #CIA_TIMER_RUN
        sta cia1CtrlA
        lda #ROUNDS
        sta round
        cli
@round: jsr FillBlock1
        ldx #0
@call:  stx index
        lda pages,x
        jsr CallFar
        cmp #MARK_BLOCK0
        beq @mark
        inc RES_IRQ_WRONG
@mark:  txa
        beq @near
        inc RES_IRQ_WRONG
@near:  ldx index
        lda pages,x
        jsr FAR
        cmp #MARK_BLOCK1
        beq @next
        inc RES_IRQ_WRONG
@next:  ldx index
        inx
        cpx #PAGES
        bne @call
        dec round
        bne @round
        sei
        lda #CIA_IRQS_OFF
        sta cia1Icr
        lda #CIA_TIMER_STOP
        sta cia1CtrlA
        lda cia1Icr
        inc RES_DONE

; 3: the function ROM from $C000 on, block 1 below it (interrupts off: the
; vectors are the ROM's meanwhile)
        jsr FillBlock1
        ldx #0
@rom:   stx index
        lda pages,x
        jsr SLOT
        sta RES_ROM
        txa
        clc
        adc RES_ROM_READ
        sta RES_ROM_READ
        tya
        sta RES_ROM_HIGH
        ldx index
        inx
        cpx #PAGES
        bne @rom
        jsr CountWritten
        sta RES_ROM_WRITTEN
        inc RES_DONE

; 4, 5: cycles
        jsr StartTimer
        jsr StopTimer           ; what the measuring itself takes
        sta index
        jsr StartTimer
        jsr FAR_RTS
        jsr StopTimer
        sec
        sbc index
        sta RES_CYC_PLAIN
        inc RES_DONE
        jsr StartTimer
        jsr CallFarRts
        jsr StopTimer
        sec
        sbc index
        sta RES_CYC_FAR
        inc RES_DONE
@stop:  jmp @stop

; FillPages: the pattern into all pages of a block. Input: A = mmuConfig
; for the block, Y = the pattern's key. Destroys A, X, Y.
FillPages:
        sta round
        sty key
        ldx #0
        stx dst
@page:  stx index
        lda pages,x
        sta dst+1
        ldy #0
@byte:  tya
        eor dst+1
        eor key
        ldx round
        jsr FarPut
        iny
        bne @byte
        ldx index
        inx
        cpx #PAGES
        bne @page
        rts

; FillBlock1: the byte the tests write, back to the pattern. In block 1.
FillBlock1:
        ldx #PAGES - 1
        ldy #WRITE_AT
        lda #0
        sta ptr
@page:  lda pages,x
        sta ptr+1
        eor #KEY_BLOCK1 ^ WRITE_AT
        sta (ptr),y
        dex
        bpl @page
        rts

; CountWritten: in how many pages is the byte that TestPage writes (in the
; block that is visible)? Output: A. Destroys X, Y.
CountWritten:
        lda #0
        sta wrong
        sta ptr
        ldx #PAGES - 1
        ldy #WRITE_AT
@page:  lda pages,x
        sta ptr+1
        eor #KEY_WRITTEN
        cmp (ptr),y
        bne @next
        inc wrong
@next:  dex
        bpl @page
        lda wrong
        rts

StartTimer:
        lda #$FF
        sta cia2TimerA
        sta cia2TimerA+1
        lda #CIA_TIMER_ONCE
        sta cia2CtrlA
        rts

; StopTimer: the cycles since StartTimer. Output: A.
StopTimer:
        lda #CIA_TIMER_STOP
        sta cia2CtrlA
        lda #$FF
        sec
        sbc cia2TimerA
        rts

; IrqHandler: the "kernal's" interrupt routine, in block 1. The entry has
; pushed mmuRam last. Destroys A, X.
IrqHandler:
        lda cia1Icr
        tsx
        lda $0103,x             ; (above the return address)
        cmp #COMMON_TOP_16K
        bne @near
        inc RES_IRQ_FAR
        bne @block
        inc RES_IRQ_FAR+1
        bne @block
@near:  inc RES_IRQ_NEAR
        bne @block
        inc RES_IRQ_NEAR+1
@block: lda FAR + farMark1 - far1Code + 1       ; whose $C2xx do we see?
        cmp #MARK_BLOCK1
        beq @end
        inc RES_IRQ_BLOCK
@end:   rts

magic:  .byte "SW128"

pages:  .byte $03, $40, $7F, $80, $9F, $BF
PAGES   = * - pages

; FarPut (in the zero page, which every configuration shows): A to (dst),y
; in the block of mmuConfig value X; then block 0 again.
farPutCode:
        stx mmuConfig
        sta (dst),y
        ldx #RAM_BLOCK0
        stx mmuConfig
        rts
farPutEnd:

.define PART(block, from, to, size) .byte block, <from, >from, <to, >to, size
parts:
        PART RAM_BLOCK0, stubCode, STUBS, stubEnd - stubCode
        PART RAM_BLOCK1, stubCode, STUBS, stubEnd - stubCode
        PART RAM_BLOCK0, irqCode, IRQ_ENTRY, irqEnd - irqCode
        PART RAM_BLOCK1, irqCode, IRQ_ENTRY, irqEnd - irqCode
        PART RAM_BLOCK0, vectors, CPU_VECTORS, 6
        PART RAM_BLOCK1, vectors, CPU_VECTORS, 6
        PART RAM_BLOCK0, far0Code, FAR, far0End - far0Code
        PART RAM_BLOCK1, far1Code, FAR, far1End - far1Code
        PART RAM_BLOCK0, rtsCode, FAR_RTS, 1
        PART RAM_BLOCK1, rtsCode, FAR_RTS, 1
        PART RAM_BLOCK1, slotCode, SLOT, slotEnd - slotCode
        .byte $FF

; Everything below runs elsewhere; it holds no address of its own place.

; The stubs, the same in both blocks: from block 1 a routine in block 0,
; with 16 KB of common RAM at the top meanwhile. All registers go in and
; come out; C too, Z and N are those of A. I/O must be visible.
.macro  FarStub routine
        pha
        lda #COMMON_TOP_16K
        sta mmuRam              ; the next byte comes from block 0
        pla
        jsr routine
        pha
        lda #COMMON_OFF
        sta mmuRam              ; and from here from block 1
        pla
        rts
.endmacro
CallFar         = STUBS
CallFarRts      = STUBS + farRts - stubCode
stubCode:
        FarStub FAR
farRts: FarStub FAR_RTS
stubEnd:

; The interrupt entry, the same in both blocks: into block 1, back to
; whatever was visible.
irqCode:
        pha
        txa
        pha
        tya
        pha
        lda mmuConfig
        pha
        lda #RAM_BLOCK1
        sta mmuConfig
        lda mmuRam
        pha
        lda #COMMON_OFF
        sta mmuRam
        jsr IrqHandler
        pla
        sta mmuRam
        pla
        sta mmuConfig
        pla
        tay
        pla
        tax
        pla
irqRti: rti
irqEnd:
vectors:
        .word IRQ_ENTRY + irqRti - irqCode, IRQ_ENTRY, IRQ_ENTRY

far0Code:
        TestPage MARK_BLOCK0
far0End:

far1Code:
farMark1:
        lda #MARK_BLOCK1
rtsCode:
        rts
far1End:

; In the overlay slot, block 1: page A tested by the ROM's routine, with
; the ROM at $C000-$FFFF only. Output: as ROM_ROUTINE.
slotCode:
        ldx #ROM_HIGH
        stx mmuConfig
        jsr ROM_ROUTINE
        ldx #RAM_BLOCK1
        stx mmuConfig
        ldx wrong
        rts
slotEnd:
ProgramEnd:

; --- In the ROM -------------------------------------------------------

; Page A tested as FAR does. Output: A = mark, wrong = its wrong bytes,
; Y = wrong bytes of the ROM's page at ROM_PAGE.
        .segment "ROMC000"
        .assert * = ROM_ROUTINE, lderror, "switch128.s: ROMC000"
        jsr TestFromRom
        stx wrong
        ldx #0
        ldy #0
@byte:  txa
        eor #KEY_WRITTEN
        cmp ROM_PAGE,x
        beq @right
        iny
@right: inx
        bne @byte
        lda #MARK_ROM
        rts
TestFromRom:
        TestPage MARK_ROM

        .segment "HIGHPAGE"
        .repeat 256, i
        .byte i ^ KEY_WRITTEN
        .endrepeat

        .segment "STRINGS"      ; (boot128.s copies up to its end)
        .byte 0
