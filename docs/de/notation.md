# Noten

[English](../notation.md) | Deutsch

Der Button *Noten* in der Kopfzeile zeigt deinen Song als Schlagzeugnoten, und zwar den ganzen Song auf
einem langen Blatt. Änderst du etwas im Raster, ändern sich die Noten sofort mit.

![Noten](../notation-de.png)

## Was zu sehen ist

- Über jedem Takt steht die Taktnummer, daneben kleiner die Nummer des Patterns (`P3`). Kommt ein Pattern
  mehrmals vor, ändern sich alle diese Takte gemeinsam.
- Die Taktart ergibt sich aus der Länge des Patterns: 16 Schritte zu 16teln sind 4/4, 12 sind 3/4, 14
  sind 7/8.
- Oben stehen Tempo, Raster und Anzahl der Takte. Hat ein Pattern ein eigenes Tempo, steht es neben der
  Patternnummer. Dort siehst du auch, wenn sich der Swing ändert.
- Beim Abspielen läuft eine Marke durch die Noten mit.

## Die Zeichen

Schläge, die gleichzeitig kommen, hängen an einem gemeinsamen Hals. Die Balken fassen jeweils eine
Zählzeit zusammen.

| Zeichen | Instrument |
|---|---|
| Kreuz über dem System | Hi-Hat |
| Kreuz im Kreis über dem System | offene Hi-Hat |
| Kreuz unter dem System | Hi-Hat-Pedal |
| Kreuz auf der obersten Linie | Ride |
| Raute auf der obersten Linie | Ride Bell |
| fettes Kreuz auf kurzer Linie über dem System | Crash |
| fettes Kreuz auf der obersten Linie | Ride Crash (das Ride wie ein Crash angeschlagen) |
| Kreuz im dritten Zwischenraum | Side Stick |
| Kopf im dritten Zwischenraum | Snare |
| Kopf im untersten Zwischenraum | Bassdrum |
| Kopf im obersten Zwischenraum, auf der vierten Linie, im zweiten Zwischenraum | Tom 1, Tom 2, Floor Tom |

| Zeichen | Bedeutung |
|---|---|
| `>` über der Note | Akzent |
| Kopf in Klammern | Ghost Note |
| kleine durchgestrichene Note vor der Note | Flam |
| zwei kleine Noten vor der Note | Drag |
| `z` am Hals | Buzz-Roll |
| zwei Noten halber Länge | Doppelschlag |
| `50%`, `1:4` unter dem Balken | Bedingung der Note |
| `3` oder `6` unter dem Balken | Triole, Sextole |

Spielen Hi-Hat oder Ride einfach auf jeder Zählzeit lauter als dazwischen, lässt das Programm diese
Akzentzeichen weg, damit das Blatt lesbar bleibt. Alle anderen Akzente siehst du.

## Taiko

Mit dem ersten Menü im Fenster stellst du um, ob der Song für *Schlagzeug* oder für *Taiko* ist. Ein
Taiko-Song erscheint als Partitur mit einer Zeile pro Trommel, über den Noten stehen die gesprochenen
Silben. Mehr dazu, auch wie du ein Stück als Silben eintippst, steht auf der Seite [Taiko](taiko.md).

## Bedienung

| Aktion | Wirkung |
|---|---|
| *Play*, Leertaste | Song abspielen, ab dem gewählten Takt oder von vorn |
| *Tempo* | Tempo zum Üben, 50 bis 150 %. Der Song selbst und die Exporte ändern sich dadurch nicht |
| *Schlagzeug / Taiko* | zwischen Schlagzeugnoten und Taiko-Partitur umschalten |
| *Hi-Hat/Ride* | Betonung von Hi-Hat und Ride in allen Patterns: *Downbeat betont*, *Upbeat betont* oder *gleich laut*. Ghost Notes bleiben erhalten. Das ändert den Song selbst; mit Strg+Z im Hauptfenster machst du es rückgängig |
| Klick auf einen Takt | Takt auswählen. *Play* beginnt dann dort. Läuft der Song gerade, springt er an diese Stelle |
| Doppelklick, oder Enter bei gewähltem Takt | das Pattern im Hauptfenster bearbeiten |
| Rechtsklick auf eine Zeile (nur Taiko) | einen Ruf einfügen (*Su*, *Hey*, *Tscha*, *Klack* ...) |
| Klick auf den gewählten Takt, Esc | Auswahl aufheben |
| Mausrad, Bild auf / ab, Pos1, Ende | scrollen |
| *Größe* | Größe der Noten ändern |
| *Mitlaufen* | das Blatt beim Abspielen mitlaufen lassen |
| *Video*, *MusicXML*, *Drucken* | Noten speichern oder drucken, siehe unten |

