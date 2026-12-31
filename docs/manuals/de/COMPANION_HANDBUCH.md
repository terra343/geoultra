---
title: GeoUltra Companion
subtitle: "Das PC-Programm zu GeoUltra: Aktualisieren, Ausdrucke, Disk-Images und Zeiger. Version 0.1"
lang: de
---

*Diese Übersetzung des englischen Handbuchs (COMPANION_MANUAL) wurde mit KI (Claude) erstellt; maßgeblich ist das englische Original. Sie gehört zu Version 0.1 des Companion.*

<!-- toc -->
<ul>
<li><a href="#über-den-companion">Über den Companion</a>
</li>
<li><a href="#den-companion-starten">Den Companion starten</a>
</li>
<li><a href="#das-fenster">Das Fenster</a>
</li>
<li><a href="#am-ultimate">Am Ultimate</a>
</li>
<li><a href="#einen-ultimate-hinzufügen">Einen Ultimate hinzufügen</a>
</li>
<li><a href="#webseiten-für-gulliver">Webseiten für GUlliver</a>
</li>
<li><a href="#geoultra-aktualisieren">GeoUltra aktualisieren</a>
<ul>
<li><a href="#was-sich-auf-dem-stick-ändert">Was sich auf dem Stick ändert</a></li>
<li><a href="#zurück-zur-alten-version">Zurück zur alten Version</a></li>
</ul></li>
<li><a href="#ausdrucke">Ausdrucke</a>
</li>
<li><a href="#zeiger">Zeiger</a>
<ul>
<li><a href="#zeichnen">Zeichnen</a></li>
<li><a href="#bilder-und-sprites">Bilder und Sprites</a></li>
<li><a href="#speichern-und-wählen">Speichern und wählen</a></li>
</ul></li>
<li><a href="#images">Images</a>
<ul>
<li><a href="#die-images-sind-sicher">Die Images sind sicher</a></li>
<li><a href="#vom-und-zum-pc-kopieren">Vom und zum PC kopieren</a></li>
<li><a href="#eine-datei-ansehen">Eine Datei ansehen</a></li>
<li><a href="#images-auf-dem-ultimate">Images auf dem Ultimate</a></li>
</ul></li>
<li><a href="#wenn-etwas-nicht-klappt">Wenn etwas nicht klappt</a>
</li>
<li><a href="#was-der-companion-aufbewahrt-und-sendet">Was der Companion aufbewahrt und sendet</a>
</li>
</ul>
<!-- /toc -->

# Über den Companion

GeoUltra Companion ist ein Programm mit einem Fenster für den PC (Windows,
macOS, Linux). Es aktualisiert GeoUltra auf dem Ultimate über das Netzwerk:
Die neue Version kommt auf den Stick und wird dort geprüft, die alte wird
aufbewahrt. Außerdem holt es die Ausdrucke vom Ultimate und macht aus denen
von GU PostScript PDFs, ebenso aus den geoWrite-Dokumenten und geoPaint-Bildern
in einem Image auf dem PC. Es zeigt und ändert auch, was in GEOS-Disk-Images
ist, ohne GEOS zu starten.

Diese erste Version arbeitet mit einem installierten GeoUltra auf einem
C64 (Ultimate-64-Familie), und immer nur mit einem Ultimate auf einmal. Die
PC-Werkzeuge in einem Fenster sind geplant.
Zum ersten Mal installieren kann sie GeoUltra nicht (das beschreibt das
Benutzerhandbuch, „Installation“), und GeoUltra128, die Version für den C128,
kann sie weder installieren noch aktualisieren; eigene Zeiger kommen aber auch
in den Ordner von GeoUltra128.

*Der Companion und dieses Handbuch wurden mit KI geschrieben (Claude von
Anthropic, unter der Leitung von Xander Mol); wie KI in GeoUltra eingesetzt
wird, steht in der README unter „Use of AI“.* Das Suchen des Ultimate und
das Abholen von Drucken wurden unter Windows mit einem echten Ultimate 64
ausprobiert, die Aktualisierung bisher nur mit simulierten Ultimates auf
einem PC mit Linux: Bei der Benutzung deshalb die Kopie des Ordners
`GEOULTRA` anlegen lassen (siehe unten).

![Das Fenster des Companion, bereit für eine Aktualisierung.](../../images/companion-de.png)

