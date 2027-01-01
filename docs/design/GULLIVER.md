# GUlliver, the web browser (design)

Status: started 2026-12-27 on branch `gulliver`. The programs' places
(`GEOULTRA/apps`, `data`) are in [PROGRAMS.md](PROGRAMS.md).

## Decided with the user

- 2026-11-26: a GEOS application; Gopher is a mode of it, with the same
  display and history; an address book shared with GUru (the BBS terminal);
  bookmarks; linked files downloaded to the stick or a drive; a page saved as
  a geoWrite document or printed.
- 2026-12-27: **web pages first**, Gopher after it. **Two fonts:** pages in the
  normal font, text files and `<pre>` in a fixed font of 4 dots a letter (80 to
  a line of 320 dots), with a menu item that switches. **A start page** of its
  own, shown without a connection: bookmarks, a search field, a few known places.
- When it comes out: open, to be decided when its speed of progress is known.
  Beta 6, Beta 7 and 1.0 do not wait for it.
- One program for 40 and 80 columns, English and German, as all of GeoUltra.

## What was found out (2026-12-27)

- **No HTTPS on the Ultimate.** Neither firmware 3.15a nor the source of
  2026-12-22 has TLS: the HTTP target (`http_target.cc`, `http_request.cc`)
  opens a plain socket. A 6510 cannot do it in a bearable time either. So
  GUlliver itself opens only `http://`.
- **Few sites still answer plain HTTP** with a page: info.cern.ch does;
  c64.org and text.npr.org only send on to HTTPS.
- **FrogFind** (frogfind.com, plain HTTP, turns pages into simple HTML 3.2)
  works for GUlliver: it answers a program that gives a name of its own
  ("GUlliver/0.1 (Commodore 64; GEOS)"), and "Internet connection error" to
  curl's name (found by the user). Its addresses now: `/?q=WORDS` and
  `/read?a=URL` (`read.php` is sent on). An address that comes from outside gets
  a page "You're about to visit" with a link "Continue" first, against scrapers:
  GUlliver shows that page as it is and does not go around it. Its search
  answered "DuckDuckGo is not answering FrogFind right now", and a forum reports
  an outage in August 2026: good to have, not to depend on.
- The names: no other program called GUlliver or GUru was found (a short web
  search). Others in this field: geoGopher, geoLink, geoTelnet.
- The Ultimate's HTTP target gives no status code for a raw exchange. GUlliver
  speaks HTTP itself over TCP, as gush's wget does (`src/gush/net.s`): status,
  type and where a page has moved to are needed.

## Another way to the network: the Ultimate's HTTP target, HTTPS (the user, 2026-12-30)

It must be possible to use the HTTP target, and HTTPS in a later firmware, without a new
design. What GUlliver sees of the network is four routines of `http.s`, and nothing outside
that file knows a socket or a UCI command:

| Routine | What it promises |
|---|---|
| `HttpCan` | can this Ultimate fetch `scheme` itself? If not, `https://` goes through the gateway |
| `HttpStart` | ask for `url`; X = 0 or an error |
| `HttpStep` | what has come: wait, more, done, redirect (`location`), error; never waits itself. It fills `status`, `kind` and `total` and gives the body on a byte at a time (`BodyStart`, `BodyByte`, `BodyEnd`) |
| `HttpStop` | give up |

The page's reader, the layout, the history, the pictures and Gopher use only those. A second
way is thus a second set of the last three behind the same names, chosen in `HttpStart`, and
one more test in `HttpCan` (what the Ultimate says it can, never the version number alone).
The way over TCP stays: firmware 3.14d and Gopher need it.

What the HTTP target must give before it can take over (measured on 3.15a: it does not):
- **the server's answer:** its code, the content type and `Location`. A raw exchange gives
  only the body, a JSON exchange a code but only for JSON. Without them no redirect, no
  difference between a page, a text and a file, and no "not found";
- **no waiting:** an exchange ends when the server has answered, so the program would stand
  still; a way to ask "is there anything yet" as the network target has;
- **HTTPS:** not in 3.15a or 3.16. Worth asking of its makers with the two points above.

What stays for the gateway then: making a large modern page readable (menus, scripts and
advertisements left out), pictures (PNG and JPEG are too much for a 6510), sites that need a
newer browser, and searches. So with HTTPS in the Ultimate GUlliver could open simple sites
without a PC, and the gateway remains the better way for most others: then the choice "gateway
for https: always / only when needed" becomes a setting.

## One file for the C64 and the C128, 40 and 80 columns (the user, 2026-12-27)

Looked into 2026-12-27; holds for GUlliver and GUru.

**It can be done, on gush's model.** gush for the C128 (`src/gush/gush128.cfg`) is
one program with its drawing part in it twice, 2.0 KB for 40 columns and 2.5 KB
for 80, and loads the one it needs. Its main part draws nothing itself. The same
file can serve the C64 too: both kernals have the same jump table and the same
file engine calls, found through the information block. At the start:

