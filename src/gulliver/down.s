; GUlliver: files saved (docs/design/GULLIVER.md "Downloads"), and the place box's call for them
; and for documents (save.s). It waits in the REU like copy.s and runs in the background screen
; (marks.s Overlay), with BUF for what comes. HttpStep stops at a file (HS_FILE), its first bytes
; at hp; gulliver.s File: DL_PREP makes a name, DL_PLACE asks where to, DL_GET fetches the file:
; on the Ultimate straight to its place (as NAME~ when one is replaced: the old one stays until
; the new one is whole); for a drive to WAIT in Downloads on the stick, from where the file
; engine copies it (a CVT becomes its GEOS file).
; `more` says what gulliver.s does next: 0 nothing (A/Y = the message), $80 the box (A/Y = its
; title), 1 A/Y asks whether to mount it.
; Own code.

        .include "geos.inc"
        .include "web.inc"
        .include "net.inc"
        .include "engine.inc"
        .include "placebox.inc"

        .import base, FileEngine, HttpRead, HttpStop, Status, OwnUrl, typed, entry, note, loading, said
        .import url, scheme, pathAt, total, length, hasLength, httpLeft
        .import docDrive, message
        .import __DOWN_RUN__
        .importzp hp, sp
        .export more, place, placeBlock

GetFile         = $C208
INCOMPATIBLE    = 14            ; an error of GetFile's
GetNextChar     = $C2A7         ; GEOS jump table
MoveData        = $C17E
seconds         = $851B
BUF             = $6000         ; what came, until it is written
BUF_SIZE        = $1000
MESSAGE_MAX     = 64            ; (marks.s)
PIECE           = 512           ; the most one HttpRead gives
path            = $7E00         ; the file as it comes (PB_SIZE and 2)
info            = $7E90
home            = $7EC0
FetchRAM        = $C2CB
StashRAM        = $C2C8
LAST_BANK       = 5             ; (page.s has the banks; behind marks.s KEEP_AT's 8 KB)
LAST_AT         = $A000         ; 256 bytes for each
NAME_MAX        = 32            ; of the name proposed

        .segment "BSS"

more:           .res 1
placed:         .res 1          ; bit 0: a file was saved, bit 1: a document (Last)
placeBlock:     .res PB_LEN
place:          .res PB_SIZE    ; where this one goes: the folder and the name (0: nowhere yet)

        .segment "DOWN"

.macro Text at                  ; A/Y = a text
        lda #<(at)
        ldy #>(at)
.endmacro

        .assert __DOWN_RUN__ = $7000, lderror, "down.s: its entry comes first"
        ldx #0
        stx more
        lda entry
        cmp #DL_DIAL
        beq Dial
        cmp #DL_PREP
        bne :+
        jmp Prep
:
        cmp #DL_GET
        bcs :+
        jmp Where
:       bne :+
        jmp Get
:       cmp #DL_MOUNT
        bne :+
        jmp Mount
:       cmp #DL_KEPT
        beq @kept
        jsr HttpStop            ; (DL_DROP)
        Text TDropped
        rts
@kept:  Text TSaved
        rts

; Dial: GUru with url's address (net.inc); back only when it is not there.
Dial:   ldx #3
@magic: lda Guru,x
        sta DIAL_AT,x
        dex
        bpl @magic
@url:   inx
        lda url,x
        sta DIAL_AT + 4,x
        beq @go
        cpx #DIAL_MAX - 6
        bcc @url
        lda #0
        sta DIAL_AT + 5,x
@go:    ldx #0                  ; and the page, for the way back
@back:  lda base,x
        sta DIAL_BACK,x
        beq @call
        inx
        cpx #DIAL_BACK_MAX
        bcc @back
        lda #0
        sta DIAL_BACK           ; (too long: the start page then)
@call:  LoadW r6, Guru
        lda #0
        sta r0L
        sta r10L
        jsr GetFile             ; (back: not on this disk; the image that we
        LoadW r0, Guru          ; came from, GEOULTRA/apps: PROGRAMS.md)
        lda #FE_RUNSYS
        jsr FileEngine
        Text TNoGuru
        rts

Guru:           .byte "GUru", 0
TNoGuru:        .byte "This is a board: GUru could not be started.", 0

; Prep: the name: the address's last part, its last NAME_MAX letters (with the extension).
Prep:   jsr OwnUrl
        ldx #0
        ldy #0
@ch:    lda (sp),y
        beq @end
        iny
        beq @end
        cmp #'?'
        beq @end
        cmp #'/'
        bne @is
        sty keepY
        ldx #0
        beq @ch
@is:    cmp #'%'                ; ("%20": the two digits go, too)
        bne @plain
        lda (sp),y
        beq @other
        iny
        lda (sp),y
        beq @other
        iny
        bne @other
@plain: cmp #'!'
        bcc @other
        cmp #127
        bcs @other
        stx keepX
        ldx #BadEnd - Bad - 1
@bad:   cmp Bad,x
        beq @no
        dex
        bpl @bad
        ldx keepX
        jmp @put
@no:    ldx keepX
@other: lda #'_'
@put:   sta BUF,x
        inx
        bne @ch
@end:   txa
        bne :+
        ldx #NoNameEnd - NoName
@none:  dex
        lda NoName,x
        sta BUF,x
        txa
        bne @none
        ldx #NoNameEnd - NoName
:       lda #0
        sta BUF,x
        txa
        sec
        sbc #NAME_MAX
        bcs :+
        lda #0
:       tax
        bne :+
        lda scheme              ; Gopher's type letter, before a name without a folder
        cmp #U_GOPHER
        bne :+
        ldy pathAt
        iny
        cpy keepY
        bne :+
        inx
:       ldy #0
@copy:  lda BUF,x
        sta typed,y
        beq @title
        inx
        iny
        bne @copy
@title: Text QPlace
AskMore:
        ldx #$80
        stx more
        rts

; Where: the place box (`typed` proposed; `message`: its title). place, placeBlock + PB_RESULT;
; `typed` the name; docDrive. A program disk without the box: as proposed.
Where:  lda #0
        ldx entry
        cpx #DL_PLACEDOC
        bne :+
        lda #PB_DRIVES
:       sta placeBlock + PB_FLAGS
        jsr Last                ; where the last one of its kind went
        and placed
        bne :+
        sta place
        beq :++
:       jsr FetchRAM
:       lda placeBlock + PB_FLAGS
        beq @file
        lda place               ; a document: a drive's folder
        beq @drive
        jsr OnDrive
        beq @name
@drive: lda curDrive
        clc
        adc #'a' - 8
        sta place + 1
        lda #'/'
        sta place
        sta place + 2
        lda #0
        sta place + 3
        beq @name
@file:  lda place
        bne @name
        LoadW r1, place         ; the first time: Downloads
        jsr Downloads
@name:  jsr LastPart            ; the name behind the folder
        ldy #0
@n:     lda typed,y
        sta place,x
        beq @block
        inx
        iny
        cpx #PB_SIZE - 1
        bcc @n
        lda #0
        sta place,x
@block: lda #<message
        sta placeBlock + PB_TITLE
        lda #>message
        sta placeBlock + PB_TITLE + 1
        lda #<place
        sta placeBlock + PB_PATH
        lda #>place
        sta placeBlock + PB_PATH + 1
        lda #'P'
        sta placeBlock + PB_MAGIC
        lda #'B'
        sta placeBlock + PB_MAGIC + 1
        LoadW r0, placeBlock
        jsr PlaceBox
        txa
        beq @asked
        lda #PB_CHOSEN
        ldy placeBlock + PB_FLAGS
        beq :+                  ; (Get looks itself)
        LoadW r0, place         ; without the box: nothing is replaced unasked
        jsr There
        lda #PB_CHOSEN
        bcs :+
        ldx #TThereEnd - TThere - 1
@there: lda TThere,x
        sta message,x
        dex
        bpl @there
        lda #PB_NONE
:       sta placeBlock + PB_RESULT
@asked: lda placeBlock + PB_RESULT
        beq :+
        jsr Last
        ora placed
        sta placed
        jsr StashRAM
:       lda place + 1
        and #$0F
        clc
        adc #7
        sta docDrive
        jsr LastPart
        ldy #0
@t:     lda place,x
        sta typed,y
        beq @r
        inx
        iny
        bne @t
@r:     Text message            ; (it stays)
        rts

        PlaceBoxCode

; Last: r0-r3 for `place` and its copy in the REU: files and documents each have their own. A = its bit in `placed`.
Last:   LoadW r0, place
        LoadW r2, PB_SIZE
        lda #0
        sta r1L
        lda #LAST_BANK
        sta r3L
        ldx #>LAST_AT
        ldy #1
        lda placeBlock + PB_FLAGS
        beq :+
        inx
        iny
:       stx r1H
        tya
        rts

; OnDrive: Z set: `place` is on a drive ("/a/...").
OnDrive:
        lda place + 2
        cmp #'/'
        rts

; LastPart: X = the place in `place` behind its last "/".
LastPart:
        ldy #0
        ldx #0
@ch:    lda place,y
        beq @r
        iny
        cmp #'/'
        bne @ch
        tya
        tax
        bne @ch
@r:     rts

; Downloads: r1 = the path of Downloads on the stick with the home folder, "/" at its end (the
; folder made). Y = its length.
Downloads:
        lda r1L
        sta sp
        lda r1H
        sta sp + 1
        LoadW r1, home
        lda #FE_HOME
        jsr FileEngine
        ldy #0
@dev:   lda home,y              ; "/USB0/..."
        sta (sp),y
        iny
        lda home,y
        beq @in
        cmp #'/'
        bne @dev
@in:    ldx #0
; Folder: the folder at Folders + X behind the path sp, Y long, and made.
AddFolder:
@fold:  lda Folders,x
        sta (sp),y
        beq :+
        inx
        iny
        bne @fold
:       sty keepY
        lda sp
        sta r0L
        lda sp + 1
        sta r0H
        lda #0
        sta r2L
        lda #FE_MKDIR           ; (there already: no matter)
        jsr FileEngine
        ldy keepY
        lda #'/'
        sta (sp),y
        iny
        lda #0
        sta (sp),y
        rts

; Get: the file, to where it was said.
Get:    jsr OnDrive
        beq @drive
        ldx #$FF
@p:     inx
        lda place,x
        sta path,x
        bne @p
        lda placeBlock + PB_RESULT
        cmp #PB_REPLACE
        bne @new
        lda #'~'
        sta path,x
        lda #0
        sta path + 1,x
        beq @open
@new:   LoadW r0, path          ; (there after all: only without the box)
        jsr There
        bcs @open
        jsr HttpStop
        Text TThere
        rts
@drive: LoadW r1, path
        jsr Downloads
        ldx #Wait - Folders
        dey
        jsr AddFolder
        ldx #0
@n:     lda typed,x
        sta (sp),y
        beq @room
        inx
        iny
        bne @n
@room:  lda hasLength           ; is there room?
        beq @open
        lda #0
        sta place + 2
        LoadW r0, place
        lda #FE_DF
        jsr FileEngine
        lda #'/'
        sta place + 2
        txa
        bne @open               ; (the copy will tell)
        lda length + 1          ; blocks of 254 bytes: length / 256 + length / 32768 + 2
        asl
        lda length + 2
        rol
        adc #2                  ; (C clear: at most 16 MB)
        adc length + 1
        tax
        lda length + 2
        adc #0
        cmp r1H
        bcc @open
        bne @small
        cpx r1L
        bcc @open
        beq @open
@small: Text QRoom
        jmp AskMore
@open:  LoadW r0, path
        lda #FO_WRITE
        sta r2L
        lda #FE_OPEN
        jsr FileEngine
        cpx #0
        beq :+
        jsr HttpStop
        Text TNot
        rts
:       sta handle
        lda #0
        sta total
        sta total + 1
        sta total + 2
        sta fill
        sta fill + 1
        sta note + 1
        lda #1
        sta loading             ; (Status: "Loading ...")
@take:  lda httpLeft             ; what has come goes behind the rest
        sta r2L
        lda httpLeft + 1
        sta r2H
        ora r2L
        beq @whole
        lda hp
        sta r0L
        lda hp + 1
        sta r0H
        lda fill
        sta r1L
        clc
        adc httpLeft
        sta fill
        lda fill + 1
        pha
        adc httpLeft + 1
        sta fill + 1
        pla
        clc
        adc #>BUF
        sta r1H
        lda total
        clc
        adc httpLeft
        sta total
        lda total + 1
        adc httpLeft + 1
        sta total + 1
        bcc :+
        inc total + 2
:       jsr MoveData
        lda fill + 1
        cmp #>(BUF_SIZE - PIECE)
        bcc @whole
        jsr Flush
        txa
        beq @whole
        jmp @not
@whole: lda hasLength           ; as long as it said it would be?
        beq @read
        jsr Short
        bcs @done
@read:  jsr GetNextChar
        cmp #KEY_STOP
        beq @stop
        lda seconds
        cmp said
        beq :+
        sta said
        jsr Status
:       jsr HttpRead
        cmp #HS_WAIT
        beq @read
        cmp #HS_MORE
        bne :+
        jmp @take
:        cmp #HS_DONE
        bne @short
        lda hasLength           ; the server closed it: was that all?
        beq @done
        jsr Short
        bcs @done
@short: Text TShort
        jmp Away
@stop:  Text TStopped
        jmp Away
@done:  jsr Flush
        txa
        bne @not
        jsr Close
        txa
        bne @not
        jsr Over
        jsr OnDrive
        beq @copy
        lda placeBlock + PB_RESULT
        cmp #PB_REPLACE
        bne @offer
        LoadW r0, place         ; the old one goes, the new one gets its name
        lda #FE_DELETE
        jsr FileEngine
        LoadW r0, path
        LoadW r1, typed
        lda #FE_RENAME
        jsr FileEngine
        txa
        beq @offer
        Text TTilde             ; (never both of them away)
        rts
@offer: jmp Offer
@not:   Text TNot
        jmp Away
@copy:  LoadW r0, path          ; to the drive's folder: the engine makes the name
        jsr LastPart
        lda place,x
        pha
        txa
        pha
        lda #0
        sta place,x
        LoadW r1, place
        lda placeBlock + PB_RESULT      ; (PB_REPLACE: FC_OVERWRITE)
        lsr
        sta r2L
        lda #FE_COPY
        jsr FileEngine
        pla
        tay
        pla
        sta place,y
        txa
        bne @kept
        LoadW r0, path
        lda #FE_DELETE
        jsr FileEngine
        lda docDrive
        clc
        adc #'A' - 8
        sta TLetter
        Text TDrive
        rts
@kept:  Text TNoCopy            ; (no room after all, a name GEOS cannot have ...)
        rts

; Away: what came of it goes; the message A/Y.
Away:   pha
        tya
        pha
        jsr Close
        jsr Over
        LoadW r0, path
        lda #FE_DELETE
        jsr FileEngine
        pla
        tay
        pla
        rts

Close:  ldy handle
        lda #FE_CLOSE
        jmp FileEngine

Over:   lda #0
        sta loading
        jmp HttpStop

; Short: C clear when total < length.
Short:  lda total
        cmp length
        lda total + 1
        sbc length + 1
        lda total + 2
        sbc length + 2
        rts

; Flush: BUF written. X = 0 or the error.
Flush:  lda fill
        sta r2L
        lda fill + 1
        sta r2H
        ora r2L
        tax
        beq @r
        LoadW r1, BUF
        lda #0
        sta fill
        sta fill + 1
        ldy handle
        lda #FE_WRITE
        jmp FileEngine
@r:     rts

; There: C clear when the path r0 is there.
There:  LoadW r1, info
        lda #0
        sta r2L
        sta r2H
        lda #FE_STAT
        jsr FileEngine
        cpx #1
        rts

; Offer: a disk image on the stick: may it be mounted? On the first drive letter without one.
Offer:  ldx #$FF                ; its last four letters
@end:   inx
        lda typed,x
        bne @end
        cpx #5
        bcc @saved
        ldy #0
@ext:   sty keepY
        stx keepX
        lda #4
        sta count
@ch:    lda typed - 4,x
        cmp #'A'
        bcc :+
        cmp #'Z' + 1
        bcs :+
        ora #$20
:       cmp Images,y
        bne @next
        inx
        iny
        dec count
        bne @ch
        jsr Free
        bcs @none
        txa
        clc
        adc #'A' - 8
        sta QMountOn
        inc more
        Text QMount
        rts
@next:  ldx keepX
        lda keepY
        clc
        adc #4
        tay
        cpy #ImagesEnd - Images
        bcc @ext
@saved: Text TSaved
        rts
@none:  Text TNoLetter
        rts

; Free: X = the first drive (8-11) with nothing on it. C set: none.
Free:   ldx #8
@one:   lda driveType - 8,x
        beq @is
        inx
        cpx #12
        bcc @one
        rts
@is:    clc
        rts

Mount:  jsr Free
        bcs @not
        txa
        adc #'a' - 8
        sta MountOn + 1
        and #$DF
        sta TMountOn
        LoadW r0, MountOn
        LoadW r1, place
        lda #FE_MOUNT
        jsr FileEngine
        txa
        bne @not
        Text TMounted
        rts
@not:   Text TNoMount
        rts

handle:         .byte 0
fill:           .word 0
keepX:          .byte 0
keepY:          .byte 0
count:          .byte 0
Bad:            .byte ":*,=;", $22, $5C
BadEnd:
NoName:         .byte "download"
NoNameEnd:
Folders:        .byte "/Downloads", 0
Wait:           .byte "/for a drive", 0
MountOn:        .byte "/a", 0
Images:         .byte ".d64.d71.d81.dnp"
ImagesEnd:
QPlace:         .byte "Save the file as", 0
QRoom:          .byte "No room there: save it as", 0
QMount:         .byte "Saved. Mount it on drive "
QMountOn:       .byte "A?", 0
TSaved:         .byte "The file is saved.", 0
TDrive:         .byte "Saved on drive "
TLetter:        .byte "A.", 0
TNoCopy:        .byte "Not on the drive: it is in Downloads, for a drive.", 0
TNoLetter:      .byte "The file is saved. No drive letter is free to mount it.", 0
TMounted:       .byte "Mounted on drive "
TMountOn:       .byte "A.", 0
TNoMount:       .byte "The file is saved, but could not be mounted.", 0
TDropped:       .byte "The file is not saved.", 0
TThere:         .byte "Not saved: that name is there already.", 0
TThereEnd:
TStopped:       .byte "Stopped: the file is not saved.", 0
TShort:         .byte "Not saved: the file did not come whole.", 0
TTilde:         .byte "Saved, with a ~ behind its name: rename it.", 0
TNot:           .byte "Not saved: the stick is full or cannot be written.", 0
        .res MESSAGE_MAX        ; (Overlay copies that many)
        .assert * <= path, lderror, "down.s: too long"
