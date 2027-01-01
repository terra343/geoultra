"""A gateway to the web for GUlliver (docs/design/GULLIVER.md): the C64 speaks
plain HTTP to it, it fetches the page, over HTTPS where needed, and answers with
simple HTML. The two addresses are FrogFind's, so that either can be used:

    /read?a=ADDRESS   the readable part of a page; other files as they are
    /get?a=ADDRESS    whatever it is, as it is ("save the original picture")
    /pic?a=ADDRESS    a picture in a page, black and white and small (picture()); &w=BYTES a line
    /?q=WORDS         a search: the service chosen in the Companion or BoingSearch, Wikipedia, Wiby

What FrogFind (Action Retro, https://github.com/ActionRetro/FrogFind) does was the
example; the code is our own. Only computers of the home network are answered,
and no address inside that network is ever fetched: a page could otherwise make
this PC ask the router or a printer for something.
"""
import concurrent.futures
import hashlib
import html
import http.client
import http.server
import io
import ipaddress
import json
import re
import socket
import socketserver
import ssl
import tempfile
import threading
import urllib.parse
from html.parser import HTMLParser

from .errors import Refused
from .i18n import _
from .settings import FREE, searches
from .ultimate import home_and_version

PORT = 8064
AGENT = "GeoUltra-Companion/1.0 (gateway for GUlliver)"
FROGFIND = "http://frogfind.com/?q="
BOING = "http://boingsearch.com/?q="             # (the whole web, for old computers; by Nihirash, open source)
WIBY = "https://wiby.me/json/?q="               # (made for programs to use: its "About")
WIKIPEDIA = "https://%s.wikipedia.org"
MARGINALIA = "https://api2.marginalia-search.com/search?count=%d&query="    # (a free key: its makers' e-mail)
BRAVE = "https://api.search.brave.com/res/v1/web/search?text_decorations=false&count=%d&q="
SERVICES = {"boing": "BoingSearch", "wikipedia": "Wikipedia", "wiby": "Wiby",
            "brave": "Brave Search", "marginalia": "Marginalia", "searxng": "SearXNG"}  # their names
ABOUT = {"brave": "https://brave.com/search/api/", "marginalia": "https://about.marginalia-search.com/article/api/",
         "searxng": "https://docs.searxng.org/admin/installation-docker.html"}
FOUND = 10                                      # results of each
PAGE_MAX, FILE_MAX = 4 << 20, 8 << 20           # bytes read of a page, of a picture
# no text begins with such a byte among its first eight, but in UTF-16 (http.s Look)
FILE_BYTES = re.compile(rb"(?!\xff\xfe|\xfe\xff).{0,7}[\x00-\x08\x0e-\x1f]", re.S)
PIECE = 16 << 10                                # a download is passed on in pieces of this
REDIRECTS, WAIT = 5, 20                         # wait: seconds without an answer
KEEP = {"h1", "h2", "h3", "h4", "h5", "h6", "p", "br", "hr", "ul", "ol", "li", "dl", "dt", "dd",
        "b", "i", "pre", "blockquote"}
SAME = {"strong": "b", "em": "i", "cite": "i", "tr": "p", "figcaption": "p", "div": "p", "section": "p",
        "article": "p", "main": "p", "tt": "i"}
SKIP = {"script", "style", "noscript", "template", "svg", "math", "iframe", "object", "select", "button",
        "textarea", "nav", "aside", "footer", "form", "video", "audio", "canvas"}
EMPTY = {"br", "hr", "img", "input", "meta", "link", "wbr", "source", "col", "area", "base", "embed", "track"}
# parts that are menus and the like by their class or id ("vector-dropdown")
ROLES = {"navigation", "menu", "menubar", "search", "complementary", "contentinfo", "dialog"}
ASIDE = {"nav", "navigation", "navbar", "navbox", "menu", "dropdown", "sidebar", "breadcrumb", "breadcrumbs", "toc",
         "share", "sharing", "social", "cookie", "cookies", "noprint", "editsection", "references", "reflist"}
CHECKS = ("just a moment", "client challenge", "attention required", "are you a robot", "verify you are human",
          "privacy gate", "access denied")      # titles of pages that stand before a site
