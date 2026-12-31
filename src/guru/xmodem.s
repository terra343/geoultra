; GUru: a file from a board with XMODEM (docs/design/GURU.md "Files"): blocks of 128 or 1024 bytes, with a
; CRC or, for an old sender, a sum. Written from Ward Christensen's and Chuck Forsberg's
; public descriptions of the protocol ("XMODEM/YMODEM Protocol Reference"). Own code; the sender in
; tests/guru/xmodem.py is ours too.

        .include "geos.inc"
        .include "engine.inc"
        .include "guru.inc"
        .include "placebox.inc"

        .import AskPlace, FileEngine, TcpPut, TelInit, spoken, Note, NoteText, BoardsLoad, CursorOff, TelOut
        .importzp pl, nm
        .import PByte, PTurn, PGone, PTail
        .export XStart, XByte, XTurn, XStop, XGone, xfer, xraw
        .export XOpen, XStopNo, Drop, WriteOut, Progress, Close, Failed, Over, TDone, TNotWritten   ; (punter.s)
        .export xpunter, xdrop, xtries, xwait, xbegun, fill
        .exportzp xat

PutDecimal      = $C184
PutString       = $C148
SOH             = 1             ; a block of 128 follows; STX_ (STX is the 6502's): of 1024
STX_            = 2
EOT             = 4
ACK             = 6
NAK             = 21
CAN             = 24
BUF             = $6000         ; what is not in the file yet: 4 KB
KB_FULL         = $0C           ; BUF's page from which no block of 1024 fits any more
ASK_TURNS       = 8             ; Turn's (a third of a second): 3 s for the first block,
WAIT_TURNS      = 26            ; 10 s within the file,
QUIET_TURNS     = 3             ; 1 s of silence after a bad block
TRIES           = 14            ; the first block; the same one again
CRC_TRIES       = 6             ; so often "C" (with a CRC), then NAK (a sum)

.enum                           ; xstate: what the next byte is
        X_HEAD
        X_NUMBER
        X_NOT
        X_DATA
        X_CHECK1
        X_CHECK2
        X_BAD                   ; nothing: until it is quiet
.endenum                        ; (XByte counts them off in this order)

        .segment "ZEROPAGE" : zeropage

xat:    .res 2                  ; where the next byte goes

        .segment "BSS"

xfer:           .res 1          ; not 0: a file is coming, the board's bytes are XByte's
xpunter:        .res 1          ; not 0: Punter, not XMODEM: what comes is punter.s's
xdrop:          .res 1          ; not 0: stopped; the block that was on its way is let go
xraw:           .res 1          ; not 0: as they come, without telnet's doubled 255
xhandle:        .res 1
xstate:         .res 1
xbegun:         .res 1          ; not 0: a first block was right
xcrc:           .res 1          ; not 0: asked for with a CRC
xtries:         .res 1
xwait:          .res 1          ; Turns left
xcan:           .res 1          ; CANs in a row
xnumber:        .res 1          ; the block's number, the one wanted
xwanted:        .res 1
xsize:          .res 2
xleft:          .res 2
xsum:           .res 1
crc:            .res 2          ; high, low
xbad:           .res 1
fill:           .res 2          ; bytes in BUF
total:          .res 3
filePlace:      .res PB_SIZE    ; the last one stays

        .segment "CODE"

.macro Text at                  ; A/Y = a text
        lda #<(at)
        ldy #>(at)
.endmacro

; XStart: where to, then the sender asked to begin (the board waits for that).
XStart: jsr XOpen
        bcc Ask
        rts

; XOpen: the place asked for, the file opened, all set for its first byte. C set: not so.
XOpen:  LoadW pl, filePlace
        LoadW nm, FileName
        Text TTitle
        jsr AskPlace
        bcc :+
        rts
:
        LoadW r0, filePlace
        lda #FO_WRITE
        sta r2L
        lda #FE_OPEN
        jsr FileEngine
        cpx #0
        beq :+
        Text TNotWritten
        jsr Note
        sec
        rts
:       sta xhandle
        lda #0
        sta xpunter
        sta xstate
        sta xdrop
        sta xbegun
        sta xtries
        sta xcan
        sta fill
        sta fill + 1
        sta total
        sta total + 1
        sta total + 2
        sta xraw
        lda spoken              ; (a board that never spoke telnet does not double 255)
        bne :+
        inc xraw
:       lda #1
        sta xwanted
        sta xfer
        jsr CursorOff
        jsr Progress
        clc
        rts

; Ask: for the first block, or the last one again.
Ask:    inc xtries
        lda xtries
        cmp #TRIES + 1
        bcs XStopNo
        ldy #WAIT_TURNS
        ldx xbegun
        bne @nak
        ldy #ASK_TURNS
        ldx #1
        cmp #CRC_TRIES + 1
        lda #'C'
        bcc @first
        dex
        lda #NAK
@first: stx xcrc
        bne @send
@nak:   lda #NAK
@send:  sty xwait
        jmp TcpPut

; XStop: the user's RUN/STOP. XStopNo: it does not work out. Both: the other side is told.
XStop:  lda xdrop               ; (again: enough, whatever the board still sends)
        bne OverJ
        lda xpunter
        beq :+
        jsr PTail
        bne :+
OverJ:  jmp Over                ; (the file is there already, only the board's farewell is not)
:
        Text TStopped
        jmp Cancel
XStopNo:
        Text TNothing
        ldx xbegun
        beq Cancel
        Text TBroken
Cancel: ldx xpunter             ; (it has no word for this: the board gives up when nothing answers)
        bne Drop
        pha
        tya
        pha
        lda #5                  ; (two are enough; more, in case it is in the middle of a block)
        sta xtries
:       lda #CAN
        jsr TcpPut
        dec xtries
        bne :-
        pla
        tay
        pla
Drop:   jsr Failed
        lda #1
        sta xdrop
        sta xfer
        lda #ASK_TURNS          ; (it may still have to come)
        sta xwait
        rts

; Failed: the piece of a file goes. A/Y = the note.
Failed: pha
        tya
        pha
        jsr Close
        LoadW r0, filePlace
        lda #FE_DELETE
        jsr FileEngine
        pla
        tay
        pla
        jmp Note
; XGone: the board has hung up.
XGone:  lda xdrop
        bne Over
        lda xpunter
        beq :+
        jsr PGone
        bcs Over
:
        Text TBroken
        jmp Failed
Over:   lda #0
        sta xfer
        rts

; Close: the file; the board's bytes are the screen's again. X = 0 or an error.
Close:  lda #0
        sta xfer
        ldy xhandle
        lda #FE_CLOSE
        jsr FileEngine
        txa
        pha
        jsr BoardsLoad          ; (BUF was their text's place)
        pla
        tax
        rts

; XTurn: each Turn while a file is coming.
XTurn:  dec xwait
        beq :+
        rts
:       lda xpunter
        beq :+
        jmp PTurn
:       lda xdrop
        bne Over
        lda xstate
        beq :+                  ; (X_HEAD: nothing came)
        lda xraw                ; a block bad or cut, though TCP makes no mistakes: 255 was read
        eor #1                  ; the wrong way
        sta xraw
        jsr TelInit
:       lda #X_HEAD
        sta xstate
        jmp Ask

; XByte: A = a byte from the board. Destroys A, X, Y, r0-r4.
XByte:  ldx xpunter
        beq :+
        jmp PByte
:       ldx xstate
        beq @head
        ldy #WAIT_TURNS
        ldx xdrop
        beq :+
        ldy #QUIET_TURNS
:       sty xwait
        ldx xstate
        cpx #X_DATA             ; (the most of them)
        bne :+
        jmp @data
:       dex
        bne :+
        jmp @number
:       dex
        bne :+
        jmp @not
:       dex
        dex
        bne :+
        jmp @check1
:       dex
        bne :+
        jmp @check2
:       lda #QUIET_TURNS
        sta xwait
        rts

@head:  ldy #0
        cmp #SOH
        beq @small
        cmp #STX_
        beq @large
        ldx xdrop
        bne @after
        cmp #EOT
        bne :+
        ldx xbegun
        beq @r                  ; (the board's text; an empty file is none)
        jmp @end
:
        cmp #CAN
        bne :+
        inc xcan
        ldy xcan
        cpy #2
        bcc @r
        Text TOther
        jmp Drop
@after: cmp #CAN                ; (stopped: more of these; else what the board says now)
        beq @r
        pha
        jsr Over
        pla
        jmp TelOut
:       sty xcan                ; (the board's text before the file)
@r:     rts
@end:   lda #ACK
        jsr TcpPut
        jsr WriteOut
        bne @full
        jsr Close
        cpx #0
        bne @lost
        Text TDone
        jmp Note
@full:  Text TNotWritten
        jmp Cancel
@lost:  Text TNotWritten
        jmp Failed

@small: ldx #<128
        bne :+                  ; (always)
@large: ldx #<1024
        ldy #>1024
:       stx xsize
        stx xleft
        sty xsize + 1
        sty xleft + 1
        lda #0
        sta xcan
        sta xsum
        sta crc
        sta crc + 1
        lda fill                ; BUF + fill
        sta xat
        lda fill + 1
        clc
        adc #>BUF
        sta xat + 1
        inc xstate
        rts

@number:
        sta xnumber
        inc xstate
        rts
@not:   eor #$FF
        cmp xnumber
        bne :+
        inc xstate
        rts
:       lda xdrop
        beq :+
        jmp Over
:       lda xbegun
        bne @bad
        sta xstate              ; (it was no block, but the board's text)
        rts
@bad:   lda #X_BAD
        sta xstate
        lda #QUIET_TURNS
        sta xwait
        rts

@data:  ldy xdrop
        bne :+
        sta (xat),y
:       tax
        clc
        adc xsum
        sta xsum
        lda xcrc
        beq @next
        txa                     ; CRC-16, x^16 + x^12 + x^5 + 1
        eor crc
        sta crc
        ldx #8
@bit:   asl crc + 1
        rol crc
        bcc :+
        lda crc
        eor #$10
        sta crc
        lda crc + 1
        eor #$21
        sta crc + 1
:       dex
        bne @bit
@next:  inc xat
        bne :+
        inc xat + 1
:       lda xleft
        bne :+
        dec xleft + 1
:       dec xleft
        lda xleft
        ora xleft + 1
        bne @r2
        sta xbad
        ldx #X_CHECK2
        lda xcrc
        beq :+
        dex
:       stx xstate
@r2:    rts

@check1:
        eor crc
        sta xbad
        inc xstate
        rts
@check2:
        ldx xdrop
        beq :+
        jmp Over
:       ldx xcrc
        beq :+
        eor crc + 1
        jmp @both
:       eor xsum
@both:  ora xbad
        beq :+
        jmp @bad
:       sta xstate              ; (X_HEAD)
        sta xtries
        lda xnumber
        cmp xwanted
        beq @new
        clc
        adc #1
        cmp xwanted
        beq @ack                ; the one before again: our ACK had not come
        jmp XStopNo
@new:   inc xwanted
        lda #1
        sta xbegun
        lda fill
        clc
        adc xsize
        sta fill
        lda fill + 1
        adc xsize + 1
        sta fill + 1
        cmp #KB_FULL
        bcc @ack
        jsr WriteOut
        beq :+
        jmp @full
:       jsr Progress
@ack:   lda #WAIT_TURNS
        sta xwait
        lda #ACK
        jmp TcpPut

; WriteOut: BUF to the file. A, Z = the error.
WriteOut:
        lda fill
        sta r2L
        clc
        adc total
        sta total
        lda fill + 1
        sta r2H
        adc total + 1
        sta total + 1
        bcc :+
        inc total + 2
:       lda fill
        ora fill + 1
        beq @r
        LoadW r1, BUF
        ldy xhandle
        lda #FE_WRITE
        jsr FileEngine
        lda #0
        sta fill
        sta fill + 1
        txa
@r:     rts

; Progress: how much there is, in the menu bar's place.
Progress:
        Text TReceiving
        jsr NoteText            ; (r11, r1H: behind it)
        lda total + 2
        sta r0H
        lda total + 1
        lsr r0H
        ror
        lsr r0H
        ror
        sta r0L
        lda #$C0                ; from the left, no zeros before it
        jsr PutDecimal
        LoadW r0, TKB
        jmp PutString

        .segment "RODATA"

FileName:       .byte "download", 0
TTitle:         .byte "Receive the file as", 0
TReceiving:     .byte "Receiving: ", 0
TKB:            .byte " KB. RUN/STOP stops it.", 0
TDone:          .byte "The file has come.", 0
TStopped:       .byte "Stopped: no file.", 0
TNothing:       .byte "The board sends no file.", 0
TBroken:        .byte "The file did not come whole: deleted.", 0
TOther:         .byte "The board has stopped it: no file.", 0
TNotWritten:    .byte "The file could not be written.", 0
