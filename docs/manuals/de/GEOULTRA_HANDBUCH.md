---
title: GeoUltra-Benutzerhandbuch
subtitle: Version 0.9.7 (Release Candidate 1), Ultimate-64-Familie
lang: de
---

*Diese Übersetzung des englischen Handbuchs (GEOULTRA_MANUAL) wurde mit KI (Claude) erstellt; maßgeblich ist das englische Original. Sie gehört zu Version 0.9.7 (Release Candidate 1).*

<!-- toc -->
<ul>
<li><a href="#über-geoultra">Über GeoUltra</a>
</li>
<li><a href="#erste-schritte">Erste Schritte</a>
<ul>
<li><a href="#was-gebraucht-wird">Was gebraucht wird</a></li>
<li><a href="#installation">Installation</a></li>
<li><a href="#aktualisieren-einer-früheren-version">Aktualisieren einer früheren Version</a></li>
<li><a href="#starten">Starten</a></li>
<li><a href="#die-ersten-disk-images">Die ersten Disk-Images</a></li>
<li><a href="#seriennummern-der-anwendungen">Seriennummern der Anwendungen</a></li>
<li><a href="#ruhezustand-und-ausschalten">Ruhezustand und Ausschalten</a></li>
</ul></li>
<li><a href="#der-desktop">Der Desktop</a>
<ul>
<li><a href="#der-bildschirm">Der Bildschirm</a></li>
<li><a href="#navigieren">Navigieren</a></li>
<li><a href="#ansichten-und-sortierung">Ansichten und Sortierung</a></li>
<li><a href="#zwei-fenster">Zwei Fenster</a></li>
<li><a href="#ziehen-und-ablegen">Ziehen und Ablegen</a></li>
<li><a href="#dateien-und-ordner">Dateien und Ordner</a></li>
<li><a href="#eine-diskette-überprüfen">Eine Diskette überprüfen</a></li>
<li><a href="#die-größe-eines-dnp-laufwerks">Die Größe eines DNP-Laufwerks</a></li>
<li><a href="#die-menüs">Die Menüs</a></li>
<li><a href="#die-symbolleiste">Die Symbolleiste</a></li>
<li><a href="#zwischenablage">Zwischenablage</a></li>
</ul></li>
<li><a href="#disk-images-und-laufwerke">Disk-Images und Laufwerke</a>
<ul>
<li><a href="#die-laufwerke-a-bis-e">Die Laufwerke A bis E</a></li>
<li><a href="#einlegen-und-auswerfen">Einlegen und Auswerfen</a></li>
<li><a href="#sticks-die-sd-karte-und-das-entfernen-eines-sticks">Sticks, die SD-Karte und das Entfernen eines Sticks</a></li>
<li><a href="#ein-image-öffnen-ohne-es-einzulegen">Ein Image öffnen, ohne es einzulegen</a></li>
<li><a href="#laufwerke-was-wo-funktioniert">Laufwerke: was wo funktioniert</a></li>
</ul></li>
<li><a href="#programme-und-dokumente">Programme und Dokumente</a>
<ul>
<li><a href="#dokumente-öffnen">Dokumente öffnen</a></li>
<li><a href="#basic-programme">BASIC-Programme</a></li>
<li><a href="#tasks">Tasks</a></li>
<li><a href="#hilfsmittel">Hilfsmittel</a></li>
</ul></li>
<li><a href="#einstellungen">Einstellungen</a>
<ul>
<li><a href="#sprachpakete">Sprachpakete</a></li>
<li><a href="#designs">Designs</a></li>
</ul></li>
<li><a href="#die-reu-aufteilung-und-einstellungen">Die REU: Aufteilung und Einstellungen</a>
<ul>
<li><a href="#die-teile">Die Teile</a></li>
<li><a href="#die-reu-der-programme">Die REU der Programme</a></li>
<li><a href="#die-einstellungen-und-ihre-vor--und-nachteile">Die Einstellungen und ihre Vor- und Nachteile</a></li>
</ul></li>
<li><a href="#drucken">Drucken</a>
<ul>
<li><a href="#einen-drucker-wählen">Einen Drucker wählen</a></li>
<li><a href="#die-druckwarteschlange">Die Druckwarteschlange</a></li>
<li><a href="#postscript">PostScript</a></li>
</ul></li>
<li><a href="#zeichensätze">Zeichensätze</a>
<ul>
<li><a href="#die-zeichensätze-von-geoultra">Die Zeichensätze von GeoUltra</a></li>
<li><a href="#systemzeichensätze">Systemzeichensätze</a></li>
</ul></li>
<li><a href="#seriennummern">Seriennummern</a>
<ul>
<li><a href="#die-umgehung">Die Umgehung</a></li>
<li><a href="#programme-von-ihren-originaldisketten-installieren">Programme von ihren Originaldisketten installieren</a></li>
</ul></li>
<li><a href="#grenzen-und-bekannte-probleme">Grenzen und bekannte Probleme</a>
</li>
<li><a href="#was-getestet-wurde">Was getestet wurde</a>
</li>
</ul>
<!-- /toc -->

# Über GeoUltra

GeoUltra ist ein GEOS-kompatibles System für den Commodore 64 mit einem
Ultimate. Es startet aus einer Moduldatei auf dem Ultimate, hält seine
Laufwerke als Disk-Images in der REU und speichert alles auf dem USB-Stick
oder der SD-Karte des Ultimate: Disk-Images, Einstellungen, Ausdrucke. Es
bringt einen eigenen Desktop mit (einen Dateimanager für die GEOS-Laufwerke
und das Dateisystem des Ultimate), ein Programm für die Einstellungen, eine
Shell (gush), eigene Zeichensätze und Druckertreiber sowie ein Programm, das
geoWrite-Dokumente in PostScript umwandelt.

GeoUltra soll vorhandene GEOS-Anwendungen ausführen: Es behält die
Programmierschnittstelle von GEOS 2.0 dort, wo GEOS 2.0 sie angelegt hat,
und seine Routinen werden gegen das Verhalten von GEOS 2.0 geprüft. Es
verspricht **nicht**, dass jede GEOS-Anwendung läuft. Die GEOS-Welt hat
viele Versionen, Erweiterungen und spätere Entwicklungen, manche davon
verloren, und Programme, die sich auf undokumentierte Einzelheiten
verlassen, können scheitern. Dasselbe gilt für die Hardware:
Peripheriegeräte werden nach bestem Bemühen unterstützt. „Was getestet
wurde“ am Ende dieses Handbuchs zählt auf, was ausprobiert wurde.

GeoUltra enthält keinen Code von Berkeley Softworks und liefert keine
GEOS-Software mit. GEOS-Anwendungen, Zeichensätze und Dokumente sind die
eigenen Kopien des Anwenders und werden von Disk-Images aus benutzt.

Dies ist ein **Release Candidate**, eine letzte Testversion vor 1.0: In den bisherigen Tests funktioniert sie für den
täglichen Gebrauch, aber mit Ecken und Kanten ist zu rechnen. Vor dem Beginn
die Disk-Images sichern (GeoUltra behält außerdem eine Kopie jedes Images,
bevor es zum ersten Mal darauf schreibt; siehe „Disk-Images und Laufwerke“).

Für den PC gibt es ein zweites Handbuch
(docs/manuals/de/WERKZEUGE_HANDBUCH.md), **GeoUltra-PC-Werkzeuge**:
Programme, die GEOS-Disk-Images anlegen und füllen, geoWrite-Dokumente nach
Word, Markdown und PostScript und aus Word und Markdown umwandeln, aus
geoPaint-Bildern PNG-Dateien machen und umgekehrt und GEOS-Zeichensätze
erzeugen.

# Erste Schritte

## Was gebraucht wird

- Ein **Ultimate 64** oder **Ultimate 64 Elite** mit Firmware **3.15** oder
  neuer oder ein **Commodore 64 Ultimate** mit Firmware **1.2.0** oder neuer
  (der C64 Ultimate nummeriert seine Firmware selbst; 1.2.0 entspricht
  3.15). Ältere Firmware kennt den Modultyp von GeoUltra (Megabyter) nicht
  und antwortet „This command is not supported on this architecture“.
- Oder ein **C64 mit Ultimate II+ oder II+L**: Tester benutzen GeoUltra dort.
  Es läuft mit den 1 MHz des C64, also langsamer als auf einem Ultimate 64,
  und ohne Turbo und Palette. Der Autor hat diese Kombination nicht getestet.
  (Für den C128 gibt es GeoUltra128, mit eigenem Handbuch.)
- Die **REU** des Ultimate auf **16 MB** gestellt und sein **Command
  Interface** eingeschaltet. Die Konfigurationsdatei, die mit GeoUltra
  kommt, stellt beides ein (siehe unten).
- Ein **USB-Stick** (oder die SD-Karte) für den GeoUltra-Ordner und die
  Disk-Images.
- Eine **Maus**: eine 1351 (oder kompatible) in Port 1 oder eine USB-Maus am
  Ultimate 64. Ein Joystick oder eine NEOS-Maus lässt sich danach mit C=I
  wählen; bis dahin bewegt CTRL mit den Cursortasten den Zeiger.
- Die eigenen GEOS-Anwendungen als Disk-Images (D64, D71, D81 oder DNP).
  Desktop, Einstellungen, Shell, Zeichensätze und Druckertreiber von
  GeoUltra sind eingebaut; Anwendungen wie geoWrite und geoPaint nicht.

## Installation

Der Download (`geoultra-<version>-crt.zip`, unter „Assets“ auf der
Release-Seite; die Archive „Source code“, die GitHub hinzufügt, sind der
Quelltext, nicht das System) enthält:

- `geoultra64.crt` und `geoultra64.cfg`: das System;
- `ultimate2/geoultra64.cfg`: eine andere Einstellungsdatei, für ein Ultimate
  II+ oder II+L (siehe „Starten“);
- `network/`: GUlliver und GUru, für das Web und für Mailboxen, mit eigenem
  Handbuch (auf Englisch);
- `de/`: die vier Handbücher auf Deutsch: dieses, `GEOULTRA_REFERENZ.pdf`
  (gush, die Dateien auf dem Stick, Fehlernummern),
  `WERKZEUGE_HANDBUCH.pdf` (die PC-Werkzeuge) und `COMPANION_HANDBUCH.pdf`
  (GeoUltra Companion);
- `GEOULTRA_MANUAL.pdf`, `GEOULTRA_REFERENCE.pdf`, `TOOLS_MANUAL.pdf` und
  `COMPANION_MANUAL.pdf`: dieselben auf Englisch;
- `samples/geoultra-samples.d81`: Beispieldokumente für geoWrite (eine
  Broschüre, eine Schnellstart-Anleitung, ein Brief) und das GeoUltra-Logo
  als geoPaint-Bild; `samples/brochure.pdf` und `samples/quickstart.pdf`
  sind die Broschüre und die Anleitung als PDF;
- `samples/de/`: dasselbe auf Deutsch, für deutsche GEOS-Programme
  (Einstellungen > System > Sprache > Programme: Deutsch, Settings >
  System > Language > Programs: German), mit den GE-Zeichensätzen, die sie
  verwenden, auf der Diskette (siehe „Die Zeichensätze von GeoUltra“);
- `lang/`: die Sprachpakete (siehe „Sprachpakete“) und `geoultra-fonts.d81`, die
  Zeichensätze mit den Buchstaben anderer Sprachen;
- `README.pdf`, `LICENSE` und `READ_ME_FIRST.txt`.

Installieren:

1. `geoultra64.crt` und `geoultra64.cfg` in einen gemeinsamen Ordner auf dem
   Stick oder der SD-Karte kopieren, zum Beispiel `/USB0/GEOULTRA/`. Beide
   Namen beibehalten: Der Ultimate findet die `.cfg` über den Namen der
   `.crt`.
2. Die eigenen GEOS-Disk-Images auf den Stick kopieren und auf Wunsch
   `samples/geoultra-samples.d81`: In ein Laufwerk eingelegt (siehe „Die
   ersten Disk-Images“ weiter unten), lassen sich seine Dokumente im eigenen
   geoWrite 2.1 öffnen.

Das ist alles. Beim ersten Start legt GeoUltra seinen Ordner `GEOULTRA` auf
dem ersten Gerät an, das es von `/USB0`, `/USB1`, `/USB2` und `/SD` findet,
mit einer leeren Liste einzulegender Disk-Images. Der Ultimate benennt einen
USB-Stick nach dem Anschluss, in dem er steckt: Ein Stick im internen
Anschluss des Ultimate 64 ist `/USB2`, einer an einem USB-Hub zum Beispiel
`/USB12`. Sticks an einem Hub oder in einem Kartenleser kommen nach `/USB2`
und vor `/SD`.

## Aktualisieren einer früheren Version

**Kurz gesagt:** `geoultra64.crt` und `geoultra64.cfg` durch die neuen
ersetzen und die neue `geoultra64.crt` starten. Mehr braucht eine
Aktualisierung nicht.

Einstellungen und Dateien bleiben, wo sie sind: Der GeoUltra-Ordner
`GEOULTRA` (MOUNTS.INI, SETTINGS.INI, RECENT.INI, die Disk-Images,
Zeichensätze und der Ordner print) wird von der neuen Version so benutzt,
wie er ist. `SETTINGS.INI` enthält alles, was in den Einstellungen gewählt
wurde, auch die Seriennummern, und `MOUNTS.INI` die eingelegten Images;
`geoultra64.crt` und `.cfg` enthalten keine persönlichen Einstellungen, beim
Ersetzen geht also nichts verloren.

Beim ersten Start vermerkt die neue Version ihre Versionsnummer in
`SETTINGS.INI` (`[system] version=`). Von da an zeigt ein Start nach einer
Aktualisierung einmal „GeoUltra wurde aktualisiert von ... auf ...“
(GeoUltra was updated from ... to ...). Eine Sitzung, die von einer anderen
Version (oder einem anderen Build) im Ruhezustand gespeichert wurde, kann
diese nicht fortsetzen: Sie wird in `HIBERNAT.OLD` umbenannt, und derselbe
Hinweis sagt das. Mehr ist nicht nötig; die Disk-Images wurden
zurückgeschrieben, bevor die Sitzung gespeichert wurde.

**Für zusätzliche Sicherheit**, wenn Vorsicht gewünscht ist:

1. In der alten Version die Dokumente speichern und die Programme beenden,
   dann GeoUltra verlassen (geos > GeoUltra > BASIC oder ausschalten). Eine
   im Ruhezustand gespeicherte Sitzung geht nicht verloren (sie wird als
   `HIBERNAT.OLD` aufbewahrt), kann aber von der neuen Version nicht
   fortgesetzt werden.
2. Den ganzen Ordner `GEOULTRA` als Sicherung auf den PC kopieren.
3. `geoultra64.crt` und `geoultra64.cfg` in dem Ordner ersetzen, aus dem
   GeoUltra gestartet wird; auf Wunsch die neuen Handbücher und Beispiele
   mitkopieren.
4. Die neue `geoultra64.crt` starten. Die Info-Box (geos > GeoUltra >
   GeoUltra-Info, GeoUltra info) zeigt die neue Version.

**Wenn GeoUltra nach einer Aktualisierung nicht normal startet**, beim Start
**CTRL** gedrückt halten (siehe „Starten“): ein sicherer Start mit den
Standardwerten, aus dem heraus sich die Einstellungen reparieren lassen.
Hilft auch das nicht, das Problem bitte als Issue auf GitHub melden
(github.com/xahmol/geoultra/issues) und den Ordner `GEOULTRA` aufbewahren,
wie er ist, damit sich das Problem nachstellen lässt.

**Von 0.9.6 Beta 7 auf 0.9.7 Release Candidate 1:** die beiden Dateien ersetzen;
eine von Beta 7 im Ruhezustand gespeicherte Sitzung wird als `HIBERNAT.OLD`
aufbewahrt. Im Desktop kommt die Info zu einer Datei jetzt mit **C=D**; **C=I**
wählt den Eingabetreiber. Für eine andere Sprache oder für GUlliver und GUru die
gewünschten Dateien aus dem Download mitkopieren: siehe „Sprachpakete“ und das
Handbuch zu GUlliver und GUru.

**Von 0.9.5 Beta 6 auf 0.9.6 Beta 7:** außer dem Ersetzen der beiden Dateien
ist nichts zu tun; eine von Beta 6 im Ruhezustand gespeicherte Sitzung wird
als `HIBERNAT.OLD` aufbewahrt. GeoUltra findet seinen Ordner jetzt auf jedem
USB-Gerät des Ultimate, auch an einem Hub. Gibt es auf so einem Gerät einen
zweiten Ordner `GEOULTRA`, in den Einstellungen (oder mit `home=`) den
richtigen wählen.

**Von 0.9.4 Beta 5 auf 0.9.5 Beta 6:** außer dem Ersetzen der beiden Dateien
ist nichts zu tun; eine von Beta 5 im Ruhezustand gespeicherte Sitzung wird
als `HIBERNAT.OLD` aufbewahrt. Geht die Uhr eine Stunde oder mehr falsch, bei
Einstellungen > System > Zeit nachsehen: Mit einem Zeitserver zählen die
dort eingestellte Zeitzone und Sommerzeit; „vom Ultimate“ folgt der Uhr des
Ultimate selbst.

