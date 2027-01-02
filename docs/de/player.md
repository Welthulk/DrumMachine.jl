# Setup-Player

[English](../player.md) | Deutsch

Der Setup-Player ist für die Bühne gedacht: Er spielt deine Songs nacheinander ab, und du spielst live
dazu. Welche Songs in welcher Reihenfolge kommen, legst du in einem *Setup* fest. Es kann Songs
(`.toml`), Audiodateien (`.wav`) und MIDI-Dateien (`.mid`) enthalten.

![Setup-Player](../player-de.png)

## Starten

- Ohne das Hauptfenster: `./start_drum.sh --player`. Der Ton läuft dann mit hoher Priorität, damit nichts
  knackt. Unter Linux brauchst du dafür einmalig die Rechte, siehe [Handbuch](guide.md). Ob es geklappt
  hat, zeigt die Statuszeile: *Echtzeit-Priorität 70* oder *ohne Echtzeit-Priorität*.
- Aus dem Hauptfenster: mit dem Button *Player* in der Kopfzeile. Daneben öffnet *Setup-Editor* gleich
  den Editor.

Der Player berechnet alle Songs des Setups im Voraus. Sobald auf dem Button eines Songs seine Länge
steht, ist er bereit. Auf der Bühne muss der Rechner dann nur noch fertigen Ton abspielen.

## Setup-Editor

![Setup-Editor](../setup-editor-de.png)

| Bedienung | Bedeutung |
|---|---|
| Name, *Speichern* | das Setup benennen und speichern |
| *Neu*, *Setup laden …* | leeres Setup beginnen oder ein gespeichertes öffnen |
| *Song hinzufügen …* | Song aus der Song-Liste hinzufügen |
| *Dateien hinzufügen (TOML/WAV/MIDI) …* | Dateien aus beliebigen Ordnern hinzufügen |
| ↑ ↓ ✕ | Song nach oben oder unten schieben, entfernen |

Fehlt eine Datei, wird der Eintrag rot und mit ⚠ angezeigt. Loop-WAVs (`<Name> Loop.wav`) sind für
Endlosschleifen auf dem Drum-Modul gedacht und lassen sich nicht hinzufügen. Nimm stattdessen den Song
selbst.

Setups liegen in `~/.local/share/DrumMachine/setlists/<Name>.toml` und lassen sich von Hand bearbeiten:

```toml
name = "Gig"

[[song]]
file = "/home/me/DrumMachine/songs/Rock 8tel.toml"   # absolut oder relativ zum Song-Ordner
pause = 5.0                                          # Sekunden vor dem Song (Auto)
beep = true                                          # Countdown-Beeps
```

## Player

| Bedienung | Bedeutung |
|---|---|
| *Auto* | Das Setup läuft mit Pausen und Beeps von selbst durch. Klickst du auf einen Song, geht es dort los |
| *Manuell* | Ein Klick startet einen Song sofort. Danach wartet der Player auf den nächsten Klick |
| *▶ Setup starten*, *■ Stop* | beim ersten Song anfangen, sofort anhalten |
| *Pause (s)* | so viele Sekunden Pause vor dem Song |
| ♪ | Countdown mit drei Beeps vor dem Song |
| Song-Button | Er zeigt Titel und Länge. Gelb heißt: gleich geht es los, orange: läuft gerade |

## Master

Mit dem Master passt du den Klang an den Raum an. Die Effekte der einzelnen Songs bleiben dabei, wie sie
sind. Deine Einstellungen merkt sich der Player.

| Bedienung | Bedeutung |
|---|---|
| *Lautstärke* | −30 bis +6 dB, mit sanftem Limiter |
| EQ | Tiefen, Mitten (Frequenz einstellbar) und Höhen, je ±12 dB |
| *Hall*, *Anteil* | aus, Raum, Saal, Kathedrale |
| *Beep/Einzähler* | Lautstärke der Countdown-Beeps und des Einzählers |
| *Ausgang* | normales Stereo, oder die Musik auf der einen Seite und die Beeps auf der anderen |
| *MIDI-Ausgang* | MIDI-Ausgang für die MIDI-Dateien des Setups |

Soll das Publikum die Beeps nicht hören, stelle *Ausgang* auf *Musik links, Beep rechts*. Den linken
Kanal schickst du an die PA, den rechten auf deinen Kopfhörer. Ein Einzähler, der schon in einer
WAV-Datei steckt, lässt sich nicht herauslösen. Exportiere solche Dateien deshalb ohne Einzähler.

## MIDI-Dateien

Eine MIDI-Datei (Format 0 oder 1, z. B. aus dem *MIDI*-Export oder einer DAW) funktioniert im Setup wie
eine WAV-Datei. Den Klang erzeugt aber das angeschlossene Drum-Modul oder der Synthesizer. Lautstärke, EQ
und Hall des Players wirken deshalb nicht darauf.

- Den *MIDI-Ausgang* wählst du einmal aus, der Player merkt sich die Wahl. Ist keiner gewählt, hörst du
  nichts, und die Statuszeile weist dich darauf hin.
- Hast du das Gerät erst später angesteckt, wähle *aus* und öffne das Menü noch einmal. Ist im
  Hauptfenster ein MIDI-Eingang offen, schließe auch den.
- Tempowechsel in der Datei werden mitgespielt.
- Ist eine Datei defekt, siehst du ein ⚠. Klicke darauf, um den Grund zu erfahren.
