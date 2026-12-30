; GUru: the boards: the telnet:// lines of the address book that GUlliver keeps too
; (data/shared/ADDRESS.INI, docs/design/GULLIVER.md "Favourites"), behind our own first
; entry; and an address read: "telnet://HOST:PORT NAME | GROUP | *", or HOST:PORT as
; typed. Own code.

        .include "geos.inc"
        .include "engine.inc"
        .include "guru.inc"

        .import FileEngine
        .export BoardsLoad, BoardRead, AddressRead, boardN, host, port, name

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

; BoardsLoad: atL, atH, boardN.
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
        bcs @r
        jsr IniLoad
        txa
        bne @r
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
@r:     rts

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
