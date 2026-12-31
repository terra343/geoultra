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
        .import __COPY_LOAD__, __COPY_RUN__, __COPY_SIZE__, __DOWN_LOAD__, __BOOK_RUN__, __BOOK_LOAD__, __BOOK_SIZE__, __STRT_RUN__, __STRT_LOAD__, __STRT_SIZE__, __DOWN_RUN__, __DOWN_SIZE__
        .import __INI_LOAD__, __INI_RUN__, __INI_SIZE__, __FAVS_LOAD__, __FAVS_RUN__, __FAVS_SIZE__, __FAVP_LOAD__, __FAVP_RUN__, __FAVP_SIZE__, __CTX_LOAD__, __CTX_RUN__, __CTX_SIZE__
        .import HtmlOn, StartTop, StartPage, StartEnd, HelpPage, Through, ByGate, ByFrog, ByCompanion, ByOwn
        .import Logo40, Logo80, picW, picR, picAtL, picAtH, picL, picH, picCount, wide
        .importzp tx
        .import textBuf, picsOn, ThemeRead, __MARKS_RUN__, __MARKS_LOAD__, __MARKS_SIZE__
        .export IniRead, iniFolder, text, value, LoadList, Save, Index, Names, NoFile, Lower, IniSet, IniDel, SecAddresses, HttpText, favEnd
        .exportzp mp
        .export MarksInit, OwnPage, Overlay, SearchUrl, SearchOf, GateFor, GateSave, GateAgain, gateHost, gateKind, Send, PicSwitch, CopyIt, CopyDo, FromBank, entry, docDrive, message

StashRAM        = $C2C8         ; GEOS jump table
FetchRAM        = $C2CB
text            = $6000         ; an INI file's text, in the background screen
TEXT_MAX        = 4095
KEEP_BANK       = 5             ; what was there (page.s has the banks)
KEEP_AT         = $8000
value           = dlgBoxRamBuf  ; a line's parts, VALUE_MAX + 20 bytes (favs.s Get: a 0 behind a
                                ; group's 16th letter): free, for no box is open meanwhile
MESSAGE_MAX     = 64            ; a message's letters with its 0
HOST_LEN        = 60            ; the gateway's: typed's

        .segment "ZEROPAGE" : zeropage

mp:     .res 2                  ; Send's text, Overlay's routine

        .segment "BSS"

gateHost:       .res HOST_LEN + 8
gateKind:       .res 1          ; whose it is: GATE_*
favEnd:         .res 1          ; favourites in `text` (Index)
entry:          .res 1          ; (Overlay)
docDrive:      .res 1          ; 8-11; 0: none chosen yet
message:        .res MESSAGE_MAX
kind:           .res 1          ; (Init)
iniFolder:      .res 2

        .segment "RODATA"

HttpText:       .byte "http://", 0
ReadPart:       .byte "/read?a=", 0
READ_PART       = SearchPart - ReadPart - 1
SearchPart:     .byte "/?q=", 0
PartAt:         .byte 0, SearchPart - ReadPart
Parts:          .word __MARKS_RUN__, __MARKS_LOAD__, __MARKS_SIZE__     ; (Overlay)
                .word __FAVS_RUN__, __FAVS_LOAD__, __FAVS_SIZE__
                .word __FAVP_RUN__, __FAVP_LOAD__, __FAVP_SIZE__
                .word __STRT_RUN__, __STRT_LOAD__, __STRT_SIZE__
TABLED          = (* - Parts) / 6       ; these begin with a table of jumps and need the INI code
                .word __CTX_RUN__, __CTX_LOAD__, __CTX_SIZE__
                .word __BOOK_RUN__, __BOOK_LOAD__, __BOOK_SIZE__
                .word __DOWN_RUN__, __DOWN_LOAD__, __DOWN_SIZE__
                .word __COPY_RUN__, __COPY_LOAD__, __COPY_SIZE__
PARTS           = (* - Parts) / 6
IniPart:        .word __INI_RUN__, __INI_LOAD__, __INI_SIZE__
PartFrom:       .byte 0, FAV_ADD, FAV_PAGE, START_PAGE, CTX_MENU, BOOK_FIRST, DL_DIAL, COPY_FIRST       ; the first `entry` of each
        .assert * - PartFrom = PARTS, error, "marks.s: PartFrom"
None:           .byte 0, 3, OWN_TOP, OWN_END, FAV_PAGE, START_PAGE, BOOK_PAGE
NONE_COUNT      = * - None

        .segment "MARKS"

Jumps:  jmp ThemeRead           ; (entry n at 3 * n: Overlay)
        jmp Init
        jmp GateNew
        jmp Switch
        jmp Top
        jmp Bottom

Own:            .byte "gulliver", 0
SetIni:         .byte "SETTINGS.INI", 0
SetTmp:         .byte "SETTINGS.TMP", 0
CompIni:        .byte "COMPANION.INI", 0        ; (the Companion writes it)
KeyGateway:     .byte "gateway", 0
KeyPictures:    .byte "pictures", 0
Click:          .byte "click", 0
Always:         .byte "always", 0
Frog:           .byte "http://frogfind.com", 0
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
CopyIt: ldx #COPY_IT            ; (CopyDo: X = COPY_IT, DOC_*)
CopyDo: jmp Overlay
PicSwitch:
        ldx #9
        bne Overlay
OwnPage:
        ldx #OWN_TOP
        jsr Overlay
        ldx #FAV_PAGE
        jsr Overlay
        ldx #BOOK_PAGE
        jsr Overlay
        ldx #START_PAGE
        jsr Overlay
        ldx #OWN_END
