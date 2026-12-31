; GUru: the boards: the telnet:// lines of the address book that GUlliver keeps too
; (data/shared/ADDRESS.INI, docs/design/GULLIVER.md "Favourites"), behind our own first
; entry; and an address read: "telnet://HOST:PORT NAME | GROUP | *", or HOST:PORT as
; typed. Own code.

        .include "geos.inc"
        .include "engine.inc"
        .include "guru.inc"

        .import FileEngine
        .export BoardsLoad, BoardKeep, Dialled, BoardRead, AddressRead, boardN, host, port, name

BOARDS_MAX      = 9             ; (a digit each)
text            = $6000         ; the file, in the background screen
TEXT_MAX        = $1000
TELNET          = 23            ; without a port

        .segment "ZEROPAGE" : zeropage

ap:     .res 2

        .segment "BSS"

boardN:         .res 1
atL:            .res BOARDS_MAX ; where each one's address begins
atH:            .res BOARDS_MAX
iniFolder:      .res 2
host:           .res HOST_MAX
port:           .res 2
name:           .res NAME_MAX   ; empty: none
line:           .res 2 * HOST_MAX + 20
led:            .res 1

        .segment "RODATA"

Shared:         .byte "shared", 0
File:           .byte "ADDRESS.INI", 0
Tmp:            .byte "ADDRESS.TMP", 0
Own:            .byte "telnet://bbs.idreamtin8bits.com:6510 iDreamtIn8Bits BBS", 0
Key:            .byte "link="
Scheme:         .byte "telnet://"
KEY_LEN         = * - Key
SCHEME_LEN      = * - Scheme

        .segment "CODE"

