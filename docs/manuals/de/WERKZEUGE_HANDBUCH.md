---
title: GeoUltra-PC-Werkzeuge
subtitle: "Version 0.9.7 (Release Candidate 1): geosdisk, gwtool, gwgen, gptool, mkappsdnp, mkgeosfont"
lang: de
---

*Diese Übersetzung des englischen Handbuchs (TOOLS_MANUAL) wurde mit KI (Claude) erstellt; maßgeblich ist das englische Original. Sie gehört zu Version 0.9.7 (Release Candidate 1).*

<!-- toc -->
<ul>
<li><a href="#über-diese-werkzeuge">Über diese Werkzeuge</a>
</li>
<li><a href="#geosdisk-geos-disk-images">geosdisk: GEOS-Disk-Images</a>
</li>
<li><a href="#gwtool-geowrite-dokumente">gwtool: geoWrite-Dokumente</a>
<ul>
<li><a href="#befehle">Befehle</a></li>
<li><a href="#word-docx">Word (docx)</a></li>
<li><a href="#aus-word-fromdocx">Aus Word (fromdocx)</a></li>
<li><a href="#markdown-md-frommd">Markdown (md, frommd)</a></li>
<li><a href="#postscript-ps">PostScript (ps)</a></li>
<li><a href="#was-eine-konvertierung-ändert">Was eine Konvertierung ändert</a></li>
<li><a href="#einschränkungen">Einschränkungen</a></li>
<li><a href="#quellen">Quellen</a></li>
</ul></li>
<li><a href="#gwgen-geowrite-dokumente-aus-einer-beschreibung">gwgen: geoWrite-Dokumente aus einer Beschreibung</a>
</li>
<li><a href="#gptool-geopaint-bilder">gptool: geoPaint-Bilder</a>
<ul>
<li><a href="#befehle-1">Befehle</a></li>
<li><a href="#das-format">Das Format</a></li>
<li><a href="#geprüft">Geprüft</a></li>
</ul></li>
<li><a href="#mkappsdnp-ein-anwendungs-image">mkappsdnp: ein Anwendungs-Image</a>
</li>
<li><a href="#mkgeosfont-geos-zeichensätze-aus-outline-schriften">mkgeosfont: GEOS-Zeichensätze aus Outline-Schriften</a>
</li>
<li><a href="#mkpointer-ein-eigener-mauszeiger">mkpointer: ein eigener Mauszeiger</a>
</li>
</ul>
<!-- /toc -->

# Über diese Werkzeuge

GeoUltra kommt mit einigen Programmen für den PC (Windows, macOS, Linux),
die außerhalb des C64 mit GEOS-Dateien helfen: Disk-Images anlegen und
füllen, geoWrite-Dokumente mit Word, Markdown und PostScript austauschen,
geoPaint-Bilder in PNG und zurück umwandeln, ein Anwendungs-Image bauen und
GEOS-Zeichensätze und Mauszeiger erzeugen. Sie liegen im Ordner `tools/` des Repositorys
(mit den Modulen, die sie benutzen, `localcfg.py`, `mkfont.py` und
`fonts/`); die Skripte für den eigenen Build und die Tests von GeoUltra
liegen in `tools/dev/`.

**Was gebraucht wird:** Python 3.11 oder neuer. **Pillow**
(`pip install pillow`) für Bilder (gptool, Bilder in gwtool, mkgeosfont).
gwtool und gptool schreiben eine neue D64 oder D81 mit **c1541** von VICE
(aus dem PATH oder dem Ordner `VICE_BIN` in `.env`); geosdisk braucht keine
anderen Programme. **ghostscript** (`ps2pdf`) macht aus PostScript ein PDF.

Sie werden aus dem Ordner des Repositorys gestartet:

    python3 tools/geosdisk.py list apps.d81

Allen gemeinsam:

- **Disk-Images**: D64, D71, D81 und DNP (CMD Native, mit Ordnern: Ein Name
  kann seinen Ordner mitführen, `Writing/Letter`). GEOS erlaubt „/“ in einem
  Dateinamen: Auf einer D64, D71 oder D81 gilt ein Name, wie er ist
  (`MONTH/YEAR`); auf einer DNP, wo „/“ Ordner trennt, als `\/` eingeben,
  wie in gush (`Photos/MONTH\/YEAR`).
- **CVT**: das Format von GEOS Convert, eine Datei, die eine ganze
  GEOS-Datei enthält. Der Ultimate bewahrt GEOS-Dateien in dieser Form auf,
  und GeoUltra wandelt sie beim Kopieren auf ein Laufwerk um.
- **Namen** sind so wie im Verzeichnis des Images: Groß- und Kleinschreibung
  zählt. Namen mit Leerzeichen in Anführungszeichen setzen.

# geosdisk: GEOS-Disk-Images

    tools/geosdisk.py new IMAGE [--name=NAME] [--id=XY] [--tracks=N]
    tools/geosdisk.py list IMAGE
    tools/geosdisk.py add IMAGE SOURCE [SOURCE ...] [--folder=PATH] [--replace] [--seq]
    tools/geosdisk.py extract IMAGE [NAME ...] [--out=DIR]
    tools/geosdisk.py delete IMAGE NAME [NAME ...]
    tools/geosdisk.py rename IMAGE OLD NEW
    tools/geosdisk.py mkdir IMAGE PATH
    tools/geosdisk.py resize IMAGE.dnp --tracks=N [--out=NEW.dnp]
    tools/geosdisk.py build RECIPE.toml
    tools/geosdisk.py pack ARCHIVE.lnx SOURCE [SOURCE ...]