*Das Fenster des Companion, bereit für eine Aktualisierung.*

# Den Companion starten

**Aus dem Quelltext** (alle Systeme): Python 3.11 oder neuer mit tkinter,
sonst nichts. Im Ordner mit dem Quelltext von GeoUltra:

    python3 tools/companion.py

Python für Windows und macOS von python.org enthält tkinter. Unter Linux
kann es ein eigenes Paket sein: `sudo apt install python3-tk` auf Debian und
Ubuntu, `sudo dnf install python3-tkinter` auf Fedora.

**Als eigenständiges Programm**, ohne Python: ab 0.9.5 Beta 6 auf der
Release-Seite auf GitHub. Die Programme sind nicht signiert, deshalb warnt das
System beim ersten Start:

- **Windows:** `GeoUltra-Companion.exe`. Wenn Windows meldet, dass der PC
  geschützt wurde: **Weitere Informationen**, dann **Trotzdem ausführen**.
- **macOS:** zwei Versionen: `GeoUltra-Companion-macos-apple-silicon.zip` für
  Macs ab dem M1, `GeoUltra-Companion-macos-intel.zip` für Intel-Macs (bei
  Beta 6 gab es nur die Intel-Version). Entpacken und das Programm einmal
  starten; macOS lehnt es ab. Dann Systemeinstellungen > Datenschutz &
  Sicherheit und dort **Dennoch öffnen**. Ein Anwender berichtet, dass die
  Apple-Silicon-Version, aus dem Quelltext gebaut, auf dem eigenen Mac gut
  läuft. Weitere Berichte sind willkommen.
- **Linux** (x86-64): `GeoUltra-Companion-x86_64.AppImage`. Zuerst ausführbar
  machen, in den Eigenschaften oder mit `chmod +x`.

Beim Start erscheint kurz ein Bild mit der Version; ein Klick oder eine
Taste schließt es sofort. Start ohne dieses Bild:

    python3 tools/companion.py --no-splash

Die Sprache ist die des PCs, wenn der Companion sie kennt, sonst Englisch;
**Sprache** im Menü ändert sie. Es gibt Englisch, Deutsch, Dänisch, Finnisch,
Französisch, Italienisch, Niederländisch, Norwegisch, Polnisch, Schwedisch und
Spanisch. Die Übersetzungen sind mit KI entstanden. Die niederländische ist
muttersprachlich geprüft; die anderen, außer der deutschen, sind ungeprüfte
Entwürfe. Korrekturen sind als Issue auf GitHub willkommen.

# Das Fenster

Oben steht in einer Zeile der gewählte Ultimate, seine Adresse und die
Version von GeoUltra darauf; ein Klick darauf führt zur Liste der Ultimates.
Darunter sind fünf Reiter:

- **Ultimates**: sie suchen, hinzufügen, bearbeiten, prüfen und entfernen;
  mit dem dort gewählten arbeiten die anderen Reiter;
- **Aktualisieren**: bringt eine neue Version von GeoUltra darauf;
- **Ausdrucke**: holt seine Ausdrucke;
- **Zeiger**: zeichnet eigene Mauszeiger und legt sie darauf ab;
- **Images**: zeigt und ändert, was in GEOS-Images ist.

Der Companion öffnet mit dem zuletzt benutzten Reiter und dem zuletzt
gewählten Ultimate; steht keiner in der Liste, mit **Ultimates**. Mit der
Tastatur geht Strg+Tab zum nächsten Reiter, ebenso die Pfeiltasten, wenn ein
Reiter den Fokus hat.

Unten steht die letzte Meldung; **Alle Meldungen** zeigt alle. Während der
Companion arbeitet, steht darüber ein Fortschrittsbalken mit **Abbrechen**.

# Am Ultimate

Der Companion benutzt zwei Dienste des Ultimate, beide in dessen
Netzwerkeinstellungen: den **FTP**-Server, um Dateien zu kopieren, und den
**Webdienst**, um zu sehen, was für ein Gerät es ist und ob GeoUltra läuft.
Der PC und der Ultimate müssen im selben Netzwerk sein.

# Einen Ultimate hinzufügen

Im Reiter **Ultimates**:

