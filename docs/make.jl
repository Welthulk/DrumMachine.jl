# Builds the documentation website (Documenter.jl) from docs/*.md, the API reference
# docs/src/api.md (docstrings of the exported functions) and the top-level
# FEATURES.md, PLATFORMS.md, KITS.md, CHANGELOG.md and SUPPORT.md. The German pages are docs/de/*.md
# (changelog and API only in English).
# The program shows the same docs/*.md in its Docs window, so they stay plain markdown: this
# script copies everything into a temporary source folder and fixes the relative links.
#
#   julia --project=docs -e 'using Pkg; Pkg.instantiate()'
#   julia --project=docs docs/make.jl            -> docs/build (deploys only on GitHub Actions)
using Documenter, DrumMachine

const ROOT = normpath(joinpath(@__DIR__, ".."))
const REPO = "https://github.com/Welthulk/DrumMachine.jl"
const DOCS = ["guide.md", "song-format.md", "notation.md", "taiko.md", "wav-editor.md", "metronome.md", "player.md", "midi.md", "td27.md"]
const TOP = ["FEATURES.md", "PLATFORMS.md", "KITS.md", "CHANGELOG.md", "SUPPORT.md"]

"Relative links that point outside the website go to GitHub, docs/x becomes x."
function fix_links(text::AbstractString)
    text = replace(text, r"^\|(?:-+\|)+$"m => s -> replace(s, r"-+" => ":---"))   # tables flush left (default: right)
    text = replace(text, r"\]\(docs/((?:de/)?[\w.-]+)\)" => s"](\1)")
    text = replace(text, r"\]\(docs\)" => "]($REPO/tree/main/docs)")
    text = replace(text, r"\]\(\.\./([A-Z]+\.md)\)" => s"](\1)")
    text = replace(text, r"\]\(\.\./\.\./([A-Z]+\.md)\)" => s"](../\1)")          # from docs/de
    text = replace(text, r"\]\((?:\.\./)+songs/?\)" => "]($REPO/tree/main/songs)")
    text = replace(text, r"\]\((README(\.de)?\.md|LICENSE)\)" => s -> "]($REPO/blob/main/" * s[3:end-1] * ")")
    return text
end

const INDEX = """
# DrumMachine.jl

English | [Deutsch](de/index.md)

Step sequencer in Julia for drum practice: enter a groove, listen to it, export it as WAV and play along.

![Screenshot](screenshot.png)

The program shows a short help (**?**) and these pages (*Docs*) itself. Installation and start: [Guide](guide.md).

| Page | Content |
|---|---|
| [Guide](guide.md) | installation, start, editing patterns, crackles and dropouts, settings, log |
| [Features](FEATURES.md) | everything the program can do |
| [Song format](song-format.md) | the TOML song files, all keys |
| [Notation](notation.md) | the song as drum notation |
| [Taiko](taiko.md) | the taiko score, importing pieces written in syllables |
| [WAV editor](wav-editor.md) | editing exported WAV files |
| [Metronome](metronome.md) | the metronome window |
| [Setup player](player.md) | playing songs on stage |
| [MIDI recording, output and export](midi.md) | recording from an e-drum kit (Roland TD-27), playing through the module, MIDI file export |
| [Roland TD-27 settings](td27.md) | what to set on the module: USB driver, MIDI channel, program change, sync, click |
| [Kits](KITS.md) | sample kits, sources and licenses |
| [Platforms](PLATFORMS.md) | Linux, Windows, macOS, required programs |
| [Changelog](CHANGELOG.md) | changes per version |
| [API](api.md) | the exported functions for scripts |
| [Support](SUPPORT.md) | how to help |
"""

const INDEX_DE = """
# DrumMachine.jl auf Deutsch

[English](../index.md) | Deutsch

DrumMachine ist ein Step-Sequencer zum Schlagzeug-Üben: Du trägst einen Groove ein, hörst ihn dir an und spielst
dazu. Für dein Drum-Modul kannst du ihn als WAV exportieren.

![Screenshot](../screenshot-de.png)

Wie du das Programm installierst und startest, steht im [Handbuch](guide.md). Im Programm selbst bekommst du mit
**?** eine kurze Hilfe und unter *Docs* auch diese Seiten.

| Seite | Inhalt |
|---|---|
| [Handbuch](guide.md) | Installation, Start, Patterns bearbeiten, Knackser und Aussetzer, Einstellungen, Log |
| [Funktionen](features.md) | was das Programm kann |
| [Song-Format](song-format.md) | die Song-Dateien (TOML), alle Schlüssel |
| [Noten](notation.md) | der Song als Schlagzeugnoten, Drucken, Video, MusicXML |
| [Taiko](taiko.md) | Taiko-Partitur, Stücke in Silben importieren |
| [WAV-Editor](wav-editor.md) | exportierte WAV-Dateien bearbeiten |
| [Metronom](metronome.md) | das Metronom-Fenster |
| [Setup-Player](player.md) | Songs auf der Bühne abspielen |
| [MIDI](midi.md) | Aufnahme vom E-Drum, Wiedergabe über das Modul, MIDI-Dateien |
| [TD-27 einstellen](td27.md) | was am Roland TD-27 einzustellen ist |
| [Kits](kits.md) | Sample-Kits, Herkunft und Lizenzen |
| [Plattformen](platforms.md) | Linux, Windows, macOS, benötigte Programme |
| [Unterstützen](support.md) | Möglichkeiten zu helfen |
| [Changelog](../../CHANGELOG.md), [API](../api.md) | Änderungen je Version und Funktionen für Skripte (englisch) |
"""

