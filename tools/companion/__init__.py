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
    window.py    the window (the only part that needs a display)
"""
VERSION = "0.1"
