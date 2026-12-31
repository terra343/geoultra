; GeoUltra Desktop: the input driver's box (overlay 7; C= I, as in GEOS
; 2.0's deskTop; docs/design/DRIVERS.md): the kernal's three drivers and
; the files of GEOULTRA/drivers (NAME.gud) as a menu, the one in use with
; a "*"; a click, or the cursor keys and RETURN, takes one at once
; (FE_INPUT). The core then writes SETTINGS.INI's input=. Own code.

        .include "geos.inc"
        .include "desktop.inc"
        .include "texts.inc"

        .import FileEngine, Dialog, text
        .import PlaceAt, Run, Close, x0, tmpY, base, nItems, bufSave, boxAt : absolute
        .export Ov_InputBox, InputText

FILES_MAX       = 7             ; (ten items: 142 lines)
LONG_MAX        = 60            ; (engine.inc FE_LONG_MAX)
FN_LEN          = 16            ; a file's name and its zero
FILE            = (text + 255) & $FF00  ; a path, then a driver's file
FILE_MAX        = 1024
NAMES           = FILE + FILE_MAX       ; FN_LEN each
ENTRY           = NAMES + FILES_MAX * FN_LEN
ENTRY_INFO      = ENTRY + LONG_MAX + 1
KEPT            = ENTRY_INFO + INFO_LEN ; the name of the one in use
        .assert KEPT + 16 <= text + TEXT_MAX, error, "inputbox.s: text"
BOX_AT          = $81           ; ctxmenu.s base: this box's items
BOX_X           = 104
BOX_Y           = 40

        .segment "OV7"
        .scope InputBoxScope

; InputBox: C clear: a driver taken, its name for SETTINGS.INI at r1
; (DISK_PATH, in the core's memory). C set: none, or it was refused (a
; dialogue said so). Destroys A, X, Y, r0-r11, text.
InputBox:
        jsr List
        lda #INPUT_ASK          ; the one in use
        sta r2L
        lda #<KEPT
        sta r0L
        lda #>KEPT
        sta r0H
        lda #FE_INPUT
        jsr FileEngine
        lda r2L
        sta now
        lda dispBufferOn
        sta bufSave
        lda #ST_WR_FORE
        sta dispBufferOn
        lda #BOX_X
        sta x0
        lda #BOX_Y
        sta tmpY
        lda #BOX_AT
        sta base
        lda nFiles
        clc
        adc #INPUT_OWN
        sta nItems
        jsr PlaceAt
        jsr Run
        jsr Close               ; (A: the item, kept)
        cmp #$FF
        beq @none
        sta choice
        jsr Value
        lda choice
        cmp #INPUT_OWN
        bcc @take
        jsr ReadIt
        bcs @bad
        lda r2L                 ; its bytes, how many
        sta r1L
        lda r2H
        sta r1H
        lda #<FILE
        sta r0L
        lda #>FILE
        sta r0H
        lda #INPUT_FILE
@take:  sta r2L
        lda #FE_INPUT
        jsr FileEngine
        txa
        bne @err
        lda #<DISK_PATH
        sta r1L
        lda #>DISK_PATH
        sta r1H
        clc
        rts
@err:   cpx #DEV_NOT_FOUND
        bne @bad
        lda #<AbsentDlg
        ldx #>AbsentDlg
        bne @dlg                ; (always)
@bad:   lda #<RefusedDlg
        ldx #>RefusedDlg
@dlg:   sta r0L
        stx r0H
        jsr Dialog
@none:  sec
        rts

; Value: DISK_PATH = item choice's name in SETTINGS.INI.
Value:  lda choice
        sec
        sbc #INPUT_OWN
        bcs @file
        ldx choice
        ldy OwnAt,x
        ldx #0
:       lda Own,y
        sta DISK_PATH,x
        beq @end
        iny
        inx
        bne :-
@file:  jsr NameAt
        ldy #FN_LEN - 1
:       lda (r0),y
        sta DISK_PATH,y
        dey
        bpl :-
@end:   rts

; NameAt: r0 = file A's name.
NameAt: ldx #>NAMES
        stx r0H
        asl a
        asl a
        asl a
        asl a
        sta r0L
        rts
        .assert <NAMES = 0 && FN_LEN = 16 && FILES_MAX <= 16, error, "NameAt"

; ReadIt: the file DISK_PATH names read into FILE, r2 its length; C set:
; it cannot be read.
ReadIt: lda #>FILE
        jsr Home
        bcs @end
        ldx #Folder - Names
        jsr Add
        lda #'/'
        sta (r0),y
        iny
        ldx #0