**Von 0.9.3 Beta 4 oder 4a auf 0.9.4 Beta 5:** außer dem Ersetzen der beiden
Dateien ist nichts zu tun; eine von der älteren Version im Ruhezustand
gespeicherte Sitzung wird als `HIBERNAT.OLD` aufbewahrt. Was Beta 4 und 4a
beim Start auf einem Ultimate ausgelassen haben, geschieht wieder: Die
Laufwerke in `MOUNTS.INI` werden eingelegt, die Startprogramme (auto-exec)
ausgeführt, die Systemzeichensätze und die Seriennummern aus den
Einstellungen benutzt. Steht in `MOUNTS.INI` oder auf der Seite Start etwas,
das nicht mehr erwünscht ist, es nach dem ersten Start ändern.

**Von 0.9.2 Beta 3 auf 0.9.3 Beta 4:** Der Bereich für die eigene REU der
Programme und die Druckwarteschlange wächst von 4 MB auf 6 MB, die Laufwerke
haben also 7,3 MB statt 9,3 MB (siehe „Die REU: Aufteilung und
Einstellungen“). Brauchen die eingelegten Images zusammen mehr als 7,3 MB
(eine große DNP), wird das Image, das nicht passt, nicht eingelegt:
Einstellungen > Speicher > REU (Settings > Storage > REU) auf 4 MB stellen,
um die Aufteilung von Beta 3 zu bekommen, und GeoUltra danach neu starten.

Die Versionshinweise jeder Version sagen, was sich geändert hat und ob für
diese Aktualisierung mehr nötig ist.

## Starten

![Der Desktop nach dem Start: in der Seitenleiste die Laufwerke, die Hauptverzeichnisse des Ultimate, ein Favorit und die zuletzt benutzten Dokumente.](../../images/start.png)

*Der Desktop nach dem Start: in der Seitenleiste die Laufwerke, die Hauptverzeichnisse des Ultimate, ein Favorit und die zuletzt benutzten Dokumente.*

Im Dateibrowser des Ultimate `geoultra64.crt` auswählen und starten. Die
Firmware lädt dann `geoultra64.cfg` mit: REU 16 MB, das Command Interface,
die Turbo-Register, die Druckeremulation (Epson FX-80 als Gerät 4). Diese
Einstellungen gelten nur für diese Sitzung; die gespeicherten Einstellungen
des Ultimate bleiben, wie sie waren.

**Mit einem Ultimate II+ oder II+L** kann stattdessen die `geoultra64.cfg` aus
dem Ordner `ultimate2` benutzt werden; sie tritt an die Stelle der anderen. Sie
schaltet auch „PHI2 edge recovery“ ein (im Menü des Ultimate, C64 and Cartridge
Settings). An einem C128 behob das Kopien in der REU, die ein Byte ausließen,
wodurch GeoUltra128 ab und zu hängen blieb. Einen Versuch wert, wenn GeoUltra
hängen bleibt, vor allem an einem C128 im C64-Modus. An einem C64 ist sie noch
nicht ausprobiert, auch nicht an einem II+L mit einer veröffentlichten Firmware:
Wird es damit schlechter, wieder ausschalten.

GeoUltra kann auch als Startmodul des Ultimate eingerichtet werden. Die
`.cfg` wird dann nicht geladen; also die REU im eigenen Menü des Ultimate
auf 16 MB stellen, dort das Command Interface einschalten und beides
speichern. Ohne REU meldet der Startbildschirm „Keine REU gefunden: die REU
einschalten (16 MB)“ (No REU found: enable the REU (16 MB)).

Beim Start bleibt das Startbild stehen, bis der Desktop erscheint; seine
Statuszeile nennt, was GeoUltra gerade tut (auf die Laufwerke des Ultimate
warten, die Images einlegen, den Ruhezustand laden, die Uhr stellen). Tasten, die beim Start gedrückt gehalten werden:

- **SHIFT**: Die Startprogramme (auto-exec) werden nicht ausgeführt (siehe
  „Einstellungen“, Seite Start).
- **C=**: Eine im Ruhezustand gespeicherte Sitzung wird nicht fortgesetzt;
  GeoUltra beginnt neu.
- **CTRL**: ein sicherer Start. Diese Sitzung benutzt die Standardwerte:
  keine gespeicherte Sitzung, keine Startprogramme, der normale Turbo, keine
  Umgehung des Kopierschutzes, der Desktop (nicht gush) in seinem
  Standarddesign und kein automatischer Ruhezustand. Die Disk-Images werden
  wie üblich eingelegt, und der Start selbst ändert nichts auf dem Stick.
  Gedacht ist er für den Fall, dass eine Einstellung oder eine
  Aktualisierung den normalen Start von GeoUltra verhindert: Die Ursache in
  den Einstellungen (oder am PC) beheben, dann ohne CTRL neu starten. Der
  Desktop meldet einmal, dass es ein sicherer Start ist.

## Die ersten Disk-Images

![Ein Ordner auf dem Ultimate: Disk-Images mit dem Einlegen-Symbol am rechten Ende ihrer Zeilen.](../../images/mount-icons.png)

*Ein Ordner auf dem Ultimate: Disk-Images mit dem Einlegen-Symbol am rechten Ende ihrer Zeilen.*

Die Seitenleiste des Desktops zeigt die Laufwerke A-E und die eigenen
Hauptverzeichnisse des Ultimate: jeden USB-Stick, jeden Kartenleser und jede
SD-Karte, die er auflistet (usb0, sd; ein Stick an einem USB-Hub heißt zum
Beispiel usb12). So kommt ein
Disk-Image in ein Laufwerk:

1. In der Seitenleiste auf **usb0** klicken (oder dorthin, wo die Images
   liegen) und das Image suchen.
2. Auf das **Einlegen-Symbol** am rechten Ende seiner Zeile klicken (ein
   dünner Pfeil in eine offene Schublade) oder in seinem Kontextmenü (rechte
   Maustaste) **einlegen** (mount) wählen.
3. Das Laufwerk wählen (A-D).

GeoUltra merkt sich die Images in `GEOULTRA/MOUNTS.INI` und legt sie bei
jedem Start wieder ein. Um geoWrite zu starten, das Laufwerk mit der
geoWrite-Diskette öffnen und auf geoWrite (oder eines seiner Dokumente)
doppelklicken.

## Seriennummern der Anwendungen

Die Anwendungen von Berkeley sind an die Seriennummer der GEOS-Startdiskette
gebunden, mit der sie installiert wurden. Ist beim Start das Image einer
eigenen GEOS-2.0-Startdiskette (mit `GEOBOOT` darauf) eingelegt, benutzt
GeoUltra deren Seriennummer, sodass die unter diesem GEOS installierten
Anwendungen laufen. Verweigert eine Anwendung den Start („Please reboot your
system using the same GEOS disk...“), siehe „Seriennummern“.

## Ruhezustand und Ausschalten

GeoUltra schreibt geänderte Disk-Images selbst auf den Stick zurück, wenige
Sekunden nachdem ein Programm geschrieben hat. Wenn das System eine Weile
untätig war (einstellbar auf der Seite System der Einstellungen), geht es in
den **Ruhezustand**: Es speichert die ganze Sitzung (jeden Task, den
Bildschirm, die Laufwerke) auf dem Stick. Nach dem Aus- und Einschalten geht
es an derselben Stelle weiter. Um stattdessen neu zu beginnen, beim Start
**C=** gedrückt halten.

Um sofort auszuschalten, **geos > GeoUltra > Ruhezustand** (hibernate now)
wählen: Die Laufwerke werden zurückgeschrieben, die Sitzung wird
gespeichert, und die Meldung „GeoUltra ist gespeichert. Jetzt kann
ausgeschaltet werden.“ (GeoUltra is saved. You can switch off now.)
erscheint. Dann ausschalten oder mit OK weitermachen. Andernfalls vor dem
Ausschalten warten, bis die Laufwerksaktivität aufgehört hat (das
Zurückschreiben dauert einige Sekunden); bei eingeschaltetem Ruhezustand
warten, bis die Sitzung gespeichert ist.

Dasselbe Untermenü enthält **Neustart** (reboot; GeoUltra startet neu und
macht an derselben Stelle weiter), **kompletter Neustart** (reboot fresh;
es beginnt neu, wie mit gedrückter C=-Taste; andere Tasks und die
gespeicherte Sitzung gehen verloren: vorher wird gefragt) und **BASIC** (die
Laufwerke werden zurückgeschrieben, dann BASIC wie nach dem Einschalten;
vorher wird gefragt; ein Reset bringt GeoUltra zurück).

# Der Desktop

Der Desktop von GeoUltra ist das, was nach dem Start zu sehen ist: ein
Dateimanager für die GEOS-Laufwerke und das Dateisystem des Ultimate und der
Ort, von dem aus Programme gestartet werden. GeoUltra startet immer seinen
eigenen Desktop (oder gush, siehe das Referenzhandbuch, „gush, die Shell“);
der deskTop von GEOS 2.0 auf einer eingelegten Startdiskette startet nur,
wenn der von GeoUltra es nicht kann.

## Der Bildschirm

![Die Listenansicht des Desktops mit Laufwerk A.](../../images/desktop-list.png)

*Die Listenansicht des Desktops mit Laufwerk A.*

Von oben nach unten:

- **Die Menüleiste**: links die Menüs geos (das Untermenü GeoUltra und die
  Hilfsmittel; siehe „Die Menüs“), Datei (file), Anzeige (view), Gehe (go)
  und Scrap (clipboard), rechts Datum und Uhrzeit (wenn das Design oder die
  Einstellung der Uhr sie nicht weglässt). Alles, was die Symbolleiste kann,
  steht auch in den Menüs. GeoUltra-Info (GeoUltra info) zeigt die Version
  mit dem Zeitstempel des Builds (v0.9.0-20261120-1310: Version 0.9.0,
  erstellt am 20. November 2026 um 13:10); der Knopf „Startbild“ (splash)
  zeigt das Startbild noch einmal, und „System“ (system) zeigt das System auf
  einen Blick: Rechner, Takt und Speicher, jeden Netzwerkanschluss mit
  Adresse, Netzmaske, Gateway und MAC-Adresse, die Laufwerke mit ihren
  freien Blöcken, Tasks, Druckaufträge, Design, Datum und Zeitserver (wie
  `gufetch` und `ifconfig` in gush). Eine Taste oder ein Klick führt zurück
  zum Desktop. Die Hilfsmittel auf Laufwerk E (GU
  Folder) stehen im Menü geos direkt nach GeoUltra, auch in dem jeder
  Anwendung.
- **Die Symbolleiste**: Knöpfe für die häufigsten Aufgaben (siehe „Die
  Symbolleiste“).
- **Die Seitenleiste** links: die Laufwerke, die Hauptverzeichnisse des
  Ultimate, die Favoriten (Ordner) und die zuletzt benutzten Dokumente.
- **Die Liste** rechts: die Titelzeile mit dem Namen des aktuellen Ordners,
  die Pfadzeile und die Einträge des Ordners; am rechten Rand ein
  Scrollbalken.
- **Die Statuszeile** unten: wie viele Einträge es gibt, wie viele
  ausgewählt sind, der freie Platz auf dem Laufwerk und die Zahl der Tasks.

## Navigieren

- **Maus**: Ein Klick auf einen Eintrag wählt ihn aus (die anderen nicht
  mehr); C= und ein Klick nimmt ihn hinzu oder wieder weg; SHIFT und ein
  Klick wählt alles vom Cursor bis zu ihm aus. Ein Doppelklick öffnet den
  Eintrag.
- **Tasten**: Cursor auf und ab bewegen den Cursor (mit gedrückter C=-Taste
  wächst die Auswahl mit), HOME geht zum ersten Eintrag, RETURN öffnet den
  Eintrag unter dem Cursor, Cursor links geht einen Ordner nach oben; C= und
  Cursor links oder rechts gehen durch die besuchten Ordner zurück oder
  vorwärts.
- **Die Sanduhr**: Während der Desktop einen Ordner liest, sortiert und
  zeichnet, kopiert oder ein Image einlegt, ist der Mauszeiger eine Sanduhr;
  der Pfeil kommt zurück, wenn es fertig ist. Beim Lesen eines Ordners mit
  32 oder mehr Einträgen zählt die Statuszeile sie mit („lesen... 340“,
  reading... 340) und zeigt „sortieren...“ (sorting...), während ein großer
  sortiert wird.
- **Das Menü Gehe** (go): zurück (back), vorwärts (forward), aufwärts (up),
  Arbeitsplatz (root, alle Laufwerke), GeoUltra-Ordner (home, der Ordner von
  GeoUltra auf dem Ultimate), Programme (programs), Systemzeichensätze
  (system fonts), Anfang (top) und Ende (end).
- **Seitenleiste**: Ein Klick auf ein Laufwerk oder ein Hauptverzeichnis des
  Ultimate geht dorthin; ein Klick auf einen Favoriten geht zu diesem Ordner
  (mit gedrückter **C=**-Taste: „Aus Favoriten entfernen?“, Remove from
  favourites?; Ja (Yes) nimmt ihn aus der Seitenleiste, der Ordner bleibt);
  ein Klick auf ein zuletzt benutztes Dokument öffnet es. Ein Klick auf eine
  Überschrift (Laufwerke, Ultimate, Favoriten, Zuletzt) klappt ihren
  Abschnitt zu, ein weiterer klappt ihn wieder auf; das Dreieck vor der
  Überschrift zeigt den Zustand. GeoUltra merkt ihn sich.
- **Programme** (Programs; in der Seitenleiste, wenn es den Ordner `GEOULTRA/apps` gibt, und im Menü Gehe):
  Programme für GeoUltra, jedes ein Disk-Image in diesem Ordner. Sie starten von dort; das Image muss nicht
  eingelegt sein, und kein Laufwerk muss frei sein. Liegt nur ein Image darin, zeigt der Klick gleich seine
  Programme. Nach dem Kopieren des ersten Images dorthin den Desktop neu starten. Bei diesem Ordner ist
  Schluss: Darin gibt es kein „..“. Als gewöhnlichen Ordner siehst du ihn über den Stick in der Seitenleiste.
- **Pfadzeile**: Ein Klick auf einen Teil des Pfads geht zu diesem Ordner.
- **Scrollbalken**: Die Pfeile bewegen die Liste um eine Zeile (in der
  Icon-Ansicht um eine Reihe Icons), ein Klick über oder unter dem Schieber
  um eine Seite.

Einen Eintrag öffnen:

- ein **Ordner** oder **Laufwerk**: geht hinein;
- eine GEOS-**Anwendung** oder ein **Hilfsmittel**: startet es; ein
  **Dokument** startet die Anwendung, zu der es gehört, und öffnet es darin
  (siehe „Programme und Dokumente“);
- ein **Druckertreiber**: macht ihn zum Drucker;
- eine **Programmdatei** (eine einfache PRG, etwa ein BASIC-Programm oder
  ein Spiel) auf einem GEOS-Laufwerk: fragt zuerst, verlässt dann GeoUltra
  und führt sie in BASIC aus (siehe „BASIC-Programme“);
- ein **Disk-Image** auf dem Ultimate (`.d64`, `.d71`, `.d81`, `.dnp`): geht
  hinein wie in einen Ordner (siehe „Disk-Images und Laufwerke“);
- jede **andere Datei auf dem Ultimate**: wird nicht geöffnet (siehe
  „Laufwerke: was wo funktioniert“).

## Ansichten und Sortierung

![Die Icon-Ansicht (Laufwerk E, das Systemlaufwerk).](../../images/desktop-icons.png)

*Die Icon-Ansicht (Laufwerk E, das Systemlaufwerk).*

Anzeige > Ansicht (view > view) bestimmt, wie die Liste die Einträge zeigt
(der Ansicht-Knopf der Symbolleiste schaltet sie der Reihe nach durch):

- **Liste** (list): ein kleines Icon und der Name, ein Eintrag pro Zeile;
- **Icons** (icons): ein Raster großer Icons mit dem Namen darunter.
  GEOS-Dateien zeigen ihr eigenes Icon; Ordner, Laufwerke, einfache Dateien
  und Disk-Images zeigen die von GeoUltra. Icons können nach Dateityp
  gefärbt werden (siehe „Designs“);
- **Details** (detailed): die Liste mit Größe und Datum (GEOS-Dateien) neben
  jedem Namen.

Die Liste ist sortiert: „..“ (der Ordner darüber) zuerst, dann Ordner und
Laufwerke, dann Dateien, jede Gruppe in der gewählten Reihenfolge; Groß- und
Kleinschreibung zählen gleich. Es gibt vier Reihenfolgen: nach **Name** (A
bis Z, der Standard), nach **Datum** (neueste zuerst), nach **Größe**
(größte zuerst) und nach **Typ**, jede auch umgekehrt. Eine fünfte
Möglichkeit, die **Reihenfolge der Diskette**, lässt die Liste unsortiert:
die Dateien so, wie sie auf der Diskette stehen.

- In der Ansicht Details sind die Überschriften **Größe** (Size) und
  **Datum** (Date) in der Pfadzeile Knöpfe. Jeder Klick geht einen Schritt
  weiter: nach dieser Spalte sortiert, dann umgekehrt, dann zurück zu den
  Namen. Die Überschrift, nach der die Liste sortiert ist, ist **fett**; ist
  keine von beiden fett, ist die Liste nach Namen sortiert.
