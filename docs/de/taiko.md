# Taiko

[English](../taiko.md) | Deutsch

DrumMachine zeigt Taiko-Stücke als Partitur. Du kannst ein Stück im Raster eingeben oder einfach die
Silben eintippen, die beim Taiko gesprochen werden, zum Beispiel `Don doko Don ka`.

![Taiko-Partitur](../notation-taiko-de.png)

## Silben importieren

Viele Taiko-Gruppen schreiben ihre Stücke in Silben auf (Kuchi Shoga). So machst du daraus einen Song:

1. Tippe das Stück in einem Texteditor ab und speichere es als `.txt`.
2. Wähle im Hauptfenster *Import …*. Oder kopiere den Text und drücke dort Strg+V.
3. Das Programm legt einen neuen Song an. Im Notenfenster siehst du ihn als Partitur.

```
Titel: Übung
Tempo: 110

Shime:     ten teke ten teke x2

Teil 1:
Shime:     ten teke ten teke x4
O-Daiko:   DON - don - x4
Chu:       ||: don ka don ka | don doko kara ka :||

Teil 2:
Shime+Chu: DOKO doko DOKO doko | "Hey" doko DON -
```

Das Programm versteht nur lateinische Buchstaben. Japanische Schrift, Bilder und PDFs kann es nicht
lesen; solche Stücke musst du abtippen.

| Du tippst | Das wird gespielt |
|---|---|
| `don` `kon` `ten` `ken` | ein Schlag aufs Fell, einen Schlag lang. `don` und `ten` rechts, `kon` und `ken` links |
| `tak`, `ka` allein (`don ka don ka`) | ein Schlag auf den Rand, einen Schlag lang |
| `do` `ko` `te` `ke`, `ta` `ka` `ra` | halb so lang. `doko`, `teke`, `taka` und `kara` dauern also zusammen einen Schlag |
| `do don do don` | kurz, lang, kurz, lang (synkopiert) |
| `yo ka ta` | kurz, lang, kurz auf dem Fell, zusammen zwei Schläge lang (auch `jo ga da`) |
| `(doko)` | doppelt so schnell. `do(doko)` ist ein 8tel und zwei 16tel |
| `dongo`, `kakka` | zwei Schläge mit Swing, lang und kurz |
| `DON`, `doKon`, `>don` | betont |
| `<don`, `<doko`, `tsu`, `ku` | leise (Ghost Note) |
| `chan`, `chi` `ki`, `jan`, `shan` | Kane (klingend), Kane (gedämpft), Chappa, Suzu |
| `-` | ein Schlag Pause. Das geht auch mit `su`, `yo`, `da` und `hup`; `sore` und `iya` sind zwei Schläge Pause |
| `.` | eine halbe Pause, zum Beispiel `do . ko` |
| `"Su"` | ein Schlag Pause, in dem das Wort gerufen wird |
| `klack`, `kachi` | die Stöcke werden aneinandergeschlagen |

Silben darfst du auch zusammenschreiben (`dokodon`, `dondoko`). Außerdem gilt:

- `|` ist der Taktstrich. Ist ein Takt zu kurz, wird er mit Pausen aufgefüllt. Ohne Taktstriche teilt das
  Programm die Zeile selbst in Takte ein.
- `||: … :||` wird zweimal gespielt, `||: … :|| x3` dreimal. `x3` am Zeilenende wiederholt die Zeile.
- `Shime:`, `Chu:`, `Ko:`, `O:`, `Kane:`, `Chappa:`, `Suzu:` stehen vor der Zeile und sagen, welche
  Trommel spielt. Mit `Shime+Chu:` spielen zwei dasselbe. Zeilen direkt untereinander erklingen
  gleichzeitig. Fehlt der Name, gilt die Trommel der Zeile davor, ganz am Anfang die Chu-Daiko.
- `Arme: R - L -` zeigt in der Partitur, welcher Arm bei welchem Schlag schwingt. Zu hören ist das nicht.
- Eine Leerzeile oder eine Überschrift (`Teil 2:`) beginnt den nächsten Abschnitt.
- `Titel:`, `Tempo:`, `Takt: 3/4` und `Kit:` schreibst du an den Anfang. `Tempo:` und `Takt:` kannst du
  später im Stück noch ändern. Alles nach `#` ist ein Kommentar.

