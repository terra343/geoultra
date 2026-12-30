; GUlliver: a page as read.s leaves it for the layout (docs/design/GULLIVER.md,
; "The page as read"): text in the fonts' codes from $20 on, and these, some
; with a byte after them. tests/gulliver/webread.py has the same numbers.
DOC_END         = 0
DOC_BREAK       = 1             ; a new line
DOC_PARA        = 2             ; a new paragraph
DOC_HEAD        = 3             ; a heading; its level 1-6
DOC_HEADEND     = 4
DOC_BOLD        = 5
DOC_BOLDEND     = 6
DOC_ITALIC      = 7
DOC_ITALICEND   = 8
DOC_RULE        = 9
DOC_ITEM        = 10            ; a list's item; its depth 0-7
DOC_PRE         = 11            ; text as it stands: DOC_BREAK is each line's end
DOC_PREEND      = 12
DOC_LINK        = 13            ; the next address of the links begins here
DOC_LINKEND     = 14

URL_MAX         = 254           ; a longer address is no link
TITLE_MAX       = 63

; A line as lay.s makes it (LINE_LEN bytes, `line`); tests/gulliver/weblay.py has
; the same.
LN_POS          = 0             ; its first byte in the page's stream (24 bits)
LN_STYLE        = 3             ; LS_* there, and what it is
LN_LINK         = 4             ; links begun before it (with LS_LINK the last goes on)
LN_X            = 6             ; its indent
LN_COUNT        = 7             ; its bytes, codes with them
LINE_LEN        = 8

LS_BOLD         = $01
LS_ITALIC       = $02
LS_HEAD         = $04
LS_PRE          = $08
LS_LINK         = $10
LS_BLANK        = $20           ; an empty line (no bytes)
LS_RULE         = $40           ; a rule across the page (no bytes)
LS_ITEM         = $80           ; a list's bullet stands before it
LS_PICTURE      = LS_BLANK | LS_RULE    ; a row of a picture, that of LN_LINK's last link; LN_X
                                ; is the row (no bytes)
