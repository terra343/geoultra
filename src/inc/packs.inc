; A language pack in the REU (docs/design/LOCALISATION.md; tools/dev/mktexts.py
; "pack"): over the cartridge's German table (REU_TEXTS_DE), loaded by mount.s
; module 172. The table's index word 0 (at PACK_INDEX) is 0 for a language of
; the cartridge, else the offset in the bank of these:
PACK_LAYOUT     = 1             ; the table's, at $0004 (mktexts.py LAYOUT)
PACK_INDEX      = $20
PACK_LETTERS    = 0             ; how many letters it has, codes 129 and up
PACK_GUSH       = 1             ; the offset of gush's, 8 bytes each (6 pixels)
PACK_GUSH80     = 3             ; the same for 80 columns, or 0
PACK_FONTS      = 5             ; the C128's four system fonts, or 0
PACK_HEAD       = 7
PACK_FONT       = $0500         ; from one of the four to the next
