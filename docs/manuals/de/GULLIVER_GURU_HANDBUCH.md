---
title: GUlliver-GUru-Handbuch
subtitle: "Das Web, Gopher und Mailboxen auf GeoUltra. Beta"
---

*Diese Übersetzung des englischen Handbuchs (GULLIVER_GURU_MANUAL) wurde mit KI (Claude) erstellt; maßgeblich ist das englische. Korrekturen sind willkommen.*

<!-- toc -->
<ul>
<li><a href="#was-sie-sind">Was sie sind</a>
</li>
<li><a href="#installation">Installation</a>
</li>
<li><a href="#gulliver">GUlliver</a>
<ul>
<li><a href="#welche-seiten-kommen">Welche Seiten kommen</a></li>
<li><a href="#favoriten">Favoriten</a></li>
<li><a href="#die-rechte-maustaste">Die rechte Maustaste</a></li>
<li><a href="#kopieren-und-speichern">Kopieren und speichern</a></li>
</ul></li>
<li><a href="#guru">GUru</a>
<ul>
<li><a href="#in-einer-mailbox">In einer Mailbox</a></li>
<li><a href="#dateien-aus-einer-mailbox">Dateien aus einer Mailbox</a></li>
</ul></li>
<li><a href="#wenn-etwas-nicht-klappt">Wenn etwas nicht klappt</a>
</li>
<li><a href="#einsatz-von-ki">Einsatz von KI</a>
</li>
</ul>
<!-- /toc -->

# Was sie sind

**GUlliver** ist ein Browser für das Web und Gopher. **GUru** ist ein Terminal
für Mailboxen (BBS), die über das Internet zu erreichen sind. Beide laufen auf
GeoUltra und auf GeoUltra128, dort auf beiden Bildschirmen, und benutzen die
Netzwerkverbindung des Ultimate. Ihre Menüs und Texte sind englisch; dieses
Handbuch nennt sie so, wie sie auf dem Bildschirm stehen.

