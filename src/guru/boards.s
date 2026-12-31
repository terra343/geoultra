; GUru: the boards: the telnet:// lines of the address book that GUlliver keeps too
; (data/shared/ADDRESS.INI, docs/design/GULLIVER.md "Favourites"), behind our own first
; entry; and an address read: "telnet://HOST:PORT/KIND NAME | GROUP | *", or HOST:PORT as
; typed; KIND, which may be missing, is ansi or 80. An entry taken apart and put together, changed, added,
; moved, removed. A part (far.s): it has no variables of its own.
; Own code.

        .include "geos.inc"
        .include "engine.inc"
        .include "guru.inc"

        .import FileEngine
        .import ansi, cols
        .export BoardsLoad, BoardKeep, Dialled, BoardRead, AddressRead, boardN, host, port, name, kind
        .export EntryRead, EntryWrite, EntryNew, EntryGone, EntryUp, KindSet, Entry, Scheme

BOARDS_MAX      = 45
text            = $6000         ; the file, in the background screen
TEXT_MAX        = $0FFF         ; (and a 0 behind it)
TELNET          = 23            ; without a port

        .segment "ZEROPAGE" : zeropage

ap:     .res 2

        .segment "BSS"

boardN:         .res 1
lineOf:         .res BOARDS_MAX ; which "link=" line each one is, from 0
links:          .res 1          ; those lines
atL:            .res BOARDS_MAX ; where each one's address begins
atH:            .res BOARDS_MAX
iniFolder:      .res 2
host:           .res HOST_MAX
port:           .res 2
name:           .res NAME_MAX   ; empty: none
kind:           .res 1          ; K_*
number:         .res 1
led:            .res 1
last:           .res 1

        .segment "LIST"

