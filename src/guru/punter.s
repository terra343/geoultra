; GUru: a file from a board with Punter C1 (docs/design/GURU.md "Punter"), on xmodem.s's file, progress
; line and stopping. Written from Steve Punter's "C1 Protocol Specifications" (GEnie library, cbmfiles.com)
; and Michael Steil's description, "The Punter C1 Protocol" (pagetable.com, 2022), which tells
; where Punter's own program differs from the text. Own code, none of theirs read; the sender in
; tests/guru/punter.py is ours too.
;
; Two transmissions: the file's kind (one byte, not used), then the file. In each, for every block:
; we say GOO or BAD about the last one, the board ACK, we S/B, it the block. After the last one, instead
; of a block, it says SYN, we SYN, it S/B.

        .include "geos.inc"
        .include "guru.inc"

        .import TcpPut, TelInit, TelOut, Note, XOpen, XStopNo, Drop, WriteOut, Progress, Close, Failed, Over
        .import xpunter, xfer, xdrop, xraw, xtries, xwait, xbegun, fill, TDone, TNotWritten
        .importzp xat
        .export PStart, PByte, PTurn, PGone, PTail

BUF             = $6000         ; xmodem.s's; it is written when no block fits before BLOCK any more
BLOCK           = $6F00         ; a block, its header in front
B_CYCLIC        = 2             ; behind the sum of 2 bytes
B_NEXT          = 4             ; the next block's size; what the checksums cover starts here
B_NUMBER        = 6             ; high byte of its number, $FF: the last one
B_DATA          = 7
KIND_SIZE       = B_DATA + 1    ; the first transmission's one block
FULL            = $0E           ; pages of BUF
SAY_TURNS       = 2             ; Turn's (a third of a second), until something is said again
BLOCK_TURNS     = 15            ; 5 s for a block to begin,
REST_TURNS      = 9             ; 3 s for more of it
LEAVE_TURNS     = 5             ; what the board still sends after a stop, or its last S/Bs
TRIES           = 30            ; without a good block

C_GOO           = 0             ; the words: indexes into Codes
C_BAD           = 3
C_ACK           = 6
C_SB            = 9
C_SYN           = 12

.enum                           ; pstate: what we wait for
        P_ACK
        P_BLOCK
        P_SYN
        P_END
        P_TAIL                  ; the file is done: the board may say S/B some times more
.endenum

        .segment "BSS"

pstate:         .res 1
pdata:          .res 1          ; 0: the kind's transmission; else the file's
plast:          .res 1          ; not 0: this transmission's last block was good
pverdict:       .res 1          ; GOO or BAD (an index into Codes)
psize:          .res 1          ; the block's
pgot:           .res 1          ; so much of it is there; P_TAIL: letters of a word
pword:          .res 1
pletters:       .res 1
pheard:         .res 3          ; the last three bytes
psum:           .res 2
pcyclic:        .res 2

        .segment "CODE"

PStart: jsr XOpen               ; (C: not chosen, or no file)
        bcs StartR
        inc xpunter
        lda #0
        sta pdata
        lda #KIND_SIZE
; Begin: a transmission. A = its first block's size.
Begin:  sta psize
        lda #0
        sta plast
        sta xtries
        lda #C_GOO
; Verdict: A = C_GOO or C_BAD, said until the board acknowledges it.
Verdict:
        sta pverdict
        ldx #P_ACK
        stx pstate
        jmp Say
StartR: rts

; Say: A = a word (its index), said now, and again when nothing answers it.
Say:    sta pword
        lda #SAY_TURNS
        sta xwait
        lda #0
        sta pheard              ; (what came before is no answer)
        sta pheard + 1
        sta pheard + 2
        lda #3
        sta pletters
:       ldx pword
        lda Codes,x
        jsr TcpPut
        inc pword
        dec pletters
        bne :-
        rts

; Block: the next one is asked for (S/B), or, after the last one, the end's SYN.
Block:  lda #0
        sta pgot
        ldx #P_BLOCK
        lda plast
        beq :+
        ldx #P_SYN
:       stx pstate
        lda #C_SB
        jsr Say
        lda plast
        bne :+
        lda #BLOCK_TURNS
        sta xwait
:       rts

; PTurn: xwait has come to 0.
PTurn:  lda xdrop
        beq :+
        cmp #2
        beq @over               ; (that was all)
        lda #C_BAD              ; stopped: a board that waits for our word on its block would do so for
        jsr Say                 ; ever; now it says ACK, gets no answer, and gives up
        inc xdrop
        lda #LEAVE_TURNS
        sta xwait
        rts
