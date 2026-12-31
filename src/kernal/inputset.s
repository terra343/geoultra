; SETTINGS.INI's [system] input= at the cold start (docs/design/DRIVERS.md;
; module 188, called by module 93 with the text in TEXT): "joystick" or
; "neos", or the name of a driver's file, GEOULTRA/drivers/NAME.gud. None,
; "1351", a file that is not there or is refused, a device that does not
; answer, a safe start: the 1351's driver. Own code.

        .include "geos.inc"
        .include "hw.inc"
        .include "kcalls.inc"
        .include "engine.inc"

        .import FileEngine, guSafe

        .segment "OVL188"
        .scope Mod188

TEXT            = $4000         ; (autoexec.s)
FILE            = $0800         ; the driver's file (autoexec.s's PTR_TEXT)
FILE_MAX        = 1024
handle          = $0C90         ; (as there)
error           = $0C91
name            = $0C80         ; the key's value
NAME_LEN        = 16

        jmp BootInput           ; entry 0

BootInput:
        bit guSafe
        bpl :+
@end:   rts
:       lda #0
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
        ldx #KeyName - Names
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

@found: ldx #0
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
        lda #<name
        sta r0L
        lda #>name
        sta r0H
        ldx #OwnJoy - Names     ; one of the kernal's
        lda #INPUT_JOYSTICK
        jsr Whole
        bcc @use
        ldx #OwnNeos - Names
        lda #INPUT_NEOS
        jsr Whole
        bcc @use
        ldx #Own1351 - Names
        jsr Whole
        bcc @rts
        lda #>FILE              ; a file's
        jsr Home
        bcs @rts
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
        lda #>FILE
        ldx #>FILE_MAX
        jsr ReadFile            ; (r2 = its length)
        bcs @rts
        lda #<FILE
        sta r0L
        lda #>FILE
        sta r0H
        lda r2L
        sta r1L
        lda r2H
        sta r1H
        lda #INPUT_FILE
@use:   sta r2L
        lda #FE_INPUT
        jmp FileEngine
@rts:   rts

; Whole: C clear when the name at r0 is Names + X. Keeps A.
Whole:  pha
        jsr Match
        bcs :+
        lda (r0),y
        cmp #1                  ; (C clear: 0, its end)
:       pla
        rts

        .include "homefile.inc"

inSect:         .byte 0         ; (only until the first call of the engine)
Names:
IniName:
SysName:        .byte "[system]", 0
KeyName:        .byte "input=", 0
OwnJoy:         .byte "joystick", 0
OwnNeos:        .byte "neos", 0
Own1351:        .byte "1351", 0
Folder:         .byte "drivers/", 0
Ext:            .byte ".gud", 0
        .endscope