LITTLE = 300                                    # letters: less left than this, and all is shown
SMALL, PLAIN_ALT = 32, 120                      # dots: smaller is an icon; without a description
PIC_WIDE, PIC_ROWS, ROW = 37, 15, 10            # a picture: bytes a line, lines of text high, dots each
LINK_MAX = 150                                  # a picture's address longer than this gets a short name
LONG, LONG_MAX = {}, 5000                       # those: name -> address, while the Companion runs
PIXELS = 40_000_000                             # a larger one is refused
BLOCK = KEEP - {"b", "i", "br"}
PLAIN = str.maketrans({"\u2018": "'", "\u2019": "'", "\u201a": "'", "\u201c": '"', "\u201d": '"', "\u201e": '"',
                       "\u2013": "-", "\u2014": "-", "\u2212": "-", "\u2010": "-", "\u2011": "-", "\u2026": "...",
                       "\u00a0": " ", "\u2009": " ", "\u202f": " ", "\u200b": "", "\u00ad": "", "\ufeff": "",
                       "\u2022": "*", "\u2192": "->", "\u2190": "<-"})


class GateError(Exception):
    status = 0                                  # the site's own answer, when there was one


# --- fetching ------------------------------------------------------------------

class Inside(GateError):
    """HOST is in the network at home."""

    def __init__(self, host):
        super().__init__("%s is not on the Internet." % host)
        self.host = host


def outside(host, port):
    """An address of HOST on the Internet; one inside the network is refused.
    The connection goes to this very address: a second look-up could differ."""
    try:
        found = socket.getaddrinfo(host, port, type=socket.SOCK_STREAM)
    except (OSError, UnicodeError) as e:
        raise GateError("There is no site %s." % host) from e
    for *_rest, address in found:
        ip = ipaddress.ip_address(address[0].split("%")[0])
        ip = getattr(ip, "ipv4_mapped", None) or ip
        if not ip.is_global or ip.is_multicast:
            raise Inside(host)
    return found[0][4][0]


def connection(url, resolve):
    secure = url.scheme == "https"
    try:
        port = url.port or (443 if secure else 80)
    except ValueError as e:
        raise GateError("This is no web address.") from e
    made = (http.client.HTTPSConnection if secure else http.client.HTTPConnection)(url.hostname, port, timeout=WAIT)
    sock = socket.create_connection((resolve(url.hostname, port), port), WAIT)
    if secure:
        try:
            sock = ssl.create_default_context().wrap_socket(sock, server_hostname=url.hostname)
        except (OSError, ValueError):
            sock.close()
            raise
    made.sock = sock
    return made


def fetch(address, resolve=outside, more=(), strict=False, give=None):
    """(the address it was found at, its type, its character set, the data).
    MORE: headers of the first request alone (a key must not go anywhere else).
    STRICT: a page that says what went wrong is an error too.
    GIVE: called with a file's type and the answer to read it from, as large as it is;
    the data is then None. Without it a file is at most FILE_MAX."""
    more = dict(more)
    for _n in range(REDIRECTS + 1):
        try:
            url = urllib.parse.urlsplit(address)
            _port = url.port                    # (ValueError: "http://[", "http://a:b")
        except ValueError as e:
            raise GateError("This is no web address.") from e
        if url.scheme not in ("http", "https") or not url.hostname:
            raise GateError("This is no web address.")
        path = urllib.parse.quote(url.path or "/", safe="/%:@!$&'()*+,;=~-._")
        if url.query:
            path += "?" + urllib.parse.quote(url.query, safe="/%:@!$&'()*+,;=~-._?")
        try:
            con = connection(url, resolve)
            try:
                con.request("GET", path, headers={"User-Agent": AGENT, "Accept": "text/html, */*;q=0.5",
                                                  "Accept-Encoding": "identity", "Connection": "close", **more})
                more = {}
                answer = con.getresponse()
                to = answer.getheader("Location")
                if answer.status in (301, 302, 303, 307, 308) and to:
                    address = urllib.parse.urljoin(address, to)
                    continue
                kind = answer.headers.get_content_type()
                page = kind.startswith("text/") or kind in ("application/xhtml+xml", "application/json")
                if give and not page and answer.status < 400:
                    give(kind, answer)
                    return address, kind, None, None
                if give and kind in ("text/html", "text/plain") and answer.status < 400 and FILE_BYTES.match(answer.peek(8)[:8]):
                    give("application/octet-stream", answer)    # (sent without a type, or as text: .cvt, .prg)
                    return address, "application/octet-stream", None, None
                data = answer.read((PAGE_MAX if page else FILE_MAX) + 1)
                if answer.status >= 400 and (strict or not page or kind == "application/json"):
                    error = GateError("The site answers: %d %s" % (answer.status, answer.reason))
                    error.status = answer.status
                    raise error
            finally:
                con.close()
        except (OSError, http.client.HTTPException) as e:
            raise GateError("%s does not answer (%s)." % (url.hostname, e)) from e
        if page:
            data = data[:PAGE_MAX]              # (a longer one as far as it goes)
        elif len(data) > FILE_MAX:
            raise GateError("The file is larger than %d MB." % (FILE_MAX >> 20))
        return address, kind, answer.headers.get_content_charset(), data
    raise GateError("The site sends from one address to the next.")


