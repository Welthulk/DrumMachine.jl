# MIDI

[English](../midi.md) | Deutsch

Du kannst dein Spiel auf dem E-Drum aufnehmen, deine Patterns vom Modul spielen lassen und Songs als
MIDI-Datei exportieren. Das Modul schließt du per USB an, ein MIDI-Interface brauchst du nicht. Alles ist
auf das Roland TD-27 abgestimmt ([Einstellungen am Modul](td27.md)). Andere Module funktionieren mit
General-MIDI-Noten oder einer eigenen Notentabelle. Unter Windows ist MIDI noch nicht getestet.

## Anschließen

1. Verbinde das Modul per USB-Kabel mit dem Rechner. Unter Linux stellst du das TD-27 vorher auf den
   USB-Treibermodus GENERIC und schaltest es einmal aus und wieder ein.
2. Wähle es oben im Menü *MIDI* aus. Das Programm merkt sich die Auswahl.
3. Schlage ein Pad an. In der Statuszeile siehst du Spur, Notennummer und Anschlagstärke.

War das Modul zwischendurch aus oder nicht angeschlossen, drücke *↻*. Das Programm sucht dann neu und
liest auch die MIDI-Einstellungen neu ein.

## Aufnehmen

1. Drücke *● Aufnahme*. Im Fenster stellst du Tempo, Raster, Taktlänge (2/4 bis 7/4) und die Länge der
   Aufnahme ein: frei oder 2 bis 32 Takte.
2. Drücke *Start*. Der Klick läuft los, die Aufnahme beginnt aber erst mit deinem ersten Schlag. Du hast
   also Zeit, dich ans Schlagzeug zu setzen.
3. Spiele. Das Fenster zeigt groß an, in welchem Takt du bist.
4. Eine freie Aufnahme endet, wenn du 8 Sekunden nicht spielst. Mit *Stop* oder der Leertaste beendest du
   sie sofort.
5. Die Aufnahme ist jetzt als neuer Song geladen. Gefällt sie dir, drücke *Speichern*. Mit *Rückgängig*
   im Ergebnisfenster bekommst du deinen vorherigen Song zurück (er liegt auch in
   `~/.local/state/DrumMachine/vor_aufnahme.toml`).

So macht das Programm aus deinen Schlägen einen Song:

- Jeder Schlag wird auf den nächstliegenden Schritt gesetzt, Swing wird nicht erkannt. Ein Schlag kurz
  vor dem Taktstrich zählt zur Eins des nächsten Takts.
- Gleiche Takte teilen sich ein Pattern. Mehr als 24 verschiedene Patterns legt die Aufnahme nicht an;
  für weitere Takte nimmt sie das ähnlichste.
- Leise Schläge (Anschlagstärke unter 45) werden Ghost Notes, laute (ab 105) Akzente. Die Grenzen kannst
  du mit `midi_ghost` und `midi_accent` ändern.
- In der Statuszeile siehst du bei jedem Schlag, ob du zu früh oder zu spät warst, zum Beispiel `+12 ms`.

Mit *Mithören* spielt DrumMachine zu jedem Schlag den Klang des Kits. Der kommt etwas verspätet. Höre
beim Spielen deshalb besser auf das Modul.

## Einmessen

Jedes Pad reagiert anders, und jeder spielt anders. Beim *Einmessen* lernt das Programm, was bei dir
leise, normal und laut ist:

1. Wähle den MIDI-Eingang und drücke *Einmessen*. Dieser Groove läuft mit 80 BPM:

   ```
            1 e + a 2 e + a 3 e + a 4 e + a
   HiHat    X . x . X . x . X . x . X . x .
   Snare    . . . . x . o . . . . . x . o .
   Kick     x . . . . . . . x . . . . . . .
   ```

2. Spiele mit, laut und leise wie notiert. Die ersten 8 Takte zählen noch nicht, sie sind zum Warmwerden.
3. Höre auf zu spielen. Nach 6 Sekunden endet die Messung, und dein Song ist wieder da.
4. Im Ergebnisfenster siehst du deine Schläge, die alten und neuen Grenzen und dein Timing. Mit
   *Übernehmen* speicherst du die neuen Werte, mit *Verwerfen* bleibt alles beim Alten.

Toms und Becken kommen in dem Groove nicht vor. Ihre Werte kannst du bei Bedarf selbst unter
`[midi_levels]` eintragen. Änderst du am Modul die Trigger-Einstellungen, miss am besten neu ein.

## Notentabelle

Diese Noten sendet das TD-27 ab Werk, und auf diesen Spuren landen sie:

| Pad | Noten | Spur |
|---|---|---|
| Kick | 36 | Kick |
| Snare Fell, Rand | 38, 40 | Snare |
| Snare Cross Stick | 37 | Side Stick |
| Tom 1 Fell, Rand | 48, 50 | Tom 1 |
| Tom 2 Fell, Rand | 45, 47 | Tom 2 |
| Tom 3 Fell, Rand | 43, 58 | Floor Tom |
| Hi-Hat offen, Fläche, Kante | 46, 26 | HH offen |
| Hi-Hat geschlossen, Fläche, Kante | 42, 22 | HiHat |
| Hi-Hat-Pedal | 44 | HH Pedal |
| Crash 1 Fläche, Kante | 49, 55 | Crash |
| Crash 2 Fläche, Kante | 57, 52 | Crash |
| Ride Fläche | 51 | Ride |
| Ride Kante | 59 | Ride Crash |
| Ride Bell | 53 | Ride Bell |

