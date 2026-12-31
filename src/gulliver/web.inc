; GUlliver: what url.s, http.s and body.s share.
.macro LoadW at, value
        lda #<(value)
        sta at
        lda #>(value)
        sta at + 1
.endmacro
.macro IncW at                  ; (in the zero page; no label, so that "@" ones go on)
        inc at
        bne *+4
        inc at + 1
.endmacro

URL_SIZE        = 255           ; an address with its 0
HOST_SIZE       = 64
GATE_SIZE       = 80            ; `gate`

.enum                           ; the schemes (url.s Schemes)
        U_HTTP
        U_HTTPS
        U_GOPHER
        U_TELNET
        U_OTHER                 ; "mailto:", "javascript:" ...
.endenum

.enum                           ; HttpStep's answers
        HS_WAIT                 ; nothing came: try again a frame later
        HS_MORE                 ; some came
        HS_DONE
        HS_REDIRECT             ; `location` has where to
        HS_ERROR                ; X = why
        HS_FILE                 ; a file begins (HttpRead gives the rest, down.s)
.endenum

HE_ADDRESS      = 1             ; no address that can be fetched
HE_NOT_HTTP     = 2             ; the answer is none
; (other errors: the file engine's, FE_ULTIMATE with r4)

CD_COUNT        = 18            ; what the right button's menus do (ctx.s; gulliver.s CtxDoes)
.enum
        CD_BACK = 1
        CD_FORWARD
        CD_RELOAD
        CD_KEEP                 ; the page: a favourite, its address, all copied, saved
        CD_ADDRESS
        CD_ALL
        CD_SAVE
        CD_OPEN                 ; a link: opened, what it leads to saved, a favourite, its address
        CD_SHOW                 ; (a picture's)
        CD_GET
        CD_KEEPIT
        CD_COPYIT
        CD_COPY                 ; what is selected
        CD_ORIGINAL             ; a picture as the site has it
        CD_FIND
        CD_PASTE
        CD_SAVEIT
        CD_PAINT
.endenum
COPY_IT         = $FF           ; `entry` for copy.s (marks.s Overlay); a document's (save.s):
DOC_PREP        = $FE
DOC_WRITE       = $FD           ; (one less than DOC_PREP: gulliver.s SaveIt)
COPY_LINK       = $FC           ; url's address to the clipboard; without it, as text for other use:
COPY_WORDS      = $FB           ; what is selected in `typed`
COPY_NAME       = $FA           ; the link picLink's words in `typed` (selFrom: a place in it)
COPY_PASTE      = $F9           ; the clipboard's text in textBuf, as an address
PAINT_PREP      = $F8           ; a picture for geoPaint: paint.s
PAINT_WRITE     = $F7
COPY_FIRST      = $F7
guMouse2        = $C0E6         ; bit 6: the right mouse button was pressed (info.s)
CTX_MENU        = $D0           ; `entry` for ctx.s: which menu and where (ctxRect); the menu itself
CTX_OPEN        = $D1
DL_PREP         = $F0           ; `entry` for down.s: the file's name, the place box (for a file, for a
DL_PLACE        = $F1           ; document), the file fetched, the image mounted or not, nothing saved
DL_PLACEDOC     = $F2
DL_GET          = $F3
DL_MOUNT        = $F4
DL_KEPT         = $F5
DL_DROP         = $F6
DL_DIAL         = $EF           ; url is a board's: GUru started with it
OWN_TOP         = 12            ; `entry` for marks.s: a page of our own, above and under the favourites
OWN_END         = 15
FAV_ADD         = $80           ; for favs.s: the page kept, what a link asks, what it does, the menu's
FAV_ASK         = $83
FAV_DO          = $86
FAV_OPEN        = $89
FAV_LINK        = $8C           ; url's address, `typed` its name
FAV_PAGE        = $A0           ; for favpage.s
START_PAGE      = $C0           ; for startpage.s: the start page's links; FAV_ASK and FAV_DO for them
START_ASK       = FAV_ASK + $40
START_DO        = FAV_DO + $40
BOOK_FIRST      = $E0           ; for bookpage.s: the standard address book at the first start, the
BOOK_PAGE       = $E1           ; page with the books, what its links do
BOOK_DO         = $E2
BOARDS_AT       = $7200         ; the standard book's boards in TEXT_BANK, between records 2 and 3
GROUP_MAX       = 16            ; a group's letters
FAV_PICKS       = 6             ; favourites in the menu and on the start page
FAV_NAME        = 20            ; a name's letters in the menu with its 0
FAVS_MAX        = 99            ; the most there can be (two digits)
favL            = $8000         ; where they are in the file's text (marks.s Index; diskBlkBuf: until
favH            = favL + FAVS_MAX       ; the next disk access)
VALUE_MAX       = 200           ; IniSet's longest value
TYPED_MAX       = 60            ; the one-line box's
ICON_COUNT      = 11            ; the start page's and the Gopher menus' icons (starticons.inc)
ICON_MENUS      = 6             ; the first of these: file, menu, text, search, web
ICONS_W         = 8             ; the buttons (icons.inc): cards, dot lines, bytes
ICONS_H         = 13
ICONS_SIZE      = ICONS_W * ICONS_H + 2
PIC_BANK        = 7             ; the pictures' (pics.s)
LOGO_W          = 21            ; GUlliver's logo (logo.inc): bytes a line, twice that in 80 columns
LOGO_R          = 3             ; rows of text
TEXT_BANK       = 6             ; the REU bank of GUlliver's own pages and of marks.s
ROWS            = 15            ; lines of a page on the screen
TOP_Y           = 33            ; its first dot
TOOL_Y          = 16            ; the buttons and the address
BAR_Y           = 31            ; the scroll bar: its first and last dot, an arrow's box
BAR_END         = 184
ARROW_H         = 9
MENU_X          = 138           ; the menu bar's right and lower edge (Menu)
MENU_Y          = 14
STATUS_Y        = 186           ; the status line's

.enum                           ; what the page is (http.s, from its type)
        K_HTML
        K_TEXT
        K_JSON
        K_OTHER                 ; a file: to download
        K_GOPHER                ; a menu of Gopher's
.endenum

; whose gateway is in use (marks.s gateKind)
GATE_FROG       = 0
GATE_COMPANION  = 1             ; written by the Companion on the PC
GATE_OWN        = 2             ; typed