- Der kleine **Pfeil** am rechten Ende der Pfadzeile wechselt in jeder
  Ansicht zwischen der aktuellen Reihenfolge, der umgekehrten (er zeigt nach
  oben) und der Reihenfolge der Diskette (ein „=“) und dann wieder zurück.
  Ordner und „..“ bleiben in einer sortierten Liste vorn.
- Auch auf der Seite Desktop der Einstellungen lässt sich die Reihenfolge
  wählen („Diskette“, disk: die Reihenfolge der Diskette).

Ordner mit mehr als 384 Einträgen behalten die Reihenfolge, die sie auf der
Diskette haben.

## Zwei Fenster

![Zwei Fenster: links Laufwerk B, rechts Laufwerk A.](../../images/two-panes.png)

*Zwei Fenster: links Laufwerk B, rechts Laufwerk A.*

Anzeige > zwei Fenster (view > two panes; C=P oder der Knopf der
Symbolleiste zwischen Ansicht und neu laden) zeigt zwei Ordner
nebeneinander, die Seitenleiste ist dann ausgeblendet. Jedes Fenster hat
seinen eigenen Ordner, seine Liste, seine Auswahl, seinen Scrollbalken und
eine Hälfte der Statuszeile; die Pfadzeile des aktiven Fensters ist
invertiert, und die Menüs, Tasten und die Symbolleiste wirken auf dieses.
Ein Klick in ein Fenster oder C=SPACE macht es zum aktiven.

Jede Pfadzeile endet mit den Laufwerksbuchstaben (die Laufwerke mit einem
Image und E), das eigene Laufwerk des Fensters ist markiert; ein Klick auf
einen Buchstaben öffnet dieses Laufwerk; U zeigt die Hauptverzeichnisse des
Ultimate. Ein Klick auf den Text des Pfads öffnet eine Liste aller Orte: die
Laufwerke, die Hauptverzeichnisse des Ultimate und die Favoriten. Die
Fenster zeigen die Liste oder die Icon-Ansicht. Dieselben Tasten und
dasselbe Menü schalten zu einer Liste zurück.

Zwischen den Fenstern kopieren: **ins andere Fenster kopieren** (copy to
other, C=T) und **ins andere Fenster verschieben** (move to other, C=M) im
Menü Datei und im Kontextmenü bringen die Auswahl in den Ordner des anderen
Fensters; oder in einem Fenster kopieren (oder ausschneiden) und im anderen
einfügen.

## Ziehen und Ablegen

Auf einen ausgewählten Eintrag drücken und die Maus mit gedrückter Taste
bewegen: Die Auswahl wird gezogen (ihr Icon folgt dem Mauszeiger).

- Über **dem anderen Fenster** losgelassen: Sie kommt in den Ordner dieses
  Fensters.
- Über **einem Ordner** derselben Liste (der nicht zur Auswahl gehört)
  losgelassen: Sie wird in diesen Ordner verschoben. Während des Ziehens
  wird der Ordner oder die Zeile der Seitenleiste, in die sie käme,
  invertiert gezeigt.
- Über **einem Laufwerk oder einem Favoriten** in der Seitenleiste
  losgelassen: Sie kommt in den obersten Ordner dieses Laufwerks oder in
  diesen Favoriten-Ordner.
- Über **dem Löschen-Knopf** der Symbolleiste losgelassen (dem Mülleimer;
  einen Papierkorb auf dem Desktop hat GeoUltra nicht): Sie wird gelöscht,
  nach einer Rückfrage wie beim Knopf selbst. Andere Knöpfe der Symbolleiste
  nehmen nichts an.

Auf demselben Laufwerk werden die Einträge verschoben, auf ein anderes
Laufwerk kopiert. Beim Loslassen **C=** gedrückt halten, um zu kopieren
statt zu verschieben (oder zu verschieben statt zu kopieren). Ordner werden
mit ihrem ganzen Inhalt genommen.

## Dateien und Ordner

![Das Kontextmenü eines geoWrite-Dokuments.](../../images/context-menu.png)

*Das Kontextmenü eines geoWrite-Dokuments.*

Alles im Menü Datei (file), mit den Tasten:

| Aktion | Taste | |
| --- | --- | --- |
| öffnen (open) | C=O | wie ein Doppelklick |
| in neuem Task öffnen (open in new task) | C=W | öffnet den Eintrag in einem neuen Task (siehe „Tasks“) |
| Info (info) | C=D | Name, Art, Größe, Datum und GEOS-Klasse; bei einer GEOS-Datei auch ihr Icon, der Autor (oder das Programm, das ein Dokument erstellt hat) und der Kommentar |
| kopieren (copy) | C=C | die ausgewählten Einträge (oder den unter dem Cursor) in die Zwischenablage |
| ausschneiden (cut) | C=X | dasselbe, zum Verschieben |
| einfügen (paste) | C=V | kopiert (oder verschiebt) sie in den aktuellen Ordner; fragt, bevor eine Datei ersetzt wird (Ja, Ja für alle, Nein: Yes, Yes to all, No) |
| löschen (delete) | DEL | fragt zuerst; bei einem Ordner mit Inhalt noch einmal |
| umbenennen (rename) | C=R | |
| neuer Ordner (new folder) | C=N | auf Laufwerken mit Ordnern (Native-Laufwerke, 1581-Partitionen, der Ultimate) |
| alle auswählen (select all) | C=A | jeden Eintrag außer „..“ |
| Favorit (favourite) | C=F | der aktuelle (oder ausgewählte) Ordner in die Favoriten der Seitenleiste (bis zu 4; der älteste fällt weg) |

Ordner werden mit ihrem ganzen Inhalt kopiert, verschoben und gelöscht. Ein
langer Kopiervorgang zeigt seinen Fortschritt in der Statuszeile; RUN/STOP
bricht ihn ab. Ein Ordner auf dem Stick kann versteckte Dateien enthalten,
deren Namen mit einem Punkt beginnen (ein Mac hinterlässt `.DS_Store`,
`._name` und `.Trashes` auf einem Stick): Der Ultimate listet sie nie auf,
also zeigt sie auch der Desktop nicht. Beim Löschen eines solchen Ordners
kommt die Frage „Auch versteckte Dateien?“ (Delete hidden files
too?): Ja löscht sie mit dem Ordner („Ja für alle“: für den Rest dieses
Löschvorgangs), Nein lässt den Ordner, wie er ist.

**Die rechte Maustaste** öffnet am Mauszeiger ein Kontextmenü mit öffnen,
kopieren, ausschneiden, einfügen, umbenennen, löschen, Info, Favorit, neuer
Ordner, **anderes Fenster >** (other pane >) und **Diskette >** (disk >).
Ein Punkt mit „>“ öffnet beim Anklicken eine zweite Box neben dem Menü:
anderes Fenster > enthält Kopieren und Verschieben in das andere Fenster;
Diskette > enthält überprüfen (validate) und auf einem DNP-Laufwerk an Inhalt anpassen
(fit to files) und Größe... (size...) (siehe „Eine Diskette
überprüfen“ und „Die Größe eines DNP-Laufwerks“). Über einem noch nicht
ausgewählten Eintrag wählt es zuerst diesen aus. Ein Klick außerhalb des
Menüs, RUN/STOP, ESC oder noch einmal die rechte Taste schließt es. (Bei
einer 1351 ist die rechte Taste die, die GEOS-Programme nicht benutzen; die
USB-Maus am Ultimate 64 arbeitet wie eine 1351.) Manche Einträge haben einen
eigenen Punkt als ersten oder zweiten im Menü: **einlegen** (mount) bei
einem Disk-Image, **als Drucker wählen** (use as printer) bei einem
Druckertreiber, **PostScript erzeugen** (make PostScript) bei einem
geoWrite-Dokument, **im System installieren** (install as system font) bei
einem Zeichensatz.

**Das Mausrad** rollt GeoUltras eigene Listen, je Klick eine Zeile (in
der Icon-Ansicht eine Reihe Icons): die Liste des Desktops (bei zwei
Fenstern das benutzte), die Dateiauswahl, auch wenn ein altes Programm sie
öffnet, und die Listen in den Einstellungen. Die Auswahl bleibt, wo sie
war. Es arbeitet mit der USB-Maus am Ultimate 64 in der Betriebsart „Mouse +
Wheel“ (ab Firmware 3.15a; mit 3.16 springt der Zeiger beim Drehen des
Rads nicht mehr) und mit einem MouSTer oder einer MicroMys an Control-Port 1.
Ein MouSTer braucht `mode=mouse` und `type=c1351` in seiner `MOUSTER.INI`.
Bei der USB-Maus bestimmt der Ultimate, wie viele Zeilen ein Klick rollt:
„Mouse Wheel Sensitivity“ in seinen U64 Specific Settings, ab Werk 8; mit 1
ist es eine Zeile je Klick.
In geoWrite 2 und geoWrite 128 rollt es den Text, je Klick eine Zeile, und in
gush holt es frühere Zeilen zurück; den Text in anderen Programmen rollt es nicht.
Einstellungen > Aussehen > Zeiger > Mausrad schaltet es ab.

**Ohne Maus:** Mit gedrückter CTRL-Taste bewegen die Cursortasten den Zeiger
(auf dem C64 mit SHIFT nach oben und links); CTRL + RETURN ist die linke
Maustaste, gehalten, solange die Taste gedrückt ist. Das geht auf dem Desktop
und in GEOS-Programmen, auch neben einer Maus. Ohne CTRL tun die Cursortasten
und RETURN, was sie immer taten. Zum Zeichnen taugt es kaum: Ein Programm, das
der Maus bei gehaltener Taste selbst folgt, sieht die Tasten nicht.

**Eine andere Maus oder ein Joystick:** C=I auf dem Desktop öffnet eine Liste
der Eingabetreiber, wie in GEOS 2.0: die 1351-Maus (und was sich wie sie
verhält), ein Joystick in einem der Ports und die NEOS-Maus in Port 1. Ein Stern steht vor dem
aktiven Treiber. Einen anklicken oder mit den Cursortasten und RETURN wählen;
er gilt sofort und auch beim nächsten Start. RUN/STOP schließt die Liste.
Antwortet eine NEOS-Maus nicht, gilt wieder der 1351-Treiber. Für
GeoUltra geschriebene Treiber (`NAME.gud`) kommen in den Ordner
`GEOULTRA/drivers` (auf dem C128 `GEOULTRA128/drivers`) und stehen dann auch in der
Liste, die ersten sieben; Eingabetreiber von GEOS 2.0 funktionieren nicht. Ein sicherer Start
(CTRL) benutzt immer den 1351-Treiber.

**In der Seitenleiste** öffnet die rechte Taste ein Menü für die Zeile unter
dem Mauszeiger, nur mit den Punkten, die dort etwas tun:

| Zeile | Punkte |
|---|---|
| ein Laufwerk A-D | öffnen (open), im anderen Fenster (open in other pane), Info (info; der Pfad des Images, Größe und freier Platz), Auswahl einlegen (mount selected; wenn in der Liste ein Disk-Image ausgewählt ist: Es kommt in dieses Laufwerk), auswerfen... (unmount...; fragt vorher), überprüfen (validate disk); auf einem DNP-Laufwerk auch an Inhalt anpassen (fit to files) und Größe... (size...) |
| Laufwerk E | öffnen, im anderen Fenster |
| ein Ordner des Ultimate (usb0, sd ...) | öffnen, im anderen Fenster, Stick entfernen... (remove stick...; wie geos > GeoUltra > Stick entfernen) |
| ein Favorit | öffnen, im anderen Fenster, nach oben (move up), nach unten (move down), aus Liste entfernen (remove from list) |
| ein zuletzt benutztes Dokument | öffnen, Ordner anzeigen (go to its folder), aus Liste entfernen, Liste leeren... (clear list...; fragt vorher) |

„Im anderen Fenster“ schaltet auf zwei Fenster um: Der gezeigte Ordner
bleibt links, der andere öffnet sich rechts. „Aus Liste entfernen“ lässt den
Ordner oder das Dokument selbst unverändert.

## Eine Diskette überprüfen

**geos > GeoUltra > Diskette überprüfen** (validate disk) überprüft die
Diskette des Laufwerks, dessen Ordner gezeigt wird; **Diskette >
überprüfen** (disk > validate) im Kontextmenü macht dasselbe oder überprüft
in der Liste aller Laufwerke das Laufwerk unter dem Mauszeiger. Jeder Block,
den die Diskette benutzt, wird verfolgt (dieselbe Prüfung wie `validate` in
gush); der Mauszeiger ist währenddessen eine Sanduhr. Die Prüfung folgt dem
Aufbau und den Fehlermeldungen von **Super Validate 64/128** von Paul B.
Murdaugh (ReRUN, März/April 1992), mit seiner freundlichen Erlaubnis. Eine
Dialogbox zeigt danach die gefundenen Dateien und Blöcke und wie viele
Blöcke die neu geschriebene BAM freigegeben oder belegt hat; oder, wenn
etwas nicht stimmt, die Datei, den fehlerhaften Teil, was an welchem Block
falsch ist und den Block davor, und die Diskette bleibt, wie sie war.
Laufwerk E und die eigenen Ordner des Ultimate können nicht überprüft
werden.

## Die Größe eines DNP-Laufwerks

Ein Laufwerk mit einem DNP-Image kann vergrößert oder verkleinert werden,
während GeoUltra läuft, in der Box **Diskette >** (disk >) des Kontextmenüs
(das Laufwerk des gezeigten Ordners oder, in der Liste aller Laufwerke, das
unter dem Mauszeiger):

- **an Inhalt anpassen** (fit to files) macht es so klein, wie seine
  Dateien es erlauben: bis zur letzten Spur, die einen Block einer Datei
  enthält (Dateien werden nicht verschoben, eine freie Spur davor bleibt
  also);
- **Größe...** (size...) öffnet eine Dialogbox mit den Spuren, die das
  Laufwerk jetzt hat, und der neuen Größe (Spuren und KB): **-** und **+**
  ändern sie um eine Spur (2 bis 255 Spuren zu je 64 KB), OK führt es aus,
  Abbruch (Cancel) lässt das Laufwerk, wie es ist.

Die Änderungen des Laufwerks werden zuerst zurückgeschrieben, dann wird das
Image in der neuen Größe wieder geladen (der Mauszeiger ist währenddessen
eine Sanduhr); MOUNTS.INI behält die Größe (`,tracks=N`), und die Datei auf
dem Ultimate bekommt sie beim nächsten Zurückschreiben. Hat die REU keinen
Platz für ein größeres Laufwerk, sagt das eine Dialogbox, und das Laufwerk
bleibt, wie es war. `resize` in gush macht dasselbe mit jeder Größe
(`resize -t 40 /d` oder `resize /d` zum Anpassen; siehe das
Referenzhandbuch), und auch Einstellungen > Speicher > Laufwerke (Settings >
Storage > Drives) hat „ändern“ (resize).

Stellt sich beim Kopieren, Verschieben oder Einfügen heraus, dass ein
DNP-Laufwerk voll ist, kommt die Frage „Laufwerk D ist voll. Um 16 Spuren
vergrößern?“ (Drive D is full. Make it 16 tracks larger?): Ja vergrößert es
um 16 Spuren (1 MB) und kopiert dann die Datei (mit erneuter Frage, wenn sie
immer noch nicht passt), Nein lässt sie mit „Diskette voll“ (disk full) aus.
`cp` und `mv` in gush fragen dasselbe: „volles Laufwerk /d um 16 Spuren
erweitern? (j/n/a)“ (`-f` oder vorher ein „a“: beim ersten Mal ohne Frage; bei einem
Laufwerk, das wieder voll wird, kommt die Frage). Das Laufwerk, von dem gush
läuft, wird nicht vergrößert. Von der Datei wird nichts geschrieben, bevor
der Platz da ist.

## Die Menüs

Die Menüs der Menüleiste, von links nach rechts. Eine Taste hinter einem
Punkt wirkt, ohne das Menü zu öffnen (C= ist die Commodore-Taste). Alles,
was die Symbolleiste und das Kontextmenü können, steht auch in diesen Menüs.

![Das Menü geos mit seinem Untermenü GeoUltra.](../../images/menu-geos.png)

*Das Menü geos mit seinem Untermenü GeoUltra.*

**geos**: Die erste Zeile, **GeoUltra**, öffnet das eigene Untermenü von
GeoUltra; danach folgen die Hilfsmittel (zuerst die von Laufwerk E, dann die
der Laufwerke A-D).

| geos > GeoUltra | |
| --- | --- |
| GeoUltra-Info (GeoUltra info) | die Version und ihr Erstellungsdatum; „System“ (system) zeigt das System auf einen Blick (Rechner, Netzwerk, Laufwerke), „Startbild“ (splash) zeigt das Startbild |
| Einstellungen (settings) | die Einstellungen von GeoUltra (siehe „Einstellungen“) |
| gush (C=G) | die Shell (das Referenzhandbuch, „gush, die Shell“) |
| Diskette überprüfen (validate disk) | überprüft die Diskette des gezeigten Ordners und schreibt ihre BAM neu (siehe „Eine Diskette überprüfen“) |
| Druckaufträge (print queue) | das Fenster der Druckwarteschlange (siehe „Die Druckwarteschlange“) |
| Ruhezustand (hibernate now) | die Laufwerke zurückgeschrieben, die Sitzung gespeichert: „Sie können jetzt ausschalten“ (You can switch off now); OK macht weiter |
| Stick entfernen (remove stick) | die Laufwerke zurückgeschrieben, die Sitzung gespeichert, dann eine Box, bis der Stick wieder da ist (siehe „Sticks, die SD-Karte und das Entfernen eines Sticks“) |
| Neustart (reboot) | GeoUltra startet neu und macht an derselben Stelle weiter |
| kompletter Neustart (reboot fresh) | beginnt neu, wie mit gedrückter C=-Taste; andere Tasks und die gespeicherte Sitzung gehen verloren (vorher wird gefragt) |
| BASIC | die Laufwerke zurückgeschrieben, dann BASIC wie nach dem Einschalten (vorher wird gefragt); ein Reset bringt GeoUltra zurück |

