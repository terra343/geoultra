; A connection through the Ultimate's network target, with FE_UCI: the commands that firmware
; 3.14d has. For GUlliver (http.s) and GUru; each gives FileEngine. Nothing here waits but
; TcpOpen, for the other side. Own code.

        .include "geos.inc"
        .include "net.inc"

.macro LoadW to, value
        lda #<(value)
        sta to
        lda #>(value)
        sta to + 1
.endmacro

        .import FileEngine
        .export TcpOpen, TcpClose, TcpRead, TcpPut, TcpFlush, tcpLeft
        .exportzp hp

FE_UCI          = 30
U_NET           = 3             ; the network target and its commands
N_TCP           = $07
N_CLOSE         = $09
N_READ          = $10
N_WRITE         = $11
WRITE_MAX       = 100           ; a write's data
READ_MAX        = 512           ; (3.14d gives 894 at most)

        .segment "ZEROPAGE" : zeropage

hp:     .res 2                  ; the bytes that came

        .segment "BSS"

cmd:            .res 5
out:            .res 3 + WRITE_MAX      ; (TcpOpen's command too)
        .assert WRITE_MAX > NET_HOST_MAX, error, "tcp.s: out"
outLen:         .res 1          ; bytes in it, behind its first 3
reply:          .res READ_MAX + 2
sock:           .res 1
open:           .res 1          ; not 0: connected
tcpLeft:        .res 2

        .segment "CODE"

; TcpOpen: to the name at r5 (NET_HOST_MAX with its 0), port A/X. X = 0 or the error.
TcpOpen:
        sta out + 2
        stx out + 3
        ldy #$FF
@host:  iny
        lda (r5),y
        sta out + 4,y
        bne @host
        sta open
        sta outLen
        tya
        clc
        adc #5
        ldx #N_TCP
        jsr SendOut
        txa
        bne @r
        lda reply
        sta sock
        inc open
@r:     rts

; TcpClose: closed, when open. (Its answer does not matter: the other side may have.)
TcpClose:
        lda open
        beq @r
        lda #0
        sta open
        lda #N_CLOSE
        jsr CmdSock
        lda #3
        jmp Send
@r:     rts

; TcpPut: A = a byte to send, with the next TcpFlush, or now when there is no more room.
; Destroys A, X, Y.
TcpPut: ldx outLen
        sta out + 3,x
        inc outLen
        cpx #WRITE_MAX - 1
        bcs TcpFlush
        rts

; TcpFlush: what TcpPut kept. X = 0 or the error. (`reply` is written: what TcpRead gave must
; be done with, or so little be put meanwhile that it fits.)
TcpFlush:
        ldx outLen
        beq TcpR
        lda sock
        sta out + 2
        lda #0
        sta outLen
        txa
        clc
        adc #3
        ldx #N_WRITE
SendOut:
        stx out + 1             ; out, A bytes long, as command X
        ldx #U_NET
        stx out
        ldx #<out
        ldy #>out
        bne Reply               ; (always)
TcpR:   rts

CmdSock:
        sta cmd + 1
        lda sock
        sta cmd + 2
        rts

; Send: cmd, A bytes long. X = 0 or the error; r3 = the answer's length.
Send:   ldx #U_NET
        stx cmd
        ldx #<cmd
        ldy #>cmd
Reply:  stx r0L
        sty r0H
        sta r1L
        LoadW r2, reply
        LoadW r3, READ_MAX + 2
        lda #FE_UCI
        jmp FileEngine

; TcpRead: what has come: A = TS_*.
TcpRead:
        lda #N_READ
        jsr CmdSock
        lda #<READ_MAX
        sta cmd + 3
        lda #>READ_MAX
        sta cmd + 4
        lda #5
        jsr Send
        txa
        bne @error
        lda r3H                 ; no length word: the emulated Ultimate's (VICE)
        bne @length             ; "01,CONNECTION CLOSED" or "02,NO DATA"; the
        lda r3L                 ; firmware sends 0 or $FFFF with them
        cmp #2
        bcs @length
        lda r4H
        cmp #'1'
        bne @wait
        beq @end
@length:
        lda reply
        and reply + 1
        cmp #$FF
        beq @wait
        lda reply
        sta tcpLeft
        lda reply + 1
        sta tcpLeft + 1
        ora tcpLeft
        beq @end
        LoadW hp, reply + 2
        lda #TS_MORE
        rts
@wait:  lda #TS_WAIT
        rts
@end:   lda #TS_DONE
        rts
@error: lda #TS_ERROR
        rts