## Drucken

*Drucken* speichert die Noten als `<Songname>.pdf` im Export-Ordner und öffnet die Datei in deinem
PDF-Programm. Von dort druckst du sie aus. Die Noten sind schwarz auf weiß und so groß wie im Fenster
eingestellt. Das Papierformat ist A4. Brauchst du US Letter, trage `notation_paper = "letter"` in die
Einstellungsdatei ein.

Aus einem Skript (`sp` ist der Linienabstand in Punkt):

```julia
using DrumMachine
export_notation_pdf("groove.pdf", preset("Funk: Ghost Notes"); paper = :a4, sp = 5.5)
```

## Video

*Video* speichert die Noten als `<Songname>.mp4` im Export-Ordner, mit laufender Marke und Ton.
Einzähler, Wiederholungen und Klick übernimmt es aus dem Hauptfenster. Das Video hat 1280×720 Pixel und
30 Bilder pro Sekunde (H.264 mit AAC) und läuft auch auf dem Handy. Für einen Song von 3:40 Minuten
braucht das Programm etwa 40 Sekunden, die Datei wird rund 18 MB groß. In der Zwischenzeit kannst du
weiterarbeiten.

Aus einem Skript (geht nur mit Bildschirm; mit `size`, `fps` und dem Linienabstand `sp` in Pixeln stellst
du das Bild ein):

```julia
using DrumMachine
notation_video("my song.mp4", load_song("my song.toml"), first(available_kits()); sp = 12)
```

## MusicXML lesen

MusicXML ist das Austauschformat der Notenprogramme (MuseScore, Sibelius, Dorico, Guitar Pro). Mit
*Import …* im Hauptfenster liest du die Schlagzeugstimme aus `.musicxml`-, `.xml`- und `.mxl`-Dateien
ein, auch aus mehreren auf einmal. Mit Strg+V geht das auch aus der Zwischenablage. Jede Datei wird ein
eigener Song. Was sich nicht übernehmen ließ, steht in der Statuszeile.

| In den Noten | Im Song |
|---|---|
| Takt | ein Pattern. Gleiche Takte benutzen dasselbe |
| Wiederholungen, Voltenklammern, D.C., D.S., Fine, Coda, Faulenzer | werden in der Kette ausgeschrieben |
| Instrument der Note | Spur, erkannt an MIDI-Nummer, Name oder Platz im System |
| Akzent, Notenkopf in Klammern | Akzent, Ghost Note |
| eine oder zwei kleine Noten vor der Note | Flam, Drag |
| Buzz-Zeichen (`z`) oder drei Striche am Hals | Buzz-Roll |
| ein oder zwei Striche am Hals | die Note in 8teln oder 16teln gespielt |
| Taktart | Anzahl der Schritte |
| Tempoangabe am Taktanfang | Tempo des Songs. Ändert es sich später, bekommt das Pattern ein eigenes Tempo |

Nicht alles lässt sich übernehmen:

- Ein Song hat nur ein Raster. Mischt ein Stück 16tel und Triolen, werden die Noten, die nicht
  hineinpassen, auf den nächsten Schritt verschoben.
- Sehr lange Takte mit mehr als 32 Schritten verteilt das Programm auf mehrere Patterns.
- Instrumente, für die es keine Spur gibt (Cowbell, Tamburin), fallen weg. China und Splash landen auf
  dem Crash.
- Das Programm liest nur die Stimme mit den meisten Schlagzeugnoten. Dynamikzeichen (*p*, *f*) und
  Tempowechsel mitten im Takt übernimmt es nicht.

## MusicXML schreiben

*MusicXML* im Notenfenster speichert den Song als `<Songname>.musicxml` im Export-Ordner, mit Akzenten,
Ghost Notes, Verzierungen, Triolen, Taktarten und Tempowechseln. Einzähler, Wiederholungen der Kette,
Bedingungen und Klangeinstellungen stehen nicht in der Datei, bei Taiko-Songs fehlen auch die Silben.

```julia
using DrumMachine
song, notes = import_musicxml("score.mxl")
export_musicxml("groove.musicxml", preset("Funk: Ghost Notes"))
```
