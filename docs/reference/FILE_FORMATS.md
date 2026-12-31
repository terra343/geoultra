# GEOS file structures

For programmers who read or write GEOS files and disk images. It describes
what GEOS programs and GeoUltra's tools expect; it is not complete, and other
GEOS versions and add-ons may differ. Written with an AI from the sources
named in the comments of this file's text, and compared with real files as each
section says (2026-12-29).

<!-- toc -->
<ul>
<li><a href="#how-to-read-this">How to read this</a>
</li>
<li><a href="#1-files-and-disks">1. Files and disks</a>
<ul>
<li><a href="#11-directory-entry">1.1 Directory entry</a></li>
<li><a href="#12-geos-file-header-block">1.2 GEOS file header block</a></li>
<li><a href="#13-file-types">1.3 File types</a></li>
<li><a href="#14-the-geos-128-flags-60">1.4 The GEOS 128 flags ($60)</a></li>
<li><a href="#15-sequential-and-vlir-files">1.5 Sequential and VLIR files</a></li>
<li><a href="#16-disk-layouts">1.6 Disk layouts</a></li>
</ul></li>
<li><a href="#2-file-kinds">2. File kinds</a>
<ul>
<li><a href="#21-applications">2.1 Applications</a></li>
<li><a href="#22-desk-accessories">2.2 Desk accessories</a></li>
<li><a href="#23-auto-exec-files">2.3 Auto-exec files</a></li>
<li><a href="#24-printer-drivers">2.4 Printer drivers</a></li>
<li><a href="#25-input-drivers">2.5 Input drivers</a></li>
<li><a href="#26-fonts">2.6 Fonts</a></li>
<li><a href="#27-the-compacted-bitmap">2.7 The compacted bitmap</a></li>
<li><a href="#28-geowrite-documents">2.8 geoWrite documents</a></li>
<li><a href="#29-scraps-albums-and-notes">2.9 Scraps, albums and notes</a></li>
<li><a href="#210-geopaint-documents">2.10 geoPaint documents</a></li>
<li><a href="#211-geopublish-documents">2.11 geoPublish documents</a></li>
<li><a href="#212-geofile-geocalc-geodex-and-other-data-files">2.12 geoFile, geoCalc, geoDex and other data files</a></li>
</ul></li>
<li><a href="#3-exchange-format-cvt">3. Exchange format: CVT</a>
</li>
<li><a href="#4-geoultras-own-files">4. GeoUltra&#x27;s own files</a>
</li>
</ul>
<!-- /toc -->

## How to read this

Each section carries a mark:

- **[checked]** compared with real files; the text says what and how many.
- **[source only]** taken from documentation or from a tool; no file seen.
- **[open]** sources disagree, or nothing proves it.
- **[from memory, unchecked]** neither; verify before relying on it.

Numbers: `$` is hexadecimal. Words are little-endian. A block is 256 bytes;
its first two bytes are the link, so it holds 254 bytes of data.
"T/S" means track, sector.

The files used for checks:

- **Set A:** two GeoUltra applications images and the system drive
  image (all DNP), 487 GEOS files with identical copies removed. The file
  headers and record data are copies of real files, but the disk structures
  of these images were written by GeoUltra's own tools.
- **Set B:** GEOS system disks made by other
  software: 16 D64, 19 D81 (12 in GEOS format) and 2 DNP. 488 GEOS files.
- **Set C:** further German GEOS disks, about 2,480 distinct files; used only
  for types, flags and drivers.
- **Set D:** 88 CVT files collected from several sources.

<!-- src: Image class of tools/mkappsdnp.py -->

## 1. Files and disks

### 1.1 Directory entry

[checked: set B, 488 files; set A, 487 files]

A directory block holds eight 32-byte slots. Bytes 0-1 of the block link to
the next directory block. The entry of slot *n* (0-7) is the 30 bytes at
block offset `2 + 32n`. The offsets below are within the entry.

| Offset | Size | Contents |
| --- | --- | --- |
| `$00` | 1 | CBM type: bit 7 closed, bit 6 locked, bits 0-2: 0 DEL, 1 SEQ, 2 PRG, 3 USR, 4 REL; 5 (1581 partition) and 6 (native folder) on those disks |
| `$01` | 2 | T/S of the first data block; VLIR: of the index block; folder: of its header block |
| `$03` | 16 | name, padded with `$A0` |
| `$13` | 2 | T/S of the GEOS file header block |
| `$15` | 1 | structure: 0 sequential, 1 VLIR |
| `$16` | 1 | GEOS file type (1.3); 0 for a non-GEOS file |
| `$17` | 5 | year (two digits), month, day, hour, minute |
| `$1C` | 2 | size in blocks: header, index block and all data blocks |