- **new** erzeugt ein leeres GEOS-Disk-Image des Typs, auf den sein Name
  endet (`.d64`, `.d71`, `.d81`, `.dnp`; eine DNP hat `--tracks=N` Spuren zu
  64 KB, 2-255, Standard 8). Es ist sofort eine GEOS-Diskette: GEOS und
  GeoUltra müssen sie nicht erst konvertieren.
- **list** zeigt jede Datei mit ihrem GEOS-Typ, ihrer Struktur, Klasse,
  ihrem Datum und ihrer Größe.
- **add** bringt Dateien auf ein Image: eine CVT-Datei; eine Datei aus einem
  anderen Image (`other.d81:Name`, `apps.dnp:Writing/geoWrite`); jede Datei
  eines Lynx-Archivs (`.lnx` oder eine Datei daraus, `x.lnx:NAME`); oder
  eine einfache Datei (als PRG, mit `--seq` als SEQ), benannt nach der
  Datei. `--folder=PATH` legt sie in einen Ordner einer DNP; `--replace`
  ersetzt eine Datei desselben Namens.
- **extract** schreibt GEOS-Dateien als CVT-Dateien und einfache als `.prg`
  oder `.seq` (alle Dateien, wenn kein Name angegeben ist) nach `--out=DIR`
  (Standard: der aktuelle Ordner).
- **delete**, **rename** (die Datei bleibt in ihrem Ordner), **mkdir** (ein
  Ordner auf einer DNP).
- **resize** gibt einer DNP eine andere Zahl von Spuren (2-255, je 64 KB),
  wie GeoUltra es tut, wenn es eine mit `,tracks=N` einlegt: größer, die
  neuen Spuren sind frei; kleiner nur, wenn keine Datei hinter der neuen
  letzten Spur liegt (es meldet, bis zu welcher Spur Dateien liegen).
  `--out` schreibt ein neues Image und lässt das alte, wie es war. Das
  Löschen von Dateien gibt Blöcke dort frei, wo sie liegen, eine Diskette
  kann also auch nach einem Aufräumen noch abgelehnt werden; ihre Dateien
  dann auf eine neue, kleinere DNP kopieren.
- **build** macht eine ganze DNP aus einem Rezept (das Format von mkappsdnp,
  siehe unten).
- **pack** schreibt Dateien in ein Lynx-Archiv (GEOS-Dateien darin als
  CVTs), wie GEOS-Archive im Internet oft aufbewahrt werden.

Images können auch aus einer **G64** gelesen werden (einem GCR-Disk-Image:
gelesen als seine D64, auch Originale mit geschützten Spuren, wie VICE sie
liest; ein nicht lesbarer Sektor wird gemeldet) und aus **.gz**- und
**.zip**-Dateien heraus (`x.zip:inner.d64`).

Beispiele:

    tools/geosdisk.py new FONTS.DNP --tracks=8 --name="System fonts"
    tools/geosdisk.py add FONTS.DNP "fonts/English/Roma.cvt" "fonts/English/Mykonos.cvt"
    tools/geosdisk.py add work.d81 "GeoCalc.d64:GEOCALC" geowrite.cvt
    tools/geosdisk.py extract archive.zip:apps.d64 --out=apps
    tools/geosdisk.py resize apps.dnp --tracks=80 --out=apps-80.dnp

Die beiden ersten erzeugen das Image der Systemzeichensätze von GeoUltra
(siehe „Systemzeichensätze“ in docs/manuals/de/GEOULTRA_HANDBUCH.md):
`FONTS.DNP` nach `GEOULTRA` auf dem Stick kopieren.

# gwtool: geoWrite-Dokumente

`tools/gwtool.py` liest am PC geoWrite-Dokumente aus einem Disk-Image und
schreibt Dokumente für geoWrite 2.x: Es konvertiert Dokumente von geoWrite
1.x, fügt mehrere Dokumente zu einem zusammen und tauscht Dokumente in beide
Richtungen mit Word und Markdown aus. Python 3; zum Schreiben einer D64 oder
D81 dient `c1541` von VICE; Bilder aus Word oder Markdown brauchen Pillow.

## Befehle

    tools/gwtool.py list IMAGE
    tools/gwtool.py convert IMAGE OUT [NAME ...] [--fonts]
    tools/gwtool.py merge IMAGE OUT NEWNAME NAME [NAME ...] [--fonts] [--start=N]
    tools/gwtool.py docx IMAGE OUT.docx NAME [NAME ...] [--page-breaks=records] [--start=N]
    tools/gwtool.py fromdocx IN.docx OUT NAME [--wide]
    tools/gwtool.py md IMAGE OUT.md NAME [NAME ...] [--page-breaks=records]
    tools/gwtool.py frommd IN.md OUT NAME [--wide] [--font=NAME]
    tools/gwtool.py ps IMAGE OUT.ps NAME [NAME ...] [--letter] [--fonts=DIR] [--bitmap] [--de] [--clock=Y-M-D-H-M]

- **IMAGE**: eine D64, D71, D81 oder DNP. Auf einer DNP kann ein Name seinen
  Ordner enthalten: `Writing/Letter`.
- **OUT**: ein neues `.d64`- oder `.d81`-Image (erzeugt mit `c1541`, aus dem
  PATH oder `~/.local/opt/vice-3.10/bin`); ein schon vorhandenes Image (D64,
  D71, D81 oder DNP: Die Dokumente werden hinzugefügt, eines desselben
  Namens wird ersetzt); oder sonst ein Ordner, der pro Dokument eine
  CVT-Datei bekommt (für GEOS-Konverter oder `c1541 -geoswrite`).