:
        ldx pstate
        cpx #P_TAIL
        beq @over
        lda xbegun              ; the board's first ACK: when it is quiet (its text may have one)
        bne @more
        jsr IsAck
        bne @more
        inc xbegun
        jmp Block
@over:  jmp Over
@more:  inc xtries
        lda xtries
        cmp #TRIES
        bcs @enough
        ldx pstate
        beq @again              ; (P_ACK)
        dex
        beq @block
        dex
        beq @ask                ; (P_SYN: S/B again)
        jmp Ended               ; (P_END: the board's S/B would say nothing new)
@again: lda pverdict
        jmp Say
@block: lda pgot
        bne @some
        lda xtries              ; nothing at all: S/B again, or BAD, if the block is what got lost
        lsr
        bcs @ask
        lda #C_BAD
        jmp Verdict
@some:  cmp #3                  ; only an ACK: our S/B had not come
        bne @short
        jsr AckFirst
        bne @short
@ask:   jmp Block
@short: jsr Shorter             ; a short one that is right after all: the first of a
        bne :+                  ; transmission, which has no size before it
        jmp Good
:       jmp Bad
@enough:
        lda plast               ; all of the file is here, only the farewell is not
        and pdata
        beq :+
        jmp Done
:       jmp XStopNo

; AckFirst: Z set: BLOCK starts with an ACK.
AckFirst:
        ldx #2
:       lda BLOCK,x
        cmp Codes + C_ACK,x
        bne :+
        dex
        bpl :-
        lda #0
:       rts

; IsAck: Z set: the last three bytes are ACK. IsWord: X = a word's index.
IsAck:  ldx #C_ACK
IsWord: lda Codes,x
        cmp pheard
        bne @r
        lda Codes + 1,x
        cmp pheard + 1
        bne @r
        lda Codes + 2,x
        cmp pheard + 2
@r:     rts

; Heard: A = a byte, the last of the last three.
Heard:  ldx pheard + 1
        stx pheard
        ldx pheard + 2
        stx pheard + 1
        sta pheard + 2
        rts

; PByte: A = a byte from the board. Destroys A, X, Y, r0-r4.
PByte:  ldx xdrop
        beq :+
        dex
        bne @given
        jsr Heard               ; the block that was on its way, or an ACK: then it need not be told
        jsr IsAck
        bne @let
        inc xdrop
        bne @let                ; (always)
@given: ldx #2                  ; only its ACKs are nobody's
@acks:  cmp Codes + C_ACK,x
        beq @let
        dex
        bpl @acks
        jmp @on
@let:   ldx #LEAVE_TURNS
        stx xwait
        rts
:       ldx pstate
        cpx #P_BLOCK
        bne :+
        jmp @block
:       cpx #P_TAIL
        beq @tail
        jsr Heard
        ldx pstate
        bne :+
        lda xbegun
        beq @r                  ; (PTurn sees it)
        jsr IsAck
        bne @r
@ask:   jmp Block
@r:     rts
:       cpx #P_SYN
        bne @end
        jsr IsAck
        beq @ask                ; (it has not heard our S/B)
        ldx #C_SYN
        jsr IsWord
        bne @r
        lda #P_END
        sta pstate
        lda #C_SYN
        jsr Say
        lda #BLOCK_TURNS
        sta xwait
        rts
@end:   ldx #C_SB
        jsr IsWord
        bne :+
        jmp Ended
:       ldx #C_SYN              ; again: it has not taken our SYN; Punter's text has S/B here
        jsr IsWord
        bne @r
        lda #C_SB
        jsr Say
        lda #C_SYN
        jsr Say
        lda #BLOCK_TURNS
        sta xwait
        rts

@tail:  ldx pgot                ; its S/Bs, and a SYN it said again, are nobody's: S, then / or Y, then B
        bne :+                  ; or N
        cmp #'S'
        beq @held
        bne @on
:       dex
        bne @third
        sta pletters
        cmp #'/'
        beq @held
        cmp #'Y'
        beq @held
        bne @on
@third: ldy pletters
        cpy #'/'
        bne :+
        cmp #'B'
        beq @word
        bne @on
:       cmp #'N'
        bne @on
@word:  ldx #$FF
        stx pgot
@held:  inc pgot
        lda #LEAVE_TURNS
        sta xwait
        rts
@on:    pha                     ; the board goes on: what was held was already that
        lda pstate
        eor #P_TAIL
        beq :+
        lda #0                  ; (stopped: nothing was held)
        sta pgot
:       lda pgot
        pha
        lda pletters
        pha
        jsr Over
        pla
        tax
        pla
        beq @last
        cmp #2
        beq :+
        ldx #0
:       txa
        pha
        lda #'S'
        jsr TelOut
        pla
        beq @last
        jsr TelOut
@last:  pla
        jmp TelOut

@block: ldx #REST_TURNS
        stx xwait
        ldx pgot
        sta BLOCK,x
        inx
        stx pgot
        cpx psize
        beq :+
        rts
:       jsr Check
        bne :+
        jmp Good
:       jsr AckFirst            ; an ACK more in front (it said it again before our S/B came):
        bne Bad                 ; the block's last three bytes are still to come
        tax
@move:  lda BLOCK + 3,x
        sta BLOCK,x
        inx
        cpx psize
        bne @move
        dex
        dex
        dex
        stx pgot
        rts

Bad:    inc xtries
        lda xtries
        cmp #TRIES
        bcc :+
        jmp XStopNo
:       lda xraw                ; (255 was read the wrong way? as in xmodem.s)
        eor #1
        sta xraw
        jsr TelInit
        lda #C_BAD
        jmp Verdict

; Good: BLOCK is right, psize bytes.
Good:   lda #0
        sta xtries
        lda BLOCK + B_NUMBER
        cmp #$FF
        bne :+
        sta plast
:       lda pdata
        beq @next               ; (the kind)
        lda #<BUF
        clc
        adc fill
        sta xat
        lda #>BUF
        adc fill + 1
        sta xat + 1
        ldy #0
@copy:  tya
        clc
        adc #B_DATA
        cmp psize
        bcs @copied
        tax
        lda BLOCK,x
        sta (xat),y
        iny
        bne @copy
@copied:
        tya
        clc
        adc fill
        sta fill
        bcc :+
        inc fill + 1
:       lda fill + 1
        cmp #FULL
        bcc @next
        jsr WriteOut
        beq :+
        lda #<TNotWritten
        ldy #>TNotWritten
        jmp Drop
:       jsr Progress
@next:  lda BLOCK + B_NEXT
        sta psize
        lda #C_GOO
        jmp Verdict

; Ended: a transmission is. Done: the file is.
Ended:  lda pdata
        bne Done
        inc pdata
        lda #B_DATA             ; the file's first block is a header alone
        jmp Begin
Done:   jsr WriteOut
        bne @lost
        jsr Close
        cpx #0
        bne @lost
        lda #<TDone
        ldy #>TDone
        jsr Note
        lda #1                  ; (Close: 0)
        sta xfer
        lda #0
        sta pgot
        lda #P_TAIL
        sta pstate
        lda #LEAVE_TURNS
        sta xwait
        rts
@lost:  lda #<TNotWritten
        ldy #>TNotWritten
        jmp Failed

; PTail: Z set: the file is there and closed, only the board's farewell may still come.
PTail:  lda pstate
        cmp #P_TAIL
        rts

; PGone: the board has hung up. C set: all of the file was here, and it is written.
PGone:  jsr PTail
        beq @yes                ; (C set)
        lda plast
        and pdata
        clc
        beq @r
        jsr Done
        jsr Over
@yes:   sec
@r:     rts

; Shorter: BLOCK, pgot bytes only: Z set when it is right so (then psize is that). Check: Z set when the
; psize bytes are, and the next one's size can be.
Shorter:
        lda pgot
        cmp #B_DATA
        bcc @not
        ldx psize
        sta psize
        txa
        pha
        jsr Check
        bne :+
        pla
        lda #0
        rts
:       pla
        sta psize
@not:   lda #1
        rts

Check:  lda #0
        sta psum
        sta psum + 1
        sta pcyclic
        sta pcyclic + 1
        ldx #B_NEXT
@byte:  lda BLOCK,x
        clc
        adc psum
        sta psum
        bcc :+
        inc psum + 1
:       lda BLOCK,x             ; into the low byte, then all 16 bits one place round to the left
        eor pcyclic
        asl
        rol pcyclic + 1
        adc #0
        sta pcyclic
        inx
        cpx psize
        bne @byte
        ldx #3
@same:  lda psum,x
        cmp BLOCK,x
        bne @r
        dex
        bpl @same
        lda BLOCK + B_NUMBER
        cmp #$FF
        beq @r
        lda BLOCK + B_NEXT      ; a next one: at least a header
        cmp #B_DATA
        lda #0
        rol
        eor #1
@r:     rts
        .assert pcyclic = psum + B_CYCLIC, error, "Check: the checksums lie as in the block"

        .segment "RODATA"

Codes:          .byte "GOO", "BAD", "ACK", "S/B", "SYN"
