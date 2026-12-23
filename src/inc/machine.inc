; The machine a source is assembled for: MACHINE = 64 or 128 (ca65 -D
; MACHINE=128; 64 without it, so the programs that share these includes
; need nothing). docs/design/C128.md "The MACHINE switch".
;
; Two marks for what differs, both easy to grep:
;   .if MACHINE = 64 / .else / .endif   code or values of one machine
;                                       (::MACHINE inside a .scope)
;   PORT128 "what"                      a place that does not fit the
;                                       C128 yet: no bytes; with MACHINE =
;                                       128 a warning. `make port128` lists
;                                       them: the work list of the port.
.ifndef MACHINE_INC
MACHINE_INC     = 1
.ifndef MACHINE
MACHINE         = 64
.endif
        .assert MACHINE = 64 || MACHINE = 128, error, "MACHINE must be 64 or 128"

.macro  PORT128 what
    .if ::MACHINE = 128
        .warning .concat("port: ", what)
    .endif
.endmacro
.endif
