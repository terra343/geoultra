; GUru: a connection through the Ultimate's network target, with FE_UCI: the commands
; that firmware 3.14d has (as GUlliver's http.s, which is to use this too:
; docs/design/GURU.md). Nothing here waits but TcpOpen, for the other side. Own code.

        .include "geos.inc"
        .include "guru.inc"

        .import FileEngine
        .export TcpOpen, TcpClose, TcpRead, TcpPut, TcpFlush, open, left
        .exportzp hp

FE_UCI          = 30
U_NET           = 3             ; the network target and its commands
N_TCP           = $07
N_CLOSE         = $09
N_READ          = $10
N_WRITE         = $11
WRITE_MAX       = 100           ; a write's data
ACK_MAX         = 16
READ_MAX        = 512           ; (3.14d gives 894 at most)

        .segment "ZEROPAGE" : zeropage

hp:     .res 2                  ; the bytes that came

        .segment "BSS"

cmd:            .res 4 + HOST_MAX
out:            .res 3 + WRITE_MAX
outLen:         .res 1          ; bytes in it, behind its first 3
reply:          .res READ_MAX + 2
ack:            .res ACK_MAX    ; a write's answer: TcpPut may come while `reply` is being read
sock:           .res 1
open:           .res 1          ; not 0: connected
left:           .res 2

        .segment "CODE"

; TcpOpen: to the name at r5, port A/X. X = 0 or the error.
TcpOpen:
        sta cmd + 2
        stx cmd + 3
        lda #0
        sta open
        sta outLen
        lda #N_TCP
        sta cmd + 1
        ldy #0
@host:  lda (r5),y
        sta cmd + 4,y
        beq @go
        iny
        cpy #HOST_MAX - 1
        bcc @host
        lda #0
        sta cmd + 4,y
@go:    tya
        clc
        adc #5
        jsr Send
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

; TcpFlush: what TcpPut kept. X = 0 or the error.
TcpFlush:
        ldx #0
        lda outLen
        beq @r
        lda open
        beq @none
        lda #U_NET
        sta out
        lda #N_WRITE
        sta out + 1
        lda sock
        sta out + 2
        LoadW r0, out
        lda outLen
        clc
        adc #3
        sta r1L
        LoadW r2, ack
        LoadW r3, ACK_MAX
        lda #FE_UCI
        jsr FileEngine
@none:  lda #0
        sta outLen
@r:     rts

CmdSock:
        sta cmd + 1
        lda sock
        sta cmd + 2
        rts

; Send: cmd, A bytes long. X = 0 or the error; r3 = the answer's length.
Send:   ldx #U_NET
        stx cmd
        pha
        LoadW r0, cmd
        pla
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
        sta left
        lda reply + 1
        sta left + 1
        ora left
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