| Machine and screen | Drawing part | Scrolls by |
|---|---|---|
| C64, or C128 in 40 columns | 320 dots | REU copy of the bitmap (as the desktop) |
| C128 in 80 columns | 640 dots, straight into the VDC | the VDC's own block copy |

**Firmware 3.14d is the measure** (the user, 2026-12-27): it is the one that works
on the C128, so GUlliver and GUru use only commands it has. The network target
(TCP) and the file commands are in it; the HTTP target and the Ultimate's native
file commands (3.15) are not used, or only behind a test for them.

Rules that follow: the main part (fetching, reading, history, address book,
settings) knows no coordinates; the layout gets its widths from the drawing part; a
switch of screens lays the page out again from what is in the REU, without
fetching it again. The C128 differs in more than its screen: the page goes to the
REU at 1 MHz, and the program must never touch the VDC but through the drawing part.
Mode in the file header: 40 and 80 columns; one image, one download for all.

**Not a stretched 40-column picture.** What the 640 dots are for:

- **GUlliver, pages:** lines over the whole width would be some 100 letters long,
  too many to read well. So a side panel (bookmarks, history or the page's links,
  can be switched off) beside a text of about 75 letters.
- **GUlliver, texts and `<pre>`:** 80 letters of 8 dots over the whole width, the
  panel gone; on 320 dots the same 80 letters need the font of 4 dots.
- **GUru:** 80 x 24 letters of 8 x 8 dots and a status line. With 64 KB of VDC RAM
  each cell has a colour of its own for letter and ground, and the VDC's 16 colours
  are those of the PC's RGBI monitor: ANSI pages nearly as they were drawn. With
  16 KB in one colour. On 320 dots as decided in NETWORK.md (4 x 6 dots, or 40
  columns for PETSCII).

**Two programs that work together** (the user, 2026-12-27; also the side panel
above): a telnet link in GUlliver starts GUru, each can be a task of its own. They share the connection (TCP), downloads,
the address book, settings, and the 80-column text drawing. They do not share
their core: a page is laid out once and scrolled, a terminal answers every byte
as it comes and keeps its connection open.

## The way to HTTPS sites: a gateway

Decided with the user, 2026-12-27: **both**. A gateway is an address in
GUlliver's settings through which every `https://` page and every search goes,
with FrogFind's two addresses, so that one can take the other's place:
- **FrogFind:** nothing to install.
- **The GeoUltra Companion:** a small web server on the PC that fetches the page
  and sends simple HTML. No one else's server; the PC must be on. It listens in
  the home network only, answers only while it is switched on, and does not fetch
  addresses inside the home network (a page could otherwise ask for the router's).

FrogFind's published source (https://github.com/ActionRetro/FrogFind, Action Retro,
GPL-3, last changed in 2023; the live site is newer) is a reference for what a
gateway does: the readable part of a page taken out, about twenty kinds of tags
kept, typographic quotes and dashes made plain, links led through the gateway, its
pictures as links, other files passed through up to 8 MB. The Companion's gateway
is code of our own, in Python; nothing is copied from it.

**The search** (tried 2026-12-27): DuckDuckGo wants programs to solve a picture
puzzle, FrogFind's search says that DuckDuckGo does not answer it; that is not
gone around. The Companion asks services meant for programs: Wikipedia (no key),
Marginalia Search (small sites with much text; a key of one's own, free for
private use by e-mail; the shared key "public" is mostly used up), and gives a
link to FrogFind's search. A key is sent to its own service only.
Since 2026-12-30 (the user) the Companion's "Web search..." has a list: one service or several with
a tick, in the user's order; all are asked at the same time, and those without a tick are a link at
the end of the page (`/?with=wiby&q=...`). They are:
- BoingSearch (boingsearch.com, by Nihirash, open source, plain HTTP, made for the Amiga): it answered
  a search for the whole web that day, when frogfind.com said "Internet connection error" and
  frogfind.de wanted a token from its own page. It has no form for programs: its page of results is
  read, so a change there can stop it, and then the page says so. Never its "premium" search, paid for
  each time by its maker.
- Wikipedia, and Wiby (https://wiby.me/about/ invites programs to its JSON search, without a key).
- Brave Search and Marginalia with a key of one's own, or a SearXNG server by its address (the one
  address inside the network that the gateway goes to; the user's own server, not part of the
  Companion: made for Linux, and it needs updates all the time). Brave's terms forbid keeping its
  results: the gateway keeps none. Not yet tried with real keys or a real SearXNG.

