; GUlliver: what is kept on the stick (docs/design/GULLIVER.md "Addresses and
; settings"): the addresses, in data/shared/ADDRESS.INI, which GUru reads too, and
; the gateway in data/gulliver/SETTINGS.INI; and the search, which goes through the
; gateway. Both files with GeoUltra's own INI code. A file is read each time it is
; needed: another task may have changed it. Its text is in the background screen
; meanwhile, which only the kernal's boxes use: what was there waits in the REU. So does
; this code itself but for a few routines (segment MARKS): it is fetched each time to
; run behind the text (Overlay).
; Own code.

        .include "geos.inc"
        .include "web.inc"
        .include "engine.inc"

        .import FileEngine, typed, url, base, gate, scheme, UrlGate, RdByte, title
        .import __COPY_LOAD__, __COPY_RUN__, __COPY_SIZE__, __DOWN_LOAD__, __DOWN_RUN__, __DOWN_SIZE__
        .import HtmlOn, StartTop, StartPage, StartEnd, HelpPage, ListPage, PlacesHead, Through, ByGate, ByFrog, ByCompanion, ByOwn
        .import Logo40, Logo80, picW, picR, picAtL, picAtH, picL, picH, picCount, wide
        .importzp tx
        .import textBuf, picsOn, ThemeRead, __MARKS_RUN__, __MARKS_LOAD__, __MARKS_SIZE__
        .export IniRead, iniFolder
        .export MarksInit, MarkAdd, MarkDrop, OwnPage, SearchUrl, SearchOf, GateFor, GateSave, GateAgain, gateHost, gateKind, Send, PicSwitch, CopyIt, CopyDo, FromBank, entry, docDrive, message

StashRAM        = $C2C8         ; GEOS jump table
FetchRAM        = $C2CB
text            = $6000         ; an INI file's text, in the background screen
TEXT_MAX        = 4095
KEEP_BANK       = 5             ; what was there (page.s has the banks)
KEEP_AT         = $8000
VALUE_MAX       = 200           ; IniSet's longest value
ADDRESS_MAX     = 150           ; an address that is kept
MESSAGE_MAX     = 64            ; a message's letters with its 0
PLACES          = 4             ; addresses on the start page
HOST_LEN        = 60            ; the gateway's: typed's

        .segment "ZEROPAGE" : zeropage

mp:     .res 2                  ; Send's text, Overlay's routine

        .segment "BSS"

gateHost:       .res HOST_LEN + 8
gateKind:       .res 1          ; whose it is: GATE_*
n:              .res 1          ; the address's number
entry:          .res 1          ; (Overlay)
docDrive:      .res 1          ; 8-11; 0: none chosen yet
message:        .res MESSAGE_MAX
kind:           .res 1          ; (Init)
withDrop:       .res 1          ; $80: List: "remove" after each
iniFolder:      .res 2

        .segment "RODATA"

ReadPart:       .byte "/read?a=", 0
READ_PART       = SearchPart - ReadPart - 1
SearchPart:     .byte "/?q=", 0
PartAt:         .byte 0, SearchPart - ReadPart
Parts:          .word __MARKS_RUN__, __MARKS_LOAD__, __MARKS_SIZE__     ; (Overlay)
MarksEnd:       .word __DOWN_RUN__, __DOWN_LOAD__, __DOWN_SIZE__
DownEnd:        .word __COPY_RUN__, __COPY_LOAD__, __COPY_SIZE__
PartsEnd:

        .segment "MARKS"

Jumps:  jmp ThemeRead           ; (entry n at 3 * n: Overlay)
        jmp Init
        jmp GateNew
        jmp Add
        jmp Drop
        jmp OwnHtml
        jmp Switch

value:          .res VALUE_MAX + 1, 0   ; (here it is memory only while this code is there)
Shared:         .byte "shared", 0
Own:            .byte "gulliver", 0
AddressIni:     .byte "ADDRESS.INI", 0
AddressTmp:     .byte "ADDRESS.TMP", 0
SetIni:         .byte "SETTINGS.INI", 0
SetTmp:         .byte "SETTINGS.TMP", 0
CompIni:        .byte "COMPANION.INI", 0        ; (the Companion writes it)
SecAddresses:   .byte "addresses", 0
KeyLink:        .byte "link", 0
KeyGateway:     .byte "gateway", 0
KeyFormat:      .byte "format", 0
KeyPictures:    .byte "pictures", 0
Click:          .byte "click", 0
Always:         .byte "always", 0
Format1:        .byte "1", 0
HttpText:       .byte "http://", 0
Frog:           .byte "http://frogfind.com", 0
ItemHtml:       .byte "<li><a href=", '"', 0
MidHtml:        .byte '"', ">", 0
EndHtml:        .byte "</a>", 0
DropHtml:       .byte " - <a href=gulliver:drop/", 0
DropEnd:        .byte ">remove</a>", 0
NoneHtml:       .byte "<p>None yet.", 0
MoreHtml:       .byte "<li><a href=gulliver:list>All of them</a>", 0
TKept:          .byte "The address is kept.", 0
TGone:          .byte "The address is removed.", 0
TThere:         .byte "This address is there already.", 0
TNot:           .byte "Nothing was kept: this is a page of GUlliver itself.", 0
TLong:          .byte "Not kept: the address is too long.", 0
TFull:          .byte "Not kept: the list is full.", 0
TNoFile:        .byte "Not saved: GeoUltra's folder could not be used.", 0
TSet:           .byte "The gateway is set.", 0
TAuto:          .byte "The gateway: automatic.", 0
TAll:           .byte "All pictures are loaded from now on.", 0
TClick:         .byte "A picture is loaded with a click on it.", 0

        .segment "CODE"

.macro Text at                  ; A/Y = a text
        lda #<(at)
        ldy #>(at)
.endmacro

MarksInit:                      ; (the theme)
        ldx #0
        beq Overlay
GateAgain:
        ldx #3
        bne Overlay
GateSave:
        ldx #6
        bne Overlay
MarkAdd:
        ldx #9
        bne Overlay
MarkDrop:
        ldx #12
        bne Overlay
CopyIt: ldx #COPY_IT            ; (CopyDo: X = COPY_IT, DOC_*)
CopyDo: jmp Overlay
PicSwitch:
        ldx #18
        bne Overlay
OwnPage:
        ldx #15
; Overlay: the routine at Jumps + X, copy.s for COPY_IT and DOC_*, down.s for DL_*. The background screen
; is borrowed for it and given back. A/Y = its message, copied: its own goes with it.
Overlay:
        stx entry
        jsr Keep
        jsr StashRAM
        ldx #PartsEnd - Parts - 1
        lda entry
        cmp #DOC_WRITE
        bcs @part               ; (copy.s)
        ldx #DownEnd - Parts - 1
        cmp #DL_PREP
        bcs @part
        ldx #MarksEnd - Parts - 1
@part:  ldy #5                  ; r0-r2: where it runs, where it waits, its size
@p:     lda Parts,x
        sta r0L,y
        dex
        dey
        bpl @p
        jsr FromBank
        lda entry
        cmp #DOC_WRITE
        bcs @copyIt
        cmp #DL_PREP
        bcs @down
        lda #<Jumps
        clc
        adc entry
        sta mp
        lda #>Jumps
        adc #0
        sta mp + 1
        jsr @run
@done:  sta mp
        sty mp + 1
        lda entry               ; (these three have none: the last one stays)
        beq @back
        cmp #3
        beq @back
        cmp #15
        beq @back
        ldy #MESSAGE_MAX - 1
@copy:  lda (mp),y
        sta message,y
        dey
        bpl @copy
@back:  jsr Keep
        jsr FetchRAM
        Text message
        rts
@run:   jmp (mp)
@copyIt:
        jsr __COPY_RUN__
        jmp @done
@down:  jsr __DOWN_RUN__
        jmp @done
FromBank:
        lda #TEXT_BANK
        sta r3L
        jmp FetchRAM
Keep:   LoadW r0, text
        LoadW r1, KEEP_AT
        LoadW r2, 8192
        lda #KEEP_BANK
        sta r3L
        rts

; GateFor: `gate` = the gateway's address for a page (X = 0) or a search (1).
GateFor:
        lda PartAt,x
        pha
        ldx #$FF
@host:  inx
        lda gateHost,x
        sta gate,x
        bne @host
        pla
        tay
@part:  lda ReadPart,y
        sta gate,x
        beq @r
        inx
        iny
        bne @part
@r:     rts

; SearchUrl: url = the search for what is in `typed`. C set: too long.
SearchUrl:
        ldx #1
        jsr GateFor
; SearchOf: the same with `gate` as it is ("...?q=").
SearchOf:
        ldx #$FF
@copy:  inx
        lda typed,x
        sta url,x
        bne @copy
        jmp UrlGate

; Send: the text at A/Y to RdByte.
Send:   sta mp                  ; the text at A/Y to RdByte
        sty mp + 1
@ch:    ldy #0
        lda (mp),y
        beq @r
        jsr RdByte
        IncW mp
        jmp @ch
@r:     rts

        .segment "MARKS"

; Init (GateAgain): gateHost, gateKind: the user's own from the settings; else the one
; the Companion on the PC wrote into its own file, so that the two never write the
; same; else FrogFind.
Init:
        ldx #GATE_FROG
        stx gateKind
        dex
@frog:  inx
        lda Frog,x
        sta gateHost,x
        bne @frog
        jsr LoadSet
        bcs @r
        LoadW r0, Own           ; the pictures ("always", else with a click)
        LoadW r1, KeyPictures
        jsr IniFind
        ldx #0
        bcs :+
        tay
        beq :+
        ldy #0
        lda (r2),y
        and #$DF
        cmp #'A'
        bne :+
        ldx #$80
:       stx picsOn
        lda #GATE_OWN
        jsr @look
        bcc @r
        LoadW r0, CompIni
        LoadW r1, SetTmp        ; (never written)
        jsr Load
        bcs @r
        lda #GATE_COMPANION
@look:  sta kind                ; the one in `text`. C set: none
        LoadW r0, Own
        LoadW r1, KeyGateway
        jsr IniFind
        bcs @r
        tay
        sec
        beq @r
        cmp #HOST_LEN + 1
        bcs @r
        lda kind
        sta gateKind
        lda #0
        sta gateHost,y
@copy:  dey
        lda (r2),y
        sta gateHost,y
        tya
        bne @copy
        clc
@r:     rts

; LoadSet, LoadList: the settings, the addresses in `text`. C set: they cannot be
; used (no home folder, a safe start, an error): then nothing is saved either.
LoadSet:
        LoadW iniFolder, Own
        LoadW r0, SetIni
        LoadW r1, SetTmp
        jmp Load
LoadList:
        LoadW iniFolder, Shared
        LoadW r0, AddressIni
        LoadW r1, AddressTmp
IniRead:                        ; (ThemeRead's too: r0, r1 the names, iniFolder)
Load:   LoadW iniBase, text
        LoadW iniMax, TEXT_MAX
        lda #0
        sta iniSkip
        jsr IniPaths
        bcs @r
        jsr IniLoad
        cpx #1                  ; (C set: an error)
@r:     rts

; Save: `text` written, its section A/Y with "format=1". A/Y, C as LoadSet.
Save:   sta r0L
        sty r0H
        LoadW r1, KeyFormat
        LoadW r2, Format1
        jsr IniSet
        bcs @r
        jsr IniSave
        cpx #1
@r:     rts

; GateNew (GateSave): `typed` as the gateway from now on. A/Y = a message.
GateNew:
        ldx #0                  ; "http://" when it is not there
        ldy #0
        lda typed               ; (nothing: automatic again)
        sta gateHost
        beq @save
@http:  lda HttpText,x
        beq @have
        cmp typed,x
        bne @add
        inx
        bne @http
@add:   lda HttpText,y
        beq @have0
        sta gateHost,y
        iny
        bne @add
@have0: ldx #0
        beq @copy
@have:  ldx #0
        ldy #0
@copy:  lda typed,x
        sta gateHost,y
        beq @end
        inx
        iny
        cpy #HOST_LEN
        bcc @copy
        lda #0
        sta gateHost,y
@end:   dey                     ; no "/" at the end
        lda gateHost,y
        cmp #'/'
        bne :+
        lda #0
        sta gateHost,y
:
@save:  jsr LoadSet
        bcs NoFile
        LoadW r0, Own
        LoadW r1, KeyGateway
        LoadW r2, gateHost
        jsr IniSet
        bcs NoFile
        Text Own
        jsr Save
        bcs NoFile
        jsr Init
        lda gateKind
        cmp #GATE_OWN
        beq :+
        Text TAuto
        rts
:       Text TSet
        rts
NoFile: Text TNoFile
        rts

; Switch (PicSwitch): all pictures loaded, or no longer. A/Y = a message.
Switch: lda picsOn
        eor #$80
        sta picsOn
        jsr LoadSet
        bcs NoFile
        LoadW r0, Own
        LoadW r1, KeyPictures
        LoadW r2, Always
        bit picsOn
        bmi :+
        LoadW r2, Click
:       jsr IniSet
        bcs NoFile
        Text Own
        jsr Save
        bcs NoFile
        bit picsOn
        bmi :+
        Text TClick
        rts
:       Text TAll
        rts

; Add (MarkAdd): the page's address and title (when it has one) into the
; list. A/Y = a message.
Add:
        ldx #0
@own:   lda OwnUrl,x
        beq @not
        cmp base,x
        bne @web
        inx
        bne @own
@not:   Text TNot
        rts
@long:  Text TLong
        rts
@web:   ldx #0                  ; a page through the gateway: its own address (the
        jsr GateFor             ; gateway may be another one day)
        ldx #$FF
@gated: inx
        lda gate,x
        beq @from
        cmp base,x
        beq @gated
        ldx #0
@from:  ldy #0
@addr:  lda base,x
        beq @last0
        inx
        cmp #'%'
        bne @put
        lda base,x              ; ("%3A": UrlGate's own; a "%20" of the page is
        cmp #'2'                ; "%2520" there: once back)
        bcc @pct
        jsr Hex
        bcs @pct
        asl
        asl
        asl
        asl
        sta n
        lda base + 1,x
        jsr Hex
        bcs @pct
        ora n
        cmp #' ' + 1            ; (a space ends an address)
        bcc @pct
        inx
        inx
        bne @put
@pct:   lda #'%'
@put:   sta value,y
        iny
        cpy #ADDRESS_MAX + 1
        bcc @addr
        bcs @long
@last0: tya
        tax
@title: lda title
        beq @end                ; (none: the address alone)
        lda #' '
        sta value,x
        inx
        ldy #0
@t:     lda title,y
        beq @end
        cmp #'<'                ; (it goes into a page again)
        beq @blank
        cmp #'&'
        bne :+
@blank: lda #' '
:       sta value,x
        inx
        iny
        cpx #VALUE_MAX
        bcc @t
@end:   lda #0
        sta value,x
        jsr LoadList
        bcc :+
        jmp NoFile
:       lda #0                  ; there already?
        sta n
@one:   jsr Find
        bcs @new
        ldy #$FF
@same:  iny
        lda value,y             ; (the address's end: a space, a 0, the line's)
        cmp #' ' + 1
        bcc @last
        cmp (r2),y
        beq @same
        bne @next
@last:  lda (r2),y
        cmp #' ' + 1
        bcs @next
        Text TThere
        rts
@next:  inc n
        bne @one
@new:   lda #$FF                ; one line more
        sta iniSkip
        jsr Names
        LoadW r2, value
        jsr IniSet
        lda #0
        sta iniSkip
        bcs @full
        Text SecAddresses
        jsr Save
        bcs @no
        Text TKept
        rts
@full:  Text TFull
        rts
@no:    jmp NoFile

OwnUrl: .byte "gulliver:", 0

; Hex: A = a hex digit: its value; C set: none.
Hex:    cmp #'0'
        bcc @no
        cmp #'9' + 1
        bcc @digit
        and #$DF
        cmp #'A'
        bcc @no
        cmp #'F' + 1
        bcs @no
        sbc #'A' - 10 - 1       ; (C is clear: one more)
        clc
        rts
@digit: and #$0F
        clc
        rts
@no:    sec
        rts

; Find: address n: r2 = "ADDRESS TITLE", A its length; C set: none.
Find:   lda n
        sta iniSkip
        jsr Names
        jmp IniFind
Names:  LoadW r0, SecAddresses
        LoadW r1, KeyLink
        rts

; Drop (MarkDrop): the address that textBuf ("gulliver:drop/12") names out of the list.
; A/Y = a message.
Drop:   lda textBuf + 14
        and #$0F
        sta n
        asl
        asl
        adc n
        asl
        sta n
        lda textBuf + 15
        and #$0F
        clc
        adc n
        sta n
        jsr LoadList
        bcs @no
        jsr Find                ; (is it still there?)
        bcs @no
        lda n
        sta iniSkip
        jsr Names
        jsr IniDel
        Text SecAddresses
        jsr Save
        bcs @no
        Text TGone
        rts
@no:    jmp NoFile

; OwnHtml (OwnPage): the page of GUlliver's own that base names, to RdByte: "gulliver:list",
; "gulliver:help", else the start page.
OwnHtml:
        lda base + 1            ; ("gulliver:"; another's: "http")
        cmp #'u'
        bne Readers
        lda #0
        sta withDrop
        lda base + 9
        cmp #'l'
        bne :+
        LoadW tx, ListPage
        jsr HtmlOn
        lda #$80
        sta withDrop
        jmp List
:       pha
        cmp #'h'
        bne @start
        LoadW tx, HelpPage
        jsr HtmlOn
        jmp @gate
@start: jsr Logo
        LoadW tx, StartTop
        jsr HtmlOn
        jsr List
        LoadW tx, StartPage
        jsr HtmlOn
@gate:  jsr Init                ; which gateway, as it is now
        ldx gateKind
        lda ByL,x
        sta tx
        lda ByH,x
        sta tx + 1
        jsr HtmlOn
        pla
        cmp #'h'
        beq @host
        LoadW tx, StartEnd
        jmp HtmlOn
@host:  lda #' '
        jsr RdByte
        Text gateHost
        jmp Send
; Readers: base through FrogFind and BoingSearch.
Readers:
        LoadW tx, Through
        jsr @one
        jsr @one
        jmp HtmlOn
@one:   jsr HtmlOn
        inc tx                  ; (the next text)
        bne :+
        inc tx + 1
:       jsr ByGate              ; the address itself, without the gateway's
        lda #0
        bcs :+
        tya
        adc #READ_PART
:       clc
        adc #<base
        pha
        lda #>base
        adc #0
        tay
        pla
        jmp Send

ByL:    .byte <ByFrog, <ByCompanion, <ByOwn      ; (gateKind)
ByH:    .byte >ByFrog, >ByCompanion, >ByOwn

; Logo: GUlliver's, the picture of the page's first link, without a gateway (pics.s).
Logo:   LoadW r0, text
        LoadW r1, Logo40
        LoadW r2, LOGO_W * LOGO_R * 10
        ldx #LOGO_W
        bit wide
        bpl :+
        LoadW r1, Logo80
        LoadW r2, 2 * LOGO_W * LOGO_R * 10
        ldx #2 * LOGO_W
:       stx picW
        jsr FromBank
        lda #0
        sta r1L
        sta r1H
        sta picAtL
        sta picAtH
        sta picH
        lda #PIC_BANK
        sta r3L
        jsr StashRAM
        lda #LOGO_R
        sta picR
        lda #1
        sta picL
        sta picCount
        rts

; List: the addresses as a part of a page, to RdByte: with withDrop all of them, each with
; "remove"; else the first PLACES.
List:   jsr LoadList
        lda #0
        sta n
@one:   jsr Find
        bcs @end
        tay
        beq @next
        lda n
        cmp #PLACES
        bcc :+
        bit withDrop
        bmi :+
        Text MoreHtml
        jmp Send
:       cpy #VALUE_MAX + 1
        bcc :+
        ldy #VALUE_MAX
:       lda #0                  ; (RdByte uses r2)
        sta value,y
@copy:  dey
        lda (r2),y
        sta value,y
        tya
        bne @copy
        jsr Item
@next:  inc n
        lda n
        cmp #100
        bcc @one
@end:   lda n
        bne @r
        bit withDrop
        bpl @r
        Text NoneHtml
        jmp Send
@r:     rts

; Item: address n, `value`.
Item:   lda n
        bne @on
        bit withDrop
        bmi @on
        LoadW tx, PlacesHead
        jsr HtmlOn
@on:    Text ItemHtml
        jsr Send
        ldx #0                  ; the address ends at the space
@find:  lda value,x
        beq @alone
        cmp #' '
        beq @two
        inx
        bne @find
@two:   lda #0
        sta value,x
        inx
        lda value,x
        bne @named
@alone: ldx #0                  ; no title: the address stands for it
@named: txa
        pha
        Text value
        jsr Send
        Text MidHtml
        jsr Send
        pla
        clc
        adc #<value
        ldy #>value
        bcc :+
        iny
:       jsr Send
        Text EndHtml
        jsr Send
        bit withDrop
        bpl Sent
        Text DropHtml
        jsr Send
        lda n                   ; two digits
        ldx #'0' - 1
        sec
@ten:   inx
        sbc #10
        bcs @ten
        adc #10 + '0'
        pha
        txa
        jsr RdByte
        pla
        jsr RdByte
        Text DropEnd
        jmp Send
Sent:   rts

INI_FOLDER      = 1             ; (inifile.inc: a program's own folder)
        .include "ini.inc"
        .include "inifile.inc"