fields          = FIELDS        ; an entry taken apart, each zero-ended
ADDRESS         = 0             ; its places
ADDRESS_LEN     = 100
NAME            = $64           ; (a page's title, from GUlliver, may be long)
NAME_LEN        = $6C
GROUP           = $D0
REST            = $E0           ; what is behind the group: GUlliver's star
REST_LEN        = $20
line            = FIELDS + $100 ; the entry in one piece
other           = FIELDS + $200 ; another one
LINE_MAX        = 220
        .assert NAME = ADDRESS + ADDRESS_LEN && GROUP = NAME + NAME_LEN && REST = GROUP + GROUP_MAX, error, "boards.s: fields"


Shared:         .byte "shared", 0
File:           .byte "ADDRESS.INI", 0
Tmp:            .byte "ADDRESS.TMP", 0
Own:            .byte "telnet://bbs.idreamtin8bits.com:6510 iDreamtIn8Bits BBS", 0
Key:            .byte "link="
SCHEME_AT       = * - Key
Scheme:         .byte "telnet://"
KEY_LEN         = * - Key
SCHEME_LEN      = * - Scheme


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
        lda #0
        sta links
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
        bne @other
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
        lda links
        sta lineOf,x
        inc boardN
        bne @link               ; (always)
@other: cpy #SCHEME_AT
        bcc @next
@link:  inc links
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

; EntryRead: entry X (from 1: ours, 0, is not in the file) into `fields`. After BoardsLoad.
EntryRead:
        lda atL,x
        sta ap
        lda atH,x
        sta ap + 1
        ldx #ADDRESS
        ldy #0
@addr:  lda (ap),y              ; up to a blank
        jsr Ends
        beq @a
        iny
        sta fields,x
        inx
        cpx #ADDRESS_LEN - 1
        bcc @addr
@over:  lda (ap),y              ; (a longer one: its rest)
        jsr Ends
        beq @a
        iny
        bne @over
@a:     jsr Zero
        lda #NAME + NAME_LEN - 1
        ldx #NAME
        jsr Field
        lda #GROUP + GROUP_MAX - 1
        ldx #GROUP
        jsr Field
        lda #<(REST + REST_LEN - 1)
        ldx #REST

; Field: from Y on, up to a bar, to `fields` + X, up to A, without the blanks around it. Y behind the bar.
Field:  sta last
        stx number
@skip:  lda (ap),y
        cmp #' '
        bne @ch
        iny
        bne @skip
@ch:    lda (ap),y
        cmp #' '
        bcc @end                ; (the line's)
        iny
        beq @end
        cmp #'|'
        beq @end
        cpx last
        bcs @ch
        sta fields,x
        inx
        bne @ch
@end:   cpx number
        beq Zero
        lda fields - 1,x
        cmp #' '
        bne Zero
        dex
        bne @end                ; (always)
Zero:   lda #0
        sta fields,x
        rts

; Line: `fields` in one piece at `line`, r2 = it. A bar in a name would end it; "<" and "&" would be GUlliver's.
Line:   lda #LINE_MAX - GROUP_MAX - REST_LEN    ; (a long name leaves room for the rest)
        sta last
        ldy #0
        ldx #ADDRESS
        jsr @words
        lda fields + NAME
        beq :+
        lda #' '
        sta line,y
        iny
        ldx #NAME
        jsr @words
:       lda fields + GROUP
        ora fields + REST
        beq @end
        jsr @bar
        lda #LINE_MAX
        sta last
        ldx #GROUP
        jsr @words
        lda fields + REST
        beq @end
        jsr @bar
        ldx #REST
@rest:  lda fields,x            ; (as it is)
        beq @end
        sta line,y
        inx
        iny
        bne @rest
@end:   lda #0
        sta line,y
        LoadW r2, line
        rts
@bar:   ldx #0
:       lda Bar,x
        sta line,y
        iny
        inx
        cpx #3
        bcc :-
        rts
@words: lda fields,x
        beq @r
        cpy last
        bcs @r
        cmp #'|'
        beq @dash
        cmp #'<'
        beq @blank
        cmp #'&'
        bne @put
@blank: lda #' '
        bne @put
@dash:  lda #'-'
@put:   sta line,y
        iny
        inx
        bne @words
@r:     rts
Bar:    .byte " | "

; Names: r0, r1 = the section and the key.
Names:  LoadW r0, Section
        LoadW r1, KeyLink
        rts

; EntryWrite: `fields` as entry X, in the file. EntryNew: as a new one. C set: not done.
EntryWrite:
        lda lineOf,x
        jmp Put
EntryNew:
        lda #$FF                ; (one more line)
Put:    sta iniSkip
        jsr Line
        jsr Names
        jsr IniSet
        bcs No
Save:   lda #0
        sta iniSkip
        LoadW r0, Section
        LoadW r1, KeyFormat
        LoadW r2, One
        jsr IniSet
        bcs No
        jsr IniSave
        cpx #1
        bcs No
        jmp BoardsLoad
No:     jsr BoardsLoad          ; (as the file is)
        sec
        rts

; EntryGone: entry X out of the file. C set: not done.
EntryGone:
        lda lineOf,x
        sta iniSkip
        jsr Names
        jsr IniDel
        jmp Save

; EntryUp: entry X (from 2) and the one before it change places. C set: not done.
EntryUp:
        stx number
        dex
        jsr Value               ; the one before at `other`
        ldy #0
@keep:  lda line,y
        sta other,y
        beq :+
        iny
        bne @keep
:       ldx number
        jsr Value
        ldx number
        dex
        lda lineOf,x
        sta iniSkip
        LoadW r2, line
        jsr Names
        jsr IniSet
        bcs @no
        ldx number
        lda lineOf,x
        sta iniSkip
        LoadW r2, other
        jsr Names
        jsr IniSet
        bcs @no
        jmp Save
@no:    jmp No
; Value: entry X as it stands, at `line`.
Value:  lda atL,x
        sta ap
        lda atH,x
        sta ap + 1
        ldy #0
@ch:    lda (ap),y
        cmp #' '
        bcc @end
        sta line,y
        iny
        cpy #255
        bcc @ch
@end:   lda #0
        sta line,y
        rts

; KindSet: `kind` into the address of `fields`.
KindSet:
        ldx #SCHEME_LEN - 1
@ch:    inx
        lda fields,x
        beq @end
        cmp #'/'
        bne @ch
@end:   ldy kind
        lda KindAt,y
        tay
@put:   lda Kinds,y
        sta fields,x
        beq @r
        inx
        iny
        cpx #ADDRESS_LEN - 1
        bcc @put
        lda #0
        sta fields,x
@r:     rts
KindAt: .byte KAuto - Kinds, KAnsi - Kinds, KWide - Kinds
Kinds:
KAuto:  .byte 0
KAnsi:  .byte "/ansi", 0
KWide:  .byte "/80", 0

; BoardKeep: host and port into the address book, with the host as the name, and 80 columns when
; that is what it shows. C set: not done (no home folder, no room, an error).
BoardKeep:
        jsr BoardsLoad
        bcs @no
        jsr Entry
        lda ansi
        bne :+
        lda cols
        cmp #COLS
        beq :+
        lda #K_WIDE
        sta kind
        jsr KindSet
:       jmp EntryNew
@no:    rts

; Entry: `fields` = host and port, the host as the name, no more. kind = K_AUTO.
Entry:  ldx #0
        stx kind
        stx fields + GROUP
        stx fields + REST
@scheme:
        lda Scheme,x
        sta fields,x
        inx
        cpx #SCHEME_LEN
        bcc @scheme
        ldy #0
@ch:    lda host,y
        sta fields + NAME,y
        beq @port
        sta fields,x
        inx
        iny
        bne @ch
@port:  lda #':'
        sta fields,x
        inx
        jsr Decimal
        jmp Zero

; Decimal: port at `fields` + X, X behind it.
Decimal:
        lda port
        sta ap
        lda port + 1
        sta ap + 1
        lda #0
        sta led
        ldy #4
@digit: lda #'0'
        sta fields,x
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
        inc fields,x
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

; BoardRead: board X (from 0): host, port, name, kind.
BoardRead:
        lda atL,x
        ldy atH,x
; AddressRead: the address at A/Y: host, port, name, kind. C set: it is none.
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
        sty kind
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
@rest:  lda (ap),y              ; to the name behind the blanks; on the way the kind
        jsr Ends
        beq @blank
        iny
        beq @ok                 ; (a line without an end)
        cmp #'/'
        bne @rest
        lda (ap),y
        ldx #K_WIDE
        cmp #'8'
        beq @kind
        dex
        ora #$20
        cmp #'a'
        bne @rest
@kind:  stx kind
        jmp @rest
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