# --- a page made simple ----------------------------------------------------------

class Reader(HTMLParser):
    """The page as text and the few kinds of tags GUlliver shows; the contents of
    <article> or <main> by themselves too, when there are any."""

    def __init__(self, address, all_parts=False):
        super().__init__(convert_charrefs=True)
        self.all_parts = all_parts              # (menus too)
        self.address, self.title = address, ""
        self.out, self.open, self.parts = [], [], []    # parts: (start, end) of an article in out
        self.skipped, self.in_title, self.starts, self.to, self.ended = [], False, [], "", ""

    def link(self, to):
        """Where a link leads, through the gateway; "" for one that cannot be followed."""
        try:
            to = urllib.parse.urljoin(self.address, to.strip())
            url = urllib.parse.urlsplit(to)
        except ValueError:
            return ""
        if url.scheme == "gopher" and url.hostname:
            return to
        if url.scheme not in ("http", "https") or not url.hostname:
            return ""
        here = urllib.parse.urlsplit(self.address)
        if url.fragment and url[:4] == here[:4]:        # (a place in this page)
            return ""
        return "/read?a=" + urllib.parse.quote(urllib.parse.urlunsplit((*url[:4], "")), safe="")

    def beside(self, tag, attrs):
        """Is it a part beside the text: hidden, or a menu?"""
        if "hidden" in attrs or attrs.get("aria-hidden") == "true":
            return True
        if self.all_parts or tag in ("html", "body", "main", "article"):
            return False
        names = ("%s %s" % (attrs.get("class") or "", attrs.get("id") or "")).lower().split()
        return attrs.get("role") in ROLES or any(
            re.split("[-_]+", n)[-1] in ASIDE and not n.startswith(("has-", "with-", "no-")) for n in names)

    def image(self, attrs):
        """A picture: its description in brackets, a link that loads it. In a link, that
        one ends for it and goes on after it."""
        text = " ".join((attrs.get("alt") or "").split())
        sizes = [int(attrs[k]) for k in ("width", "height") if re.fullmatch("[0-9]{1,5}", attrs.get(k) or "")]
        source = attrs.get("src") or ""
        if not source or source.startswith("data:"):    # (loaded later by a program: where from?)
            source = attrs.get("data-src") or (attrs.get("data-srcset") or attrs.get("srcset") or "").strip().split(" ")[0]
        to = self.link(source).replace("/read?", "/pic?", 1) if source else ""
        if len(to) > LINK_MAX:                  # (GUlliver's addresses end at 254, its own part too)
            address = urllib.parse.unquote(to.split("=", 1)[1])
            to = "/pic?n=" + hashlib.sha256(address.encode()).hexdigest()[:16]
            if len(LONG) >= LONG_MAX:
                LONG.pop(next(iter(LONG)), None)
            LONG[to[7:]] = address
        kind = urllib.parse.urlsplit(source).path.lower()[-4:]
        if kind in (".svg", ".ico") or (sizes and min(sizes) < SMALL) or (
                not text and "alt" in attrs and (kind == ".gif" or max(sizes, default=PLAIN_ALT) < PLAIN_ALT)):
            to = ""                             # (an icon, an ornament, or a drawing in SVG)
        if not to:
            if text:
                self.handle_data(" [%s] " % text)
            return
        within = self.to if any(kept == "a" for _tag, kept in self.open) else ""
        if within:
            self.out.append("</a>")
        if self.out and self.out[-1] == "</a>":
            self.out.append(" ")
        self.out.append('<a href="%s">' % html.escape(to))
        self.handle_data("[%s]" % ("picture" if within and text else text or "picture"))
        self.out.append("</a>")
        self.out.append(" ")
        if within:                              # (the description stands for what the link was)
            self.out.append('<a href="%s">' % html.escape(within))
            if text:
                self.handle_data(text)

    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        if self.skipped:
            if tag == self.skipped[-1]:
                self.skipped.append(tag)
            return
        if tag in SKIP or (tag not in EMPTY and self.beside(tag, attrs)):
            if tag not in EMPTY:
                self.skipped.append(tag)
            return
        if tag == self.ended and (tag == "a" or attrs.get("class")) and not any(t == "pre" for t, _kept in self.open):
            self.out.append(" ")                # (labels in a row, kept apart by the style sheet only)
        self.ended = ""
        if tag == "title":
            self.in_title = not self.title
        elif tag == "base" and attrs.get("href"):
            self.address = urllib.parse.urljoin(self.address, attrs["href"])
        elif tag == "img":
            self.image(attrs)
        elif tag == "a":
            to = self.link(attrs.get("href") or "")
            self.open.append((tag, "a" if to else ""))
            self.to = to
            if to:
                self.out.append('<a href="%s">' % html.escape(to))
        elif tag in EMPTY:
            if tag in KEEP:
                self.out.append("<%s>" % tag)
        else:
            if tag in ("article", "main"):
                self.starts.append((tag, len(self.out)))
            if tag in ("td", "th"):
                self.out.append(" ")
            kept = SAME.get(tag, tag if tag in KEEP else "")
            self.open.append((tag, kept))
            if kept:
                self.out.append("<%s>" % kept)

    def handle_endtag(self, tag):
        if self.skipped:
            if tag == self.skipped[-1]:
                self.skipped.pop()
            return
        self.ended = tag if tag in ("a", "span") else ""
        if tag == "title":
            self.in_title = False
        if tag not in [t for t, _kept in self.open]:
            return
        while True:                             # (what was left open inside ends here too)
            was, kept = self.open.pop()
            if kept:
                self.out.append("</%s>" % kept)
            if was == tag:
                break
        if self.starts and self.starts[-1][0] == tag:
            self.parts.append((self.starts.pop()[1], len(self.out)))

    def handle_data(self, data):
        if self.skipped:
            return
        self.ended = ""
        if self.in_title:
            self.title += data
            return
        if not any(t == "pre" for t, _kept in self.open):
            data = " ".join(data.split()).join((" " if data[:1].isspace() else "", " " if data[-1:].isspace() else ""))
        self.out.append(html.escape(data.translate(PLAIN), quote=False))

    def text(self):
        """The largest article when it holds a good part of the page, else all."""
        size = [len(s) if s[:1] != "<" else 0 for s in self.out]
        whole = sum(size)
        best = max(self.parts, key=lambda p: sum(size[p[0]:p[1]]), default=None)
        if best and sum(size[best[0]:best[1]]) * 4 >= whole:
            return tidy(self.out[best[0]:best[1]])
        return tidy(self.out)


