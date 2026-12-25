# Security

GeoUltra is a hobby project for the C64 and C128 with an Ultimate. This page
says how to report a security problem and what GeoUltra sends and stores.

## Reporting a problem

- Only the newest release and the main branch are maintained; fixes go into
  the next release.
- Most faults, a crash or a damaged disk image included, are ordinary bugs:
  open a [GitHub issue](https://github.com/xahmol/geoultra/issues).
- If publishing the details would put others at risk (for example a file that
  makes the PC tools or the Companion run something): report it privately, on
  GitHub under Security > [Report a
  vulnerability](https://github.com/xahmol/geoultra/security/advisories/new).
- It is a spare-time project: an answer can take some days.

## What to expect of a C64

A GEOS program has the whole machine. There is no memory protection, there are
no users and no permissions: a program you start can read and change every
mounted image and, through the Ultimate, the files on its stick and SD card.
Start programs you trust, and keep copies of images you care about.

## What GeoUltra sends over the network

- **A time server**, only when one is chosen in Settings > Time, or with
  gush's `ntp`. The default takes the time from the Ultimate itself.
- **gush's network commands**, when you or a script use them. `wget` speaks
  plain HTTP: what it fetches is neither encrypted nor checked.
- Nothing else: no statistics, no search for updates.

The Ultimate's own network services (web, FTP, Telnet) belong to its firmware.
Give it a network password, and do not make it reachable from the internet.

## The GeoUltra Companion (PC)

- It talks to the Ultimates in your list over FTP and the web service. These
  connections are not encrypted: a network password and all files go over your
  local network as plain text.
- What else it contacts and what it stores: the Companion manual, "What the
  Companion keeps and sends".

## What GeoUltra stores on the stick or SD card

Everything is unencrypted in the home folder (`GEOULTRA`, on the C128
`GEOULTRA128`); the user reference lists the files. Look at these before you
send the folder to somebody:

- `HIBERNAT.BIN` holds the memory of a hibernated session, open documents
  included;
- `SETTINGS.INI` holds the GEOS serial numbers, `RECENT.INI` the recent
  documents, `gush_history` the last commands typed in gush;
- `MOUNTS.INI` holds the paths of your images, and `BACKUP/` copies of them.