**Über seine Adresse:** auf **Hinzufügen...** klicken, einen beliebigen
Namen und die Adresse eingeben, die der Ultimate in seinem Menü anzeigt (zum
Beispiel 192.168.1.64), dann auf **Suchen** klicken: Der Companion sucht den
Ordner mit `geoultra64.crt` oder `geoultra128.crt`, den *Startordner*, auf den Sticks und der
SD-Karte, bis zu drei Ordner tief. Der Ordner lässt sich auch eintippen, zum
Beispiel `/USB0/GEOULTRA`.
Auf einem vollen Stick dauert die Suche eine Weile; sie zeigt, wo sie gerade
sucht, und gefundene Ordner stehen sofort in der Liste. **Abbrechen** beendet
sie.

**Mit der Suche:** auf **Suchen...** klicken, dann auf **Suchen**. Der
Companion fragt jede Adresse des lokalen Netzwerks (die 254 Adressen, die so
beginnen wie die des PCs), ob dort ein Ultimate ist. Einen aus der Liste
wählen und auf **Hinzufügen...** klicken.

Es lassen sich mehrere Ultimates hinzufügen. Jede Aktion gilt für den in der
Liste gewählten und nennt seinen Namen; die Zeile oben zeigt, welcher das
ist. **Prüfen** fragt den gewählten nach
seinem Modell und liest die Version der Cartridge-Datei im Startordner (ohne
„beta“ und deren Nummer, außer der Companion hat sie installiert). Die
Meldungen nennen auch die von GeoUltra zuletzt gestartete Version, aus der
`SETTINGS.INI` im benutzten Ordner `GEOULTRA`: Gibt es einen solchen auf mehr
als einem Gerät, ist es der, zu dem `home=` führt.

Hat der Ultimate ein Netzwerkpasswort, fragt der Companion danach. Er behält
es bis zum Ende des Programms und speichert es nie. Die Verbindungen des
Ultimate selbst sind nicht verschlüsselt: Das Passwort und alle Dateien
gehen im Klartext über das lokale Netzwerk.

# Webseiten für GUlliver

GUlliver ist der Webbrowser von GeoUltra (in Entwicklung). Ist auf der
Registerkarte **Ultimates** der Schalter **Webseiten für GUlliver** an, holt er
seine Webseiten, ihre Bilder und seine Suche über diesen PC, solange der
Companion läuft. Zuerst den Ultimate in der Liste wählen: Dort findet GUlliver
den PC dann von selbst. Ohne den PC kommen Seiten, die kein https brauchen,
trotzdem, aber ohne Bilder. Meldet GUlliver, dass das Gateway nicht antwortet,
GeoUltra Companion in der Firewall des PCs für private Netzwerke zulassen.
Nur Geräte im eigenen Netzwerk bekommen eine Antwort.

**Websuche...** legt fest, wo eine Suche in GUlliver (C= S) nachfragt. Einen
Dienst ankreuzen oder mehrere, und mit den Pfeilen ihre Reihenfolge bestimmen:
Was sie finden, kommt in dieser Reihenfolge auf eine Seite. Die anderen stehen
an deren Ende als je ein Link.

- **BoingSearch** findet das ganze Web. Es wurde für den Amiga gemacht. Die
  Suchwörter gehen unverschlüsselt dorthin.
- **Wikipedia**, in der Sprache des Companion.
- **Wiby** findet kleine Seiten, wie sie in den ersten Jahren des Webs waren.
- **Brave Search** findet das ganze Web, mit einem eigenen Schlüssel. Brave
  verlangt dafür eine Kreditkarte; was es kostet und was frei ist, steht auf der
  Seite von Brave.
- **Marginalia** findet kleine Seiten mit viel Text, die gut zu GUlliver passen.
  Der Schlüssel ist für nicht kommerzielle Nutzung kostenlos; man bittet den
  Betreiber per E-Mail darum.
- **SearXNG** ist ein Suchserver, den man selbst betreibt, auf diesem PC oder
  einem anderen Rechner zu Hause: seine Adresse eintragen, zum Beispiel
  `192.168.1.20:8080`. Er muss seine Ergebnisse als JSON liefern: in seiner
  `settings.yml` unter `search:` bei `formats` `json` hinzufügen und ihn neu
  starten.

