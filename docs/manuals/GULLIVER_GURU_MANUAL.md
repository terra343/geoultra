---
title: GUlliver-GUru manual
subtitle: "The web, Gopher and bulletin boards on GeoUltra. Beta"
---

<!-- toc -->
<ul>
<li><a href="#what-they-are">What they are</a>
</li>
<li><a href="#installing">Installing</a>
</li>
<li><a href="#gulliver">GUlliver</a>
<ul>
<li><a href="#which-pages-come">Which pages come</a></li>
<li><a href="#favourites">Favourites</a></li>
<li><a href="#the-right-mouse-button">The right mouse button</a></li>
<li><a href="#copy-and-save">Copy and save</a></li>
</ul></li>
<li><a href="#guru">GUru</a>
<ul>
<li><a href="#in-a-board">In a board</a></li>
<li><a href="#files-from-a-board">Files from a board</a></li>
</ul></li>
<li><a href="#when-something-does-not-work">When something does not work</a>
</li>
<li><a href="#use-of-ai">Use of AI</a>
</li>
</ul>
<!-- /toc -->

# What they are

**GUlliver** is a browser for the web and Gopher. **GUru** is a terminal for
bulletin boards (BBSes) that can be reached over the Internet. Both run on
GeoUltra and on GeoUltra128, there on both screens, and use the Ultimate's
network connection. They are in English.

Both are new and were tested on few machines. Keep copies of what matters to
you, and tell what goes wrong on
[GitHub](https://github.com/xahmol/geoultra/issues).

# Installing

You need GeoUltra with an Ultimate that has a network connection (a cable, or
Wi-Fi where the Ultimate has it). gush's command `ifconfig` shows whether it
has an address.

1. Copy `NETWORK.DNP`, from the folder `network` of the download, into the folder
   `GEOULTRA/apps` on the Ultimate's USB stick or SD card (on a C128
   `GEOULTRA128/apps`). Make the folder `apps` when it is not there.
2. Start the desktop again (*geos*, *GeoUltra*, *reboot*). The sidebar now has a line
   **Programs**, under the drives; *go*, *programs* does the same, also with two
   panes.
3. Click it: the programs are shown. Open **GUlliver** or **GUru**.

You do not need to mount the image, and no drive has to be free. It is only read, and
only while a program starts. With one image in `apps` the click shows its programs at once; with more,
the folder comes first.

The image can also be mounted on a drive, like any other, and the programs started or
copied from there. Keep both together then: GUlliver starts GUru for a board
and finds it only in the same place.

To upgrade, replace the image. Your favourites and settings are not in
it: they are in the folder `data` in GeoUltra's folder on the stick or card.

# GUlliver