<!-- src: HG2G lines 8583-8665; GEOS_REFERENCE.md §12; mkappsdnp.py:234-272 -->

Checks: the size word equalled the counted blocks in 483 of 488 files of set
B. The year `$17` has no century (values 86-93 and 0-26 seen).

### 1.2 GEOS file header block

[checked: set A 487 files, set B 488 files]

One block, pointed to by entry bytes `$13-$14`. Offsets are within the block,
link bytes included. In memory it is `fileHeader` (`$8100`).

| Offset | Size | Name | Contents |
| --- | --- | --- | --- |
| `$00` | 2 | | `$00 $FF`: a single block |
| `$02` | 1 | `O_GHIC_WIDTH` | 3 (icon width in bytes) |
| `$03` | 1 | `O_GHIC_HEIGHT` | 21 (lines) |
| `$04` | 1 | | `$BF`: bitmap packet of 63 literal bytes |
| `$05` | 63 | | the icon |
| `$44` | 1 | `O_GHCMDR_TYPE` | CBM type, as entry byte 0 |
| `$45` | 1 | `O_GHGEOS_TYPE` | GEOS type, as entry `$16` |
| `$46` | 1 | `O_GHSTR_TYPE` | structure, as entry `$15` |
| `$47` | 2 | `O_GHST_ADDR` | load address |
| `$49` | 2 | `O_GHEND_ADDR` | end address (see per type) |
| `$4B` | 2 | `O_GHST_VEC` | start address of a program |
| `$4D` | 12 | `O_GHFNAME` | permanent name; data files: class name; padded with spaces |
| `$59` | 4 | | version, as `V2.1` |
| `$5D` | 3 | | normally zero |
| `$60` | 1 | `O_128_FLAGS` | screen modes (1.4) |
| `$61` | 20 | `O_GH_AUTHOR` | author, zero-terminated (programs) |
| `$75` | 20 | `O_GHP_FNAME` | data files: permanent name of the program that made the file |
| `$89` | 23 | `O_GHAPDAT` | free for the program |
| `$A0` | 96 | `O_GHINFO_TXT` | info text, zero-terminated |

<!-- src: HG2G lines 8706-8790 and 22120-22200; GEOS_REFERENCE.md §12 -->

Checks, sets A and B: `$00-$04` were `00 FF 03 15 BF` in all files of set A.
`$45` and `$46` matched the entry in all files of set B but one. `$44` usually
equals entry byte 0; 13 files of set B differ, 11 of them only in bits 3-7.
Data files and some others do not always keep `$59` as a `V` string.

HG2G also names `$61` of a data file as the parent program's disk name and
says this was never implemented. <!-- src: HG2G line 22195 -->

Font files use `$61-$9F` differently (2.6).

### 1.3 File types

[checked: the numbers seen in sets A and C match; names from HG2G]

| No. | Name | Load address seen | End address `$49` | Structure seen |
| --- | --- | --- | --- | --- |
| 0 | NOT_GEOS | no header | | sequential |
| 1 | BASIC | `$0801` or `$07FF` | varies | sequential |
| 2 | ASSEMBLY | | | |
| 3 | DATA | varies or 0 | varies or `$FFFF` | both |
| 4 | SYSTEM | varies or 0 | varies | both |
| 5 | DESK_ACC | `$0400`, `$2D00`-`$5400` | first byte after the load | sequential |
| 6 | APPLICATION | mostly `$0400` | mostly load - 1 | both |
| 7 | APPL_DATA | mostly 0 | mostly `$FFFF` | both |
| 8 | FONT | 0 | `$FFFF` | VLIR |
| 9 | PRINTER | `$7900` | varies | sequential |
| 10 | INPUT_DEVICE | `$FE80` | varies, at most `$FFFA` | sequential |
| 11 | DISK_DEVICE | | | |
| 12 | SYSTEM_BOOT | | | |
| 13 | TEMPORARY | | | |
| 14 | AUTO_EXEC | mostly `$0400` | varies | both |
| 15 | INPUT_128 | `$FD00` | at most `$FE80` | |

Other numbers exist (21 occurs in set C); they are not described here.
TEMPORARY files are swap files; the GEOS deskTop deletes them when it opens
a disk. <!-- src: HG2G lines 8560-8660 and 8836 -->

Rows without values were not examined.

### 1.4 The GEOS 128 flags (`$60`)

[checked: set C, programs, desk accessories and auto-exec files]

| Value | Meaning (bits 7, 6) |
| --- | --- |
| `$00` | 40 columns only; runs on 64 and 128 |
| `$40` | 40 and 80 columns |
| `$80` | does not run under GEOS 128 |
| `$C0` | 80 columns only; not on GEOS 64 |