Am Anfang sind die ersten drei angekreuzt. **So geht es** öffnet die Seite des
Dienstes, **Testen** probiert eine Suche. Ein Schlüssel steht lesbar in den
Einstellungen des Companion auf diesem PC (`.geoultra-companion.json` im
Benutzerordner) und geht nur an seinen Dienst. Jeder angekreuzte Dienst sieht die
Suchwörter. BoingSearch, Wiby und FrogFind (der letzte Link, der nicht immer
antwortet) sind kostenlose Dienste, die jemand bezahlt: Sie nehmen Spenden an.

# GeoUltra aktualisieren

1. **Am C64:** die Dokumente speichern und GeoUltra verlassen. Am besten den
   Computer aus- und einschalten und GeoUltra nicht starten: Solange es
   läuft, dürfen sich unter seinen eingelegten Disk-Images keine Dateien
   ändern.
2. **Den Ultimate** im Reiter **Ultimates** **wählen**.
3. **Die neue Version wählen**, im Reiter **Aktualisieren**:
    - *Neuestes Release auf GitHub*: auf **Nach Release suchen** klicken.
      **Auch Betas** ist angekreuzt: Bis GeoUltra 1.0 gibt es nur Betas,
      und ohne das Kreuz wird nichts gefunden. Der Companion sucht nie von
      selbst nach einer neuen Version.
    - *Release-Archiv auf diesem PC*: auf **Auswählen...** klicken und die
      heruntergeladene `geoultra-<version>-crt.zip` wählen.
4. **Ankreuzen, was außerdem gewünscht ist:**
    - die Handbücher (PDF) in den Startordner kopieren;
    - die Beispieldokumente in den Ordner `samples` im Startordner kopieren;
    - zuerst den ganzen Ordner `GEOULTRA` in einen Ordner auf diesem PC
      kopieren. Versteckte Dateien sind nicht dabei (der Ultimate listet sie
      nicht auf). Mit großen Disk-Images oder einer im Ruhezustand
      gespeicherten Sitzung in `GEOULTRA` dauert das eine Weile.
5. Auf **Aktualisieren...** klicken und die Frage beantworten. **Abbrechen**
   beendet die Arbeit und lässt die alte Version an ihrem Platz, bis zum
   letzten Schritt, der nur einen Moment dauert und immer zu Ende geführt
   wird.
6. **Die neue `geoultra64.crt`** im Dateibrowser des Ultimate **starten**.
   Sie meldet einmal, dass GeoUltra aktualisiert wurde. Eine von der alten
   Version im Ruhezustand gespeicherte Sitzung kann nicht fortgesetzt
   werden; sie wird als `HIBERNAT.OLD` aufbewahrt.

Ist GeoUltra das Startmodul des Ultimate, startet der Ultimate seine eigene
Kopie der `geoultra64.crt` in seinem Flash-Speicher. Diese Kopie ändert der
Companion nicht: die neue im Menü des Ultimate einstellen.

## Was sich auf dem Stick ändert

Im Startordner:

- `geoultra64.crt` und `geoultra64.cfg` sind die neuen;
- die alten heißen `geoultra64-<alte Version>.crt` und `.cfg` (mit `-2` und
  so weiter, wenn es unter diesem Namen schon eine andere Sicherung gibt).
  Der Companion löscht Sicherungen nie; alte, die nicht mehr gebraucht
  werden, von Hand löschen;
- die Handbücher und Beispiele, wenn sie angekreuzt waren. Eine geänderte
  Beispieldiskette wird als `geoultra-samples-<alte Version>.d81`
  aufbewahrt.

In eigene Dateien wird nicht geschrieben: Die Einstellungen, die Liste der
eingelegten Images, die Disk-Images, Zeichensätze und Ausdrucke in
`GEOULTRA` bleiben, wie sie sind, auch wenn `GEOULTRA` der Startordner ist.

## Zurück zur alten Version

Im Dateibrowser des Ultimate `geoultra64-<alte Version>.crt` starten; sie
findet ihre `.cfg` über den Namen. Um ganz zurückzugehen, im Companion das
Archiv des alten Release wählen und darauf aktualisieren; er weist darauf
hin, dass die Version älter ist. Ob eine ältere Version die Einstellungen
einer neueren benutzen kann, sagen die Versionshinweise.

# Ausdrucke