- **list** zeigt jedes geoWrite-Dokument: seine Version (1.x oder 2.x),
  seine Seiten und Bilder.
- **convert** macht aus den genannten Dokumenten (allen, wenn kein Name
  angegeben ist) Dokumente für geoWrite 2.x; Dokumente in 2.x werden
  kopiert, wie sie sind.
- **merge** fügt die genannten Dokumente in der angegebenen Reihenfolge zu
  einem 2.x-Dokument mit dem Namen NEWNAME zusammen: ihre Seiten
  hintereinander, ihre Bilder neu nummeriert. Jedes Dokument beginnt auf
  einer neuen Seite.
- **\-\-fonts** kopiert auch die Zeichensatzdateien, die die Dokumente
  benutzen (auf IMAGE über die Zeichensatz-ID gefunden), sodass geoWrite sie
  zeigt, wie sie waren.
- **\-\-start=N** (merge) setzt die erste Seitenzahl, die geoWrite druckt.

Beispiel: die zwanzig Teile einer Schularbeit in einem Dokument, das
Inhaltsverzeichnis zuerst, Seitenzahlen ab 3:

    tools/gwtool.py merge "g03 geowrite.d64" bigbrother.d64 "Big Brother" \
        "Big Brother Inh." "Big Brother 0" "Big Brother 1" ... "Big Brother 18" \
        --fonts --start=3

## Word (docx)

`docx` schreibt ein Dokument (oder mehrere, zuerst wie mit `merge`
zusammengefügt) als Word-Dokument; 1.x-Dokumente werden unterwegs
konvertiert. Pakete sind nicht nötig (tools/gwdocx.py schreibt die .docx
selbst). Übernommen wird:

- **Text und Absätze:** Zeilenumbrüche werden zu Absätzen, TAB zu einem
  Tabulator, Seitenumbrüche von geoWrite zu Seitenumbrüchen in Word.
  `--page-breaks=records` beginnt außerdem jede geoWrite-Seite auf einer
  neuen Word-Seite (für Dokumente, deren Teile jeweils auf einer neuen Seite
  begannen, etwa ein zusammengefügtes).
- **Lineale:** linker und rechter Rand, der Einzug der ersten Zeile,
  Tabulatoren (auch dezimale), Ausrichtung (links, zentriert, rechts,
  Blocksatz), Zeilenabstand (1, 1,5, 2).
- **Zeichensätze und Stile:** jeder GEOS-Zeichensatz als ähnlich aussehende
  Windows-Schrift (University: Century Gothic, California: Arial, Roma:
  Times New Roman, Cory und Commodore: Courier New, Dwinelle: Old English
  Text MT; andere mit ihrem GEOS-Namen), die Größe mit dem 0,9-Fachen der
  GEOS-Größe in Punkt (GEOS-Größen sind Punkte von 1/80 Zoll); fett, kursiv,
  unterstrichen, Kontur, hochgestellt, tiefgestellt, revers (weiß auf
  schwarz).
- **Seite:** A4, der Textbereich 6 oder 8 Zoll breit wie in geoWrite,
  zentriert; `--start=N` die erste Seitenzahl.
- **Kopfzeile, Fußzeile, Bilder:** als Kopf- und Fußzeile in Word; Bilder
  als PNG mit 80 dpi (noch nicht an einem Dokument mit Bildern ausprobiert).

Einschränkungen: Word umbricht den Text mit seinen eigenen Schriften neu,
Zeilen und Seiten enden also anderswo; Zeichen außerhalb von ASCII, die ein
GEOS-Zeichensatz anstelle anderer zeichnet, kommen als das ASCII-Zeichen
heraus.

## Aus Word (fromdocx)

`fromdocx` macht aus einem Word-Dokument ein neues Dokument NAME für
geoWrite 2.1 (tools/docxgw.py). Die Formatvorlagen von Word werden beachtet
(Dokumentstandards, die Absatz- und Zeichenvorlagen, die Schriften des
Word-Designs, Nummerierung):

- **Zeichensätze:** Jede Word-Schrift wird zu einer der eigenen
  Zeichensatzfamilien von GeoUltra auf Laufwerk E (Times, Cambria, Georgia:
  GU Serif; Courier, Consolas: GU Mono; Arial, Calibri und die meisten
  anderen: GU Sans; ...), in der nächstliegenden vorhandenen Größe (9 bis 24
  Punkte, das 1,11-Fache der Punktgröße in Word); fett, kursiv,
  unterstrichen, Kontur, hochgestellt und tiefgestellt.
- **Absätze:** Ränder, erste Zeile, bis zu 8 Tabulatoren (links und
  dezimal), Ausrichtung, Zeilenabstand 1, 1,5 oder 2; Abstand nach einem
  Absatz als Leerzeile; Listenpunkte mit „- “ oder ihrer Nummer; eine
  Tabellenzeile als eine Zeile mit ihren Zellen an Tabulatoren;
  Seitenumbrüche.
- **Bilder:** mit Dithering in Schwarzweiß bei 80 dpi, höchstens so breit
  wie der Text. **Kopf- und Fußzeile:** ihr Text.
- **Text:** ASCII; Buchstaben mit Akzenten verlieren die Akzente,
  typografische Anführungszeichen und Striche werden zu einfachen, alles
  andere zu „?“ (in einer Warnung gezählt).
- `--wide`: 8 Zoll Text statt 6.

geoWrite bewahrt eine Seite pro Datensatz auf und umbricht Seiten selbst
neu: Das neue Dokument einmal öffnen und file > update wählen.

Beispiel:

    tools/gwtool.py fromdocx letter.docx letter.d64 "Letter"

## Markdown (md, frommd)

