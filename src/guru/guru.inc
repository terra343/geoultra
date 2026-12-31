; GUru: what its modules share (docs/design/GURU.md). Own code.

        .include "net.inc"

COLS            = 40            ; the PETSCII screen (pet.s cols: 80 on the C128's)
COLS_MAX        = 80
ROWS            = 25
C128_KIND       = $C013         ; bit 7: a C128
MMU_CONFIG      = $FF00
CPU_PORT        = $01
RAM_IO          = $35
HOST_MAX        = NET_HOST_MAX  ; a board's address, with its 0
NAME_MAX        = 32            ; and its name

.macro LoadW to, value
        lda #<(value)
        sta to
        lda #>(value)
        sta to + 1
.endmacro
