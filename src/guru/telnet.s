; GUru: telnet's own commands taken out of what a board sends (RFC 854, 855): 255 and
; a command. What a server offers or asks is refused, so that both sides stay plain, but
; for "binary" (RFC 856, option 0), which a file needs and nothing else minds. Many PETSCII boards know no telnet and send 255 as the letter pi: it is taken
; for one unless a command follows. Synchronet asks on its PETSCII ports, too, but takes the refusals
; there for what the caller types (seen 2026-12-31): with `mute` they are not sent. Own code; the same in tests/guru/pet.py.

        .export TelInit, TelByte, spoken, mute
        .import TelOut                  ; a character of the board's: A. May destroy A, X, Y
        .import TelReply                ; to send: 255, A, X. The same

IAC             = 255
DONT            = 254
DO              = 253
WONT            = 252
WILL            = 251
SB              = 250                   ; a longer one, up to 255, SE
SE              = 240

        .segment "BSS"

state:          .res 1                  ; 0, or what came before: IAC, WILL-DONT, SB,
                                        ; SE: a 255 within SB

spoken:         .res 1                  ; not 0: the board has given a command of telnet's
                                        ; (guru.s clears it for a new call)
mute:           .res 1                  ; $80: nothing is refused aloud (guru.s Call)
        .segment "CODE"

TelInit:
        lda #0
        sta state
        rts

; TelByte: A = the next byte from the board. Destroys A, X, Y.
TelByte:
        ldx state
        bne @in
        cmp #IAC
        bne @out
        sta state
        rts
@out:   jmp TelOut
@in:    cpx #IAC
        beq @command
        cpx #SB
        beq @long
        cpx #SE
        beq @longEnd
        ldy #0                          ; an option: X = WILL-DONT, A = which
        sty state
        cpx #WILL
        beq @dont
        cpx #DO
        beq @wont
        rts                             ; (WONT, DONT: nothing to say)
@dont:  tax
        beq @do
        lda #DONT
        bne @refuse             ; (always)
@do:    lda #DO
        jmp TelReply
@wont:  tax
        beq @will
        lda #WONT
@refuse:
        bit mute
        bmi @r
        jmp TelReply
@will:  lda #WILL
        jmp TelReply
@command:
        cmp #SB
        bcc @short
        cmp #IAC
        beq @pi                         ; 255 twice: the letter once
        sta state
        sta spoken
        rts
@short: ldx #0
        stx state
        cmp #SE + 1                     ; (NOP, "go ahead" and the like: nothing)
        bcs @r
        pha                             ; no command: it was the letter, and this
        lda #IAC                        ; the next
        jsr TelOut
        pla
        jmp TelOut
@pi:    ldx #0
        stx state
        jmp TelOut
@long:  cmp #IAC
        bne @r
        lda #SE
        sta state
@r:     rts
@longEnd:
        ldx #SB
        cmp #SE
        bne :+
        ldx #0
:       stx state
        rts