Die PDF-Treiber von GeoUltra und GU PostScript schreiben in den Ordner
`print` in `GEOULTRA` auf dem Stick, die von GeoUltra128 in `GEOULTRA128`;
der Companion sucht in beiden. Die eigene Druckeremulation des Ultimate, die
GU Epson FX-80 und GU Commodore MPS benutzen, speichert ihre Seiten auch dort. Der Reiter **Ausdrucke** zeigt, was der
Companion vom gewählten Ultimate geholt hat.

- **Holen** kopiert die neuen Dateien auf den PC: in „GeoUltra prints“ im
  Ordner Dokumente oder in den Ordner, der unter der Liste ausgewählt ist.
  Auf dem Ultimate bleiben sie liegen. Eine Datei, die gerade noch
  geschrieben wird, bleibt für später.
- Eine Datei von GU PostScript bekommt daneben ein PDF, das der Companion
  selbst macht. Zeichensätze, die er nicht hat, zeichnet er mit Times oder
  Helvetica, Zeilen und Wörter an ihrem Platz; eine Meldung nennt sie.
  PostScript anderer Programme (geoLaser) wird ohne PDF geholt, ebenso
  Dateien von GeoUltra 0.9.3 Beta 4a und älter: diese in GeoUltra neu
  erzeugen.
- Die Seiten von GU Epson FX-80 und GU Commodore MPS sind Bilder, je Seite eine
  PNG-Datei; sie werden so geholt, wie sie sind.
- **Öffnen** (oder ein Doppelklick) zeigt die Datei im Programm des PCs,
  **Drucken...** schickt sie nach einer Frage an den Standarddrucker des PCs.
  Beides gilt für eine Datei auf einmal.
- **Mehrere Dateien** lassen sich wählen: Strg+Klick nimmt eine dazu oder
  weg, Umschalt+Klick alle bis dorthin, **Alle auswählen** (oder Strg+A)
  alle. Sind Dateien gewählt, deren Kopie auf dem PC fehlt, holt **Holen**
  nur diese erneut (ohne Auswahl: alle), außer den neuen.
- **PDF erzeugen** macht das PDF zu den gewählten Dateien von GU PostScript,
  die keines haben, zum Beispiel weil es auf dem PC gelöscht wurde.
- **Löschen...** entfernt die gewählten Dateien vom Stick, **Alle
  löschen...** alle geholten Dateien der Liste. Gefragt wird einmal, mit der
  Zahl der Dateien und ihren Namen (eine lange Liste gekürzt). Die Kopien auf
  dem PC bleiben; eine Datei ohne Kopie dort wird nicht gelöscht. Eine Datei,
  die sich nicht löschen lässt, wird mit dem Grund genannt, die anderen
  werden trotzdem gelöscht. Noch nicht geholte Dateien werden nie gelöscht.
  **Abbrechen** beendet das nach der laufenden Datei.
- **Aus einem Image...** macht PDFs aus den geoWrite-Dokumenten und
  geoPaint-Bildern in einem Image auf dem PC (D64, D71, D81 oder DNP), ohne
  GEOS zu starten und ohne einen Ultimate. In der Liste auswählen, A4 oder
  Letter, dann **PDF erzeugen**. Das Image wird nur gelesen. Zeichensätze
  kommen aus dem Hauptordner des Images; Text in einem Zeichensatz, der dort
  fehlt, bekommt den Systemzeichensatz, und eine Meldung sagt es. Ein
  geoPaint-Bild ist eine Seite in seinen Farben. **Buchstaben der
  geoWrite-Dokumente** bestimmt, wie der Text aussieht: in Punkten, wie GEOS
  ihn druckt, oder glatt. Glatte Buchstaben ersetzen die gängigen
  Textzeichensätze: zum Beispiel Helvetica für California, University und den
  Systemzeichensatz, Times für Roma, Courier für Commodore. Jedes Wort bleibt
  an seinem Platz, Zeilen und Seiten ändern sich also nicht. Zeichensätze für
  Symbole, Bilder und Überschriften und Fassungen für andere Sprachen als
  Englisch und Deutsch bleiben in Punkten.
- **Auf neue Ausdrucke warten** sieht alle paar Sekunden nach; neue Ausdrucke
  lassen sich dabei sofort öffnen oder drucken.

Eine Datei auf dem PC wird nie von einer anderen überschrieben: die neue
bekommt eine Nummer hinter dem Namen.

# Zeiger

