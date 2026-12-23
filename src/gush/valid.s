; gush: validate [drive] (#11; docs/reference/GUSH_COMMANDS.md): the
; disk checked through FE_VALIDATE and its report shown. All well: the
; files and blocks, and the BAM written anew (the blocks freed and taken).
; An error: the part and the file, what is wrong with which block, and
; the block before it, where the chain can be cut (Super Validate 64/128's
; reports, by Paul B. Murdaugh; behaviour only, with his permission); the
; disk is left as it was and the line fails. Own code.

        .include "geos.inc"
        .include "gush.inc"

        .import FileEngine, argc, ArgR0, Print, Say, Fail, failed
        .import SayPhrase, PhNum
        .export Ov_CmdValidate := CmdValidate

VR_WHAT         = 0             ; FE_VALIDATE's report (engine.inc)
VR_WHY          = 1
VR_T            = 2
VR_S            = 3
VR_PT           = 4
VR_PS           = 5
VR_REC          = 6
VR_PAGE         = 7
VR_NAME         = 8
VR_FILES        = 25
VR_BLOCKS       = 27
VR_FREED        = 29
VR_ALLOC        = 31
VR_LEN          = 33
VE_OPEN         = 1
VE_DIRPAGE      = 3
VE_HEADER       = 4
VE_RECORD       = 6

        .segment "OV3"                 ; (overlay 3, ovl.s)

; validate [path]: the drive of the path (else the current one).
CmdValidate:
        lda argc
        cmp #2
        bcs @path
        lda #<Dot
        sta r0L
        lda #>Dot
        sta r0H
        jmp @go
@path:  ldx #1
        jsr ArgR0
@go:    lda #<report
        sta r1L
        lda #>report
        sta r1H
        lda #FE_VALIDATE
        jsr FileEngine
        txa
        beq @show
        ldy #1
        lda argc
        cmp #2
        bcs :+
        ldy #$FF
:       jmp Fail
@show:  lda report+VR_WHAT
        bne Error
        lda report+VR_FILES     ; "12 files, 345 blocks in use": the text
        ldy report+VR_FILES+1   ; by which of the two is 1 (SH_V_1F1B,
        ldx #0                  ; NF1B, 1FNB, NFNB in a row)
        jsr PhNum
        lda report+VR_BLOCKS
        ldy report+VR_BLOCKS+1
        ldx #1
        jsr PhNum
        ldx #VR_FILES
        jsr Many                ; C: more than one file
        lda #0
        rol a
        sta which
        ldx #VR_BLOCKS
        jsr Many
        lda #0
        rol a
        asl a
        ora which
        clc
        adc #<(TX_BASE + T_SH_V_1F1B)
        ldy #>(TX_BASE + T_SH_V_1F1B)
        jsr SayPhrase
        lda report+VR_FREED     ; "the BAM written anew: 3 blocks freed, 0 taken"
        ldy report+VR_FREED+1
        ldx #0
        jsr PhNum
        lda report+VR_ALLOC
        ldy report+VR_ALLOC+1
        ldx #1
        jsr PhNum
        ldx #VR_FREED
        jsr Many
        lda #0
        rol a
        clc
        adc #<(TX_BASE + T_SH_V_BAM1)
        ldy #>(TX_BASE + T_SH_V_BAM1)
        jmp SayPhrase
        .assert >(TX_BASE + T_SH_V_1F1B) = >(TX_BASE + T_SH_V_NOBEFORE), error, "validate: its texts in one page"

; Many: C set unless the report's word at X is 1.
Many:   lda report+1,x
        bne @yes
        lda report,x
        cmp #1
        bne @yes
        clc
        rts
@yes:   sec
        rts

; Error: the report's three lines; the line fails.
Error:  inc failed
        cmp #VE_OPEN            ; (A: the part) a file's name first
        beq @part
        cmp #VE_HEADER
        bcc @part
        lda #<(report + VR_NAME)
        ldy #>(report + VR_NAME)
        jsr Print
        lda #<Colon
        ldy #>Colon
        jsr Print
@part:  lda report+VR_PAGE      ; %1: the directory page, the VLIR record
        ldx report+VR_WHAT
        cpx #VE_RECORD
        bne :+
        lda report+VR_REC
:       ldy #0
        ldx #0
        jsr PhNum
        lda report+VR_WHAT      ; SH_V_OPEN.., in VE_ order
        clc
        adc #<(TX_BASE + T_SH_V_OPEN - 1)
        ldy #>(TX_BASE + T_SH_V_OPEN)
        jsr SayPhrase
        lda report+VR_WHAT
        cmp #VE_OPEN
        bne :+
        rts
:       ldx #VR_T               ; what is wrong with which block
        jsr Block
        lda report+VR_WHY       ; SH_V_LINK.., in VR_WHY's order
        clc
        adc #<(TX_BASE + T_SH_V_LINK - 1)
        ldy #>(TX_BASE + T_SH_V_LINK)
        jsr SayPhrase
        lda report+VR_PT        ; where the chain can be cut
        bne :+
        ldtext T_SH_V_NOBEFORE
        jmp Say
:       ldx #VR_PT
        jsr Block
        ldtext T_SH_V_BEFORE
        jmp SayPhrase

; Block: track and sector from the report at X as %1 and %2.
Block:  lda report+1,x
        pha
        lda report,x
        ldy #0
        ldx #0
        jsr PhNum
        pla
        ldy #0
        ldx #1
        jmp PhNum

Colon:  .byte ": ", 0
Dot:    .byte ".", 0

        .segment "BSS"

report: .res VR_LEN
which:  .res 1          ; validate: more than one file (bit 0)
