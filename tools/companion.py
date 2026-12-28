#!/usr/bin/env python3
"""companion.py - GeoUltra Companion: GeoUltra's PC program with a window
(docs/manuals/COMPANION_MANUAL.md; design: docs/design/COMPANION.md).

    python3 tools/companion.py [--no-splash]
    python3 tools/companion.py --self-test    (for the standalone programs' build:
                                               the window, the German texts, the
                                               logo, the build information and
                                               GitHub's certificate; exit code 0)

Python 3.11 or later with tkinter, nothing else. Its parts are in
tools/companion/: everything except window.py works without a display.
"""
import sys


def main():
    if sys.version_info < (3, 11):
        sys.exit("GeoUltra Companion needs Python 3.11 or later; this is %d.%d."
                 % sys.version_info[:2])
    try:
        import tkinter  # noqa: F401
    except ImportError:
        sys.exit("GeoUltra Companion needs Python's tkinter, which is not installed "
                 "(Debian and Ubuntu: sudo apt install python3-tk; Fedora: sudo dnf "
                 "install python3-tkinter; macOS with Homebrew: brew install python-tk).")
    from companion import info, window
    info.own_libraries_only()
    if sys.argv[1:] == ["--self-test"]:
        window.self_test()
    else:
        window.main(splash="--no-splash" not in sys.argv[1:])


if __name__ == "__main__":
    main()