[open] HG2G says bits 0-5 are unused and zero; six applications of set C have
`$60`. Read only bits 7 and 6. GeoUltra128 refuses a program whose flags do
not allow the current screen (error 14).
<!-- src: HG2G lines 10850-10900, 12880-12900; src/kernal/load.s:178-198 -->

### 1.5 Sequential and VLIR files

[checked: index blocks of 304 files (set A) and 177 (set B)]

A **sequential** file is a chain of blocks. In the last block the link's
track is 0 and the second byte is the index of the last used byte, so the
block holds *that byte - 1* bytes of data. GEOS calls any non-VLIR file
sequential, whatever its CBM type. <!-- src: HG2G line 8420; mkappsdnp.py:chain_data -->

A **VLIR** file has an index block, `$00 $FF` then 127 two-byte entries:

| Offset | Contents |
| --- | --- |
| `$00` | `$00 $FF` |
| `$02 + 2n` | record *n* (0-126): T/S of its first block |

| Entry | Meaning |
| --- | --- |
| T/S | a record: an ordinary block chain |
| `$00 $FF` | an empty record; it exists |
| `$00 $00` | no record; nothing follows |

All index blocks examined began with `00 FF`. After the first `00 00`
everything was `00 00`, in all but one file of set B. Empty records between
used ones are common (251 of 304 files). GEOS counts records up to the first
`00 00`. A geoWrite document keeps all 127 entries, unused ones `00 FF`
(found in all 153 of set A). Only one VLIR file can be open at a time.
<!-- src: GEOS_REFERENCE.md §12; gwtool.py EMPTY comment -->

### 1.6 Disk layouts

#### Images and block offsets

[checked: D64, D81, DNP; D71 source only]

| Image | Size in bytes | Sectors per track | Byte offset of block t/s |
| --- | --- | --- | --- |
| D64 | 174,848 (175,531 with error bytes) | 21 (1-17), 19 (18-24), 18 (25-30), 17 (31-35) | (sectors of tracks 1..t-1 + s) * 256 |
| D71 | 349,696 (351,062) | tracks 36-70 as 1-35 | 683 * 256 more for tracks above 35 |
| D81 | 819,200 (822,400) | 40 | ((t-1) * 40 + s) * 256 |
| DNP | tracks * 65,536 (2-255 tracks) | 256 | ((t-1) * 256 + s) * 256 |

<!-- src: tools/geosdisk.py:80-160; tools/mkappsdnp.py:74-90 -->

#### Header block

[checked: D64 16 disks, D81 12, set B; DNP: GeoUltra-made images only]

| Field | D64, D71 (18/0) | D81 (40/0) | DNP (1/1) |
| --- | --- | --- | --- |
| first directory block | `$00` = 18/1 | `$00` = 40/3 | `$00` (1/34 as made) |
| format letter | `$02` "A" | `$02` "D" | `$02` "H" |
| double sided | `$03`: `$80` on a D71 | | |
| disk name (16, `$A0`) | `$90` | `$04` | `$04` |
| disk ID (2) | `$A2` | `$16` | `$16` |
| DOS version (2) | `$A5` "2A" | `$19` "3D" | `$19` "1H" |
| own T/S | | | `$20` = 1/1 |
| border block T/S | `$AB` | `$AB` | `$AB` |
| GEOS ID string (16) | `$AD` | `$AD` | `$AD` |
| protection byte | `$BD`: 0, "P" or "B" | `$BD` | |

<!-- src: HG2G lines 8441-8580; geosdisk.py:204-260; mkappsdnp.py DNP.__init__ -->

- A disk is in GEOS format when `$AD` starts `GEOS format`. All 28 GEOS
  D64 and D81 disks of set B had **`GEOS format V1.0`**. [open] HG2G's table
  prints `V1.2`. Test for `GEOS format`, not for a version.
  <!-- src: HG2G line 8560 -->
- The two DNP images of set B (made under GDOS64) had **no** GEOS string.
  [open] whether that is usual for native partitions.
- "P" marks a master disk, which deskTop 1.3 and later will not format,
  copy over or delete from. "B" marks a protected boot disk. All disks of
  set B had 0. [source only for "P" and "B"] <!-- src: HG2G lines 8565-8580 -->
- The **border block** (off-page directory) has the layout of a directory
  block and holds the entries of files put on the deskTop's border. It is
  not on the directory track: 19/0, 19/8 and 23/5 on D64 disks, 40/4, 40/5
  and 40/19 on D81 disks of set B. <!-- src: HG2G lines 8620-8640 -->

#### BAM

A set bit means **free**. [checked: D64 and D81 of set B; counts matched the
bits on all 2,080 tracks, and every block in a directory entry's first chain
was marked used] [open] HG2G's text says the opposite; the disks show that it
is wrong. <!-- src: HG2G lines 8455-8462 -->