![Das Menü Datei (file).](../../images/menu-file.png)

*Das Menü Datei (file).*

| Datei (file) | |
| --- | --- |
| öffnen (open, C=O) | öffnet den ausgewählten Eintrag, wie ein Doppelklick |
| in neuem Task öffnen (open in new task, C=W) | startet das Programm (oder das Programm eines Dokuments) in einem eigenen Task |
| Info (info, C=D) | die Angaben zum Eintrag: Typ, Größe, Datum, die Einzelheiten seines GEOS-Infoblocks |
| kopieren (copy, C=C), ausschneiden (cut, C=X), einfügen (paste, C=V) | die Auswahl in die Zwischenablage von GeoUltra und zurück (siehe „Zwischenablage“) |
| ins andere Fenster kopieren (copy to other, C=T), ins andere Fenster verschieben (move to other, C=M) | die Auswahl in das andere Fenster (zwei Fenster) |
| löschen (delete, DEL) | löscht die Auswahl (vorher wird gefragt, siehe die Seite Desktop der Einstellungen) |
| umbenennen (rename, C=R) | ein neuer Name für den ausgewählten Eintrag |
| neuer Ordner (new folder, C=N) | ein Ordner im aktuellen (auf Laufwerken mit Ordnern) |
| alle auswählen (select all, C=A) | jeden Eintrag der Liste |
| Favorit (favourite, C=F) | der aktuelle Ordner in die Favoriten der Seitenleiste |

![Das Menü Anzeige (view).](../../images/menu-view.png)

*Das Menü Anzeige (view).*

| Anzeige (view) | |
| --- | --- |
| Design (theme) | die Designs; „\*“ markiert das benutzte; ein Klick wechselt zu einem anderen |
| Ansicht (view) | Liste (list), Icons (icons) oder Details (detailed: Größe und Datum) |
| Uhr (clock) | die Uhr der Menüleiste ein (on) oder aus (off); 24 oder 12 Stunden: Einstellungen > System > Sprache |
| Symbolleiste (toolbar) | zwei Zeilen (two lines), eine Zeile (one line) oder aus (off) |
| zwei Fenster (two panes, C=P) | eine Liste oder zwei nebeneinander |
| neu laden (refresh) | liest den aktuellen Ordner noch einmal |

![Anzeige > Ansicht (view > view).](../../images/menu-view-view.png) ![Anzeige > Design (view > theme).](../../images/menu-view-theme.png)

*Anzeige > Ansicht (view > view) und Anzeige > Design (view > theme): „\*“ markiert die aktuelle Wahl.*

![Das Menü Gehe (go).](../../images/menu-go.png)

*Das Menü Gehe (go).*

| Gehe (go) | |
| --- | --- |
| zurück (back), vorwärts (forward) | die davor und danach besuchten Ordner |
| aufwärts (up) | der Ordner darüber |
| Arbeitsplatz / (root /) | alle Laufwerke und die Hauptverzeichnisse des Ultimate |
| GeoUltra-Ordner (home) | der Ordner von GeoUltra auf dem Ultimate (GEOULTRA) |
| Programme (programs) | die Programme in `GEOULTRA/apps` (siehe „Navigieren“) |
| Systemzeichensätze (system fonts) | die installierten Systemzeichensätze (siehe „Systemzeichensätze“) |
| Anfang (top), Ende (end) | der erste oder letzte Eintrag der Liste |

![Das Menü Scrap (clipboard).](../../images/menu-clipboard.png)

*Das Menü Scrap (clipboard).*

| Scrap (clipboard) | |
| --- | --- |
| anzeigen (show) | was die Zwischenablage enthält |
| als Datei speichern (save as file) | der Text oder das Bild der Zwischenablage als Datei im aktuellen Ordner |
| leeren (clear) | leert die Zwischenablage |

## Die Symbolleiste

Unter der Menüleiste, in fünf Gruppen:

| Knöpfe | |
| --- | --- |
| zurück, vorwärts, aufwärts, Arbeitsplatz (back, forward, up, root) | die davor und danach besuchten Ordner (die letzten 16), der Ordner darüber, `/` (alle Laufwerke) |
| Anfang, Ende (top, end) | der erste und der letzte Eintrag |
| Ansicht, zwei Fenster, neu laden (view, two panes, refresh) | die nächste Ansicht; eine Liste oder zwei Fenster; der Ordner noch einmal gelesen |
| neuer Ordner, Info, alle auswählen, kopieren, einfügen, löschen (new folder, info, select all, copy, paste, delete) | wie im Menü Datei |
| Einstellungen, gush (settings, gush) | die Einstellungen und die Shell von GeoUltra |

Anzeige > Symbolleiste (view > toolbar) stellt ihre Höhe ein: **zwei
Zeilen** (two lines; Knöpfe mit Rahmen, der Standard), **eine Zeile** (one
line; nur die Icons) oder **aus** (off).

## Zwischenablage

GEOS-Programme bewahren Ausgeschnittenes und Kopiertes in Scrap-Dateien auf
(„Text  Scrap“, „Photo Scrap“). GeoUltra hält sie für alle Laufwerke und
Tasks an einer Stelle, sodass sich in einem Programm auf einem Laufwerk
kopieren und in einem anderen Programm auf einem anderen Laufwerk einfügen
lässt. Das Menü Scrap (clipboard):

- **anzeigen** (show): die Größe des Textes und seine ersten Zeichen, die
  Größe des Bildes und das Bild selbst (wenn es nicht zu groß ist) und wie
  viele weitere Scraps es gibt;
- **als Datei speichern** (save as file): jeder Scrap als Datei im gezeigten
  Ordner gespeichert (auf Laufwerk A-D), unter einem Namen nach Wahl;
- **leeren** (clear): die Zwischenablage nach einer Rückfrage geleert.

# Disk-Images und Laufwerke

## Die Laufwerke A bis E

Die Laufwerke A bis D enthalten Disk-Images vom Ultimate. Solange ein Image
eingelegt ist, liegt es vollständig in der REU, und Änderungen werden wenige
Sekunden, nachdem ein Programm geschrieben hat (und bevor ein Programm oder
GeoUltra endet), in die Image-Datei zurückgeschrieben. Der Mauszeiger ist
eine Sanduhr, während ein Image zurückgeschrieben, seine Sicherungskopie
angelegt (siehe unten) und die Sitzung gespeichert wird.

### Die Sicherungskopie

GeoUltra schreibt Änderungen direkt in die eigenen Image-Dateien auf dem
Stick oder der SD-Karte, die für die meisten die einzigen Kopien sind.
Deshalb kopiert GeoUltra vor dem ersten Schreiben auf ein Image, nachdem es
eingelegt wurde, die ganze Datei nach `GEOULTRA/BACKUP/`, unter ihrem
eigenen Namen (die Kopie vom vorigen Mal wird ersetzt). Wird das Image
später in dieser Sitzung beschädigt, durch ein Programm, das Unsinn
schreibt, durch einen Stromausfall beim Schreiben oder durch einen Fehler in
GeoUltra (dies ist eine Testversion vor 1.0), dann ist die Kopie in `BACKUP/` das Image,
wie es beim Start war: Sie am PC über das beschädigte zurückkopieren.

Die Kopie kostet Zeit, einmal pro Image und Start, beim ersten Speichern
darauf. Währenddessen ist der Mauszeiger eine Sanduhr, und das Programm
reagiert nicht. Die Geschwindigkeit des C64 (der Turbo des U64) macht keinen
Unterschied: Die Kopie macht der Ultimate selbst, von Datei zu Datei auf dem
Stick, der C64 wartet nur, bis er fertig ist. Gemessen auf einem Ultimate 64
Elite II (Firmware 3.15a, ein USB-Stick; bei 1 MHz und bei 64 MHz gleich),
wie lange der Mauszeiger nach einem Speichern eine Sanduhr bleibt:

| Image | Erstes Speichern, mit der Kopie | Erstes Speichern ohne die Kopie und jedes spätere Speichern |
| --- | --- | --- |
| D64 (170 KB) | etwa 1,5 s | etwa 0,3 s |
| D81 (800 KB) | etwa 2,5 s | etwa 0,4 s |
| DNP, 2 MB | etwa 3,5 s | etwa 0,5 s |
| DNP, 8 MB | etwa 13 s | bis zu etwa 1 s |
| DNP, 16 MB | etwa 25-28 s (geschätzt, nicht gemessen) | etwa 1 s |

Die Kopie kostet also etwa 1,5 Sekunden pro MB des Images; eine SD-Karte
oder ein anderer Stick kann schneller oder langsamer sein. Sie braucht auch
Platz auf dem Stick: eine Kopie jedes Images, auf das geschrieben wird.

Einstellungen > Programme > Kompatibilität > **Sicherungskopie** (Settings >
Programs > Compatibility > Backup copy) bietet drei Möglichkeiten (der
Schlüssel `backup=` im Abschnitt `[system]` von `SETTINGS.INI`):

| Wahl | Schlüssel | Kopiert wird | Für |
| --- | --- | --- | --- |
| **keine** (none) | `backup=off` | nichts | das schnellste erste Speichern; nur wenn von jedem Image eigene Kopien bestehen (eine Kopie des Ordners `GEOULTRA` und der Images auf einem PC) |
| **kleine Images** (small images, der Standard) | kein Schlüssel | jede D64, D71 und D81, eine DNP bis 2 MB | ein Sicherheitsnetz dort, wo es höchstens etwa 3,5 Sekunden kostet, einmal pro Image und Start; für große DNPs bleiben die eigenen Kopien |
| **alle** (all) | `backup=all` | jedes Image, auch große DNPs | den meisten Schutz; dafür nach jedem Start beim ersten Speichern auf eine große DNP eine Wartezeit von etwa 13 Sekunden (8 MB) bis zu einer halben Minute (16 MB) |

Bei jeder Wahl gilt: Von wichtigen Images auch anderswo Kopien aufbewahren.
`BACKUP/` enthält nur den Stand vom Beginn der letzten Sitzung und liegt auf
demselben Stick wie die Images selbst.

Laufwerk E ist das Systemlaufwerk von GeoUltra im Modul: der Desktop, die
Einstellungen, gush, GU PostScript, GU Folder, GU System, GU Place Box (das
Fenster, in dem Programme nach Ort und Namen fragen), die GU-Zeichensätze und
Druckertreiber. Darauf kann nicht geschrieben werden.

## Einlegen und Auswerfen

![Ein Image einlegen: die Frage nach dem Laufwerk.](../../images/mount-dialog.png)

*Ein Image einlegen: die Frage nach dem Laufwerk.*

- **Einlegen**: das Einlegen-Symbol am rechten Ende der Zeile eines Images
  oder **einlegen** (mount) in seinem Kontextmenü; dann das Laufwerk wählen.
- **Auswerfen**: das Auswurfsymbol in der Zeile eines Laufwerks in der
  Seitenleiste (nach dem Zurückschreiben).
- **Die Seite Laufwerke der Einstellungen** (Settings, Drives) kann dasselbe
  und mehr (siehe „Einstellungen“).
- Beim Start werden die Images in `GEOULTRA/MOUNTS.INI` eingelegt
  (`A=/USB0/GEOS/apps.d81`, eine Zeile pro Laufwerk). Einlegen und Auswerfen
  halten diese Datei auf dem neuesten Stand.
- **Ein eingelegtes Image nicht** vom PC aus (FTP, der Dateibrowser des
  Ultimate) auf dem Stick oder der SD-Karte **ersetzen**, während GeoUltra
  läuft: GeoUltra arbeitet mit seiner eigenen Kopie in der REU und schreibt
  die geänderten Blöcke in die Datei zurück; die alte Diskette würde sich
  dann mit der neuen vermischen. Zuerst das Image auswerfen oder ausschalten
  und kopieren, bevor GeoUltra wieder gestartet wird.

## Sticks, die SD-Karte und das Entfernen eines Sticks

**Wo GeoUltra was aufbewahrt.** Der GeoUltra-Ordner `GEOULTRA`
(Einstellungen, die Liste der eingelegten Images, die gespeicherte Sitzung,
die Sicherungskopien der Images, die PDF- und PostScript-Ausdrucke in
`GEOULTRA/print`; siehe das Referenzhandbuch, „Dateien auf dem Stick“) liegt
auf dem ersten von `/USB0`, `/USB1`, `/USB2`, Sticks an einem USB-Hub oder in
einem Kartenleser (etwa `/USB12`) und `/SD` (die SD-Karte: Ultimate 64 und
C64 Ultimate), auf dem es **schon einen gibt**. Gibt es auf keinem einen,
fragt der Desktop „Kein Ordner GEOULTRA da.
Einen neuen anlegen?“ (No GEOULTRA folder found. Make a new one?): **Ja** (Yes) legt ihn
auf dem ersten vorhandenen Gerät an und startet GeoUltra neu; **Nein** (No)
macht ohne weiter (keine Einstellungen, keine eingelegten Images), sodass
sich der richtige Stick einstecken und GeoUltra neu starten lässt.
Disk-Images können auf jedem der Geräte liegen; die Änderungen eines
eingelegten Images werden auf das Gerät zurückgeschrieben, auf dem das Image
liegt, seine Sicherungskopie kommt in den GeoUltra-Ordner.

**Bei zwei Sticks** prüfen, wo der GeoUltra-Ordner liegt: Stecken beim
ersten Start beide Sticks, liegt er auf `/USB0`. Soll er auf dem Stick
liegen, der eingesteckt bleibt, entweder den ganzen Ordner `GEOULTRA` am PC
dorthin verschieben und auf keinem früher durchsuchten Gerät einen Ordner
`GEOULTRA` zurücklassen (`/USB0` wird zuerst durchsucht), oder, wenn beide
einen haben, dieses Gerät in der Zeile **Ordner** (Home) auf der Seite
Start der Einstellungen (Gruppe System) wählen; ein Gerät an einem Hub steht
dort an der Stelle eines `usb`-Geräts, das nicht da ist. Ab dem nächsten Start ohne
Sitzung nimmt GeoUltra dann den Ordner auf diesem Gerät, mit seinen eigenen
Einstellungen, seiner Liste der Images und seiner Sitzung. Die Wahl steht in
der `SETTINGS.INI` des ersten Geräts, sie ist also dort zu treffen; später
auf dem anderen Gerät **erstes** (first) zu wählen, geht zurück. Hat das
gewählte Gerät beim Start keinen Ordner `GEOULTRA` (der Stick steckt nicht),
bleibt GeoUltra beim ersten.

**Nach dem Einschalten** ist ein Stick einige Sekunden später bereit als
die SD-Karte. GeoUltra wartet bis zu 10 Sekunden auf das als GeoUltra-Ordner
gewählte Gerät und bis zu 5 Sekunden auf einen Stick, wenn es einen Ordner
auf der SD-Karte findet und keiner gewählt ist. Wer nur die SD-Karte nutzt,
wählt sie in den Einstellungen als GeoUltra-Ordner: Dann entfällt das Warten.

**Fehlt der Stick mit dem GeoUltra-Ordner beim Start**, findet GeoUltra
keinen und fragt, bevor es einen anlegt (siehe oben): mit **Nein**
antworten, den Stick einstecken und **geos > GeoUltra > Neustart** (reboot)
wählen. (Bis 0.9.2 legte es ohne Frage einen neuen, leeren an, sodass die
Einstellungen verschwunden schienen; ist von damals noch ein solcher
zusätzlicher Ordner da, ihn löschen.)

**Einen Stick entfernen, während GeoUltra läuft.** Die eingelegten Laufwerke
arbeiten weiter (jedes Image liegt vollständig in der REU), aber ein Stick,
der gezogen wird, während GeoUltra darauf schreibt (beim Zurückschreiben,
beim Speichern der Sitzung, beim Drucken), kann eine halb geschriebene Datei
enthalten. Sicher entfernen:

1. **geos > GeoUltra > Stick entfernen** (remove stick) wählen: Alle
   Laufwerke werden zurückgeschrieben, die Sitzung wird gespeichert, dann
   meldet eine Box „Der Stick kann entfernt werden“ (You can remove the
   stick). GeoUltra wartet dort;
2. den Stick ziehen, am PC ändern und **in denselben Anschluss** wieder
   einstecken (der Ultimate benennt einen Stick nach seinem Anschluss);
3. auf **OK** klicken: GeoUltra prüft, ob sein Ordner wieder da ist (wenn
   nicht, meldet es „Der Stick ist noch nicht wieder da“, The stick is not
   back yet, und wartet weiter), und macht dann weiter;
4. neue Images vom Desktop oder von der Seite Laufwerke der Einstellungen
   aus einlegen.

