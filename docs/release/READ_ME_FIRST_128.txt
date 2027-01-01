GeoUltra128 (release candidate): what is in this download
=========================================================

GeoUltra128 is GeoUltra for the Commodore 128, a GEOS-compatible system,
with an Ultimate II+ or II+L cartridge. It runs in the C128's own mode,
in 40 and in 80 columns.

This is a RELEASE CANDIDATE, as GeoUltra for the C64. It was tested in VICE, on a flat
PAL C128 with an Ultimate II+, and by two users on NTSC C128DCRs with an
Ultimate II+L. Leave "PHI2 edge recovery" in the Ultimate's menu on
(geoultra128.cfg does it): without it the PAL C128 hung now and then.
An Ultimate II+L may need it off: when the start says that copies from the
REU skip bytes, change the setting. Use GeoUltra128 with copies of your disk
images, not for work you cannot lose. For a Commodore 64 or an Ultimate
64 there is a download of its own: GeoUltra.

Firmware: use 3.14d on the Ultimate. With 3.15a GeoUltra128 hung at the
start on the C128 it was tried on, and a 3.16 test version damaged the
C128's memory.

geoultra128.crt, geoultra128.cfg
    The system. Copy both into one folder on the Ultimate's USB stick,
    keep both names. In the Ultimate's file browser choose "Load
    Settings" on geoultra128.cfg (once a session: it switches on the REU
    of 16 MB, the Command Interface and "PHI2 edge recovery"), then run
    geoultra128.crt.
    The 40/80 DISPLAY key chooses the screen, or Settings > System >
    Start, Columns; the start picture is on the 80-column screen.

    It makes a folder of its own on the stick, GEOULTRA128, and does not
    touch the C64 version's GEOULTRA folder.

GEOULTRA128_MANUAL.pdf
    What is different on the C128, what is missing, what was tested.
    Read "Getting started" and "What was tested" first.

lang
    Language packs, made with AI: nl.gul (Dutch) is checked by a native
    speaker; da (Danish), es (Spanish), fi (Finnish), fr (French),
    it (Italian), no (Norwegian), pl (Polish) and sv (Swedish) are
    unreviewed drafts. Corrections are welcome.
    Copy the one you want into a folder "lang" in your GEOULTRA128
    folder, then choose the language in Settings > System > Language.
    geoultra-fonts.d81: GU Serif, Sans and Mono with the letters of
    German, Dutch, French, Swedish, Spanish, Danish and Italian, for
    documents (the manual, "GeoUltra's fonts").

network
    NETWORK.DNP: GUlliver, a browser for the web and Gopher, and GUru, a
    terminal for bulletin boards. Copy it into the folder apps in
    GEOULTRA128 on the stick (make it when it is not there), start the
    desktop again and click Programs in its sidebar. GULLIVER_GURU_MANUAL.pdf
    explains both (GULLIVER_GURU_HANDBUCH.pdf in German).

GEOULTRA_MANUAL.pdf, GEOULTRA_REFERENCE.pdf
    The C64 version's manuals: files, disk images, Settings, printing,
    serial numbers; gush (the shell), the files on the stick and error
    numbers. All this works the same way on the C128.

de/
    The three manuals in German. GeoUltra128 itself in German: Settings >
    System > Language.

samples/geoultra128-samples.d81
    A brochure and a quick start guide for geoWrite 128. The same
    documents as PDF: samples/brochure128.pdf, samples/quickstart128.pdf.

samples/de/
    The same in German, for German GEOS programs.

README.pdf, LICENSE
    About the project (with how AI is used in it) and its licence
    (GPL-3.0).

You need your own GEOS 128 applications as disk images; GeoUltra128
contains no Berkeley Softworks code and ships no GEOS software.

Reports are welcome at https://github.com/xahmol/geoultra/issues: please
name the C128 model, its video memory (16 or 64 KB), 40 or 80 columns,
the Ultimate and its firmware.