"""
    one_language(html, german) -> html

Documenter knows only one menu with all pages. This keeps the entries of one language in the sidebar
and removes the "previous/next" link that leads into the other one.
"""
function one_language(html::AbstractString, german::Bool)
    m = match(r"(<ul class=\"docs-menu\">)(.*)<li><span class=\"tocitem\">Deutsch</span><ul>(.*)</ul></li></ul>(?=<div class=\"docs-version-selector)"s, html)
    m === nothing && error("sidebar not recognised, has Documenter changed its HTML?")
    head, english, deutsch = m.captures
    german || return replace(html, m.match => head * english * "</ul>",
                             r"<a class=\"docs-footer-nextpage\" href=\"(?:\.\./)*de/[^>]*>[^<]*</a>" => "")
    # changelog and API exist only in English, they stay reachable from the German menu
    link(name) = match(Regex("<li><a class=\"tocitem\" href=\"([^\"]*)\">$name</a></li>"), english).captures[1]
    extra = join("<li><a class=\"tocitem\" href=\"$(link(n))\">$n (englisch)</a></li>" for n in ("Changelog", "API"))
    home = something(match(r"href(?:=\"([^\"]*)\")?>Übersicht</a>", deutsch).captures[1], "")   # no target on the page itself
    return replace(html, m.match => head * deutsch * extra * "</ul>",
                   "<html lang=\"en\">" => "<html lang=\"de\">",
                   r"<span class=\"docs-autofit\"><a href(?:=\"[^\"]*\")?>" => "<span class=\"docs-autofit\"><a href=\"$home\">",
                   r"<a class=\"docs-footer-prevpage\" href=\"[^\"]*\">« Support</a>" => "")
end

src = mktempdir()
write(joinpath(src, "index.md"), fix_links(INDEX))
for f in DOCS
    write(joinpath(src, f), fix_links(read(joinpath(ROOT, "docs", f), String)))
end
for f in TOP
    write(joinpath(src, f), fix_links(read(joinpath(ROOT, f), String)))
end
mkdir(joinpath(src, "de"))
write(joinpath(src, "de", "index.md"), fix_links(INDEX_DE))
for f in filter(endswith(".md"), readdir(joinpath(ROOT, "docs", "de")))
    write(joinpath(src, "de", f), fix_links(read(joinpath(ROOT, "docs", "de", f), String)))
end
cp(joinpath(@__DIR__, "src", "api.md"), joinpath(src, "api.md"))
for f in readdir(joinpath(ROOT, "docs"))
    endswith(f, ".png") && cp(joinpath(ROOT, "docs", f), joinpath(src, f))
end

makedocs(;
    sitename = "DrumMachine.jl",
    modules = [DrumMachine],
    checkdocs = :exports,              # every exported name must appear in api.md
    source = src,
    build = joinpath(@__DIR__, "build"),
    repo = Remotes.GitHub("Welthulk", "DrumMachine.jl"),
    format = Documenter.HTML(; prettyurls = get(ENV, "CI", "false") == "true",
                              canonical = "https://welthulk.github.io/DrumMachine.jl", edit_link = nothing,
                              repolink = REPO),
    pages = [
        "Home" => "index.md",
        "Guide" => "guide.md",
        "Features" => "FEATURES.md",
        "Song format" => "song-format.md",
        "Notation" => "notation.md",
        "Taiko" => "taiko.md",
        "WAV editor" => "wav-editor.md",
        "Metronome" => "metronome.md",
        "Setup player" => "player.md",
        "MIDI" => "midi.md",
        "TD-27" => "td27.md",
        "Kits" => "KITS.md",
        "Platforms" => "PLATFORMS.md",
        "API" => "api.md",
        "Changelog" => "CHANGELOG.md",
        "Support" => "SUPPORT.md",
        "Deutsch" => [
            "Übersicht" => "de/index.md",
            "Handbuch" => "de/guide.md",
            "Funktionen" => "de/features.md",
            "Song-Format" => "de/song-format.md",
            "Noten" => "de/notation.md",
            "Taiko" => "de/taiko.md",
            "WAV-Editor" => "de/wav-editor.md",
            "Metronom" => "de/metronome.md",
            "Setup-Player" => "de/player.md",
            "MIDI" => "de/midi.md",
            "TD-27" => "de/td27.md",
            "Kits" => "de/kits.md",
            "Plattformen" => "de/platforms.md",
            "Unterstützen" => "de/support.md",
        ],
    ],
    remotes = nothing,                 # the sources live in a temporary folder, no "edit" links
    doctest = false,
)

let build = joinpath(@__DIR__, "build")
    for (dir, _, files) in walkdir(build), f in files
        rel = splitpath(relpath(joinpath(dir, f), build))
        endswith(f, ".html") || continue
        file = joinpath(dir, f)
        html = read(file, String)
        occursin("docs-menu", html) && write(file, one_language(html, rel[1] == "de"))
    end
end

deploydocs(; repo = "github.com/Welthulk/DrumMachine.jl.git", devbranch = "main", push_preview = false)