def tidy(out):
    """Without tags around nothing, and one space where there were several."""
    done, pre = [], 0
    for piece in out:
        pre += (piece == "<pre>") - (piece == "</pre>")
        if pre and piece != "<pre>":            # (every space counts there)
            done.append(piece)
        elif piece[:1] != "<":
            last = done[-1] if done else "<"
            if piece[:1] == " " and last[-1:] in " >" and last not in ("</a>", "</b>", "</i>"):
                piece = piece.lstrip(" ")
            if piece:
                done.append(piece)
        elif piece[:2] == "</" and done and done[-1].split(" ")[0].rstrip(">") == "<" + piece[2:-1]:
            done.pop()                          # (opened and closed at once)
        else:
            done.append(piece)
    # a paragraph's end is the start of the next, and one without text is none
    text = "".join("<p>" if p == "</p>" else "" if p in ("</li>", "</dt>", "</dd>") else p for p in done)
    text = re.sub(r"(<p>\s*)+(?=<(/?(h[1-6]|ul|ol|dl|pre|blockquote)|li|dt|dd|hr|p)>|$)", "", text)
    text = re.sub(r"(<li>|<dt>|<dd>|<blockquote>)(<p>)+", r"\1", text)
    return re.sub(r"(?<!\n)<(%s)>" % "|".join(sorted(BLOCK)), r"\n<\1>", text).strip()


def page(title, body):
    title = html.escape(" ".join(title.translate(PLAIN).split()), quote=False)
    return ("<html><head><title>%s</title></head><body>\n%s\n</body></html>\n" % (title, body)).encode()


def once(m):
    """A picture whose description is the text beside it (a card's title): "[picture]"."""
    near = [re.sub("<[^>]*>", "\n", t) for t in (m.string[max(0, m.start() - 400):m.start()], m.string[m.end():m.end() + 400])]
    said = any(m[2] == line.strip() for t in near for line in t.split("\n"))
    return m[1] + ("[picture]" if said else "[%s]" % m[2]) + "</a>"


