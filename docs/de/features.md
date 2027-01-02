# Funktionen

[English](../../FEATURES.md) | Deutsch

Hier siehst du auf einen Blick, was DrumMachine.jl kann. Mehr dazu steht jeweils auf den verlinkten
Seiten.

![Hauptfenster](../screenshot-de.png)

## Patterns und Songs

- **Raster:** Du arbeitest in 16teln, 8teln, 32teln oder Triolen. Ein Pattern hat 1 bis 32 Schritte, damit
  sind auch ungerade Takte möglich.
- **Dynamik:** Jede Note kann leise (Ghost Note), normal oder betont sein.
- **Verzierungen:** Es gibt Flam, Drag, Doppelschlag und Buzz-Roll.
- **Swing und Human:** Der Swing lässt sich stufenlos einstellen. *Human* sorgt für kleine Ungenauigkeiten,
  damit der Groove nicht nach Maschine klingt.
- **Abwechslung:** Einzelne Noten können zufällig oder nur bei jeder 2., 3. oder 4. Wiederholung erklingen.
- **Songs:** Ein Song besteht aus bis zu 96 Patterns in beliebiger Reihenfolge. Jedes kann sein eigenes
  Tempo und seinen eigenen Swing haben.
- **Bearbeiten:** Du kannst Schritte rückgängig machen, Patterns zwischen Songs kopieren und dir Fills und
  Variationen vorschlagen lassen.
- **Zum Loslegen:** 55 fertige Grooves und mehrere Beispiel-Songs sind dabei.

Mehr: [Handbuch](guide.md), [Song-Format](song-format.md)

## Klang

- **Kits:** BlackPearl, 808, 909 und ein Taiko-Kit sind von Anfang an dabei. Viele weitere Kits kannst du im
  Kit-Menü herunterladen.
- **13 Spuren:** Für jede Spur stellst du Lautstärke, Tonhöhe, Timing, EQ und Chorus oder Flanger ein.
- **Effekte für alles:** Raum, Saal, Echo, Drive und Lo-Fi. Ein Limiter verhindert, dass es übersteuert.

Mehr: [Kits und Lizenzen](kits.md)

## Noten

![Notenfenster](../notation-de.png)

- **Mitlesen:** Das Programm zeigt deinen Song als Schlagzeugnoten. Beim Abspielen siehst du immer, wo du
  gerade bist.
- **Springen:** Ein Klick auf einen Takt startet den Song dort. Ein Doppelklick öffnet den Takt zum
  Bearbeiten.
- **Üben:** Du kannst das Tempo zum Üben verringern oder erhöhen, ohne den Song zu ändern.
- **Weitergeben:** Die Noten kannst du drucken, als PDF oder MusicXML speichern oder als Video mit Ton
  verschicken.

Mehr: [Noten](notation.md)

## Taiko

![Taiko-Partitur](../notation-taiko-de.png)

- **Partitur:** Jede Trommel hat ihre eigene Zeile, und über den Noten stehen die gesprochenen Silben.
- **Silben eintippen:** Du schreibst einfach `Don doko Don ka`, und das Programm macht daraus einen Song.
- **Rufe:** Auch die Rufe der Spieler lassen sich eintragen und sind beim Abspielen zu hören.

Mehr: [Taiko](taiko.md)

## Üben

- **Mitspielen:** Lass ein einzelnes Pattern in Schleife laufen oder den ganzen Song, auf Wunsch mit
  Einzähler und Klick.
- **Metronom:** Es kennt viele Taktarten und Klänge. Zwei Trainer helfen dir, das Tempo zu halten und
  schneller zu werden.

Mehr: [Metronom](metronome.md)

## E-Drum und MIDI

- **Aufnehmen:** Was du auf dem E-Drum spielst, wird Takt für Takt zu einem neuen Song. Das Programm ist auf
  das Roland TD-27 abgestimmt, andere Module funktionieren meist auch.
- **Einmessen:** Du spielst kurz zu einem Groove mit, und das Programm lernt, was bei dir leise und laut ist.
- **Abspielen:** Umgekehrt kann auch dein Modul die Patterns mit seinen eigenen Klängen spielen.

Mehr: [MIDI](midi.md), [TD-27 einstellen](td27.md)

## Import und Export

- **Importieren** kannst du MusicXML (zum Beispiel aus MuseScore), Drum-JSON von OneMotion, Links von
  musicca.com und Taiko-Silben.
- **Exportieren** kannst du WAV, MIDI, MusicXML, PDF und MP4-Video. Für Drum-Module gibt es WAV-Dateien, die
  sich ohne Lücke wiederholen.
- **Song-Dateien** sind einfache Textdateien, die du auch von Hand bearbeiten kannst.
- **Für Programmierer:** Songs lassen sich auch mit Julia-Code erstellen und exportieren.

Mehr: [Song-Format](song-format.md), [Julia-API](https://welthulk.github.io/DrumMachine.jl/dev/api/) (englisch)

## WAV-Editor

Mit dem WAV-Editor schneidest du Aufnahmen zurecht, änderst Lautstärke und Klang, fügst Effekte hinzu oder
setzt einen Einzähler davor. Er kann auch das Tempo einer Aufnahme erkennen.

Mehr: [WAV-Editor](wav-editor.md)

## Auf der Bühne

Der Setup-Player spielt deine Songs in einer festen Reihenfolge ab, entweder auf Klick oder automatisch mit
Pausen und Countdown. Klick und Beeps kannst du dir allein auf den Kopfhörer legen, damit das Publikum nur
die Musik hört.

Mehr: [Setup-Player](player.md)

## Das Programm selbst

- **Sprache:** Oberfläche, Hilfe und Dokumentation gibt es auf Deutsch und Englisch.
- **Systeme:** Entwickelt wird unter Linux, das Programm läuft aber auch unter Windows
  ([Plattformen](platforms.md)).
- **Gegen Knackser:** Puffer und Priorität lassen sich einstellen, wenn der Ton knackt.
- **Bequem:** Es gibt ein Startsymbol und einen Update-Button, und beim nächsten Start machst du dort weiter,
  wo du aufgehört hast.

Mehr: [Handbuch](guide.md), [Changelog](../../CHANGELOG.md) (englisch)
