# English texts (German => English) used by L(), see src/i18n.jl.
# Messages of the core files (errors and warnings that can reach the status line or terminal).
add_translations!(Dict{String,String}(
    # musicca.jl
    "Kein musicca-Link mit Groove (#data=…)" => "No musicca link with a groove (#data=…)",
    "musicca-Link nicht lesbar: {1}" => "musicca link not readable: {1}",
    "Swing in 6/8 nicht übernommen" => "Swing in 6/8 not taken over",
    "{1} Schläge auf dem 4. 16tel spielt musicca mit Swing nicht, ausgelassen" => "{1} hits on the 4th 16th are not played by musicca with swing, left out",
    # song.jl
    "Ungültige Bedingung {1}:{2} (erlaubt: 1:2 bis 9:9)" => "Invalid condition {1}:{2} (allowed: 1:2 to 9:9)",
    "Ungültige Bedingung {1} bei {2} ignoriert" => "Invalid condition {1} on {2} ignored",
    "Unbekannter Effekt {1} (erlaubt: {2})" => "Unknown effect {1} (allowed: {2})",
    "swing_on muss 0 (Auto), 8 oder 16 sein" => "swing_on must be 0 (auto), 8 or 16",
    "Unbekanntes Rasterzeichen '{1}' (erlaubt: . o x X)" => "Unknown grid character '{1}' (allowed: . o x X)",
    "Unbekannte Spur {1} ignoriert" => "Unknown track {1} ignored",
    "Unbekannter Effekt {1} ignoriert" => "Unknown effect {1} ignored",
    # kit.jl
    "Unbekanntes Instrument {1}" => "Unknown instrument {1}",
    "Kit {1}: keine Samples für {2} gefunden, nutze Synth-Klang" => "Kit {1}: no samples found for {2}, using synth sound",
    "Kit {1} konnte nicht geladen werden" => "Kit {1} could not be loaded",
    # engine.jl
    "Julia läuft mit nur einem Thread – Audio kann stottern. Starte mit `julia -t auto`." =>
        "Julia is running with a single thread – audio may stutter. Start with `julia -t auto`.",
    "bits muss 16 oder 24 sein" => "bits must be 16 or 24",
    "Name hat {1} Zeichen, das TD-27 zeigt nur 16" => "name has {1} characters, the TD-27 shows only 16",
    "Name endet auf _Click – das TD-27 hält die Datei für eine Klick-Spur" =>
        "name ends in _Click – the TD-27 takes the file for a click track",
    # presets.jl
    "Preset-Zeilen unterschiedlich lang: {1}" => "Preset rows differ in length: {1}",
    "Unbekanntes Preset \"{1}\". Verfügbar: {2}" => "Unknown preset \"{1}\". Available: {2}",
    # wavedit.jl
    "Keine Auswahl" => "No selection",
    "Auswahl ist leer" => "Selection is empty",
    "Abtastrate {1} wird nicht unterstützt" => "Sample rate {1} is not supported",
    "Bittiefe {1} wird nicht unterstützt (16, 24 oder 32)" => "Bit depth {1} is not supported (16, 24 or 32)",
    "BPM muss größer als 0 sein" => "BPM must be greater than 0",
    "Unbekannter Effekt {1}" => "Unknown effect {1}",
    "Effekte gehen nur bei Mono und Stereo" => "Effects work only on mono and stereo",
    # kitbuild.jl
    "{1}: Instrument {2}/{3} ({4})" => "{1}: instrument {2}/{3} ({4})",
    "{1} fertig: {2}" => "{1} ready: {2}",
    "{1} wird geladen: {2} % ({3} von {4} MB)" => "Downloading {1}: {2} % ({3} of {4} MB)",
    "{1} wird entpackt …" => "Extracting {1} …",
    "{1} lässt sich nicht entpacken: {2}" => "{1} cannot be extracted: {2}",
    "Weitere Kits: im Kit-Menü einen Eintrag „(laden, …)“ wählen, er wird dann heruntergeladen." =>
        "More kits: choose an entry \"(download, …)\" in the kit menu to download it.",
    "Kein Samples/oh unter {1} gefunden" => "No Samples/oh found below {1}",
    "Keine Aufnahme für {1}" => "No recording for {1}",
    "Keine Dateien für {1}/{2}" => "No files for {1}/{2}",
    "Kit {1} wird geladen ({2}, läuft im Hintergrund) …" =>
        "Downloading kit {1} ({2}, runs in the background) …",
    "Dateien fehlen in {1}" => "Files missing in {1}",
    "Instrument {1} fehlt in {2}" => "Instrument {1} missing in {2}",
    "{1}: kein Tom 2 in {2}, wird beim Laden aus Tom 1 erzeugt" =>
        "{1}: no tom 2 in {2}, made from tom 1 when loaded",
    "{1} (laden, {2})" => "{1} (download, {2})",
    "Zum Herunterladen" => "To download",
    "Weitere" => "More",
    "Eigene Songs" => "Your songs",
    "Beispiel-Songs" => "Example songs",
    "Löschen? Rechtsklick" => "Delete? Right click",
    "Kit {1} wird schon geladen." => "Kit {1} is already being downloaded.",
    "Kit {1} wird schon von einem anderen DrumMachine-Prozess geladen." =>
        "Kit {1} is already being built by another DrumMachine process.",
    "Kit-Ordner {1} wird ignoriert, {2} hat Vorrang" => "Kit folder {1} is ignored, {2} takes precedence",
    "Kit {1} konnte nicht geladen werden: {2}" => "Kit {1} could not be loaded: {2}",
    "Ungültiger Ruf {1} ignoriert" => "Invalid call {1} ignored",
    "Aufnahme {1} nicht lesbar" => "Recording {1} is not readable",
))