Für andere Module kennt das Programm auch 35 (Kick), 39 (Snare) und 41 (Floor Tom). Eigene Zuordnungen
trägst du unter `[midi_map]` ein, mit den Spurnamen `Kick`, `Snare`, `Rim`, `HiHat`, `HHOpen`, `HHPedal`,
`Tom`, `Tom2`, `FloorTom`, `Ride`, `RideBell`, `Crash`, `RideCrash`,
oder `"off"`, um eine Note zu ignorieren.

## Einstellungen

Die Einstellungen stehen in `~/.config/DrumMachine/settings.toml`. Änderst du dort etwas, drücke danach
*↻* oder starte das Programm neu:

```toml
midi_device = "TD-27 MIDI 1"     # MIDI-Eingang, vom Menü gesetzt
midi_ghost = 45                  # Anschlagstärke darunter: Ghost Note
midi_accent = 105                # Anschlagstärke ab hier: Akzent
midi_offset_ms = 0               # Timing-Korrektur in ms, positiv = Schläge zählen früher
midi_out_device = "TD-27 MIDI 1" # MIDI-Ausgang, vom Menü Ausgang gesetzt
midi_out_level = 100             # Anschlagstärke der gesendeten Noten in %
midi_out_mode = "notes"          # "notes": Noten und Clock, "clock": nur Clock
midi_out_kit = 0                 # Kit des Moduls (1 bis 128), 0 = keins

[midi_levels]                    # pro Spur: [Ghost unter, Akzent ab]; vom Einmessen gesetzt
HiHat = [36, 66]

[midi_map]
"40" = "Rim"                     # Snare-Rand als Side Stick
"60" = "Crash"                   # ein zusätzliches Pad auf Note 60
"26" = "off"                     # Kante der offenen Hi-Hat ignorieren
```

Achte darauf, dass alles mit `midi_` am Anfang vor den Abschnitten in eckigen Klammern steht.

**Timing:** Die Verzögerung durch den Audio-Puffer rechnet DrumMachine schon heraus. Liegen deine Schläge
trotzdem immer gleich viel zu spät oder zu früh, hilft das *Einmessen*. Du kannst den Wert auch selbst
eintragen: Zeigt die Statuszeile meist etwa `+15 ms`, setze `midi_offset_ms = 15`.

## Über das Modul spielen

Wähle unter *Ausgang* dein Modul. Bei *Play* spielt dann das Modul dein Pattern oder deinen Song mit
seinen eigenen Klängen. Einzähler und Klick kommen weiterhin aus dem Rechner.

- Mit *Pegel* (10 bis 100 %) machst du die Wiedergabe leiser, damit du dich selbst besser hörst.
- Mit *Kit* (1 bis 128) wählst du das Kit am Modul. Es gilt auch für deine Pads, weil das Modul immer nur
  ein Kit spielen kann. Bleibt das Feld leer, ändert sich nichts.
- Der Klick des Moduls kann dem Tempo von DrumMachine folgen. Was du dafür einstellst, steht unter [TD-27
  einstellen](td27.md).
- Jeden Ausgang gibt es im Menü noch einmal mit dem Zusatz *· nur Clock*. Dann spielt DrumMachine das
  Pattern selbst und gibt dem Modul nur das Tempo vor. Das ist praktisch, wenn du am Modul dazu spielen
  willst.
- Antwortet das Modul nicht mehr, wähle *aus* und danach den Ausgang neu.

Technisch: Die Noten gehen auf Kanal 10 hinaus, mit Anschlagstärke 35 (Ghost Note), 90 (normal) und 120
(Akzent). Spurlautstärke, *Pegel* und *Human* verändern diese Werte.

## Export als MIDI-Datei

Der Button *MIDI* neben *WAV exportieren* speichert den Song als `<Name>.mid` im Export-Ordner. Die Datei
kannst du in einer DAW, in MuseScore oder auf einem Drum-Modul öffnen. Wiederholungen, Einzähler, Klick
und *Loop* gelten wie beim WAV-Export.

- Jede Spur bekommt die erste Note aus der Tabelle oben, der Klick 33 und 34. Alles steht auf Kanal 10
  (Format 0, 960 Ticks pro Viertel).
- Swing, Verzierungen, Tempowechsel und Taktarten werden übernommen, stumm geschaltete Spuren nicht.
- Roland-Module erkennen auch, ob die Hi-Hat offen oder geschlossen ist.
- Steht im Feld *Kit* eine Nummer, schaltet die Datei das Modul am Anfang auf dieses Kit um.
- Beginnt der Song mit einem Flam oder Drag und hat keinen Einzähler, steht davor ein kurzer Auftakt.
- Füllt ein Triolentakt keine ganzen 8tel, gibt es dafür keine passende Taktart, und die Statuszeile
  warnt dich. Verlängere das Pattern dann auf ganze Zählzeiten.

Aus einem Skript: `export_midi("groove.mid", song)`. Der [Setup-Player](player.md) spielt MIDI-Dateien
über einen MIDI-Ausgang ab.
