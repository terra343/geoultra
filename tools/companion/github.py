"""GeoUltra's releases on GitHub, only when the user asks for them.

HTTPS with certificate checks only, also after a redirect; answers are
bounded in size; a download is compared with the size and, where GitHub
gives one, the SHA-256 of its release page.
"""
import hashlib
import io
import json
import re
import ssl
import sys
import urllib.error
import urllib.request
from dataclasses import dataclass

from . import VERSION, archive
from .errors import DownloadError
from .i18n import _

API = "https://api.github.com/repos/xahmol/geoultra/releases?per_page=30"
FILES = "https://github.com/xahmol/geoultra/releases/download/"
PAGE = "https://github.com/xahmol/geoultra/releases"
_ASSET = re.compile(r"geoultra-(\d+\.\d+\.\d+(?:-[0-9a-z]+)?)-crt\.zip")


@dataclass
class Found:
    version: str
    date: str                           # YYYY-MM-DD
    beta: bool
    url: str
    size: int
    sha256: str                         # "" when GitHub gives none


class _HttpsOnly(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        if not newurl.lower().startswith("https://"):
            raise urllib.error.URLError("redirect to an address without HTTPS")
        return super().redirect_request(req, fp, code, msg, headers, newurl)


def tls():
    """Certificate and host name checked. The standalone programs for macOS
    and Linux have no certificates of their own Python: the build adds
    certifi's list (.github/workflows/companion.yml)."""
    context = ssl.create_default_context()
    if getattr(sys, "frozen", False):
        try:
            import certifi
            context.load_verify_locations(certifi.where())
        except ImportError:
            pass
    return context


def fetch(url, limit, step=None):
    """The bytes at an https URL, at most LIMIT."""
    if not url.startswith("https://"):
        raise DownloadError(_("Only addresses with HTTPS are used."))
    opener = urllib.request.build_opener(
        _HttpsOnly, urllib.request.HTTPSHandler(context=tls()))
    request = urllib.request.Request(url, headers={"User-Agent": "GeoUltra-Companion/" + VERSION})
    parts, done = [], 0
    try:
        with opener.open(request, timeout=20) as answer:
            while block := answer.read(65536):
                parts.append(block)
                done += len(block)
                if done > limit:
                    raise DownloadError(_("GitHub's answer is larger than expected."))
                if step:
                    step(done)
    except urllib.error.HTTPError as e:
        raise DownloadError(_("GitHub answered with error {code}. Try again later, or download "
                              "the release in a browser: {page}")
                            .format(code=e.code, page=PAGE)) from e
    except (OSError, ValueError, EOFError) as e:
        raise DownloadError(_("GitHub cannot be reached ({reason}).")
                            .format(reason=getattr(e, "reason", None) or e)) from e
    return b"".join(parts)


def newest(betas, get=fetch):
    """The newest release with an archive for the Companion, or None.
    BETAS: pre-releases count too."""
    try:
        releases = json.loads(get(API, 4 << 20))
        found = []
        for r in releases:
            if r.get("draft") or (r.get("prerelease") and not betas):
                continue
            for a in r.get("assets", []):
                m = _ASSET.fullmatch(a.get("name", ""))
                url = a.get("browser_download_url", "")
                size = a.get("size", 0)
                if m and url.startswith(FILES) and 0 < size <= archive.MAX_ZIP:
                    digest = a.get("digest") or ""
                    found.append((r["published_at"], Found(
                        m.group(1), r["published_at"][:10], bool(r.get("prerelease")), url, size,
                        digest[7:].lower() if digest.startswith("sha256:") else "")))
        return max(found, key=lambda f: f[0])[1] if found else None
    except (ValueError, TypeError, AttributeError, KeyError) as e:
        raise DownloadError(_("GitHub's list of releases is not as expected.")) from e


def download(found, step=None, get=fetch):
    """The Release of a Found, checked."""
    data = get(found.url, found.size, step)
    if len(data) != found.size or (found.sha256
                                   and hashlib.sha256(data).hexdigest() != found.sha256):
        raise DownloadError(_("The download is not complete or was changed on the way. "
                              "Nothing was installed."))
    release = archive.load(io.BytesIO(data), len(data))
    if release.version != found.version:
        raise DownloadError(_("The archive holds version {inside}, not {expected}. "
                              "Nothing was installed.")
                            .format(inside=release.version, expected=found.version))
    return release
