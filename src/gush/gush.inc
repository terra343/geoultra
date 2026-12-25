; gush (docs/design/GUSH.md): constants shared by its sources.

; 80 columns (COLS80 = 1; console80.inc): 8-pixel cells on 640 pixels, and the
; last row for the function keys.
.ifndef COLS80
COLS80          = 0
.endif
; The C128's gush (SCREENS = 1: build/gush128) is one program for both widths:
; console.s is assembled twice, as the screen parts SCR40 and SCR80 (records 6
; and 7), of which screen.s loads one at SCREEN. Everything else is there once
; and must not use the constants from COLS to STATUS_PATH as numbers: Wide
; below takes them from the part (scCols ...).
.ifndef SCREENS
SCREENS         = 0
.endif
SCREEN          = $4500         ; (gush128.cfg: to $4FFF)
KEYLINE         = COLS80 .or SCREENS    ; a line of function keys, or maybe
.if COLS80
COLS            = 80
CELL_W          = 8
ROWS_TEXT       = 23            ; rows 1-23 text, 24 the function keys
STATUS_PATH     = 48            ; (then the date and the time)
.else
COLS            = 53            ; the console: 6-pixel cells on 320 pixels
CELL_W          = 6
ROWS_TEXT       = 24            ; rows 1-24 text
STATUS_PATH     = 37
.endif
ROWS            = 25            ; row 0 the status line
ROWS_LAST       = ROWS_TEXT     ; (the text's last row)
STATUS_FROM     = 6             ; the status line: "gush", the path from
                                ; column 6 (STATUS_PATH at most), the time,
CLOSE_COL       = COLS - 2      ; the close "x" (a click there: exit; the
                                ; user, 2026-11-13)

; Wide OP, NUMBER, NAME: OP #NUMBER, in the C128's shared code OP NAME (a byte
; of the screen part's table, exported by screen.s).
.macro Wide op, number, name
.if SCREENS
        .import name
        op name
.else
        op #number
.endif
.endmacro

LEVELS          = 5             ; a typed line and four scripts (script.s)
LINE_MAX        = 254           ; an input line, without its zero
ARGS_MAX        = 32            ; words of a command line (after * and ?)
ARGBUF_SIZE     = 1024          ; their bytes

hour            = $8519         ; GEOS's clock (year at $8516)
GU_SAFE         = $C0FE         ; the kernal's guSafe (info.s): the shell's bits
        .include "shell.inc"
GU_HOURS        = $C0F0         ; the kernal's guHours (info.s): 0 21:42, $80 9:42 pm
minutes         = $851A

; Keys (keyData): geos.inc has them (DEL is KEY_DELETE, cursor left
; KEY_LEFT), and CR.

; The file engine (docs/design/FILE_ENGINE.md): entry 6 of GeoUltra's extension
; jump table, whose address is at guExtTable (gush.s, FileEngine); its
; functions and errors.
guExtTable      = $C0E4
FE_ENTRY        = 30            ; (the entry's offset in the table)
FE_STAT         = 1
FE_OPENDIR      = 2
FE_READDIR      = 3
FE_CLOSE        = 4
FE_COPY         = 5
FE_MOVE         = 6
FE_DELETE       = 7
FE_MKDIR        = 8
FE_RMDIR        = 9
FE_RMHIDDEN     = 43            ; (engine.inc: FE_RMDIR with hidden files, #53)
FE_RESIZE       = 44            ; (engine.inc: a native drive at another size)
FE_HIDDEN       = $54           ; (engine.inc: the folder holds hidden files)
FE_RENAME       = 10
FE_CD           = 11
FE_PWD          = 12
FE_OPEN         = 13
FE_READ         = 14
FE_WRITE        = 15
FE_DF           = 16
FE_MOUNT        = 17
FE_UMOUNT       = 18
FE_SELECT       = 21
FE_MOUNTINFO    = 23
FE_MKIMG        = 24
FE_REBOOT       = 28
FE_RUNSYS       = 22
FE_RUNDOC       = 35            ; (an application on E with a document)
FE_NOT_SUPPORTED = $4E          ; (engine.inc)
FE_UCI          = 30
FE_KEYS         = 38            ; the keyboard: English or the setting's (engine.inc, locale.s)
FE_DRVSWAP      = 34            ; drive B and r0L swapped; 0: back (drvswap.s)
FE_DOCFOLD      = 42            ; the document's folder for the next start (docfold.s)
FE_VALIDATE     = 39            ; a disk checked, its BAM made anew (engine.inc, enginevalid.s)

; Redirection markers: Parse makes an unquoted >, >> or < a word of one
; of these bytes (redir.s)
ALIAS_MARK      = $01           ; the first byte of an alias's name in the
ALIAS_BUSY      = $02           ; table of variables (alias.s); being replaced
NAME_SLASH      = $1F           ; a "/" of a name in a path (engine.inc; #26):
                                ; typed as \/, made by globbing and completion
REDIR_OUT       = 1
REDIR_ADD       = 2
REDIR_IN        = 3
GLOB_MARK       = 4             ; a pattern with many matches, left as one word
                                ; for cp, mv and rm (parse.s Expand, globs.s)

DOC_NONE        = 0             ; docrun.s DocFind: no document,
DOC_SAID        = $7F           ; or no program for it (said)
IS_SCRIPT       = $F2           ; prog.s: a plain file, a script (no error)
IS_MODULE       = $F1           ; prog.s: an external command (module.s)
IS_PRG          = $F3           ; prog.s: a PRG on a GEOS drive (run in BASIC)
ERR_MODULE      = $F0           ; not a gush command (or for a newer gush)
ERR_URL         = $EF           ; wget: not an http:// URL, or too long
ERR_HTTP        = $EE           ; wget: the answer ended in its headers
ERR_TIMEOUT     = $ED           ; wget: no answer in time

; gush's own errors (cmds.s ErrCodes, ErrTexts)
ERR_DEEP        = $F3           ; scripts nested too deep
ERR_ONE_REDIR   = $F4           ; a second output redirection (a script's)
ERR_LONG        = $F5           ; a script longer than its REU area
ERR_NO_SERVER   = $F6           ; no NTP server given or set
ERR_CLOCK       = $F7           ; the Ultimate's clock may not be set
ERR_NO_TURBO    = $F8           ; no turbo registers
ERR_WORDS       = $F9           ; the wrong words for the command
ERR_OWN_DRIVE   = $FA           ; the drive gush runs from
ERR_NO_ROOM     = $FB           ; no room in the REU
ERR_TRACKS      = $EC           ; resize: no DNP, or a size it cannot have

; The file engine's info block (FE_STAT, FE_READDIR; FILE_ENGINE.md):
FI_KIND         = 0             ; the kind (K_*)
FI_CBM          = 1             ; the CBM file type
FI_STRUCT       = 2             ; the GEOS structure (1: VLIR)
FI_GTYPE        = 3             ; the GEOS file type
FI_SIZE         = 4             ; blocks (Ultimate: bytes), 32 bits
FI_DATE         = 8
K_ROOT          = 0             ; "/"
K_DRIVE         = 1
K_FOLDER        = 2
K_GEOS          = 3             ; a GEOS file
K_CBM           = 4             ; a plain CBM file
K_UFILE         = 5             ; a file on the Ultimate
K_UDIR          = 6             ; a folder on the Ultimate
FO_READ         = 0             ; FE_OPEN's modes
FO_WRITE        = 1
FO_APPEND       = 2
APPL_DATA       = 7             ; (GEOS file type: a module, prog.s)

; The transient area (ovl.s): the overlays and external commands.
TRANS           = $5000
TRANS_SIZE      = $1000

; GeoUltra's texts (lang/texts.txt, the SH_ ones; docs/design/LOCALISATION.md
; and text.s): a text's number as an address (TX_BASE + T_NAME) is taken by
; Print and Say, and by Phrase for one with %1-%3.
        .include "texts.inc"
guText          = $C0EB         ; the kernal's info block: GetText
guLang          = $C0ED         ; and the bank of the language in use
REU_TEXTS_EN    = 12            ; (reumap.inc REU_TEXTS)

.macro ldtext name              ; A/Y = that text, for Print, Say, Phrase
        lda #<(TX_BASE + name)
        ldy #>(TX_BASE + name)
.endmacro
