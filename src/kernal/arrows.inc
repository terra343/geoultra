; The arrows (own design): the top, a page up, up, down, a page down, the
; end; six parts of 10 px in 64 x 12 (the user, 2026-12-16: page keys as
; in Spike Dethman's geoPack), compacted: two runs of 48 bytes.
arrowPic:
        .byte $B0
        .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $F8, $80, $20, $08, $02
        .byte $00, $80, $20, $08, $BF, $A1, $08, $02, $38, $BF, $A3, $88
        .byte $80, $23, $88, $42, $38, $9F, $23, $88, $84, $27, $C8, $E2
        .byte $38, $8E, $2F, $E8, $8E, $2F, $E9, $F2, $FE, $84, $27, $C8
        .byte $B0
        .byte $9F, $21, $0B, $FA, $7C, $BF, $A3, $88, $BF, $A3, $88, $E2
        .byte $38, $9F, $21, $08, $8E, $27, $C8, $E2, $10, $8E, $20, $08
        .byte $8E, $2F, $E8, $E2, $00, $84, $2F, $E8, $80, $20, $08, $02
        .byte $00, $80, $20, $08, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $F8
        .assert * - arrowPic = 98, error, "arrowPic: 98 bytes"
