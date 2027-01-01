"""GeoUltra Companion's parts (docs/design/COMPANION.md):

    errors.py    the errors, their texts meant for the user
    i18n.py      the texts in the chosen language (lang/companion-*.po)
    info.py      version and build, the lines of Help > Info
    settings.py  the settings file in the user's home folder
    ultimate.py  one Ultimate: its REST interface, its FTP server, the search
    archive.py   a release archive, treated as untrusted
    github.py    the releases on GitHub
    backup.py    a folder of the stick copied to the PC
    upgrade.py   the upgrade itself
    prints.py    the prints fetched from the stick, opened and printed
    psread.py    a PDF of GeoUltra's own PostScript (imports tools/gwps.py)
    psmetrics.py the PDF base fonts' widths (tools/dev/mkpsmetrics.py)
    pointers.py  mouse pointers: drawing, import, the folder on the stick
                 (imports tools/mkpointer.py)
    designs.py   GeoUltra's four pointers (also for the kernal's build)
    pointertab.py the window's tab for them
    window.py    the window (the only part that needs a display)
"""
VERSION = "0.9.0"