**The address finds itself** (the user, 2026-12-30). The Companion's switch "Web pages for
GUlliver" (on the tab Ultimates, kept for the next start) starts the gateway on port 8064 and
writes its address, `http://ADDRESS:8064`, to `data/gulliver/COMPANION.INI` in GeoUltra's
folder on the chosen Ultimate, for the C64 and the C128; again when this PC's address or the
chosen Ultimate changes (looked at every 30 seconds). The file is the Companion's own: it
never writes GUlliver's settings, and GUlliver never writes this file. GUlliver takes, in this
order: the address the user typed (`SETTINGS.INI`; an empty box takes it away), the
Companion's, FrogFind. It looks each time the start page opens and when the gateway does not
answer; with a new address it asks once more. When there is no answer it says so and offers
the same page through FrogFind and BoingSearch. The same offer comes when a site itself answers
with an error and next to no text (Cloudflare's "error code: 1010" for a browser it does not
know, seen on a U64, 2026-12-30).

**Pages over plain http go through the Companion too** when it is there (the user, 2026-12-30,
after BoingSearch's logo could not be opened on a U64): only the gateway makes pictures, also of
those that are links, and it knows every character set. The Companion's own pages are fetched as
they are. It sends GUlliver on to the site itself (302) for an address in the network at home,
which it never fetches, and for texts and JSON over http, which GUlliver reads itself. When the
Companion does not answer, pages over http come straight from their site until the start page is
opened again (`direct`); an address too long for the gateway does so by itself. Not through
FrogFind: http pages stay direct there. Links to Gopher stay links.

**GUlliver looking for the Companion** with a call to the whole network: not now. An answer from an address
not known before needs commands of firmware 3.16 (`SEND_TO`, `RECV_FROM`), and whether the
Ultimate lets such a call out is not tried.

**Security software** (assessed 2026-12-30, not tried on Windows or a Mac yet). The connection comes
from the Ultimate to the PC, and that direction is what a firewall blocks:
- Windows asks once, when the gateway is first switched on; it has to be allowed for private
  networks. If that was refused, or the network is marked as public, nothing comes through
  and Windows does not ask again. Other firewalls and a Mac's may ask or block by themselves.
- A router's guest network, or one that keeps its devices apart, blocks it as well; so may
  a VPN, which can also give the PC another address.
- Virus scanners: the Companion is not signed, so a warning is possible, as with its other
  functions. One that reads along with https puts a certificate of its own on the PC; the
  Companion uses the PC's list, so this should work.
- What the Companion does: the switch is off at first; only addresses of the home network
  are answered; nothing inside the network is fetched. It cannot see a firewall that blocks,
  but it says so as long as nothing has asked for a page, and names the firewall.

**Which sites work** (38 public addresses through the Companion's gateway, 2026-12-30):

| | Examples |
|---|---|
| Well: sites that send their text as a page | Wikipedia, C64-Wiki, CSDb, GitHub (projects, releases), blogs, NOS, tagesschau, BBC News, NPR and CNN as text, Hacker News, Project Gutenberg, weather.gov, zimmers.net |
| Partly | shops and firms' own sites: text, but no order, basket or choice |
| Not: a check for robots | Lemon64, Forum64, Stack Overflow, The Guardian ("Just a moment ..."); this is not gone around |
| Not: made by a program in the browser (JavaScript) | Reddit, YouTube, Google Maps and Search, X, Facebook, archive.org's item pages, Buienradar's front page |
| Not: a login or consent first | nu.nl, Amazon; web mail, banks, forums' members' pages |

A page gives text, headings, lists and links; a table becomes a line for each row; a picture its
description. Forms, cookies and logins are not passed on.
The gateway says so in plain words when a page is a check for robots or as good as empty (the user, 2026-12-30). At most 4 MB of a page and
8 MB of another file are taken.

**Pictures** (asked and decided by the user, 2026-12-30: loaded with a click, and a setting
that loads them always). Only through the Companion's gateway. In a page each picture is a
link with its description, `[A cat]` or `[picture]`, to `/pic?a=ADDRESS`; an address over 150
characters gets a short name (`/pic?n=...`), which the Companion knows as long as it runs.
Left out: icons (a side under 32 dots), pictures without a description that say they are small,
drawings in SVG (their description stands there). A picture in a link becomes two links: itself,
and its description for where the link went.

- **The gateway** (`webgate.py picture()`, with Pillow) makes it black and white with
  Floyd and Steinberg's dots, no wider than the page and at most 150 dots high, never larger
  than it was: `GP`, bytes a line, height in rows of text (10 dots), the dots (1 is ink).
  GUlliver adds `&w=37`, or `&w=75` in 80 columns, whose dots are half as wide. At most 5.6 KB,
  or 11.3 KB in 80 columns; refused: over 40 million dots, or a file Pillow cannot read.
- **GUlliver** (`pics.s`) fetches one at a time when the page is complete, into REU bank 7
  (64 KB: 11 of the largest, 5 in 80 columns, 24 in all), and lays the page out again: `lay.s`
  leaves the rows free after the link (`PicRows`; lines of the style `LS_PICTURE`, LN_X the row).
  The line at the top stays there, and nothing is drawn again when the picture is not on the
  screen. `PicRow` copies a row's dots into the bitmap, or the VDC's memory. Without room, one
  that was clicked takes the place of all the others; those loaded by themselves end there.
- **The setting:** "always show pictures" in the menu page (`pictures=always` or `click` in
  `data/gulliver/SETTINGS.INI`). RUN/STOP ends the loading of the rest.
- Not there: colour (8 by 8 cells do not fit rows of 10 dots), a place of the right size before
  the picture is there, FrogFind's own pictures.

Tried through the gateway (2026-12-30), the first three pictures of each page: Wikipedia, BBC
News, NOS, Hackaday, Ars Technica, pagetable.com, c64-wiki.com and idreamtin8bits.com gave them.

**Copy and save** (the user, 2026-12-30; to build, in this order): (1) to GeoUltra's clipboard:
a selection made by dragging (C= C, a text scrap with its styles), the page's address, a
loaded picture (a photo scrap); (2) the whole page as a geoWrite document, instead of on the
clipboard: styles, lists, links underlined, loaded pictures (geoWrite allows 144 lines, ours
are up to 150), title, address and date at the top, at most 61 pages, and it says when
something is left out; made by GUlliver itself, so without the Companion too; (3) GUru: copies
the whole screen as text; a part of it, a picture and pasting are not built.

**Copying, built 2026-12-30** (`select.s`, `copy.s`; tests: `tests/uci/gulliver.py` "copying",
`tests/apps/pastegull.py`: geoWrite 2.1 pastes both). Drag over text (below or above the page: it
scrolls), or C= A for the whole page; C= C or page > copy. A click on a loaded picture selects it.
Nothing selected: the page's address. A press is a click only when released without having moved
4 dots, so links open on release. Text: about 6 KB at most (it says when it is cut), headings and
bold, italic, links underlined, list items with "- ". Pictures: at most 144 lines (geoWrite's
limit), black on white. geoWrite looks for text on the clipboard only when it starts or after a
desk accessory. geoWrite 2.1 hangs on two styles in a row, so a style is written only with a
letter after it (GEOS_REFERENCE.md, geoWrite documents).

**The start page, 2026-12-30** (the user's choices): GUlliver's logo, up to six favourites
with a star ("Favourites", with "All favourites" for the list), then groups with an icon each: Search,
Commodore, News, Gopher, The old web; all of plain HTTP or Gopher, so that they work without a PC
(since 2026-12-31 they can be changed: "The start page's links").
Below, one line on how https pages come; the keys and the rest are on `gulliver:help`. startpage.s
puts its links together (START.INI, or its own list), marks.s (OwnPage) the rest, all in the REU.
- The logo is the picture of the page's first link, put into the pictures' bank without a gateway
  (marks.s Logo); 80 columns have their own, twice as wide.
- The icons (16 x 10 dots) are letters from $80 on, which only GUlliver's own pages can have
  (HtmlOn; from the web those bytes begin a letter of UTF-8); show.s draws them, copies leave them out.
- Both are drawn by `tools/dev/mkgullogo.py` (own design; the name's letters from DejaVu Serif).
- A link of these pages that ends in "q=" asks for the words first (gulliver.s Question): so
  BoingSearch, Wiby and FrogFind can be searched without forms and without a gateway.
  `gulliver:ask` is the search of C= S. Gopherpedia searches Wikipedia over Gopher.
- marks.s, copy.s and save.s stand in the REU at the address they were loaded at: at the address
  they run at they would lie over each other, now that
  there are four of them ("Its file").

**Saving for geoWrite, built 2026-12-30** (`save.s`; tests: `tests/uci/gulliver.py` "saving",
`tests/apps/opengull.py`: geoWrite 2.1 opens them): page > save or C= W asks for the place, on a
drive, and the name (the title's start is proposed) with the place box (PLACEBOX.md); one of that
name is replaced when the user says so. Title, address and date, then the page's text as when it is copied, the
pictures that are loaded as records 64 on; at most 61 pages, and it says when there is more. A page
ends after 64 lines of 11 dots, counted with the letters' widths at 480 dots, or 3,600 bytes, always
between two words. The code runs in the end of its own buffer in the background screen; the
pictures, which need all of it, are written when the text is done.

**Downloads** (decided and built 2026-12-30; `down.s`; in the next beta). A link to a
file (`K_OTHER` in http.s, in Gopher the file types) is saved instead of dropped:
- The place box (PLACEBOX.md) asks where to: first the folder Downloads on the
  Ultimate's USB or SD, where GeoUltra's home folder is, later the last place used; the address's last
  part is the name proposed. A file to be replaced stays until the new one is whole (it comes as NAME~).
- On a drive the room is compared with the size the server gives (Content-Length) before anything is
  written; too large: it says so and the box comes again. The file goes to the folder "for a drive" in
  Downloads first and the file engine copies it from there (`FE_COPY`: a .cvt becomes its GEOS file), then it is removed there;
  when it does not go onto the drive, it stays there and the message says so.
- The status line counts the bytes; RUN/STOP stops it. A file that is stopped or does not come whole
  is removed.
- A disk image (D64, D71, D81, DNP) on the stick: a box asks whether to mount it on the first free
  drive letter (`FE_MOUNT`); with none free it says so.
- Afterwards the page the link was on is shown again (it is asked for anew).
- HTTPS goes through the Companion, which passes a file on as it comes, of any size (webgate.py
  `pass_on`). HTTP and Gopher come directly.
- How: body.s sets `filing`, HttpStep then answers HS_FILE with the file's first bytes at hp; File
  (gulliver.s) asks with the questions down.s makes, and down.s, in the background screen, takes the
  rest with HttpRead, 4 KB at a time to the stick.
- The connection waits while the box is open. A server that gives up meanwhile: "did not come whole";
  the link once more gets it (asking again by itself: not done).
- An error's answer (404 and so on) of another type than text is not saved.
- Tests: `tests/uci/gulliver.py` parts `down` and `drive`, `tests/gulliver/web.py`,
  `tests/companion/test_webgate.py`.

## Favourites (the user's wish, 2026-12-30; built the same day, `favs.s`, `favpage.s`)

- **Menu** "favourites": add this page (C= D), show all (C= L), then those with a star, six at most.
- **Start page:** those with a star, then "All favourites (n)" (the user's idea). A new one gets
  the star as long as there is room.
- **`gulliver:list`:** those without a group, each with "edit", then the groups by name as folders with
  their number (capitals and small letters are the same; the user's choice, 2026-12-31, so that many
  boards do not flood the list); `gulliver:list/NN` is the group that favourite NN is in.
- **`gulliver:edit/NN`:** name, address (when the one-line box takes it: 60 letters), group (one
  that is there, none, another), on the start page or not, remove, which asks first. Made of
  links (`gulliver:do/NNx`, x the action, which only GUlliver's own pages may have) and the boxes
  that were there: no form of its own to draw, and it works the same in 40 and 80 columns.
- **Groups:** one level, 16 letters; a group is there as long as something is in it.
- **ADDRESS.INI** is the book in use ("Address books"), a line each: `link=ADDRESS NAME | GROUP | *`; what is not there
  from the end may be left out, and it can be written by hand (99 at most, 4 KB). GUru reads the
  same file and lists its first 45 boards. Later: edited in the Companion.
- Not now: groups in groups, a browser's bookmarks taken over, icons, dead links looked for.
- In memory: the settings (MARKS), the favourites (FAVS) and their pages (FAVP) take turns at
  $6000-$7FFF, the INI code and what they share (INI) stays above them. The fixed fonts went to the REU
  (970 bytes free in the resident part; ShowPage fetches the one of the screen).

### Address books (the user's wish, 2026-12-31; `src/inc/books.inc`, `bookpage.s`, GUru's `books.s`)

- **The first start** without an address book, in GUlliver or GUru, writes the standard one
  (`src/inc/boards.inc`): 30 public boards in three groups, "PETSCII boards", "C128 PETSCII 80", "ANSI
  boards", each tried with GUru (GURU.md). None has a star, so menu and start page stay as they are. A
  book that is there is never changed.
- **Several books:** the one in use is always `data/shared/ADDRESS.INI`, so nothing else has to know; the
  others lie in `data/shared/books/NAME.INI`, eight are shown. Another one is taken by moving two files; when the
  second move fails, the first is taken back. The name of the one in use is in `data/shared/BOOK.TXT` (without
  it: "My book").
- **New:** empty, or with the standard boards; at most 16 letters, digits, spaces, "-". In GUlliver `gulliver:books`
  (at the end of the list), in GUru B. Any but the one in use can be removed in both, after a question (2027-01-01;
  books.inc `BookDrop`).

### The start page's links (the user's wish, 2026-12-31; `startpage.s`)

- "Change this page" at the bottom opens `gulliver:p`: every link of the start page in its section, with
  change (name, address, section, text), up, down (within its section) and remove; a new one (section "My places");
  "Restore the first ones". A section is there as long as a link is in it, in the order of their first links.
- They are lines as a favourite's, `link=ADDRESS NAME | SECTION | TEXT`, in `data/gulliver/START.INI`, written at
  the first change. Without the file the list in `startpage.s` counts, so restoring removes the file; and who has
  changed nothing gets a new version's links.
- A section has its icon by its first letter (Search, Commodore, News, Gopher, The old web), others none.

## The right mouse button (the user's wish, 2026-12-30; built the same day, `ctx.s`)

A small menu for what is under the pointer, as the desktop's: its own loop, the item under the
pointer turned, closed with a click beside it, the right button again or RUN/STOP.
What is under a menu (this one or the bar's) is kept in the background screen while it is open and
put back when it closes; only a box makes the page be drawn anew (the user, 2026-12-31).
- **The page:** back, forward, load again, add to the favourites, copy the address, copy the
  whole page, save for geoWrite.
- **A link:** open, save what it leads to, add to the favourites (its words are the name), copy
  the address. A link of GUlliver's own pages: open.
- **A picture:** copy, save for geoPaint, save the original picture; one that is not loaded yet:
  show it, save the original.
- **What is selected:** copy, search for it, save for geoWrite (only that).
- **The address box:** copy the address, open the copied address, add to the favourites.

"Save what it leads to" goes past the Companion for pages over http, so the file is the site's
own; over https it is the Companion's simple page. The original picture comes through the
Companion's `/get?a=` (`webgate.py`): the file as it is. geoPaint (`paint.s`): the picture's dots at the
left top of the page, 37 cells wide at most, in packets of cells as they are; of 80 columns' dots, half as
wide, every second one, as for the clipboard. Documents and files each have their own last place.
- C= and a click: the same menu, for a mouse without a second button (the user, 2026-12-30). `CbmHeld`
  looks at the key itself at the moment of the click.
- **Boards:** a telnet link, a typed `telnet://` address or a favourite of that kind starts GUru with it
  (down.s Dial, `src/inc/net.inc` DIAL_*), and comes back to its page after the call. Without GUru
  on the same drive the status line says so.
- Not: print (geoWrite does), the page's source, a second window.

**Language packs (seen on the user's C128 with the Dutch one, 2026-12-31):** a pack puts its letters in
the places of `[ ] { } | ~ @` and the like in GEOS's font. What comes from the web is drawn with our own
English copy (show.s Fonts: Page40, Page80, made from the system font's source; fetched from the REU
into `font`, where the fixed one goes too); menus, boxes and the status line keep GEOS's.
**The keyboard** is the English one in GUlliver and GUru, as in gush, and the setting's own again when
they end: with charset=de `:` and `/` could not be typed in the address box.

**Documents** are "Write Image V2.1" with margins 80 and 560: geoWrite 2.1 asks to convert a V2.0 one,
and the conversion does no more than that.

## Its file

GUlliver is a VLIR file of four records (three on 2026-12-30): as one piece it reached $7F40, the end of
what GEOS may load. Record 0 is the program, 1 its own pages, 2 and 3 the parts that run in the background
screen (MARKS, FAVS, FAVP, INI, COPY, DOCX, PAINT, DOWN, CTX, BOOK, STRT). `Parts` reads 1 to 3 to the REU before all else; what only the
start needs (segments ONCE and FIRST) lies where the buffers and variables come to be.

## How it works (proposal)

1. **Fetch:** HTTP/1.0 over TCP (`FE_UCI`); up to 5 redirects; the body goes
   to the REU as it comes, so its length is not bound by the C64's memory. A
   page that is too long is shown as far as it goes, and GUlliver says so.
   RUN/STOP ends it.
2. **Read:** the HTML once from start to end, into a compact list in the REU:
   words, changes of style, links (number and address), breaks. Taken: titles,
   headings, paragraphs, breaks, rules, lists, links, bold, italic, `<pre>`,
   simple forms with one field (a search). Tables as one row of cells after the
   other. Scripts, styles and comments skipped. UTF-8 and the named characters
   to the fonts' own; what they do not have as a near letter or "?".
3. **Lay out:** lines by measured width, their places kept in the REU, so that
   scrolling back does not read the page again; again for another width or font.
4. **Show:** only what changes is drawn; scrolled through the REU as in the
   desktop. Links underlined; clicked, or chosen with the keyboard.
5. **History:** address and position; the last pages stay in the REU.

Pictures: see above.

## Sources that need no gateway (the user, 2026-12-27)

**idreamtin8bits.com's own feed.** The site itself is https only
(`/api/c64-feed.json`, 470 KB, all posts in full), but its BBS server keeps a slim
copy for 8-bit machines over plain HTTP, made for U64 BBC BASIC's text demo
(`server/u64feed` in the site's repository, renewed every hour):
- `http://bbs.idreamtin8bits.com/u64-feed.json`: the latest ten posts (title, date,
  slug, summary; about 3 KB);
- `http://bbs.idreamtin8bits.com/u64-feed/SLUG.txt`: a post's text, at most 400
  lines.

`src/gulliver/feed.s` makes HTML of both as they come in, for the page's reader: a
page "IDreamtIn8Bits.com" with a heading, a link and the summary for each post, and
the post's text in paragraphs that fit GUlliver's own width, not the server's 38
letters. So it gets history, bookmarks and the 80 columns' list of links like any
page. It is a fixed place on the start page, and a good first one: it works on every
Ultimate, without the Companion and without FrogFind. A link to
`idreamtin8bits.com/blogs/SLUG` on another page can go to the text as well (to
build with the fetch; a post older than the ten falls back to the gateway).

Possible later, on the server's side: all posts and not ten, the projects and the
files (`/api/applications-feed.json`) in the slim copy, and links kept in the texts.

**The BBS** (`bbs.idreamtin8bits.com`, port 6510 in PETSCII, 6500 in ASCII) is the same for
GUru: the first entry in its address book.

## The page as read (built 2026-12-27)

`src/gulliver/read.s` takes the page a byte at a time, as it comes from the
network, and keeps nothing but the tag or word it is in: the length of a page does
not matter. Out come two streams (`doc.inc`): text with codes for breaks,
paragraphs, headings, bold, italic, rules, list items, `<pre>`, links and their
ends; and the links' addresses. The title is kept apart. Letters the fonts do not
have become plain ones (an e with an accent an e, the euro sign EUR). About 140
cycles a byte: 100 KB in 14 seconds at 1 MHz, half of that on the C128 at 2 MHz, no
time worth naming with turbo.

`tests/gulliver/webread.py` is the same in Python; `make test-gulliver` compares
the two byte for byte (6502 emulator, seconds): small cases, whole pages and 400
damaged ones. Not yet: forms (a search field), the fonts' umlauts, "..." in the
picture texts for letters beyond ASCII.

The network on firmware 3.14d: the same commands as 3.15a, a read of 894 bytes at
most; GUlliver asks for 512, as gush's wget.

## Fetching (built 2026-12-27)

- `url.s`: a link joined with its page's address as browsers do (`//host`, `/path`,
  `../name`, `?query`, "." and ".." tidied); the scheme tells who takes it (http and
  https GUlliver, telnet GUru, Gopher GUlliver too, the others nobody). An https address
  becomes the gateway's (`UrlGate`: "http://HOST:8064/read?a=" or FrogFind's, and
  the address in its "%" form); that is then the page's own address, so the
  gateway's links join by the same rules. 254 letters at most.
- `http.s`: HTTP/1.0 over the Ultimate's TCP commands. It never waits for the page:
  `HttpStep` takes at most 512 bytes of what has come and hands them on, so the
  mouse and a stop button work meanwhile (connecting itself is one command, which
  the Ultimate answers when it is through or gives up). A redirect gives its
  address; the page of an error (404) is shown as browsers do.
- `body.s`: by the server's type: HTML to the reader, our own feed and posts through
  `feed.s`, other text and JSON as `<pre>`; files go to `down.s`.

`tests/gulliver/web.py` (in `make test-gulliver`): 205 checks with a made-up server,
its answers cut anywhere, slow, broken; `web.py --live URL` lets the same 6510 code
fetch from the real network through the PC. Tried so: our feed and a post,
FrogFind, example.com. Since then also through an Ultimate (HANDTESTS.md, 2026-12-31).
Not there: chunked answers (no server sent one to an HTTP/1.0 request so far).

## Laid out (built 2026-12-28)

`src/gulliver/lay.s` makes lines of the stream, a byte at a time as the reader does:
the first lines of a page show while the rest still comes, and for another width or
font the stream is taken from the REU again. A line is 8 bytes (`doc.inc`, LN_*):
where it begins, the style and the number of links there, its indent, its length.
So any line can be drawn alone, and 8192 of them fit in one bank of the REU.

- Lines break after a space, by the letters' measured widths; a word wider than the
  page is cut. All lines are of one height; one empty line between paragraphs, none
  at the top, none twice (but in `<pre>`).
- Lists are indented by their depth, a bullet stands before each item. A link, bold
  and headings go on over the end of a line.
- It knows no screen: the drawing part gives the width, the indent and the widths of
  the letters (40 and 80 columns, `<pre>` in the narrow font).

`tests/gulliver/weblay.py` is the same in Python; `lay.py` (in `make test-gulliver`)
compares the two for pages and random streams, and checks that no letter is lost and
no line too wide. About 185 cycles a byte, and the letters' widths on top.

## The program (first version, 2026-12-28)

`make gulliver` builds `build/gulliver/gulliver.cvt`, one file for the C64 and the C128
in 40 and 80 columns; from the next beta on
it is on `gulliver.d81` in the releases' folder `network`.

- `startpage.s`: the start page's links and changing them; `gulliver.s`: its top and end (HTML of its own, read like any page), menus, keys, clicks,
  the address box, redirects (5), and a history of 64 pages that go back to where
  they were. Everything goes on from appMain a piece at a time, so a page can be read,
  left or stopped while it comes.
- `page.s`: the page in the application's REU banks: text (64 KB, the rest is left out
  and GUlliver says so), addresses, lines, the history.
- `show.s`: 15 lines of 10 dots, the scroll bar, address and status line, with GEOS's
  own drawing routines; which links are where on the screen.

The fixed font (2026-12-30): text files and `<pre>` have letters of one width, in
GEOS's own font format, drawn by the kernal like any font (`tools/fonts/narrow4.py`):
4 dots in 40 columns, a design of its own, 8 dots in 80, gush's letters. So 74 and 75
letters fit in a line beside the scroll bar; longer lines go on in the next. Open: the
80 letters decided above (the scroll bar away for such a page?), and the menu item
that switches to the normal font.

Scrolling (2026-12-30) moves the picture and draws only the rows that come in
(`scroll.s`, show.s `ShowScroll`): in 40 columns the processor copies the bitmap, no
REU needed; in 80 the VDC copies in its own memory. A move of a screen or more, one
before the last is complete, or with more links than the table holds: all anew.

The look (the user, 2026-12-30: "more chrome and theme colour"; `theme.s`, `show.s`,
`icons.inc`): a title bar with the page's title beside the menu, buttons (back, forward,
load again, start page) and the address in a box (a click asks for another), the desktop's
scroll bar (an arrow a line, beside the thumb a page, the thumb as large as what is
shown), a status line; 15 lines of text (16 before). The colours are those of the theme
in use, read at the start from `SETTINGS.INI` and `THEMES/<name>.ini`: border, menubar,
titlebar with its style (stripes; solid; else plain), toolbar, desk (the scroll bar),
status. The page is black on white (the user); in a theme whose desk has light ink on dark
paper it takes the desk's colours. A theme's own palette is not used: the kernal gives
programs the Ultimate's. In 80 columns colour needs 64 KB of VDC RAM.
Links are underlined and not coloured: a line has 10 dots, a colour cell 8, so a colour
would run into the lines beside it.

Settings (2026-12-30, `marks.s`): the gateway is `[gulliver] gateway=` in
`data/gulliver/SETTINGS.INI`, without it the Companion's address, else FrogFind, and C= S searches through it
(`/?q=`). The favourites ("Favourites" above) are kept with a page's own address, also when it came
through the gateway. Read and written with GeoUltra's INI code; the folders come from `FE_FOLDER`.
While a file is in memory it lies in the background screen, whose contents wait in the
REU.

GUlliver's own pages (start, list, messages) are in the REU since 2026-12-30 (segment TEXTS),
which leaves about 1000 bytes.

Still to come: the side panel in 80 columns; a switch of screens while a page is open;
forms; German; saying so on a GEOS that is not GeoUltra. Tried on a U64 and a C128.

`tests/uci/gulliver.py 64|40|80`: in x64sc and x128 with the emulated Ultimate and a web server of its
own: an address typed, a page sent on, its lines as the model has them, scrolling, a
link, back, the end, a server that is not there. VICE's Ultimate answers a closed
connection without the two length bytes the firmware sends (0): `http.s` takes both.

## Gopher (2026-12-30)

`src/gulliver/gopher.s`; it goes through the same connection as web pages (`http.s`) and needs no
gateway. `gopher://HOST:PORT/TYPE SELECTOR`, port 70 when none is given. A menu becomes a page in
the fixed font, whose 76 letters a line in 40 columns hold the usual 70 after an icon of three
letters' width (the start page's technique, `starticons.inc`; lines without one begin as far in).
Links: texts (type 0, a page), menus (1, a folder), searches (7, a magnifier: a click asks for the
words, which stay in the address) and web addresses (h, a globe). Other types have a disk and
cannot be opened yet.
Addresses are kept and gone back to like those of web pages.

Checked: against a model in Python, menus cut off at any place, two real servers through the
6510 code on the PC (gopher.floodgap.com, sdf.org), and in the emulator with a server of
the test's own. On a U64 by the user, before it had icons (2026-12-30).

## Order of work

1. Fetch and read, tested on the PC against saved pages: the same pages through
   a small model in Python and through the 6510 code, compared.
2. Layout and display, scrolling, links, history, address line; 40 columns, then 80.
3. Start page, bookmarks, the search, the gateway's setting.
4. The groundwork of PROGRAMS.md: its folder, its settings, started as an image.
5. Gopher (done 2026-12-30); pictures through the gateway; downloads; saving as geoWrite and printing.

Tests use a web server on the PC with pages of our own; no test needs the
Internet. The emulated Ultimate has TCP, so this works without a U64.
