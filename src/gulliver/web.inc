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
.endenum

HE_ADDRESS      = 1             ; no address that can be fetched
HE_NOT_HTTP     = 2             ; the answer is none
; (other errors: the file engine's, FE_ULTIMATE with r4)

COPY_IT         = $FF           ; `entry` for copy.s (marks.s Overlay); a document's (save.s):
DOC_PREP        = $FE
DOC_NEXT        = $FD
DOC_WRITE       = $FC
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
MENU_X          = 84            ; the menu bar's right and lower edge (Menu)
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
