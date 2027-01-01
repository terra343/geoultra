# E-mail on GeoUltra (a first feasibility study)

Status: an idea for after 1.0, looked at on 2027-01-01; nothing is built or
decided. Asked for by Dean Thompson (Facebook, 2026-12-31). He suggested a plain
IMAP program on the Commodore, with
[Email OAuth 2.0 Proxy](https://github.com/simonrob/email-oauth2-proxy) on a PC for the login.

## In short

Technically feasible, about the kind of work GUru was: the network, the text and the
document parts exist. What decides is security: the line between the Commodore and the
PC is not encrypted. Dean's way keeps the real password off the Commodore and out of the
Companion, and is the one to follow if this is built.

## What is there

- TCP connections through the Ultimate (GUlliver, GUru); no encryption (TLS).
- UTF-8 to the GEOS characters, page layout, links, copying text: GUlliver.
- Saving as a geoWrite document, and the place box.

## What a mail program needs besides

- IMAP, a small part: LOGIN, EXAMINE/SELECT, FETCH of a few header lines, and of a
  message's text in pieces (`BODY.PEEK[...]<from.count>`), so a large message never has to
  come whole. POP3 is simpler, but its messages come whole, and folders are missing.
- MIME: the text part found, quoted-printable and base64 undone, encoded subject lines.
  HTML mail without a text part: through GUlliver's reader, or shown as plain text.
- Sending: SMTP with a login; a small editor for the text.

## The login: three ways

| Way | For | Against |
| --- | --- | --- |
| **A. The user's own proxy** (Dean's) | Apache-2.0, maintained (last change 2026-12-13), Windows, macOS and Linux; the login happens in the PC's browser, the tokens stay there; GeoUltra and the Companion hold no account | the user sets it up: a configuration file, and an OAuth client ID of their own per provider; by default it listens on the PC itself only, so it must be opened to the network |
| B. The Companion does the login | easiest for users | it then holds accounts: security upkeep for years. The user does not want that now |
| C. Straight to a mail server | no PC | needs a server without TLS: hardly any left, and the real password in the clear. Not to be offered |

With A, the password typed on the Commodore is not the account's: any password will do. But
it is no toy. The proxy uses it to encrypt the token, and whoever has it and can reach the
proxy can read and send the user's mail.

## Rules, if it is built

- Only a server in the home network can be entered; the manual says why.
- The password is asked for at each start, not saved. Hibernation and the task slots write
  memory to the stick: it must be wiped before, and asked for again.
- Messages are kept on the stick only when the user saves them.
- A public network (Dean's coffee shop) is not safe this way: anyone there can read the
  line. It needs a small network of one's own, with the proxy in it. A Companion for
  Android would be a program of its own, not an extension of this one.

## First steps, each useful alone

1. A trial on the PC: the proxy with one account, IMAP by hand from GUru or gush.
2. Reading only: folders, the list, a message's text, save as geoWrite.
3. Answering and sending.

## Open

- How many users would set up such a proxy? Ask before step 2.
- Whether the big providers keep allowing a user's own client ID.
