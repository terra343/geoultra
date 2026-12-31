; The connection of GUlliver and GUru (src/net/tcp.s). Own code.

NET_HOST_MAX    = 64            ; a name's room, with its 0
.enum                           ; TcpRead's answers (web.inc's HS_* begin the same)
        TS_WAIT                 ; nothing came: try again a frame later
        TS_MORE                 ; `tcpLeft` bytes at hp
        TS_DONE                 ; the other side closed it
        TS_REST
        TS_ERROR                ; X = why
.endenum

; GUlliver starts GUru (GetFile) with an address: "GUru", then "telnet://NAME:PORT" and a 0, in
; memory that the start of a program leaves alone. At DIAL_BACK the page that it was on (empty: too
; long an address). GUru, when it is left, starts GUlliver the same way with "GUll": the page still
; stands there.
DIAL_AT         = $7E00
DIAL_MAX        = 96
DIAL_BACK       = $7E60
DIAL_BACK_MAX   = 160
        .assert DIAL_AT + DIAL_MAX <= DIAL_BACK, error, "net.inc: DIAL_BACK"
