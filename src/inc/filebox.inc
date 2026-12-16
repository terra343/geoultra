; Programs' file boxes (DBGETFILES): the list in the REU (issue #62;
; docs/design/FILEBOX.md). Shared by dialog.s (the resident part) and
; filebox.s (modules 152-155).
.ifndef GF_BANK
GF_BANK         = 17            ; REU bank 17, from $0000: the entries
GF_ELEN         = 32            ; an entry
GF_CAP          = 1800          ; entries at most
GF_IDX          = GF_CAP * GF_ELEN ; $E100: the index, 2 bytes a place (an
                                ; entry's number), up to [serials] at $F000
GF_GEN          = $F1EF         ; the generation byte (bank 17): between
                                ; [serials]' table and SERIALS_REFUSED, so
                                ; the cold start zeroes both in one stash
                                ; (mount.s Keep); never 0 in use (NewGen)
GF_ROW          = 14            ; a row's height
GF_ROWS         = 5             ; rows (GEOS 2.0's box)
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
        .assert GF_IDX + 2 * GF_CAP <= $F000, error, "filebox.inc: the index over [serials]"
        .assert E_HDR + 2 <= GF_ELEN, error, "filebox.inc: an entry's fields"
.endif
