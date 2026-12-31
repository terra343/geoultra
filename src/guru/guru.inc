; GUru: what its modules share (docs/design/GURU.md). Own code.

        .include "net.inc"

COLS            = 40            ; the PETSCII screen (pet.s cols: 80 on the C128's)
COLS_MAX        = 80
ROWS            = 25
C128_KIND       = $C013         ; bit 7: a C128
MMU_CONFIG      = $FF00
CPU_PORT        = $01
RAM_IO          = $35
guMouse2        = $C0E6         ; GeoUltra's: bit 6: the right mouse button was pressed
HOST_MAX        = NET_HOST_MAX  ; a board's address, with its 0
NAME_MAX        = 32            ; and its name
GROUP_MAX       = 16            ; its group, as GUlliver has it
TYPED_MAX       = HOST_MAX - 2  ; what can be typed

; The program's own banks of the REU: 0 is the place box's.
LOG_BANK        = 1             ; the session's text, 64 KB (log.s)
PART_BANK       = 2             ; far.s: the parts; from KEPT_AT on the screen's tables while look.s shows
KEPT_AT         = $8000         ; what has gone by
PART_AT         = $4600         ; where a part runs (guru.cfg)

; The background screen: $6000-$6FFF one buffer for whoever needs it (the address book's text, a
; file, a scrap, the pasted text), nobody's from one call to the next but for a file and the pasted
; text; $7000 the characters; from here on the line of the address book at hand.
FIELDS          = $7800
FOLDERS         = $7B00         ; and the list's folders (list.s)

; What a board sends: BoardRead's `kind`, "/ansi" or "/80" behind its address.
K_AUTO          = 0             ; PETSCII, and ANSI when it shows that
K_ANSI          = 1
K_WIDE          = 2             ; PETSCII in 80 columns, on a screen that has them

.enum                           ; state
        S_LIST                  ; our page with the boards
        S_ASK                   ; something is typed
        S_LIVE                  ; connected
        S_END                   ; something to read, then the list
        S_EDIT                  ; a board's entry
        S_SURE                  ; "Remove it?"
        S_BOOKS                 ; the address books (books.s)
        S_LOOK                  ; what has gone by, over the board's screen
.endenum

.enum                           ; asking (list.s): what is typed
        A_CALL                  ; an address, to be called
        A_NEW                   ; one for the list
        A_NAME                  ; the marked entry's name, address, group
        A_ADDRESS
        A_GROUP
        A_BOOK                  ; a new address book's name; one with our boards
        A_BOOKS
.endenum

; Everything a menu can do (guru.s Do): the right button's menus and list.s.
.enum
        DO_CALL                 ; the list's (list.s ListDo, in its order)
        DO_EDIT
        DO_REMOVE
        DO_UP
        DO_DOWN
        DO_NEW
        DO_ASK
        DO_BOOKS
        DO_COPY
        DO_PASTE
        DO_LOOK
        DO_SAVE
        DO_XMODEM
        DO_PUNTER
        DO_HANG
        DO_WEB
        DO_ADDRESS
        DO_LEAVE
        DO_COUNT
.endenum

.macro LoadA value              ; A/Y = an address
        lda #<(value)
        ldy #>(value)
.endmacro
.macro Tell text
        LoadA text
        jsr Print
.endmacro

.macro LoadW to, value
        lda #<(value)
        sta to
        lda #>(value)
        sta to + 1
.endmacro
BOARDS_MAX      = 45