; Overlay: the routine at Jumps + X, copy.s for COPY_IT and DOC_*, down.s for DL_*, favs.s for
; FAV_*. The background screen is borrowed for it and given back. A/Y = its message, copied:
; its own goes with it.
Overlay:
        stx entry
        jsr Keep
        jsr StashRAM
        ldy #PARTS
@find:  dey
        lda entry
        cmp PartFrom,y
        bcc @find
        ldx #0
        cpy #TABLED
        bcs @alone
        and #$1F
        pha
        tya
        pha
        ldx #IniPart - Parts
        jsr @load
        pla
        tay
        pla
        tax
@alone: txa                     ; where to begin: 0, or the table's jump
        pha
        lda #0
        clc
@six:   dey
        bmi @part
        adc #6
        bne @six
@part:  tax
        lda Parts,x
        sta mp
        lda Parts + 1,x
        sta mp + 1
        jsr @load
        pla
        clc
        adc mp                  ; (it begins at a page or not far behind one)
        sta mp
        jsr @run
@done:  sta mp
        sty mp + 1
        ldx #NONE_COUNT - 1     ; (these have none: the last one stays)
@none:  lda entry
        cmp None,x
        beq @back
        dex
        bpl @none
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
@load:  ldy #0                  ; r0-r2: where it runs, where it waits, its size
@p:     lda Parts,x
        sta r0L,y
        inx
        iny
        cpy #6
        bcc @p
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

; LoadSet: the settings in `text`. C as LoadList's.
LoadSet:
        LoadW iniFolder, Own
        LoadW r0, SetIni
        LoadW r1, SetTmp
        jmp Load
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
        bcs NoSet
        LoadW r0, Own
        LoadW r1, KeyGateway
        LoadW r2, gateHost
        jsr IniSet
        bcs NoSet
        Text Own
        jsr Save
        bcs NoSet
        jsr Init
        lda gateKind
        cmp #GATE_OWN
        beq :+
        Text TAuto
        rts
:       Text TSet
        rts

NoSet:  jmp NoFile

; Switch (PicSwitch): all pictures loaded, or no longer. A/Y = a message.
Switch: lda picsOn
        eor #$80
        sta picsOn
        jsr LoadSet
        bcs NoSet
        LoadW r0, Own
        LoadW r1, KeyPictures
        LoadW r2, Always
        bit picsOn
        bmi :+
        LoadW r2, Click
:       jsr IniSet
        bcs NoSet
        Text Own
        jsr Save
        bcs NoSet
        bit picsOn
        bmi :+
        Text TClick
        rts
:       Text TAll
        rts


; Top (OwnPage): the page of GUlliver's own that base names, to RdByte: what is above the favourites
; (favpage.s). Bottom: what is under them.
Top:    jsr Init                ; (which gateway, as it is now)
        lda base + 1            ; ("gulliver:"; another's: "http")
        cmp #'u'
        bne Readers
        lda base + 9
        cmp #'h'
        bne :+
        LoadW tx, HelpPage
        jmp HtmlOn
:       cmp #'s'
        bne @r
        jsr Logo
        LoadW tx, StartTop
        jmp HtmlOn
@r:     rts
Bottom: lda base + 1
        cmp #'u'
        bne @r
        lda base + 9
        cmp #'h'
        beq @gate
        cmp #'s'                ; (startpage.s has ended with "come through")
        bne @r
@gate:  ldx gateKind
        lda ByL,x
        sta tx
        lda ByH,x
        sta tx + 1
        jsr HtmlOn
        lda base + 9
        cmp #'h'
        beq @host
        LoadW tx, StartEnd
        jmp HtmlOn
@host:  lda #' '
        jsr RdByte
        Text gateHost
        jmp Send
@r:     rts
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


; What this code and favs.s's both need, above them: a file's text and the lines in it.
        .segment "INI"

SecAddresses:   .byte "addresses", 0
KeyLink:        .byte "link", 0
KeyFormat:      .byte "format", 0
Format1:        .byte "1", 0
Shared:         .byte "shared", 0
AddressIni:     .byte "ADDRESS.INI", 0
AddressTmp:     .byte "ADDRESS.TMP", 0
TNoFile:        .byte "Not saved: GeoUltra's folder could not be used.", 0

INI_FOLDER      = 1             ; (inifile.inc: a program's own folder)
        .export Load, iniFolder, iniPath
        .include "ini.inc"
        .include "inifile.inc"
Lower           = IniImpl::Lower

; LoadList: the favourites in `text`, their places (Index). C set: they cannot be used (no
; home folder, a safe start, an error): then nothing is saved either, and there are none.
LoadList:
        lda #0
        sta favEnd
        LoadW iniFolder, Shared
        LoadW r0, AddressIni
        LoadW r1, AddressTmp
        jsr Load
        bcs IniR
; Index: favEnd, favL, favH: the favourites' values in the text.
Index:  jsr Names
        jsr IniImpl::Params
        LoadW r5, text
        lda #0
        sta favEnd
        sta IniImpl::inSect
@line:  jsr IniImpl::AtEnd
        bcs @end
        ldy #0
        lda (r5),y
        cmp #'['
        bne @key
        jsr IniImpl::IsSection
        jmp @next
@key:   lda IniImpl::inSect
        beq @next
        jsr IniImpl::IsKey
        bcs @next
        ldx favEnd
        cpx #FAVS_MAX
        bcs @end
        lda r2L
        sta favL,x
        lda r2H
        sta favH,x
        inc favEnd
@next:  jsr IniImpl::NextLine
        jmp @line
@end:   clc
IniR:   rts

Names:  LoadW r0, SecAddresses
        LoadW r1, KeyLink
        rts

NoFile: Text TNoFile
        rts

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
