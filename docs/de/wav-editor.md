# WAV-Editor

[English](../wav-editor.md) | Deutsch

Mit dem WAV-Editor bearbeitest du WAV-Dateien, zum Beispiel einen Groove, den du gerade exportiert hast.
Du öffnest ihn mit dem Button *WAV-Editor* in der Kopfzeile. Hast du in dieser Sitzung schon etwas
exportiert, ist es gleich geladen.

![WAV-Editor](../wav-editor-de.png)

## Öffnen und Speichern

- *Öffnen …* lädt jede WAV: 8 bis 32 Bit, Mono oder Stereo, jede Abtastrate. *Letzten Export öffnen* lädt
  die Datei, die du zuletzt exportiert hast.
- *Speichern* überschreibt die offene Datei, *Speichern unter …* fragt nach einem neuen Namen, *Auswahl
  speichern …* speichert nur die Auswahl, zum Beispiel einen einzelnen Takt.
- *Format*: 16 Bit, 24 Bit, 32 Bit Float oder AAC (.m4a). AAC eignet sich zum Verschicken per Messenger:
  *Speichern* legt dann eine .m4a neben die WAV, die WAV selbst bleibt unverändert.
- *Kanäle*: Mono oder Stereo.

Das Roland TD-27 lehnt WAV-Dateien mit zusätzlichen Metadaten ab, deshalb speichert der Editor sie ohne.
Vom Dateinamen zeigt das TD-27 nur 16 Zeichen; bei längeren Namen warnt dich der Editor.

Ein Punkt hinter dem Dateinamen bedeutet, dass du noch nicht gespeichert hast. Öffnest du dann eine
andere Datei, musst du das mit einem zweiten Klick bestätigen. **Beim Schließen fragt das Fenster nicht
nach. Speichere also vorher.**

## Auswählen und Abspielen

| Aktion | Wirkung |
|---|---|
| Klick | Cursor setzen |
| Ziehen, Umschalt + Klick | einen Bereich auswählen oder erweitern |
| Mausrad, *+* / *−* / *Alles* / *Auswahl* | hinein- und herauszoomen |
| Regler unter der Wellenform | seitlich verschieben, wenn du hineingezoomt hast |
| *Play*, *Auswahl spielen*, *Loop* | ab dem Cursor oder nur die Auswahl abspielen, mit *Loop* in Schleife |

Master-Effekt und Limiter wirken hier nicht. Du hörst die Datei genau so, wie sie gespeichert wird.

## Bearbeiten

Bearbeitet wird immer die Auswahl. Ist nichts ausgewählt, wirken Pegel und Effekte auf die ganze Datei.
Für *Ausschneiden*, *Löschen*, *Zuschneiden* und *Stille* musst du vorher etwas auswählen.

| Button | Wirkung |
|---|---|
| *Ausschneiden* / *Kopieren* / *Einfügen* | ausschneiden, kopieren und am Cursor einfügen |
| *Löschen* | die Auswahl entfernen |
| *Zuschneiden* | alles außer der Auswahl entfernen |
| *Stille*, *Umkehren* | die Auswahl stumm schalten oder umdrehen |
| *Fade in* / *Fade out* | ein- oder ausblenden. *weich* klingt bei Schlagzeug meist besser als *linear* |
| *Normalisieren* | so laut machen, dass die lauteste Stelle den gewählten Wert erreicht |
| *Gain anwenden* | lauter oder leiser machen, -24 bis +24 dB |
| *Effekt anwenden* | Room, Hall, Echo, Chorus, Flanger oder Drive hinzufügen |
| *EQ anwenden* | Tiefen, Mitten und Höhen ändern, ±12 dB |
| *am Cursor einfügen* | eine Pause der angegebenen Länge einfügen |
| *Einzähler … voranstellen* | 1 bis 8 Klicks vor die Musik setzen |
| *BPM erkennen* | das Tempo schätzen. Bei stark synkopierten Grooves kann der Wert danebenliegen, prüfe ihn also |

Mit *Rückgängig* nimmst du bis zu 30 Schritte zurück (höchstens 1 GB), mit *Wiederholen* stellst du sie
wieder her.

## Tastatur

| Taste | Aktion |
|---|---|
| Leertaste | Play / Stop |
| Strg+Z / Strg+Y | Rückgängig / Wiederholen |
| Strg+X / Strg+C / Strg+V | Ausschneiden / Kopieren / Einfügen |
| Entf | Auswahl löschen |
| Strg+A / Esc | alles auswählen / Auswahl aufheben |
| Pos1 / Ende | Cursor an den Anfang / ans Ende |
| Strg+S | Speichern |