INI_FOLDER      = 1             ; (inifile.inc: a program's own folder)
        .include "ini.inc"
        .include "inifile.inc"

; BoardsLoad: atL, atH, boardN. C set: the file cannot be used (then it is not to be written either).
BoardsLoad:
        lda #<Own
        sta atL
        lda #>Own
        sta atH
        lda #1
        sta boardN
        LoadW iniBase, text
        LoadW iniMax, TEXT_MAX
        lda #0
        sta iniSkip
        LoadW iniFolder, Shared
        LoadW r0, File
        LoadW r1, Tmp
        jsr IniPaths
        bcs @no
        jsr IniLoad
        txa
        bne @no
        LoadW ap, text
@line:  ldy #0                  ; "link=telnet://"?
@ch:    lda (ap),y
        beq @r
        cmp #'A'
        bcc :+
        cmp #'Z' + 1
        bcs :+
        ora #$20
:       cmp Key,y
        bne @next
        iny
        cpy #KEY_LEN
        bcc @ch
        ldx boardN
        cpx #BOARDS_MAX
        bcs @r
        lda ap
        adc #KEY_LEN - SCHEME_LEN       ; (C is clear)
        sta atL,x
        lda ap + 1
        adc #0
        sta atH,x
        inc boardN
@next:  ldy #0                  ; the next line
@skip:  lda (ap),y
        beq @r
        inc ap
        bne :+
        inc ap + 1
:       cmp #10
        bne @skip
        beq @line
@r:     clc
        rts
@no:    sec
        rts

; Dialled: GUlliver's address, when it started us: host, port, name. C set: none.
Dialled:
        ldx #3
@is:    lda DIAL_AT,x
        cmp Guru,x
        bne @no
        dex
        bpl @is
        inc DIAL_AT             ; (once)
        lda #<(DIAL_AT + 4)
        ldy #>(DIAL_AT + 4)
        jmp AddressRead
@no:    sec
        rts
Guru:   .byte "GUru"

; BoardKeep: host and port into the address book, with the host as the name. C set: not
; done (no home folder, no room, an error).
BoardKeep:
        jsr BoardsLoad          ; (the file's text once more)
        bcs @no
        ldx #0
        ldy #0
@scheme:
        lda Scheme,x
        sta line,x
        inx
        cpx #SCHEME_LEN
        bcc @scheme
        jsr @host
        lda #':'
        sta line,x
        inx
        jsr Decimal
        lda #' '
        sta line,x
        inx
        jsr @host
        sta line,x
        LoadW r0, Section
        LoadW r1, KeyLink
        LoadW r2, line
        lda #$FF                ; (one more line)
        sta iniSkip
        jsr IniSet
        bcs @no
        lda #0
        sta iniSkip
        LoadW r0, Section
        LoadW r1, KeyFormat
        LoadW r2, One
        jsr IniSet
        bcs @no
        jsr IniSave
        cpx #1
        rts
@no:    sec
        rts
@host:  ldy #0
@ch:    lda host,y
        beq @end
        sta line,x
        inx
        iny
        bne @ch
@end:   rts

; Decimal: port at line + X, X behind it.
Decimal:
        lda port
        sta ap
        lda port + 1
        sta ap + 1
        lda #0
        sta led
        ldy #4
@digit: lda #'0'
        sta line,x
@take:  lda ap
        sec
        sbc TenLo,y
        pha
        lda ap + 1
        sbc TenHi,y
        bcc @less
        sta ap + 1
        pla
        sta ap
        inc line,x
        inc led
        bne @take
@less:  pla
        lda led                 ; (no zeros before it)
        beq :+
        inx
:       dey
        bpl @digit
        rts
TenLo:  .byte <1, <10, <100, <1000, <10000
TenHi:  .byte >1, >10, >100, >1000, >10000

Section:        .byte "addresses", 0
KeyLink:        .byte "link", 0
KeyFormat:      .byte "format", 0
One:            .byte "1", 0

; BoardRead: board X (from 0): host, port, name.
BoardRead:
        lda atL,x
        ldy atH,x
; AddressRead: the address at A/Y: host, port, name. C set: it is none.
AddressRead:
        sta ap
        sty ap + 1
        ldy #SCHEME_LEN - 1
@scheme:
        lda (ap),y
        ora #$20
        cmp Scheme,y
        bne :+
        dey
        bpl @scheme
        lda ap
        clc
        adc #SCHEME_LEN
        sta ap
        bcc :+
        inc ap + 1
:       LoadW port, TELNET
        ldy #0
        sty name
@host:  lda (ap),y
        jsr Ends
        beq @hostEnd
        cmp #':'
        beq @hostEnd
        cmp #'/'
        beq @hostEnd
        sta host,y
        iny
        cpy #HOST_MAX - 1
        bcc @host
        sec
        rts
@hostEnd:
        tax
        lda #0
        sta host,y
        cpy #1                  ; (none)
        bcs :+
        sec
        rts
:       cpx #':'
        bne @rest
        lda #0
        sta port
        sta port + 1
@digit: iny
        lda (ap),y
        sec
        sbc #'0'
        cmp #10
        bcs @rest
        pha                     ; port * 10 + it
        lda port
        ldx port + 1
        asl
        rol port + 1
        asl
        rol port + 1
        adc port
        sta port
        txa
        adc port + 1
        sta port + 1
        asl port
        rol port + 1
        pla
        clc
        adc port
        sta port
        bcc @digit
        inc port + 1
        bne @digit
@rest:  lda (ap),y              ; to the name behind the blanks
        jsr Ends
        beq @blank
        iny
        bne @rest
        beq @ok                 ; (a line without an end)
@blank: cmp #' '
        bne @ok
@over:  iny
        lda (ap),y
        cmp #' '
        beq @over
        ldx #0
@name:  lda (ap),y
        cmp #' '
        bcc @nameEnd
        cmp #'|'
        beq @nameEnd
        sta name,x
        iny
        inx
        cpx #NAME_MAX - 1
        bcc @name
@nameEnd:
        lda #0
        sta name,x
@ok:    clc
        rts

; Ends: Z set: A is a blank or the line's end. Keeps A, X, Y.
Ends:   cmp #' '
        beq @r
        bcs @no
        cmp #0
        beq @r
        cmp #13
        beq @r
        cmp #10
@no:
@r:     rts