| Image | Where | Per track |
| --- | --- | --- |
| D64 | 18/0, track t at `4t` | free count, 3 bytes; bit 0 of the first byte = sector 0 |
| D71 [source only] | side 1 as D64; side 2: counts at 18/0 `$DD + (t-36)`, bits at 53/0 `3(t-36)` | 3 bytes |
| D81 | 40/1 (tracks 1-40), 40/2 (41-80); entry at `$10 + 6((t-1) mod 40)` | free count, 5 bytes, bit 0 first |
| DNP | one 8 KB map in 1/2-1/33; track t at byte `32t` | 32 bytes, **bit 7 first** (sector 0); no count |

<!-- src: geosdisk.py:160-200; mkappsdnp.py DNP.finish -->

DNP: the first 8 bytes of 1/2 are `00 00 "H" $B7 id0 id1 $C0 00`; byte 8 of
the block is the last track. On one image of set B this said 191 tracks while
the file had 69, so take the size from the file and treat the byte as a
claim. [checked: 2 DNP of set B and 3 tool-made]
<!-- src: mkappsdnp.py; ARCHITECTURE.md "Native RAM drive and DNP" -->

#### Folders on native disks

[checked: 39 folders, all in tool-made images; open against CMD-made ones]

A folder is a directory entry of type `$86` (size 2 blocks as made). Its T/S
is the folder's header block:

| Offset | Contents |
| --- | --- |
| `$00` | T/S of the folder's first directory block |
| `$02` | "H" |
| `$04` | name (16), `$A0` padded |
| `$16`, `$19` | disk ID, "1H" |
| `$20` | this header's own T/S |
| `$22` | the parent folder's header T/S (0/0 in the root's header) |
| `$24` | T/S of the directory block with this folder's entry |
| `$26` | offset of the entry in that block |

All folders share the disk's one BAM. GeoUltra writes at `$26` the offset of
the type byte (2, 34, ...). <!-- src: ARCHITECTURE.md "Folders"; mkappsdnp.py mkdir -->

#### 1581 partitions used as folders

[source only: tested with the real 1581 DOS in VICE, per GEOS_REFERENCE; no
disk in the sets]

- Parent entry: type `$85`, start T/S, size in blocks at entry `$1C` (slot
  offset `$1E`). The parent's BAM holds the blocks as used.
- A sub-directory starts at sector 0, has at least 120 blocks, a multiple of
  40, and does not include track 40.
- With first track t: header t/0 (link t/3), BAM t/1 and t/2 (same layout as
  40/1 and 40/2, tracks outside the partition shown as used), directory from
  t/3. No parent pointer is stored.

<!-- src: GEOS_REFERENCE.md "1581 partitions and sub-directories"; ARCHITECTURE.md -->

## 2. File kinds

### 2.1 Applications

[checked: set C, 106 VLIR applications and 63 sequential in set A]

**Sequential:** loaded whole at `$47`, started at `$4B`.
**VLIR:** record 0 is the resident part, loaded at `$47`; the program loads
its other records itself as overlays. Every VLIR application of set C had a
record 0. `$49` is normally load - 1 and is not used for loading.
<!-- src: GEOS_REFERENCE.md §4, §12; HG2G lines 8850-8860 -->

The deskTop finds the program for a data file by the first 12 characters of
the data file's `$75`, not by file name or version.
<!-- src: HG2G lines 8900-8935 -->

### 2.2 Desk accessories

[checked: set A, 35 files; all sequential]

`$49` is the address of the byte **after** the last one. GEOS saves `$49 -
$47` bytes of the running program before loading the accessory and restores
them afterwards. Pad the file to whole 254-byte blocks, or make sure no
writer pads it past `$49`: VICE's c1541 writes a short last block as a full
one. In 29 of 35 files `$49 - $47` equalled the data length; in the rest it
was larger (memory reserved beyond the file).
<!-- src: GEOS_REFERENCE.md §12; tools/dev/geosapp.py header comment -->

### 2.3 Auto-exec files

[checked: set C, 52 files] Type 14, sequential or VLIR, mostly loaded at
`$0400`; run at boot. The `$60` flags apply.
<!-- src: HG2G line 10866 -->

### 2.4 Printer drivers

[checked: load address on 22 files of set A; jump table on set C]

Sequential, type 9, loaded at `$7900` (`PRINTBASE`), at most up to `$7F3F`.
The file begins with a jump table:

| Offset | Entry | Offset | Entry |
| --- | --- | --- | --- |
| +0 | InitForPrint | +12 | GetDimensions |
| +3 | StartPrint | +15 | PrintASCII |
| +6 | PrintBuffer | +18 | StartASCII |
| +9 | StopPrint | +21 | SetNLQ |