Wörter, die das Programm nicht kennt, zeigt es in der Statuszeile an und behandelt sie als Pause. Willst
du das Stück ändern, bearbeite den Text und importiere ihn noch einmal. Der alte Song bleibt erhalten.

## Die Partitur

Im [Notenfenster](notation.md) stellst du mit dem ersten Menü um, ob der Song für *Schlagzeug* oder für
*Taiko* ist. Bei Taiko stehen die 12 Spuren für die Trommeln eines Ensembles. Jede Trommel, die im Stück
vorkommt, bekommt eine eigene Zeile:

| Zeile | Spuren im Raster | Noten |
|---|---|---|
| Kane, Chappa, Suzu (zusammen: Narimono) | *Kane chan*, *Kane chi*, *Chappa*, *Suzu* | Raute: Kane klingend, Kreuz: Kane gedämpft, fettes Kreuz über der Linie: Chappa, Kreuz darunter: Suzu |
| Shime | *Shime*, *Shime Ka* | Kopf auf der Linie: Fell, Kreuz darüber: Rand |
| Ko-Daiko (kleine Trommel) | *Ko-Daiko*, *Ko-Daiko Ka* | ebenso |
| Chu-Daiko (mittlere Trommel) | *Chu-Daiko*, *Chu-Daiko Ka* | ebenso |
| O-Daiko (große Trommel) | *O-Daiko*, *O-Daiko Ka* | ebenso |

Zum Ausprobieren gibt es die Beispiel-Songs *Taiko Echo* und *Taiko Matsuri*. Über den Noten stehen die
Silben, betonte in Großbuchstaben:

| Schlag | rechte Hand | linke Hand |
|---|---|---|
| Fell, ein Viertel oder länger | don | kon |
| Fell, ein 8tel | do | ko |
| Fell, kürzer | do | go |
| Fell, Ghost Note | tsu | ku |
| Rand | ka | ra |
| Shime, ein Viertel oder länger | ten | ken |
| Shime, kürzer | te | ke |

*su* steht für eine mitgezählte Pause. Nicht jede Gruppe benutzt dieselben Silben. In der
Einstellungsdatei kannst du sie anpassen:

| Einstellung | Wirkung |
|---|---|
| `taiko_rim = "taka"` | der Rand heißt *ta* und *ka*, ein langer Schlag *tak* |
| `taiko_shime = "don"` | die Shime wird wie die anderen Trommeln gesprochen |
| `taiko_sync = "yokata"` | die Figur kurz, lang, kurz heißt *yo ka ta* statt *do kon ko* |

## Die Hände

Welche Hand schlägt, leitet das Programm aus dem Rhythmus ab: normalerweise die rechte, bei schnellen
Folgen abwechselnd rechts und links. Soll an einer bestimmten Stelle die linke Hand spielen, gib der Note
die Verzierung `l` (Menü *Verzierung*).

Die linke Hand klingt etwas leiser, vor allem das kurze *ko* zwischen zwei Schlägen der rechten. Mit dem
Schalter *Kon klingt etwas anders* unten rechts im Notenfenster kannst du das abschalten, auch für
Exporte.

Rote Scheiben mit *R* oder *L* über der Chu-Daiko zeigen, welcher Arm schwingt, auch in einer Pause. Du
gibst sie in der Zeile `Arme:` beim Silben-Import oder mit `arms` in der Song-Datei an.

## Rufe

Klicke mit der rechten Maustaste auf eine Zeile der Partitur, um dort einen Ruf einzufügen: *Su*, *Hey*,
*Tscha* oder *Klack* (die Stöcke werden aneinandergeschlagen). *Klack* kann auch zusammen mit einem Ruf
stehen. Ein zweiter Klick auf dasselbe Wort oder *kein Ruf* entfernt ihn wieder. Beim Abspielen sind die
Rufe zu hören. Wie du andere Wörter oder eigene Aufnahmen verwendest, steht unter
[Song-Format](song-format.md).

## Kits und Betonung

Stellst du einen Song auf *Taiko* um, wählt das Programm gleich ein passendes Kit: *Taiko*, wenn es
installiert ist, sonst *Taiko (Synth)*. Im Kit-Menü kannst du *Taiko* (14 MB) und *Taiko 2* (8 MB, eigene
Aufnahmen einer Taiko-Gruppe) herunterladen. Mit dem Menü *Shime/Kane* stellst du ein, welche Schläge von
Shime und Kane betont werden.