![GUlliver's start page.](../images/gulliver-start.png)

*GUlliver's start page.*

The start page has a search, some places that work without a PC, and up to
six of your favourites. **Change this page**, at its end, lists its links: you
can change, move up or down, remove and add them, or restore the first ones. A click on
an underlined text opens it. The buttons under the
menu are: back, forward, load again and the start page. A click on the
address, or C= O, asks for another one.

| Key | |
| --- | --- |
| cursor up, down | a line; the mouse wheel moves three |
| SPACE, cursor right | a page down |
| cursor left | a page up |
| HOME | the top |
| left arrow | back |
| RUN/STOP | stops a page that comes |
| C= O | an address |
| C= S | a search |
| C= R | load again |
| C= B, C= F | back, forward |
| C= H | the start page |
| C= D | add this page to the favourites |
| C= L | show all favourites |
| C= A | select the whole page |
| C= C | copy |
| C= W | save the page for geoWrite |
| C= Q | quit |

## Which pages come

The Ultimate itself cannot open addresses with `https://`, and most sites have
no other. They go through a helper:

- **The GeoUltra Companion** on your PC. On its tab **Ultimates**, choose
  your Ultimate in the list and switch on **Web pages for GUlliver**. GUlliver
  then finds it by itself, as long as it runs. Pictures need it, and it lets
  you choose what a search asks. The Companion's manual tells more, also what
  to do when the PC's firewall blocks it.
- **FrogFind** without the Companion: a free service on the Internet that is
  often away. Pictures do not come through it. C= S then searches with
  FrogFind; the start page also has BoingSearch and Wiby, which need no PC.

geos > gateway sets an address of your own; empty means automatic.

A page is shown as text, headings, lists, links and pictures in black and
white. A table becomes a line for each row. What does not work: forms,
logins, pages that a program in the browser makes (YouTube, Google Maps), and
sites that check first whether you are a robot.

Pages with plain `http://` and Gopher need no helper.

**Pictures** are links in square brackets, `[A cat]`. A click loads one.
page > always show pictures loads them with each page.

## Favourites

C= D adds the page you see. **favourites > show all** lists them; **edit**
behind each changes its name, address and group, puts it on the start page or
takes it off, or removes it. An address of more than 60 letters cannot be
changed there. A group is a folder in the list. Bulletin boards can be
favourites too: GUru has the same list.

The list is an address book. At the first start it holds public bulletin
boards in three groups; if you had favourites already, they stay as they are.
**Address books**, at the end of the list, shows the others you have: a click
uses that one, in GUru too. A new one is empty or has our boards. They are in
`data/shared/books` in GeoUltra's folder. **remove** behind a book (in GUru D)
deletes it, file and all, after a question. To remove the one in use, change to
another one first.

## The right mouse button

A click with the right button, or C= and a click, opens a small menu for what
is under the pointer: a link, a picture, the address or the page. There you
copy an address, save what a link leads to, or save a picture for geoPaint.

## Copy and save

- **Copy:** drag over the text, or C= A for all of it, then C= C. A click on a
  picture selects it. Paste it in geoWrite or geoPaint. geoWrite sees new text
  on the clipboard only when it starts or after a desk accessory.
- **Save for geoWrite** (C= W): the page as a document, with the pictures that
  are loaded, at most 61 pages.
- **Downloads:** a link to a file asks where to save it.

![The box that asks for the place.](../images/gulliver-save.png)

*The box that asks for the place.*

The buttons at the top are the drives and the Ultimate's sticks and card. A
click on a folder opens it, `..` goes back. When a file with that name is
there, the box asks whether to replace it. A GEOS program (`.cvt`) saved on a
drive becomes a GEOS file. After a disk image saved on
a stick or the card, GUlliver offers to mount it, when a drive is free.

# GUru

![GUru's list of boards.](../images/guru-list.png)

*GUru's list of boards.*

The first board is our own, the others are the boards in your address book. A
click or its digit calls one. A group is a folder: a click opens it, DEL goes
back. The boards in the first address book are run by hobbyists: one may be
busy or gone. With the cursor keys or the mouse's wheel you
mark one; RETURN calls it. With more than nine, the
line under the list says which page you see ("Page 1 of 3"): cursor left and
right turn the page, a click on that line goes to the next one.

| Key | |
| --- | --- |
| C | calls another address, such as `bbs.example.com:6400`; without a number behind the colon it is 23 |
| N | a new board for the list |
| E | changes the marked one |
| D | removes it, after a question |
| + and - | move it up or down |
| B | the address books: another one, a new one, or remove one |
| Q | quits; back to GUlliver when GUru was started from there |

**E** shows the board's name, address, group (the folder it is in) and type. A letter changes each:

| Type | For |
| --- | --- |
| PETSCII or ANSI by itself | most boards |
| ANSI from the start | a board in ANSI that is not seen to be one |
| PETSCII, 80 columns | a board that sends 80 columns; it shows them on the C128's 80-column screen only |

A link to a board in GUlliver starts GUru too; when you hang up, you can go
back to that page.

## In a board

A board gets the whole screen. **RUN/STOP**, or the pointer at the top edge,
opens the menu:

| board > | |
| --- | --- |
| keep this board | adds it to the favourites |
| call another address | |
| hang up, to the list | |
| copy the screen | its text, to the clipboard |
| paste the text | sends the text on the clipboard as if you typed it, at most 4 KB; RUN/STOP stops it |
| look back | what has gone by, see below |
| save the session | the text since the call (the last 64 KB), as a text file |
| receive with XMODEM | a file, see below |
| receive with Punter | a file, see below |
| send RUN/STOP | the key itself, for boards that use it |
| this board in ANSI | the PC's screen, or PETSCII again |
| boards in 80 columns | for PETSCII boards with 80 columns; on the 80-column screen only |

**PETSCII and ANSI:** PETSCII boards show as on a Commodore. A board in ANSI
is seen by itself in most cases, and shows with 80 columns: on the 40-column
screen in narrow letters.

**Look back:** turn the mouse's wheel up, or use the menu. The cursor keys and
the wheel go through the text, HOME and CLR go to its beginning and end.
RUN/STOP or a click shows the board again; it waits meanwhile. The text has no
colours.

**The right mouse button** opens a small menu for what is under the pointer:
a board in the list, a board's screen, or a web address on it, which you can
copy or open in GUlliver. Opening it hangs up. It is also recognised without
`http://` in front, such as `example.com/files`.

**The keyboard** is as on a C64 in small letters: C= and a letter gives the
graphic signs, C= and a digit a colour. In ANSI C= is the Control key,
and the left arrow key is ESC (the C128's own ESC key works too).

## Files from a board

1. Choose the file on the board, and XMODEM or Punter as its protocol. Many
   PETSCII boards have Punter, most others XMODEM. YMODEM, ZMODEM and
   Multi-Punter are not there.
2. When the board says that it waits, open the menu and choose
   **receive with XMODEM** or **receive with Punter**.
3. Choose the place and type the name. The top row shows how much has come.
   RUN/STOP stops it.

A file that does not come whole is deleted. With XMODEM a file can be
longer than it was, by up to 127 bytes, or 1023 when the board sends blocks of
1 KB; programs and disk images do not mind. After you
stop a file with Punter, the board needs some seconds until it goes on.

GUru cannot send files yet.

# When something does not work

- **"This page did not come":** check the address and the Ultimate's network
  connection.
- **"The gateway does not answer":** is the Companion on, with the switch set?
  Does the PC's firewall let it answer? Is the PC in the same network, not in
  a guest network?
- **A board shows wrong signs:** try board > this board in ANSI, or a board's
  own choice of screen when you log in.
- **A file with Punter or XMODEM does not start:** the board has to wait for
  it first, and the protocol must be the same on both sides.

# Use of AI

GUlliver, GUru and this manual were written with Claude (Anthropic), as all of
GeoUltra; the README tells more.