GeoUltra kann einen eigenen Mauszeiger zeigen (Einstellungen > Aussehen >
Zeiger, "Eigener"). Der Reiter **Zeiger** zeichnet einen und verwaltet die
Zeiger auf dem gewählten Ultimate, im Ordner `POINTERS` in GeoUltras Ordner.
Fehlt der Ordner, wird er angelegt. Hat der Stick den Ordner von GeoUltra und
den von GeoUltra128 (`GEOULTRA128`), gilt jede Änderung für beide.

## Zeichnen

- **40 Zeichen** (der C64 und die 40 Zeichen des C128: 24 x 21 Punkte, eine
  Farbe) oder **80 Zeichen** wählen (nur GeoUltra128: 16 x 8 Punkte, halb so
  breit, schwarz, weiß oder durchsichtig). Es sind zwei Bilder desselben
  Zeigers. Ohne eines für 80 Zeichen zeigt GeoUltra128 dort den klassischen
  Pfeil.
- Die linke Maustaste tut, was neben der Zeichnung gewählt ist: **Zeichnen**,
  **Löschen**, **Weiß** (80 Zeichen) oder **Zeigepunkt**: der Punkt, der zeigt,
  mit rotem Rahmen. Die rechte Taste löscht immer.
- **Spiegeln**, **Kopfüber**, **Umkehren**, **Leeren** und die Pfeile unter
  **Schieben** ändern das ganze Bild. **Rückgängig** und **Wiederholen** (Strg+Z
  und Strg+Y nach einem Klick auf die Zeichnung) gehen zurück und vor.
- **Aus 40 Zeichen** macht aus dem anderen Bild ein erstes für 80 Zeichen, zum
  Nacharbeiten von Hand; **Weißer Rand** legt Weiß um die schwarzen Punkte,
  damit der Zeiger auf Schwarz sichtbar bleibt.
- **Farbe in 40 Zeichen**: Die Einstellungen übernehmen sie, wenn der Zeiger
  gewählt wird. "wie in den Einstellungen" lässt die Farbe, die dort steht;
  die Zeichnung zeigt dann Blau, GeoUltras eigene Farbe.
- **Neu** beginnt mit einer leeren Zeichnung oder einem der vier Zeiger von
  GeoUltra.

## Bilder und Sprites

**Importieren...** holt ein Bild oder ein Sprite in die Zeichnung:

- Bilder: PNG und GIF, mit Pillow (`pip install pillow`) auch JPG, BMP und
  andere. Ein größeres wird verkleinert, oder es wird ein Ausschnitt genommen.
  **Dunkel ab** bestimmt, welche Pixel als dunkel zählen. In einem Bild mit
  Transparenz zählen die Pixel, die nicht durchsichtig sind.
- Sprites: Dateien von SpritePad (`.spd`) und rohe Sprites von 63 oder 64
  Bytes (`.prg`, `.bin`, `.spr`, `.raw`). Sind mehrere in der Datei, wird eines
  gewählt. Multicolor-Sprites sind nicht verwendbar, da ein Zeiger eine Farbe
  hat. Rohe Dateien verraten nicht, ob sie Multicolor sind: Ein solches Sprite
  sieht in der Vorschau falsch aus.

## Speichern und wählen

- Dem Zeiger einen **Namen** geben (höchstens 15 Buchstaben, Ziffern,
  Leerzeichen, - oder _, mit einem Buchstaben am Anfang) und auf **Auf dem
  Ultimate speichern** klicken. Bevor einer mit diesem Namen ersetzt wird,
  kommt eine Frage.
- In GeoUltra steht er unter Einstellungen > Aussehen > Zeiger, mit - und +
  hinter "Eigener". GeoUltra darf beim Speichern laufen: Es liest den Ordner
  bei jedem Klick dort.
- **Liste zeigen** liest die Namen vom Ultimate; **Öffnen** (oder ein
  Doppelklick), **Umbenennen...** und **Löschen...** gelten für den gewählten.
  Wird der Zeiger umbenannt oder gelöscht, den GeoUltra benutzt, dort in den
  Einstellungen einen anderen wählen.
- **Datei öffnen...** und **Datei speichern...** tun dasselbe auf dem PC. Die
  Dateien sind Text, wie die von `mkpointer` (Handbuch der Werkzeuge).
  Kommentare in einer selbst geschriebenen Datei gehen verloren, wenn der
  Companion sie speichert.

