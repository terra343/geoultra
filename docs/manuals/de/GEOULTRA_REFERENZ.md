---
title: GeoUltra-Referenzhandbuch
subtitle: Version 0.9.7 (Release Candidate 1), Ultimate-64-Familie
lang: de
---

*Diese Übersetzung des englischen Handbuchs (GEOULTRA_REFERENCE) wurde mit KI (Claude) erstellt; maßgeblich ist das englische Original. Sie gehört zu Version 0.9.7 (Release Candidate 1).*

<!-- toc -->
<ul>
<li><a href="#über-dieses-handbuch">Über dieses Handbuch</a>
</li>
<li><a href="#gush-die-shell">gush, die Shell</a>
<ul>
<li><a href="#starten-und-verlassen">Starten und Verlassen</a></li>
<li><a href="#der-bildschirm-und-die-tasten">Der Bildschirm und die Tasten</a></li>
<li><a href="#pfade">Pfade</a></li>
<li><a href="#befehlszeilen">Befehlszeilen</a></li>
<li><a href="#aliase-und-funktionstasten">Aliase und Funktionstasten</a></li>
<li><a href="#ablaufsteuerung-und-skripte">Ablaufsteuerung und Skripte</a></li>
<li><a href="#befehle">Befehle</a></li>
<li><a href="#gush-in-einer-anderen-sprache">gush in einer anderen Sprache</a></li>
<li><a href="#validate-eine-diskette-überprüfen">validate: eine Diskette überprüfen</a></li>
</ul></li>
<li><a href="#dateien-auf-dem-stick">Dateien auf dem Stick</a>
</li>
<li><a href="#anhang-fehlernummern">Anhang: Fehlernummern</a>
<ul>
<li><a href="#diskettenfehler-von-geos">Diskettenfehler von GEOS</a></li>
<li><a href="#eigene-fehler-von-geoultra">Eigene Fehler von GeoUltra</a></li>
</ul></li>
</ul>
<!-- /toc -->

# Über dieses Handbuch

Das Benutzerhandbuch (GEOULTRA_HANDBUCH) beschreibt GeoUltra, wie es jeden
Tag benutzt wird. Dieses hier enthält die Teile zum Nachschlagen: gush, die
Shell von GeoUltra, mit allen Befehlen; die Dateien, die GeoUltra auf dem
Stick aufbewahrt, und die Schlüssel der SETTINGS.INI; und was Fehlernummern
bedeuten.

# gush, die Shell

![Eine Sitzung mit gush.](../../images/gush.png)

*Eine Sitzung mit gush.*

gush ist die Shell von GeoUltra: eine Textkonsole mit Befehlen für Dateien
und Ordner auf den GEOS-Laufwerken und auf dem Ultimate, Skripten mit
Variablen und Ablaufsteuerung, Pipes und Netzwerkbefehlen. Von ihr aus
gestartete Programme laufen wie vom Desktop aus.

## Starten und Verlassen

- Vom Desktop aus: geos > GeoUltra > gush (C=G) oder der letzte Knopf der
  Symbolleiste.
- Aus jeder Anwendung: der gush-Knopf von GU Folder.
- Anstelle des Desktops: `start=gush` im Abschnitt `[system]` der
  `SETTINGS.INI`. GeoUltra startet dann mit gush, und ein Programm, das
  endet, kehrt zu gush zurück.
- `exit` oder ein Klick auf das „x“ rechts in seiner Statuszeile kehrt zum
  Desktop zurück. Mit `start=gush` kehren dann auch Programme zum Desktop
  zurück, bis Sie gush wieder starten. Ein neuer Task beginnt immer mit dem
  Desktop.

Beim Start führt gush `GEOULTRA/gushrc` aus, wenn es vorhanden ist (ein
Skript: Variablen, `PATH`, Aliase und Funktionstasten setzen, siehe unten),
und liest den Verlauf früherer Sitzungen
aus `GEOULTRA/gush_history`. Mit gedrückter SHIFT-Taste beim Start von gush
wird `gushrc` übersprungen.

Mit `start=gush` startet gush nach jedem Programm neu, und `gushrc` läuft
jedes Mal. Die Variable `FIRST` ist beim ersten Start, nachdem GeoUltra selbst
gestartet ist, 1 und danach 0, für alles, was nur einmal geschehen soll:

```
if [ $FIRST = 1 ]
then
echo Guten Morgen
fi
```

Ein GEOS-Programm in `gushrc` wird nur beim ersten Mal gestartet: sonst kämen
Sie nie zur Eingabezeile.