Old drivers implement fewer entries (38 of 431 files have `jmp` only at +3 to
+12). `GetDimensions` returns the width in cards (X) and the card rows of a
page (Y). `PrintBuffer` takes 640 bytes of card data at `r0`, a work buffer
at `r1` and colour bytes at `r2` (0: none).
<!-- src: HG2G lines 10180-10300; src/printer/CLAUDE.md; src/printer/epson.s -->

### 2.5 Input drivers

[checked: load and end addresses, set C]

| | GEOS 64 | GEOS 128 |
| --- | --- | --- |
| type | 10 | 15 |
| load address | `$FE80` | `$FD00` |
| room | up to `$FFF9` | up to `$FE7F` |

Entry points: +0 InitMouse, +3 SlowMouse, +6 UpdateMouse, and on the 128
+9 SetMouse (`rts` if unused). An unused entry may be `rts`. UpdateMouse is
called from the interrupt and keeps `mouseXPos` (`$3A`), `mouseYPos`
(`$3C`), `mouseData` (`$8505`) and `pressFlag` (`$39`).
<!-- src: HG2G lines 9560-9700; src/input/mouse1351.s -->

### 2.6 Fonts

[checked: 52 font files, 264 records, set A]

A VLIR file, type 8. **Record number = point size**; missing sizes are empty
records. One point is one screen line.

**Header block** (`$61-$9F` replace author, parent and application data):

| Offset | Size | Name | Contents |
| --- | --- | --- | --- |
| `$61` | 15 words | `O_GHSETLEN` | byte length of each size's record |
| `$80` | 1 word | `O_GHFONTID` | font ID, 0-1023 |
| `$82` | 15 words | `O_GHPTSIZES` | character set IDs, smallest size first, rest 0 |

Character set ID = `font ID * 64 + point size` (bits 6-15 ID, 0-5 size).
The lists matched the records and their lengths in all 52 files.
<!-- src: HG2G lines 5794-5860; mkgeosfont.py header() -->

**Record** (the same structure in memory, given to `LoadCharSet`):

| Offset | Size | Contents |
| --- | --- | --- |
| 0 | 1 | baseline: lines from the top |
| 1 | 2 | set width: bytes in one bitmap row |
| 3 | 1 | height in lines |
| 4 | 2 | offset of the index table (8 in all records seen) |
| 6 | 2 | offset of the bitmap |
| 8 | 97 words | for characters 32-127, the bit position of each in a row, and the end of the last; width = next - this |
| (bitmap) | set width * height | row by row; all characters side by side; bit 7 is leftmost |

<!-- src: HG2G lines 5860-5945; mkgeosfont.py finish() -->

255 of 264 records were exactly `bitmap offset + set width * height` long.
The height equalled the record number in 221; the exceptions are mega fonts
and one font with 12 lines in records 13-18.

**Mega fonts** [checked: 6 files]: 48 points split over records 48-54 because
one record would not fit. Records 48-53 hold the real glyphs of one range of
16 characters each (32-47, 48-63, 64-79, 80-95, 96-111, 112-127); the other
characters in a record are 1 pixel wide. Record 54 is 202 bytes: header and
index table only, with the true widths of all characters. HG2G lists mega
fonts but not this layout. <!-- src: HG2G lines 73084-73130 -->

The system fonts BSW (ID 0, 9 point) and BSW128 (80 columns) are part of
GEOS. No separate file format for 80-column fonts was found.
<!-- src: HG2G Appendix F "GEOS Fonts" -->

### 2.7 The compacted bitmap

Used by icons, photo scraps, albums and geoWrite pictures (not by geoPaint,
2.10). [checked: some 430 pictures of set A; 8 did not reach the expected length.
Nested packets occur in only 2 of them, one of which unpacks correctly]

| Count byte | Meaning |
| --- | --- |
| 1-127 | repeat the next byte *count* times |
| 129-219 | take the next *count - 128* bytes as they are |
| 221-255 | the next byte is BIGCOUNT; the following *count - 220* bytes are packets of the two kinds above, performed BIGCOUNT times |

0, 128 and 220 are reserved. BIGCOUNT packets do not nest.
[open] HG2G's appendix gives the ranges as 0-127 and 128-220.
<!-- src: HG2G lines 2645-2710 (graphics chapter) and appendix F "Photo Scrap Data Format" -->

A **bit-mapped object** is:

| Offset | Size | Contents |
| --- | --- | --- |
| 0 | 1 | width in cards (8 pixels) |
| 1 | 2 | height in lines |
| 3 | | packets giving width * height bytes, line by line |
| then | | optional: packets giving the colours, one byte per 8 x 8 card, `width * ceil(height / 8)` bytes; high nibble ink, low paper |