# Images

Der Reiter **Images** arbeitet mit GEOS-Images (D64, D71, D81 und DNP), ohne GEOS
zu starten. Er hat zwei Seiten. Jede zeigt einen Ordner des PCs, das Innere eines
Images oder einen Ordner des gewählten Ultimate; der Pfad der benutzten Seite
ist fett.

- **PC-Ordner...**, **Image öffnen...** und **Ultimate** wählen, was eine Seite
  zeigt; ein Doppelklick geht in einen Ordner oder ein Image, **Hoch** zurück.
- **Auf die andere Seite kopieren** kopiert die gewählten Dateien. Mehrere
  lassen sich mit Umschalt und Strg wählen. Auf die andere Seite ziehen geht
  auch.
- Ein Klick mit der **rechten Maustaste** auf eine Datei zeigt ein Menü mit dem,
  was mit ihr möglich ist.
- Ein Klick auf den Titel einer **Spalte** sortiert die Liste danach, ein zweiter
  Klick umgekehrt, ein dritter zeigt wieder die Reihenfolge auf der Diskette. Das
  ändert nur die Ansicht, nicht das Image.
- **Umbenennen...**, **Löschen...**, **Neuer Ordner...** (nur DNP) und
  **Rückgängig** ändern das Image, nicht die eigenen Dateien des PCs. **Neues
  Image...** erzeugt ein leeres.
- **Reihenfolge** ändert die Reihenfolge der Dateien im Image, wie GEOS sie
  zeigt: die gewählten Dateien einen Platz nach oben oder unten, ganz nach oben
  oder ans Ende, oder alle nach Name oder Art.
- **Große Icons** wechselt zwischen einer Liste und den GEOS-Icons der Dateien.
- Tasten: Eingabe öffnet, Rücktaste geht hoch, F2 benennt um, F5 kopiert, Entf
  löscht, Strg+Z macht rückgängig, Alt mit den Cursortasten verschiebt die
  gewählten Dateien nach oben oder unten.

Beim Programm ohne Python lassen sich Dateien auch aus der Dateiverwaltung des PCs
hereinziehen. Aus dem Quelltext braucht das `pip install tkinterdnd2`.

## Die Images sind sicher

Eine Änderung wird an einer Kopie gemacht, geprüft und erst dann geschrieben. Wenn
etwas nicht passt oder nicht gelingt, bleibt das Image, wie es war. Vor der
ersten Änderung nach dem Öffnen wird das Image daneben aufbewahrt, zum Beispiel
als `NAME.backup.d81`; beim nächsten Mal wird diese Kopie ersetzt.

Ein Image mit beschädigten Dateien oder einer falschen Belegungstabelle kann
gelesen, aber nicht geändert werden; die Zeile unter der Liste sagt, warum. In
GEOS bringt „Validate“ (Aufräumen) die Tabelle in Ordnung.

Kein Image hier öffnen, das gerade ein Emulator benutzt.

## Vom und zum PC kopieren

- Eine GEOS-Datei wird auf dem PC eine `.cvt`-Datei, mit allem, was dazugehört,
  und auf einem Image wieder eine GEOS-Datei. Andere Dateien werden unverändert
  kopiert, ihre Namen in Großbuchstaben und höchstens 16 Zeichen lang.
- Word-Dokumente (`.docx`), Markdown-Texte (`.md`) und Bilder können geoWrite- und
  geoPaint-Dokumente werden: Der Companion fragt. Aus dem Quelltext brauchen
  Bilder `pip install pillow`.
- Dateien vom Typ REL und die Partitionen eines 1581-Images werden gezeigt, aber
  nicht kopiert.

## Eine Datei ansehen

**Datei zeigen...** oder ein Doppelklick zeigt Icon, Klasse, Autor, Beschreibung und
Größe einer Datei und bei diesen Arten auch den Inhalt: geoWrite-Dokumente und
Text-Scraps als Text, geoPaint-Bilder, Foto-Scraps, Fotoalben und Zeichensätze.
**Vorige Datei** und **Nächste Datei** gehen durch den Ordner.

**Speichern als...**, auch direkt im Reiter und im Menü der rechten Maustaste,
speichert sie für andere Programme: ein geoWrite-Dokument als
PDF, Word, Markdown oder Text, ein geoPaint-Bild als PNG oder PDF, andere Bilder
als PNG.