## Der Bildschirm und die Tasten

53 Spalten mal 24 Zeilen Text, darüber eine Statuszeile mit dem aktuellen
Ordner, der Uhrzeit und einem Schließknopf.

| Taste | |
| --- | --- |
| RETURN | die Zeile ausführen |
| DEL | das Zeichen vor dem Cursor löschen |
| INST | das Zeichen unter dem Cursor löschen |
| Cursor links / rechts | in der Zeile bewegen |
| Cursor auf / ab | der Verlauf: ältere / neuere Zeilen (128 bleiben erhalten, die neuesten 100 werden gespeichert) |
| C= + Cursor auf / ab, das Mausrad | rollt durch frühere Ausgaben zurück, je Taste einen halben Bildschirm, je Klick eine Zeile; die letzten 380 Zeilen bleiben erhalten. Jede andere Taste oder ein Klick zeigt wieder das Aktuelle |
| HOME | der Cursor an den Anfang der Zeile |
| CLR | den Bildschirm löschen |
| `<-` | den Namen vor dem Cursor vervollständigen |
| `↑` (die Taste links von RESTORE) | gibt `\|` ein (anderswo `^`) |
| C= + `:` `;` `↑` `-` `/` `*` `@` | gibt `{` `}` `\|` `_` `\` `~` `` ` `` ein (in jedem Programm, wie in GEOS 2.0) |
| CTRL+A / CTRL+E | Anfang / Ende der Zeile |
| CTRL+K / CTRL+U | die Zeile nach / vor dem Cursor abschneiden |
| CTRL+C, RUN/STOP | die Zeile verwerfen; `ls`, `more`, einen Kopiervorgang abbrechen |
| F1-F8 | die Zeile, die für diese Taste gesetzt ist („Aliase und Funktionstasten“ unten) |

Ein Mausklick auf die Eingabezeile setzt den Cursor dorthin.

**Zeichencode:** gush arbeitet immer mit dem englischen Zeichencode und der
englischen Tastatur, auch wenn Einstellungen > System > Sprache > Programme
(Settings > System > Language > Programs) auf Deutsch (German) steht: Die
Tasten sind die englischen (US) (Z und Y wie aufgedruckt, `:` `;` `@` wie
aufgedruckt), und die Tasten in der Tabelle oben geben die dort genannten
Zeichen ein. Ein deutscher Dateiname mit Umlauten erscheint in gush als
`{ | } ~ [ \ ]` (dieselben Bytes, die das deutsche GEOS speichert; das
Kopieren und Öffnen solcher Dateien geht wie gewohnt). Ein Programm oder
Hilfsmittel, das von gush aus gestartet wird, bekommt die deutsche Tastatur
wieder, ebenso der Desktop, wenn gush endet.

**Vervollständigen:** `<-` vervollständigt das Wort vor dem Cursor aus den
Namen in seinem Ordner; das erste Wort einer Zeile auch aus den Befehlen von
gush. Noch einmal `<-`, wenn nichts mehr hinzugefügt werden kann, listet die
passenden Namen auf.

## Pfade

| Pfad | |
| --- | --- |
| `/a` ... `/d` | die GEOS-Laufwerke A-D (ihre Ordner und 1581-Partitionen) |
| `/e` | das Systemlaufwerk, nur lesbar (`/e/bin`: externe Befehle) |
| `/usb0`, `/usb1`, `/usb2`, `/sd` | das Dateisystem des Ultimate; ein Stick an einem USB-Hub hat dessen Anschluss und den eigenen (`/usb12`), die Fächer eines Kartenlesers heißen `/usb0l1` usw. |
| `/` | die Liste der oben genannten |

Relative Pfade, `.` und `..` funktionieren wie üblich. Der Name eines
Laufwerks und ein Doppelpunkt wechseln das Laufwerk wie bei DOS: `b:` geht
zurück in den Ordner, der auf Laufwerk B zuletzt benutzt wurde. Ebenso mit
einem Gerät des Ultimate: `usb0:`, `usb12:`, `sd:`. Auf
GEOS-Laufwerken sind Namen exakt, und Groß- und Kleinschreibung zählt; auf
dem Ultimate zählt sie nicht. GEOS erlaubt „/“ im Namen einer Datei (etwa
ein Fotoalbum namens `MONTH/YEAR`); in einem Pfad als `\/` eingeben:
`cp /c/MONTH\/YEAR /b`. Das Vervollständigen mit der Taste <- und Muster wie
`MON*` schreiben es von selbst so. Auf den Ultimate kopierte GEOS-Dateien
werden zu `name.cvt` und kommen als GEOS-Dateien zurück; `-R` kopiert
unverändert.

