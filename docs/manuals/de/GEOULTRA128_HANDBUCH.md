---
title: GeoUltra128 Benutzerhandbuch
subtitle: "GeoUltra für den Commodore 128 mit einem Ultimate II+. Version 0.9.7 (Release Candidate 1)"
---

*Diese Übersetzung des englischen Handbuchs (GEOULTRA128_MANUAL) wurde mit KI (Claude) erstellt; maßgeblich ist das englische Original. Sie gehört zu Version 0.9.7.*

<!-- toc -->
<ul>
<li><a href="#über-geoultra128">Über GeoUltra128</a>
</li>
<li><a href="#erste-schritte">Erste Schritte</a>
<ul>
<li><a href="#was-gebraucht-wird">Was gebraucht wird</a></li>
<li><a href="#installation">Installation</a></li>
<li><a href="#starten">Starten</a></li>
</ul></li>
<li><a href="#die-zwei-bildschirme">Die zwei Bildschirme</a>
<ul>
<li><a href="#40-und-80-zeichen">40 und 80 Zeichen</a></li>
<li><a href="#der-desktop-in-80-zeichen">Der Desktop in 80 Zeichen</a></li>
<li><a href="#der-zeiger-in-80-zeichen">Der Zeiger in 80 Zeichen</a></li>
<li><a href="#geschwindigkeit">Geschwindigkeit</a></li>
</ul></li>
<li><a href="#die-tastatur">Die Tastatur</a>
</li>
<li><a href="#programme">Programme</a>
<ul>
<li><a href="#geos-128-programme">GEOS-128-Programme</a></li>
<li><a href="#tasks">Tasks</a></li>
<li><a href="#zurückschreiben">Zurückschreiben</a></li>
<li><a href="#basic">BASIC</a></li>
</ul></li>
<li><a href="#drucken">Drucken</a>
</li>
<li><a href="#was-noch-fehlt">Was noch fehlt</a>
</li>
<li><a href="#bekannte-probleme">Bekannte Probleme</a>
</li>
<li><a href="#was-getestet-wurde">Was getestet wurde</a>
</li>
</ul>
<!-- /toc -->

# Über GeoUltra128

GeoUltra128 ist GeoUltra für den Commodore 128: ein GEOS-kompatibles
System, das aus einer Moduldatei auf einem Ultimate II+ startet, seine
Laufwerke als Disk-Images in der REU hält und alles auf dem USB-Stick des
Ultimate speichert. Es läuft im eigenen Modus des C128, auf dem Bildschirm
mit 40 und auf dem mit 80 Zeichen, und soll vorhandene GEOS-128-Programme
ausführen, in 40 Zeichen auch GEOS-64-Programme.

Dieses Handbuch beschreibt, was auf dem C128 anders ist. Alles Übrige
funktioniert wie auf dem C64 und steht im **GeoUltra-Benutzerhandbuch**
(docs/manuals/de/GEOULTRA_HANDBUCH.md): Dateien und Ordner, Disk-Images,
Tasks, Themen, Zeichensätze, die Seriennummern. Das **Referenzhandbuch**
(docs/manuals/de/GEOULTRA_REFERENZ.md) beschreibt gush, die Shell, und die
Dateien auf dem Stick. Wo dort `GEOULTRA` steht, ist hier `GEOULTRA128`
gemeint.

Zwei Hinweise vorab:

- **GeoUltra128 ist jünger als die Version für den C64.** Es lief bisher
  auf wenigen echten C128. „Was getestet wurde“ zählt auf, was
  ausprobiert wurde, „Was noch fehlt“, was noch nicht geht. Am besten mit
  Kopien der Disk-Images arbeiten.
- Es verspricht **nicht**, dass jedes GEOS-Programm läuft, ebenso wenig wie
  die Version für den C64: GEOS hat viele Versionen, Erweiterungen und
  spätere Entwicklungen, und Programme, die sich auf undokumentierte
  Einzelheiten verlassen, können scheitern.

GeoUltra128 enthält keinen Code von Berkeley Softworks und liefert keine
GEOS-Software mit. GEOS-Programme, Zeichensätze und Dokumente sind die
eigenen Kopien des Anwenders und werden von Disk-Images aus benutzt.

