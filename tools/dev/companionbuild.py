#!/usr/bin/env python3
"""companionbuild.py - the build information of a standalone GeoUltra
Companion: writes tools/companion/buildinfo.json (not in git) with the
version, today's date (UTC) and the git commit. Run before PyInstaller
(.github/workflows/companion.yml); tools/companion/info.py reads it.

    tools/dev/companionbuild.py
"""
import datetime
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools"))

from companion import VERSION, info     # noqa: E402


def main():
    found = info.from_git(ROOT)
    if not found:
        sys.exit("companionbuild: no git checkout, or no git")
    data = {"version": VERSION, "commit": found[1],
            "date": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%d")}
    path = os.path.join(ROOT, "tools", "companion", info.BUILD_FILE)
    with open(path, "w", encoding="utf-8") as f:
        json.dump(data, f)
    print(path, data)


if __name__ == "__main__":
    main()