def simple(address, charset, data, kind="text/html"):
    """The page DATA, fetched at ADDRESS, as simple HTML."""
    if not charset:
        head = data[:2048].lower().replace(b'"', b"").replace(b"'", b"")
        at = head.find(b"charset=")
        charset = head[at + 8:].split(b">")[0].split(b" ")[0].split(b";")[0].strip(b"/ ").decode("latin1") if at >= 0 else ""
    try:
        text = data.decode(charset or "utf-8")
    except (LookupError, UnicodeDecodeError, ValueError):
        text = data.decode("utf-8" if charset else "cp1252", "replace")
    if kind not in ("text/html", "application/xhtml+xml"):
        return page(address, "<pre>%s</pre>" % html.escape(text.translate(PLAIN), quote=False))
    for all_parts in (False, True):
        reader = Reader(address, all_parts)
        reader.feed(text)
        reader.close()
        body = reader.text()
        if len(re.sub("<[^>]*>", "", body)) >= LITTLE:
            break                               # (else a menu may be all there is)
    body = re.sub(r'(<a href="/pic[^"]*">)\[([^<]*)\]</a>', once, body)
    title = reader.title or urllib.parse.urlsplit(address).hostname or ""
    letters = len(re.sub("<[^>]*>", "", body))
    if any(c in title.lower() for c in CHECKS) and letters < 4 * LITTLE:
        body = note(address, "This site first wants to know who is there: a check for robots, or a consent. "
                    "GUlliver cannot give that, and the gateway does not go around it.") + body
    elif letters < LITTLE and re.search(r"<script\b", text, re.IGNORECASE):
        body = note(address, "There is hardly any text in this page. Often that means that it is made by a program in "
                    "the browser (JavaScript) or wants a login, which GUlliver does not have.") + body
    if "<h1>" not in body:                      # (its name on top)
        body = "<h1>%s</h1>\n%s" % (html.escape(" ".join(title.translate(PLAIN).split()), quote=False), body)
    return page(title, body)


def note(address, text):
    """What the gateway itself has to say about a page that is as good as empty."""
    host = html.escape(urllib.parse.urlsplit(address).hostname or "", quote=False)
    return "<h1>%s</h1>\n<p><b>%s</b>\n<p>What it sent:\n" % (host, text)


# --- a picture ------------------------------------------------------------------------