## Images auf dem Ultimate

**Ultimate** zeigt den Speicher des im ersten Reiter gewählten Ultimate. Ganze
Images lassen sich dort in einen Ordner kopieren und alle Dateien von dort auf den
PC; was auf dem Stick ankommt, wird zurückgelesen und verglichen. Um ein Image
auf dem Stick zu ändern: auf den PC kopieren, ändern und zurückkopieren.

Ein Image, das schon da ist, wird nur nach einer Frage ersetzt, und nicht,
solange GeoUltra auf diesem Computer läuft: Es könnte das Image eingelegt haben
und beschädigen. Bei einem C128 lässt sich das nicht prüfen, dort also selbst
darauf achten.

# Wenn etwas nicht klappt

**„GeoUltra (oder GEOS) läuft auf ...“**: Es wurde nichts geändert. GeoUltra
verlassen, den Computer aus- und einschalten, erneut versuchen.

**„GeoUltra ist noch im Speicher von ...“** oder **„Es ließ sich nicht
prüfen, ...“**: Der Companion kann nicht sicher sein. Nur dann mit Ja
antworten, wenn GeoUltra sicher nicht läuft, zum Beispiel weil der
BASIC-Bildschirm zu sehen ist.

**Die Verbindung ist beim Kopieren abgebrochen**: Die alte Version ist noch
an ihrem Platz. Im Startordner können Dateien zurückbleiben, die auf `.part`
enden; die nächste Aktualisierung benutzt diese Namen wieder. Die
Aktualisierung erneut starten.

**„Der letzte Schritt, ..., wurde nicht fertig“**: Beide Versionen sind
vollständig auf dem Stick, aber `geoultra64.crt` kann fehlen. Die
Aktualisierung erneut starten, sobald der Ultimate antwortet. Oder von Hand
im Dateibrowser des Ultimate: `geoultra64.crt.part` in `geoultra64.crt`
umbenennen.

**Kein Ultimate gefunden oder keine Antwort**: Ist er eingeschaltet, und ist
der Webdienst in seinen Netzwerkeinstellungen eingeschaltet? Nach langer
Benutzung kann das Netzwerk des Ultimate hängen; ihn aus- und einschalten.
Die Suche deckt nur Netzwerke mit Adressen wie 192.168.1.x und bis zu 254
Geräten ab; in anderen **Hinzufügen...** benutzen.

**GeoUltra startet nach der Aktualisierung nicht normal**: beim Start CTRL
gedrückt halten (Benutzerhandbuch, „Aktualisieren einer früheren Version“).

**Hilfe > Info über GeoUltra Companion** zeigt die Version, den Build und
das System des PCs. **Kopieren** legt diese Zeilen für einen Fehlerbericht
in die Zwischenablage; Namen, Ordner oder Adressen des Benutzers stehen
nicht darin.

Probleme bitte als Issue auf GitHub melden
(github.com/xahmol/geoultra/issues), mit dem Text unter **Alle Meldungen**.

# Was der Companion aufbewahrt und sendet

- Seine Einstellungen stehen in `.geoultra-companion.json` im
  Benutzerordner des PCs: die Liste der Ultimates, die Sprache, die Ordner
  für Kopien und Ausdrucke, und für die Disk-Images der PC-Ordner jeder Seite
  und die Wahl der großen Icons. Keine Passwörter. Welche Ausdrucke geholt sind,
  steht daneben in `.geoultra-companion-prints.json`.
- Er nimmt Verbindung auf mit den Ultimates in der Liste, mit dem lokalen
  Netzwerk bei einem Klick auf **Suchen** und mit GitHub bei einem Klick auf
  **Nach Release suchen** oder beim Installieren von dort. Sind die
  **Webseiten für GUlliver** an, holt er auch die Seiten, Bilder und Dateien, die
  GUlliver verlangt, schickt die Suchwörter an die angekreuzten Dienste und
  schreibt die Adresse dieses PCs in den Ordner von GeoUltra auf dem gewählten
  Ultimate. Sonst nichts.
- Ein Download von GitHub wird mit der Größe und der Prüfsumme auf der
  Release-Seite verglichen. Aus einem Archiv werden nur die Dateien von
  GeoUltra benutzt, nachdem geprüft wurde, dass sie sind, was ihr Name sagt.