*GeoUltra128 und dieses Handbuch wurden mit KI geschrieben (Claude von
Anthropic, unter der Leitung von Xander Mol); wie KI in GeoUltra eingesetzt
wird, steht in der README unter „Use of AI“.*

# Erste Schritte

## Was gebraucht wird

- Ein **Commodore 128**: gemacht für den flachen C128, den C128D und den
  C128DCR; ausprobiert auf einem flachen (PAL) und auf zwei C128DCR (NTSC).
- Ein **Ultimate II+** oder **II+L**. Ausprobiert ist die Firmware
  **3.14d**. Mit Firmware 3.15a zeigen viele C128 ein zerstörtes
  Ultimate-Menü, und Übertragungen zwischen der REU und dem Speicher des
  C128 gehen schief (Firmware-Issue 1541ultimate #1164); in diesem Fall
  3.14d benutzen.
- Ein **USB-Stick** im Ultimate, für den Ordner von GeoUltra128 und die
  Disk-Images. (Der Ultimate II+ hat keinen Steckplatz für SD-Karten.)
- Für den Bildschirm mit 80 Zeichen ein Monitor am **RGBI**-Anschluss, für
  40 Zeichen einer am Videoanschluss. GeoUltra128 selbst läuft auf jedem von
  beiden, aber viele Programme brauchen einen bestimmten: geoWrite 128 läuft
  nur in 80 Zeichen, die meisten GEOS-64-Programme nur in 40. Also am besten
  beide anschließen, oder einen Monitor mit beiden Eingängen.
- Eine **Maus 1351** oder eine kompatible in Port 1; ein Joystick oder eine
  NEOS-Maus lässt sich danach mit C=I wählen.
- Die eigenen GEOS-Programme als Disk-Images (D64, D71, D81 oder DNP).

Ein Ultimate 64 oder Commodore 64 Ultimate kann kein C128 sein; dort die
Version für den C64 benutzen. Die Version für den C64 braucht im C64-Modus
des C128 die Firmware 3.15, mit dem oben beschriebenen Problem.

## Installation

1. `geoultra128.crt` und `geoultra128.cfg` in einen gemeinsamen Ordner auf
   dem USB-Stick kopieren.
2. Auch die eigenen GEOS-Disk-Images auf den Stick kopieren, und zwar als
   Kopien: Programme schreiben darauf.
3. Einmal je Sitzung die Einstellungen laden: im Dateibrowser des Ultimate
   `geoultra128.cfg` auswählen und **Load Settings** wählen. Das stellt ein,
   was GeoUltra128 braucht:

   | Einstellung | Wert |
   | --- | --- |
   | RAM Expansion Unit | Enabled |
   | REU Size | 16 MB |
   | Command Interface | Enabled |
   | PHI2 edge recovery | Enabled (ohne sie blieb der zum Testen benutzte C128 mit einem Ultimate II+ ab und zu hängen) |
   | IEC-Drucker, Emulation | Enabled, Epson FX-80 (nur zum Drucken) |

   Firmware 3.14d lädt die Datei beim Start des Moduls nicht von selbst,
   3.15 schon. Wer sich diesen Schritt sparen will, stellt die ersten vier
   im Menü des Ultimate selbst ein und speichert sie dort.

   **„REU copies skip bytes: change PHI2 edge recovery.“** Beim Start prüft
   GeoUltra128 etwa eine Sekunde lang die REU. Diese Meldung heißt, dass eine
   Kopie ein Byte ausgelassen hat; GeoUltra128 kann dann jederzeit hängen
   bleiben. Die Einstellung im Menü des Ultimate umstellen (C64 and Cartridge
   Settings), dort speichern und neu starten; wer `geoultra128.cfg` lädt, ändert
   auch dort die Zeile `PHI2 edge recovery=`, sonst stellt die Datei sie zurück.
   Am zum Testen benutzten II+ musste sie eingeschaltet sein. Ein Ultimate II+L
   braucht sie vielleicht ausgeschaltet: Mit einer Testversion der Firmware (keiner
   veröffentlichten) waren die Kopien am selben C128 nur so richtig. Mit einer beliebigen Taste startet GeoUltra128 trotzdem.
   Die Hänger mit Firmware 3.15a behebt die Einstellung nicht.

## Starten

Zuerst die Taste **40/80 DISPLAY** des C128 einstellen: unten für 80
Zeichen, oben für 40. Dann im Dateibrowser des Ultimate `geoultra128.crt`
auswählen und starten.

Das Startbild (auf Englisch) bleibt stehen, bis der Desktop erscheint; seine
Statuszeile nennt, was GeoUltra128 gerade tut. Es steht auf dem
80-Zeichen-Bildschirm, gleich wie die Taste steht: mit 64 KB Videospeicher
farbig, mit 16 KB schwarz auf grau. Auch der 40-Zeichen-Bildschirm zeigt es,
mit der Zeile „Starting on 80 columns; hold 4 for 40“: **4** gedrückt halten,
bis der Desktop erscheint, dann kommt er mit 40 Zeichen. „No REU found“ und
„The REU is too small“ bedeuten, dass Schritt 3
von oben fehlt.

![Das Startbild auf dem 80-Zeichen-Bildschirm](../../images/c128-start.png)

Beim ersten Mal fragt GeoUltra128 nach seinem **Ordner**. Mit **Ja** legt
es `GEOULTRA128` auf dem Stick an; dorthin kommen die Einstellungen, die
Liste der eingelegten Images, Zeichensätze, Ausdrucke und die gespeicherte
Sitzung. Es ist ein eigener Ordner neben `GEOULTRA`: Ein Stick kann beiden
Versionen dienen, der für den C64 und der für den C128, und keine ändert die
Einstellungen der anderen. Disk-Images dürfen überall auf dem Stick liegen,
auch im Ordner der anderen Version.

Drei Tasten ändern den Start, wie auf dem C64: **SHIFT** überspringt die
Startprogramme (auto-exec), **C=** beginnt neu ohne die gespeicherte
Sitzung, **CTRL** ist ein sicherer Start mit den Standardwerten. Die Taste
drücken, wenn „Copying the system to the REU“ auf dem Bildschirm steht, und
halten, bis der Desktop erscheint. **Nicht früher:** Mit gedrückter C=-Taste
beim Einschalten oder Reset geht ein C128 in seinen C64-Modus.

# Die zwei Bildschirme

## 40 und 80 Zeichen

Beim Einschalten oder Reset des C128 wählt die Taste 40/80 DISPLAY den
Bildschirm. Ein Neustart aus GeoUltra128 heraus, auch der **komplette
Neustart**, bleibt auf dem benutzten Bildschirm. Soll die Taste stehen
bleiben, wie sie ist, zum Beispiel auf 40 für das Menü des Ultimate, dann den
Bildschirm unter **Einstellungen > System > Start** in der Zeile **Zeichen**
wählen: **40/80-Taste** (wie die Taste steht), **40** oder **80**. Auf diesem
Bildschirm erscheint der Desktop; der Start selbst läuft immer auf dem
80-Zeichen-Bildschirm. Beim sicheren
Start (CTRL) gilt wieder die Taste. Während
GeoUltra128 läuft, wechselt ihn **geos > auf 40 Zeichen umschalten** (oder
**auf 80 Zeichen umschalten**), der letzte Punkt des Menüs geos, oder auf
dem Desktop **C=8**. Der
Desktop erscheint auf dem anderen Bildschirm mit den Ordnern, die offen
waren. Folgt der Monitor der Taste, dann auch sie umstellen.

Eine Sitzung, die nach dem Ruhezustand oder einem Neustart zurückkommt,
erscheint auf dem Bildschirm, auf dem sie zuletzt war, gleich wie die Taste
steht. Läuft GeoUltra128 mit 40 Zeichen, dann steht das auf dem
80-Zeichen-Bildschirm. Umgekehrt bleibt der 40-Zeichen-Bildschirm leer: Mit
80 Zeichen läuft der C128 mit 2 MHz, und der 40-Zeichen-Chip zeigt dann kein
Bild. Bleibt der Monitor dunkel, dann zuerst seinen anderen Eingang wählen.

Das Menü des Ultimate selbst erscheint nur auf dem 40-Zeichen-Bildschirm. Mit
80 Zeichen öffnet sein Knopf das Menü zwar auch, aber es ist nicht zu sehen,
und der C128 steht still, als wäre er abgestürzt. Den Knopf noch einmal
drücken, dann läuft alles weiter. Also zuerst auf 40 Zeichen umschalten
(**C=8** auf dem Desktop), dann das Menü öffnen.

In der Datei eines Programms steht, für welchen Bildschirm es gemacht ist:

- **beide**: Es startet auf dem Bildschirm, der gerade benutzt wird;
- **nur 80 Zeichen**, zum Beispiel geoWrite 128;
- **nur 40 Zeichen**, wie die meisten GEOS-64-Programme.

Braucht ein geöffnetes Programm oder Dokument den anderen Bildschirm, fragt
GeoUltra128 „Auf 40 Zeichen umschalten für“ mit dem Namen. Mit **Ja**
wechselt der Bildschirm, und das Programm startet dort. Bei einem
Hilfsmittel aus dem Menü geos wechselt der Bildschirm, und es wird dort noch
einmal ausgewählt.

## Der Desktop in 80 Zeichen

![Die breite Liste in 80 Zeichen: Name, Typ, Größe, Datum und Zeit.](../../images/c128-list-de.png)

*Die breite Liste in 80 Zeichen: Name, Typ, Größe, Datum und Zeit.*

In 40 Zeichen ist der Desktop derselbe wie auf dem C64. In 80 Zeichen hat
er eine eigene Aufteilung:

- **Die breite Liste** zeigt Name, Typ, Größe, Datum und Zeit
  nebeneinander. Ein Klick auf eine **Überschrift** sortiert nach dieser
  Spalte, ein zweiter kehrt die Reihenfolge um; ein Pfeil zeigt, welche es
  ist.
- **Anzeige > Anzeige > Informationsfeld** (oder der Knopf für die Anzeige in
  der Symbolleiste) lässt neben der Liste ein Feld stehen mit dem, was über
  den ausgewählten Eintrag bekannt ist: Symbol, Typ, Größe, Daten, Autor und
  Kommentar. Es folgt etwa eine halbe Sekunde nach dem Stillstand. Auf `../`
  zeigt es den Ordner, in dem Sie sind. Die einfache Liste aus 40 Zeichen ist
  hier die breite Liste; das Feld kommt nur, wenn Sie es wählen.
- **Symbole**: fünf in einer Reihe, lange Namen in zwei Zeilen.
- **Zwei Fenster** behalten die Seitenleiste: Ein Klick darin geht an das
  aktive Fenster.
- **Farben** folgen dem Thema, wie in 40 Zeichen, auf einem C128 mit 64 KB
  Videospeicher (der C128DCR und andere mit der Speichererweiterung). Mit
  16 KB hat das Bild zwei Farben.

![Das Informationsfeld.](../../images/c128-panel-de.png)

*Das Informationsfeld.*

![Zwei Fenster mit der Seitenleiste.](../../images/c128-panes-de.png)

*Zwei Fenster mit der Seitenleiste.*

**gush**, die Kommandozeile, hat hier 80 Zeichen in der Zeile statt der 53
des C64. Die erste Zeile zeigt auch das Datum, die letzte die eigenen
Funktionstasten, die mit `alias` belegt werden, zum Beispiel
`alias F1='ls -l'`.

![gush in 80 Zeichen.](../../images/c128-gush-de.png)

*gush in 80 Zeichen.*

**Die Einstellungen** haben dieselben Gruppen und Seiten wie in 40 Zeichen,
dazu rechts ein Feld, das sie erklärt: zuerst die Seite und, sobald der
Zeiger auf einer Einstellung ruht, diese Einstellung. Die Seiten Design und
REU brauchen den Platz selbst.

![Die Einstellungen in 80 Zeichen, mit dem Feld, das sie erklärt.](../../images/c128-settings-de.png)

*Die Einstellungen in 80 Zeichen, mit dem Feld, das sie erklärt.*

## Der Zeiger in 80 Zeichen

Der Zeiger von GEOS 128 hat in 80 Zeichen 16 x 8 Punkte, jeder halb so breit
wie in 40 Zeichen. Die vier Zeiger aus Einstellungen > Aussehen > Zeiger haben
deshalb eine eigene Fassung dafür, schwarz mit weißem Rand; die gewählte Farbe
gilt für 40 Zeichen. Ein eigener Zeiger erscheint in 80 Zeichen, wenn seine
Datei einen Teil `[pointer80]` hat; ohne ihn sehen Sie dort den klassischen
Pfeil. mkpointer (Handbuch der Werkzeuge) macht diesen Teil aus einem zweiten
Bild. Programme wie geoPaint können weiterhin einen eigenen Zeiger setzen.

## Geschwindigkeit

In 80 Zeichen läuft der C128 mit 2 MHz, wie unter GEOS 128, in 40 Zeichen
mit 1 MHz, weil das Bild mit 40 Zeichen das braucht. GeoUltra128 schaltet
selbst um; einzustellen gibt es nichts.

# Die Tastatur

Die zusätzlichen Tasten des C128 funktionieren in GeoUltra128 und werden an
Programme so weitergegeben, wie GEOS 128 es tut:

| Taste | |
| --- | --- |
| Cursortasten oben | wie die Cursortasten unten; in der Liste bewegen sie den Cursor |
| Ziffernblock 0-9, +, -, . | dieselben Zeichen |
| ENTER | wie RETURN: in den eigenen Dialogboxen von GeoUltra128, in der Liste des Desktops und in gush |
| ESC | in den eigenen Dialogboxen von GeoUltra128 wie Abbruch |
| CAPS LOCK (auf deutschen Geräten ASCII/DIN) | solange sie unten ist, sind Buchstaben groß; die anderen Tasten bleiben, wie sie sind |
| TAB, HELP, ALT, LINE FEED, NO SCROLL | gehen an das Programm; der Desktop benutzt sie nicht |

In den Dialogboxen von Programmen bewirken ENTER und ESC das, was das
Programm daraus macht. **C=** und **RUN/STOP** zusammen öffnen die Liste der
Tasks, wie auf dem C64.

# Programme

GUlliver (das Web, Gopher) und GUru (Mailboxen) sind für GeoUltra gemacht und
füllen beide Bildschirme; das Disk-Image mit ihnen kommt nach `GEOULTRA128/apps`, und
**Programme** in der Seitenleiste des Desktops startet sie (GUlliver-GUru-Handbuch).

## GEOS-128-Programme

![Die Liste der Tasks in 80 Zeichen.](../../images/c128-tasks-de.png)

*Die Liste der Tasks in 80 Zeichen.*

Das Image mit dem Programm einlegen und das Programm oder eines seiner
Dokumente doppelt anklicken.

**geoWrite 128 und geoSpell 128** gehören zu der GEOS-Diskette, mit der sie
installiert wurden. Bei einer anderen Seriennummer melden sie „Please reboot
your system using the same GEOS disk“. Für die eigenen lizenzierten Kopien
bekommt GeoUltra128 die Nummer der eigenen GEOS-128-Startdiskette: ihr Image
einlegen und unter Einstellungen > Programme > Seriennummern auf
**Startdiskette** klicken, oder die Nummer dort eintippen (siehe
„Seriennummern“ im GeoUltra-Benutzerhandbuch). Sie steht in
`GEOULTRA128/SETTINGS.INI`, die Version für den C64 kann also eine andere
haben. Ohne Nummer in den Einstellungen sucht GeoUltra128 auch bei jedem
Start auf seinen Laufwerken nach einer Startdiskette. Es liest die Nummer aus
`GEOBOOT128` von GEOS 128 und aus `GEOBOOT` von GEOS 64; auf einem Laufwerk
kommt die von GEOS 128 zuerst. Kopiergeschützte Original-Startdisketten haben
keine der beiden Dateien: dann die Nummer eintippen.

**Vier Laufwerke.** Die Programme von Berkeley kennen nur die Laufwerke A und
B. Wie auf dem C64 ändert GeoUltra128 ihre Laufwerksumschaltung im Speicher,
so dass die Dateiauswahl von geoWrite 128, geoSpell 128, geoCalc 128, geoFile
128, geoMerge und geoPublish die Buchstaben A bis D zeigt, ebenso die von Photo Manager und
Text Manager (2.1). In 40 und 80 Zeichen zeigt sie acht
Dateien und Größe und Datum der gewählten. **Das Jahr** ist in geoWrite
128, geoMerge und geoLaser 2026, nicht 1926. Die Dateien auf den Disketten
werden nicht geändert.

## Tasks

Bis zu **vier** Tasks laufen nebeneinander, in 40 und in 80 Zeichen; jeder
behält seinen eigenen Bildschirm, auch wenn einer in 40 und ein anderer in
80 Zeichen läuft. Ein Task braucht auf dem C128 mehr von der REU als auf dem
C64, weil ein Programm beide Speicherhälften zu 64 KB benutzen kann.

## Zurückschreiben

Geänderte Disk-Images werden einige Sekunden, nachdem ein Programm
geschrieben hat, auf den Stick zurückgeschrieben. Das vor dem Ausschalten
abwarten oder geos > GeoUltra > **Ruhezustand** wählen: Es schreibt alles
zurück und meldet, wann ausgeschaltet werden kann.

## BASIC

geos > GeoUltra > **BASIC** verlässt GeoUltra und startet BASIC 7.0, auf dem
Bildschirm, der gerade benutzt wird. Beim Öffnen einer Programmdatei auf
Laufwerk A bis D kommt die Frage „In BASIC starten?“, und das Programm läuft
dort. Ein auf dem C64 gespeichertes BASIC-Programm kommt an die Stelle, die
der C128 dafür hat; ob es läuft, hängt vom Programm ab, und Maschinenprogramme
für den C64 laufen im C128-Modus nicht. Die Diskette in Laufwerk 8 wird nicht
gebootet. Ein Reset bringt GeoUltra zurück.

BASIC, der Reset zurück zu GeoUltra und Programmdateien, auf einem C128 und auf
einem C64 gespeichert, sind auf einem echten C128 ausprobiert.

# Drucken

Die eigenen Treiber von GeoUltra128 liegen auf dem Systemlaufwerk E, wie auf
dem C64: **GU Epson FX-80** und **GU Commodore MPS** für einen Drucker mit
der Gerätenummer 4, auch den virtuellen Drucker des Ultimate, dazu die
PDF-Treiber, die Dateien in `GEOULTRA128/print` schreiben
(siehe „Drucken“ im GeoUltra-Benutzerhandbuch). In VICE hat geoWrite 128 ein
Dokument mit dem Epson-Treiber gedruckt; die PDF-Treiber haben aus
Testseiten richtige Dateien gemacht, für A4- und Letter-Papier. Auf
einem echten C128 hat der PDF-Treiber eine Broschüre von vier Seiten aus
geoWrite 128 richtig, aber langsam gedruckt (etwa 5 Minuten je Seite); seitdem
öffnet er weniger Dateien, dort noch nicht gemessen. GU PostScript läuft mit
80 und mit 40 Zeichen, in VICE und auf einem echten C128 ausprobiert. Der virtuelle Drucker des Ultimate
ist auf einem C128 noch nicht ausprobiert.

Mit Firmware 3.14d stellt die Wahl eines Treibers den virtuellen Drucker
nicht um: seine Emulation (Epson FX-80 oder MPS) im Menü des Ultimate
einstellen.

# Was noch fehlt

- **Die Druckertreiber von GEOS selbst** für einen Drucker am seriellen Bus: nicht ausprobiert,
  stattdessen die von GeoUltra128 benutzen („Drucken“).
- **Echte Diskettenlaufwerke** am seriellen Bus, wie auf dem C64.
- **CP/M und der C64-Modus** gehören nicht zu GeoUltra128.

# Bekannte Probleme

- **Firmware nach 3.14d:** Mit 3.15a und 3.16 gingen auf dem zum Testen benutzten
  C128 Kopien zwischen der REU und dem Speicher schief, und GeoUltra128 blieb hängen
  ([dem Hersteller des Ultimate gemeldet](https://github.com/GideonZ/1541ultimate/issues/1164)).
  Bitte 3.14d benutzen.
- **Ein Programm bleibt beim Start oder beim Beenden einmal hängen**
  ([#124](https://github.com/xahmol/geoultra/issues/124)): zweimal gesehen, bevor „PHI2
  edge recovery“ eingeschaltet war, seitdem nicht mehr. Die Einstellung also so lassen,
  wie der Test beim Start sie verlangt („Installation“). Wenn es trotzdem vorkommt,
  bitte melden.
- **„Systemfehler nahe $AD60“** beim Öffnen von `usb0` in 40 Zeichen, nach Programmen in
  80 Zeichen ([#155](https://github.com/xahmol/geoultra/issues/155)): einmal gemeldet,
  nie wiederholt, Ursache unbekannt. Was ein Programm noch nicht gespeichert hat, ist
  dann verloren; also ab und zu speichern.

# Was getestet wurde

**Auf einem echten C128** (einem flachen, europäischen, mit Ultimate II+,
Firmware 3.14d), von Hand vom 24. bis 26. Dezember 2026: der Start in 40 und
80 Zeichen; Images einlegen und herausnehmen; Ordner anlegen, umbenennen und
löschen; Dateien kopieren; schnelles Tippen, der Ziffernblock und die
Cursortasten; geoPaint 128 mit einem Bild, das gespeichert und wieder
geöffnet wurde; der Start von geoWrite 128, geoCalc 128, geoFile 128 und
geoSpell 128 und der deutschen geoWrite, geoPaint, geoSpell, geoMerge und
geoLaser; die Laufwerksumschaltung von geoWrite über alle Laufwerke; der
Wechsel zwischen Tasks und zwischen den beiden Bildschirmen; der Ruhezustand mit zwei und drei Tasks, zurück nach
der Reset-Taste und nach dem Aus- und Einschalten; das Modul, das von selbst
startet, wenn es im Ultimate als Modul eingestellt ist. **Einige Hänger** dort
(beim Wechsel von 80 zu 40 Zeichen, beim Verlassen von geoFile 128, beim Öffnen
von geoSpell 128) traten auf, während „PHI2 edge recovery“ ausgeschaltet war;
mit der Einstellung blieb der Wechsel nicht mehr hängen, und die beiden anderen
sind bisher nicht wieder aufgetreten. Das Mausrad (ein MouSTer), der
Druck eines Dokuments mit vier Seiten als PDF und als PostScript, Programmdateien
in BASIC 7.0 und der Ruhezustand über drei Mal Aus- und Einschalten waren dort
auch gut. Für Beta 7 wurden dort der Start, die Programme, die den Videochip
verändert hinterlassen, 40 und 80 Zeichen und der Ruhezustand noch einmal
ausprobiert, mit Firmware 3.14d.

**Auf zwei NTSC-C128DCR mit einem Ultimate II+L:** GeoUltra128 startet, bestätigt
von Bruce Thomas und CeeAytch; Bruce Thomas hat auch Spiele und mit geoBASIC
gemachte Programme ausprobiert.

**In VICE 3.10** (x128, mit einer REU von 16 MB): Die Routinen des Kernals
werden in 1129 Fällen mit GEOS 128 2.0 verglichen, in 40 und in 80 Zeichen.
geoWrite 128, geoSpell 128 und geoPaint 128 starten, geoWrite 128 öffnet und druckt ein
Dokument, geoSpell 128 und geoPaint 128 wechseln zwischen vier Laufwerken, und eine Partie
GeoLudo beginnt auf beiden Bildschirmen. Damit ist geprüft, dass sie starten,
nicht, dass alles in jedem Programm funktioniert.

**Nicht ausprobiert:** der C128D im Kunststoffgehäuse und andere Firmware als 3.14d im täglichen Gebrauch.

Berichte darüber, was funktioniert und was nicht, sind willkommen: siehe
`CONTRIBUTING.md` dafür, was eine Fehlermeldung braucht; bitte auch das
Modell des C128, den Videospeicher (16 oder 64 KB), den Bildschirm und die
Firmware nennen.
