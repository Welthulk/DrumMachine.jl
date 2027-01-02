# Kits

English | [Deutsch](docs/de/kits.md)

| Kit | Source | License |
|---|---|---|
| BlackPearl | [AVL Drumkits](http://www.bandshed.net/avldrumkits/), included | CC BY-SA 3.0 |
| CrocellKit | [DrumGizmo](https://drumgizmo.org/wiki/doku.php?id=kits%3Acrocellkit), stereo mix by Henry Järvinen | CC BY 4.0 |
| VirtuosityDrums | [Versilian Studios / Karoryfer](https://github.com/sfzinstruments/virtuosity_drums) | CC0 |
| RedZeppelin, BlondeBop, BlondeBopHotRods, BuskmansHoliday (percussion) | [AVL Drumkits](http://www.bandshed.net/avldrumkits/) | CC BY-SA 3.0 |
| ShittyKit, Sommerhack (everyday objects) | [DrumGizmo](https://drumgizmo.org/wiki/doku.php?id=kits), stereo mix by DrumMachine.jl | CC BY 4.0 |
| DRSKit, MuldjordKit, Aasimonster | [DrumGizmo](https://drumgizmo.org/wiki/doku.php?id=kits), stereo mix by DrumMachine.jl, on demand | CC BY 4.0 |
| CrocellClose, CrocellStudio, CrocellRoom, CrocellVintage, CrocellLoFi | CrocellKit from the single mics, own mixes (dry … big room, overheads only, lo-fi), on demand ("CrocellMixes", 5.6 GB) | CC BY 4.0 |
| Taiko (taiko ensemble, on demand, 14 MB) | [SCC Taiko Drums](https://www.schristiancollins.com) by S. Christian Collins with samples by Subaqueous and whatsanickname4u (o-daiko, chu-daiko, ko-daiko); [Versilian Community Sample Library](https://github.com/sgossner/VCSL), CC0 (shime, kane, chappa, suzu: rope drum, brake drum, clash cymbals and sleigh bells in their place) | CC BY-SA 4.0 |
| Taiko 2 (taiko ensemble, on demand, 8 MB) | Udo Schmitz, own recordings of a taiko group (o-daiko, chu-daiko, shime and all rims), mixed with synthesized drum sounds; ko-daiko, kane, chappa and suzu as in the kit Taiko. [Download](https://github.com/Welthulk/DrumMachine.jl/releases/tag/kit-taiko-2) | CC BY-SA 4.0 |
| Taiko (Synth) (taiko ensemble, included) | Udo Schmitz, synthesized by the program | – |
| 808 (Synth), 909 (Synth) (included) | synthesized by the program | – |

## Downloading

BlackPearl and the synth kits work right away. **Nothing is downloaded unless you ask for it:** the other
kits are in the kit menu as "(download, size)", and choosing one downloads and builds it in the
background. *Kits …* next to the kit menu shows all of them with size, progress and a button that
downloads and builds a kit, or builds it again. After a failed or interrupted download just try again.

- Built kits go to `~/.local/share/DrumMachine/kits`, the downloads to `~/.cache/DrumMachine` (can be
  deleted afterwards).
- The *Gain* slider next to the kit menu sets the level of the current kit and is stored per kit.
- `auto_kits = true` in `~/.config/DrumMachine/settings.toml` downloads the kits up to 1.2 GB (about
  2.2 GB in total) at the start. The environment variable `DRUMMACHINE_NO_KIT_DOWNLOAD` prevents it.
- "Another DrumMachine process is building the kit": only one process builds a kit at a time. Wait until
  the other one is done.
- Kits in the `kits/` folder of a checkout take precedence over built kits of the same name. If a
  warning names such a folder from an older version, delete it or move it to
  `~/.local/share/DrumMachine/kits`.

## Building by hand

```bash
julia --project=. tools/build_kit.jl            # list of kits
julia --project=. tools/build_kit.jl DRSKit     # build one (or: all)
julia --project=. tools/build_crocell.jl        # CrocellKit
julia --project=. tools/build_virtuosity.jl     # VirtuosityDrums
```