## Befehlszeilen

- **Wörter** werden durch Leerzeichen getrennt. `"..."` und `'...'` behalten
  Leerzeichen; `\` nimmt das nächste Zeichen, wie es ist.
- **Platzhalter** `*` und `?` im letzten Teil eines Worts werden durch die
  passenden Namen ersetzt. Eine Zeile fasst höchstens 32 Wörter; nur `cp`,
  `mv` und `rm` nehmen mehr Dateien aus einem Muster (`cp /a/* /d`: bis zu
  1024, eine nach der anderen; RUN/STOP beendet es).
- **Variablen:** `NAME=value` setzt eine; `$NAME` oder `${NAME}` benutzt
  sie, auch innerhalb von `"..."`, aber nicht innerhalb von `'...'`. `set`
  listet sie auf, `unset NAME` entfernt eine. `$?` ist der letzte Status: 0,
  wenn die Zeile funktioniert hat.
- `;` trennt Anweisungen; `#` am Anfang eines Worts beginnt einen Kommentar.
- **Umleitung:** `> file` (neu), `>> file` (angehängt), `< file` (Eingabe).
- **Pipes:** `a | b | c`, die Ausgabe jedes Befehls ist die Eingabe des
  nächsten (höchstens 32 KB pro Stufe).

## Aliase und Funktionstasten

Ein Alias ist ein kurzer Name für eine längere Zeile:

```
alias ll='ls -l' home='cd /a'
ll /b
```

`alias` allein listet sie auf, `alias ll` zeigt einen, `unalias ll` entfernt
ihn und `unalias -a` alle. Ein Name hat höchstens 15 Zeichen: Buchstaben,
Ziffern, `_`, `-` und `.`. Was in der Zeile auf den Namen folgt, kommt hinter
den Text des Alias. Ein Alias darf einen Befehl gleichen Namens enthalten
(`alias ls='ls -l'`) und auch eine Pipe, aber kein `;`. In Anführungszeichen
(`'ls'`) ist das Wort kein Alias, und die Befehle in einem Skript sind es
nie, sodass ein Skript bei jedem gleich läuft. Aliase gelten, bis gush endet:
Mit den `alias`-Zeilen in `gushrc` sind sie jedes Mal da
(`alias >> /usb0/GEOULTRA/gushrc` fügt die jetzigen hinzu).

Ein Alias mit dem Namen F1 bis F8 ist das, was diese Taste tut:
`alias F1='ls -l'` führt die Zeile sofort aus, anstelle des Eingegebenen;
endet der Text mit einem Leerzeichen (`alias F3='cd '`), wird er am Cursor
eingefügt und lässt sich weiterschreiben.

## Ablaufsteuerung und Skripte

```
if test -f letter; then echo file; else echo none; fi
while read LINE; do echo "> $LINE"; done < list
for F in *.cvt; do cp $F /a; done
```

`elif` funktioniert wie in sh. Blöcke lassen sich verschachteln (höchstens
16 offen). Bedingungen sind Befehle: Ihr Status entscheidet (0 ist wahr).
`test EXPR` und `[ EXPR ]` kennen `-e`, `-f`, `-d path` (vorhanden, Datei,
Ordner), `-z`, `-n word` (leer, nicht leer), `a = b`, `a != b`, Zahlen mit
`-eq -ne -lt -le -gt -ge` und `! EXPR`. `read NAME...` liest eine Zeile in
Variablen; `read -n 1 KEY` liest eine Taste ohne RETURN, für ein Menü in einem
Skript (`-n 3`: höchstens drei Zeichen).

Eine einfache Textdatei, deren Name eingegeben wird, läuft als Skript;
ebenso `source file [words]`. Ein Programm oder andere Daten lehnt gush ab
(„keine Textdatei“): Ein PRG auf dem Stick läuft nicht von dort, zuerst auf
ein GEOS-Laufwerk kopieren. Eine Programmdatei (PRG) auf einem
GEOS-Laufwerk, deren Name eingegeben wird, läuft nach einer Rückfrage in
BASIC (siehe das Benutzerhandbuch, „BASIC-Programme“; `-f` fragt nicht). In
einem Skript ist `$0` sein Pfad, `$1`-`$9` seine Wörter, `$#` deren Anzahl;
`exit N` beendet es mit dem Status N.

## Befehle

| Befehl | |
| --- | --- |
| `ls [-l] [-t type] [-n date] [-o date] [path...]` | auflisten; `-l` mit Typ, Größe, Datum und dem kurzen Namen; `-t`, `-n`, `-o` nur einen Teil der Dateien (siehe unten) |
| `cd [path]`, `cd -`, `pwd` | den aktuellen Ordner wechseln / anzeigen; `cd -` geht zum vorigen zurück (gemerkt in `OLDPWD`) |
| `cp [-frRu] source... target` | kopieren, bei mehreren Dateien mit ihrer Anzahl; fragt vor dem Überschreiben, außer mit `-f`; `-r` Ordner; `-u` nur Dateien, die neuer sind als die vorhandene oder dort noch fehlen (siehe unten); `-R` unverändert (kein CVT); ein volles DNP-Laufwerk: fragt, ob 16 Spuren dazukommen sollen (`-f`: fügt sie einmal ohne Frage hinzu, fragt danach) |
| `mv [-fRu] source... target` | verschieben oder umbenennen; `-u` wie bei `cp`: eine Datei, die nicht neuer ist, bleibt, wo sie ist |
| `rm [-fr] path...` | löschen (fragt, außer mit `-f`); `-r` einen Ordner mit allem darin, auch den versteckten Dateien auf dem Stick |
| `mkdir [-p] [-t tracks] path...`, `rmdir [-f] path...` | Ordner (`-p`: die Ordner darüber werden mit angelegt, und kein Fehler, wenn es ihn schon gibt; `-t`: die Größe einer 1581-Partition; `rmdir` fragt, bevor es die versteckten Dateien eines Ordners auf dem Ultimate löscht, `-f` ohne Frage) |
| `cat [path...]`, `more [path...]` | Dateien anzeigen; `more` seitenweise; von einem geoWrite-Dokument oder einem Textscrap den Text |
| `df [path]` | freier und gesamter Platz |
| `validate [path]` | die Diskette eines Laufwerks überprüfen und ihre BAM neu anlegen (siehe unten) |
| `mount`, `mount image /drive`, `umount /drive` | die Images der Laufwerke; eines einlegen oder auswerfen |
| `resize [-t tracks] /drive` | die Größe eines DNP-Laufwerks: `-t` seine Spuren (2-255, je 64 KB), sonst so klein, wie seine Dateien es erlauben; seine Änderungen werden zuerst zurückgeschrieben |
| `mkimg [-t tracks] type path [name]` | ein neues leeres Image vom Typ `d64`, `d71`, `d81` oder `dnp` |
| `free` | die Belegung der REU |
| `turbo [-s] [step]` | die Geschwindigkeit (0-15); `-s` speichert sie für den nächsten Start, `-s` allein die jetzige |
| `date [YYYY-MM-DD HH:MM[:SS]]` | die Uhr anzeigen oder stellen |
| `ntp [server]` | die Uhr nach einem Zeitserver stellen; ohne `server` nach dem aus den Einstellungen, sonst nach der Uhr des Ultimate |
| `reboot` | die Laufwerke zurückschreiben und GeoUltra neu starten |
| `ifconfig` | die Netzwerkschnittstellen des Ultimate (net0, net1, ... wie der Ultimate sie nennt): Adresse, Netzmaske, Gateway und MAC-Adresse oder „keine Verbindung“ (link down) oder „deaktiviert“ (disabled) |
| `wget [-O name] http://host[:port]/path` | eine Datei über HTTP herunterladen (kein HTTPS) |
| `echo [-n] words...` | die Wörter (`-n`: kein Zeilenende danach) |
| `history` | die früher eingegebenen Zeilen, nummeriert, die älteste zuerst |
| `clear`, `help [command]`, `exit [N]` | |
| `alias [name[=text]...]`, `unalias -a`, `unalias name...` | kurze Namen für Zeilen, die Funktionstasten |
| `set`, `unset`, `source`, `test`, `[`, `read`, `true`, `false` | Variablen, Skripte, Bedingungen |

**ls nach Typ und Datum:** `-t` nimmt `app` (Anwendung), `auto` (Auto-Exec),
`da` (Hilfsmittel), `doc` (Dokument), `font` (Zeichensatz), `printer`
(Druckertreiber), `input` (Eingabetreiber), `geos` (jede GEOS-Datei), `seq`,
`prg`, `usr`, `rel` (andere Dateien auf einem GEOS-Laufwerk), `file` (Datei)
oder `folder` (Ordner). Auf dem Ultimate finden nur `file` und `folder`
etwas. `-n 2026-12-01` listet auf, was an diesem Tag oder später geändert
wurde, `-o 2026-12-01`, was davor geändert wurde; Dateien ohne Datum fehlen
dann.

**cp -u und das Datum:** Eine Datei ohne Datum wird immer kopiert. Auf dem
Stick hat eine Datei das Datum, an dem sie dorthin kopiert wurde, nicht das
des Originals; daher kann `cp -u /usb0/docs/* /a` nach
`cp /a/* /usb0/docs` die Kopien für neuer halten.

**cat und more** zeigen die Seiten eines geoWrite-Dokuments ohne Bilder,
Lineale, Zeichensätze, Kopf- und Fußzeile. Auf dem Bildschirm werden lange
Zeilen zwischen den Wörtern geteilt; in einer Datei oder einer Pipe ist jeder
Absatz eine Zeile. Die `.cvt`-Datei eines Dokuments auf dem Stick wird so
nicht gezeigt.

Ein Wort, das kein Befehl ist, wird als Programm gesucht: über seinen Pfad,
im aktuellen Ordner, im Hauptverzeichnis jedes Laufwerks A-D und in den
Ordnern in `PATH` (`/e/bin:/USB0/GEOULTRA/bin`). Eine GEOS-Anwendung wird
gestartet (ein Dokument hinter ihrem Namen wird ihr übergeben:
`geoWrite letter`); ein Dokument startet das Programm, mit dem es gemacht
wurde (`letter`), in der neuesten Version auf den Laufwerken A-D, wie auf dem
Desktop (in einem Ordner einer D81 muss das Programm im selben Ordner oder
auf einem anderen Laufwerk sein); ein Hilfsmittel läuft und kehrt zu gush zurück; ein
externer Befehl (eine GEOS-Datei der Klasse `gush cmd`) läuft innerhalb von
gush; eine Textdatei läuft als Skript. Eigene externe Befehle kommen nach
`GEOULTRA/bin` (docs/reference/GUSH_COMMANDS.md erklärt, wie sie geschrieben
werden).

Vier externe Befehle kommen mit GeoUltra in `/e/bin`: `wc [files]` (Zeilen,
Wörter und Bytes); `info files...`: Art, Größe und Datum einer Datei, bei
einer GEOS-Datei auch Klasse, Autor, das Programm, mit dem ein Dokument
gemacht wurde, und der Kommentar; und `gufetch`, das System auf einen Blick: ein kleines
GU-Logo neben Version und Build von GeoUltra, der Computer (der Name, den
der Ultimate für ihn hat), die Geschwindigkeit, die REU, die Laufwerke a-e
mit ihren Images und freien Blöcken, die Tasks, die Druckwarteschlange, das
Design des Desktops, die Netzwerkadresse, Datum und Uhrzeit und der
NTP-Server. `gufetch -s` gibt dieselben Zeilen ohne das Logo aus, für
Skripte und Dateien (`gufetch -s > info.txt`), in der
Sprache, die für GeoUltra eingestellt ist. Die Firmware-Version des
Ultimate wird nicht gezeigt: Der C64 kann den Ultimate nicht danach fragen.

Der vierte, `lp [files]`, druckt Text mit dem Druckertreiber, der in GEOS
gewählt ist, über die Druckwarteschlange, wenn sie eingeschaltet ist:
`lp notes.txt`, `ls -l | lp` und den Text eines geoWrite-Dokuments oder
Text Scraps mit `cat LETTER | lp`. Eine Seite hat 70 Zeilen zu 80 Zeichen,
in gushs eigener Schrift; längere Zeilen werden an einem Wort umbrochen,
ein Seitenvorschub (Code 12) beginnt eine neue Seite, jede Datei ebenso.
Gedruckt wird als Grafik wie bei geoWrite, deshalb eignet sich jeder
GEOS-Treiber, auch GU PDF.

## gush in einer anderen Sprache

Steht die Sprache von GeoUltra (Einstellungen > System > Sprache, Zeile
GeoUltra) auf Deutsch oder auf der eines Sprachpakets, sind die Meldungen,
Fragen und die Hilfe von gush in dieser Sprache; die Befehle, ihre Optionen und die
Wörter der Skripte (`if`, `for`, `done` ...) bleiben, wie sie sind. Eine Frage
nimmt die Buchstaben der Sprache, „(j/n/a)“, und ebenso y, n und a. Ein
Skript, das in der Ausgabe eines Befehls nach Wörtern sucht, findet sie in
der eingestellten Sprache; `$?` und `test` hängen nicht davon ab.

## validate: eine Diskette überprüfen

`validate /c` überprüft die Diskette in Laufwerk C (`validate` allein: das
aktuelle Laufwerk; ein Image, in das mit `cd` gewechselt wurde, wird auch
überprüft, Laufwerk E und die Systemzeichensätze nicht). Es verfolgt jeden
Block, den die Diskette benutzt: den Verzeichnis-Header und die BAM, den
GEOS-Borderblock, die Verzeichnisseiten und pro Datei ihren Infoblock, ihre
Blockkette oder ihren VLIR-Index und jeden Datensatz; auf einem
Native-Laufwerk jeden Ordner der Reihe nach. Ein Verweis außerhalb der
Diskette, ein nicht lesbarer Block und ein doppelt benutzter Block sind
Fehler.

Alles in Ordnung: die gefundenen Dateien und Blöcke, und die BAM wird daraus
neu geschrieben, sodass Blöcke, die in der BAM fälschlich als belegt
standen, freigegeben und fälschlich freie belegt werden:

    $ validate /c
    3 files, 107 blocks in use
    the BAM written anew: 1 block freed, 0 taken

Ein Fehler bricht die Prüfung ab und lässt die Diskette, wie sie war. Drei
Zeilen sagen, welcher Teil fehlerhaft ist, was an welchem Block falsch ist
und welcher Block davor liegt, wo sich die Kette (mit einem Block-Editor)
abschneiden lässt, um sie zu reparieren:

    $ validate /c
    notes: the file is bad
    a link to 99/0, outside the disk
    the block before it: 17/1

Die Prüfungen und Meldungen folgen **Super Validate 64/128** von Paul B.
Murdaugh (ReRUN, 1992), mit seiner freundlichen Erlaubnis; der Code von
GeoUltra ist sein eigener. Die zweite BAM-Spur einer 1571 (53) bleibt, wie
sie ist, und die Partitionen einer 1581 werden als Ganzes gezählt, nicht
innen überprüft. Auf dem Desktop: siehe „Eine Diskette überprüfen“ im
Benutzerhandbuch.

# Dateien auf dem Stick

Der GeoUltra-Ordner `GEOULTRA` (auf `/USB0`, `/USB1`, `/USB2`, einem
anderen USB-Gerät wie `/USB12` oder `/SD`, dem ersten gefundenen):

| Datei oder Ordner | |
| ------- | ------------------------------- |
| `MOUNTS.INI` | die beim Start eingelegten Images (`[drives]`, `A=` ... `D=`) |
| `SETTINGS.INI` | die Einstellungen (siehe unten) |
| `RECENT.INI` | die zuletzt benutzten Dokumente |
| `HIBERNAT.BIN` | eine im Ruhezustand gespeicherte Sitzung |
| `FONTS.DNP` | die Systemzeichensätze |
| `THEMES/` | die Designs |
| `POINTERS/` | eigene Mauszeiger (diesen Ordner legen Sie selbst an) |
| `BACKUP/` | eine Kopie jedes Images (bis 2 MB oder alle mit `backup=all`) vor dem ersten Schreiben nach dem Einlegen |
| `print/` | PDF- und PostScript-Dateien |
| `fonts/` | zu installierende Zeichensatz-CVTs (ganz oben) und eine Bibliothek (Unterordner) |
| `bin/` | eigene gush-Befehle |
| `data/` | was Programme aufbewahren: `data/shared/ADDRESS.INI` (das benutzte Adressbuch, für GUlliver und GUru), `data/shared/books/` (die anderen), `data/shared/BOOK.TXT` (der Name des benutzten), `data/gulliver/` (die Einstellungen von GUlliver; `START.INI`: die Verweise seiner Startseite) |
| `gushrc`, `gush_history` | das Startskript und der Verlauf von gush |

Die wichtigsten Schlüssel der `SETTINGS.INI` (die Einstellungen schreiben
sie; am PC lassen sie sich bearbeiten, während GeoUltra nicht läuft):

```
[system]
start=gush           (gush instead of the desktop, also after a program)
serial=12AB          (none: the boot disk's; 4755: GeoUltra's own)
protection=bypass    (the bypass; leave out for off)
y2k=off              (no year-2000 correction, see the user manual, "Limits and known problems"; on without it)
backup=off           (no backup copy in BACKUP/ before an image's first write;
                      without the key: images up to 2 MB; backup=all: every image)
language=de          (GeoUltra in German; English without it; nl, or another
                     language: its pack lang/nl.gul in the GEOULTRA folder)
charset=de           (programs' characters as in German GEOS; as in English GEOS without it)
dates=dot            (12.11.1986; iso: 1986-11-12; us: 11/12/1986; without it 12 Nov 1986)
decimal=comma        (1,5; a point without it)
hours=12             (9:42 pm; ohne die Zeile 21:42)
diskfonts=hide       (programs' font lists: only the system fonts)
boxsort=off          (programs' file boxes in the disk's order; sorted without it)
boxrows=5            (programs' file boxes with GEOS 2.0's 5 names; 8 and an info line without it)
wheel=off            (the mouse wheel does nothing; without it: GeoUltra's lists, gush, geoWrite 2)
input=joystick       (the input driver: joystick, neos, 1351, or NAME for drivers/NAME.gud in the
                      GEOULTRA folder; without it the 1351's; C=I in the desktop writes it)
autoexec=/a/CONFIGURE (one line per auto-exec program, in order)
home=usb1            (the home folder on that device: usb0, usb12 ..., sd; first or
                      without the key: the first device that has one; that
                      device is waited for, up to 10 s)
columns=80           (GeoUltra128: the desktop comes up in 80 columns, or 40, whatever the
                      40/80 key says; without it, as the key says)
reu=6                (the area for programs' REU and the print queue, MB: 4-8; default 6)
legacy=1024          (each task's own REU, KB: 512-4096; default 512)
reumax=2048          (a program's REU at most with what it borrows, KB: 512-4096; default 2048)
tasks=4              (task slots, 1-8; default 4)
spool=512            (the print queue's part never lent, KB: 128-2048; default 1024)

[desktop]
theme=GeoUltra
view=list            (list, icons, detailed; panel: GeoUltra128 mit 80 Zeichen)
sort=name            (name, date, size, type, off: the disk's own order;
                      "-" in front: reversed)
folded=-             (zugeklappte Abschnitte der Seitenleiste: d Laufwerke,
                      u Ultimate, f Favoriten, r zuletzt; -: keine)
clock=show           (show, off; bis Beta 5 auch 24 und 12: aus 12 wird oben hours=12)
toolbar=16           (16: two lines, 8: one line, off)
panes=1              (1: one list, 2: two panes)
printer=GU Epson FX-80

[print]
fastbus=on           (the GU Epson and MPS drivers send faster)
paper=letter         (GU PostScript; A4 without it)
pslook=c64           (GU PostScript; real text without it)

[serials]
geoWrite=58B5        (an application's own serial, by its class)

[favourites]
/usb0/geoultra
```

# Anhang: Fehlernummern

Fehlernummern kommen von drei Stellen, jede mit ihrer eigenen Schreibweise:

- **Die eigene Meldung eines Programms**, etwa „Error I:05 opening file“ von
  geoWrite (deutsches geoWrite: „Fehler I:05“). Das Programm zeigt sie,
  nicht GeoUltra; die Zahl nach „I:“ (für I/O, Ein-/Ausgabe) ist der
  GEOS-Diskettenfehler hexadezimal, aus der ersten Tabelle.
- **Der Desktop**: die häufigen Fehler in Worten („Nicht gefunden.“, Not
  found.; „Laufwerk ist schreibgeschützt.“, The drive cannot be written
  to.), jeder andere als „fehlgeschlagen: Fehler $XX“ (failed: error $XX;
  hexadezimal, erste oder zweite Tabelle).
- **gush**: Fehler in Worten („Datei oder Ordner fehlt“), jeder andere als
  „Fehler N“ (dezimal: N = 5 ist \$05). `$?` enthält die Nummer der letzten
  Zeile.

## Diskettenfehler von GEOS

Die Nummern, die jedes GEOS-Programm vom System zurückbekommen kann (HG2G,
Kapitel 20; auf GeoUltra dieselben). „Meistens“ sagt, was die Nummer auf
GeoUltra am häufigsten bedeutet.

| Nummer | Name | Bedeutung | Meistens auf GeoUltra |
|---|---|---|---|
| $01 | NO_BLOCKS | nicht genügend freie Blöcke | das Disk-Image ist voll |
| $02 | INV_TRACK | eine Spur oder ein Sektor, die es auf der Diskette nicht gibt | eine beschädigte Datei; die Diskette mit validate überprüfen |
| $03 | INSUFF_SPACE | nicht genügend Platz für die Datei | das Disk-Image ist voll: Dateien löschen oder ein größeres Image (eine DNP) benutzen |
| $04 | FULL_DIRECTORY | kein freier Verzeichniseintrag | eine D64 fasst 144 Dateien, eine D81 296: einen Ordner auf einer DNP benutzen |
| $05 | FILE_NOT_FOUND | die Datei ist nicht da | ein anderes Laufwerk oder ein anderer Ordner, als das Programm durchsucht; eine eigene Datei oder ein Zeichensatz des Programms fehlt; vor Beta 3: ein Dokument in einem anderen Ordner als sein Programm auf demselben Laufwerk (Issue #47) |
| $06 | BAD_BAM | die Blockbelegung der Diskette stimmt nicht | die Diskette mit validate überprüfen |
| $07 | UNOPENED_VLIR | eine VLIR-Datei benutzt, bevor sie geöffnet wurde | ein Fehler im Programm |
| $08 | INV_RECORD | ein VLIR-Datensatz, den es nicht gibt | eine beschädigte oder unvollständige Datei |
| $09 | OUT_OF_RECORDS | eine VLIR-Datei hat keinen freien Datensatz mehr (127) | das Dokument ist zu groß für das Programm |
| $0A | STRUCT_MISMAT | die Datei hat eine andere Struktur als erwartet | nicht die Art von Datei, die das Programm erwartet |
| $0B | BFR_OVERFLOW | die Datei ist größer als der Puffer des Programms | die Datei ist zu groß für das Programm |
| $0C | CANCEL_ERR | der Vorgang wurde abgebrochen | vom Anwender abgebrochen |
| $0D | DEV_NOT_FOUND | das Laufwerk ist nicht da | kein Disk-Image unter diesem Laufwerksbuchstaben |
| $0E | INCOMPATIBLE | (GEOS 128) ein Programm für den anderen Modus | ein 40- oder 80-Zeichen-Programm im falschen Modus |
| $20-$25, $27-$2E | HDR_NOT_THERE ... BYTE_DEC_ERR | Lese- und Schreibfehler eines echten Diskettenlaufwerks | bei den Laufwerken von GeoUltra, Disk-Images in der REU, nicht zu erwarten |
| $26 | WR_PR_ON | die Diskette ist schreibgeschützt | Laufwerk E (das Systemlaufwerk von GeoUltra) oder ein Image, das der Ultimate nicht schreiben kann |
| $73 | DOS_MISMATCH | eine Diskette einer anderen DOS-Version | eine Diskette, die keine GEOS- oder CBM-Diskette ist |

## Eigene Fehler von GeoUltra

Aus der Datei-Engine (der Desktop, gush, GU Folder und die anderen Werkzeuge
benutzen sie).

| Nummer | Bedeutung |
|---|---|
| $40 | eine Datei oder ein Ordner dieses Namens ist bereits vorhanden |
| $41 | der Ordner ist nicht leer |
| $47 | abgebrochen |
| $48 | keine weiteren Einträge in einer Liste (kein Fehler, der zu sehen sein sollte) |
| $49 | ein ungültiger Pfad: zu lang, ein Name zu lang oder nichts angegeben |
| $4A | kein Ordner |
| $4B | ein Ordner, wo eine Datei erwartet wurde |
| $4C, $4D | das Handle einer offenen Datei unbekannt oder alle Handles in Gebrauch |
| $4E | bei dieser Art von Pfad nicht unterstützt (zum Beispiel ein Programm, das aus einem nicht eingelegten Disk-Image gestartet wird: es zuerst einlegen) |
| $4F | der Ultimate hat abgelehnt (sein eigenes Dateisystem hat Nein gesagt) |
| $50 | Laufwerk E oder ein Disk-Image braucht einen leeren Laufwerksbuchstaben A-D |
| $51 | das Disk-Image ist in ein Laufwerk eingelegt: dieses Laufwerk benutzen |
| $52 | die Datei ist in einem anderen Task geöffnet |
| $53 | kein Platz für noch einen Task |
| $54 | der Ordner enthält versteckte Dateien (Namen, die mit „.“ beginnen; `rmdir` in gush fragt, bevor es sie löscht) |

Die eigenen Meldungen von gush („falsche Angaben (siehe help)“,
„keine rechtzeitige Antwort“ und die anderen) erscheinen immer in Worten.
