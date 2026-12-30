"""The Companion's texts in the language in use.

The PO files (lang/companion-<language>.po) are read directly, so that a
corrected file counts at once and no msgfmt is needed (Python's gettext
only reads compiled files). A text that is missing, or marked fuzzy, is
shown in English.

    from .i18n import _, ngettext
"""
import ast
import gettext as _gettext
import locale
import os
import sys

# names as their speakers write them
LANGUAGES = {"en": "English", "de": "Deutsch", "nl": "Nederlands", "es": "Espa\u00f1ol", "it": "Italiano", "sv": "Svenska",
             "fr": "Fran\u00e7ais", "da": "Dansk", "no": "Norsk", "fi": "Suomi", "pl": "Polski"}

_texts = {}                             # msgid -> [msgstr, plural forms ...]
_plural = _gettext.c2py("n != 1")


def root():
    """The repository, or the same folders in the standalone program."""
    return getattr(sys, "_MEIPASS", None) or os.path.dirname(
        os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def folder():
    """The folder with the PO files."""
    return os.path.join(root(), "lang")


def read_po(path):
    """A PO file: {msgid: [msgstr, ...]}; the header's text under ""."""
    out = {}
    entry, field, fuzzy = {}, None, False

    def finish():
        if "msgid" in entry and (not fuzzy or entry["msgid"] == ""):
            forms = [entry[k] for k in sorted(k for k in entry if k.startswith("msgstr"))]
            if all(forms):
                out[entry["msgid"]] = forms
        entry.clear()

    with open(path, encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if line.startswith("#"):
                if field and field.startswith("msgstr"):
                    finish()
                    field, fuzzy = None, False
                if line.startswith("#,") and "fuzzy" in line:
                    fuzzy = True
                continue
            if not line:
                continue
            if not line.startswith('"'):
                word, _sep, line = line.partition(" ")
                if word in ("msgid", "msgctxt") and field and field.startswith("msgstr"):
                    finish()
                    fuzzy = False
                field = word
                entry[field] = ""
            entry[field] += ast.literal_eval(line.strip())
    finish()
    return out


def system_language():
    """The PC's language when there are texts for it, else English."""
    names = [os.environ.get(k, "") for k in ("LC_ALL", "LC_MESSAGES", "LANG")]
    try:
        names.append(locale.getlocale()[0] or "")       # (Windows: "German_Germany")
    except ValueError:
        pass
    for name in names:
        name = name.lower()
        for word, code in (("german", "de"), ("dutch", "nl"), ("spanish", "es"), ("italian", "it"), ("swedish", "sv"),
                           ("french", "fr"), ("danish", "da"), ("norwegian", "no"), ("nb", "no"), ("nn", "no"),
                           ("finnish", "fi"), ("polish", "pl")):
            if name.startswith(word):
                return code
        if name and name[:2] in LANGUAGES and not name[2:3].isalpha():
            return name[:2]
    return "en"


def use(language):
    """The texts in LANGUAGE ("en", "de"; "" or unknown: the PC's)."""
    global _texts, _plural
    if language not in LANGUAGES:
        language = system_language()
    _texts, _plural = {}, _gettext.c2py("n != 1")
    if language != "en":
        try:
            texts = read_po(os.path.join(folder(), "companion-%s.po" % language))
        except (OSError, ValueError, SyntaxError, KeyError):
            return "en"                 # (no file, or a damaged one: English)
        for line in texts.pop("", [""])[0].splitlines():
            if line.startswith("Plural-Forms:") and "plural=" in line:
                _plural = _gettext.c2py(line.split("plural=", 1)[1].rstrip("; "))
        _texts = texts
    return language


def _(text):
    forms = _texts.get(text)
    return forms[0] if forms else text


def ngettext(one, many, n):
    forms = _texts.get(one)
    i = _plural(n)
    if forms and i < len(forms):
        return forms[i]
    return one if n == 1 else many