def picture(data, wide=PIC_WIDE):
    """A picture file as GUlliver shows it: "GP", its bytes a line, its height in lines of
    text (10 dots each), then the dots, a bit each, 1 is ink. WIDE: the bytes a line that
    fit; more than 40: the C128's 80 columns, whose dots are half as wide."""
    try:
        from PIL import Image, ImageOps
    except ImportError as e:
        raise GateError("For pictures the Companion needs Pillow (pip install pillow).") from e
    twice = 2 if wide > 40 else 1
    try:
        with Image.open(io.BytesIO(data)) as im:
            if im.width * im.height > PIXELS:
                raise GateError("The picture is too large.")
            im.draft("RGB", (wide * 16, PIC_ROWS * ROW * 2))    # (a JPEG: read smaller at once)
            im = ImageOps.exif_transpose(im).convert("RGBA")
    except GateError:
        raise
    except Exception as e:                      # (Pillow's many: a file that is damaged or none)
        raise GateError("This is no picture the Companion can read.") from e
    paper = Image.new("RGBA", im.size, "white")
    paper.alpha_composite(im)
    grey = paper.convert("L")
    scale = min(1, wide * 8 / twice / grey.width, PIC_ROWS * ROW / grey.height)
    size = max(1, round(grey.width * scale * twice)), max(1, round(grey.height * scale))
    grey = ImageOps.autocontrast(grey.resize(size, Image.Resampling.LANCZOS), cutoff=1)
    line, rows = min(wide, (size[0] + 7) // 8), min(PIC_ROWS, (size[1] + ROW - 1) // ROW)
    whole = Image.new("1", (line * 8, rows * ROW), 1)
    whole.paste(grey.convert("1"), (0, 0))      # (Floyd and Steinberg's dots)
    return b"GP" + bytes((line, rows)) + bytes(255 - b for b in whole.tobytes())


# --- a search ------------------------------------------------------------------------

def plain(text):
    return " ".join(html.unescape(re.sub("<[^>]*>", "", str(text or ""))).translate(PLAIN).split())


def wikipedia(words, language, resolve=outside):
    """[(title, address, text)], from Wikipedia's own search service."""
    site = WIKIPEDIA % (language if re.fullmatch("[a-z]{2,3}", language) else "en")
    *_rest, data = fetch(site + "/w/api.php?action=query&list=search&format=json&srlimit=%d&srsearch=%s"
                         % (FOUND, urllib.parse.quote(words)), resolve)
    return [(plain(hit["title"]), site + "/wiki/" + urllib.parse.quote(hit["title"].replace(" ", "_")),
             plain(hit["snippet"])) for hit in json.loads(data)["query"]["search"]]


def wiby(words, resolve=outside):
    """The same from Wiby: small sites as they were made in the web's first years."""
    *_rest, data = fetch(WIBY + urllib.parse.quote(words), resolve, strict=True)
    return [(plain(hit["Title"]) or hit["URL"], hit["URL"], plain(hit.get("Snippet")))
            for hit in json.loads(data) if hit.get("URL")][:FOUND]


def boing(words, resolve=outside):
    """The same from BoingSearch (the whole web), read from its page of results: it has no other
    form. Never its "premium" search: its maker pays for each of those."""
    *_rest, data = fetch(BOING + urllib.parse.quote(words), resolve, strict=True)
    found, text = [], data.decode("utf-8", "replace")
    for title, address, more in re.findall(
            r'<h3>(.*?)</h3>.*?<a href="(https?://[^"]+)">\[Full version\]</a>.*?<small>(.*?)</small>', text, re.DOTALL):
        address = html.unescape(address)
        if address not in [a for _t, a, _m in found]:
            found.append((plain(title) or address, address, plain(more)))
    if not found and "Search results for" not in text:
        raise GateError("This is not its page of results.")
    return found[:FOUND]


def marginalia(words, key, resolve=outside):
    """The same from Marginalia Search (small sites with much text)."""
    *_rest, data = fetch(MARGINALIA % FOUND + urllib.parse.quote(words), resolve, {"API-Key": key}, strict=True)
    return [(plain(hit["title"]) or hit["url"], hit["url"], plain(hit.get("description")))
            for hit in json.loads(data)["results"]]


def brave(words, key, resolve=outside):
    """The same from Brave Search (the whole web). Nothing of it is kept: its terms."""
    *_rest, data = fetch(BRAVE % FOUND + urllib.parse.quote(words), resolve, {"X-Subscription-Token": key}, strict=True)
    return [(plain(hit["title"]) or hit["url"], hit["url"], plain(hit.get("description")))
            for hit in (json.loads(data).get("web") or {}).get("results", [])]


def searxng(words, address, language, resolve=outside):
    """The same from a SearXNG server of the user's own, which may be in the home network:
    its address alone is let through, not where it might send on to."""
    address = (address if "://" in address else "http://" + address).rstrip("/")
    try:
        own = urllib.parse.urlsplit(address)
        own = own.hostname, own.port or (443 if own.scheme == "https" else 80)
    except ValueError as e:
        raise GateError("This is no web address.") from e

    def there(host, port):
        if (host, port) != own:
            return resolve(host, port)
        try:
            return socket.getaddrinfo(host, port, type=socket.SOCK_STREAM)[0][4][0]
        except (OSError, UnicodeError) as e:
            raise GateError("There is no site %s." % host) from e
    *_rest, data = fetch(address + "/search?format=json&language=%s&q=%s" % (
        language if re.fullmatch("[a-z]{2,3}", language) else "auto", urllib.parse.quote(words)), there, strict=True)
    return [(plain(hit["title"]) or hit["url"], hit["url"], plain(hit.get("content")))
            for hit in json.loads(data)["results"][:FOUND]]


def ask(service, words, language, web, resolve=outside):
    """What a service finds; WEB is the settings' web_search."""
    if service == "wikipedia":
        return wikipedia(words, language, resolve)
    if service == "searxng":
        return searxng(words, web["searxng"], language, resolve)
    if service in FREE:
        return {"boing": boing, "wiby": wiby}[service](words, resolve)
    return {"brave": brave, "marginalia": marginalia}[service](words, web[service], resolve)


def try_out(service, web, language="en", resolve=outside):
    """A search to see if the service works; Refused with the reason in the user's words."""
    name = SERVICES[service]
    try:
        ask(service, "commodore", language, web, resolve)
    except GateError as e:
        if service == "searxng" and e.status == 403:
            raise Refused(_("This SearXNG does not give its results to programs yet: add json to the formats under "
                            "search: in its settings.yml, and start it again.")) from e
        if e.status in (401, 403, 404, 422) and service != "searxng":
            raise Refused(_("{service} does not accept this key.").format(service=name)) from e
        if e.status in (429, 503):
            raise Refused(_("{service} takes no more searches now: too many at once, or this key's are used up."
                            ).format(service=name)) from e
        raise Refused(_("{service} does not answer: {reason}").format(service=name, reason=e)) from e
    except (ValueError, KeyError, TypeError, AttributeError) as e:
        raise Refused(_("What answers there is not {service}.").format(service=name)) from e


def search(words, language="en", web=None, resolve=outside, alone=""):
    """The page with what the ticked services found, in the user's order, or ALONE did; the
    others are a link each. One that does not answer is named."""
    words, web = " ".join(words.split())[:200], web or searches()
    asked = [alone] if alone in web["order"] and web.get(alone, "-") else web["on"]

    def tried(service):
        try:
            return ask(service, words, language, web, resolve)
        except (GateError, ValueError, KeyError, TypeError, AttributeError):
            return None
    with concurrent.futures.ThreadPoolExecutor(len(asked)) as together:
        results = list(together.map(tried, asked))
    out = ["<h1>%s</h1>" % html.escape(words, quote=False)]
    for service, found in zip(asked, results):
        name = SERVICES[service]
        out.append("<h2>%s</h2>" % name)
        if found is None:
            out.append("<p>%s does not answer now." % name)
        elif not found:
            out.append("<p>Nothing found.")
        out += ['<p><a href="/read?a=%s">%s</a><br>%s' % (urllib.parse.quote(address, safe=""),
                html.escape(title, quote=False), html.escape(text, quote=False)) for title, address, text in found or ()]
    quoted = urllib.parse.quote_plus(words)
    out.append("<h2>Search elsewhere</h2>\n<ul>")
    out += ['<li><a href="%s">%s</a>' % (html.escape(address), name) for address, name in
            [("/?with=%s&q=%s" % (k, quoted), SERVICES[k]) for k in web["order"] if k not in asked and web.get(k, "-")]
            + [(FROGFIND + quoted, "FrogFind")]]
    return page(words, "\n".join(out) + "</ul>")


# --- the server --------------------------------------------------------------------

class Handler(http.server.BaseHTTPRequestHandler):
    server_version, sys_version = "GeoUltra-Companion", ""
    timeout = WAIT                              # (a client that says nothing)

    def answer(self, status, kind, data, more=()):
        self.send_response(status)
        for key, value in (("Content-Type", kind), ("Content-Length", str(len(data))), ("Connection", "close"), *more):
            self.send_header(key, value)
        self.end_headers()
        self.wfile.write(data)

    def pass_on(self, kind, source):
        """A file as it comes. What goes wrong on the way ends the connection: GUlliver
        sees from the length that the file is not whole."""
        self.close_connection = True
        length = source.length
        if length is None:                      # (it comes in chunks: whole here first, or it is an error)
            whole = tempfile.SpooledTemporaryFile(8 << 20)
            try:
                while data := source.read1(PIECE):
                    whole.write(data)
            except (OSError, http.client.HTTPException) as e:
                raise GateError("The file did not come to its end.") from e
            length = whole.tell()
            whole.seek(0)
            source = whole
        self.send_response(200)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(length))
        self.send_header("Connection", "close")
        self.end_headers()
        try:
            while data := (source.read1 if hasattr(source, "read1") else source.read)(PIECE):
                self.wfile.write(data)
        except (OSError, http.client.HTTPException):
            pass

    def send_on(self, address):
        """To the page itself: GUlliver then asks for it without the gateway."""
        self.send_response(302)
        self.send_header("Location", urllib.parse.quote(address, safe="/%:@!$&'()*+,;=~-._?[]"))
        self.send_header("Content-Length", "0")
        self.end_headers()

    def do_GET(self):
        ip = ipaddress.ip_address(self.client_address[0].split("%")[0])
        if (getattr(ip, "ipv4_mapped", None) or ip).is_global:
            self.close_connection = True
            return                              # (not from the home network: no word)
        self.server.asked = True
        url = urllib.parse.urlsplit(self.path)
        asked = urllib.parse.parse_qs(url.query)
        if url.path == "/" and asked.get("q"):
            self.answer(200, "text/html; charset=utf-8",
                        search(asked["q"][0], self.server.language, self.server.web, self.server.resolve,
                               asked.get("with", [""])[0]))
        elif url.path == "/read" and asked.get("a"):
            to = asked["a"][0].strip()
            try:
                address, kind, charset, data = fetch(to if "://" in to else "http://" + to, self.server.resolve,
                                                     give=self.pass_on)
                if data is None:
                    return
                if address.startswith("http://") and kind in ("text/plain", "application/json"):
                    self.send_on(address)       # (GUlliver reads these itself)
                    return
                if kind.startswith("text/") or kind == "application/xhtml+xml":
                    kind, data = "text/html; charset=utf-8", simple(address, charset, data, kind)
                self.answer(200, kind, data)
            except GateError as e:
                if isinstance(e, Inside) and to.startswith("http://") and urllib.parse.urlsplit(to).hostname == e.host:
                    self.send_on(to)            # (the Ultimate can go there without us)
                    return
                self.answer(502, "text/html; charset=utf-8", page("No page", "<h1>No page</h1>\n<p>%s</p>" % html.escape(str(e))))
        elif url.path in ("/pic", "/get") and (asked.get("a") or asked.get("n")):
            address = asked["a"][0].strip() if asked.get("a") else LONG.get(asked["n"][0], "")
            if url.path == "/get":
                try:
                    *_rest, data = fetch(address, self.server.resolve, give=self.pass_on, strict=True)
                    if data is not None:        # (a page, or a text)
                        self.answer(200, "application/octet-stream", data)
                except GateError as e:
                    self.answer(502, "text/html; charset=utf-8", page("No file", "<h1>No file</h1>\n<p>%s</p>" % html.escape(str(e))))
                return
            wide = (asked.get("w") or [""])[0]
            try:
                *_rest, data = fetch(address, self.server.resolve)
                self.answer(200, "application/x-gu-picture", picture(
                    data, min(int(wide), 80) if re.fullmatch("[1-9][0-9]?", wide) else PIC_WIDE))
            except GateError as e:
                self.answer(502, "text/html; charset=utf-8", page("No picture", "<p>%s</p>" % html.escape(str(e))))
        elif url.path == "/":
            self.answer(200, "text/html; charset=utf-8", page(
                "GeoUltra Companion", "<h1>GeoUltra Companion</h1>\n<p>The gateway to the web for GUlliver works.</p>"))
        else:
            self.answer(404, "text/html; charset=utf-8", page("No page", "<h1>No page</h1>"))

    def log_message(self, *_args):
        pass                                    # (what is read is nobody's business)


