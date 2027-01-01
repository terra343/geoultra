GeoUltra: what is in this download
==================================

GeoUltra is a GEOS-compatible system for the Commodore 64 with an
Ultimate 64 or Ultimate 64 Elite (firmware 3.15 or later) or Commodore
64 Ultimate (firmware 1.2.0 or later: older firmware does not know its
cartridge type and says "This command is not supported on this
architecture").

geoultra64.crt, geoultra64.cfg
    The system. Copy both into one folder on the Ultimate's USB stick or
    SD card (for example /USB0/GEOULTRA/), keep both names, and run
    geoultra64.crt from the Ultimate's file browser.

    Upgrading: replace the old geoultra64.crt and geoultra64.cfg with
    these two and start. Your settings, serial numbers, mounted images
    and documents stay as they are (they are in the GEOULTRA folder).
    If GeoUltra does not start normally afterwards, hold CTRL while it
    starts: a safe start with the defaults. The manual's "Upgrading from
    an earlier version" has the details and a checklist.

ultimate2/geoultra64.cfg
    Only for an Ultimate II+ or II+L: takes the place of the other
    geoultra64.cfg. It also switches on "PHI2 edge recovery", which cured
    hangs on a C128. Not tried on a C64 yet; tell us how it goes.

GEOULTRA_MANUAL.pdf
    The user manual: installing, the desktop, disk images, Settings,
    the REU, printing, fonts, serial numbers, limits, what was tested.
    Start with "Getting started".

lang
    Language packs, made with AI: nl.gul (Dutch) is checked by a native
    speaker; da (Danish), es (Spanish), fi (Finnish), fr (French),
    it (Italian), no (Norwegian), pl (Polish) and sv (Swedish) are
    unreviewed drafts. Corrections are welcome.
    Copy the one you want into a folder "lang" in your GEOULTRA
    folder, then choose the language in Settings > System > Language.
    geoultra-fonts.d81: GU Serif, Sans and Mono with the letters of
    German, Dutch, French, Swedish, Spanish, Danish and Italian, for
    documents (the manual, "GeoUltra's fonts").

network
    NETWORK.DNP: GUlliver, a browser for the web and Gopher, and GUru, a
    terminal for bulletin boards. Copy it into the folder apps in
    GEOULTRA on the stick (make it when it is not there), start the
    desktop again and click Programs in its sidebar. GULLIVER_GURU_MANUAL.pdf
    explains both (GULLIVER_GURU_HANDBUCH.pdf in German).

GEOULTRA_REFERENCE.pdf
    gush (the shell) and its commands, the files on the stick and
    SETTINGS.INI's keys, what error numbers mean.

TOOLS_MANUAL.pdf
    PC tools for GEOS disk images, geoWrite documents and geoPaint
    pictures (in the source repository's tools folder).

COMPANION_MANUAL.pdf
    GeoUltra Companion, a program for the PC (Windows, macOS, Linux; a
    download of its own on the release page): upgrades GeoUltra over the
    network, fetches your prints, shows and changes what is in disk
    images on the PC, makes PDFs of documents in them, and mouse
    pointers of your own.

de/
    The four manuals in German. GeoUltra itself in German: Settings >
    System > Language.

samples/geoultra-samples.d81
    Sample documents: a brochure, a quick start guide and a letter
    (geoWrite 2.1) and the GeoUltra logo (geoPaint). Copy it to the
    stick, mount it on a drive and open the documents in your own
    geoWrite. samples/brochure.pdf and samples/quickstart.pdf are the
    same documents as PDF.

samples/de/
    The same in German, for German GEOS programs (Settings > System >
    Language > Programs: German), with the German GE fonts on the disk.

README.pdf, LICENSE
    About the project (with how AI is used in it) and its licence
    (GPL-3.0).

You need your own GEOS applications as disk images; GeoUltra contains
no Berkeley Softworks code and ships no GEOS software. This is a
release candidate, a last test version before 1.0:
back up your disk images before you start.