Beide sind neu und wurden auf wenigen Geräten getestet. Von allem, was wichtig
ist, bitte Kopien behalten, und was nicht klappt, auf
[GitHub](https://github.com/xahmol/geoultra/issues) melden.

# Installation

Gebraucht wird GeoUltra mit einem Ultimate, das eine Netzwerkverbindung hat (ein
Kabel, oder WLAN, wo das Ultimate es hat). Ob es eine Adresse hat, zeigt der
Befehl `ifconfig` in gush.

1. `NETWORK.DNP` aus dem Ordner `network` des Downloads in den Ordner
   `GEOULTRA/apps` auf dem USB-Stick oder der SD-Karte des Ultimate kopieren (auf
   einem C128 `GEOULTRA128/apps`). Den Ordner `apps` anlegen, wenn es ihn nicht gibt.
2. Den Desktop neu starten (*geos*, *GeoUltra*, *Neustart*). Die Seitenleiste hat
   jetzt unter den Laufwerken eine Zeile **Programme**; über das Menü für die Orte
   geht es auch, ebenso mit zwei Fenstern.
3. Die Zeile anklicken: Die Programme erscheinen. **GUlliver** oder **GUru** öffnen.

Das Image muss nicht eingebunden werden, und kein Laufwerk muss frei sein. Es wird
nur gelesen, und nur, während ein Programm startet. Mit einem einzigen Image in
`apps` zeigt der Klick gleich dessen Programme; mit mehreren kommt zuerst der Ordner.

Das Image lässt sich auch wie jedes andere auf einem Laufwerk einbinden, und die
Programme lassen sich von dort starten oder kopieren. Dann beide zusammen lassen:
GUlliver startet GUru für eine Mailbox und findet es nur am selben Ort.

Zum Aktualisieren das Image ersetzen. Favoriten und Einstellungen sind nicht darin:
Sie stehen im Ordner `data` im Ordner von GeoUltra auf dem Stick oder der Karte.

# GUlliver

![Die Startseite von GUlliver.](../../images/gulliver-start.png)

*Die Startseite von GUlliver.*

Die Startseite hat eine Suche, einige Ziele, die ohne PC gehen, und bis zu sechs
der eigenen Favoriten. **Change this page** an ihrem Ende listet ihre Links auf: Sie
lassen sich ändern, nach oben oder unten schieben, entfernen und ergänzen, oder die
ursprünglichen kommen zurück. Ein Klick auf einen unterstrichenen Text öffnet ihn.
Die Knöpfe unter dem Menü sind: zurück, vorwärts, neu laden und die Startseite. Ein
Klick auf die Adresse, oder C= O, fragt nach einer anderen.

| Taste | |
| --- | --- |
| Cursor auf, ab | eine Zeile; das Mausrad bewegt drei |
| Leertaste, Cursor rechts | eine Seite nach unten |
| Cursor links | eine Seite nach oben |
| HOME | der Anfang |
| Pfeil links | zurück |
| RUN/STOP | bricht eine Seite ab, die gerade kommt |
| C= O | eine Adresse |
| C= S | eine Suche |
| C= R | neu laden |
| C= B, C= F | zurück, vorwärts |
| C= H | die Startseite |
| C= D | diese Seite zu den Favoriten |
| C= L | alle Favoriten zeigen |
| C= A | die ganze Seite auswählen |
| C= C | kopieren |
| C= W | die Seite für geoWrite speichern |
| C= Q | beenden |

## Welche Seiten kommen

Adressen mit `https://` kann das Ultimate nicht selbst öffnen, und die meisten
Websites haben keine anderen. Sie laufen über einen Helfer:

- **GeoUltra Companion** auf dem PC. Auf der Registerkarte **Ultimates** das eigene
  Ultimate in der Liste wählen und **Webseiten für GUlliver** einschalten. GUlliver
  findet den Companion dann von selbst, solange er läuft. Bilder brauchen ihn, und
  er lässt wählen, wen eine Suche fragt. Mehr steht im Handbuch des Companion, auch
  was zu tun ist, wenn die Firewall des PCs ihn sperrt.
- **FrogFind**, ohne den Companion: ein kostenloser Dienst im Internet, der oft
  nicht erreichbar ist. Bilder kommen darüber nicht. C= S sucht dann mit FrogFind;
  auf der Startseite stehen auch BoingSearch und Wiby, die keinen PC brauchen.

geos > gateway stellt eine eigene Adresse ein; leer bedeutet automatisch.

Eine Seite erscheint als Text, Überschriften, Listen, Links und Bilder in Schwarz
und Weiß. Aus einer Tabelle wird eine Zeile je Tabellenzeile. Was nicht geht:
Formulare, Anmeldungen, Seiten, die ein Programm im Browser erzeugt (YouTube, Google
Maps), und Websites, die zuerst prüfen, ob man ein Roboter ist.

Seiten mit einfachem `http://` und Gopher brauchen keinen Helfer.

**Bilder** sind Links in eckigen Klammern, `[A cat]`. Ein Klick lädt eines.
page > always show pictures lädt sie mit jeder Seite.

## Favoriten

C= D nimmt die gezeigte Seite auf. **favourites > show all** listet sie auf; **edit**
hinter jedem ändert Namen, Adresse und Gruppe, setzt ihn auf die Startseite oder
nimmt ihn dort weg, oder entfernt ihn. Eine Adresse mit mehr als 60 Zeichen lässt
sich dort nicht ändern. Eine Gruppe ist ein Ordner in der Liste. Auch Mailboxen
können Favoriten sein: GUru hat dieselbe Liste.

Die Liste ist ein Adressbuch. Beim ersten Start enthält es öffentliche Mailboxen in
drei Gruppen; gab es schon Favoriten, bleiben sie, wie sie sind. **Address books** am
Ende der Liste zeigt die anderen vorhandenen: Ein Klick benutzt das gewählte, auch in
GUru. Ein neues ist leer oder enthält unsere Mailboxen. Sie liegen in
`data/shared/books` im Ordner von GeoUltra. **remove** hinter einem Adressbuch (in GUru
D) löscht es nach einer Rückfrage, samt Datei. Um das benutzte zu entfernen, zuerst zu
einem anderen wechseln.

## Die rechte Maustaste

Ein Klick mit der rechten Taste, oder C= und ein Klick, öffnet ein kleines Menü für
das, was unter dem Zeiger liegt: einen Link, ein Bild, die Adresse oder die Seite.
Dort lässt sich eine Adresse kopieren, das Ziel eines Links speichern oder ein Bild
für geoPaint sichern.

## Kopieren und speichern

- **Kopieren:** mit gedrückter Taste über den Text ziehen, oder C= A für alles, dann
  C= C. Ein Klick auf ein Bild wählt es aus. In geoWrite oder geoPaint einfügen.
  geoWrite bemerkt neuen Text in der Zwischenablage nur beim Start oder nach einem
  Hilfsmittel.
- **Für geoWrite speichern** (C= W): die Seite als Dokument, mit den Bildern, die
  geladen sind, höchstens 61 Seiten.
- **Downloads:** Ein Link auf eine Datei fragt, wohin sie gespeichert werden soll.

![Die Box, die nach dem Ort fragt.](../../images/gulliver-save.png)

*Die Box, die nach dem Ort fragt.*

Die Knöpfe oben sind die Laufwerke sowie die Sticks und die Karte des Ultimate. Ein
Klick auf einen Ordner öffnet ihn, `..` führt zurück. Gibt es schon eine Datei mit
diesem Namen, fragt die Box, ob sie ersetzt werden soll. Ein GEOS-Programm (`.cvt`),
das auf einem Laufwerk gespeichert wird, wird zu einer GEOS-Datei. Nach einem
Disk-Image, das auf einem Stick oder der Karte gespeichert wurde, bietet GUlliver an,
es einzubinden, wenn ein Laufwerk frei ist.

# GUru

![Die Liste der Mailboxen in GUru.](../../images/guru-list.png)

*Die Liste der Mailboxen in GUru.*

Die erste Mailbox ist unsere eigene, die anderen sind die aus dem Adressbuch. Ein
Klick oder die Ziffer davor ruft sie an. Eine Gruppe ist ein Ordner: Ein Klick öffnet
ihn, DEL führt zurück. Die Mailboxen im ersten Adressbuch werden privat betrieben: Die
eine oder andere kann besetzt oder verschwunden sein. Mit den Cursortasten oder dem
Mausrad wird eine markiert; RETURN ruft sie an. Bei mehr als neun sagt die Zeile unter
der Liste, welche Seite zu sehen ist („Page 1 of 3“): Cursor links und rechts blättern,
ein Klick auf diese Zeile führt zur nächsten.

| Taste | |
| --- | --- |
| C | ruft eine andere Adresse an, etwa `bbs.example.com:6400`; ohne Zahl hinter dem Doppelpunkt ist es 23 |
| N | eine neue Mailbox für die Liste |
| E | ändert die markierte |
| D | entfernt sie, nach einer Rückfrage |
| + und - | schiebt sie nach oben oder unten |
| B | die Adressbücher: ein anderes, ein neues, oder eines entfernen |
| Q | beendet; zurück zu GUlliver, wenn GUru von dort gestartet wurde |

**E** zeigt Namen, Adresse, Gruppe (den Ordner) und Typ der Mailbox. Ein Buchstabe ändert jeweils eines davon:

| Typ | Wofür |
| --- | --- |
| PETSCII or ANSI by itself | die meisten Mailboxen |
| ANSI from the start | eine ANSI-Mailbox, die nicht als solche erkannt wird |
| PETSCII, 80 columns | eine Mailbox, die 80 Zeichen sendet; zu sehen sind sie nur auf dem 80-Zeichen-Bildschirm des C128 |

Auch ein Link auf eine Mailbox in GUlliver startet GUru; nach dem Auflegen geht es auf
Wunsch zurück zu dieser Seite.

## In einer Mailbox

Eine Mailbox bekommt den ganzen Bildschirm. **RUN/STOP**, oder der Zeiger am oberen
Rand, öffnet das Menü:

| board > | |
| --- | --- |
| keep this board | nimmt sie in die Favoriten auf |
| call another address | ruft eine andere Adresse an |
| hang up, to the list | legt auf und geht zur Liste |
| copy the screen | der Text des Bildschirms in die Zwischenablage |
| paste the text | sendet den Text aus der Zwischenablage, als wäre er getippt, höchstens 4 KB; RUN/STOP bricht ab |
| look back | was schon durchgelaufen ist, siehe unten |
| save the session | der Text seit dem Anruf (die letzten 64 KB) als Textdatei |
| receive with XMODEM | eine Datei, siehe unten |
| receive with Punter | eine Datei, siehe unten |
| send RUN/STOP | die Taste selbst, für Mailboxen, die sie benutzen |
| this board in ANSI | der Zeichensatz des PCs, oder wieder PETSCII |
| boards in 80 columns | für PETSCII-Mailboxen mit 80 Zeichen; nur auf dem 80-Zeichen-Bildschirm |

**PETSCII und ANSI:** PETSCII-Mailboxen sehen aus wie auf einem Commodore. Eine
ANSI-Mailbox wird meist von selbst erkannt und mit 80 Zeichen gezeigt, auf dem
40-Zeichen-Bildschirm in schmalen Buchstaben.

**Zurückblättern (look back):** das Mausrad nach oben drehen, oder das Menü benutzen.
Die Cursortasten und das Rad gehen durch den Text, HOME und CLR an Anfang und Ende.
RUN/STOP oder ein Klick zeigt die Mailbox wieder; sie wartet so lange. Der Text hat
keine Farben.

**Die rechte Maustaste** öffnet ein kleines Menü für das, was unter dem Zeiger liegt:
eine Mailbox in der Liste, den Bildschirm einer Mailbox, oder eine Webadresse darauf,
die sich kopieren oder in GUlliver öffnen lässt. Beim Öffnen wird aufgelegt. Die
Adresse wird auch ohne `http://` davor erkannt, etwa `example.com/files`.

**Die Tastatur** ist wie auf einem C64 in Kleinschrift: C= und ein Buchstabe ergibt
die Grafikzeichen, C= und eine Ziffer eine Farbe. In ANSI ist C= die Control-Taste, und
die Taste Pfeil links ist ESC (die ESC-Taste des C128 geht auch).

## Dateien aus einer Mailbox

1. In der Mailbox die Datei wählen, und als Protokoll XMODEM oder Punter. Viele
   PETSCII-Mailboxen haben Punter, die meisten anderen XMODEM. YMODEM, ZMODEM und
   Multi-Punter gibt es nicht.
2. Wenn die Mailbox sagt, dass sie wartet, das Menü öffnen und **receive with
   XMODEM** oder **receive with Punter** wählen.
3. Den Ort wählen und den Namen eingeben. Die oberste Zeile zeigt, wie viel schon da
   ist. RUN/STOP bricht ab.

Eine Datei, die nicht vollständig ankommt, wird gelöscht. Mit XMODEM kann eine Datei
länger werden, als sie war, um bis zu 127 Byte, oder 1023, wenn die Mailbox Blöcke von
1 KB sendet; Programmen und Disk-Images macht das nichts. Nach einem Abbruch mit Punter
braucht die Mailbox einige Sekunden, bis es weitergeht.

Senden kann GUru Dateien noch nicht.

# Wenn etwas nicht klappt

- **„This page did not come“:** die Adresse und die Netzwerkverbindung des Ultimate
  prüfen.
- **„The gateway does not answer“:** Läuft der Companion, und ist der Schalter an?
  Lässt die Firewall des PCs ihn antworten? Ist der PC im selben Netzwerk, nicht in
  einem Gastnetz?
- **Eine Mailbox zeigt falsche Zeichen:** board > this board in ANSI versuchen, oder
  die Bildschirmauswahl der Mailbox beim Anmelden.
- **Eine Datei mit Punter oder XMODEM beginnt nicht:** Die Mailbox muss zuerst darauf
  warten, und das Protokoll muss auf beiden Seiten dasselbe sein.

# Einsatz von KI

GUlliver, GUru und dieses Handbuch entstanden mit Claude (Anthropic), wie ganz
GeoUltra; mehr dazu steht im README.
