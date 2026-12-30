; GUru: what its modules share (docs/design/GURU.md). Own code.

COLS            = 40            ; the PETSCII screen
ROWS            = 25
C128_KIND       = $C013         ; bit 7: a C128
MMU_CONFIG      = $FF00
CPU_PORT        = $01
RAM_IO          = $35
HOST_MAX        = 64            ; a board's address, with its 0
NAME_MAX        = 32            ; and its name

.enum                           ; TcpRead's answers
        TS_MORE                 ; `left` bytes at hp
        TS_WAIT                 ; none now
        TS_DONE                 ; the board hung up
        TS_ERROR                ; X = why
.endenum

.macro LoadW to, value
        lda #<(value)
        sta to
        lda #>(value)
        sta to + 1
.endmacro