`md` schreibt ein Dokument (mehrere: zuerst zusammengefügt, wie bei `merge`)
als Markdown (tools/gwmd.py); `frommd` macht aus einem Markdown-Text ein
neues Dokument für geoWrite 2.1 (tools/mdgw.py), aufgebaut wie bei
`fromdocx`.

Von geoWrite nach Markdown:

- **Überschriften:** Ein Absatz, der ganz in einer größeren Größe als der
  Fließtext steht (der Größe des meisten Texts), ist eine Überschrift: die
  größte Größe `#`, die nächste `##` und so weiter.
- **Stile:** fett `**`, kursiv `*`, unterstrichen `<u>`, hochgestellt und
  tiefgestellt `<sup>` `<sub>`; Text in einem Zeichensatz mit fester Breite
  (GU Mono, Commodore, Cory) als `code`, ganze Absätze davon als Codeblock.
- **Listen und Tabellen:** Absätze, die mit „- “ oder „1. “ beginnen,
  bleiben Listenpunkte; zwei oder mehr Zeilen hintereinander mit derselben
  Zahl von Tabulatoren werden zu einer Tabelle, die erste Zeile zu ihrem
  Kopf.
- **Bilder:** PNG-Dateien mit 80 dpi in einem Ordner
  (`OUT_files/picture1.png`) neben der Markdown-Datei, verknüpft mit
  `![...]`.
- **Seitenumbrüche:** `<!-- pagebreak -->` (unsichtbar, wenn das Markdown
  angezeigt wird); `--page-breaks=records` fügt bei jeder geoWrite-Seite
  einen ein.
- **Kopf- und Fußzeile:** als Kommentare am Anfang und am Ende.
- Zeichensätze, Größen (außer bei Überschriften), Ausrichtung, Ränder und
  Tabulatorpositionen haben in Markdown keine Form und werden nicht
  geschrieben.

Von Markdown nach geoWrite:

- `#` bis `######` und unterstrichene Überschriften (`===`, `---`): GU Sans
  fett mit 24, 18 und 14 Punkten für die Ebenen 1 bis 3, 12 darunter; der
  Fließtext GU Sans 12 (`--font=NAME` setzt eine andere Familie über den
  Namen einer Word-Schrift, z. B. `--font=Times` für GU Serif).