def own_address(ultimate):
    """This PC's address as the Ultimate at ULTIMATE (a name or an address) can
    reach it: the one the way there starts from. Nothing is sent."""
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
        s.connect((ultimate, 80))
        return s.getsockname()[0]


def tell(stick, address):
    """The gateway's ADDRESS (host:port) for GUlliver, on GeoUltra's stick, for the C64 and
    the C128. A file of the Companion's own: GUlliver never writes it, and the
    Companion never writes GUlliver's settings."""
    homes = [home_and_version(stick, name)[0] for name in ("GEOULTRA", "GEOULTRA128")]
    if not any(homes):
        raise Refused(_("There is no GEOULTRA folder on this Ultimate yet."))
    for home in filter(None, homes):
        stick.write_gateway(home, ("[gulliver]\r\nformat=1\r\ngateway=http://%s\r\n" % address).encode())


class Server(http.server.ThreadingHTTPServer):
    def server_bind(self):
        """As http.server's, without asking the network for this computer's full name: nothing here
        uses it, and on macOS the answer can take so long that the window stands still."""
        socketserver.TCPServer.server_bind(self)
        self.server_name, self.server_port = self.server_address[:2]


class Gate:
    """The gateway, switched on until stop()."""

    def __init__(self, port=PORT, host="", resolve=outside, language="en", web=None):
        self.server = Server((host, port), Handler)
        self.server.resolve, self.server.daemon_threads = resolve, True
        self.server.language, self.server.web = language, web
        self.server.asked = False
        self.port = self.server.server_address[1]
        threading.Thread(target=self.server.serve_forever, daemon=True).start()

    @property
    def asked(self):
        """Has anything come through yet? (No: a firewall may keep it out.)"""
        return self.server.asked

    def stop(self):
        self.server.shutdown()
        self.server.server_close()