[open] HG2G says the height is always a multiple of 8. Many real pictures
are not (212 of 409 with colours); the colour count then rounds up.
Some pictures have no colours, and a few have a short colour table: a reader
must stop at the end of the record. <!-- src: HG2G appendix F "Photo Scrap" -->

### 2.8 geoWrite documents

[checked: set A, 22 documents 1.1, 131 documents 2.0/2.1; three of the latter
with stray bytes were left out of the text checks]

VLIR, type 7. Class `Write Image V1.1`, `V2.0` or `V2.1` (the version is of
the data format).

| Record | 1.x | 2.x |
| --- | --- | --- |
| 0-60 | pages | pages |
| 61 | page | header (empty if none) |
| 62 | page | footer (empty if none) |
| 63 | page | reserved |
| 64-126 | pictures | pictures |

[open] HG2G writes the picture range as 64-127; a VLIR index ends at 126.
Record 63 was used in 5 documents of set A.
<!-- src: HG2G appendix F "geoWrite"; GEOS_REFERENCE.md §12 -->

#### Header block fields (2.x)

| Offset | Size | Contents |
| --- | --- | --- |
| `$89` | 2 | number of the first page |
| `$8B` | 1 | bit 7: title page (no header or footer on page 1); bit 6: NLQ spacing |
| `$8C` | 2 | header height in pixels |
| `$8E` | 2 | footer height |
| `$90` | 2 | page height; geoWrite repaginates if the printer's differs (752 in 126 documents) |

1.x has none of these. <!-- src: HG2G appendix F "geoWrite V2.0+ File Header Information"; gwtool.py new_header -->

#### A page record

1.x: a 20-byte ruler without escape code, then a NEWCARDSET, then text.
2.x: a 27-byte ruler escape, then a NEWCARDSET, then text.
(1.x: all 122 pages; 2.x: 471 of 472 pages.)
The last page ends with a `$00` byte; other pages do not.
<!-- src: gwtool.py docstring; HG2G appendix F "Page Layout" -->

#### Text codes

| Code | Meaning | Bytes in all |
| --- | --- | --- |
| `$00` | end of the document (last page) | 1 |
| `$09` | tab | 1 |
| `$0C` | page break | 1 |
| `$0D` | end of paragraph | 1 |
| `$10` | picture | 5 |
| `$11` | ruler (2.x) | 27 |
| `$17` | NEWCARDSET | 4 |
| `$20-$7E` | ASCII (national versions reuse some places) | 1 |

<!-- src: GEOS_REFERENCE.md §10, §12; gwtool.py scan() -->

**NEWCARDSET:** `$17`, the character set ID (word, 2.6), a style byte: bit 7
underline, 6 bold, 5 reverse, 4 italic, 3 outline, 2 superscript, 1
subscript (bits 2 and 1 from 2.0). <!-- src: HG2G appendix F "Text Scrap" -->

**Picture:** `$10`, width in cards (byte), height in lines (word), record
number (byte, 64-126). All 117 pictures referred to by 2.x pages existed and
had the same width and height as their record. The record is a bit-mapped
object (2.7); 1.x records seen carried colours too. In 1.x documents 6 of 11
references pointed at empty records. [open] HG2G's table puts the record
number at byte 5; it is byte 4. <!-- src: HG2G "Graphics Escape String"; gwtool.py:157 -->

geoWrite limits a pasted picture to 144 lines; taller ones can spoil printing,
and 176 lines crashed GEOS 2.0. <!-- src: GEOS_REFERENCE.md §17c -->

#### Ruler escape (2.x), 27 bytes

| Offset | Size | Contents |
| --- | --- | --- |
| 0 | 1 | `$11` |
| 1 | 2 | left margin, pixels |
| 3 | 2 | right margin (up to 479; 639 with 2.1) |
| 5 | 16 | 8 tab stops; bit 15: decimal tab; bits 0-14 position |
| 21 | 2 | paragraph indent position |
| 23 | 1 | bits 0-1 alignment (left, centre, right, justified); bits 2-3 spacing (1, 1.5, 2) |
| 24 | 1 | text colour (not used by known programs) |
| 25 | 2 | reserved |

A ruler stands at the start of a page or after `$0D` (all 721 seen).
[open] HG2G says bits 4-7 of byte 23 are always `0001`. Values 0, 2, 3, 4 and
7 also occur; keep what you read, write `$1x`. Bytes 24-26 were not zero in
35 rulers. <!-- src: HG2G appendix F "Format of Ruler Escape"; gwtool.py -->

**1.x ruler:** the same left margin, right margin and 8 tabs (20 bytes), no
paragraph or justification. Unused tabs equal the right margin.
<!-- src: HG2G "geoWrite V1.x"; gwtool.py ruler_v2 -->