:       lda DISK_PATH,x
        beq :+
        sta (r0),y
        iny
        inx
        bne :-
:       ldx #Ext - Names
        jsr Add
        lda #>FILE
        ldx #>FILE_MAX
        jmp ReadFile
@end:   rts

; List: nFiles, NAMES: the drivers' files in the home folder.
List:   lda #0
        sta nFiles
        lda #>FILE
        jsr Home
        bcs @end
        ldx #Folder - Names
        jsr Add
        lda #FE_OPENDIR
        jsr FileEngine
        sta handle
        txa
        bne @end
@read:  lda nFiles
        cmp #FILES_MAX
        bcs @close
        lda #<ENTRY_INFO
        sta r1L
        lda #>ENTRY_INFO
        sta r1H
        lda #<ENTRY
        sta r2L
        lda #>ENTRY
        sta r2H
        lda #0
        sta r3L
        sta r3H
        lda #FE_READDIR
        ldy handle
        jsr FileEngine
        txa
        bne @close
        jsr Named
        bcs @read
        lda nFiles
        jsr NameAt
        ldy #FN_LEN - 1
@c:     lda ENTRY,y
        sta (r0),y
        dey
        bpl @c
        inc nFiles
        bne @read               ; (always)
@close: lda #FE_CLOSE
        ldy handle
        jmp FileEngine
@end:   rts

; Named: C clear when ENTRY is "Name.gud", starting with a letter, with a
; name that fits: the ".gud" cut off.
Named:  lda ENTRY
        cmp #'A'
        bcc @no
        ldy #$FF
@e:     iny
        lda ENTRY,y
        bne @e
        cpy #5
        bcc @no
        cpy #FN_LEN + 4
        bcs @no
        ldx #3
@x:     dey
        lda ENTRY,y
        ora #$20                ; (the "." has the bit)
        cmp Ext,x
        bne @no
        dex
        bpl @x
        lda #0
        sta ENTRY,y
        clc
        rts
@no:    sec
        rts

; InputText (ctxmenu.s ItemText, r1H and r11 set): item boxAt's text,
; "*" before the one in use.
InputText:
        jsr InUse
        bcs :+
        lda #'*'
        jsr PutChar
:       lda x0
        clc
        adc #14
        sta r11L
        lda boxAt
        cmp #INPUT_OWN
        bcs @file
        adc #<(TX_BASE + T_IN_1351)     ; (C clear)
        sta r0L
        lda #>(TX_BASE + T_IN_1351)
        sta r0H
        jmp PutString
@file:  sbc #INPUT_OWN          ; (C set)
        jsr NameAt
        jmp PutString
        .assert T_IN_NEOS = T_IN_1351 + 2 && >T_IN_NEOS = >T_IN_1351, error, "inputbox.s: the three texts in a row"

; InUse: C clear when item boxAt is the driver in use; a file: when the
; name in its descriptor is the file's (docs/design/DRIVERS.md asks so).
InUse:  lda boxAt
        cmp now
        beq @yes
        cmp #INPUT_OWN
        bcc @no
        sbc #INPUT_OWN
        ldx now
        cpx #INPUT_FILE
        bne @no
        jsr NameAt
        ldy #0
@c:     lda (r0),y              ; (up to its zero)
        cmp KEPT,y
        bne @no
        iny
        cmp #0
        bne @c
@yes:   clc
        rts
@no:    sec
        rts

        .include "../kernal/homefile.inc"

Names:
IniName:
Folder:         .byte "drivers", 0
Ext:            .byte ".gud", 0
OwnAt:          .byte Own1351 - Own, OwnJoy - Own, OwnNeos - Own
Own:
Own1351:        .byte "1351", 0
OwnJoy:         .byte "joystick", 0
OwnNeos:        .byte "neos", 0

AbsentDlg:      .byte DEF_DB_POS | 1
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_1_Y + 6
                .word TX_BASE + T_IN_ABSENT_1
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_2_Y + 6
                .word TX_BASE + T_IN_ABSENT_2
                .byte OK, DBI_X_2, DBI_Y_2
                .byte 0
RefusedDlg:     .byte DEF_DB_POS | 1
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_1_Y + 6
                .word TX_BASE + T_IN_REFUSED_1
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_2_Y + 6
                .word TX_BASE + T_IN_REFUSED_2
                .byte OK, DBI_X_2, DBI_Y_2
                .byte 0

nFiles:         .byte 0
choice:         .byte 0
now:            .byte 0
handle:         .byte 0
error:          .byte 0
        .endscope
Ov_InputBox = InputBoxScope::InputBox
InputText   = InputBoxScope::InputText
