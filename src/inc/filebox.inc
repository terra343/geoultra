; Programs' file boxes (DBGETFILES): the list in the REU (issue #62;
; docs/design/FILEBOX.md). Shared by dialog.s (the resident part) and
; filebox.s (modules 152-155).
.ifndef GF_BANK
GF_BANK         = 17            ; REU bank 17, from $0000: the entries
GF_ELEN         = 32            ; an entry
GF_CAP          = 1700          ; entries at most (1800 until the taller
                                ; box's strip took room, 2026-12-16)
OWN_SEARCH      = $80           ; gfType: gfCls is the program's search routine (Wheels mode, module 193)
GF_IDX          = GF_CAP * GF_ELEN ; $D480: the index, 2 bytes a place (an
                                ; entry's number)
GF_STRIP        = $E200         ; the taller box's strip: the screen below
                                ; a dialog grown for its list, card rows of
                                ; up to 40 cards (module 158); in 80
                                ; columns 64 lines of up to 55 cards
GF_STRIP_MAX    = 40 * 8 * 9    ; 9 card rows at most (64 lines)
GF_STRIPCOL     = GF_STRIP + GF_STRIP_MAX ; the strip's cells of COLOR_MATRIX
                                ; (40 columns; module 155)
GF_SGEN         = $EFFF         ; the strip's stamp: whose strip it is
GF_GEN          = $F1EF         ; the generation byte (bank 17): between
                                ; [serials]' table and SERIALS_REFUSED, so
                                ; the cold start zeroes both in one stash
                                ; (mount.s Keep); never 0 in use (NewGen)
GF_ROW          = 14            ; a row's height
GF_ROWS         = 5             ; rows (GEOS 2.0's box)
GF_TALL_ROWS    = 8             ; the taller box's names (and the info line)
GF_GROW         = 56            ; the taller box: 4 rows of 14 lower
GF_BOX_H        = 88            ; the list's frame: 5 rows and the strip
; An entry: the row's text (17 bytes: "/" and 15 letters for a folder,
; ".." for the folder above, else the name; zero-ended), then:
E_KIND          = 17            ; K_FILE, K_DIR, K_UP
E_TYPE          = 18            ; GEOS file type
E_DATE          = 19            ; year, month, day, hour, minute
E_SIZE          = 24            ; blocks (word)
E_HDR           = 26            ; a folder's header block (track, sector)
K_FILE          = 0
K_DIR           = 1
K_UP            = 2
        .assert GF_IDX + 2 * GF_CAP <= GF_STRIP, error, "filebox.inc: the index over the strip"
        .assert GF_STRIPCOL + 40 * 9 <= GF_SGEN - 4, error, "filebox.inc: the strip over its stamp"
        .assert GF_SGEN < $F000, error, "filebox.inc: the stamp over [serials]"
        .assert (GF_TALL_ROWS + 1) * GF_ROW = (GF_ROWS * GF_ROW) + GF_GROW, error, "filebox.inc: the taller box's rows"
        .assert E_HDR + 2 <= GF_ELEN, error, "filebox.inc: an entry's fields"
.endif

; gfDrvOn (module 87 sets it for each file list): the box has drive letters.
DRV_PROGRAM     = $01           ; for a program whose drive switch GeoUltra changed (y2k.s)
DRV_NAMEBOX     = $02           ; its box for a new document's name (NameBox, no file list)
NAME_TOP        = 16            ; there: gfTop, this far above the box: the letters stand
                                ; between the name and the program's buttons, 58 below its top
NAME_ROW        = 74            ; the folder button beside them: its top, from gfTop
NAME_ROW_H      = 11            ; its height
NAME_X          = 57            ; its left, from gfLeft (after four letters, and a gap)
NAME_FIELD      = 48            ; the name's place in the programs' box, from its top: right above the letters;
NAME_FIELD_UP   = 42            ; so it goes here (textnum.s IsNameBox)