In header and footer records geoWrite replaces the words for date, time and
page number when printing (German: DATUM, ZEIT, SEITE).
<!-- src: tools/gwps.py keyword handling; gwtool.py docstring -->

### 2.9 Scraps, albums and notes

#### Scrap files

Sequential files named `Text  Scrap` (two spaces), `Photo Scrap`, and other
five-character types followed by ` Scrap`. GeoUltra keeps them in one store
for all drives (ARCHITECTURE and `src/kernal/scrap.s`), but programs see
ordinary files. <!-- src: src/kernal/scrap.s; HG2G appendix F -->

**Photo Scrap** [checked: 3 files, class `Photo Scrap V1.1`]: the file is one
bit-mapped object (2.7).

**Text Scrap** [source only]:

| Offset | Size | Contents |
| --- | --- | --- |
| 0 | 2 | number of bytes that follow |
| 2 | 4 | NEWCARDSET (always present) |
| 6 | | text with tabs, further NEWCARDSET, and in 2.0 ruler escapes |

<!-- src: HG2G appendix F "Text Scrap" -->

#### Photo albums

[checked: 5 albums V1.0, 10 V2.1] VLIR, one photo scrap per record, records
without gaps. Class `photo album V1.0` or `V2.1`. In 2.1 the **last** record
is the name table:

| Offset | Size | Contents |
| --- | --- | --- |
| 0 | 1 | number of pages *n* (equals the number of records - 1) |
| 1 | 17 * n | a name per page, 16 characters and a zero (all zero: unnamed) |
| 1 + 17n | 17 | zeros |

The record is `1 + 17(n + 1)` bytes. [open] HG2G's table gives the count as
2 bytes; the files and its own example show 1.
<!-- src: HG2G appendix F "Photo Album" -->

**Text albums** [source only]: the same arrangement with text scraps (V1.2
form in 1.0 albums, up to 60); 2.1 adds the name table.
<!-- src: HG2G appendix F "Text Album" -->

#### Notes (note pad)

[source only] VLIR, class `Notes V1.0`; one page per record, at most 254
bytes: zero-terminated text whose only control code is CR.
<!-- src: HG2G appendix F "notepad" -->

### 2.10 geoPaint documents

[checked: 8 documents, 287 strips, set A]

VLIR, type 7, class `Paint Image V1.1`, 45 records. The page is 640 x 720
pixels = 80 x 90 cards. Record *k* holds card rows `2k` and `2k+1`; an empty
record is a blank strip. A strip unpacks to 1448 bytes:

| Offset | Size | Contents |
| --- | --- | --- |
| 0 | 640 | first card row: 80 cards of 8 bytes (top to bottom) |
| 640 | 640 | second card row |
| 1280 | 8 | zeros |
| 1288 | 80 | colours of the first row |
| 1368 | 80 | colours of the second row |

Colour byte: high nibble ink (set bits), low nibble paper.

The compression differs from 2.7:

| Command | Meaning |
| --- | --- |
| 0 | end of the record |
| 1-63 | that many bytes as they are |
| 65-127 | repeat the next 8 bytes (*command - 64*) times |
| 129-255 | repeat the next byte (*command - 128*) times |

64 and 128 are unused. **End every record with a 0 byte:** all 287 strips
did, and GEOS's geoPaint reads past the record without it. Pack the two card
rows, the gap and the colours separately; a run of cards across a boundary
was drawn wrongly. <!-- src: HG2G appendix F "geoPaint"; gptool.py:100-180; GEOS_REFERENCE.md §17c -->

### 2.11 geoPublish documents

[checked: record sizes on 6 documents] VLIR, class `Publish Doc V1.0`. Record
0 (581 bytes; byte `$0F` = number of pages), records 1-16 (609 bytes per page:
text regions), 17-18 (master pages, 364 bytes), 19-34 (graphics objects),
53-126 (photo scraps). The details and what is still unknown:
[`GEOPUBLISH_FORMAT.md`](GEOPUBLISH_FORMAT.md).
<!-- src: GEOPUBLISH_FORMAT.md -->

### 2.12 geoFile, geoCalc, geoDex and other data files

Not described here. No source or check covers their record
layouts.

## 3. Exchange format: CVT

A CVT file carries one GEOS file on a non-GEOS file system, in pieces of 254
bytes. [checked: set D, 88 files, 10 sequential and 78 VLIR]

| File offset | Size | Contents |
| --- | --- | --- |
| 0 | 30 | the directory entry (its T/S fields have no meaning) |
| 30 | 28 | signature (below) |
| 58 | 196 | usually zero; some writers leave bytes here: ignore |
| 254 | 254 | the header block without its link (header `$02-$FF`) |
| 508 | | sequential: the data, last block not padded |
| 508 | 254 | VLIR: the record table |
| 762 | | VLIR: the records in order |