- Absätze (Zeilen verbunden; zwei Leerzeichen oder `\` am Ende einer Zeile
  sind ein Zeilenumbruch); `**bold**`, `*italic*`, `` `code` ``, `<u>`,
  `<sup>`, `<sub>`; Links als ihr Text mit der Adresse in Klammern.
- Listen (`-`, `*`, `+`, `1.`), auch verschachtelt und mit `[ ]` / `[x]`;
  Blockzitate (eingerückt, kursiv); Codeblöcke (eingezäunt oder eingerückt,
  GU Mono); Tabellen (Zellen an Tabulatoren, der Kopf fett); eine Trennlinie
  als zentriertes „\* \* \*“.
- Bilder `![text](file.png)` neben der Markdown-Datei; Adressen im Web
  werden nicht abgerufen.
- Seitenumbrüche: `<!-- pagebreak -->`, `\pagebreak` oder `\newpage` in
  einer eigenen Zeile.
- Durchgestrichenes (`~~`) hat keinen GEOS-Stil und entfällt; andere
  HTML-Tags werden weggelassen; ein YAML-Block am Anfang wird übersprungen.

Beispiele:

    tools/gwtool.py md bigbrother.d64 bigbrother.md "Big Brother"
    tools/gwtool.py frommd README.md readme.d64 "ReadMe" --font=Times

## PostScript (ps)

`ps` schreibt das Dokument (mehrere: zuerst zusammengefügt, wie bei `merge`)
als PostScript-Datei, so umbrochen, wie geoWrite es umbricht, sodass Zeilen
und Seiten dort enden, wo sie in geoWrite enden (tools/gwps.py).
`ps2pdf OUT.ps` macht ein PDF daraus; jeder PostScript-Drucker druckt sie.

    tools/gwtool.py ps "g03 geowrite.d64" letter.ps "Letter"
    ps2pdf letter.ps

- **Zeichensätze:** Die LaserWriter-Zeichensätze und die GU-Zeichensätze von
  GeoUltra (Zeichensatz-IDs 27-37: LW_Roma oder GU Serif, LW_Cal oder GU
  Sans, LW_Barrows oder GU Mono und die übrigen) werden als echter Text zu
  den eigenen Schriften des Druckers: Times, Helvetica, Courier, Avant
  Garde, Bookman, Helvetica Narrow, New Century Schoolbook, Palatino, Zapf
  Chancery, Symbol, Zapf Dingbats, fett und kursiv, wo das Dokument es hat.
  Jedes Wort steht dort, wo geoWrite es hinsetzt, und ist an die Breite
  angepasst, die es in geoWrite hat.
- Jeder andere Zeichensatz wird aus seinen eigenen Bitmap-Zeichen
  gezeichnet, mit 80 Punkten pro Zoll wie auf dem Drucker des C64, mit fett,
  unterstrichen, revers, kursiv und Kontur, wie GEOS sie zeichnet. gwtool
  sucht die Zeichensatzdateien auf IMAGE, dann in `--fonts=DIR`
  (CVT-Dateien), dann unter den GU-Zeichensätzen von GeoUltra
  (`build/fonts`, erzeugt mit `make fonts`). Ein nirgends gefundener
  Zeichensatz wird im Systemzeichensatz gezeichnet, mit einer Warnung.
- **\-\-bitmap** zeichnet auch die LW- und GU-Zeichensätze aus ihren
  Bitmaps: Das Dokument sieht genau so aus wie auf dem Drucker des C64, ohne
  echten Text.
- BSW (der Systemzeichensatz, ID 0) und BSW128 (der von GEOS 128, ID 128)
  werden im eigenen Systemzeichensatz von GeoUltra gezeichnet, der die
  Breiten von BSW hat.
- Bilder werden gezeichnet, wie sie sind, mit 80 Punkten pro Zoll.
- Die Seite: 480 oder 640 Punkte breit (6 oder 8 Zoll) und so hoch wie die
  Seitenhöhe des Dokuments, zentriert auf A4 (`--letter`: US Letter). Kopf-
  und Fußzeile werden auf jeder Seite gezeichnet, nicht auf einer
  Titelseite.
- **Schlüsselwörter**, wie geoWrite sie beim Drucken ausfüllt: DATE, TIME
  und PAGE in der Kopf- oder Fußzeile (Großbuchstaben, irgendwo im Text)
  werden zu „December 10, 2026“, „3:07 PM“ und der Seitenzahl (die
  Startseite des Dokuments + der Index der Seite). **\-\-de**: DATUM, ZEIT
  und SEITE des deutschen geoWrite („10. Dezember 2026“, „15:07“).
  **\-\-clock=Y-M-D-H-M**: diese Zeit statt der jetzigen. gwgen benutzt
  `--de` bei `charset = "de"`.

Verglichen mit geoWrite: tests/print/psref.py druckt ein Dokument mit
geoWrite 2.1 auf GeoUltra (VICE, GU Epson FX-80) und vergleicht jede Seite
Punkt für Punkt mit dem PostScript von gwtool, von ghostscript gerendert
(mit `--bitmap`, wo das Dokument LW- oder GU-Zeichensätze hat, da der
Drucker Bitmaps bekommt). Zwei Dokumente, alle Seiten gleich (2026-11-19):
das Handbuch von GeoUTools (11 Seiten: die Systemzeichensätze, fett,
unterstrichen, Kontur, Tabulatoren, Bilder) und ein eigenes Testdokument (3
Seiten: eine Kopf- und eine Fußzeile; Text links, zentriert, rechts und im
Blocksatz; Zeilenabstand 1,5 und 2; GU Serif, Sans und Mono mit 10-24 Punkt
in einer Zeile gemischt; revers und kursiv; dezimale Tabulatoren; ein
hängender Einzug; BSW128). Was der Vergleich über geoWrite gelehrt hat: 2
Punkte Durchschuss unter jeder Zeile, bei Abstand 1,5 und 2 der zusätzliche
Platz über dem Text; die Höhe einer Zeile kommt von den Zeichensätzen, die
Zeichen darauf haben; ein Leerzeichen, das über den rechten Rand geht,
beendet die Zeile und behält sein Wort; Bilder werden zwischen den Rändern
auf eine Kachel zentriert, 2 Reihen nach oben in die Zeile darüber; die
Reihe der Unterstreichung ist nur der Strich; ein reverses Leerzeichen wird
normal gezeichnet; der Textkörper beginnt bei der Höhe der Kopfzeile, und
die Fußzeile endet bei der Seitenhöhe, die der Infoblock der Datei enthält;
ein Dokument „Write Image V2.0“ wird als Seite von 480 Punkten gedruckt,
welche Ränder es auch hat (deshalb schreiben `fromdocx --wide` und
`frommd --wide` von gwtool jetzt V2.1). Noch nicht geprüft: echter Text
gegen einen LaserWriter, andere Bitmap-Zeichensätze als die GU- und
Systemzeichensätze, hochgestellt und tiefgestellt.

## Was eine Konvertierung ändert

Eine Seite von geoWrite 1.x beginnt mit einem Lineal von 20 Byte (Ränder und
8 Tabulatoren) ohne Escape-Code; eine Seite in 2.x beginnt mit einem
Lineal-Escape von 27 Byte, das den Rand der ersten Zeile (den linken Rand),
Zeilenabstand und Ausrichtung sowie reservierte Bytes hinzufügt. Der Rest
jeder Seite bleibt Byte für Byte; der Infoblock der Datei bekommt die
Version „V2.0“ und die Dokumentfelder von geoWrite 2.x (erste Seite 1, keine
Titelseite, keine Kopf- oder Fußzeile, Seitenhöhe 752 Punkte). Das tut auch
geoWrite 2.1 selbst, wenn es ein 1.x-Dokument öffnet („Converting earlier
file to V2.0“): geprüft durch einen Vergleich seines Ergebnisses mit dem von
gwtool, das Byte für Byte gleich ist.

## Einschränkungen

- geoWrite umbricht neu, wenn es ein Dokument öffnet, dessen Seitenhöhe von
  der des Druckers abweicht; Seiten können also anders enden.
- Höchstens 61 Seiten und 63 Bilder pro Dokument (die Grenze von geoWrite).
- Bei Linealen im Text und Bildern von 1.x-Dokumenten wird der Aufbau von
  2.x ohne die hinzugekommenen Lineal-Bytes angenommen; gwtool warnt, wenn
  es darauf trifft, da kein 1.x-Dokument damit zum Prüfen vorhanden war.
- Der Diskettenname eines neuen Images ist „converted“.
- `ps`: Hoch- und tiefgestellter Text wird auf der Zeile gezeichnet.

## Quellen

Das Format von geoWrite 2.x: Michael Steil, „Inside geoWrite - 7: File
Format and Pagination“, pagetable.com; wie geoWrite eine Zeile ausmisst (für
`ps`): derselbe Artikel, nur das Verhalten. Die Unterschiede zu 1.x:
beobachtet durch den Vergleich eines Dokuments vor und nach der
Konvertierung durch geoWrite 2.1. Eigener Code; das Lesen der Images stammt
aus tools/mkappsdnp.py.

# gwgen: geoWrite-Dokumente aus einer Beschreibung

    tools/gwgen.py DESCRIPTION.toml OUT [--ps=FILE.ps] [--letter]

Macht aus einer Textbeschreibung ein Dokument für geoWrite 2.1: Absätze mit
Zeichensatz, Größe, Stil, Ausrichtung, Rändern, Tabulatoren und Abständen;
Bilder; Seitenumbrüche; eine Kopf- und eine Fußzeile. Die Beispielbroschüre
und die Schnellstart-Anleitung von GeoUltra sind damit gemacht (`samples/`,
`make samples`). OUT ist eine neue D64 oder D81, ein schon vorhandenes Image
(das Dokument wird hinzugefügt) oder ein Ordner für eine CVT; `--ps`
schreibt das Dokument auch als PostScript (wie `gwtool ps`), um es zu prüfen
oder ein PDF daraus zu machen.

```
[document]
name = "Letter"            # 16 characters at most
charset = "de"             # optional: German (see below)
width = 480                # 480 (6 inches) or 640 (8 inches)
font = "GU Serif"          # the default font and size of the blocks
size = 12
header = "Club news"       # optional, on every page; header_font,
footer = "Page footer"     # header_size, header_align (footer_ too)

[[block]]                  # a paragraph
text = "Plain, **bold**, *italic*, __underlined__, ^^outline^^."
font = "GU Sans"           # a GU family: GU Serif, Sans, Mono, Book ...
size = 18                  # 9, 10, 12, 14, 18 or 24
align = "center"           # left, center, right, justify
spacing = 1                # 1, 1.5 or 2
left = 0                   # margins in dots (80 an inch); indent: the
right = 0                  # first line's, from the left margin
indent = 0
tabs = [120, 240]          # tab stops, dots from the left edge
after = 1                  # empty lines after it
keep = true                # on the same page as the next block

[[block]]                  # a picture (PNG, JPEG ...)
picture = "shot.png"
width = 320                # dots, a multiple of 8
threshold = 128            # black below it (0-255); or dither = true

[[block]]                  # a part of a C64 screenshot, pixel for pixel
picture = "desktop.png"
crop = [0, 0, 320, 144]    # x, y, width, height (on 8-pixel cards)
scale = 1                  # no scaling (0.5 for a doubled screenshot)
colour = true              # each card's two colours from the picture

[[block]]
pagebreak = true
```

Bilder sind höchstens 144 Zeilen hoch: geoWrite 2.1 druckt ein höheres
falsch (der Text danach ist verstümmelt), und das echte GEOS 2.0 stürzt bei
noch höheren ab, wenn zu ihnen zurückgescrollt wird; deshalb verkleinert
gwgen sie (unter Beibehaltung der Proportionen); mit `scale` ist ein Bild,
das nicht passt, ein Fehler. Jedes Bild enthält für jede Kachel von 8 x 8
ein Farbbyte, wie die eigenen Bilder von geoWrite (`colour` nimmt sie aus
dem Bild; sonst Dunkelgrau auf Hellgrau). geoWrite zeigt und druckt die
Pixel; ein Ausschnitt eines C64-Bildschirms an Kachelgrenzen mit `scale = 1`
behält seine genauen Pixel.

`\t` in einem Text ist ein TAB, `\n` eine neue Zeile mit demselben Lineal.
Text ist ASCII. Mit `charset = "de"` ist der Text (auch Name und Info)
deutsch: ä ö ü ß Ä Ö Ü § werden dort gespeichert, wo das deutsche GEOS sie
speichert (an den Stellen von `{ | } ~ [ \ ] @`, die der Text dann nicht
benutzen kann; gwgen weist darauf hin), für die GE-Zeichensätze (GU Serif
GE, GU Sans GE, GU Mono GE) und deutsche GEOS-Programme. `--ps` druckt sie
als die deutschen Buchstaben. gwgen umbricht jede Seite wie geoWrite, mit
den GU-Zeichensätzen (`make fonts`), und beginnt eine neue Seite, wenn der
nächste Block nicht mehr passen würde, sodass sich das Dokument in geoWrite
so öffnet, wie es angelegt wurde.

# gptool: geoPaint-Bilder

`tools/gptool.py` macht aus geoPaint-Dokumenten in einem Disk-Image
Bilddateien (PNG, JPEG, GIF, BMP: jedes Format, das Pillow schreibt) und aus
Bildern geoPaint-Dokumente. Python 3 mit Pillow; zum Schreiben einer D64
oder D81 dient `c1541` von VICE, wie bei `gwtool`.

## Befehle

    tools/gptool.py list IMAGE
    tools/gptool.py export IMAGE NAME OUT.png [--mono] [--crop] [--scale=N]
    tools/gptool.py import IN.png OUT NAME [--colour] [--no-dither] [--fit]
                           [--ink=N] [--paper=N] [--threshold=N]

- **IMAGE**: eine D64, D71, D81 oder DNP; auf einer DNP kann ein Name seinen
  Ordner enthalten (`Art/Logo`).
- **OUT** (import): ein neues `.d64`- oder `.d81`-Image, ein schon
  vorhandenes Image (das Bild wird hinzugefügt; eines desselben Namens wird
  ersetzt) oder ein Ordner, der eine CVT-Datei bekommt.
- **list** zeigt jedes geoPaint-Dokument und wie viele seiner 45 Streifen
  (je zwei Kachelreihen) etwas enthalten.
- **export** schreibt die ganze Seite, 640 x 720 Pixel, in den Farben des
  C64: jede Kachel von 8 x 8 in ihrer eigenen Vorder- und Hintergrundfarbe
  (die Palette von VICE). `--mono`: schwarz auf weiß. `--crop`: nur die
  Zeichnung, ohne die leere Seite darum herum. `--scale=N`: N-mal größer,
  die Pixel bleiben scharf.
- **import** macht aus einem Bild ein geoPaint-Dokument, oben links auf der
  Seite. Ein Bild, das größer als die Seite ist, wird passend verkleinert;
  `--fit` vergrößert auch ein kleineres, bis es die Seite füllt (die
  Proportionen bleiben).
  - Schwarzweiß (der Standard): Floyd-Steinberg-Dithering für Fotos;
    `--no-dither` mit `--threshold=N` (0-255, Standard 128) für
    Strichzeichnungen. `--ink=N` und `--paper=N` setzen die beiden Farben
    (C64-Farbnummern: 0 Schwarz, 1 Weiß, 2 Rot, 6 Blau, 11 Dunkelgrau, 15
    Hellgrau ...).
  - `--colour`: Jede Kachel von 8 x 8 bekommt die zwei der 16 C64-Farben,
    die am besten zu ihren Pixeln passen, jedes Pixel die nähere der beiden.
    Wie auf dem C64 selbst hat eine Kachel nur zwei Farben, Fotos zeigen
    also Klötzchen, wo Farben aufeinandertreffen; am besten gelingen
    Zeichnungen mit großen Farbflächen. Die häufigste Farbe des Bildes gilt
    als sein Hintergrund: Sie füllt die Seite um das Bild, und Formen in
    anderen Farben werden zu gesetzten Pixeln, sodass sie auch dort zu sehen
    sind, wo geoPaint keine Farbe zeigt. Das Dokument ist für den Farbmodus
    von geoPaint gekennzeichnet, geoPaint öffnet es also in Farbe und druckt
    seine Farben (zum Beispiel auf GU PDF).

Beispiele:

    tools/gptool.py export geos.d81 "GEOSMP.PIC" geosmp.png --crop --scale=2
    tools/gptool.py import logo.png art.d64 "Logo" --colour
    tools/gptool.py import photo.jpg art.d64 "Photo" --fit

## Das Format

Aus HG2G, Anhang F („geoPaint“): eine VLIR-Datei mit 45 Datensätzen, jeder
für zwei Kachelreihen der Seite von 80 x 90 Kacheln: 2 x 80 Kacheln zu 8
Byte, 8 Nullbytes und 160 Farbbytes (Vordergrund im oberen Nibble,
Hintergrund im unteren), als ein Strom komprimiert: Ein Befehl von 0-63
übernimmt so viele Bytes, wie sie sind, 65-127 wiederholt die nächsten 8
Byte (eine Kachel) Befehl - 64 Mal, 129-255 wiederholt das nächste Byte
Befehl - 128 Mal. Ein leerer Datensatz ist ein leerer Streifen. Dokumente,
die gptool schreibt, haben die Klasse „Paint Image V1.1“ (die von geoPaint
2.0) und alle 127 Datensatzeinträge (die unbenutzten leer, wie GEOS es
erwartet).

## Geprüft

- Vier Dokumente von den GDOS64- und MegaPatch-Disketten wurden richtig
  exportiert, und jeder ihrer Streifen, von gptool wieder komprimiert,
  ergibt beim Entpacken dieselben Bytes (`tests/tools/gptool_test.py`).
- Ein in Farbe importiertes Bild öffnet sich in geoPaint 2.0 (VICE,
  2026-11-18).
- Pixel überstehen Import und Export unverändert (schwarzweiß ohne
  Dithering), und ein farbiges Quadrat kommt in seinen Farben zurück.

# mkappsdnp: ein Anwendungs-Image

    tools/mkappsdnp.py MANIFEST.toml

Baut aus den eigenen GEOS-Disketten ein DNP-Image mit Ordnern: zum Beispiel
alle eigenen Anwendungen, in Ordner sortiert, auf einem Laufwerk. Das
Manifest nennt die Quellen (Disk-Images oder Ordner mit CVT-Dateien) und
welche Dateien in welchen Ordner kommen. Manifest und Image gehören dem
Anwender; beide außerhalb des Repositorys aufbewahren.

```
[dnp]
out = "my-apps.dnp"            # relative to the manifest
name = "My applications"       # disk name, at most 16 characters
id = "MA"
tracks = 48                    # 64 KB each; 0: as small as fits (+25%)
strict = false                 # true: a missing file stops the build

[sources]                      # name = image or folder of CVTs
geos = "~/geos/GEOS64.D81"
calc = "~/geos/GeoCalc.d64"

[[folder]]
path = ""                      # "" is the root
files = ["geos:GEOWRITE", "geos:GEOPAINT"]

[[folder]]
path = "Office"                # "A/B": nested
files = ["calc:GEOCALC"]
all = ["calc"]                 # optional: every file of these sources
```

Eine Datei ist `source:name`: der Name wie im Verzeichnis, mit `Folder/Name`
für einen Ordner in einer DNP-Quelle; bei einem Ordner als Quelle der Name
der CVT-Datei. Nicht gefundene Dateien werden gemeldet, und der Bau geht
weiter (außer mit `strict`). `geosdisk.py build` nimmt dasselbe Manifest.

# mkgeosfont: GEOS-Zeichensätze aus Outline-Schriften

    tools/mkgeosfont.py FONT.otf ID NAME SIZES OUT.cvt [--info TEXT] [--fix FILE] [--pcf PATTERN] [--charset de]

Rendert eine OpenType- oder TrueType-Schrift in eine GEOS-Zeichensatzdatei
(eine CVT), wie die eigenen GU-Zeichensätze von GeoUltra gemacht sind. Vor
der Weitergabe des Ergebnisses die Lizenz der Schrift prüfen.

- **ID**: die GEOS-Zeichensatz-ID (0-1023; eine wählen, die kein anderer
  eigener Zeichensatz benutzt). **NAME**: der Name des Zeichensatzes in
  Menüs. **SIZES**: die Punktgrößen, durch Kommas getrennt
  (`10,12,14,18,24`; ein GEOS-Punkt ist ein Pixel bei 80 Punkten pro Zoll,
  die Höhe des Zeichensatzes in Reihen).
- Die Zeichen werden ohne Kantenglättung gerendert; die Breiten folgen dem
  Entwurf der Outline-Schrift, sodass Dokumente ihre Zeilen wie mit dem
  Original umbrechen.
- `--info TEXT`: der Text in der Info-Box der Zeichensatzdatei.
- `--fix FILE`: von Hand gezeichnete Zeichen für kleine Größen, bei denen
  das Rendern Striche verliert: eine Python-Datei mit
  `FIXES = {size: {char: drawing}}`, jede Zeichnung die Reihen des Zeichens
  (`#` Zeichenfarbe, `.` Hintergrund).
- `--pcf PATTERN`: die Formen pro Größe aus einer Bitmap-Schrift (PCF)
  nehmen (`%d` die Größe), die Breiten aus der Outline-Schrift.
- `--charset de`: ein deutscher Zeichensatz: ä ö ü ß Ä Ö Ü § an den Stellen
  von `{ | } ~ [ \ ] @`, wie die Zeichensätze des deutschen GEOS (die
  GE-Zeichensätze sind so gemacht). Auch `nl`, `fr`, `sv`, `es`, `da` und `it`:
  die Buchstaben der Zeichensätze NL, FR, SE, SP, DA und IT (die Tabelle im
  Benutzerhandbuch, „Die Zeichensätze von GeoUltra“).

Beispiel:

    tools/mkgeosfont.py MyFont.otf 600 "My Font" 10,12,14,18 myfont.cvt

Die CVT in `GEOULTRA/fonts` auf dem Stick ablegen, und GeoUltra installiert
sie beim nächsten Start als Systemzeichensatz; oder sie mit
`geosdisk.py add` auf ein Image bringen.

# mkpointer: ein eigener Mauszeiger

    python3 tools/mkpointer.py BILD.png [DATEI.ini] [--hotspot X,Y] [--colour N]
            [--picture80 BILD80.png] [--hotspot80 X,Y]
    python3 tools/mkpointer.py --show DATEI.ini

Macht aus einem Bild von höchstens 24 x 21 Pixeln eine Zeigerdatei für
GeoUltra. Ein Pixel gehört zum Zeiger, wenn es dunkel ist oder, in einem
Bild mit Transparenz, wenn es nicht durchsichtig ist. Ein Zeiger hat eine
Farbe.

- `--hotspot X,Y`: das Pixel, das zeigt, von 0,0 oben links gezählt (ohne
  die Angabe 0,0).
- `--colour N`: 0-15, die Farben des C64; die Einstellungen übernehmen sie,
  wenn Sie den Zeiger wählen.
- `--picture80 BILD80.png`: der Zeiger für die 80 Zeichen von GeoUltra128,
  höchstens 16 x 8 Pixel, jedes halb so breit wie hoch dargestellt. Dunkle
  Pixel werden schwarz, helle weiß, durchsichtige lassen den Hintergrund
  durch; mit einem weißen Rand bleibt der Zeiger auf Schwarz sichtbar. Ohne
  dieses Bild erscheint in 80 Zeichen der klassische Pfeil.
- `--hotspot80 X,Y`: das Pixel dieses Bildes, das zeigt (ohne die Angabe
  0,0).
- `--show`: zeigt den Zeiger, wie GeoUltra ihn liest, auch aus einer selbst
  geschriebenen Datei, oder sagt, was daran nicht stimmt.

Der Name der Datei ist der Name des Zeigers: höchstens 15 Buchstaben,
Ziffern, Leerzeichen, - oder _, mit einem Buchstaben am Anfang. Legen Sie die
Datei in den Ordner `POINTERS` in GeoUltras Ordner auf dem USB-Stick oder
der SD-Karte (den Ordner legen Sie vorher an), und wählen Sie sie in den
Einstellungen unter Aussehen > Zeiger mit - und + hinter "Eigener".

Eine Zeigerdatei ist Text, Sie können sie also auch selbst schreiben:

    [pointer]
    format=1
    name=Kleines Kreuz
    hotspot=3,3
    colour=2
    ...#...
    ...#...
    ...#...
    ###.###
    ...#...
    ...#...
    ...#...

`#` ist ein Pixel, `.` keines; bis zu 21 Zeilen mit bis zu 24 Zeichen, was
fehlt, ist leer. Zeilen, die mit `;` beginnen, sind Kommentare. Die Datei muss
kürzer als 1024 Bytes sein.

Für die 80 Zeichen von GeoUltra128 kommt ein Teil mit bis zu 8 Zeilen zu 16
Zeichen dazu: `#` schwarz, `o` weiß, `.` der Hintergrund.

    [pointer80]
    hotspot=6,3
    ....oo##oo......
    ....oo##oo......
    oooooo##oooooo..
    ##############..
    oooooo##oooooo..
    ....oo##oo......
    ....oo##oo......
