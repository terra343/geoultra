"""A gateway to the web for GUlliver (docs/design/GULLIVER.md): the C64 speaks
plain HTTP to it, it fetches the page, over HTTPS where needed, and answers with
simple HTML. The two addresses are FrogFind's, so that either can be used:

    /read?a=ADDRESS   the readable part of a page; other files as they are
    /?q=WORDS         a search: Wikipedia, Marginalia when there is a key, a link to FrogFind

What FrogFind (Action Retro, https://github.com/ActionRetro/FrogFind) does was the
example; the code is our own. Only computers of the home network are answered,
and no address inside that network is ever fetched: a page could otherwise make
this PC ask the router or a printer for something.
"""
import html
import http.client
import http.server
import ipaddress
import json
import re
import socket
import ssl
import threading
import urllib.parse
from html.parser import HTMLParser

from .errors import Refused
from .i18n import _
from .ultimate import home_and_version

PORT = 8064
AGENT = "GeoUltra-Companion/1.0 (gateway for GUlliver)"
FROGFIND = "http://frogfind.com/?q="
WIKIPEDIA = "https://%s.wikipedia.org"
MARGINALIA = "https://api2.marginalia-search.com/search?count=%d&query="    # (a free key: its makers' e-mail)
FOUND = 10                                      # results of each
PAGE_MAX, FILE_MAX = 4 << 20, 8 << 20           # bytes read of a page, of another file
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
LITTLE = 300                                    # letters: less left than this, and all is shown
BLOCK = KEEP - {"b", "i", "br"}
PLAIN = str.maketrans({"\u2018": "'", "\u2019": "'", "\u201a": "'", "\u201c": '"', "\u201d": '"', "\u201e": '"',
                       "\u2013": "-", "\u2014": "-", "\u2212": "-", "\u2010": "-", "\u2011": "-", "\u2026": "...",
                       "\u00a0": " ", "\u2009": " ", "\u202f": " ", "\u200b": "", "\u00ad": "", "\ufeff": "",
                       "\u2022": "*", "\u2192": "->", "\u2190": "<-"})


class GateError(Exception):
    pass


# --- fetching ------------------------------------------------------------------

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
            raise GateError("%s is not on the Internet." % host)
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


def fetch(address, resolve=outside, more=()):
    """(the address it was found at, its type, its character set, the data).
    MORE: headers of the first request alone (a key must not go anywhere else)."""
    more = dict(more)
    for _n in range(REDIRECTS + 1):
        url = urllib.parse.urlsplit(address)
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
                data = answer.read((PAGE_MAX if page else FILE_MAX) + 1)
                if answer.status >= 400 and (not page or kind == "application/json"):
                    raise GateError("The site answers: %d %s" % (answer.status, answer.reason))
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
        self.skipped, self.in_title, self.starts = [], False, []

    def link(self, to):
        """Where a link leads, through the gateway; "" for one that cannot be followed."""
        try:
            to = urllib.parse.urljoin(self.address, to.strip())
            url = urllib.parse.urlsplit(to)
        except ValueError:
            return ""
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
        if tag == "title":
            self.in_title = not self.title
        elif tag == "base" and attrs.get("href"):
            self.address = urllib.parse.urljoin(self.address, attrs["href"])
        elif tag == "img":
            text = (attrs.get("alt") or "").strip()
            if text:
                self.handle_data(" [%s] " % text)
        elif tag == "a":
            to = self.link(attrs.get("href") or "")
            self.open.append((tag, "a" if to else ""))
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
    title = reader.title or urllib.parse.urlsplit(address).hostname or ""
    if "<h1>" not in body:                      # (its name on top)
        body = "<h1>%s</h1>\n%s" % (html.escape(" ".join(title.translate(PLAIN).split()), quote=False), body)
    return page(title, body)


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


def marginalia(words, key, resolve=outside):
    """The same from Marginalia Search (small sites with much text)."""
    *_rest, data = fetch(MARGINALIA % FOUND + urllib.parse.quote(words), resolve, {"API-Key": key})
    return [(plain(hit["title"]) or hit["url"], hit["url"], plain(hit.get("description")))
            for hit in json.loads(data)["results"]]


def search(words, language="en", key="", resolve=outside):
    """The page with what was found; a service that does not answer is named."""
    words = " ".join(words.split())[:200]
    out = ["<h1>%s</h1>" % html.escape(words, quote=False)]
    asked = [("Marginalia", lambda: marginalia(words, key, resolve))] if key else []
    for name, ask in (*asked, ("Wikipedia", lambda: wikipedia(words, language, resolve))):
        out.append("<h2>%s</h2>" % name)
        try:
            found = ask()
        except (GateError, ValueError, KeyError, TypeError):
            out.append("<p>%s does not answer now." % name)
            continue
        out += ['<p><a href="/read?a=%s">%s</a><br>%s' % (urllib.parse.quote(address, safe=""),
                html.escape(title, quote=False), html.escape(text, quote=False)) for title, address, text in found]
        if not found:
            out.append("<p>Nothing found.")
    out.append('<h2>The whole web</h2>\n<p><a href="%s">Search with FrogFind</a>'
               % html.escape(FROGFIND + urllib.parse.quote_plus(words)))
    return page(words, "\n".join(out))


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
                        search(asked["q"][0], self.server.language, self.server.key, self.server.resolve))
        elif url.path == "/read" and asked.get("a"):
            to = asked["a"][0].strip()
            try:
                address, kind, charset, data = fetch(to if "://" in to else "http://" + to, self.server.resolve)
                if kind.startswith("text/") or kind == "application/xhtml+xml":
                    kind, data = "text/html; charset=utf-8", simple(address, charset, data, kind)
                self.answer(200, kind, data)
            except GateError as e:
                self.answer(502, "text/html; charset=utf-8", page("No page", "<h1>No page</h1>\n<p>%s</p>" % html.escape(str(e))))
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


class Gate:
    """The gateway, switched on until stop()."""

    def __init__(self, port=PORT, host="", resolve=outside, language="en", key=""):
        self.server = http.server.ThreadingHTTPServer((host, port), Handler)
        self.server.resolve, self.server.daemon_threads = resolve, True
        self.server.language, self.server.key = language, key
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