**Record table:** 127 pairs, one per record:

| Pair | Meaning |
| --- | --- |
| n, last | a record of *n* blocks; the last holds *last - 1* bytes |
| `00 FF` | empty record |
| `00 00` | no record |

Each record is padded to whole 254-byte blocks, except the last block of the
file. Length of a record: `(n - 1) * 254 + last - 1`. 70 of the 78 VLIR files
had exactly that unpadded end; do not rely on the file length.

**Signature** [open]:

| Writer | Sequential | VLIR |
| --- | --- | --- |
| VICE c1541 (per GEOS_REFERENCE), GeoUltra, `geosapp.py` | `SEQ formatted GEOS file V1.0` | `PRG formatted GEOS file V1.0` |
| files of set D | `PRG formatted ...` (all 10) | `PRG formatted ...`; 18 have zeros instead of ` V1.0` |

A reader should accept `SEQ` or `PRG` followed by ` formatted GEOS file`, and
decide the structure from entry byte `$15`, not from the signature. GeoUltra
does so since the version after 0.9.6 Beta 7; before, it wanted all 28
characters.
<!-- src: GEOS_REFERENCE.md "CVT"; mkappsdnp.py read_cvt; src/kernal/enginecvt.s:10-20, 450-470; vlircvt.py -->

## 4. GeoUltra's own files

These live in the home folder `GEOULTRA` on a USB stick or the SD card. Only
the shape is given here. [source only]

**INI files** are plain text: `[section]` lines and `key=value` lines without
spaces around `=`. CR, LF and CR LF are read; names match in any case; other
lines are kept. <!-- src: src/inc/ini.inc -->

| File | Shape | Details |
| --- | --- | --- |
| `SETTINGS.INI` | INI: `[system]`, `[desktop]`, `[print]`, `[serials]`, `[favourites]` and others | user reference, "Files on the stick"; SETTINGS.md |
| `data/shared/ADDRESS.INI` | INI: `[addresses]`, `format=1`, a line for each favourite: `link=ADDRESS NAME \| GROUP \| *` (`*`: on the start page; the parts from the end may be left out) | `src/gulliver/favs.s`, `src/guru/boards.s` |
| `data/shared/books/NAME.INI`, `data/shared/BOOK.TXT` | the other address books, in the same form; the name of the one in use. An address `telnet://HOST:PORT/ansi` or `/80` gives a board's type | `src/inc/books.inc` |
| `data/gulliver/START.INI` | the start page's links once changed: `link=ADDRESS NAME \| SECTION \| TEXT` | `src/gulliver/startpage.s` |
| `drivers/NAME.gud` | an input driver: a descriptor of 32 bytes, the C64's code, the C128's | [DRIVERS.md](../design/DRIVERS.md); `src/kernal/input.s` |
| `data/gulliver/SETTINGS.INI`, `COMPANION.INI` | INI: `[gulliver]`, `gateway=`, `pictures=`; the second, with the PC's address, is written by the Companion | `src/gulliver/marks.s`, `tools/companion/webgate.py` |
| `MOUNTS.INI` | INI: `[drives]`, `A=` to `D=`; a path, optionally `,tracks=N` or `,longnames=off` | user reference; `src/kernal/mount.s` |
| `RECENT.INI` | INI: `[recent]` | `src/desktop/inifile.s` |
| `THEMES/<name>.ini` | INI: `[theme]`, `name=`, one line per part of the screen in words; optional `palette=` with 16 RRGGBB values | user manual, "Themes"; `src/desktop/themefile.s` |
| `POINTERS/<name>.ini` | `[pointer]`, `format=1`, `hotspot=x,y`, `colour=`, up to 21 rows of up to 24 `#` or `.`; optional `[pointer80]` (16 x 8 of `#`, `o`, `.`); under 1024 bytes | `tools/mkpointer.py`; `src/kernal/ptrfile.s`, `pointer80.s` |
| `HIBERNAT.BIN` | binary: whole REU banks one after another; a header with `GUHIB4`, the kernal's build ID, part sizes and version; valid only for the same build and mounted images | ARCHITECTURE, "Hibernation"; `src/kernal/hibernate.s` |
| `FONTS.DNP` | a native image with the installed system fonts | `src/desktop/fontact.s` |
| `gushrc`, `gush_history`, `bin/` | text; gush commands | user reference; GUSH_COMMANDS.md |
| `BACKUP/`, `print/`, `fonts/` | image copies; PDF and PostScript output; font CVTs | user reference |

<!-- src: docs/manuals/GEOULTRA_REFERENCE.md lines 322-392 -->