**Ein Stick, der ohne „Stick entfernen“ gezogen wurde**: Änderungen auf
einem Laufwerk, dessen Image darauf liegt, bleiben in der REU, und GeoUltra
versucht es alle paar Sekunden wieder. Währenddessen meldet die Statuszeile
des Desktops „Laufwerk A nicht gesichert: fehlt der
Stick?“ (Drive A
not written back: stick missing?); den Stick wieder in denselben Anschluss
stecken, und die Warnung verschwindet, sobald die Änderungen geschrieben
sind. Niemals ausschalten, solange diese Warnung zu sehen ist: Die
Änderungen sind nur in der REU.

**Images hinzufügen, ohne etwas zu entfernen:** Bei eingeschaltetem FTP in
den Netzwerkeinstellungen des Ultimate neue Images vom PC auf den Stick oder
die SD-Karte kopieren, während GeoUltra läuft, und sie dann einlegen. Nur
niemals ein eingelegtes Image überschreiben (siehe oben).

## Ein Image öffnen, ohne es einzulegen

Ein Image auf dem Ultimate zu öffnen (Doppelklick, RETURN), geht hinein wie
in einen Ordner, ohne es einzulegen: Seine Dateien werden aufgelistet und
lassen sich hinein- und herauskopieren, umbenennen und löschen; Änderungen
werden sofort in die Image-Datei geschrieben. `..` verlässt es wieder. Nötig
sind:

- zum Kopieren, Umbenennen und Löschen ein **leerer Laufwerksbuchstabe** (A-D), den das Image
  für jeden Schritt kurz ausleiht; zum Hineinsehen muss keiner leer sein;
- **Platz in der REU** für das ganze Image (eine D81 13 Bänke zu 64 KB, eine
  DNP eine pro Spur), neben den eingelegten Laufwerken;
- ein Image, das **nicht eingelegt** ist: Ein eingelegtes wird über sein
  Laufwerk geöffnet.

Ein Dokument in einem nicht eingelegten Image lässt sich von dort nicht
öffnen: Der Desktop fragt „Nicht eingelegt. Einlegen?“ (Not mounted. Mount
it?); Ja (Yes) zeigt die Dialogbox für das Laufwerk, und nach dem Einlegen
öffnet sich das Dokument von diesem Laufwerk. Dieselbe Frage kommt bei einem
Dokument in der Liste Zuletzt (Recent), dessen Image inzwischen ausgeworfen
wurde. Programme in einem Image werden gestartet, nachdem es eingelegt
wurde.

## Laufwerke: was wo funktioniert

| Art des Laufwerks | Was es ist | Programme und Dokumente | Ordner | Schreiben |
| --- | --- | --- | --- | --- |
| A-D: D64, D71 | ein Disk-Image einer 1541 oder 1571 | starten und öffnen | nein | ja |
| A-D: D81 | ein Disk-Image einer 1581 | starten und öffnen | 1581-Partitionen dienen als Ordner | ja |
| A-D: DNP | ein Native-Disk-Image (CMD) (als Format bis zu 16 MB; die REU fasst 7,3 MB für alle eingelegten Laufwerke zusammen, siehe „Die REU: Aufteilung und Einstellungen“) | starten und öffnen | ja, verschachtelt | ja |
| E | das Systemlaufwerk von GeoUltra im Modul | starten | ja | nein |
| usb0, usb1, usb2, sd; an einem USB-Hub usb12 usw. | das eigene Dateisystem des Ultimate | **nicht** gestartet oder geöffnet | ja | ja |

In der Praxis:

- **GEOS-Programme und -Dokumente funktionieren nur auf den Laufwerken
  A-E.** Im Dateisystem des Ultimate wird eine GEOS-Datei in CVT-Form
  aufbewahrt (eine Datei, die die ganze GEOS-Datei enthält); sie dort zu
  öffnen, ergibt „Hier nicht zu öffnen“ (Not opened here). Sie zuerst auf
  eines der Laufwerke A-D kopieren.
- **Das Kopieren dazwischen wandelt um.** Eine auf den Ultimate kopierte
  GEOS-Datei wird zu `name.cvt`; eine auf ein GEOS-Laufwerk kopierte `.cvt`
  wird wieder zur GEOS-Datei. Einfache CBM-Dateien bekommen auf dem Ultimate
  `.prg`, `.seq` oder `.usr` und verlieren es auf dem Rückweg wieder.
- **Größen**: Die Verzeichnisse des Ultimate nennen keine Größen, deshalb
  lässt die Ansicht Details sie bei Dateien dort leer; Info zeigt die Größe
  einer Datei.
- **Echte Diskettenlaufwerke** am seriellen Bus werden noch nicht
  unterstützt.

# Programme und Dokumente

## Dokumente öffnen

Ein Doppelklick auf ein Dokument startet das Programm, mit dem es erstellt
wurde, und öffnet das Dokument darin. Werden mehrere Versionen dieses
Programms gefunden, startet die **neueste** (geoWrite 2.1 statt geoWrite 1.x
auf einer alten Arbeitsdiskette; geoWrite 2.1 bietet dann an, ein älteres
Dokument umzuwandeln). Der Desktop sucht im Ordner des Dokuments, dann auf
jedem Laufwerk A-D im Hauptverzeichnis und in den Ordnern direkt darunter.

Manche Programme, darunter geoWrite 2.1, finden ein Dokument, mit dem sie
gestartet werden, nur auf Laufwerk A oder B. Bei einem Dokument auf C oder D
vertauscht der Desktop deshalb Laufwerk B und das Laufwerk des Dokuments,
solange das Programm läuft, und tauscht sie zurück, wenn es endet.

Die Dateiauswahl eines Programms (seine Dialogbox zum Öffnen) zeigt jede
passende Datei des Ordners, nicht nur die ersten 15 wie in GEOS 2.0 (bis zu
1700; bei einem großen Ordner ist beim Lesen eine Zählung zu sehen). Zuerst
kommen die Ordner, dann die Dateien nach Namen sortiert, Groß- und
Kleinschreibung gleich behandelt. Die Box ist höher als die von GEOS 2.0: 8
Namen statt 5 und darunter Größe und Datum der ausgewählten Datei. Die
eigenen Knöpfe des Programms bleiben, wo sie waren; die Box behält die 5
Namen von GEOS 2.0, wenn das Programm etwas unter die Liste gesetzt hat oder
die Dialogbox zu tief auf dem Bildschirm sitzt. Die Pfeile unter der Liste
haben sechs Teile: Anfang, eine Seite auf, eine Zeile auf, eine Zeile ab,
eine Seite ab, Ende (eine Seite sind die Namen, die die Box zeigt); alle
außer Anfang und Ende bewegen sich weiter, solange die Maustaste gedrückt
bleibt.

Mit der Tastatur: Die ersten Buchstaben eines Namens tippen (bis zu drei,
jeden innerhalb einer Sekunde nach dem vorigen; groß oder klein), und der
erste Name, der mit ihnen beginnt, wird ausgewählt; Cursor auf und ab gehen
einen Namen weiter; RETURN öffnet einen Ordner oder drückt bei einer Datei
das OK der Box (oder ihr Öffnen, wenn sie kein OK hat), DEL geht einen
Ordner nach oben. Ein Programm mit eigenen Tasten in der Box behält sie.

Beides wird auf der Seite Dateiauswahl (File boxes) der Einstellungen
eingestellt (in der Gruppe Programme, Programs): „Größe: 8 Namen / 5 Namen“
(Size: 8 names / 5 names) und „Reihenfolge: nach Namen / wie auf Diskette“
(Order: by name / as on disk) (`boxrows=5` und `boxsort=off` in `[system]`
der SETTINGS.INI), ab dem nächsten kompletten Neustart.

In der Dateiauswahl eines Programms erscheinen im unteren Streifen kleine
Laufwerksbuchstaben A-D für die Laufwerke mit einem Image; ein Klick auf
einen Buchstaben wechselt zu diesem Laufwerk. Sie erscheinen, wenn das
Programm Laufwerksknöpfe anfordert, wie es für MegaPatch 3 gemachte
Versionen tun, und in den Originalprogrammen, die GeoUltra kennt: geoWrite
2.x, geoPaint 2.0, geoCalc, geoFile, geoChart, geoMerge, geoSpell und geoPublish 1.0,
englisch und deutsch. Bei diesen ändert GeoUltra den Laufwerkswechsel des
Programms beim Laden im Speicher (die Datei auf der Diskette bleibt, wie sie
ist), sodass ein Buchstabe das tut, was der eigene **Drive**-Knopf des
Programms (deutsch: **Lf-werk**) tut, und dieser Knopf geht nun reihum durch
alle Laufwerke mit einem Image, A, B, C, D und wieder von vorn, statt nur A
und B. Der Name bei „On disk“ folgt dem Laufwerk. Getestet in VICE mit
geoWrite 2.1 (englisch und deutsch) und geoPaint 2.0. Eine für MegaPatch 3
gemachte Version hat keinen eigenen Laufwerkswechsel: Ihr Knopf ist
**Disk**, der das aktuelle Laufwerk noch einmal liest, und das Laufwerk wird
mit den Buchstaben gewechselt (gefunden auf dem U64 mit einem
MegaPatch-geoWrite 2.1). Andere Programme behalten ihre Box ohne Buchstaben:
Sie öffnen den gewählten Namen auf dem Laufwerk, das sie für ihres halten,
und ein Buchstabe könnte dazu führen, dass sie eine gleichnamige Datei auf
einem anderen Laufwerk öffnen oder sie später beim Speichern überschreiben.

Die Box, die nach dem Namen eines **neuen** Dokuments fragt („Create“,
deutsch „erstellen“), hat in diesen Programmen die Buchstaben ebenfalls,
unter dem Namen. Auf einem Laufwerk mit Ordnern (einem DNP) gibt es dort
auch einen Knopf **Ordner**: Er zeigt die Ordner, **Öffnen** geht in einen
hinein („..“ wieder hinaus), und **OK** führt zurück zum Namen; das Dokument
wird dann dort angelegt. Zuerst Laufwerk und Ordner wählen, danach den Namen
eingeben. Gesehen in VICE mit geoWrite 2.1 und geoPaint 2.0, auf dem C128
mit geoPaint 2.0 in 40 Zeichen.

Photo Manager 2.1 und Text Manager 2.1 haben keinen eigenen Laufwerksknopf:
Sie benutzen das Laufwerk, von dem sie gestartet wurden. Auch ihre
Dateiauswahl hat die Buchstaben. Ein Buchstabe zeigt die Alben dieses
Laufwerks in derselben Box, und das Hilfsprogramm arbeitet von da an auf
diesem Laufwerk (**Create** legt ein neues Album dort an). Nach dem Beenden
ist wieder das vorherige Laufwerk aktuell.

Wird ein Programm mit einem Dokument auf C oder D gestartet (ein Doppelklick
auf dem Desktop), nimmt dieses Laufwerk bis zur Rückkehr zum Desktop den
Platz von B ein (siehe oben).

Deutsche Versionen von geoWrite 2.1, geoPaint 2.0, geoCalc 1.0, geoFile 1.4,
geoChart 1.0/1.1 und geoMerge 2.0/2.1 lassen sich mit Werner Weichts „4
Laufwerke für GEOS“ für vier Laufwerke patchen (1996, seit vielen Jahren
frei; angewendet mit dem Patch System von Falk Rehwagen auf eine
installierte Kopie). Der Drive-Knopf der gepatchten Programme geht durch die
Laufwerke, die ein Image haben (A, B, C, D; ein leeres Laufwerk wird
übersprungen), und ihre Dateiauswahl zeigt den Buchstaben des aktuellen
Laufwerks („Lf-wrk C:“). GeoUltra fügt auch diesen Boxen seine
Laufwerksbuchstaben hinzu: Ein Buchstabe tut, was der Lf-werk-Knopf tun
würde, direkt zu diesem Laufwerk, und der Lf-werk-Knopf funktioniert weiter
(beim Laden des Programms im Speicher geändert). Getestet in VICE: geoWrite
V2.2 und geoPaint (Buchstaben, Lf-werk, ein Dokument von Laufwerk C),
geoMerge, geoCalc, geoFile und geoChart (beim Start erkannt); der
Lf-werk-Knopf von geoWrite auch auf einem Ultimate 64. Laut Weichts
Hinweisen funktioniert das Starten eines Programms mit einem Dokument
weiterhin nur von A oder B; dort deckt der Tausch von GeoUltra auch C und D
ab. geoPublish ließ sich auf diese Weise nicht patchen; Werner hat es später
in seiner Version für MegaPatch 3 für vier Laufwerke angepasst, die
Laufwerksknöpfe anfordert und so die Laufwerksbuchstaben von GeoUltra
bekommt.

## BASIC-Programme

Eine Programmdatei (PRG) auf einem GEOS-Laufwerk, etwa ein BASIC-Programm,
ein Spiel oder ein Werkzeug, läuft in BASIC: sie auf dem Desktop öffnen oder
ihren Namen in gush eingeben. GeoUltra fragt zuerst, schreibt dann seine
Laufwerke zurück, speichert die Sitzung, lädt das Programm von seinem
Laufwerk und startet es: `RUN` bei einem Programm, das nach $0801 lädt
(BASIC-Programme und die meisten Spiele mit einer `SYS`-Zeile), sonst wird
es geladen, und das `SYS` ist selbst einzugeben. Ein Reset (oder RESTORE)
bringt GeoUltra mit seiner Sitzung zurück.

- Programme, die zwischen $0801 und $9FFF laden, werden vom GEOS-Laufwerk
  geladen; andere bleiben dem seriellen Bus überlassen, wie bei GEOS 2.0.
- Die Startdateien anderer GEOS-Systeme (GEOS, GEOBOOT und RBOOT von GEOS
  2.0, Wheels, MegaPatch3, GDOS64) werden mit einer Meldung abgelehnt: Sie
  würden GeoUltra ersetzen und könnten seine Daten in der REU überschreiben.
- Programme, die später weitere Dateien laden, suchen diese am seriellen Bus
  (Laufwerk 8), wo die Laufwerke von GeoUltra nicht sind.
- Auf einem Ultimate 64 mit JiffyDOS als Kernal-ROM wird `RUN` noch nicht
  automatisch eingegeben: Das Programm ist geladen, `RUN` (oder sein `SYS`)
  ist selbst einzugeben.

## Tasks

![Die Taskliste (C= + RUN/STOP).](../../images/task-list.png)

*Die Taskliste (C= + RUN/STOP).*

GeoUltra kann mehrere Programme laufen lassen, jedes in seinem eigenen Task,
und zwischen ihnen wechseln.

- **C= + RUN/STOP** öffnet auf dem Desktop oder in jeder Anwendung die
  Taskliste: jeder laufende Task (der aktuelle mit einem „\*“), **neuer
  Task** (new task; der aktuelle bleibt erhalten, wie er ist, und ein
  frischer Desktop startet) und **Task schließen** (close task; der aktuelle
  endet; der letzte bleibt). Bei bis zu vier Tasks auch **Ruhezustand**
  (hibernate now), **Neustart** (reboot; beide behalten alle Tasks) und
  **kompletter Neustart** (reboot fresh; verwirft sie, nach einer Frage),
  wie unter geos > GeoUltra. Cursortasten und RETURN oder ein Klick wählen
  aus; RUN/STOP oder ein Klick außerhalb schließt die Liste.
- Die Statuszeile zeigt am rechten Ende die Zahl der Tasks; ein Klick darauf
  öffnet dieselbe Liste.
- **in neuem Task öffnen** (open in new task, C=W) öffnet den Eintrag unter
  dem Cursor in einem neuen Task, während dieser wartet, wie er ist.

Jeder Task behält seinen eigenen Speicher in der REU, und der Ruhezustand
bewahrt sie alle. Ein in einem Task geöffnetes Dokument wird beim Verlassen
dieses Tasks gespeichert und kann in einem anderen Task nicht geöffnet,
gelöscht, umbenannt oder verschoben werden, bis es geschlossen ist („In
einem anderen Task geöffnet.“, It is open in another task.). Die Zahl der
Task-Plätze wird auf der Seite Tasks der Einstellungen (Speicher)
eingestellt.

## Hilfsmittel

Hilfsmittel (geoDex, Calculator, ...) auf dem aktuellen Laufwerk und auf
Laufwerk E erscheinen im Menü geos des Desktops und jeder Anwendung. **GU
Folder** auf Laufwerk E ist das eigene von GeoUltra: eine kleine
Dateiauswahl aus jeder Anwendung heraus, mit einem Knopf für gush.

# Einstellungen

![Die Einstellungen von GeoUltra, die Seite Desktop.](../../images/settings-desktop.png)

*Die Einstellungen von GeoUltra, die Seite Desktop.*

**GeoUltra Settings** (geos > GeoUltra > Einstellungen, settings, oder der
Einstellungen-Knopf der Symbolleiste) ändert die Einstellungen von GeoUltra,
ohne Dateien zu bearbeiten: links die Gruppen (Aussehen, System, Speicher,
Drucken, Programme: Look, System, Storage, Printing, Programs), die Seiten
der offenen Gruppe als Reiter in der Titelzeile, darunter die Seite und drei
Knöpfe: **OK** (speichern und verlassen), **Abbruch** (Cancel: verlassen; es
wird gefragt, wenn etwas geändert wurde) und **speichern** (Save: speichern
und bleiben). Die meisten Einstellungen wirken, wenn der Desktop wieder
startet (nach OK); bei denen, die beim Kaltstart gelesen werden, steht das
auf ihrer Seite.

