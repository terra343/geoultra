; The REU map: GeoUltra's banks of 64 KB in the 16 MB REU, in one place
; (docs/reference/ARCHITECTURE.md "REU map"). Since 2026-12-13 (the user's
; decisions for 1.0): banks 0-30 the system, then the system fonts and
; the file engine's listings at fixed banks, then the drives, then the
; area for programs' own REU and the print queue at the top. The area's
; size is a setting ([system] reu=, 4-8 MB, 6 by default): its first bank
; is legacyFirst (reu.s), set at the cold start (mount.s); the drives end
; just below it (driveLimit, spool.s).
.ifndef REU_FONTS
REU_TEXTS        = 12           ; 12: the texts in English, 13: in German (in the
REU_TEXTS_DE     = 13           ; cartridge's mirror, after drive E; gettext.s)
REU_SYSFONTS     = 14           ; the C128's system fonts (font128.s; the image)
REU_FONTS        = 31           ; 31-38: GEOULTRA/FONTS.DNP (8 tracks)
REU_LISTINGS     = 39           ; 39-42: one Ultimate listing per handle
REU_DRIVES_FIRST = 43           ; the drives: from here to legacyFirst - 1
REU_AREA_MB      = 6            ; reu=: the area by default, in MB
REU_AREA_MIN     = 4            ; reu=: the smallest and the largest
REU_AREA_MAX     = 8
REU_LEGACY       = 256 - REU_AREA_MB * 16  ; legacyFirst by default (160)
        .assert REU_LISTINGS = REU_FONTS + 8 && REU_DRIVES_FIRST = REU_LISTINGS + 4, error, "reumap.inc: the fixed areas in a row"
        .assert 256 - REU_AREA_MAX * 16 - REU_DRIVES_FIRST >= 64, error, "reumap.inc: the drives keep 4 MB at the largest area"
.endif
