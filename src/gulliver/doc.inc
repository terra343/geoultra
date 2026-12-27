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