| Seite (Gruppe) | Was sie einstellt |
| ------- | ------------------------------- |
| **Desktop** (Aussehen) | die Ansicht, Symbolleiste, Uhr und zwei Fenster; die Sortierung (Name, Datum, Größe, Typ oder Diskette: die Reihenfolge der Diskette; name, date, size, type, disk); was geschieht, wenn eine kopierte Datei schon da ist (fragen, ersetzen, überspringen oder nur eine ältere ersetzen); ob vor dem Löschen gefragt wird; Icon-Farben nach Typ |
| **Design** (Theme; Aussehen) | bearbeitet die Designs (siehe „Designs“): mit - und + eines wählen, „nutzen“ (use) macht es zu dem des Desktops, „Kopie“ (copy) beginnt damit ein neues; Stil, Zeichenfarbe (Ink) und Hintergrund (Paper) jedes Teils des Bildschirms, mit einer Vorschau; auf dem Ultimate 64 die Palette (die 16 Farben selbst) |
| **System** (System) | der Turbo (volle Geschwindigkeit, aus oder eine mit - und + gewählte Stufe, in MHz gezeigt; er ändert sich sofort; „hier nicht verfügbar“ steht dort auf einem Gerät ohne Turbo, etwa mit einem Ultimate II+, und auf einem Ultimate 64, in dessen Menü „Turbo Control“ aus ist; `geoultra64.cfg` stellt es auf „U64 Turbo Registers“); die Programme, die mit 1 MHz laufen müssen (hinzufügen, entfernen); wie lange das System ohne Eingabe wartet, bevor es in den Ruhezustand geht (aus, 15 s, 30 s, 1 min, 5 min); **Standard** (defaults): jede Einstellung zurück auf ihren Standard (die Seriennummern, die Favoriten und die Version bleiben; die alte Datei wird als `SETTINGS.OLD` aufbewahrt; GeoUltra neu starten, damit alle gelten) |
| **Zeit** (Time; System) | woher die Zeit kommt. **vom Ultimate** (from the Ultimate; die Vorgabe): die Uhr des Ultimate selbst, mit der Zeitzone aus seinem Menü. Oder ein Zeitserver aus der Liste oder ein eingegebener: GeoUltra fragt ihn bei jedem Start, und dann zählen die **Zeitzone** (in Viertelstunden) und die **Sommerzeit** (nach der EU-Regel oder aus) von hier; ein Server sendet UTC, darum beide einstellen, sonst geht die Uhr eine Stunde oder mehr falsch. **jetzt** (now) stellt die Uhr sofort. Datum und Uhrzeit lassen sich auch von Hand einstellen |
| **Laufwerke** (Drives; Speicher) | die Laufwerke A-D mit ihren Images: „wählen“ (choose) durchsucht den Ultimate nach einem Image und legt es ein, „keins“ (none) wirft es aus; lange Namen ein oder aus pro Laufwerk; die Größe einer DNP mit „ändern“ (resize); „neues Image“ (new image) erzeugt eine leere D64, D71, D81 oder DNP im zuletzt benutzten Ordner oder in einem mit „Ordner wählen“ (choose folder) gewählten |
| **REU** (Speicher) | wie die 16 MB benutzt werden (eine Zelle pro 64 KB: das System, jedes Laufwerk, die eigene REU der Tasks, die Druckwarteschlange, frei); **Bereich** (Area): der Teil der REU für die eigene REU der Programme und die Druckwarteschlange, 4 bis 8 MB (Standard 6; die Laufwerke bekommen den Rest, daneben gezeigt); **Warteschlange** (Queue): der Teil der Druckwarteschlange, den Programme nie leihen, 128 KB bis 2 MB (Standard 1 MB). Gilt ab dem nächsten Start (siehe „Die REU: Aufteilung und Einstellungen“) |
| **Tasks** (Speicher) | **Tasks**: wie viele Programme gleichzeitig laufen können, 1 bis 8 (4); **Eigene REU** (Own REU): die REU, die die Programme jedes Tasks als ihre eigene sehen, 512 KB bis 4 MB (512 KB); **Höchstens** (At most): die REU, die ein Programm insgesamt benutzen darf, indem es beim Laufen freie REU leiht, 512 KB bis 4 MB (2 MB). Die eigene REU der Tasks und der Teil der Warteschlange müssen in den Bereich passen. Gilt ab dem nächsten Start |
| **Zeiger** (Pointer; Aussehen) | der Mauszeiger: ein klassischer Pfeil, ein großer Pfeil, eine Hand oder ein Fadenkreuz, und seine Farbe. **Eigener**: - und + gehen durch eigene Zeiger, kleine Textdateien im Ordner `POINTERS` in GeoUltras Ordner (höchstens 16, der Name höchstens 15 Zeichen lang und mit einem Buchstaben am Anfang), mit `mkpointer` aus einem Bild gemacht ([Werkzeuge-Handbuch](WERKZEUGE_HANDBUCH.md#mkpointer-ein-eigener-mauszeiger)) oder von Hand geschrieben. Die Farbe einer Datei wird bei der Wahl übernommen; eine Datei ohne Zeiger wird übergangen. Ein mit dem Preference Manager von GEOS 2.0 gezeichneter Zeiger oder der eigene eines Programms erscheint stattdessen, solange er gesetzt ist (bis zum nächsten Start oder zur nächsten Wahl hier). **Mausrad**: das Rad der Maus, an oder aus (GeoUltras Listen, gush, geoWrite 2) |
| **Start** (System) | die Startprogramme (auto-exec), die der Kaltstart vor dem Desktop ausführt, der Reihe nach (von den Laufwerken hinzufügen, entfernen, auf, ab). SHIFT beim Einschalten gedrückt überspringt sie. Unter der Liste **Ordner** (Home): das Gerät, dessen Ordner `GEOULTRA` benutzt wird (siehe „Sticks, die SD-Karte und das Entfernen eines Sticks“) |
| **Drucken** (Printing; Drucken) | der Drucker (siehe „Drucken“); das Timing des seriellen Busses (Standard, schnell); die Zeichensätze in den Listen der Programme (alle oder nur die des Systems); Papier und Darstellung von GU PostScript |
| **Sprache** (Language; System) | **GeoUltra**: die Sprache von GeoUltra selbst, **English** (Englisch) oder **Deutsch**: Desktop, Einstellungen, gush, GU PostScript, GU Folder und die Meldungen (diese Zeile ist in jeder Sprache gleich, damit man sie wiederfindet); dazu die Sprachen, deren Paket im Ordner `lang` deines GEOULTRA-Ordners liegt (siehe „Sprachpakete“). Mit ihr werden auch die anderen vier Zeilen so eingestellt, wie es zu der Sprache gehört; danach lässt sich jede einzeln ändern. **Programme** (Programs): der Zeichencode der Programme, **English** oder **Deutsch** (deutsche GEOS-Programme: die deutsche Tastatur und der Systemzeichensatz mit ä ö ü ß Ä Ö Ü § dort, wo das deutsche GEOS sie hat); **Datum** (Dates): wie GeoUltra ein Datum schreibt (12 Nov 1986, 12.11.1986, 1986-11-12, 11/12/1986); **Zahlen** (Numbers): Punkt oder Komma in 1.5; **Zeit** (Time): 24 Stunden (21:42) oder 12 (9:42 pm) in der Uhr des Desktops, in der Info und in der Statuszeile von gush (24, wenn eine Sprache gewählt wird; eine früher eingestellte 12-Stunden-Uhr wird beim ersten Start des Desktops übernommen). Datum, Zahlen und Uhrzeit gelten sofort nach **OK** oder **speichern**. Eine andere Sprache, für GeoUltra oder für Programme, gilt nach **geos > GeoUltra > kompletter Neustart** (reboot fresh), nicht nach einem einfachen Neustart, der die Sitzung so zurückbringt, wie sie war; dann fragt Einstellungen: „Jetzt komplett neu starten?“ |
| **Kompatibilität** (Compatibility; Programme) | was alten Programmen beim Laufen hilft, ab dem nächsten kompletten Neustart: die Korrektur für das Jahr 2000 (ein, aus); die Sicherungskopie eines Images beim ersten Zurückschreiben (keine, kleine Images bis 2 MB: der Standard, alle); die Umgehung des Kopierschutzes für lizenzierte Kopien (aus, ein: siehe „Seriennummern“); der Installationsmodus, sofort und bis zum nächsten Start, um Programme von ihren Originaldisketten zu installieren (aus, ein: siehe „Programme von ihren Originaldisketten installieren“) |
| **Seriennummern** (Serials; Programme) | die Seriennummer, die GeoUltra angibt, und die Seriennummern pro Anwendung (siehe „Seriennummern“) |

Alles steht in `GEOULTRA/SETTINGS.INI` auf dem Stick, einer einfachen
Textdatei, die sich auch am PC bearbeiten lässt („Dateien auf dem Stick“ im
Referenzhandbuch listet die Schlüssel auf).

## Sprachpakete

Englisch und Deutsch sind im Modul. Weitere Sprachen sind Dateien auf dem Stick, je
Sprache eine. Sie liegen im Ordner `lang` des Downloads:

| Datei | Sprache | In den Einstellungen | Texte |
|---|---|---|---|
| `da.gul` | Dänisch | Dansk | ungeprüfter Entwurf |
| `es.gul` | Spanisch | Espanol | ungeprüfter Entwurf |
| `fi.gul` | Finnisch | Suomi | ungeprüfter Entwurf |
| `fr.gul` | Französisch | Francais | ungeprüfter Entwurf |
| `it.gul` | Italienisch | Italiano | ungeprüfter Entwurf |
| `nl.gul` | Niederländisch | Nederlands | muttersprachlich geprüft |
| `no.gul` | Norwegisch (Bokmål) | Norsk | ungeprüfter Entwurf |
| `pl.gul` | Polnisch | Polski | ungeprüfter Entwurf |
| `sv.gul` | Schwedisch | Svenska | ungeprüfter Entwurf |

Alle sind mit KI entstanden. Einen ungeprüften Entwurf hat noch niemand gelesen, der die Sprache
als Muttersprache spricht; er enthält also wahrscheinlich Fehler. Eine Sprache ändert nur die
Texte von GeoUltra selbst: die Tastatur bleibt, wie sie ist.

Deine Sprache fehlt? Schlag sie in einem [Issue](https://github.com/xahmol/geoultra/issues) vor; weitere
können dazukommen, am besten mit jemandem, der die Texte muttersprachlich liest. Vorerst gilt das nur für
Sprachen mit lateinischem Alphabet: Andere, etwa Griechisch oder Kyrillisch, brauchen mehr Buchstaben,
als im Systemzeichensatz von GeoUltra Platz haben. Die Einstellungen zeigen höchstens neun Pakete; liegen mehr
Dateien in `lang`, entferne die, die du nicht brauchst.

1. Lege im GEOULTRA-Ordner (GeoUltra128: GEOULTRA128) einen Ordner `lang` an und kopiere
   die Datei der Sprache hinein. Nimm die Dateien deiner Version und deines Rechners: die
   für GeoUltra128 sind in dessen eigenem Download.
2. Wähle die Sprache unter **Einstellungen > System > Sprache**, dann **Speichern**, und
   beantworte „Jetzt komplett neu starten?“ mit **Ja**.

Kopiere nach einem Upgrade, auch einem mit dem Companion, die Datei der neuen Version: Texte, die einer älteren
Datei fehlen, erscheinen auf Englisch. Fehlt die Datei oder ist sie beschädigt, startet
GeoUltra auf Englisch. Eine Sitzung, die in dieser Sprache in den Ruhezustand ging, kann dann
mit deutschen Texten zurückkommen: wähle **geos > GeoUltra > kompletter Neustart**. Korrekturen sind als Issue auf GitHub
sehr willkommen. Handbücher gibt es nur auf Englisch und Deutsch.

## Designs

![Die Seite Design: ein Design, seine Teile und Farben, mit einer Vorschau.](../../images/settings-theme.png)

*Die Seite Design: ein Design, seine Teile und Farben, mit einer Vorschau.*

Anzeige > Design (view > theme) wählt das Aussehen: **GeoUltra** (der
Standard), **GEOS classic**, **Flat**, **Detailed**, **Night**, **Mono**,
**Wheels** (die Farben des Dashboards von Wheels 64) und **Custom** (zum
Bearbeiten). Jedes ist eine Textdatei in `GEOULTRA/THEMES` auf dem Stick
(ein eingebautes Design, dessen Datei fehlt, wird beim Start neu
geschrieben, sodass ein neues Design einer Aktualisierung von selbst
erscheint), eine Zeile pro Teil des Bildschirms, in Worten, zum Beispiel:

```
[theme]
name=Custom
border=light grey
desk=dark grey on light grey
menubar=clock, dark grey on light grey
sidebar=wide, dark grey on light grey
headings=inverted, white on light blue
titlebar=stripes, dark grey on light grey
rows=9
columns=name
icons=on, blue
selection=invert, white on blue
cursor=dotted, blue
scrollbar=arrows
status=on, white on grey
toolbar=dark grey on light grey
```

„X on Y“ ist Text in X auf einem Hintergrund in Y. Die Stile, die jeder Teil
annimmt: menubar (Menüleiste) plain oder clock; sidebar (Seitenleiste) wide
oder narrow; headings (Überschriften) inverted, band, underlined oder plain;
titlebar (Titelzeile) stripes, solid, line oder none; rows (Zeilen) 9 oder
8; columns (Spalten) name oder detailed; icons on oder off; selection
(Auswahl) invert, bar oder frame; cursor dotted, mark oder underline;
scrollbar (Scrollbalken) arrows oder thin; status (Statuszeile) on oder off.
Eine Datei braucht nur die Zeilen, die sie ändert. Auf einem Ultimate 64
kann ein Design auch die 16 Farben setzen: `palette=` und 16 RRGGBB-Werte
(Schwarz ... Hellgrau), wie in der Datei des Designs Night. Die Menüs und
Dialogboxen des Desktops nehmen die Farben der Menüleiste; Programme und
Hilfsmittel behalten die von GEOS und laufen in der eigenen Palette des
Ultimate: Die des Designs kommt mit dem Desktop zurück. Ein Wechsel zu einem
anderen Task, mit C= + RUN/STOP oder der Taskliste in der Statuszeile, tut
dasselbe: Jeder Task erscheint in seiner eigenen Palette, ein Desktop in der
des Designs und ein Programm in der eigenen des Ultimate.

Nach Typ gefärbte Icons: Die Zeilen `icons-apps=`, `icons-documents=`,
`icons-accessories=`, `icons-system=` (Zeichensätze, Treiber, Startdateien),
`icons-folders=` (Ordner und Laufwerke) und `icons-ultimate=` eines Designs
geben je eine Farbe an; ein Typ ohne Zeile behält die Farbe von desk.
`icons-bytype=off` schaltet sie für das Design aus, `iconcolours=off` in
`SETTINGS.INI` (Seite Desktop) für jedes Design.

# Die REU: Aufteilung und Einstellungen

GeoUltra braucht die REU mit 16 MB und teilt sie in Teile auf. Die Seite REU
der Einstellungen (Speicher > REU, Storage > REU) zeigt sie als Karte, eine
Zelle pro 64 KB, und die Seite Tasks daneben stellt ein, wie Programme ihren
Teil benutzen. Alles hier gilt ab dem nächsten kompletten Neustart.

## Die Teile

| Teil | Größe | Was er enthält |
|---|---|---|
| System | 2,7 MB, fest | GeoUltra selbst (1 MB, aus dem Modul), das Systemlaufwerk E, der Auslagerungsspeicher der Hilfsmittel, der gesicherte Speicher der Task-Plätze, die ersten 128 KB der Druckwarteschlange, die Zwischenablage, die Systemzeichensätze, die Verzeichnislisten der Datei-Engine |
| Laufwerke | der Rest: 7,3 MB mit den Standardwerten | die Disk-Images der Laufwerke A-D, jedes vollständig in der REU (eine D64 192 KB, eine D71 384 KB, eine D81 832 KB, eine DNP 64 KB pro Spur), und ein Image, das wie ein Ordner geöffnet ist |
| Programme und Druckwarteschlange | 4-8 MB, Standard 6 MB | die eigene REU jedes Tasks, dann ein gemeinsamer Pool: Programme leihen daraus, während sie laufen, die Druckwarteschlange benutzt den Rest |

## Die REU der Programme

Manche GEOS-Programme benutzen die REU selbst, wie GEOS 2.0 es ihnen erlaubt
(RAM-Disk-Werkzeuge, Programme, die Daten dort halten). Jeder Task (ein
laufendes Programm, C= + RUN/STOP wechselt zwischen ihnen) hat seine eigene
REU, die seine Programme als Erweiterung nach Art der 1750 sehen: Ein
Programm sieht nie die Bänke des Systems, die Disk-Images oder die Daten
eines anderen Tasks.

Was die Tasks nicht selbst benutzen, ist der Pool. Ein startendes Programm
darf daraus leihen, insgesamt bis zu **Höchstens** (At most; Standard 2 MB),
und sieht so eine größere REU, wie auf einem C64 mit einer größeren
Erweiterung. Es gibt den geliehenen Teil zurück, wenn es endet oder sein
Task geschlossen wird. Die eigenen Programme von GeoUltra (der Desktop, die
Einstellungen, gush) leihen nichts.

Die **Druckwarteschlange** bewahrt die Seiten auf, die ein Programm druckt,
sodass das Programm lange vor dem Ende des Druckens wieder frei ist: etwa 20
Seiten geoWrite pro MB. Sie benutzt den Teil des Pools, den kein Programm
geliehen hat, von oben her, und behält immer ihren eigenen Teil
(**Warteschlange**, Queue, Standard 1 MB), der nie verliehen wird. Solange
sie Aufträge enthält, leiht ein Programm nur unterhalb von ihr.

## Die Einstellungen und ihre Vor- und Nachteile

| Einstellung (Seite) | Werte, Standard | Größer | Kleiner |
|---|---|---|---|
| **Bereich** (Area; REU) | 4-8 MB, 6 MB | mehr für Programme und die Druckwarteschlange; die Laufwerke bekommen weniger (8 MB: 5,3 MB für Disk-Images) | mehr Platz für Disk-Images (4 MB: 9,3 MB); weniger zum Leihen, eine kleinere Warteschlange |
| **Warteschlange** (Queue; REU) | 128 KB-2 MB, 1 MB | lange Dokumente passen immer sofort in die Warteschlange; weniger zum Leihen für Programme | Programme dürfen mehr leihen; ein langes Dokument muss vielleicht auf den Drucker warten |
| **Tasks** (Tasks) | 1-8, 4 | mehr Programme gleichzeitig; die eigene REU jedes Platzes geht vom Bereich ab | mehr vom Bereich für den Pool |
| **Eigene REU** (Own REU; Tasks) | 512 KB-4 MB, 512 KB | jedes Programm hat immer so viel, auch wenn der Pool aufgebraucht ist | mehr vom Bereich für den Pool und die Warteschlange |
| **Höchstens** (At most; Tasks) | 512 KB-4 MB, 2 MB | ein Programm darf mehr vom Pool nehmen | mehr bleibt für andere Programme und die Warteschlange; 512 KB (wie Eigene REU): kein Leihen |

Die eigene REU der Tasks und der Teil der Warteschlange müssen in den
Bereich passen: Die Seiten lehnen eine Änderung ab, bei der das nicht so
ist. Einige Kombinationen:

| Bereich | Tasks x Eigene REU | Pool (zum Leihen und für die Warteschlange) | Laufwerke |
|---|---|---|---|
| 6 MB (Standard) | 4 x 512 KB | 4 MB | 7,3 MB: zwei D81, eine D64 und eine DNP mit bis zu 88 Spuren |
| 4 MB | 4 x 512 KB | 2 MB | 9,3 MB: Platz für eine DNP mit etwa 120 Spuren neben zwei D81 |
| 8 MB | 4 x 1 MB | 4 MB | 5,3 MB: zwei D81, eine D64 und eine DNP mit etwa 56 Spuren |
| 6 MB | 8 x 512 KB | 2 MB | 7,3 MB |

Werden die Laufwerke kleiner, wird ein Image, das nicht mehr passt, beim
Start nicht eingelegt (die anderen schon); eine DNP lässt sich mit an Inhalt anpassen
(fit to files; siehe „Die Größe eines DNP-Laufwerks“) oder
mit `geosdisk.py resize` am PC verkleinern (das Handbuch der Werkzeuge).
Eine Sitzung, die mit anderen Werten hier im Ruhezustand gespeichert wurde,
wird als HIBERNAT.OLD aufbewahrt, und GeoUltra beginnt neu, wie nach einer
Aktualisierung.

# Drucken

## Einen Drucker wählen

![Die Seite Drucken.](../../images/settings-printing.png)

*Die Seite Drucken.*

GeoUltra hat vier eigene Druckertreiber auf Laufwerk E:

| Treiber | Druckt auf |
| ------- | ------------------------------- |
| **GU Epson FX-80** (der Standard) | die Druckeremulation des Ultimate im Modus Epson FX-80 oder einen echten Epson-kompatiblen Drucker am seriellen Bus; der Ultimate speichert die Seiten als PNG-Bilder |
| **GU Commodore MPS** | die Emulation im Modus Commodore MPS oder einen echten MPS-Drucker |
| **GU PDF A4**, **GU PDF Letter** | eine PDF-Datei auf dem Stick: `GEOULTRA/print/<program>-YYYYMMDD-HHMMSS.pdf`, ein Seitenbild pro Seite, in Farbe, wo das Programm Farben liefert |

Den Drucker auf der Seite Drucken (Printing) der Einstellungen wählen oder
auf dem Desktop einen Druckertreiber öffnen (Doppelklick), auch einen der
eigenen GEOS-Druckertreiber: Er ist dann der Drucker für jedes Programm
(„`<name>` ist jetzt der Drucker.“, is the printer now). Programme finden
den Treiber auf ihrem eigenen Laufwerk oder auf Laufwerk E. Für die beiden
ersten muss die Druckeremulation des Ultimate auf denselben Modus gestellt
sein (im Menü des Ultimate, Printer settings; `geoultra64.cfg` stellt Epson
FX-80 als Gerät 4 ein).

**Farbe in GU PDF:** Eine Seite bekommt die Farben des C64 so, wie das
Programm sie an den Drucker gibt: die Hintergrundfarbe jeder Kachel (8 x 8)
dahinter und ihre Zeichenfarbe für die Punkte, in der Palette des Ultimate
64, sodass das PDF wie der Bildschirm aussieht. geoPaint gibt seine Farben
nur in seinem Farbmodus weiter: Wird ein Bild schwarzweiß gedruckt, im
Optionsmenü von geoPaint „color off“ wählen (danach steht dort „color on“)
und noch einmal drucken. Seiten und Programme ohne Farbe drucken wie bisher
schwarz auf weiß. Eine Seite, deren Kacheln alle die eigenen Farben des
Systems haben (geoPaint gibt außerhalb seines Farbmodus diese weiter, Grau
oder die Farben eines Designs), gilt als Seite ohne Farbe und wird ebenfalls
schwarz auf weiß gedruckt; auf einer Seite mit irgendeiner anderen Farbe
wird jede Kachel wie auf dem Bildschirm gedruckt.

**Wann das PDF fertig ist:** Eine farbige Seite wird erst fertig, nachdem
die Druck-Dialogbox des Programms verschwunden ist: Die Druckwarteschlange
fügt die Farben dann im Hintergrund in das PDF ein. Bis die Datei
`gupdf.tmp` aus `GEOULTRA/print` verschwunden ist, ist das PDF nicht
vollständig und lässt sich nicht öffnen; darauf warten, bevor das PDF
kopiert oder geöffnet und bevor der Computer ausgeschaltet wird.

Die Zeile **Timing** auf der Seite Drucken: **schnell** (fast) sendet
schneller an den Drucker, als der Standard des seriellen Busses erlaubt. Die
Emulation des Ultimate nimmt das an (eine ganz schwarze Seite in 210 s statt
261 s); ein echter Drucker vielleicht nicht, also für einen solchen auf
Standard lassen.

**Textseiten:** In den Qualitäten **draft** (Entwurf) und **NLQ** sendet geoWrite
reinen Text ohne Schriften und Bilder. GU PDF macht daraus Textseiten: Courier, 80
Zeichen mal 66 Zeilen, als Text, den man im PDF-Programm suchen und kopieren kann.
Dafür **draft** wählen: NLQ von geoWrite 2.1 lässt die Leerzeichen weg, auch unter
GEOS 2.0. Für das Dokument, wie es auf dem Bildschirm
steht, die Qualität **Hoch** (high) wählen.

**Farbe mit GU Epson FX-80:** Der Treiber sendet die Farben; ob die Bilder des
Ultimate sie zeigen, ist eine Einstellung des Ultimate selbst, die GeoUltra
nicht ändert: Printer Settings, **Output type**, ein farbiges PNG.

**Programme, die selbst drucken:** Das deutsche geoWrite 2.2 mit den Patches
von Werner Weicht druckt seine Qualität **NLQ** ohne den
GEOS-Druckertreiber: Es sendet den Text selbst an Gerät 4, im Zeichencode
der Commodore-Drucker. Auf dem Ultimate geht dieser Text direkt an die
eigene Druckeremulation des Ultimate, welcher GU-Treiber auch gewählt ist
(beobachtet mit den Treibern von GeoUltra 0.9.1; mit GU PDF entsteht deren PNG, kein PDF), und Groß- und Kleinbuchstaben
können vertauscht herauskommen. In der Druck-Dialogbox des Programms die
Qualität **Hoch** wählen, um über den gewählten GU-Treiber zu drucken.

## Die Druckwarteschlange

Programme drucken in eine Warteschlange in der REU und können sofort
weitermachen; die Warteschlange sendet die Seiten im Hintergrund an den
Drucker. Die Menüleiste zeigt „Druck 2/5, 45%“ (printing 2/5, 45%: Auftrag
2 von 5, 45 % gedruckt) oder „Druck angehalten“ (print paused). Ein Klick
darauf oder geos > GeoUltra > Druckaufträge (print queue) öffnet das Fenster
der Warteschlange: eine Zeile pro Auftrag mit seinem Knopf „Abbrechen“ (cancel), dem
Programm, seinen Seiten und seinem Zustand, dazu „Pause“ (pause) oder
„Weiter“ (resume). Die Warteschlange übersteht den Ruhezustand; ihre Größe
wird auf der Seite REU eingestellt.

Ein Programm übergibt seine Seiten an die Warteschlange, so schnell sie
Platz hat. Ist ein Dokument größer als die Warteschlange, wartet das
Programm auf den Drucker, Seite für Seite, und bleibt bis kurz vor dem Ende
beschäftigt. Solange ein Programm noch druckt, wechselt C= + RUN/STOP nicht
von ihm weg: Ein Wechsel geschieht nur zwischen den Schritten eines
Programms, nie mitten in einem Druckeraufruf. Die Warteschlange fasst etwa
20 Seiten eines geoWrite-Ausdrucks pro MB, die meisten Dokumente sind also
in Sekunden übergeben, und das Programm und der Taskwechsel sind wieder
frei, während die Warteschlange weiterdruckt. Der Platz der Warteschlange
über ihre ersten 128 KB hinaus ist der Teil des Bereichs für Programme
(siehe „Die REU: Aufteilung und Einstellungen“), den die eigene REU der
Tasks übrig lässt und den kein Programm geliehen hat: mit den Standardwerten
4 MB (4 Tasks zu 512 KB benutzen 2 MB der 6), etwa 80 Seiten; mindestens 1
MB davon wird nie verliehen (Einstellungen > Speicher > REU: Warteschlange,
Settings > Storage > REU: Queue). Sie nimmt den Disk-Images nie Platz weg.
Füllt die eigene REU der Tasks diesen Bereich, behält die Warteschlange 128
KB, etwa 2,5 Seiten: Ein längeres Dokument hält sein Programm dann bis kurz
vor dem Ende beschäftigt.

## PostScript

**GU PostScript** (Laufwerk E) macht aus einem Dokument von geoWrite 2.x
eine PostScript-Datei, `GEOULTRA/print/<document>.ps`, so umbrochen, wie
geoWrite es umbricht. Ein PC macht daraus ein PDF (`ps2pdf`), jeder
PostScript-Drucker druckt sie.

- Auf dem Desktop hat das Kontextmenü eines geoWrite-Dokuments **PostScript
  erzeugen** (make PostScript). Oder GU PostScript selbst starten und in
  seiner Dateiauswahl ein Dokument wählen. In gush:
  `"/e/GU PostScript" "/b/letter"`.
- Eine Box fragt nach dem **Papier** (Paper: A4 oder Letter) und der
  **Aussehen** (Look): **echter Text** (real text; aus den LaserWriter- und
  GU-Zeichensätzen werden die eigenen Schriften des Druckers: scharf in
  jeder Größe, der Text in einem PDF durchsuchbar) oder **C64** (jeder
  Zeichensatz aus seinen Bitmaps, genau wie auf einem C64-Drucker). Sie
  beginnt mit der Wahl aus den Einstellungen (Seite Drucken). **OK**
  schreibt die Datei.
- GU PostScript verarbeitet jeden Bitmap-Zeichensatz, fett, unterstrichen, revers,
  kursiv und Kontur, Tabulatoren, alle Ausrichtungen und Zeilenabstände,
  Bilder, Kopf- und Fußzeile. Ein Dokument von 11 Seiten mit Bildern dauert
  etwa eine Minute.
- Wie bei geoWrite, wenn es druckt, werden **DATE**, **TIME** und **PAGE**
  in der Kopf- oder Fußzeile (in Großbuchstaben, irgendwo im Text) zum Datum
  („December 10, 2026“), zur Uhrzeit („3:07 PM“) und zur Seitenzahl; mit
  Einstellungen > System > Sprache > Programme: Deutsch (Settings > System >
  Language > Programs: German) **DATUM**, **ZEIT** und **SEITE** („10.
  Dezember 2026“, „15:07“), wie das deutsche geoWrite sie hat. Datum und
  Uhrzeit sind die der Systemuhr beim Start von GU PostScript.

Sind **geoLaser** oder **geoPubLaser** (die PostScript-Programme von
Berkeley) vorhanden, wird die Datei, die sie auf Laufwerk A oder B schreiben
(`PS.<name>`), beim Start des Desktops abgeholt: Sie wird nach
`GEOULTRA/print/<name>.ps` auf dem Stick verschoben und vom Disk-Image
gelöscht, und ein Hinweis sagt das („PostScript gedruckt“, PostScript
printed: Der Desktop kann nicht erkennen, welches der beiden die Datei
geschrieben hat). Das Verschieben braucht nach dem Start des Desktops einen
Moment: Bis der Hinweis erscheint, steht die `PS.`-Datei noch in der Liste;
sie bis dahin in Ruhe lassen.

# Zeichensätze

## Die Zeichensätze von GeoUltra

Laufwerk E enthält die eigenen Zeichensätze von GeoUltra in zehn Familien
(GU Serif, GU Sans und andere), gezeichnet nach freien Schriften (TeX Gyre
und den Bitmap-Schriften des X Window System). Sie stehen in der
Zeichensatzliste jedes Programms. Mehrere folgen den Metriken der
LaserWriter-Schriften, sodass GU PostScript sie als echte
PostScript-Schriften druckt.

GU Serif GE, GU Sans GE und GU Mono GE sind dieselben Zeichensätze mit ä ö ü
ß Ä Ö Ü § dort, wo die Zeichensätze des deutschen GEOS sie haben (an den
Stellen von { | } ~ [ \\ ] @), für Dokumente, die mit deutschen
GEOS-Programmen geschrieben wurden, unter eigenen Zeichensatz-IDs (wie die
nationalen Zeichensätze von Berkeley). Sie sind nicht auf Laufwerk E,
sondern auf der deutschen Beispieldiskette
(`samples/de/geoultra-samples-de.d81`): auf die Diskette der eigenen
Dokumente kopieren oder als Systemzeichensätze installieren (siehe unten).
GU PostScript druckt sie als die echten PostScript-Schriften mit den
deutschen Buchstaben.

Dieselben drei Zeichensätze gibt es für weitere Sprachen, mit den Buchstaben an den
Stellen, die das International FontPack von Berkeley verwendet (Niederländisch fehlt
dort: diese Stellen sind GeoUltras eigene):

| Endung | Für | `@` | `[` | `\` | `]` | `{` | <code>&#124;</code> | `}` | `~` |
|---|---|---|---|---|---|---|---|---|---|
| GE | Deutsch | § | Ä | Ö | Ü | ä | ö | ü | ß |
| NL | Niederländisch | @ | é | è | ó | ë | ö | ü | ï |
| FR | Französisch | à | ° | ç | § | é | ù | è | ¨ |
| SE | Schwedisch, Finnisch | @ | Ä | Ö | Å | ä | ö | å | ~ |
| SP | Spanisch | @ | Ñ | ç | ¿ | ñ | £ | ¡ | ¨ |
| DA | Dänisch, Norwegisch | @ | Æ | Ø | Å | æ | ø | å | ~ |
| IT | Italienisch | £ | è | é | à | ° | ì | ò | ù |

Für æ in GU Serif DA wird zum Beispiel `{` getippt. Alle, auch die deutschen, sind auf
der Diskette `geoultra-fonts.d81` im Ordner `lang` des Downloads: die gewünschten auf die
Diskette der eigenen Dokumente kopieren. Für Polnisch gibt es keine.

## Systemzeichensätze

Zeichensätze, die in jedem Programm gebraucht werden, unabhängig von der
Diskette, kommen nach `GEOULTRA/FONTS.DNP` auf dem Stick: ein eigenes
Disk-Image (512 KB, Platz für etwa 100 Zeichensätze), das bei jedem Start
geladen wird. Programme zeigen sie zusammen mit den Zeichensätzen der
aktuellen Diskette und den GU-Zeichensätzen von Laufwerk E an und finden
sie, wenn ein Dokument sie benutzt.

- **Vom Desktop aus installieren:** Das Kontextmenü einer Zeichensatzdatei
  (eines GEOS-Zeichensatzes auf einem beliebigen Laufwerk) hat **im System installieren** (install as system font); ein Zeichensatz
  unter „installierte Zeichensätze“ (installed fonts; Gehe >
  Systemzeichensätze, go > system fonts) hat **deinstallieren** (uninstall).
  GeoUltra braucht dafür kurz einen freien Laufwerksbuchstaben; sind A-D
  alle belegt, sagt es das. Die Änderung gilt ab dem nächsten Start: „Jetzt
  neu starten?“ (Restart now?) mit **Ja** (Yes) beantworten, und GeoUltra
  startet neu und macht an derselben Stelle weiter.
- **CVT-Dateien, die in `GEOULTRA/fonts` abgelegt werden** (ganz oben, nicht
  in seinen Unterordnern), installiert der Desktop, wenn er startet.
- **Dieselbe Zeichensatz-ID zweimal:** Ein installierter Zeichensatz geht
  vor einem der Diskette mit derselben ID, und einer der Diskette geht vor
  den GU-Zeichensätzen. Die Liste eines Programms zeigt jede ID einmal.
- **Nur die Systemzeichensätze:** „Zeichensätze: nur System“ (Fonts: system
  only) auf der Seite Drucken der Einstellungen lässt die Zeichensätze der
  Disketten aus den Listen weg. Ein Dokument, das einen Zeichensatz benutzt,
  den nur seine eigene Diskette hat, zeigt dann den Ersatz des Programms.
  Der Schalter gilt ab dem nächsten Start, und ein Programm baut sein
  Zeichensatzmenü beim Start auf: Ein Programm, das in der erhaltenen
  Sitzung noch läuft, zeigt sein altes Menü, bis es neu gestartet wird.
- **Zeichensätze in den Ordnern darüber:** Auf einem Native-Laufwerk (DNP)
  bekommt ein Programm in einem Ordner auch die Zeichensätze (und
  Hilfsmittel) jedes Ordners darüber bis zum Hauptverzeichnis des Laufwerks,
  nach denen des eigenen Ordners: Ein Programm in `Publishing/Old version/`
  findet die Zeichensätze in `Publishing/`.
- **Am PC füllen:** mit geosdisk (docs/manuals/de/WERKZEUGE_HANDBUCH.md).

# Seriennummern

![Die Seite Seriennummern.](../../images/settings-serials.png)

*Die Seite Seriennummern.*

GEOS-Anwendungen von Berkeley Softworks binden sich an die Seriennummer der
GEOS-Startdiskette, unter der sie installiert wurden, und verweigern den
Start unter einer anderen. GeoUltra gibt jeder Anwendung eine Seriennummer,
die auf der Seite **Seriennummern** (Serials) der Einstellungen gewählt
wird:

- **Seriennummer** (Serial): **Startdiskette** (boot disk; der Standard: die
  Seriennummer der eigenen GEOS-2.0-Startdiskette, beim Start aus `GEOBOOT`
  auf einem eingelegten Laufwerk gelesen; bei eingelegter Startdiskette in
  A-D darauf klicken, und ihre Nummer wird gespeichert und von da an als
  **fest** gezeigt, sodass sie nicht mehr davon abhängt, was beim Start von
  GeoUltra eingelegt ist), **fest** (fixed; eine eingegebene Nummer, vier
  Hexadezimalziffern) oder **GeoUltra** (die eigene Nummer von GeoUltra,
  4755). „Verwendet“ (In use) zeigt die jetzt angegebene Nummer.
- **Pro Anwendung** (Per application): eine Liste von Anwendungen mit einer
  eigenen Seriennummer (nach der Klasse, dem Namen der Anwendung in ihrer
  Datei: `geoWrite`). Gedacht ist sie für Anwendungen, die unter
  verschiedenen Startdisketten installiert wurden. **hinzufügen** (add)
  fragt nach der Klasse und der Nummer; **entfernen** (remove) nimmt die
  ausgewählte Zeile heraus; **von Diskette** (from disk) liest die
  Seriennummer einer GEOS-Startdiskette in den Laufwerken A-D und fragt, für
  welche Anwendung sie ist. Eine Änderung gilt, sobald **speichern** (Save)
  angeklickt wird.

**Welche Klasse einzugeben ist.** Die Klasse ist der eigene Name der
Anwendung, wie er in ihrer Datei steht, nicht immer der Name, der auf dem
Desktop zu sehen ist. Groß- und Kleinschreibung spielt keine Rolle
(`geowrite` geht auch); die Version weglassen. Für die bekanntesten
Anwendungen:

| Datei auf der Diskette | Klasse |
| --- | --- |
| GEOWRITE | `geoWrite` |
| GEOPAINT | `geoPaint` |
| GEOPUBLISH | `geoPublish` |
| GEOCALC | `geoCalc` |
| GEOFILE | `GEOFILE` |
| GEOCHART | `GEOCHART` |
| GEOSPELL | `GEOSPELL` |
| GEOMERGE | `GEOMERGE` |
| GEOLASER | `GEOLASER` |
| GeoFont | `GEOFONT` |
| geoDex | `geoDex` |

Bei jeder anderen Anwendung zeigt **Info** (info, C=D) auf dem Desktop zu
ihrer Datei die Klasse. Beispiel: geoWrite, installiert unter einer
Startdiskette mit der Seriennummer 58B5: **hinzufügen**, Klasse `geoWrite`,
Nummer `58B5`, **speichern**. Die Zeile `geoWrite 58B5` erscheint in der
Liste.

Kopien, deren Prüfung der Seriennummer entfernt wurde (Disk-Images
„unkeyed“), fragen nie nach einer Nummer, diese Liste hat also keine Wirkung
auf sie.

Wenn eine Anwendung den Start verweigert („Please reboot your system using
the same GEOS disk...“), fragt der Desktop, nachdem sie geendet hat:
„geoWrite startet nicht (Seriennummer).
Jetzt einstellen?“ (geoWrite refused to run (its serial). Set it in Settings?).
**Ja** (Yes) öffnet die Seite Seriennummern und fragt nach der Nummer für
diese Anwendung: der Seriennummer der Startdiskette, mit der sie installiert
wurde. GeoUltra erkennt die Texte der Ablehnung, die es kennt (bisher die
von geoWrite 2.1); andere Anwendungen selbst auf der Seite Seriennummern
hinzufügen.

## Die Umgehung

![Die Seite Kompatibilität: Jahr 2000, Sicherungskopie und die Umgehung.](../../images/settings-compatibility.png)

*Die Seite Kompatibilität: Jahr 2000, Sicherungskopie und die Umgehung.*

Die Seite Kompatibilität (Compatibility) der Einstellungen (in der Gruppe
Programme, neben Seriennummern) hat einen Schalter **Umgehung** (Bypass),
der normalerweise aus ist. Eingeschaltet antwortet GeoUltra jeder Anwendung
mit der Seriennummer, die sie gespeichert hat, und lässt eine Anwendung aus
einem Image ihrer Originaldiskette sich selbst installieren. Diese Maßnahmen
umgehen den Kopierschutz von Berkeley.

**Haftungsausschluss.** Sie sind nur für Anwendungen gedacht, von denen eine
eigene lizenzierte Kopie vorhanden ist, zum Beispiel wenn die
Originaldisketten verschlissen sind. Sie sind nicht dazu gedacht, Kopien
ohne Lizenz zu benutzen. GEOS und seine Anwendungen sind ungeachtet ihres
Alters weiterhin urheberrechtlich geschützt. Ob die Benutzung dieser
Maßnahmen erlaubt ist, hängt vom Recht am Wohnort ab; sie geschieht auf
eigene Verantwortung.

## Programme von ihren Originaldisketten installieren

Die Anwendungen von Berkeley (geoWrite, geoCalc, geoPublish ...) kamen auf
kopiergeschützten Disketten und **installieren** sich beim ersten Start
selbst: Sie prüfen, ob sie auf ihrer Originaldiskette sind, und speichern
dann die Seriennummer des GEOS, unter dem sie laufen, in ihrer eigenen
Datei. Disk-Images solcher Disketten sind unter drei Bezeichnungen im
Umlauf:

- **Uninstalled** (deutsch: *uninstalliert*, *deinstalliert*): Images der
  Originaldisketten, nie installiert. Meist G64-Dateien, weil nur G64 den
  Kopierschutz bewahrt, manchmal daraus gemachte D64-Kopien. Um diese geht
  es in diesem Abschnitt.
- **Installed** (*installiert*): Das Programm hat sich bereits unter der
  Startdiskette von jemandem installiert. Es läuft mit der Seriennummer
  dieser Startdiskette: siehe „Seriennummern“ weiter oben (oder die
  Umgehung).
- **Unkeyed**: Die Prüfung der Seriennummer wurde entfernt. Diese laufen
  sofort, zu installieren ist nichts.

Die meisten nicht installierten englischen Programme installieren sich auf
GeoUltra bei eingeschalteter Umgehung selbst. Manche weigern sich, weil die
Laufwerke von GeoUltra für GEOS RAM-Laufwerke sind (Images in der REU, kein
Diskettenlaufwerk am seriellen Bus). Das deutsche geoWrite 2.1 meldet zum
Beispiel „geoWrite nicht auf dieser Disk installierbar“. Für diese gibt es
den **Installationsmodus** (install mode):

1. Ein D64-Image der Originaldiskette des Programms auf den Stick kopieren:
   das in ein D64 umgewandelte G64 (c1541 von VICE kann es Block für Block
   kopieren) oder ein D64 davon, das schon vorhanden ist. Die Prüfung liest
   die Originaldiskette selbst, es genügt also nicht, nur das Programm auf
   eine andere Diskette zu kopieren. Das Image muss ein 1541-Image (D64)
   oder ein 1571-Image (D71) sein, wie das Original es war, und eine Kopie,
   denn beim Installieren wird darauf geschrieben.
2. Es in Laufwerk A bis D einlegen.
3. Einstellungen > Programme > **Kompatibilität** > **Installation**:
   **ein** (Settings > Programs > Compatibility > Install: on). Eine Box
   erklärt, wofür das ist; OK. Der Installationsmodus wirkt sofort, ohne
   Speichern, bis zum nächsten Start.
4. Das Programm von diesem Laufwerk öffnen. Es installiert sich selbst
   („geoWrite 2.1 installiert“) unter **der Seriennummer von GeoUltra**. Mit
   den anderen Programmen auf dieser Diskette ebenso verfahren.
5. GeoUltra neu beginnen: **geos > GeoUltra > kompletter Neustart**
   (reboot fresh) oder aus- und einschalten. Der Installationsmodus ist dann
   wieder aus.
6. Die installierten Programme auf die Arbeitsdiskette kopieren (eine D81,
   eine DNP, ...). Sie laufen dort nun unter der Seriennummer von GeoUltra,
   wobei Installationsmodus und Umgehung beide aus sind.

**Was der Installationsmodus ändert und warum nicht damit gearbeitet werden
soll.** Solange er eingeschaltet ist:

- **D64- und D71-Laufwerke sehen für Programme wie echte Diskettenlaufwerke
  1541 und 1571 aus**, statt wie RAM-Laufwerke. Ein Programm, das ein echtes
  Diskettenlaufwerk findet, sendet vielleicht eigenen Code an dieses
  Laufwerk, benutzt einen Schnelllader oder verlangt einen Diskettenwechsel.
  Die Laufwerke von GeoUltra sind Images in der REU, hinter denen kein
  Diskettenlaufwerk steht, ein solches Programm kann also hängen bleiben
  oder Diskettenfehler melden. Der Installationsmodus ist dafür da, dass die
  Prüfung eines Programms beim Installieren funktioniert; für alles andere
  müssen die Laufwerke als das erscheinen, was sie sind.
- **Die Umgehung ist ebenfalls an**, was auch immer die Zeile **Umgehung**
  (Bypass) der Seite Kompatibilität sagt, denn die Prüfung beim Installieren
  wird auf dieselbe Weise beantwortet. Der Haftungsausschluss oben gilt.
- **Er wird nicht gespeichert.** Er wird nicht in `SETTINGS.INI` geschrieben
  und endet beim nächsten Start (**aus**, off, in derselben Zeile beendet
  ihn sofort). Eine Sitzung, die mit eingeschaltetem Installationsmodus in
  den Ruhezustand geht, kommt mit ihm zurück; nach dem Installieren also neu
  beginnen statt in den Ruhezustand zu gehen.

D81- und DNP-Laufwerke erscheinen nie als Diskettenlaufwerke: Die Programme
von Berkeley installieren sich nur von einer 1541- oder 1571-Diskette, wie
bei GEOS 2.0.

# Grenzen und bekannte Probleme

- **Entwickelt und getestet auf der Ultimate-64-Familie.** Tester benutzen es
  auch an einem C64 mit Ultimate II+ oder II+L; der Autor hat diese
  Kombination nicht getestet. Der C128 hat eine eigene Version, GeoUltra128.
- **Noch keine echten Diskettenlaufwerke** am seriellen Bus; GEOS-Laufwerke
  sind Disk-Images.
- **Nicht jede GEOS-Anwendung läuft.** Siehe „Was getestet wurde“.
  Anwendungen, die nach einer Originaldiskette suchen (Kopierschutz auf der
  Diskette selbst), brauchen die Umgehung, die normalerweise aus ist.
- **geoPublish** läuft und druckt (getestet mit der Kopie, die mit dem C64
  Ultimate geliefert wird). Für MegaPatch 3 gepatchte oder für Wheels
  gemachte Versionen von Programmen können die eigenen Erweiterungen dieser
  Systeme brauchen, die GeoUltra noch nicht hat (GitHub-Issue #13); die
  Originalversion benutzen.
- **GeoDOS 64** startet auf dem Ultimate 64 (V2.991), mit Beta 7 aber nicht bei einem
  Tester auf einem C64 mit Ultimate II+L; die Ursache ist nicht bekannt
  ([#160](https://github.com/xahmol/geoultra/issues/160)). Wenn sich ein Programm nicht
  laden lässt, zeigt der Desktop jetzt den Fehler: bitte melden.
- **Dateien, deren Namen mit einem Punkt beginnen**, werden nicht gezeigt: Das Ultimate
  lässt sie in seinen Listen aus ([#53](https://github.com/xahmol/geoultra/issues/53)).
- **Das Jahr 2000:** GEOS bewahrt das Jahr in zwei Ziffern auf, und die
  Programme von Berkeley zählen 1900 dazu. GeoUltra korrigiert das im
  Speicher, wenn geoWrite, geoMerge, geoPublish, geoLaser oder geoPubLaser
  starten, und ebenso das Jahrhundert des Hilfsmittels Calendar (Versionen
  1.0 und 1.2), sodass sie 2026 zeigen und nicht 1926; die Dateien auf der
  Diskette werden nicht geändert. Wie bei den Y2K-Patches von Werner Weicht
  zeigt ein solches Programm dann das Jahr 1988 einer alten Datei als 2088.
  `y2k=off` in `[system]` der SETTINGS.INI schaltet die Korrektur aus, ab
  dem nächsten kompletten Neustart (geos > GeoUltra > kompletter Neustart,
  reboot fresh); ein einfacher Neustart behält die Sitzung, wie sie war.
- **BASIC-Programme** müssen zwischen $0801 und $9FFF laden, um von einem
  Laufwerk von GeoUltra zu starten (siehe „BASIC-Programme“).
- Ordner mit mehr als 384 Einträgen erscheinen in der Reihenfolge der
  Diskette; die Liste fasst höchstens 2048 Einträge eines Ordners. Die
  Icon-Ansicht hält die Icons der ersten 312 Einträge in der REU.
- `wget` beherrscht nur einfaches HTTP (kein HTTPS, keine Weiterleitungen).
- Die REU fasst mit dem Standardbereich für Programme etwa 7,3 MB an
  Disk-Images für alle eingelegten Laufwerke zusammen (117 Bänke zu 64 KB;
  von 5,3 MB bei einem Bereich von 8 MB bis 9,3 MB bei 4 MB, Einstellungen >
  Speicher > REU, Settings > Storage > REU). Ein Image, das nicht passt,
  wird nicht eingelegt. Seine Zeile in `MOUNTS.INI` bleibt, es kommt also
  bei einem Start mit genug Platz zurück.
- Von einem Programm, das noch druckt, lässt sich nicht wegwechseln. Die
  Druckwarteschlange ist klein, wenn die eigene REU der Tasks den größten
  Teil des Bereichs für Programme einnimmt (siehe „Die
  Druckwarteschlange“).

# Was getestet wurde

Auf einem **Ultimate 64 Elite II** (seine Firmware meldet „Ultimate 64-II“)
mit Firmware 3.15a und in **VICE 3.10** (mit einer REU von 16 MB):

- Der deskTop von GEOS 2.0, **geoWrite 2.1** und **geoPaint 2.0** laufen;
  geoWrite-Dokumente werden über die Treiber von GeoUltra und über GU
  PostScript gedruckt.
- Etwa 50 Anwendungen und Hilfsmittel wurden in VICE gestartet (die
  Begleitprogramme von geoCalc und geoFile, geoDex, geoMerge, geoSpell,
  geoLabel, geoFont, geoChart, geoMusic, geoLaser, Calculator, Note Pad und
  andere); geprüft wurde nur das Starten, nicht die Arbeit mit jedem davon.
- Die eigenen Routinen von GeoUltra werden mit einer automatischen Testreihe
  (über 300 Fälle) mit dem Verhalten von GEOS 2.0 verglichen, auf
  Disk-Images der 1541 und der 1581.
- Von Testern auf ihren eigenen Geräten als funktionierend gemeldet: **Auto
  Calendar** als Startprogramm beim Start, ohne ein eigenes
  Maus-Startprogramm davor; **geoCalc**, **geoFile** und **geoChart**
  starten und laufen (Bruce Thomas, Beta 2).

Berichte darüber, was funktioniert und was nicht, sind willkommen: siehe
`CONTRIBUTING.md` dafür, was eine Fehlermeldung braucht.
