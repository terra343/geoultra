; The REU map: GeoUltra's banks of 64 KB in the 16 MB REU, in one place
; (docs/reference/ARCHITECTURE.md "REU map"). The layout of 2026-12-13
; (the user's decisions for 1.0): the area for programs' own REU and the
; print queue grew from 4 MB (banks 192-255) to 6 MB (160-255), taken
; from the drives (31-179 before, 31-147 now); the system fonts and the
; file engine's listings moved down with them.
.ifndef REU_DRIVES_FIRST
REU_DRIVES_FIRST = 31           ; disk images (mount.s, enginemount.s)
REU_DRIVES_LAST  = 147
REU_FONTS        = 148          ; 148-155: GEOULTRA/FONTS.DNP (8 tracks)
REU_LISTINGS     = 156          ; 156-159: one Ultimate listing per handle
REU_LEGACY       = 160          ; 160-255: the task slots' own areas from
REU_LEGACY_BANKS = 96           ; here (taskSlots x ramExpSize), then the
                                ; pool: the print queue from the top down
        .assert REU_FONTS = REU_DRIVES_LAST + 1 && REU_LISTINGS = REU_FONTS + 8 && REU_LEGACY = REU_LISTINGS + 4, error, "reumap.inc: the areas in a row"
        .assert REU_LEGACY + REU_LEGACY_BANKS = 256, error, "reumap.inc: the legacy area to the end"
.endif
