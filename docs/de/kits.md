# Kits

[English](../../KITS.md) | Deutsch

| Kit | Herkunft | Lizenz |
|---|---|---|
| BlackPearl | [AVL Drumkits](http://www.bandshed.net/avldrumkits/), dabei | CC BY-SA 3.0 |
| CrocellKit | [DrumGizmo](https://drumgizmo.org/wiki/doku.php?id=kits%3Acrocellkit), Stereo-Mix von Henry Järvinen | CC BY 4.0 |
| VirtuosityDrums | [Versilian Studios / Karoryfer](https://github.com/sfzinstruments/virtuosity_drums) | CC0 |
| RedZeppelin, BlondeBop, BlondeBopHotRods, BuskmansHoliday (Percussion) | [AVL Drumkits](http://www.bandshed.net/avldrumkits/) | CC BY-SA 3.0 |
| ShittyKit, Sommerhack (Alltagsgegenstände) | [DrumGizmo](https://drumgizmo.org/wiki/doku.php?id=kits), Stereo-Mix von DrumMachine.jl | CC BY 4.0 |
| DRSKit, MuldjordKit, Aasimonster | [DrumGizmo](https://drumgizmo.org/wiki/doku.php?id=kits), Stereo-Mix von DrumMachine.jl, auf Wunsch | CC BY 4.0 |
| CrocellClose, CrocellStudio, CrocellRoom, CrocellVintage, CrocellLoFi | CrocellKit aus den Einzelmikrofonen, eigene Mischungen (trocken … großer Raum, nur Overheads, Lo-Fi), auf Wunsch ("CrocellMixes", 5,6 GB) | CC BY 4.0 |
| Taiko (Taiko-Ensemble, auf Wunsch, 14 MB) | [SCC Taiko Drums](https://www.schristiancollins.com) von S. Christian Collins mit Samples von Subaqueous und whatsanickname4u (O-Daiko, Chu-Daiko, Ko-Daiko); [Versilian Community Sample Library](https://github.com/sgossner/VCSL), CC0 (Shime, Kane, Chappa, Suzu: an ihrer Stelle Rope Drum, Bremstrommel, Becken und Schellen) | CC BY-SA 4.0 |
| Taiko 2 (Taiko-Ensemble, auf Wunsch, 8 MB) | Udo Schmitz, eigene Aufnahmen einer Taiko-Gruppe (O-Daiko, Chu-Daiko, Shime und alle Ränder), gemischt mit synthetischen Trommelklängen; Ko-Daiko, Kane, Chappa und Suzu wie im Kit Taiko. [Download](https://github.com/Welthulk/DrumMachine.jl/releases/tag/kit-taiko-2) | CC BY-SA 4.0 |
| Taiko (Synth) (Taiko-Ensemble, dabei) | Udo Schmitz, vom Programm erzeugt | – |
| 808 (Synth), 909 (Synth) (dabei) | vom Programm erzeugt | – |

## Herunterladen

BlackPearl und die Synth-Kits kannst du sofort benutzen. Alle anderen Kits stehen mit dem Zusatz „(laden,
Größe)“ im Kit-Menü. **Heruntergeladen wird ein Kit erst, wenn du es dort auswählst.** Das läuft im
Hintergrund. Im Fenster *Kits …* neben dem Kit-Menü siehst du den Fortschritt und kannst ein Kit auch neu
bauen. Bricht ein Download ab, versuche es einfach noch einmal.

- Fertige Kits liegen in `~/.local/share/DrumMachine/kits`. Die heruntergeladenen Archive in
  `~/.cache/DrumMachine` kannst du danach löschen.
- Mit dem Regler *Gain* neben dem Kit-Menü stellst du ein, wie laut das Kit ist. Der Wert wird für jedes
  Kit einzeln gespeichert.
- `auto_kits = true` in `~/.config/DrumMachine/settings.toml` lädt beim Start die Kits bis 1,2 GB
  (zusammen etwa 2,2 GB). Die Umgebungsvariable `DRUMMACHINE_NO_KIT_DOWNLOAD` verhindert das.
- Meldet das Programm, dass ein anderer DrumMachine-Prozess das Kit baut, warte, bis der fertig ist.
- Kits im Ordner `kits/` eines Checkouts haben Vorrang vor gebauten Kits mit demselben Namen. Warnt dich
  das Programm vor so einem Ordner aus einer älteren Version, lösche ihn oder verschiebe ihn nach
  `~/.local/share/DrumMachine/kits`.

## Von Hand bauen

```bash
julia --project=. tools/build_kit.jl            # Liste der Kits
julia --project=. tools/build_kit.jl DRSKit     # eins bauen (oder: all)
julia --project=. tools/build_crocell.jl        # CrocellKit
julia --project=. tools/build_virtuosity.jl     # VirtuosityDrums
```
