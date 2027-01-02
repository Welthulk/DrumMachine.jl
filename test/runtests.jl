using Test, DrumMachine, WAV
using DrumMachine: NTRACKS, SR, step_samples, MAXSTEPS

@testset "DrumMachine" begin
    es = kit_entries([DrumMachine.KIT_DIR])           # package kits only, no user downloads
    @test any(e -> e.name == "BlackPearl", es)
    @test [e.name for e in es[end-2:end]] == ["808 (Synth)", "909 (Synth)", "Taiko (Synth)"]
    syns = get_kit.(es[end-2:end])
    for k in syns
        y = render_song(preset("Pop: Disco"), k; repeats = 1)
        @test 0.2 < maximum(abs, y) < 0.98
    end
    bp = get_kit(only(filter(e -> e.name == "BlackPearl", es)))   # by name, not by sort position
    @test all(length(l) == 5 for l in bp.layers)
    t1, t2 = DrumMachine.track_index("Tom"), DrumMachine.track_index("Tom2")   # no tom 2 recorded:
    @test length(bp.layers[t2][3][1]) ≈ length(bp.layers[t1][3][1]) * 2^(3 / 12) rtol = 0.01   # tom 1, 3 semitones lower
    cr, rc = DrumMachine.track_index("Crash"), DrumMachine.track_index("RideCrash")            # no ride crash recorded:
    @test length(bp.layers[rc][3][1]) ≈ length(bp.layers[cr][3][1]) * 2^(4 / 12) rtol = 0.02   # made from the crash, 4 semitones lower
    syn = syns[1]                         # 808 synth: one sample per level, deterministic, cheap

    @testset "Presets & Pattern-Text" begin
        for n in PRESET_NAMES
            s = preset(n)
            @test all(1 <= i <= length(s.patterns) for i in s.chain)
            @test all(p -> 1 <= p.steps <= MAXSTEPS, s.patterns)
            @test any(!iszero, s.patterns[1].grid) || n == "Leer"
            @test s.patterns[1].steps % s.steps_per_beat == 0 || n == "Taktart: 7/8 (2+2+3)"
        end
        @test length(PRESET_NAMES) == length(unique(PRESET_NAMES))
        ht = preset("Shuffle: Purdie Half-Time (16tel-Triolen)")
        @test ht.steps_per_beat == 6 && ht.patterns[1].steps == 24
        @test sum(step_samples(ht, k) for k in 0:23) ≈ 4 * 60 / 80 * SR   # swing does not affect triplets
        @test preset("Blues: Shuffle (12 Takte)").patterns[1].steps == 12
        p = pattern_from_rows(Dict("Snare" => "..o.X..x"))
        @test p.steps == 8
        @test row_string(p, 2) == "..o.X..x"
        q = pattern_from_rows(Dict("Snare" => "x.x.x.x.x.x"); steps = 4); q.steps = 12
        @test row_string(q, 2) == "x.x........."                 # text beyond `steps` dropped, no hidden notes
        @test parse_chain("1x3 2", 2) == [1, 1, 1, 2]
        @test parse_chain("1 5 2", 2) == [1, 2]
    end

    @testset "Fill" begin
        g = preset("Rock: 8tel").patterns[2]
        for st in eachindex(FILL_STYLES), spb in (4, 3)
            f = make_fill(g, spb, st)
            n = g.steps - max(0, fld(g.steps - FILL_STYLES[st][2] * spb, spb) * spb)   # span starts on a beat
            @test f.steps == g.steps
            @test f.grid[:, 1:g.steps-n] == g.grid[:, 1:g.steps-n]     # groove before it is kept
            @test any(!iszero, f.grid[:, g.steps-n+1:g.steps])
            @test f.grid[4, g.steps-n+1:g.steps] == zeros(UInt8, n)     # hi-hat rests during the fill
        end
        @test make_fill(g, 4, 1).grid == make_fill(g, 4, length(FILL_STYLES) + 1).grid
        @test row_string(make_fill(g, 4, 2), 7) == ".............x.."             # tom run-out: tom in the middle
        short = pattern_from_rows(Dict("Snare" => "X.X."))
        @test make_fill(short, 4, length(FILL_STYLES)).steps == 4                 # fill longer than pattern
        @test row_string(make_fill(preset("Taktart: 7/8 (2+2+3)").patterns[1], 4, 1), 2) == "..X...X.XxxxXX"   # odd meter: fill starts on a beat
    end

    @testset "Bedingungen & Pattern-Werkzeuge" begin
        D = DrumMachine
        @test D.cond_string.([0x00, 0x32, D.cond_nm(3, 4)]) == ["", "50%", "3:4"]
        @test D.parse_cond.(["50%", "3:4", "", "100%", "0%", "5:4", "x"]) == [0x32, D.cond_nm(3, 4), 0x00, 0x00, nothing, nothing, nothing]
        # snare 2:2 on step 3, kick 50 % on step 5; the same hits in WAV and MIDI (same engine), the
        # same in every export, others in the next pass
        p = pattern_from_rows(Dict("Kick" => "x...x...", "Snare" => "..x...x."))
        p.cond[2, 3] = D.cond_nm(2, 2); p.cond[1, 5] = 0x32
        p.orn[2, 3] = D.ORN_FLAM                                         # grace notes only when the hit plays
        s = Song(patterns = [p], bpm = 120, countin = 0)
        hits, bars, _ = D.song_hits(s; repeats = 16, countin = 0)
        @test length(bars) == 16
        bar(h) = findlast(b -> b[1] <= h[1] + 0.05SR, bars)
        sn3 = [bar(h) for h in hits if h[2] == 2 && h[3] == 2 && (h[1] - bars[bar(h)][1]) < 0.3SR]
        @test sn3 == 2:2:16                                              # every 2nd pass, beginning with the 2nd
        @test count(h -> h[2] == 2 && h[3] == 1, hits) == 8              # flam grace note only with its hit
        nk = count(h -> h[2] == 1, hits) - 16
        @test 3 <= nk <= 13                                              # 50 %: some, not all
        @test D.song_hits(s; repeats = 16, countin = 0)[1] == hits       # export reproducible
        s.human = 1.0                                                    # human schedules hits on its own path
        @test count(h -> h[2] == 2, D.song_hits(s; repeats = 16, countin = 0)[1]) == 16 + 8 + 8
        # song file and clipboard text keep the conditions
        q = D.song_from_dict(D.song_to_dict(s)).patterns[1]
        @test q.cond[2, 3] == D.cond_nm(2, 2) && q.cond[1, 5] == 0x32
        @test D.song_to_dict(s)["pattern"][1]["cond"] == Dict("Snare" => "3=2:2", "Kick" => "5=50%")
        r = D.pattern_from_text(D.pattern_text(p))
        @test r.grid == p.grid && r.orn == p.orn && r.cond == p.cond
        @test D.pattern_from_text("{\"bpm\": 100}") === nothing
        # shift, double, variations
        sh = D.shift_pattern(p, 1)
        @test row_string(sh, 2) == "...x...x" && sh.cond[2, 4] == D.cond_nm(2, 2)
        @test row_string(D.shift_pattern(p, -1), 1) == "...x...x"
        dp = D.double_pattern(p)
        @test dp.steps == 16 && row_string(dp, 2) == "..x...x...x...x." && dp.cond[2, 11] == D.cond_nm(2, 2)
        @test D.double_pattern(Pattern(20)) === nothing
        g = preset("Rock: 8tel").patterns[1]
        g.grid[D.track_index("Crash"), 1] = 0x00                         # else "Crash auf 1" changes nothing
        for k in eachindex(D.VARIATIONS)
            v = D.make_variation(g, 4, k)
            @test v.grid != g.grid && v.steps == g.steps
        end
        @test all(D.make_variation(g, 4, 1).cond[2, s] in (0x00, 0x32) for s in 1:16)
    end

    @testset "Spur-Effekte" begin
        D = DrumMachine
        q = D.design!(D.Biquad(), :low, 120, 6)                 # +6 dB lows -> 50 Hz sine ~ twice as loud
        y = [D.process(q, Float32(sinpi(2 * 50 * k / SR)), 0f0)[1] for k in 1:SR]
        @test 1.8 < maximum(abs, y[SR÷2:end]) < 2.1
        q = D.design!(D.Biquad(), :high, 5000, 6)               # high shelf leaves bass unchanged
        y = [D.process(q, Float32(sinpi(2 * 50 * k / SR)), 0f0)[1] for k in 1:SR]
        @test 0.97 < maximum(abs, y[SR÷2:end]) < 1.03
        s = preset("Rock: 8tel")
        y0 = render_song(s, bp; repeats = 1)
        s2 = copy(s); s2.tracks[2].eq_midf = 2000                # only frequency changed: no effect
        @test render_song(s2, bp; repeats = 1) == y0             # exact equality: the export is reproducible
        D.set_mod!(s2.tracks[4], "Flanger"); s2.tracks[4].mod_mix = 1
        s2.tracks[1].eq_low = 4.5; s2.tracks[1].pitch = 3; D.set_mod!(s2.tracks[2], "Chorus")
        y1 = render_song(s2, bp; repeats = 1)
        @test y1 != y0 && maximum(abs, y1) < 0.98
        mktempdir() do dir
            path = joinpath(dir, "fx.toml")
            save_song(path, s2)
            txt = read(path, String)
            @test occursin("mod = \"Flanger\"", txt) && occursin("eq_low = 4.5", txt)
            @test count("eq_low", txt) == 1                       # only tracks with an effect
            t = load_song(path).tracks
            @test t[4].mod == 3 && t[4].mod_mix == 1 && t[4].mod_fb ≈ 0.75
            @test t[2].mod == 2 && t[1].eq_low == 4.5 && t[3].mod == 1
            @test t[1].pitch == 3 && D.pitch_label.((0, 3, -5)) == ("±0", "+3", "−5")   # track pitch slider
            @test render_song(load_song(path), bp; repeats = 1) ≈ y1
        end
    end

    @testset "Priorität" begin
        D = DrumMachine
        withenv("DRUMMACHINE_RT" => "70") do; @test D.rt_priority() == 70; end
        withenv("DRUMMACHINE_RT" => "500") do; @test D.rt_priority() == 99; end
        mktempdir() do dir                                                  # setting `prio` (audio window): unset, then on
            withenv("DRUMMACHINE_RT" => nothing, "XDG_CONFIG_HOME" => dir) do
                @test D.rt_priority() == (Sys.iswindows() ? 15 : 0) && !D.prio_setting() && !D.apply_prio_setting!()   # Windows: always
                D.save_setting!("prio", true)
                @test D.prio_setting() && D.rt_priority() == D.rt_allowed() && 0 <= D.rt_allowed() <= 70
            end
        end
        if Sys.islinux()                                                    # as far as the user's limits allow
            @test 0 <= D.nice_allowed() <= 15 && D.process_prio!(true) == (D.nice_allowed() > 0)
            @test D.process_prio!(false) || D.nice_allowed() == 0
        end
        @test occursin("15", D.prio_text(true, true; linux = true, nice = 15, rt = 70))
        @test occursin("pipewire", D.prio_text(true, false; linux = true, nice = 0, rt = 0))
        @test D.prio_text(true, true; linux = false) != D.prio_text(true, false; linux = false) != D.prio_text(false, true)
        D.set_thread_sched!(D.current_thread(), 1)                          # may fail without rights, must not throw
        @test D.set_thread_sched!(D.current_thread(), 0)
    end

    @testset "Swing pro Pattern" begin
        D = DrumMachine
        a = pattern_from_rows(Dict("HiHat" => "x.x.x.x.x.x.x.x.")); b = copy(a); b.swing = 0.62; c = copy(a); c.swing = 0.5
        s = Song(bpm = 120, swing = 2 / 3, patterns = [a, b, c], chain = [1, 2, 3, 1], countin = 0, repeats = 1)
        pair(p) = sum(step_samples(s, k, p) for k in 0:1) / sum(step_samples(s, k, p) for k in 0:3)
        @test [pair(p) for p in (a, b, c)] ≈ [2 / 3, 0.62, 0.5]               # of the song, own, straight
        @test all(p -> sum(step_samples(s, k, p) for k in 0:15) ≈ 2SR, s.patterns) && copy(b).swing == 0.62
        # field, song file and clipboard; 67 is the exact triplet, a value from a file keeps its digits
        @test D.parse_pattern_swing("Song") == 0 && D.parse_pattern_swing("62 %") == 0.62 && D.parse_pattern_swing("67") == 2 / 3
        @test D.parse_pattern_swing("49") === nothing && D.parse_pattern_swing("81") === nothing && D.parse_pattern_swing("x") === nothing
        for v in (0.0, 0.5, 0.625, 2 / 3, 0.8)
            q = copy(a); q.swing = v
            @test D.parse_pattern_swing(D.pattern_swing_string(q)) == v == D.pattern_from_text(D.pattern_text(q)).swing
        end
        d = D.song_to_dict(s)
        @test !haskey(d["pattern"][1], "swing") && [p.swing for p in D.song_from_dict(d).patterns] == [0, 0.62, 0.5]
        d["pattern"][1]["swing"] = 7; @test D.song_from_dict(d).patterns[1].swing == 0.8
        # score: named where it changes; MusicXML keeps it, equal bars with another swing stay apart
        @test last.(D.sheet(s).texts[:pat]) == ["P1", "P2  ·  Swing 62 %", "P3  ·  " * D.L("gerade"), "P1  ·  Swing 67 %"]
        x = first(import_musicxml(D.musicxml_string(s)))
        @test [x.patterns[k].swing for k in x.chain] == [0, 0.62, 0.5, 0] && x.swing ≈ 2 / 3
    end

    @testset "Tempo pro Pattern" begin
        D = DrumMachine
        a = pattern_from_rows(Dict("Kick" => "x...x...x...x...")); b = copy(a); b.bpm = 60
        s = Song(bpm = 120, patterns = [a, b], chain = [1, 2], countin = 0, repeats = 1)
        @test D.pattern_bpm(s, a) == 120 && D.pattern_bpm(s, b) == 60 && D.has_pattern_tempo(s)
        @test sum(step_samples(s, k, b) for k in 0:15) ≈ 4SR                 # 4 quarters at 60 BPM
        @test D.song_seconds(s) ≈ 2 + 4                                       # 120 BPM bar + 60 BPM bar
        s.countin = 1; s.chain = [2, 1]
        @test D.song_seconds(s) ≈ 4 + 4 + 2                                   # count-in at the first pattern's tempo
        s.countin = 0; s.chain = [1, 2]
        y = render_song(s, syn)
        @test size(y, 1) >= round(Int, 6SR)                                  # 2 s + 4 s (plus decay)
        mktempdir() do dir                                                   # saved only when set
            f = joinpath(dir, "t.toml"); save_song(f, s)
            l = load_song(f)
            @test [p.bpm for p in l.patterns] == [0.0, 60.0] && count("bpm =", read(f, String)) == 2
        end
        @test D.parse_pattern_bpm("") == 0 && D.parse_pattern_bpm("140,5") == 140.5
        @test D.parse_pattern_bpm("10") === nothing && D.parse_pattern_bpm("abc") === nothing
        @test make_fill(b, 4, 1).bpm == 60                                    # a fill keeps the tempo
        for v in (0.0, 60.0, 92.5, 140.25)                                    # field text parses back exactly
            q = Pattern(16); q.bpm = v
            @test D.parse_pattern_bpm(D.pattern_bpm_string(q)) == v
        end
    end

    @testset "Verzierungen" begin
        D = DrumMachine
        sn = D.track_index("Snare")
        p = pattern_from_rows(Dict("Snare" => "x...x...x...x..."))
        p.orn[sn, [1, 5, 9, 13]] .= [D.ORN_DOUBLE, D.ORN_BUZZ, D.ORN_FLAM, D.ORN_DRAG]
        p.orn[sn, 2] = D.ORN_FLAM                                   # no note there: does not count
        s = Song(bpm = 120, patterns = [p], countin = 0)
        @test D.orn_string(p, sn) == "2...z...f...r..."
        @test !haskey(D.pattern_to_dict(Pattern(16)), "orn")
        @test_throws Exception D.orn_from_char('q')
        q = make_fill(p, 4, 1)                                      # fill clears ornaments in its span
        @test all(iszero, q.orn[:, 13:16])
        # engine: the extra strokes of the first `n` steps (time, track, level, gain)
        function strokes(song, n)
            eng = D.Engine(song, syn)
            D.start_seq!(eng, [1], 0); eng.next_step_at = 0.0; empty!(eng.pending)
            evs = []
            for _ in 1:n
                eng.samplepos = floor(Int, eng.next_step_at)
                D.do_step!(eng)
                append!(evs, eng.pending); empty!(eng.pending)
            end
            return evs
        end
        evs = strokes(s, 16)
        d = step_samples(s, 0)
        n = clamp(round(Int, d / (s.orn.buzz_ms / 1000 * SR)), first(D.BUZZ_COUNT), last(D.BUZZ_COUNT))
        @test count(e -> e[1] ≈ d / 2 && e[3] == 2, evs) == 1                  # double stroke
        @test count(e -> 4d < e[1] < 5d, evs) == n - 1                         # buzz bounces
        @test count(e -> e[1] ≈ 8d - s.orn.flam_ms / 1000 * SR && e[3] == 1, evs) == 1   # flam grace note
        @test count(e -> any(g -> e[1] ≈ 12d - g * SR, D.grace_gaps(s.orn, D.ORN_DRAG)), evs) == 2  # drag
        @test length(evs) == 1 + (n - 1) + 1 + 2 && all(e -> e[2] == sn, evs)
        # timing per song: other flam distance, quieter grace notes; saved only when changed
        s.orn.flam_ms = 50; s.orn.grace = 0.5
        fl = only(filter(e -> 7d < e[1] < 8d, strokes(s, 8)))
        @test fl[1] ≈ 8d - 0.05SR && fl[4] ≈ 0.5 * D.FLAM_GAIN
        @test D.song_to_dict(s)["ornaments"] == Dict("flam_ms" => 50.0, "grace" => 0.5)
        @test !haskey(D.song_to_dict(Song()), "ornaments")
        mktempdir() do dir                                          # TOML round trip: ornaments and timing
            f = joinpath(dir, "t.toml"); save_song(f, s)
            @test occursin("pattern.orn", read(f, String))
            l = load_song(f); o = l.orn
            @test D.orn_string(l.patterns[1], sn) == "2...z...f...r..."
            @test o.flam_ms == 50 && o.grace == 0.5 && o.drag_ms == D.OrnTuning().drag_ms
        end
        @test D.orn_tuning_from_dict(Dict("buzz_ms" => 1000)).buzz_ms == 40      # clamped
        s.orn = D.OrnTuning()
        # rendered: same length as without ornaments, but more strokes
        plain = copy(s); fill!(plain.patterns[1].orn, 0x00)
        y = render_song(s, syn; repeats = 1); y0 = render_song(plain, syn; repeats = 1)
        @test size(y) == size(y0) && y != y0
        # 32nd grid: double stroke on step 1 sits on the half step
        z = Song(bpm = 104, steps_per_beat = 8, patterns = [pattern_from_rows(Dict("Snare" => "x"); steps = 32)])
        z.patterns[1].orn[sn, 1] = D.ORN_DOUBLE
        @test only(strokes(z, 1))[1] ≈ step_samples(z, 0) / 2
        # drag in a fast grid: grace notes squeezed into the previous step, order kept
        z.patterns[1] = pattern_from_rows(Dict("Snare" => ".x"); steps = 32)
        z.patterns[1].orn[sn, 2] = D.ORN_DRAG
        g = sort(first.(strokes(z, 1))); d1 = step_samples(z, 0)
        @test length(g) == 2 && 0 < g[1] < g[2] < d1 && g[2] - g[1] ≈ d1 - g[2]
        # dry run: a double on the last step keeps its second stroke after the end of the sequence
        e = Song(); e.chain = [1]; e.patterns[1].grid[2, 16] = 2; e.patterns[1].orn[2, 16] = D.ORN_DOUBLE
        @test [(h[1], h[4]) for h in D.song_hits(e; repeats = 1, countin = 0, click = false)[1]] == [(99225, 1f0), (102533, 0.92f0)]
        # flam on step 1: a 16th pickup before the main hit (as in the MIDI file), in a loop it closes the bar
        e = Song(); e.chain = [1]; e.patterns[1].grid[2, 1] = 2; e.patterns[1].orn[2, 1] = D.ORN_FLAM
        sh = round(Int, e.orn.flam_ms / 1000 * SR); P = round(Int, 60 / e.bpm * SR / 4)
        @test [(h[1], h[4]) for h in D.song_hits(e; repeats = 1, countin = 0, click = false)[1]] == [(P - sh, 0.9f0), (P, 1f0)]
        h, _, tot = D.song_hits(e; repeats = 1, countin = 0, click = false, loop = true)
        @test [(x[1], x[4]) for x in h] == [(round(Int, tot) - sh, 0.9f0), (0, 1f0)]
    end

    @testset "L/R pro Spur" begin
        D = DrumMachine
        eng = D.Engine(Song(), syn)
        st = D.Sample(Float32[1, 1, 1], Float32[0, 0, 0])               # stereo: left only
        v = D.start_voice!(eng, st, 1f0, 0.5f0, 1.0, 1, 0; swap = true)
        @test v.buf === st.r && v.bufr === st.l && v.gl > v.gr          # channels swapped, pan mirrored
        mo = D.Sample(Float32[1, 1, 1])
        # hi-hat and pedal on the same step both ring; later, and with the open hi-hat, they cut each other off
        for (t1, t2, age, cut) in (("HiHat", "HHPedal", 0, false), ("HHPedal", "HiHat", 400, false), ("HiHat", "HHPedal", 2000, true),
                                   ("HHOpen", "HHPedal", 0, true), ("HiHat", "HiHat", 0, true))
            h = D.start_voice!(eng, mo, 1f0, 0f0, 1.0, D.track_index(t1), 1); h.pos = age
            D.start_voice!(eng, mo, 1f0, 0f0, 1.0, D.track_index(t2), 1)
            @test (h.fade > 0) == cut
            foreach(x -> x.active = false, eng.voices)
        end
        a = D.start_voice!(eng, mo, 1f0, 0.6f0, 1.0, 1, 0)
        b = D.start_voice!(eng, mo, 1f0, 0.6f0, 1.0, 1, 0; swap = true)
        @test a.gl ≈ b.gr && a.gr ≈ b.gl && a.gr > a.gl                  # mono: mirrored position
        s = preset("Rock: 8tel"); s.fx = "Clean"; s.tracks[4].pan = -1  # hi-hat hard left
        y = render_song(s, syn; repeats = 1)
        for tp in s.tracks; tp.swap = true; end
        yt = render_song(s, syn; repeats = 1)
        s.swap_lr = true; for tp in s.tracks; tp.swap = false; end
        z = render_song(s, syn; repeats = 1)
        @test z[:, 1] == y[:, 2] && z[:, 2] == y[:, 1]                   # global swap exchanges the channels
        @test yt ≈ z                                                     # all tracks swapped = global swap
        mktempdir() do dir
            s.tracks[D.track_index("Crash")].swap = true
            f = joinpath(dir, "s.toml"); save_song(f, s)
            l = load_song(f)
            @test l.swap_lr && l.tracks[D.track_index("Crash")].swap && !l.tracks[D.track_index("Kick")].swap
            @test count("swap_lr", read(f, String)) == 2                 # song-wide + Crash only
        end
    end

    @testset "Setup-Player" begin
        D = DrumMachine
        mktempdir() do dir
            # setup file round trip
            sl = D.Setlist("Gig")
            push!(sl.entries, D.SetEntry(joinpath(dir, "a.toml"); pause = 2.5, beep = true), D.SetEntry("b.wav"))
            f = D.save_setlist(joinpath(dir, "gig.toml"), sl)
            l = D.load_setlist(f)
            @test l.name == "Gig" && length(l.entries) == 2
            @test l.entries[1].pause == 2.5 && l.entries[1].beep && !l.entries[2].beep
            @test D.entry_file(l.entries[2]) == joinpath(D.song_dir(), "b.wav")      # relative to the song folder
            # preparing: song rendered with its kit, WAV resampled to stereo at SR
            s = preset("Rock: 8tel"); s.kit = "808 (Synth)"; s.repeats = 1; s.countin = 1; s.name = "Probe"
            save_song(joinpath(dir, "a.toml"), s)
            y, cue = D.prepare_entry_cue(D.SetEntry(joinpath(dir, "a.toml")))
            @test size(y, 2) == 2 && isapprox(size(y, 1), D.song_seconds(s) * SR; rtol = 0.1)
            @test cue > 0 && isapprox(cue, (D.song_seconds(s) - D.song_seconds(s; countin = 0)) * SR; atol = 2)   # count-in
            @test D.entry_title(D.SetEntry(joinpath(dir, "a.toml"))) == "Probe"
            save_wave(joinpath(dir, "m.wav"), Wave(fill(0.25f0, 22050), 22050))
            w, wc = D.prepare_entry_cue(D.SetEntry(joinpath(dir, "m.wav")))
            @test size(w) == (SR, 2) && wc == 0 && D.entry_title(D.SetEntry(joinpath(dir, "m.wav"))) == "m"
            @test_throws Exception D.prepare_entry_cue(D.SetEntry(joinpath(dir, "fehlt.toml")))
            # a MIDI file plays as silence of its length, its events go out at their frames
            mf = export_midi(joinpath(dir, "Groove.mid"), s; repeats = 1, countin = 0)
            my, mc, (fr, ms, ch) = D.prepare_entry_cue(D.SetEntry(mf))
            @test size(my, 1) == round(Int, D.read_midi_file(mf).length * SR) && all(iszero, my) && mc == 0
            @test issorted(fr) && length(fr) == length(ms) && fr[1] == 1 && ch == 0x0200    # channel 10
            @test D.entry_title(D.SetEntry(mf)) == "Groove"
            # loop exports are refused, loop songs are rendered once (with count-in, not folded)
            @test D.is_loop_file("x/Rock 8tel Loop.wav") && D.is_loop_file("a_loop.WAV") && !D.is_loop_file("Looping.wav")
            save_wave(joinpath(dir, "m Loop.wav"), Wave(fill(0.25f0, 100), 22050))
            @test_throws Exception D.prepare_entry_cue(D.SetEntry(joinpath(dir, "m Loop.wav")))
            s.loop = true; save_song(joinpath(dir, "l.toml"), s)
            @test size(first(D.prepare_entry_cue(D.SetEntry(joinpath(dir, "l.toml")))), 1) > D.song_seconds(s; countin = 0) * SR
        end
        # reloaded setup keeps pause/beep by path, a song twice is matched first to first
        a = D.Setlist("x", [D.SetEntry("s1"), D.SetEntry("s2"), D.SetEntry("s1")])
        o = D.Setlist("x", [D.SetEntry("s1"; pause = 3), D.SetEntry("s1"; pause = 5, beep = true)])
        D.keep_pause_beep!(a, o)
        @test [(e.pause, e.beep) for e in a.entries] == [(3.0, false), (0.0, false), (5.0, true)]
        # playback: auto continues after the pause (with beeps), manual stops after the song
        pl = D.Player()
        a = fill(0.1f0, 1000, 2); b = fill(-0.1f0, 1000, 2)
        pl.items = [a, b]; pl.cues = [0, 0]; pl.delays = [0.0, 3.5]; pl.beeps = [false, true]
        D.player_start!(pl, 1; pause = true)
        @test pl.state == 2                                       # no pause before the first song
        out = zeros(Float32, 1000 + round(Int, 3.5SR) + 500, 2)
        D.mix_player!(pl, out)
        @test all(out[1:1000, 1] .≈ 0.1f0)
        beep_at = findall(k -> abs(out[k, 1]) > 0.05, 1001:1000+round(Int, 3.5SR)) .+ 1000
        @test !isempty(beep_at) && minimum(beep_at) >= 1000 + round(Int, 0.5SR)   # beeps in the last 3 s only
        @test pl.state == 2 && pl.cur == 2
        D.mix_player!(pl, zeros(Float32, 2000, 2))
        @test pl.state == 0 && pl.tail > 0                        # end of the setup, reverb tail
        pl.auto = false
        D.player_start!(pl, 1; pause = false)
        D.mix_player!(pl, zeros(Float32, 1500, 2))
        @test pl.state == 0 && pl.cur == 1                        # manual: no next song
        D.player_start!(pl, 2; pause = false); D.player_stop!(pl)
        @test !D.player_active(pl)
        # beeps off: the pause runs silently
        pl.auto = true; pl.beepgain = 0f0
        D.player_start!(pl, 2; pause = true)
        q = zeros(Float32, round(Int, 3.5SR), 2); D.mix_player!(pl, q)
        @test all(iszero, q) && pl.state == 2
        D.player_stop!(pl); pl.beepgain = 1f0
        # routing: music mono left, beeps alone right
        pl.route = 2; pl.auto = true
        D.player_start!(pl, 2; pause = true)
        q = zeros(Float32, round(Int, 3.5SR) + 100, 2); D.mix_player!(pl, q)
        @test maximum(abs, q[1:round(Int, 3.5SR), 1]) == 0 && maximum(abs, q[1:round(Int, 3.5SR), 2]) > 0.1
        @test all(q[end-50:end, 2] .== 0) && all(q[end-50:end, 1] .≈ -0.1f0 * 0.7071f0 * 2)
        # the count-in at the start of a song is a cue as well: right channel only
        pl.cues = [200, 0]; pl.auto = false; D.player_start!(pl, 1; pause = false)
        q = zeros(Float32, 400, 2); D.mix_player!(pl, q)
        @test all(iszero, q[1:199, 1]) && all(q[1:199, 2] .≈ 0.1f0) && all(q[202:400, 2] .== 0) && q[300, 1] ≈ 0.1f0 * 0.7071f0 * 2
        pl.cues = [0, 0]
        D.player_stop!(pl); pl.route = 1
        # master: volume and soft limit
        pl.gain = 0.5f0; pl.auto = false; D.player_start!(pl, 1; pause = false)
        o = zeros(Float32, 10, 2); D.mix_player!(pl, o)
        @test o[1, 1] ≈ 0.05f0
        @test D.softclip(3f0) <= 1f0 && D.softclip(0.5f0) == 0.5f0 && D.softclip(-0.9f0) > -0.9f0
        # in the engine: the player is mixed into the output
        eng = Engine(Song(), syn)
        eng.player.items = [a]; eng.player.cues = [0]; eng.player.delays = [0.0]; eng.player.beeps = [false]
        D.player_start!(eng.player, 1; pause = false)
        @test D.render!(eng, zeros(Float32, D.BLOCK, 2))[1, 1] ≈ 0.1f0
        eng.song.bpm = 90; D.render!(eng, zeros(Float32, D.BLOCK, 2))
        @test eng.fx.echo.delay == D.echo_delay(90, SR)                 # master echo follows the tempo
        push!(eng.pending, (1e9, 2, 2, 1f0)); D.stop!(eng)
        @test isempty(eng.pending)                                      # no ornament strokes after stop
        # Windows output switch: waits while playing, ignored with a chosen device (no sound card used)
        # the default is told by number and name: Windows lists the default first, the number stays 0
        D.DEFAULT_SEEN[] = ""; opened = Ref(0); reopen! = _ -> (opened[] += 1)
        @test !D.follow_default!(eng; now = "0:Speakers", reopen!) && D.DEFAULT_SEEN[] == "0:Speakers"  # first look only records
        eng.running = true; eng.playing = true                                                          # switched also while playing
        @test D.follow_default!(eng; now = "0:Monitor", reopen!) && opened[] == 1 && endswith(D.output_label(), ": Monitor")
        D.AUDIO_OPEN[] = "Speakers"
        @test !D.follow_default!(eng; now = "0:Speakers", reopen!) && D.DEFAULT_SEEN[] == "0:Speakers"  # device chosen: no switch
        # new default not ready yet (just plugged in): tried again like a lost output, not before the retry time
        D.AUDIO_OPEN[] = ""
        @test_throws ErrorException D.follow_default!(eng; now = "0:Phones", reopen! = _ -> error("no device"))
        @test D.AUDIO_LOST[] && !D.follow_default!(eng; now = "0:Phones", reopen!) && opened[] == 1
        D.AUDIO_RETRY[] = 0.0
        @test D.follow_default!(eng; now = "0:Phones", reopen!) && opened[] == 2 && !D.AUDIO_LOST[] && D.DEFAULT_SEEN[] == "0:Phones"
        eng.running = false; eng.playing = false; D.AUDIO_OPEN[] = ""; D.DEFAULT_SEEN[] = ""
        caps = zeros(UInt8, 84); caps[9:18] .= reinterpret(UInt8, transcode(UInt16, "Lautä"))
        @test D.wave_name(caps) == "Lautä"
        Sys.iswindows() || @test D.system_default_output() == ""
        # Windows host APIs: WASAPI first, the setting puts another one first, unknown values are ignored
        @test D.audio_apis("auto"; windows = true) == D.audio_apis("directsound"; windows = true) == D.audio_apis(7; windows = true) == ["Windows WASAPI", "MME"]
        @test D.audio_apis("mme"; windows = true) == ["MME", "Windows WASAPI"]
        # the driver decides: a name it has is tried with every API, one only the other API has gives way to the default
        outs = Dict("Windows WASAPI" => ["Lautsprecher (High Definition Audio Device)"], "MME" => ["Sound Mapper", "Lautsprecher (High Definition A"])
        @test D.output_tries("Lautsprecher (High Definition A", ["Windows WASAPI", "MME"], outs) ==
              [("Lautsprecher (High Definition A", "Windows WASAPI"), ("Lautsprecher (High Definition A", "MME"), ("", "Windows WASAPI"), ("", "MME")]
        @test D.output_tries("Sound Mapper", ["Windows WASAPI", "MME"], outs) == D.output_tries("", ["Windows WASAPI", "MME"], outs) == [("", "Windows WASAPI"), ("", "MME")]
        @test first(D.output_tries("Sound Mapper", ["Windows WDM-KS", "MME"], outs)) == ("Sound Mapper", "Windows WDM-KS")   # no outputs there: MME leads
        @test isempty(D.audio_apis("wasapi"; windows = false))
        @test D.same_output("Lautsprecher (Realtek(R) Audio)", "Lautsprecher (Realtek(R) Audio) 2") && !D.same_output("A", "AB")
        @test sizeof(D.WasapiInfo) == (Sys.iswindows() ? 56 : 72)
        mktempdir() do dir                                                  # menu "Treiber" of the audio window
            withenv("XDG_CONFIG_HOME" => dir) do
                @test D.audio_api_setting() == "auto" && isempty(D.api_choices(windows = false))
                D.save_setting!("audio_api", "MME")
                # only what PortAudio has and what works: no DirectSound (its stream does not wait)
                @test D.audio_api_setting() == "mme" && first.(D.api_choices(windows = true, available = ["MME", "Windows DirectSound", "Windows WASAPI"])) == ["auto", "wasapi", "mme"]
                @test first.(D.api_choices(windows = true, available = ["MME"])) == ["auto", "mme"]
            end
        end
        # timing of the audio thread: the buffer model, then a dropout while playing goes to the status line
        blk = D.BLOCK / SR
        @test D.buffer_empty(0.0, 0.001, 0.03, 0.15) == (true, 0.15)                             # the write waited: full, whatever was assumed
        e, f = D.buffer_empty(0.15, 0.1, 0.0, 0.15); @test !e && f ≈ 0.05 + blk                  # late, but audio left
        @test D.buffer_empty(0.15, 0.2, 0.0, 0.15) == (true, blk)                                # ran empty
        @test D.buffer_empty(0.15, 0.001, 0.7, 0.15) == (false, 0.15)                            # the card stalled in the write: not our dropout
        @test D.output_races(3.0, 0.02, 0.15) && !D.output_races(3.0, 2.4, 0.57)                 # an output that does not wait
        @test D.drive_db(tanh(2.0)) ≈ 6.0 atol = 0.1
        D.reset!(D.AUDIO_STATS); D.reset!(D.AUDIO_TOTAL); D.AUDIO_SOUNDING[] = false
        eng.playing = true
        @test D.audio_report!(eng) == "" && D.AUDIO_SOUNDING[]                                    # nothing measured yet
        for late in (false, true)
            D.note_block!(D.AUDIO_STATS, 0.2, 0.001, blk / 2, 0.01, 0.5, late, false)
            D.note_block!(D.AUDIO_TOTAL, 0.2, 0.001, blk / 2, 0.01, 0.5, late, false)
        end
        @test D.audio_load(D.AUDIO_STATS) ≈ 50 atol = 10
        @test occursin("200.0", D.audio_report!(eng)) && D.AUDIO_STATS.blocks == 0 && D.AUDIO_TOTAL.late == 1
        eng.playing = false; D.player_stop!(eng.player)
        @test !D.audio_busy(eng) && D.audio_report!(eng) == "" && D.AUDIO_TOTAL.blocks == 0 && !D.AUDIO_SOUNDING[]      # summary logged, totals start anew
    end

    @testset "Loop-Export" begin
        D = DrumMachine
        s = preset("Rock: 8tel"); s.chain = [2]; s.fx = "Hall"; s.fxmix = 0.5; s.master = 0.3
        p = s.patterns[2]; p.grid[2, 1] = 2; p.orn[2, 1] = D.ORN_FLAM   # grace note before the loop point
        L = render_song(s, syn; repeats = 1, loop = true)
        @test size(L, 1) == round(Int, D.song_seconds(s; repeats = 1, countin = 0) * SR)
        y = render_song(s, syn; repeats = 3, countin = 0)          # played through: middle bar = loop
        n = size(L, 1); sh = round(Int, 60 / D.pattern_bpm(s, p) * SR / 4)   # file starts with a 16th pickup
        @test maximum(abs, L .- y[sh+n+1:sh+2n, :]) < 1e-3
        s.loop = true
        @test D.song_seconds(s) ≈ D.song_seconds(s; countin = 0)   # count-in is dropped
        mktempdir() do dir
            p = export_wav(joinpath(dir, "loop.wav"), s, syn; repeats = 1)
            b = read(p)
            @test ltoh(reinterpret(UInt32, b[5:8])[1]) == length(b) - 8   # RIFF size is correct
            @test findfirst(b"smpl", b) === nothing                 # plain WAV, TD-27 rejects extra metadata
            w, fs = WAV.wavread(p)
            @test D.td27_name_warning(joinpath(dir, "Rock 8tel Loop.wav")) == ""
            @test occursin("16", D.td27_name_warning(joinpath(dir, "Funk Ghost Notes Loop.wav")))
            @test occursin("_Click", D.td27_name_warning(joinpath(dir, "Groove_Click.wav")))
            @test size(w, 1) == n && fs == SR                         # file stays readable
            save_song(joinpath(dir, "s.toml"), s)
            @test load_song(joinpath(dir, "s.toml")).loop
        end
        s.human = 0.5                                              # loop with Human: at least 8 bars,
        @test D.loop_repeats(s, 1) == 8 && D.loop_repeats(s, 12) == 12   # so its deviations don't repeat every bar
        @test D.song_seconds(s; repeats = 1) ≈ 8n / SR rtol = 1e-3
    end

    @testset "WAV-Editor" begin
        D = DrumMachine
        fs = 44100
        x = Float32.(0.5 .* sinpi.(2 * 440 .* (0:fs-1) ./ fs))
        w = Wave(hcat(x, -x), fs)
        v = copy(w); D.delete_range!(v, 1:100); @test D.nframes(v) == fs - 100
        v = copy(w); D.crop!(v, 101:200); @test D.nframes(v) == 100 && v.data[1, 1] == w.data[101, 1]
        v = copy(w); D.silence!(v, 1:50); @test all(iszero, v.data[1:50, :]) && v.data[51, 1] == w.data[51, 1]
        v = copy(w); D.fade_in!(v, 1:1); @test v.data[1, 1] == w.data[1, 1]         # 1-sample fade (SEdit threw)
        v = copy(w); D.fade_in!(v, 1:1000; curve = :linear)
        @test v.data[1, 1] == 0 && v.data[1000, 1] == w.data[1000, 1]
        v = copy(w); D.fade_out!(v, fs-999:fs); @test v.data[end, 1] == 0
        v = copy(w); D.normalize!(v, 1:fs; peak_db = 0); @test maximum(abs, v.data) ≈ 1
        v = copy(w); D.gain!(v, 1:fs, -6.0206); @test maximum(abs, v.data) ≈ 0.25 atol = 1e-3
        v = copy(w); D.reverse!(v, 1:fs); @test v.data[1, :] == w.data[end, :]
        v = copy(w); D.insert_silence!(v, 1, 0.5); @test D.nframes(v) == fs + fs ÷ 2 && all(iszero, v.data[1:fs÷2, :])
        v = copy(w); D.prepend_countin!(v; bpm = 120, beats = 4)
        @test D.nframes(v) - fs == 4 * round(Int, 60fs / 120)                       # whole beats (SEdit: one short)
        v = copy(w); c = D.copy_range(v, 1:10); D.paste!(v, 1, c); @test D.nframes(v) == fs + 10
        m = Wave(x, fs); D.paste!(m, 1, hcat(x[1:5], x[1:5])); @test D.nchan(m) == 1 && D.nframes(m) == fs + 5
        v = copy(w); D.set_channels!(v, 1); @test D.nchan(v) == 1
        @test_throws ErrorException D.delete_range!(copy(w), nothing)
        @test_throws ErrorException D.crop!(copy(w), 5:4)
        wi = Wave(hcat(x, x), fs)          # in phase: reverb/echo take the L+R sum as input
        for fx in D.WAVE_FX
            v = copy(wi); D.apply_fx!(v, 1:fs, fx; mix = 0.6, eq = (6, -3, 800, 2))
            @test all(isfinite, v.data)
            fx in ("Hall", "Room", "Echo") && @test D.nframes(v) > fs               # tail added at the end
        end
        v = copy(wi); D.apply_fx!(v, 1:fs÷2, "Hall"); @test D.nframes(v) == fs    # tail rings into the rest
        h = D.History(2); v = copy(w)
        for k in 1:3; D.snapshot!(h, v, "Schritt $k"); D.delete_range!(v, 1:10); end
        @test length(h.undo) == 2                                                   # limit
        hb = D.History(30; maxbytes = 1200)                                         # byte limit: 3 × 400 bytes
        for k in 1:5; D.snapshot!(hb, zeros(Float32, 100, 1), "s$k"); end
        @test length(hb.undo) == 3 && last(hb.undo)[2] == "s5"
        hb = D.History(30; maxbytes = 10); D.snapshot!(hb, zeros(Float32, 100, 1), "big")
        @test length(hb.undo) == 1                                                  # newest step always kept
        @test D.fmt_secs(65.0) == "1:05.000" && D.fmt_secs(119.9996) == "2:00.000"
        @test (D.fmt_time(59.7), D.fmt_time(119.6), D.fmt_time(61)) == ("1:00", "2:00", "1:01")
        # pattern buttons: whole rows of 24, one row at least, 96 at most
        @test D.pattern_buttons.((0, 24, 25, 54, 96, 200)) == (24, 24, 48, 72, 96, 96)
        @test D.undo!(h, v) == "Schritt 3" && D.nframes(v) == fs - 20
        @test D.redo!(h, v) == "Schritt 3" && D.nframes(v) == fs - 30
        mn, mx = D.wave_peaks(w, 1, 1, fs, 500); @test length(mn) == 500 && isapprox(maximum(mx), 0.5; atol = 1e-3)
        mn, mx = D.wave_peaks(w, 1, 1, 10, 500); @test length(mn) == 10           # zoomed in: one bin per frame
        clk = zeros(Float32, 8fs); for b in 0:15; i = b * round(Int, 0.5fs) + 1; clk[i:i+400] .= 0.8f0; end
        @test D.estimate_bpm(Wave(clk, fs)) == 120
        s = preset("Rock: 8tel"); s.fx = "Clean"
        @test D.estimate_bpm(Wave(render_song(s, bp; repeats = 2, countin = 0), SR)) == 100
        mktempdir() do dir
            p = joinpath(dir, "t.wav")
            v = copy(w); D.gain!(v, 1:fs, 12)                                       # beyond full scale
            for bits in (16, 24, 32)
                save_wave(p, v; bits)
                r = load_wave(p)
                @test r.bits == bits && D.nframes(r) == fs && D.nchan(r) == 2
                bits < 32 && @test maximum(abs, r.data) <= 1                        # clamped, no InexactError
            end
            save_wave(p, w; range = 1:100); @test D.nframes(load_wave(p)) == 100
        end
        eng = Engine(preset("Rock: 8tel"), bp)                                      # playback via the engine
        D.preview_play!(eng, w.data, fs; from = 1, to = 1000, loop = true)
        buf = zeros(Float32, 512, 2)
        for _ in 1:6; D.render!(eng, buf); end
        @test eng.preview.on && 1 <= eng.preview.shown[] <= 1001 && maximum(abs, buf) > 0.1
        D.preview_play!(eng, w.data, fs; from = 1, to = 600)
        for _ in 1:3; D.render!(eng, buf); end
        @test !eng.preview.on
        # --- regressions from the review ---
        for bpm in (60, 90, 120, 140), rate in (22050, 44100, 48000)       # never negative / nonsense
            c = zeros(Float32, 12rate); per = round(Int, 60rate / bpm)
            for i in 1:per:length(c)-1000; c[i:i+round(Int, 0.02rate)] .= 0.8f0; end
            b = D.estimate_bpm(Wave(c, rate))
            @test b === nothing || 55 <= b <= 220
        end
        for rate in (22050, 96000)                                          # EQ at the file's own rate
            t = Float32.(0.1 .* sinpi.(2 * 800 .* (0:rate-1) ./ rate))
            v = Wave(t, rate); D.apply_fx!(v, 1:rate, "EQ"; eq = (0, 12, 800, 0))
            g = 20log10(maximum(abs, v.data[rate÷2:end, 1]) / 0.1)
            @test 11 < g < 13
        end
        v = Wave(x, 48000); c = D.copy_range(v, 1:48000)                   # clipboard keeps the rate
        u = Wave(x, fs); D.paste!(u, 1, c; fs = 48000); @test abs(D.nframes(u) - (fs + fs * fs / 48000)) <= 2
        v = Wave(Float32[1 2 3; 4 5 6], fs); D.set_channels!(v, 2); @test v.data == Float32[2 2; 5 5]
        mktempdir() do dir                                                   # formats and channels on load
            p8 = joinpath(dir, "8.wav"); WAV.wavwrite(hcat(x, x), p8; Fs = fs, nbits = 8, compression = WAV.WAVE_FORMAT_PCM)
            @test load_wave(p8).bits == 16
            p3 = joinpath(dir, "3.wav"); WAV.wavwrite(hcat(x, x, x), p3; Fs = fs, nbits = 16, compression = WAV.WAVE_FORMAT_PCM)
            @test D.nchan(load_wave(p3)) == 2
        end
        d96 = rand(Float32, 1000, 2)                                         # short loop at 96 kHz: no OOB
        D.preview_play!(eng, d96, 96000; from = 999, to = 1000, loop = true)
        for _ in 1:4; D.render!(eng, buf); end
        @test eng.preview.on && 999 <= eng.preview.shown[] <= 1001
        @test D.layout_char(D.GLMakie.Keyboard.z) in ('z', 'y')             # QWERTZ-aware shortcut letter
        lay = map((false, true)) do hold                                    # held layout: same result, computed once
            f = D.GLMakie.Figure(size = (400, 200)); hold && D.hold_layout!(f)
            g = f[1, 1] = D.GLMakie.GridLayout()
            ls = [D.GLMakie.Label(g[1, k], "x"^k) for k in 1:3]
            hold && D.release_layout!(f)
            [l.layoutobservables.computedbbox[] for l in ls]
        end
        @test lay[1] == lay[2] && lay[1][1] != lay[1][2]
        docs = D.load_docs()                                                        # docs viewer finds docs/
        lang0 = D.LANG[]
        for (lang, title) in ((:de, "Handbuch"), (:en, "Guide"))                    # every page in both languages
            D.LANG[] = lang; docs = D.load_docs()
            @test docs[1][1:2] == ("guide.md", title) && !any(p -> isempty(p[2]) || occursin("[English]", p[2]), docs[1][3])
            @test all(length(split(p[2], '\n')) <= D.DOC_LINES for d in docs for p in d[3])  # pages fit the window
            @test all(length(d[3]) <= D.CHANGELOG_PAGES + 4 for d in docs)          # so does the list of pages
        end
        D.LANG[] = lang0
        @test all(f -> isfile(joinpath(D.DOCS_DIR, "de", f)), first.(docs))         # none without a translation
        cl = D.changelog_doc()                                                      # changelog: one page per version
        @test cl[1][1:2] == ("CHANGELOG.md", "Changelog") && 1 <= length(cl[1][3]) <= D.CHANGELOG_PAGES
        @test occursin(r"^(Unreleased|\d+\.\d+\.\d+ )", cl[1][3][1][1]) && isempty(D.changelog_doc("nix.md"))
        mktempdir() do dir                                                          # stub: still one page
            f = joinpath(dir, "t.md"); write(f, "# T\r\n\r\n[English](../t.md) | Deutsch\r\n")   # Windows line ends
            @test D.doc_pages(f) == ("T", [(D.L("Übersicht"), "")])
        end
        @test D.split_lines(join(["intro", "", join(["  row $k\n      text" for k in 1:30], '\n')], '\n'), 40) ==
              [join(["intro", "", join(["  row $k\n      text" for k in 1:19], '\n')], '\n'),
               join(["  row $k\n      text" for k in 20:30], '\n')]                   # long table: cut at a row
    end

    @testset "Sprache" begin
        D = DrumMachine
        @test D.locale_lang(Dict("LANG" => "de_DE.UTF-8")) == :de
        @test D.locale_lang(Dict("LANG" => "en_US.UTF-8")) == :en
        @test D.locale_lang(Dict("LC_ALL" => "de_AT.UTF-8", "LANG" => "en_US.UTF-8")) == :de   # LC_ALL wins
        @test D.locale_lang(Dict("LANG" => "C")) == :en
        @test D.locale_lang(Dict{String,String}()) == :en
        old = D.LANG[]
        try
            D.set_lang!(:en)
            @test D.L("Speichern") == "Save"
            @test D.L("Unbekannte Spur {1} ignoriert", "Cowbell") == "Unknown track Cowbell ignored"
            @test D.L("kein Eintrag {1}", 7) == "kein Eintrag 7"                 # fallback: German text
            D.set_lang!(:de)
            @test D.L("Speichern") == "Speichern"
        finally
            D.set_lang!(old)
        end
        mktempdir() do dir                                                      # stored choice wins
            withenv("XDG_CONFIG_HOME" => dir, "LANG" => "de_DE.UTF-8", "LC_ALL" => nothing, "LC_MESSAGES" => nothing) do
                @test D.initial_lang() == :de
                D.save_setting!("language", "en")
                @test D.initial_lang() == :en
            end
        end
        # every L("…") key has an English entry, no German UI text outside L()
        # (run in this process: a second Julia process would cost ~3 s)
        m = Module(); Core.eval(m, :(const ARGS = String[]))
        @test redirect_stdout(devnull) do
            Base.include(m, joinpath(pkgdir(DrumMachine), "tools", "check_i18n.jl"))
        end == (0, 0)
    end

    @testset "AAC" begin
        D = DrumMachine
        if D.has_ffmpeg()
            mktempdir() do dir
                fs = 44100
                x = Float32.(0.3 .* sinpi.(2 * 440 .* (0:2fs-1) ./ fs))
                p = D.save_aac(joinpath(dir, "t.m4a"), Wave(hcat(x, x), fs); range = 1:fs)
                @test filesize(p) > 1000
                info = read(`$(D.FFMPEG_jll.ffprobe()) -v error -show_entries stream=codec_name,channels -of csv=p=0 $p`, String)
                @test strip(info) == "aac,2"
            end
        else
            @test_skip "FFMPEG_jll not available on this platform"
        end
    end

    @testset "Kits laden" begin
        D = DrumMachine
        mktempdir() do dir
            # fake extracted CrocellKit mix: a few hits per instrument at 48 kHz
            src = joinpath(dir, "CrocellKit_Stereo_MIX")
            for (_, insts) in D.CROCELL_MAP, inst in insts
                mkpath(joinpath(src, inst, "samples"))
                for (k, a) in enumerate((0.05, 0.1, 0.2, 0.4, 0.8))
                    y = a .* exp.(-(0:4799) ./ 800) .* sinpi.(2 .* 200 .* (0:4799) ./ 48000)
                    WAV.wavwrite(hcat(y, y), joinpath(src, inst, "samples", "hit$k.wav"); Fs = 48000, nbits = 16, compression = WAV.WAVE_FORMAT_PCM)
                end
            end
            msgs = String[]
            dest = joinpath(dir, "kits", "CrocellKit")
            D.build_crocell(; src, dest, log = m -> push!(msgs, m))
            @test isfile(joinpath(dest, "kit.toml")) && isfile(joinpath(dest, "LICENSE.txt"))
            @test !isdir(dest * ".building")                                   # built atomically
            mkpath(dest * ".building"); cp(joinpath(dest, "kit.toml"), joinpath(dest * ".building", "kit.toml"))   # interrupted rebuild
            @test_throws ErrorException D.build_kit(joinpath(dir, "Z"), "Z", ["Kick" => [() -> error("x")]];
                                                    header = "", license = "", log = _ -> nothing)
            @test !isdir(joinpath(dir, "Z.building")) && !isdir(joinpath(dir, "Z"))   # failed build leaves nothing
            @test any(occursin("12/12", m) for m in msgs) && occursin("CrocellKit", msgs[end])
            withenv("DRUMMACHINE_KIT_DIR" => joinpath(dir, "kits")) do      # found in the user kit dir
                @test joinpath(dir, "kits") in D.kit_dirs()
                # listing reads no samples; a kit is loaded once and then taken from the cache
                es = kit_entries([joinpath(dir, "kits")])
                @test [e.name for e in es] == ["CrocellKit", "808 (Synth)", "909 (Synth)", "Taiko (Synth)"]   # .building ignored
                k1 = get_kit(es[1]); @test get_kit(es[1]) === k1
                @test k1.name == "CrocellKit" && all(length(l) == 5 for l in k1.layers)
                touch(joinpath(dest, "kit.toml")); sleep(0.01)
                @test get_kit(es[1]) !== k1                                     # kit.toml changed
                write(joinpath(dest, "kit.toml"), "name = [")                   # broken file
                k3 = @test_logs (:warn,) match_mode = :any get_kit(es[1])
                @test k3.name == "CrocellKit" && length(k3.layers[1]) == 1     # synth fallback
            end
            # download with progress (file:// URL instead of the 561 MB archive)
            blob = joinpath(dir, "blob.bin"); write(blob, rand(UInt8, 3_000_000))
            got = D.fetch_file("file://" * blob, joinpath(dir, "cache", "blob.bin"), "Test"; log = m -> push!(msgs, m))
            @test read(got) == read(blob) && !isfile(got * ".part")
            # unpacking with bsdtar from LibArchive_jll (zip made by bsdtar itself)
            zip = joinpath(dir, "t.zip")
            mkpath(joinpath(dir, "sub")); cp(blob, joinpath(dir, "sub", "blob.bin"))
            cd(() -> Base.run(`$(D.bsdtar()) -a -cf $zip sub/blob.bin`), dir)
            mkpath(joinpath(dir, "x")); touch(joinpath(dir, "x", "extra"))
            # a Windows path as pattern (backslash) must still find the file (kit builds on Windows)
            @test read(joinpath(D.extract(zip, joinpath(dir, "x"), ["sub\\blob.bin"]), "sub", "blob.bin")) == read(blob)
            @test isfile(joinpath(dir, "x", "extra"))                          # merged into the folder
            # a finished kit from a zip ("Taiko 2"): replaces an older one, a zip without kit.toml leaves it alone
            kz = joinpath(dir, "kit.zip")
            cd(() -> Base.run(`$(D.bsdtar()) -a -cf $kz kit.toml LICENSE.txt Kick`), joinpath(dir, "kits", "CrocellKit"))
            t2 = joinpath(dir, "kits", "Taiko2"); mkpath(t2); touch(joinpath(t2, "old"))
            D.build_taiko2(; src = kz, dest = t2, log = _ -> nothing)
            @test sort(readdir(t2)) == ["Kick", "LICENSE.txt", "kit.toml"]
            @test_throws ErrorException D.build_taiko2(; src = zip, dest = t2, log = _ -> nothing)
            @test isfile(joinpath(t2, "kit.toml")) && !isdir(t2 * ".building")
            bad = joinpath(dir, "bad.zip"); write(bad, "no zip")
            @test_throws Exception D.extract(bad, joinpath(dir, "y"))
            @test isempty(readdir(joinpath(dir, "y")))                         # nothing half-written left
            # lock file across processes: held by a running process -> not run; stale -> taken over
            lk = joinpath(dir, "k.lock")
            write(lk, Sys.iswindows() ? "4" : "1")                              # always running: System on Windows, init elsewhere
            @test D.with_pidlock(() -> nothing, lk) == false
            write(lk, "4194305")                                                # above any pid_max
            @test D.with_pidlock(() -> nothing, lk) == true && !isfile(lk)
            # automatic download only with auto_kits = true, never with DRUMMACHINE_NO_KIT_DOWNLOAD
            withenv("XDG_CONFIG_HOME" => joinpath(dir, "cfg"), "XDG_CACHE_HOME" => joinpath(dir, "cache"),
                    "DRUMMACHINE_NO_KIT_DOWNLOAD" => nothing) do
                calls = String[]                                                # failed build: done called, not building
                ok = @test_logs (:warn,) match_mode = :any D.fetch_kit(("T", "1 MB", (; log, kw...) -> error("net"), true, ["T"]),
                                                                        _ -> nothing, n -> push!(calls, n))
                @test ok && calls == ["T"] && !D.kit_building("T")
                @test D.kit_progress("T").state === :failed && occursin("net", D.kit_progress("T").msg)
                row = D.kit_row_state(("T", "1 MB", nothing, true, ["T"]), Set{String}())
                @test row[3] && occursin("net", row[4])                         # kit window: failed, with reason
                @test D.kit_row_state(("T", "1 MB", nothing, true, ["T"]), Set(["T"]), 1.0, 2.0)[5] == D.L("Sicher? {1}", "1 MB")
                @test D.phase_frac(:download, 0.5) == 0.25 && D.phase_frac(:build, 1) == 1.0
                @test !D.auto_kits_enabled()                                    # default: off
                @test length(D.on_demand_kits()) == length(D.missing_kits())   # all in the kit menu
                D.save_setting!("auto_kits", true)
                @test D.auto_kits_enabled()
                withenv("DRUMMACHINE_NO_KIT_DOWNLOAD" => "1") do
                    @test !D.auto_kits_enabled() && D.auto_fetch_kits!(println, println) === nothing
                end
            end
        end
    end

    @testset "Kit-Menü" begin
        D = DrumMachine; M = D.GLMakie.Makie
        names = ["BlackPearl", "Zeta", "FX One", "FX Two", "FX Three", "No Family", "Taiko", "808 (Synth)", "Taiko (Synth)", "Taiko 2"]
        g = D.kit_groups(names, [("DRSKit", "2,8 GB", nothing, false, ["DRSKit"])])
        @test first.(g) == [D.L("Schlagzeug"), "FX", "Synthesizer", "Taiko", D.L("Zum Herunterladen")]
        @test [k[2] for k in g[1].second] == ["BlackPearl", "No Family", "Zeta"]
        @test [k[2] for k in g[4].second] == ["Taiko", "Taiko 2", "Taiko (Synth)"]
        @test g[5].second == [(D.L("{1} (laden, {2})", "DRSKit", "2,8 GB"), "DRSKit", true)]
        cells, heads, w, h = D.kit_layout(g, 1000)           # two columns, all inside, none on top of another
        @test length(cells) == 11 && length(heads) == 5 && length(unique(c[4].origin[1] for c in cells)) == 2
        @test all(c -> c[4].origin[1] >= 0 && c[4].origin[2] >= 0 && all(c[4].origin .+ c[4].widths .<= (w, h)), cells)
        @test allunique(c[4].origin for c in cells)
        @test D.kit_layout(g, h - 1)[4] < h                  # too high: more columns
        fig = D.Figure(size = (900, 700))
        kp = D.kit_picker!(fig, fig[1, 1], names, [], "Zeta")
        picks = []; M.on(p -> push!(picks, p), kp.pick)
        ev = M.events(fig)
        press(x, y) = (ev.mouseposition[] = (x, y); ev.mousebutton[] = M.MouseButtonEvent(M.Mouse.left, M.Mouse.press);
                       ev.mousebutton[] = M.MouseButtonEvent(M.Mouse.left, M.Mouse.release))
        kp.show!(); @test kp.open[]
        a = only(s for s in fig.scene.children if s.visible[] && s.viewport[] != fig.scene.viewport[]).viewport[]
        c = first(c for c in D.kit_layout(D.kit_groups(names), 1000)[1] if c[2] == "Taiko 2")[4]
        press(Float64.(a.origin .+ c.origin .+ c.widths ./ 2)...)
        @test picks == [("Taiko 2", false)] && !kp.open[]
        kp.show!(); press(1.0, 1.0)                          # a click beside it only closes it
        @test length(picks) == 1 && !kp.open[]
        # presets: by the word before the colon, every preset once; whole groups flow over the columns
        g = D.preset_groups()
        @test sort([e[2] for (_, es) in g for e in es]) == sort(PRESET_NAMES)
        @test ("Linear", "Funk: Linear", false) in Dict(g)["Funk"] && "Leer" in first.(Dict(g)[D.L("Weitere")])
        cells, heads, w, h = D.flow_layout(g, 585)
        @test h <= 585 && w <= 1300 && length(cells) == length(PRESET_NAMES) && length(heads) == length(g)
        @test allunique(c[4].origin for c in cells) && all(c -> all(c[4].origin .>= 0) && all(c[4].origin .+ c[4].widths .<= (w, h)), cells)
        g = D.song_groups(["b", "A", "Shuffle"], ["b", "A"])
        @test g == [D.L("Eigene Songs") => [("A", "A", false), ("b", "b", false)], D.L("Beispiel-Songs") => [("Shuffle", "Shuffle", false)]]
        # more songs than fit: the wheel scrolls to the last one
        many = [lpad(i, 3, '0') for i in 1:300]
        fig = D.Figure(size = (900, 700)); sp = D.picker!(fig, fig[1, 1], () -> D.song_groups(many, many), "x"; width = 200)
        got = []; M.on(p -> push!(got, p[1]), sp.pick); ev = M.events(fig); sp.show!()
        a = only(s for s in fig.scene.children if s.visible[] && s.viewport[] != fig.scene.viewport[]).viewport[]
        c = only(c for c in D.kit_layout(D.song_groups(many, many), 1)[1] if c[2] == "300")[4]
        ev.mouseposition[] = Float64.(Tuple(a.origin .+ (c.origin[1] + 10, 20)))
        ev.scroll[] = (0.0, -1000.0)
        press(a.origin[1] + c.origin[1] + 10.0, a.origin[2] + c.origin[2] + 10.0)
        @test got == ["300"] && a.origin[2] >= 0 && a.origin[2] + a.widths[2] <= 700
        # right click twice removes an own song: asked first, moved to the folder "deleted", list stays open
        @test issubset(D.EXAMPLE_SONGS, D.songs_in(D.SONG_DIR)) && !any(in(D.EXAMPLE_SONGS), D.own_songs(D.SONG_DIR))
        mktempdir() do dir
            foreach(n -> write(joinpath(dir, n * ".toml"), n), ("A", "B", "C"))
            asked = []
            remove(n, sure) = (push!(asked, (n, sure)); sure && D.remove_song(n, dir); n != "C")
            fig = D.Figure(size = (900, 700)); list() = D.song_groups(D.songs_in(dir), D.own_songs(dir))
            sp = D.picker!(fig, fig[1, 1], list, "x"; width = 200, remove); got = []; M.on(p -> push!(got, p[1]), sp.pick)
            ev = M.events(fig); sp.show!()
            function click(name, button)
                a = only(s for s in fig.scene.children if s.visible[] && s.viewport[] != fig.scene.viewport[]).viewport[]
                c = only(c for c in D.kit_layout(list(), 1000)[1] if c[2] == name)[4]
                ev.mouseposition[] = Float64.(Tuple(a.origin .+ c.origin .+ c.widths ./ 2))
                ev.mousebutton[] = M.MouseButtonEvent(button, M.Mouse.press); ev.mousebutton[] = M.MouseButtonEvent(button, M.Mouse.release)
            end
            R, left = M.Mouse.right, M.Mouse.left
            click("A", R); click("A", left); click("A", R); click("B", R)        # asked, taken back, asked, other song asked
            @test sp.open[] && isempty(got) && D.songs_in(dir) == ["A", "B", "C"]
            click("B", R); click("C", R); click("C", R)                          # B removed; C must not be removed: never sure
            @test sp.open[] && D.songs_in(dir) == ["A", "C"] && readdir(joinpath(dir, "deleted")) == ["B.toml"]
            @test asked == [("A", false), ("A", false), ("B", false), ("B", true), ("C", false), ("C", false)]
            write(joinpath(dir, "B.toml"), "new"); D.remove_song("B", dir)       # the earlier file of that name stays
            @test read(joinpath(dir, "deleted", "B.toml"), String) == "B" && read(joinpath(dir, "deleted", "B 2.toml"), String) == "new"
            click("A", left)
            @test got == ["A"] && !sp.open[]
        end
    end

    @testset "Desktop-Symbol" begin
        D = DrumMachine
        e = D.desktop_entry("/opt/j ulia/julia", ["-e", "using X; X.run()"], "/i.png")
        @test occursin("Exec=\"/opt/j ulia/julia\" -e \"using X; X.run()\"", e) && occursin("Icon=/i.png", e)
        ico = D.ico_bytes(UInt8[1, 2, 3], 256)
        @test ico[1:6] == [0, 0, 1, 0, 1, 0] && ico[7] == 0 && ico[end-2:end] == [1, 2, 3]
        # the icon starts run.jl of the package: code without double quotes, the file is there
        args = D.launch_args()
        @test args[end-2:end] == [D.LAUNCH_CODE, "--", "--splash"] && !occursin('"', D.LAUNCH_CODE)
        @test basename(Core.eval(Main, Meta.parse(replace(D.LAUNCH_CODE, "include(" => "identity("; count = 1)))) == "run.jl"
        D.install_kind() === :checkout && mktempdir() do dir    # a checkout that is its own environment starts through its script
            script = joinpath(dir, Sys.iswindows() ? "start_drum.bat" : "start_drum.sh")
            @test D.start_script(dir, dir) === nothing                                   # no script there
            touch(script)
            @test D.start_script(dir, dir) == script && D.start_script(dir, homedir()) === nothing
        end
        # start helpers: language, only one running program (lock file with a live Julia's id), loading window text
        S = D.DrumStart
        mktempdir() do dir
            env = Dict("XDG_CONFIG_HOME" => dir, "LANG" => "de_DE.UTF-8")
            @test S.lang(env) == :de
            mkpath(joinpath(dir, "DrumMachine")); write(joinpath(dir, "DrumMachine", "settings.toml"), "bpm = 1\nlanguage = \"en\"\n")
            @test S.lang(env) == :en
            if !Sys.iswindows() && !haskey(ENV, S.CLAIM_VAR)
                f = joinpath(dir, "run.pid")
                write(f, "1"); @test !S.held_by_other(f)                               # another program's id: free
                @test S.julia_alive(getpid()) && !S.julia_alive(999_999_999)
                @test S.claim_instance(f) && read(f, String) == string(getpid()) && S.claim_instance(f)   # claimed, asked again
                S.release_instance(f); @test !isfile(f) && !haskey(ENV, S.CLAIM_VAR)
            end
        end
        ps = S.splash_script("lädt\nit's", "T", 7)
        @test occursin("\$l.Text = 'lädt' + [Environment]::NewLine + 'it''s'", ps) && occursin("-Id 7 ", ps)
        # sysimage build: step, time and the share of the last build's time; the window reads them from a file
        @test occursin("\$s = ''", ps) && occursin("\$s = 'C:\\t\\status.txt'", S.splash_script("a\nb\nc", "T", 7; status = "C:\\t\\status.txt"))
        pc, tx = S.build_progress(3, 400, 0)
        @test pc == -1 && length(split(tx, '\n')) == 3 && occursin(" 3 ", tx) && occursin(" 6 min", tx)
        @test first(S.build_progress(2, 300, 600)) == 50 && first(S.build_progress(3, 900, 600)) == 99
        @test S.splash_status!(nothing, 5, "x") === nothing
        # update of a git checkout: up to date, pulled, without git
        git = Sys.which("git")
        git === nothing || mktempdir() do dir
            g(d, a...) = run(pipeline(`$git -C $d -c user.name=t -c user.email=t@t.invalid -c commit.gpgsign=false $a`; stdout = devnull, stderr = devnull))
            up, co = mkpath(joinpath(dir, "up")), joinpath(dir, "co")
            g(up, "init", "-q"); write(joinpath(up, "Project.toml"), "version = \"1.0.0\"\n")
            g(up, "add", "."); g(up, "commit", "-q", "-m", "a"); g(dir, "clone", "-q", up, co)
            head() = strip(read(`$git -C $co rev-parse --short HEAD`, String))
            @test D.update_checkout(co) == D.L("DrumMachine ist aktuell ({1}).", "1.0.0 (" * head() * ")")
            write(joinpath(up, "Project.toml"), "version = \"1.0.1\"\n"); g(up, "commit", "-q", "-am", "b")
            msg = D.update_checkout(co)
            @test msg == D.L("Update auf {1} geladen, gilt ab dem nächsten Start.", "1.0.1 (" * head() * ")")
            @test occursin("git pull", D.update_checkout(co; git = nothing)) && occursin("git pull", D.update_checkout(dir))
        end
        ps = D.shortcut_script(["C:\\it's\\D.lnk"], "C:\\j.exe", ["--project=C:\\a b"], "C:\\i.ico", "C:\\a b")
        @test occursin("CreateShortcut('C:\\it''s\\D.lnk')", ps) && occursin("'\"--project=C:\\a b\"'", ps)
    end

    @testset "Song-Ordner" begin
        D = DrumMachine
        @test !D.songs_writable(joinpath(DEPOT_PATH[1], "packages", "DrumMachine", "AbCd1", "songs"))   # Pkg install
        mktempdir() do dir
            withenv("DRUMMACHINE_SONG_DIR" => nothing, "XDG_CONFIG_HOME" => joinpath(dir, "cfg")) do
                # git checkout: songs/ as before; Pkg install: data dir
                @test D.song_dir() == (D.songs_writable(D.SONG_DIR) ? D.SONG_DIR : joinpath(D.data_dir(), "songs"))
                D.save_setting!("song_dir", joinpath(dir, "mine"))          # own folder from the settings
                @test D.song_dir() == joinpath(dir, "mine") && isdir(D.song_dir())
                withenv(() -> @test(D.song_dir() == joinpath(dir, "own")), "DRUMMACHINE_SONG_DIR" => joinpath(dir, "own"))
                # exports: song folder unless export_dir is set; the environment variable wins
                withenv("DRUMMACHINE_EXPORT_DIR" => nothing) do
                    @test D.export_dir() == D.song_dir()
                    D.save_setting!("export_dir", joinpath(dir, "exp"))
                    @test D.export_dir() == joinpath(dir, "exp") && isdir(D.export_dir())
                    touch(joinpath(dir, "afile"))                            # folder cannot be created: song folder
                    D.save_setting!("export_dir", joinpath(dir, "afile", "x"))
                    @test (@test_logs (:warn,) D.export_dir()) == D.song_dir()
                    D.save_setting!("export_dir", joinpath(dir, "exp"))
                end
                withenv(() -> @test(D.export_dir() == joinpath(dir, "envexp")), "DRUMMACHINE_EXPORT_DIR" => joinpath(dir, "envexp"))
                @test !D.quit_confirm()                                     # STOPP quits without asking by default
                D.save_setting!("quit_confirm", true)
                @test D.quit_confirm()
            end
            withenv("DRUMMACHINE_SONG_DIR" => joinpath(dir, "own")) do   # e.g. installed read-only
                @test D.song_dir() == joinpath(dir, "own") && isdir(D.song_dir())
                save_song(joinpath(D.song_dir(), "Mein Groove.toml"), preset("Rock: 8tel"))
                names = D.list_songs()
                @test "Mein Groove" in names && "Rock 8tel" in names   # own songs + examples
                @test D.song_file("Rock 8tel") == joinpath(D.SONG_DIR, "Rock 8tel.toml")
                @test D.song_file("Mein Groove") == joinpath(dir, "own", "Mein Groove.toml")
            end
            # layout of Pkg: folder writable, shipped files read-only
            ro = joinpath(dir, "ro"); mkpath(ro); f = joinpath(ro, "a.toml"); write(f, "x")
            @test D.songs_writable(ro)
            chmod(f, 0o444)
            @test !D.songs_writable(ro) || Sys.iswindows() || get(ENV, "USER", "") == "root"
            chmod(f, 0o644)
        end
    end

    @testset "Datei-Dialog" begin
        # fake zenity and kdialog (shell scripts, not on Windows): never a real dialog
        Sys.iswindows() || mktempdir() do bin
            fake = joinpath(bin, "zenity"); kd = joinpath(bin, "kdialog")
            write(fake, "#!/bin/sh\necho /x/y.toml\n"); write(kd, "#!/bin/sh\necho /k/z.toml\n")
            chmod(fake, 0o755); chmod(kd, 0o755)
            withenv("PATH" => bin * ":" * ENV["PATH"], "XDG_CURRENT_DESKTOP" => nothing) do
                @test DrumMachine.pick_song_file() == "/x/y.toml"
                write(fake, "#!/bin/sh\nexit 1\n")
                @test DrumMachine.pick_song_file() == ""                  # cancel
            end
            withenv("PATH" => bin * ":" * ENV["PATH"], "XDG_CURRENT_DESKTOP" => "KDE") do   # KDE: kdialog first
                @test DrumMachine.dialog_prog() == "kdialog" && DrumMachine.pick_song_file() == "/k/z.toml"
            end
        end
    end

    @testset "Timing" begin
        s = preset("Rock: 16tel"); s.bpm = 120
        @test sum(step_samples(s, k) for k in 0:15) ≈ 2SR      # 4 quarters at 0.5 s
        s.swing = 0.66
        @test step_samples(s, 0) > step_samples(s, 1)
        @test sum(step_samples(s, k) for k in 0:15) ≈ 2SR      # swing does not change the bar length
        # Auto: 8th groove swings on 8ths, 16th groove on 16ths
        p8 = pattern_from_rows(Dict("HiHat" => "x.x.x.x.x.x.x.x."))
        p16 = pattern_from_rows(Dict("HiHat" => "xxxxxxxxxxxxxxxx"))
        on8 = cumsum([step_samples(s, k, p8) for k in 0:15])
        @test on8[2] / (on8[4] - on8[2]) ≈ 0.66 / 0.34          # "+" moves later
        @test step_samples(s, 0, p16) > step_samples(s, 1, p16)
        s.swing_on = 8
        @test step_samples(s, 0, p16) == step_samples(s, 1, p16)
        @test sum(step_samples(s, k, p16) for k in 0:15) ≈ 2SR
        # odd step count: the incomplete swing pair plays straight, the bar keeps its length
        base = 60 / 120 / 4 * SR; s.swing = 2 / 3
        @test sum(step_samples(s, k, Pattern(14)) for k in 0:13) ≈ 14base
        s.swing_on = 16
        @test sum(step_samples(s, k, Pattern(7)) for k in 0:6) ≈ 7base
        # triplet grid: default = exact triplets, swing shifts the third triplet
        t = Song(bpm = 120, steps_per_beat = 3)
        @test t.swing == 2 / 3
        @test step_samples(t, 0) ≈ step_samples(t, 1) ≈ step_samples(t, 2)
        t.swing = 0.75
        @test step_samples(t, 0) + step_samples(t, 1) ≈ 0.75 * 0.5SR
        @test sum(step_samples(t, k) for k in 0:11) ≈ 2SR
        t.swing = 0.6
        @test sum(step_samples(t, k, Pattern(10)) for k in 0:9) ≈ 10 * 0.5SR / 3    # incomplete triplet group
        # 32nd grid: 8 steps per beat, swing on 16ths moves the second 16th (steps 3–4) later
        z = Song(bpm = 120, steps_per_beat = 8, swing_on = 16)
        z.swing = 0.6
        @test step_samples(z, 0) == step_samples(z, 1) > step_samples(z, 2) == step_samples(z, 3)
        @test step_samples(z, 0) + step_samples(z, 1) ≈ 0.6 * 0.25SR
        @test sum(step_samples(z, k) for k in 0:31) ≈ 2SR
        # Human: 0 = exact grid; 1 = each hit at most ±10 ms off, early and late; the timing
        # wanders (neighbouring hits correlated), hits on one step keep together, hi-hat beats
        # louder than the 16ths between them; level within ±3 dB times the spread of the level
        D = DrumMachine
        h = Song(bpm = 120, patterns = [pattern_from_rows(Dict("HiHat" => "x"^16, "Kick" => "X...x...X...x...",
                                                               "Snare" => "..o.x.....o.X..."); steps = 16)])
        bytrack(x) = sort(x[1]; by = e -> (e[2], e[1]))
        exact = bytrack(DrumMachine.song_hits(h; repeats = 8, countin = 0, click = false))
        h.human = 1.0
        hum = bytrack(DrumMachine.song_hits(h; repeats = 8, countin = 0, click = false))
        @test length(hum) == length(exact) && all(a[2:3] == b[2:3] for (a, b) in zip(hum, exact))
        dt = [(a[1] - b[1]) / SR * 1000 for (a, b) in zip(hum, exact)]
        @test all(abs.(dt) .<= 10.05) && any(dt .< -1) && any(dt .> 1)
        db = [20log10(a[4]) for a in hum]
        @test all(-3 * 1.3 - 3.01 .<= db .<= 3 * 1.3 + 0.01) && all(e[4] == 1 for e in exact)
        hh = D.track_index("HiHat"); kick = D.track_index("Kick")
        ih = [k for k in eachindex(hum) if hum[k][2] == hh && hum[k][3] == 2]
        x = dt[ih]; m = sum(x) / length(x)
        corr1 = sum((x[1:end-1] .- m) .* (x[2:end] .- m)) / sum((x .- m) .^ 2)
        step(k) = round(Int, exact[k][1] / (SR / 8))                               # 16ths at 120 BPM
        kt = Dict(step(k) => dt[k] for k in eachindex(hum) if hum[k][2] == kick)
        both = [dt[k] - kt[step(k)] for k in ih if haskey(kt, step(k))]
        sd(v) = sqrt(sum((v .- sum(v) / length(v)) .^ 2) / length(v))
        beat = [db[k] for k in ih if step(k) % 4 == 0]; e_a = [db[k] for k in ih if isodd(step(k))]
        @test corr1 > 0.3 && sd(both) < sqrt(2) * sd(x) && sum(beat) / length(beat) > sum(e_a) / length(e_a) + 1.5
        h.human = 2.0                                                              # 200 %: twice the spread
        h2 = bytrack(DrumMachine.song_hits(h; repeats = 8, countin = 0, click = false))
        dt2 = [(a[1] - b[1]) / SR * 1000 for (a, b) in zip(h2, exact)]
        @test all(abs.(dt2) .<= 20.05) && any(abs.(dt2) .> 10.5)
        # Feel: fixed offset per track, also without Human, never before the start
        f = preset("Rock: 16tel"); f.bpm = 120; sn = D.track_index("Snare")
        ref = bytrack(DrumMachine.song_hits(f; repeats = 1, countin = 0, click = false))
        f.tracks[sn].feel = 10; f.tracks[hh].feel = -5
        fh = bytrack(DrumMachine.song_hits(f; repeats = 1, countin = 0, click = false))
        fd = [(a[2], round((a[1] - b[1]) / SR * 1000; digits = 1)) for (a, b) in zip(fh, ref)]
        @test unique(d for (t, d) in fd if t == sn) == [10.0] && unique(d for (t, d) in fd if t == kick) == [0.0]
        @test unique(d for (t, d) in fd if t == hh) == [0.0, -5.0] && all(a[4] == 1 for a in fh)
    end

    @testset "Log" begin
        D = DrumMachine
        mktempdir() do dir
            f = joinpath(dir, "log", "drummachine.log")
            D.logev("not written")                                         # no program logger: nothing
            l = D.start_log!(path = f, max = 2000)
            try
                @test D.LOGGER[] === l && D.start_log!(path = f) === l      # only once
                D.logev("kit loaded"; name = "X", seconds = 0.5)
                @warn "something odd" value = 3
                try error("boom") catch e; @error "it failed" exception = (e, catch_backtrace()) end
                txt = read(f, String)
                @test occursin("INFO   start: program", txt) && occursin("version=", txt)
                @test occursin("INFO   kit loaded  name=X  seconds=0.5", txt)
                @test occursin(r"WARN   something odd  value=3  \(runtests.jl:\d+\)", txt)
                @test occursin("ERROR  it failed", txt) && occursin("boom", txt)
                for i in 1:60; D.logev("event $i"; pad = "x"^40); end           # beyond 2000 bytes
                @test isfile(f * ".1") && filesize(f) < 2000 && occursin("event 60", read(f, String))
                tail = D.log_tail(path = f, lines = 30)                         # for "Log kopieren": the end, across both files
                @test count(==('\n'), tail) == 29 && endswith(tail, "pad=" * "x"^40) && occursin("event 40", tail)
                @test D.log_tail(path = joinpath(dir, "none.log")) == "" && occursin("drummachine.log", D.copy_log(nothing; text = "")) &&
                      occursin("none.log", D.open_log(joinpath(dir, "none.log")))
            finally
                D.stop_log!()
            end
            @test D.LOGGER[] === nothing && !(D.global_logger() isa D.DMLogger)
            @test !isempty(D.info_text(:de)) && occursin("drummachine.log", D.info_text(:en))
        end
    end

    @testset "MIDI" begin
        D = DrumMachine
        id(m, n) = haskey(m, n) ? D.TRACK_IDS[m[n]] : nothing
        m = D.midi_note_map(Dict{String,Any}())                  # TD-27 table, GM as fallback
        @test [id(m, n) for n in (36, 38, 40, 37, 47, 58, 26, 22, 44, 52, 51, 59, 53, 35, 41, 60, 48)] ==
              ["Kick", "Snare", "Snare", "Rim", "Tom2", "FloorTom", "HHOpen", "HiHat", "HHPedal", "Crash",
               "Ride", "RideCrash", "RideBell", "Kick", "FloorTom", nothing, "Tom"]
        m = D.midi_note_map(Dict("midi_map" => Dict("38" => "Rim", "60" => "Crash", "36" => "off", "x" => "Kick")))
        @test id(m, 38) == "Rim" && id(m, 60) == "Crash" && id(m, 36) === nothing && id(m, 40) == "Snare"
        hh, sn, kk = D.track_index("HiHat"), D.track_index("Snare"), D.track_index("Kick")
        c = D.midi_config(Dict("midi_ghost" => 30, "midi_accent" => 100, "midi_offset_ms" => 12,
                               "midi_levels" => Dict("HiHat" => [36, 66], "Snare" => [50, 40], "x" => [1, 2])))
        @test [D.velocity_level(v, c, sn) for v in (1, 29, 30, 99, 100, 127)] == [1, 1, 2, 2, 3, 3]
        @test [D.velocity_level(v, c, hh) for v in (35, 36, 65, 66)] == [1, 2, 2, 3]   # own thresholds
        d = D.midi_config(Dict{String,Any}())
        @test (d.ghost, d.accent, d.offset_ms, c.offset_ms) == (45, 105, 0.0, 12.0)
        # calibration: hi-hat played loud/soft as on the TD-27 (edge 66-127, bow 33-60), snare with
        # ghosts, kick only normal, toms too few hits
        cal = vcat([(hh, v, 3) for v in 66:4:126], [(hh, v, 2) for v in 33:2:60], [(hh, 13, 2)],
                   [(sn, v, 2) for v in 46:3:82], [(sn, v, 1) for v in (23, 27, 31, 36)],
                   [(kk, v, 2) for v in 38:3:83], [(D.track_index("Tom"), 120, 2)])
        new = D.calibrate_levels(cal, d)
        @test sort!(collect(keys(new))) == sort!([hh, sn, kk])
        @test new[hh][1] <= 33 && 61 <= new[hh][2] <= 66                    # soft = normal, loud = accent
        @test 37 <= new[sn][1] <= 46 && new[sn][2] == 105 && new[kk] == (38, 105)
        mis(t) = count(h -> h[1] == t && D.velocity_level(h[2], new[t]...) != h[3], cal)
        @test mis(hh) <= 1 && mis(sn) == 0 && mis(kk) == 0
        @test D.level_boundary([10, 20, 30], [70, 80]) == 48                # gap: middle of the medians 20 and 75
        # whole take: hits 20 ms late -> offset +20; a stray hit far off does not count for the levels
        late = [(h..., 20.0 + isodd(i)) for (i, h) in enumerate(cal)]
        lv, off, med = D.calibrate(vcat(late, [(sn, 127, 1, 140.0)]), c)
        @test 20 <= med <= 21 && off == round(12 + med; digits = 1)         # 12 ms set before
        @test delete!(copy(lv), D.track_index("HHOpen")) == D.calibrate_levels(cal, c)
        @test D.calibrate(cal[1:10] .|> h -> (h..., 2.0), d)[2] === nothing   # too few hits, too small
        @test lv[D.track_index("HHOpen")] == lv[hh]                         # one cymbal: both hi-hat tracks
        ep = preset("Einmessen").patterns[1]                                 # open hi-hat counts where the hi-hat is
        @test D.cal_target(ep, D.track_index("HHOpen"), 1) == (hh, 3) && D.cal_target(ep, sn, 1) === nothing
        # a take: wait for the first hit, warm-up, measuring, ends after a pause or without any hit
        tk = D.CalTake(100.0, 24.0)
        @test D.cal_phase(tk, 150) == :wait && D.cal_end_reason(tk, 150) === nothing
        @test D.cal_end_reason(tk, 100 + D.CAL_WAIT_S + 1) == :timeout
        D.cal_add!(tk, 200, hh, 100, 3, 10.0)                                # first hit: warm-up
        @test D.cal_phase(tk, 210) == :warmup && D.cal_end_reason(tk, 222) === nothing
        for i in 0:39; D.cal_add!(tk, 225 + 0.2i, isodd(i) ? hh : sn, 60, 2, 15.0); end
        @test count(h -> h.measured, tk.hits) == 40 && !tk.hits[1].measured
        @test D.cal_end_reason(tk, 233 + D.CAL_IDLE_S - 1) === nothing && D.cal_end_reason(tk, 233 + D.CAL_IDLE_S + 1) == :pause
        res = D.cal_result(tk, d)
        @test length(res.hits) == 40 && res.offset == 15.0 && D.cal_hit_rate(res.hits, sn, (45, 105)) == 1
        @test D.bar_seconds(preset("Einmessen"), preset("Einmessen").patterns[1]) == 3.0   # 4/4 at 80 BPM
        # recording into a new song: bar and step from the engine position, equal bars share a pattern
        rt = D.RecTake(120, 4, 16, 1000.0, 50.0)                          # step = 5512.5 samples
        sl = rt.steplen
        @test D.rec_cell(rt, 1000 + 17sl + 100) == (1, 2, 1000 * 100 / SR) && D.rec_cell(rt, 1000 - 0.4sl)[1:2] == (0, 1)
        @test D.rec_add!(rt, 51, 1000 - 3sl, hh, 90, 3) === nothing && rt.t_first == 0   # before the first bar
        @test D.rec_phase(rt) == :wait && D.rec_end_reason(rt, 50 + D.CAL_WAIT_S + 1) == :timeout
        groove(bar) = [(bar * 16 + s, hh, isodd(s ÷ 2) ? 3 : 2) for s in 0:2:14]
        for b in 2:5, (g, t, l) in vcat(groove(b), b == 4 ? [(b * 16 + 12, sn, 2)] : Tuple{Int,Int,Int}[])
            D.rec_add!(rt, 60 + b, 1000 + g * sl + 30, t, 70, l)
        end
        D.rec_add!(rt, 66, 1000 + (5 * 16 + 4) * sl, hh, 120, 1)            # same cell again, softer: louder stays
        @test D.rec_phase(rt) == :rec && D.rec_bars(rt) == 4 && D.rec_end_reason(rt, 66 + D.REC_IDLE_S + 1) == :pause
        song, info = D.rec_song(rt; name = "R", kit = "BlackPearl")
        @test song.chain == [1, 1, 2, 1] && length(song.patterns) == 2 && song.patterns[1].steps == 16
        @test song.patterns[1].grid[hh, 1:2:16] == UInt8[2, 3, 2, 3, 2, 3, 2, 3] && song.patterns[2].grid[sn, 13] == 2
        @test (info.bars, info.patterns, info.merged) == (4, 2, 0) && song.bpm == 120 && song.kit == "BlackPearl"
        song1, info1 = D.rec_song(rt; name = "R", kit = "X", maxpat = 1)
        @test song1.chain == [1, 1, 1, 1] && info1.merged == 1               # too many patterns: nearest one
        @test D.rec_steps(D.RecSetup(100, 8, 7)) == 32 && D.rec_steps(D.RecSetup(100, 3, 4)) == 12
        mktempdir() do dir
            withenv("XDG_CONFIG_HOME" => dir) do
                D.save_setting!("midi_levels", Dict("Crash" => [20, 90]))
                c2 = D.save_midi_levels!(Dict(hh => (30, 64)))
                @test c2.levels[hh] == (30, 64) && c2.levels[D.track_index("Crash")] == (20, 90) && c2.levels[sn] == (45, 105)
            end
        end
        msg(st, n, v) = Int32(st) | Int32(n) << 8 | Int32(v) << 16
        @test D.note_on(msg(0x99, 38, 100)) == (38, 100)
        @test D.note_on(msg(0x99, 38, 0)) === D.note_on(msg(0x89, 38, 64)) === D.note_on(msg(0xB0, 4, 50)) === nothing
        ch = Channel{Tuple{Int,Int}}(64); for _ in 1:65; D.try_put!(ch, (1, 2)); end
        @test length(ch.data) == 64                              # full channel: dropped, does not block
        # time -> engine position from the logged blocks, minus latency and offset
        clk = D.HitClock(); dt = round(Int, D.BLOCK / SR * 1e9); t0 = UInt64(10)^12
        for k in 0:69
            D.log_block!(clk, t0 + UInt64(k * dt), k * D.BLOCK)
        end
        ts, pos, _, _ = D.clock_snapshot(clk)
        @test length(ts) == 64 && issorted(ts) && pos[1] == 6 * D.BLOCK
        tm = ts[10] + UInt64(dt ÷ 2)
        @test D.heard_sample(ts, pos, tm, 0) ≈ pos[10] + D.BLOCK / 2 atol = 0.01
        @test D.heard_sample(ts, pos, ts[end] + UInt64(dt), 0) ≈ pos[end] + D.BLOCK rtol = 1e-6
        @test D.hit_delay(0.08, 10) ≈ 0.08 + D.BLOCK / SR + 0.01
        @test D.heard_sample(ts, pos, tm, D.hit_delay(0.05, -5)) ≈ pos[10] + D.BLOCK / 2 - (0.045 * SR + D.BLOCK) atol = 0.01
        jit = [t + UInt64(isodd(k) ? 4 * 10^6 : 0) for (k, t) in enumerate(ts)]     # bursty block times
        @test abs(D.heard_sample(jit, pos, tm, 0) - (pos[10] + D.BLOCK / 2)) < 0.005SR
        # grid cell: real step times (swing on 16ths), wrap to the next bar, count-in
        s = Song(bpm = 120, swing = 0.66, swing_on = 16, patterns = [Pattern(16), Pattern(8)], chain = [1, 2])
        s.patterns[2].bpm = 60
        b = 60 / 120 / 4 * SR                                    # straight 16th
        L1 = 2SR                                                 # bar of pattern 1: 2 s
        loop = ([0, -1], 2, 1)                                   # pattern mode with count-in, edit pattern 1
        bars = [D.BarMark(1000.0, 1, 0), D.BarMark(1000.0 + L1, 2, 1)]
        cell(x) = x === nothing ? nothing : x[1:2]
        at(x) = cell(D.record_step(s, loop..., bars, x))
        r = 1000 + L1                                            # start of the first real bar
        @test at(r + 2b + 100) == (1, 3) && D.record_step(s, loop..., bars, r + 2b + 100)[3] ≈ 100
        @test at(r + 0.62b) == (1, 1)                            # swung "e" lies at 1.32 b
        @test at(r + 1.1b) == (1, 2)
        @test at(r + L1 - 0.2b) == (1, 1)                        # last step rounds up: step 1 again
        @test at(1000 + L1 - 0.3b) == (1, 1)                     # count-in: early hit on the one
        @test at(1000 + L1 / 2) === nothing                      # count-in: ignored
        @test at(500.0) === nothing                              # before playback
        @test cell(D.record_step(s, loop..., bars[1:1], r + 5b)) == (1, 6)        # log one bar behind
        song = ([1, 2], 1, 1)                                    # song mode, chain 1 2
        @test cell(D.record_step(s, song..., [D.BarMark(0.0, 1, 1)], L1 - 0.1b)) == (2, 1)
        @test cell(D.record_step(s, song..., [D.BarMark(0.0, 2, 2)], 3 * 2b + 10)) == (2, 4)   # own tempo 60
        @test cell(D.record_step(s, song..., [D.BarMark(0.0, 2, 2)], L1 - 0.1b)) == (1, 1)     # chain loops
        @test D.record_step(s, [1], 0, 1, [D.BarMark(0.0, 1, 1)], L1 - 0.1b) === nothing   # end of song
        # swing on auto: a recorded "e" switches the grid to 16th swing, the engine already timed
        # the next steps with 8th swing; the logged step starts count
        a8 = Song(bpm = 120, swing = 0.7, swing_on = 0, patterns = [Pattern(16)])
        a8.patterns[1].grid[4, 1:2:16] .= 2
        st = [D.StepMark(sum(D.step_samples(a8, j, a8.patterns[1]) for j in 0:i-1; init = 0.0), i) for i in 0:7]
        a8.patterns[1].grid[2, 6] = 1
        @test cell(D.record_step(a8, [-1], 1, 1, [D.BarMark(0.0, 1, 1)], 4b + 2.8b, st)) == (1, 7)
        # the engine logs its bars; record_play! = edit pattern in a loop after one count-in bar
        eng = D.Engine(Song(bpm = 240, patterns = [Pattern(16)]), syn)
        D.record_play!(eng)
        @test eng.seq == [0, -1] && eng.loop_from == 2
        buf = zeros(Float32, D.BLOCK, 2)
        for _ in 1:200
            eng.clock.nb < 2 && D.render!(eng, buf)
        end
        _, _, bm, _, sm = D.clock_snapshot(eng.clock)
        @test [(x.seqpos, x.pat) for x in bm] == [(1, 0), (2, 1)] && bm[2].start - bm[1].start ≈ SR
        @test sm[1] == D.StepMark(bm[1].start, 0) && sm[17] == D.StepMark(bm[2].start, 0)
        # MIDI output of the sequencer (messages kept instead of sent): notes on channel 10 with
        # CC 4 before the hi-hat, note-off after 30 ms or before the same note, kit silent, pads still sound
        so = Song(bpm = 120, patterns = [Pattern(16)])
        g = so.patterns[1].grid; g[D.track_index("Kick"), 1] = 3; g[D.track_index("HHOpen"), 1:2] .= 2
        so.tracks[D.track_index("Kick")].vol = 0.5f0
        eng = D.Engine(so, syn); eng.seqout.sent = Tuple{Float64,Int32}[]
        D.start_seq!(eng, [-1], 1)
        quiet = true
        for _ in 1:60
            D.render!(eng, buf); quiet &= all(iszero, buf)
        end
        ev = [(round(t, digits = 1), m & 0xff, (m >> 8) & 0xff, m >> 16) for (t, m) in eng.seqout.sent]
        t1 = D.LEAD_IN / SR * 1000; t2 = t1 + 125
        notes = filter(e -> e[2] != 0xf8, ev)
        @test quiet && notes[1:6] == [(t1, 0xfa, 0, 0), (t1, 0x99, 36, 60), (t1, 0xb9, 4, 0), (t1, 0x99, 46, 90),
                                      (t1 + 30, 0x89, 36, 0), (t1 + 30, 0x89, 46, 0)]
        @test (t2, 0x99, 46, 90) in ev && issorted(first.(ev))
        # MIDI clock: 24 ticks per beat from the Start on; level scales the velocity; Stop after playback
        @test count(e -> e[2] == 0xf8 && e[1] < t1 + 500 - 1, ev) == 24 && (t1 + 500, 0xf8, 0, 0) in ev
        eng.seqout.gain = 0.5; empty!(eng.seqout.sent); D.start_seq!(eng, [-1], 1)
        for _ in 1:12; D.render!(eng, buf); end
        D.stop!(eng); D.render!(eng, buf)
        m = [(x & 0xff, (x >> 8) & 0xff, x >> 16) for (_, x) in eng.seqout.sent]
        @test m[1] == (0xfc, 0, 0) && (0x99, 36, 30) in m && count(==((0xfc, 0, 0)), m) == 2
        put!(eng.pads, (D.track_index("Snare"), 2)); D.render!(eng, buf)
        @test !all(iszero, buf)
        # clock only: the kit plays the pattern, the module gets Start and clock but no notes;
        # program change on channel 10 (kit 5 = program 4), kit numbers typed into the field
        eng.seqout.notes = false; empty!(eng.seqout.sent); D.start_seq!(eng, [-1], 1)
        loud = false
        for _ in 1:12; D.render!(eng, buf); loud |= !all(iszero, buf); end
        m = [x & 0xff for (_, x) in eng.seqout.sent]
        @test loud && 0xfa in m && 0xf8 in m && !any(in((0x99, 0x89, 0xb9)), m)
        D.stop!(eng); empty!(eng.seqout.sent)
        @test D.seq_program!(eng.seqout, 5) && eng.seqout.sent[1][2] == msg(0xc9, 4, 0) && eng.seqout.kit == 5
        @test !D.seq_program!(eng.seqout, 0) && length(eng.seqout.sent) == 1
        @test D.module_kit(" 12 ") == 12 && D.module_kit("") == D.module_kit("–") == 0 && D.module_kit("129") === nothing
        # devices: never throws (CI has no ALSA sequencer); loopback through "Midi Through" if present
        ins = D.midi_inputs()
        @test ins isa Vector{String}
        if "Midi Through Port-0" in ins
            # setup player with a MIDI entry, its output on the same port as the input: the audio
            # thread's path (mix_player!) sends without allocating, the reader gets the note
            pads = Channel{Tuple{Int,Int}}(8)                    # monitor on: hits also go to the pads
            mi = D.open_midi("Midi Through Port-0"; pads, monitor = Threads.Atomic{Bool}(true))
            pl = D.Player(); B = D.BLOCK
            pl.items = [zeros(Float32, 4B, 2)]; pl.cues = [0]; pl.delays = [0.0]; pl.beeps = [false]
            pl.mframe = [[1, 1, 2B + 5]]; pl.mmsg = [[msg(0x99, 38, 0), msg(0xB9, 4, 50), msg(0x99, 38, 97)]]
            pl.mchans = [D.midi_channels(pl.mmsg[1])]
            p = D.open_midi_out("Midi Through Port-0")
            @test p != C_NULL && D.PM_OPEN[] == 2
            pl.mout[] = UInt(p); pl.auto = false
            D.player_start!(pl, 1; pause = false)
            buf = zeros(Float32, B, 2)
            sent = time_ns()
            D.mix_player!(pl, buf); D.mix_player!(pl, buf)
            # in a function: @allocated at top level would compile this whole testset (+20 s)
            block_alloc(pl, buf) = @allocated D.mix_player!(pl, buf)
            @test block_alloc(pl, buf) == 0 && pl.mi == 4                      # this block sent the note
            D.player_stop!(pl); D.mix_player!(pl, buf)
            @test pl.moff == 0 && !D.player_active(pl)                         # All Notes Off sent
            hits = D.MidiHit[]
            for _ in 1:200
                append!(hits, D.take_hits!(mi)); isempty(hits) || break; sleep(0.005)
            end
            so = D.SeqOut()                                      # main window on the same port: stream shared
            @test D.seq_out_open!(so, ReentrantLock(), "Midi Through Port-0") && so.mout[] == UInt(p) && D.PM_OPEN[] == 2
            D.seq_out_close!(so, ReentrantLock())
            @test so.mout[] == 0 && D.PM_OPEN[] == 2
            D.midi_out_close!(pl, ReentrantLock())
            D.close_midi!(mi)
            @test [(h.note, h.vel) for h in hits] == [(38, 97)] && take!(pads) == (2, 2) && !isready(pads)
            @test !isempty(hits) && 0 <= Int(hits[1].t) - Int(sent) < 1e9
            @test D.PM_OPEN[] == 0 && mi.task === nothing && pl.mout[] == 0
        else
            @test_skip "no MIDI loopback port"
        end
    end

    @testset "MIDI-Export" begin
        D = DrumMachine
        function smf(path)                                    # minimal reader: notes, tempos, signatures, end tick
            b = read(path); i = 23; t = 0
            notes = Tuple{Int,Int,Int}[]; tempos = Tuple{Int,Float64}[]; sigs = Tuple{Int,Int,Int}[]; offs = 0
            ccs = Tuple{Int,Int,Int}[]; order = UInt8[]
            @test b[1:4] == b"MThd" && b[9:14] == [0, 0, 0, 1, 0x03, 0xc0] && b[15:18] == b"MTrk"
            while i <= length(b)
                d = 0; while true; c = b[i]; i += 1; d = d << 7 | (c & 0x7f); c < 0x80 && break; end
                t += d; st = b[i]; i += 1
                if st == 0xff
                    len = b[i+1]; dat = b[i+2:i+1+len]
                    b[i] == 0x51 && push!(tempos, (t, 60e6 / (Int(dat[1]) << 16 | Int(dat[2]) << 8 | dat[3])))
                    b[i] == 0x58 && push!(sigs, (t, dat[1], 2^Int(dat[2])))
                    i += 2 + len
                else
                    st == 0x99 ? push!(notes, (t, b[i], b[i+1])) : st == 0xb9 ? push!(ccs, (t, b[i], b[i+1])) : (offs += 1)
                    st == 0x99 && push!(order, b[i]); st == 0xb9 && push!(order, 0x80 | b[i+1]); i += 2
                end
            end
            return notes, tempos, offs, t, sigs, ccs, order
        end
        s = Song(name = "M", bpm = 100, patterns = [pattern_from_rows(Dict("Kick" => "X...x...", "HiHat" => "o.x.x.x.",
                                                                            "Snare" => "....x..."); steps = 8)])
        s.patterns[1].orn[2, 5] = D.ORN_FLAM
        mktempdir() do dir
            f = export_midi(joinpath(dir, "m.mid"), s; repeats = 1, countin = 1, click = false)
            n, tp, offs, tend, sg, cc, ord = smf(f)
            B = 1920                                                                   # 8 steps = 2 beats, count-in as long
            @test tp == [(0, 100.0)] && offs == length(n) && tend == 2B && sg == [(0, 2, 4)]   # 2/4 once
            # hi-hat opening (CC 4) right before each hi-hat note: closed 127, open 0
            @test cc == [(x[1], 4, 127) for x in n if x[2] == 42]
            @test all(ord[k-1] == 0x80 | 127 for k in eachindex(ord) if ord[k] == 42)
            @test [x for x in n if x[1] < B] == [(0, 34, 120), (960, 33, 90)]
            @test (B, 36, 120) in n && (B, 42, 35) in n && (B + 960, 36, 90) in n && (B + 480, 42, 90) in n
            g = [x for x in n if x[2] == 38]                                           # flam: grace before the snare
            @test length(g) == 2 && g[2][1] == B + 960 && 0 < g[2][1] - g[1][1] < 100 && g[1][3] < g[2][3]
            m = D.midi_note_map(Dict{String,Any}()); c = D.midi_config(Dict{String,Any}())
            @test [m[k] for k in D.MIDI_OUT_NOTES] == 1:NTRACKS                       # recording reads them back
            @test [D.velocity_level(v, c, 1) for v in D.MIDI_OUT_VEL] == [1, 2, 3]
            s.swing = 2 / 3; s.patterns[1].bpm = 120; s.tracks[2].mute = true          # swing, tempo, mute
            n, tp, _, _ = smf(export_midi(f, s; repeats = 1, countin = 0))
            @test tp == [(0, 120.0)] && [x[1] for x in n if x[2] == 42][1:2] == [0, 640] && !any(x -> x[2] == 38, n)
            # reader for the setup player: round trip with a tempo change (pattern 2 at 60 BPM)
            s.tracks[2].mute = false; s.swing = 0.5; s.patterns[1].bpm = 0
            push!(s.patterns, pattern_from_rows(Dict("Kick" => "x.x.x.x.", "HHOpen" => "x......."); steps = 8))
            s.patterns[2].bpm = 60; s.chain = [1, 2]
            m = D.read_midi_file(export_midi(f, s; repeats = 1, countin = 0, click = false, kit = 7))
            hits, _, total = D.song_hits(s; repeats = 1, countin = 0, click = false)
            @test m.times[1] == 0 && m.msgs[1] == 0xc9 | 6 << 8                          # kit 7 of the module
            on = [t for (t, x) in zip(m.times, m.msgs) if x & 0xff == 0x99 && x >> 16 > 0]
            @test length(on) == length(unique((h[1], h[2]) for h in hits)) && issorted(m.times)
            @test isapprox(m.length, total / SR; atol = 0.002) && on[end] ≈ 1.2 + 1.5   # bar 2 after 2 beats at 100, last kick 1.5 beats at 60
            @test any(((t, x),) -> t ≈ 1.2 && x == 0xb9 | 4 << 8, zip(m.times, m.msgs))    # CC 4 = 0 before the open hi-hat
        end
        # format 1, running status, sysex and tempo in track 1, events of both tracks merged
        trk(b::Vector{UInt8}) = [b"MTrk"; reinterpret(UInt8, [hton(UInt32(length(b)))]); b]
        f1 = [b"MThd"; UInt8[0, 0, 0, 6, 0, 1, 0, 2, 0, 96];
              trk(UInt8[0, 0xff, 0x51, 3, 0x0f, 0x42, 0x40, 96, 0xff, 0x51, 3, 0x07, 0xa1, 0x20, 96, 0xff, 0x2f, 0]);
              trk(UInt8[0, 0x99, 38, 100, 48, 38, 0, 0, 0xf0, 2, 1, 0xf7, 48, 0xc9, 5, 96, 0xb9, 4, 7, 0, 0xff, 0x2f, 0])]
        m1 = D.parse_midi(f1)
        @test m1.times ≈ [0, 0.5, 1, 1.5] && m1.length ≈ 1.5                           # 60 BPM, then 120
        @test m1.msgs == Int32[0x99 | 38 << 8 | 100 << 16, 0x99 | 38 << 8, 0xc9 | 5 << 8, 0xb9 | 4 << 8 | 7 << 16]
        @test D.midi_channels(m1.msgs) == 0x0200
        @test_throws ErrorException D.parse_midi(f1[1:end-5])                           # cut off
        @test_throws ErrorException D.parse_midi([f1[1:14]; trk(UInt8[0, 0x26, 1])])      # data byte without status
        @test_throws ErrorException D.parse_midi(f1[1:40])                              # 2 tracks announced, 1 there
        @test D.parse_midi([f1[1:12]; UInt8[0xe7, 40]; f1[15:end]]).times ≈ [0, 0.048, 0.096, 0.192]   # SMPTE 25 × 40: 1 ms
        @test_throws ErrorException D.parse_midi([f1[1:12]; UInt8[0xe7, 0]; f1[15:end]])       # SMPTE, 0 ticks per frame
        # time signatures: odd meters, triplet bars without one, pickup bar for a flam on step 1
        sig(s) = [(e[1], e[3][4], 2^e[3][5]) for e in first(D.midi_events(s; repeats = 1, countin = 0, click = false))
                  if e[3][1:2] == [0xff, 0x58]]
        @test sig(preset("Taktart: 7/8 (2+2+3)")) == [(0, 14, 16)]
        @test D.bar_signature(7, 2) == (7, 8) && D.bar_signature(9, 6) == (3, 8) && D.bar_signature(10, 3) === nothing
        @test !D.midi_bars_ok(Song(steps_per_beat = 3, patterns = [Pattern(12), Pattern(10)], chain = [1, 2, 1]))
        e = Song(); e.chain = [1]; e.patterns[1].grid[2, 1] = 2; e.patterns[1].orn[2, 1] = D.ORN_FLAM
        @test sig(e) == [(0, 1, 16), (240, 4, 4)]
    end

    @testset "Export" begin
        s = preset("Rock: 8tel")
        y = render_song(s, bp; repeats = 1, countin = 1)
        @test size(y, 1) >= round(Int, song_seconds(s; repeats = 1, countin = 1) * SR) - 1
        @test maximum(abs, y) <= 1
        # first beat comes after the count-in
        bar = round(Int, song_seconds(s; repeats = 1, countin = 0) / length(s.chain) * SR)
        @test maximum(abs, y[1:bar÷8, :]) > 0.01          # count-in click audible
        # mute applies to the export
        s2 = preset("Rock: 8tel"); foreach(t -> t.mute = true, s2.tracks)
        @test maximum(abs, render_song(s2, bp; repeats = 1, countin = 0)) < 1e-3
        mktempdir() do d
            # file names ASCII only (Roland TD-27 etc.)
            @test ascii_filename("Übung: Größe ä ö ü ß – Café.wav") == "Uebung_ Groesse ae oe ue ss _ Cafe.wav"
            f = export_wav(joinpath(d, "Grüße Ölfaß.wav"), s, bp; repeats = 1)
            @test basename(f) == "Gruesse Oelfass.wav" && isfile(f)
            # standard WAV: RIFF/WAVE, fmt (16 bytes, PCM), data - nothing else
            b = read(f)
            @test b[1:4] == b"RIFF" && b[9:12] == b"WAVE" && b[13:16] == b"fmt "
            @test reinterpret(UInt32, b[17:20])[1] == 16
            @test reinterpret(UInt16, b[21:24]) == [1, 2]                  # PCM, stereo
            @test reinterpret(UInt32, b[25:28])[1] == 44100
            @test reinterpret(UInt16, b[35:36])[1] == 16                   # bits
            @test b[37:40] == b"data" && 44 + reinterpret(UInt32, b[41:44])[1] == length(b)
            f = export_wav(joinpath(d, "a.wav"), s, bp; repeats = 1, mono = true)
            @test size(DrumMachine.WAV.wavread(f)[1], 2) == 1
            # mono already applies when rendering (= live playback): both channels identical
            sm = copy(s); sm.mono = true
            ym = render_song(sm, bp; repeats = 1)
            @test ym[:, 1] == ym[:, 2]
            @test y[:, 1] != y[:, 2]
        end
    end

    @testset "Sample-Onsets" begin
        # no sample may start later than 2 ms after onset (otherwise timing wobbles)
        for layers in bp.layers, layer in layers, s in layer
            x = s.l
            pk = maximum(abs, x)
            @test findfirst(v -> abs(v) > 0.1pk, x) / SR < 0.002
        end
    end

    @testset "$name (falls installiert)" for name in ("CrocellKit", "VirtuosityDrums")
        all_es = kit_entries()                    # all folders: kitbuild installs into the user kit dir
        k = findfirst(e -> e.name == name, all_es)
        if k === nothing
            @info "$name nicht installiert (tools/build_*.jl) – Test übersprungen"
        else
            cr = get_kit(all_es[k])
            @test all(length(l) == 5 for l in cr.layers)
            @test all(DrumMachine.isstereo(s) for ls in cr.layers for l in ls for s in l)
            @test cr.level_gain == (0.9f0, 1.0f0, 1.0f0)
            y = render_song(preset("Rock: 8tel"), cr; repeats = 1)
            @test 0.3 < maximum(abs, y) < 0.98
        end
    end

    @testset "Velocity-Layer & Round-Robin" begin
        L = DrumMachine.level_layers
        @test (L(1, 5), L(2, 5), L(3, 5)) == (1:2, 3:4, 5:5)
        @test (L(1, 1), L(2, 1), L(3, 1)) == (1:1, 1:1, 1:1)
        @test (L(1, 10), L(2, 10), L(3, 10)) == (1:4, 5:8, 9:10)
        for nl in 1:20, lv in 1:3
            @test !isempty(L(lv, nl)) && first(L(lv, nl)) >= 1 && last(L(lv, nl)) <= nl
        end
        # never the same recording twice in a row, as long as there is more than one
        mk() = DrumMachine.Sample(rand(Float32, 10))
        pool = [(mk(), 1f0) for _ in 1:3]
        rng = DrumMachine.MersenneTwister(1)
        prev = DrumMachine.Sample(Float32[])
        for _ in 1:200
            s, _ = DrumMachine.pick_sample(rng, pool, prev)
            @test s !== prev
            prev = s
        end
        # louder or softer hit: recordings played about that loud are preferred (Human, ornaments)
        rp = [(mk(), 1f0, Float32(d)) for d in (-3, 0, 3)]
        n3 = count(_ -> DrumMachine.pick_sample(rng, rp, prev, 3)[1] === rp[3][1], 1:300)
        n0 = count(_ -> DrumMachine.pick_sample(rng, rp, prev, 0)[1] === rp[3][1], 1:300)
        @test n3 > 250 && 60 < n0 < 140
        # even levels (regression: a normal hit from a wide layer was as loud as an accent):
        # one loudness per level, accent >= normal + 6 dB, ghost <= normal - 8 dB
        lvl(pool) = [DrumMachine.attack_db(s) + 20log10(g) for (s, g) in pool]
        function even(k::DrumMachine.Kit)
            for p in k.pools
                db = lvl.(p)
                all(d -> maximum(d) - minimum(d) < 0.01, db) || return false
                (db[3][1] >= db[2][1] + 5.99 && db[1][1] <= db[2][1] - 7.99) || return false
            end
            return true
        end
        @test even(bp) && even(DrumMachine.synth_kit())        # flat kits: accent is raised
        amp(db...) = [DrumMachine.Sample(fill(Float32(10^(d / 20)), 2000)) for d in db]
        wide = [amp(-30, -26), amp(-22, -20), amp(-17, -15, -13), amp(-11, -9, -6), amp(-4, -2, 0)]
        k = DrumMachine.Kit("wide", [wide for _ in 1:NTRACKS], zeros(Float32, NTRACKS), ones(Float32, NTRACKS),
                            zeros(Int, NTRACKS), (1f0, 1f0, 1f0))
        @test even(k)
        @test length(k.pools[1][2]) == 4          # normal (-17 … -6, median -12): only -15 … -9 used
    end

    @testset "Metronom" begin
        D = DrumMachine
        function onsets(eng, secs)                  # first sample of each click (silence before)
            out = zeros(Float32, D.BLOCK, 2); on = Int[]; quiet = 1000; i = 0
            for _ in 1:ceil(Int, secs * SR / D.BLOCK)
                D.render!(eng, out)
                for a in abs.(view(out, :, 1))
                    a > 1f-3 && quiet >= 400 && push!(on, i)
                    quiet = a > 1f-3 ? 0 : quiet + 1; i += 1
                end
            end
            return on
        end
        eng = D.Engine(preset("Leer"), syn); m = eng.metro
        m.bpm = 120; D.metro_start!(m)
        @test onsets(eng, 2.1) ⊆ (0:4) .* 22050 .+ (0:1)'           # quarters, sample-accurate
        m.subdiv = 2; D.metro_stop!(m); D.metro_start!(m)
        @test length(onsets(eng, 1.05)) == 5                         # 8ths
        m.subdiv = 1; m.accent = 4; D.metro_stop!(m); D.metro_start!(m)
        @test first(onsets(eng, 1.1)) in 11025:11026                 # offbeats only
        m.accent = 3; @test [l for (_, l) in D.metro_events(m)] == [1, 1] && D.metro_events(m)[1][1] == 1.0
        m.accent = 1; m.meter = findfirst(o -> o[1] == "7/8 (2+2+3)", D.METER_OPTS)
        @test D.metro_events(m) == [(0.0, 3), (0.5, 1), (1.0, 2), (1.5, 1), (2.0, 2), (2.5, 1), (3.0, 1)]
        m.meter = 4; m.gap_play = 1; m.gap_mute = 1; D.metro_stop!(m); D.metro_start!(m)
        on = onsets(eng, 4.05)
        @test length(on) == 5 && on[end] in 176400:176401           # bar 2 silent, bar 3 plays
        m.gap_mute = 0; m.trainer_step = 10; m.trainer_bars = 1; m.trainer_max = 135
        D.metro_stop!(m); D.metro_start!(m); onsets(eng, 6)
        @test m.bpm == 135
        for k in eachindex(D.SOUND_OPTS)
            a, b, c = D.metro_sounds(k, syn)
            @test 0.3 < maximum(abs, a.l) <= 1 && !isempty(b.l) && !isempty(c.l)
        end
        d = D.metro_settings(m); m2 = D.Metronome(); D.metro_apply_settings!(m2, d)
        @test D.metro_settings(m2) == d
        @test D.metro_apply_settings!(D.Metronome(), Dict("bpm" => "x", "meter" => "13/7")).bpm == 100
    end

    @testset "Drum-JSON-Import" begin
        D = DrumMachine
        s, notes = import_drum_json(joinpath(@__DIR__, "drum_json_example.json"))
        @test s.name == "drum_json_example" && s.bpm == 96 && s.steps_per_beat == 4 && s.swing == 0.5
        @test s.chain == [1, 2] && all(p -> p.steps == 16, s.patterns) && s.kit == "CrocellKit" && s.fx == "Room"
        @test D.row_string(s.patterns[1], D.track_index("Kick"))[1:16] == "x.......x.x....."
        @test D.row_string(s.patterns[2], D.track_index("HiHat"))[1:16] == "x.x.x.x.x.x.x..."
        @test D.row_string(s.patterns[2], D.track_index("Crash"))[1:16] == "x..............." && isempty(notes)
        tr(snd; vol = Dict(), var = Dict(), kw...) = Dict{String,Any}("sound" => snd, "slot_volume" => vol,
                                                                      "slot_variant" => var, (String(k) => v for (k, v) in kw)...)
        function jw(io, x)                     # tiny JSON writer: JSON.json costs ~1 s to compile
            if x isa AbstractDict
                print(io, '{'); for (i, (k, v)) in enumerate(x); i > 1 && print(io, ','); print(io, '"', k, "\":"); jw(io, v); end; print(io, '}')
            elseif x isa AbstractVector
                print(io, '['); for (i, v) in enumerate(x); i > 1 && print(io, ','); jw(io, v); end; print(io, ']')
            else
                print(io, x isa AbstractString ? "\"$x\"" : x === nothing ? "null" : x)
            end
        end
        js(tracks; kw...) = sprint(jw, Dict{String,Any}("name" => "Test",
            "tempo" => 120, "beat_div" => 4, "beats_per_bar" => 4, "bars" => 1, "tracks" => tracks, (String(k) => v for (k, v) in kw)...))
        s, notes = import_drum_json(js([
            tr("x_hihat"; vol = Dict("0" => 1, "2" => 0.6, "4" => 0.3), var = Dict("4" => 1)),
            tr("x_snare"; vol = Dict("4" => 1), var = Dict("4" => 1)),
            tr("x_ride"; vol = Dict("8" => 1), var = Dict("8" => 1)),
            tr("x_tom_hi"; vol = Dict("12" => 1)), tr("x_tom_med"; vol = Dict("13" => 1)),
            tr("x_tom_lo"; vol = Dict("14" => 1)), tr("x_kick"; vol = Dict("0" => 1), repeat = 4),
            tr("x_conga"; vol = Dict("1" => 1))]; shuffle = 0.67))
        g = s.patterns[1].grid; ti = D.track_index
        @test g[ti("HiHat"), [1, 3]] == [0x03, 0x02] && g[ti("HHOpen"), 5] == 0x01      # dynamics, open
        @test g[ti("Rim"), 5] == 0x02 && g[ti("RideBell"), 9] == 0x02                    # variants
        @test g[ti("Tom"), [13, 14]] == [0x02, 0x02] && g[ti("FloorTom"), 15] == 0x02
        @test findall(!iszero, g[ti("Kick"), 1:16]) == [1, 5, 9, 13]                      # repeat
        @test s.name == "Test" && s.swing ≈ 0.67 && s.swing_on == 16
        @test any(contains("conga"), notes) && any(contains("Tom"), notes)
        @test D.djson_track("x_hihat_closed", 0) == "HiHat" && D.djson_track("x_hihat_pedal", 0) == "HHPedal"
        # shuffle as integer code, null name and kit, repeat keeps variant and flam
        s, _ = import_drum_json(js([tr("x_kick"; vol = Dict("0" => 1)),
                                    tr("x_hihat"; vol = Dict("2" => 1), var = Dict("2" => 1), repeat = 4, slot_flam = Dict("2" => 1))];
                                   shuffle = 1, name = nothing, kit = nothing))
        g = s.patterns[1].grid
        @test s.swing ≈ 0.67 && s.name == "JSON-Import" && s.kit == "CrocellKit"
        @test all(g[ti("HHOpen"), [3, 7, 11, 15]] .> 0) && all(iszero, g[ti("HiHat"), :])
        @test all(s.patterns[1].orn[ti("HHOpen"), [3, 7, 11, 15]] .== D.ORN_FLAM)
        s, _ = import_drum_json(js([tr("x_kick"; vol = Dict("0" => 1, "3" => 1))]; beat_div = 1, beats_per_bar = 4))
        @test s.steps_per_beat == 2 && D.row_string(s.patterns[1], 1)[1:8] == "x.....x."
        # 32nd grid: kept as 32nds at the original tempo; only 16ths used -> 16th grid
        s, notes = import_drum_json(js([tr("x_kick"; vol = Dict("0" => 1, "31" => 1))]; beat_div = 8))
        @test s.bpm == 120 && s.steps_per_beat == 8 && s.patterns[1].steps == 32 && isempty(notes)
        @test findall(!iszero, s.patterns[1].grid[1, 1:32]) == [1, 32]
        s, _ = import_drum_json(js([tr("x_kick"; vol = Dict("0" => 1, "30" => 1))]; beat_div = 8))
        @test s.bpm == 120 && s.steps_per_beat == 4 && s.patterns[1].steps == 16
        @test findall(!iszero, s.patterns[1].grid[1, 1:16]) == [1, 16]
        @test_throws Exception import_drum_json(js([tr("x_kick"; vol = Dict("1" => 1))]; beat_div = 8, beats_per_bar = 5))
        # newer files: per-slot values as arrays (index = slot, null/0 = nothing)
        av = Any[0 for _ in 1:16]; av[1] = 1; av[5] = 0.4; av[9] = 1
        dv = Any[1 for _ in 1:16]; dv[[1, 5, 9]] .= nothing
        s, notes = import_drum_json(js([tr("x_snare"; vol = av, var = Any[0 for _ in 1:16], slot_delay = dv,
                                           slot_flam = Any[0 for _ in 1:16])]))
        @test D.row_string(s.patterns[1], D.track_index("Snare"))[1:16] == "X...o...X......." && isempty(notes)
        @test D.is_drum_json(js([tr("x_kick"; vol = Dict("0" => 1))])) && !D.is_drum_json("{}")
        @test_throws Exception import_drum_json("{\"a\": 1}")
        mktempdir() do dir
            src = joinpath(@__DIR__, "drum_json_example.json")
            res = D.import_song_files([src, src]; dir)
            @test basename.(first.(res)) == ["drum_json_example.toml", "drum_json_example 2.toml"]
            @test load_song(res[2][1]).chain == [1, 2]
        end
        # musicca links: current format with swing (triplets, 4th 16th dropped), second sound, muted row; old format
        s, notes = import_musicca("https://www.musicca.com/drum-machine#data=120-y-44-a-3-5abcdefghijklmnop6em7ai-5t")
        @test s.bpm == 120 && s.steps_per_beat == 3 && s.patterns[1].steps == 12 && length(notes) == 1
        @test row_string(s.patterns[1], D.track_index("Snare")) == "...x.....x.." && s.tracks[D.track_index("Ride")].mute
        m = import_musicca("musicca.com/drum-machine#data=90-n-44-a--5acegikmo6em7ai-5sb")[1].patterns[1]   # s = step 3, b = 12
        @test row_string(m, D.track_index("HiHat")) == "x...x.x.x.x.x.x." &&      # main + second sound on step 3: nothing
              row_string(m, D.track_index("HHOpen")) == "...........x...."
        o = import_musicca("https://www.musicca.com/drum-machine?data=%220.4.1-6.0.1-4.4.2-t.3-tmp.95-s.0%22")[1]
        @test o.bpm == 95 && o.patterns[1].steps == 12 && row_string(o.patterns[1], D.track_index("HHOpen")) == "....x......."
        @test import_musicca("musicca.com/drum-machine#data=150-n-68-a--7ag-")[1].bpm == 50    # 6/8: dotted quarter
        @test !D.is_musicca_link("https://www.musicca.com/drum-machine") && !D.is_musicca_link("#data=90-n-44-a--")
    end

    @testset "Noten" begin
        D = DrumMachine
        # one beat in half steps (a quarter = 8 in the 16th grid): (start, length, rest, beams, dotted)
        figs(on, n = 8, q = 8) = [(f.at, f.value.len, f.rest, f.value.beams, f.value.dotted) for f in D.beat_figures(on, n, q)]
        @test figs([0, 6]) == [(0, 6, false, 1, true), (6, 2, false, 2, false)]      # x..x: dotted 8th, 16th
        @test figs([6]) == [(0, 4, true, 1, false), (4, 2, true, 2, false), (6, 2, false, 2, false)]   # ...x: two rests
        @test figs(Int[]) == [(0, 8, true, 0, false)]                                # empty beat: quarter rest
        @test figs([0, 1, 2]) == [(0, 1, false, 3, false), (1, 1, false, 3, false), (2, 6, false, 1, true)]   # double stroke: two 32nds
        @test figs([0, 2], 4) == [(0, 2, false, 2, false), (2, 2, false, 2, false)]  # cut beat of an odd bar
        tri = D.beat_figures([0, 4], 6, 6)                                           # x.x in 8th triplets
        @test [(f.value.len, f.value.beams, f.value.tuplet) for f in tri] == [(4, 0, true), (2, 1, true)]
        @test D.time_signature.((16, 8, 12, 14, 3), 4) == ((4, 4), (2, 4), (3, 4), (7, 8), (3, 16))
        # accents that only mark the beats are left out, others stay
        p1 = pattern_from_rows(Dict("HiHat" => "X.x.X.x.X.x.X.x.", "Snare" => "....X..o....X...", "Kick" => "x.......x.x....."))
        @test D.beat_accents(p1, (4, 5), 4) && !D.beat_accents(pattern_from_rows(Dict("HiHat" => "X.x.x.X.")), (4, 5), 4)
        p2 = pattern_from_rows(Dict("Ride" => "x.x.x.x.", "RideBell" => "x.......", "Snare" => "....x.xx"); steps = 8)
        p2.orn[2, 7] = D.ORN_DOUBLE
        @test D.chord(p2, 1) == ([10, 11], [false, true])                             # ride and bell on one line: bell aside
        @test D.chord(p2, 7; second = true)[1] == [2]                                # second stroke: only the snare
        song = Song(name = "Noten", patterns = [p1, p2], chain = [1, 1, 2])
        sh = D.sheet(song; width = 1200, sp = 10)
        @test [(b.pos, b.pat, b.row) for b in sh.bars] == [(1, 1, 1), (2, 1, 1), (3, 2, 1)]
        @test length.(getfield.(sh.bars, :stepx)) == [17, 17, 9] && all(b -> issorted(b.stepx) && b.x0 < b.stepx[1] && b.stepx[end] < b.x1, sh.bars)
        @test last.(sh.texts[:timesig]) == ["4", "4", "2", "4"]                      # 4/4, and 2/4 at the third bar
        b3 = sh.bars[3]                                                              # bar and step under the mouse
        @test D.bar_step(sh.bars, (b3.stepx[4] + b3.stepx[5]) / 2, b3.cbot) == (3, 3) && D.bar_step(sh.bars, b3.x0, b3.cbot) == (3, 0)
        @test D.bar_step(sh.bars, b3.x1 - 0.01, b3.cbot) == (3, 7) && D.bar_step(sh.bars, b3.x0, b3.ytop + 1) == (0, -1)
        @test length(sh.texts[:paren]) == 4 && length(sh.diamonds) == 1              # ghost note in two bars, one bell
        @test length(sh.heads) == 2 * 6 + 4                                          # snare and kick, the double stroke twice
        @test length(D.sheet(song; width = 500).rows) == 3 && length(sh.rows) == 1   # rows follow the width
        @test isempty(D.sheet(Song(patterns = [Pattern(16)], chain = [1])).heads)    # empty bar: only a rest
        # playing from a bar: count-in, the rest of the chain, then the whole chain repeats
        seq, loop_from = D.song_seq([1, 2, 3, 2], 1, 3)
        @test (seq, loop_from) == ([0, 3, 2, 1, 2, 3, 2], 4)
        @test [D.seq_bar(seq, i, 4) for i in 1:7] == [0, 3, 4, 1, 2, 3, 4]
        @test D.song_seq([1, 2], 0, 1) == ([1, 2], 1) && D.seq_bar([0, -1], 2, 4) == 0
        # accents of hi-hat and ride in all patterns: on the off-beats, on the beats, none; ghost notes stay
        p1.grid[4, 3] = 0x01
        @test D.cymbal_accent_mode(song) === :mixed                                  # hi-hat on the beats, ride even
        D.cymbal_accents!(song, :up)
        @test p1.grid[4, 1:8] == [2, 0, 1, 0, 2, 0, 3, 0] && p2.grid[10, 1:4] == [2, 0, 3, 0] && D.cymbal_accent_mode(song) === :up
        @test D.cymbal_accent_mode(D.cymbal_accents!(song, :down)) === :down && p2.grid[10, 1:4] == [3, 0, 2, 0]
        @test D.cymbal_accent_mode(D.cymbal_accents!(song, :none)) === :none && p1.grid[4, 1:5] == [2, 0, 1, 0, 2]
        # practice tempo: the live engine steps faster or slower, the song keeps its tempo
        eng = D.Engine(song, syn)
        D.start_seq!(eng, [1], 0); t0 = eng.next_step_at; eng.speed = 0.5
        D.do_step!(eng)
        @test eng.next_step_at - t0 ≈ 2 * D.step_samples(song, 0, p1)
        # video: when each step of the export starts (one bar of count-in, then the chain)
        t, sq, st, total = D.step_times(song, syn; countin = 1, repeats = 1)
        @test length(t) == 16 + 16 + 16 + 8 && t[1] == 0 && (sq[17], st[17], sq[end], st[end]) == (2, 0, 4, 7)
        @test t[17] ≈ 4 * 60 / song.bpm && total ≈ 14 * 60 / song.bpm
    end

    @testset "Taiko" begin
        D = DrumMachine
        rows = Dict("Chu" => "X...x.x.xxx.o...", "ChuKa" => "...........x..x.", "ODaiko" => "X.......X.......")
        p = pattern_from_rows(rows; steps = 16)
        song = Song(name = "Taiko", patterns = [p], chain = [1, 1], style = "taiko", kit = "Taiko")
        chu = only(st for st in D.TAIKO_STAVES if st.name == "Chu-Daiko")
        say(p, st, spb = 4; kw...) = join(last.(D.kuchi_shoga(p, st, spb; kw...)), ' ')
        # long, 8ths, faster strokes, rim, ghost note; the hands follow from the rhythm
        @test say(p, chu) == "DON do ko do go do ra tsu ra"
        @test say(p, chu; rim = :taka) == "DON do ko do go do ka tsu ka"
        @test say(pattern_from_rows(Dict("Chu" => "....x.....x.....")), chu) == "su don su don"       # rests counted aloud
        q = pattern_from_rows(Dict("Shime" => "x...x...x.x.x...", "Kane" => "x..............."))
        q.orn[D.track_index("Shime"), 5] = D.ORN_LEFT                                               # left hand by the ornament l
        @test say(q, only(st for st in D.TAIKO_STAVES if st.name == "Shime")) == "ten ken te ke ten"
        @test say(q, D.TAIKO_STAVES[2]; shime = :don) == "don kon do ko don"                        # groups that speak all drums alike
        @test last.(D.sheet(Song(patterns = [q], chain = [1], style = "taiko"); shime = :don).texts[:syll]) == ["chan", "don", "kon", "do", "ko", "don"]
        @test say(pattern_from_rows(Dict("Shime" => "x.xx.xx.xx.x")), D.TAIKO_STAVES[2], 3) == "te ke te ke te ke te ke"
        # the left hand: a long kon a little softer and lower (less on the o-daiko, not on the shime), the short
        # ko between two strokes of the right hand light on every drum; human timing too, unless switched off
        ids = ("ODaiko", "Chu", "Shime")
        k = pattern_from_rows(Dict(id => "x...x.x.x.x...x." for id in ids))                          # don do ko do kon ko
        for id in ids; k.orn[D.track_index(id), 11] = k.orn[D.track_index(id), 15] = D.ORN_LEFT; end
        hands = D.left_hands!(fill(0x09, D.NTRACKS, D.MAXSTEPS), k, 4)
        @test all(id -> hands[D.track_index(id), 1:16] == [0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 1, 0, 0, 0, 1, 0], ids) && count(>(0), hands) == 9
        k.grid[D.track_index("Shime"), 7] = 0x03
        @test D.left_hands!(hands, k, 4)[D.track_index("Shime"), 7] == 1                              # an accent is not light
        k.grid[D.track_index("Shime"), 7] = 0x02
        function strokes(kon, human, id)                                                             # rate and level of the first four, against the first
            e = D.Engine(Song(patterns = [k], chain = [1], style = "taiko", human = human), D.kit_808()); e.kon = kon
            D.start_seq!(e, [1], 0); while e.step < 12; D.fire_event!(e, D.next_event(e)[2]); end
            v = [v for v in e.voices if v.track == D.track_index(id) && v.rate > 0 && v.gl > 0][1:5]
            [x.rate for x in v], [round(20log10(x.gl / v[1].gl); digits = 2) for x in v]
        end
        low(c) = 2^(c * D.KON_PITCH / 12)
        @test all(strokes(true, 0.0, "Chu") .≈ ([1, 1, low(1), 1, low(1)], [0, 0, D.KO_DB, 0, D.KON_DB]))
        @test all(strokes(true, 0.0, "ODaiko") .≈ ([1, 1, low(0.8), 1, low(0.8)], [0, 0, D.KO_DB, 0, 0.8D.KON_DB]))
        @test all(strokes(true, 0.0, "Shime") .≈ ([1, 1, 1, 1, 1], [0, 0, D.KO_DB, 0, 0]))
        @test strokes(true, 1.0, "Chu")[1] ≈ [1, 1, low(1), 1, low(1)] && strokes(false, 0.0, "Chu") == (ones(5), zeros(5))
        # one line per drum that plays, from high to low; metal under the name of its instrument
        @test [st.name for st in D.score_staves(song)] == ["Chu-Daiko", "O-Daiko"]
        @test [st.name for st in D.score_staves(Song(patterns = [q], chain = [1], style = "taiko"))] == ["Kane", "Shime"]
        @test D.score_staves(Song(patterns = [p], chain = [1])) == [D.DRUM_STAFF]
        sh = D.sheet(song; width = 1200, sp = 10, rim = :kara)
        @test last.(sh.texts[:staffname]) == ["Chu-Daiko", "O-Daiko"] && length(sh.bars) == 2
        @test length(sh.texts[:syll]) == 2 * (9 + 2) && length(sh.heads) == 2 * (7 + 2)            # crosses on the rim are lines
        @test D.track_label(song, 1) == "O-Daiko" && D.track_label(Song(), 1) == "Kick"
        # file and MusicXML keep the style; drum songs have no style in the file
        d = D.song_to_dict(song)
        @test d["style"] == "taiko" && haskey(d["pattern"][1]["rows"], "Chu") && !haskey(D.song_to_dict(Song()), "style")
        rc, cr = D.track_index("RideCrash"), D.track_index("Crash")                   # a drum song that becomes taiko:
        r = Pattern(16); r.grid[rc, 5] = 3                                            # no ride crash there, its hits go to the chappa
        rs = D.move_ride_crash!(Song(patterns = [r], chain = [1], style = "taiko"))
        @test r.grid[cr, 5] == 3 && !any(>(0), r.grid[rc, :]) && D.track_count(rs) == 12 && D.track_count(Song()) == 13
        @test D.song_track(rs, rc) == D.track_index("Ride") && length(D.song_to_dict(rs)["track"]) == 12
        s2 = D.song_from_dict(d)
        @test D.is_taiko(s2) && s2.patterns[1].grid == p.grid
        @test D.is_taiko(first(import_musicxml(D.musicxml_string(song))))
        # a taiko song whose kit is missing plays with the taiko synth, a drum song keeps the kit
        @test D.kit_index(song, ["808 (Synth)", D.TAIKO_KIT]) == 2 && D.kit_index(Song(kit = "x"), ["808 (Synth)", D.TAIKO_KIT]) === nothing
        # calls: in the file, over the rest of the lowest drum instead of the counted su, moved with the pattern, heard
        c = D.set_calls!(pattern_from_rows(Dict("Shime" => "x...x...x...x...", "Chu" => "....x.......x...")), ["1 Su", "9 Da Da"])
        cs = Song(patterns = [c, q], chain = [1, 2], style = "taiko", repeats = 1, countin = 0)
        @test D.song_to_dict(cs)["pattern"][1]["calls"] == ["1 Su", "9 Da Da"] && !haskey(D.pattern_to_dict(q), "calls")
        @test D.song_from_dict(D.song_to_dict(cs)).patterns[1].calls == [(1, 0, "Su"), (9, 0, "Da Da")]
        @test isempty(@test_logs (:warn,) (:warn,) D.set_calls!(Pattern(16), ["17 Su", "1 Foo: Su"]).calls)
        csh = D.sheet(cs; width = 1200, sp = 10, rim = :kara)
        @test last.(csh.texts[:call]) == ["\"Su\"", "\"Da Da\""] && !("su" in last.(csh.texts[:syll]))
        @test allunique(first.(csh.texts[:call])) && isempty(D.calls_on(c, D.score_staves(cs), 2)) && length(D.calls_on(c, D.score_staves(cs), 3)) == 2
        @test D.shift_pattern(c, 1).calls == [(2, 0, "Su"), (10, 0, "Da Da")] && D.double_pattern(c).calls[3] == (17, 0, "Su")
        # right click in the score: a call that is there, else the nearest half beat; the words on offer
        cb = csh.bars[1]
        @test [D.call_step(cb, c, 4, cb.stepx[s] - 1) for s in (1, 3, 6, 9, 10)] == [1, 3, 5, 9, 9] && D.call_step(cb, Pattern(12), 3, cb.stepx[6]) == 6
        @test D.call_words(cs) == ["Su", "Hey", "Tscha", "Klack", "Da Da"]
        @test length(D.call_sound("Hey").l) < length(D.call_sound("Ho").l) && D.call_sound("Hey").l != D.call_sound("He").l
        # a call on the line of a drum: Klack beside a word, a word takes the place of a word, again = away
        sts = D.score_staves(cs); chu = D.track_index("Chu"); e = copy(c)
        kc = findfirst(st -> st.name == "Chu-Daiko", sts); @test D.staff_track(sts[kc]) == chu
        e.calls = D.edited_calls(e, sts, kc, 5, "Klack"); e.calls = D.edited_calls(e, sts, kc, 5, "Su"); e.calls = D.edited_calls(e, sts, kc, 5, "Hey")
        @test e.calls == [(1, 0, "Su"), (5, chu, "Hey"), (5, chu, "Klack"), (9, 0, "Da Da")] && (8, "\"Hey\" \"Klack\"") in D.calls_on(e, sts, kc)
        @test D.edited_calls(e, sts, kc, 5, "Klack") == filter(!=((5, chu, "Klack")), e.calls) && D.edited_calls(e, sts, kc, 5, "") == c.calls
        es = Song(patterns = [e, q], chain = [1, 2], style = "taiko", repeats = 1, countin = 0)
        @test "5 Chu: Klack" in D.song_to_dict(es)["pattern"][1]["calls"] && D.song_from_dict(D.song_to_dict(es)).patterns[1].calls == e.calls
        esh = D.sheet(es; width = 1200, sp = 10, rim = :kara)                         # over a stroke: call above, syllable stays
        @test length(esh.texts[:syll]) == length(csh.texts[:syll]) && length(esh.texts[:call]) == 3
        quiet = deepcopy(cs); empty!(quiet.patterns[1].calls)
        tk = D.kit_taiko()
        @test maximum(abs, render_song(cs, tk) .- render_song(quiet, tk)) > 0.05
        es.tracks[chu].mute = true; cs.tracks[chu].mute = true                        # silent with its drum
        @test maximum(abs, render_song(es, tk) .- render_song(cs, tk)) < 1e-6
        # recorded kit: every track has a source; silence cut, level set, tuned by the sample rate
        @test sort(first.(D.TAIKO_RECIPE)) == sort(setdiff(D.TRACK_IDS, ["RideCrash"]))
        @test D.url_escape("Clash Cymbals, 2.wav") == "Clash%20Cymbals%2C%202.wav"
        mktempdir() do dir
            f = joinpath(dir, "a.wav")
            WAV.wavwrite([zeros(1000); 0.5 .* sinpi.((0:999) ./ 20)], f; Fs = 44100, nbits = 16, compression = WAV.WAVE_FORMAT_PCM)
            y, fs = D.taiko_recording(f, -20.0, 12, 0.0)
            @test maximum(abs, y) ≈ 0.1 rtol = 0.01
            @test fs == 88200 && 1000 <= size(y, 1) <= 1100
            WAV.wavwrite(0.4 .* (sinpi.((0:22049) .* (120 / 44100)) .+ sinpi.((0:22049) .* (8000 / 44100))), f; Fs = 44100, nbits = 16, compression = WAV.WAVE_FORMAT_PCM)
            y, _ = D.taiko_recording(f, NaN, 0, 0.0, 0.02)                                # dry: the highs die away, the tone stays
            @test sum(abs2, diff(y[1:1000, 1])) > 100 * sum(abs2, diff(y[end-999:end, 1])) && maximum(abs, y[end-999:end]) > 0.35
        end
    end

    @testset "Taiko-Silben" begin
        D = DrumMachine
        row(s, bar, id) = row_string(s.patterns[s.chain[bar]], D.track_index(id))
        # a piece as people type it: headers, headings, drums below each other, repeats, calls, a second section
        s, notes = import_syllables("""
            Titel: Probe
            Tempo: 138   # wie im Video
            Shime: don doko don doko x2

            Strophe 1:
            Shime+Chu: ||: DON kara ka | - KON don :|| x3
                       "Su" don doko >kon

            Tempo: 90
            Shime: ten teke | ten
            Chu:   DON""")
        @test (s.name, s.bpm, s.style, s.steps_per_beat, s.repeats) == ("Probe", 138, "taiko", 4, 1) && isempty(notes)
        @test s.chain == [1, 1, 2, 3, 2, 3, 2, 3, 4, 5, 6]                     # equal bars share a pattern
        @test row(s, 1, "Shime") == "x...x.x.x...x.x." && row(s, 1, "Chu") == "."^16
        @test row(s, 3, "Chu") == row(s, 3, "Shime") == "X..............." && row(s, 3, "ChuKa") == "....x.x.x......."
        @test row(s, 4, "Chu") == "....X...x......." && s.patterns[3].orn[D.track_index("Chu"), 5] == D.ORN_LEFT
        @test row(s, 9, "Chu") == "....x...x.x.X..." && first.(s.patterns[4].calls) == [1]
        @test row(s, 10, "Chu") == "X..............." && row(s, 11, "Shime") == "x..............." && D.pattern_bpm(s, s.patterns[5]) == 90
        # lengths: until the next beat, half a beat, twice as fast in parentheses; hands and accents
        one(t) = (s = first(import_syllables(t)); (row(s, 1, "Chu"), row(s, 1, "ChuKa")))
        @test one("don ka dokon takatak") == ("x.......x.x.....", "....x.......x.x.")         # takatak runs into the next bar
        @test one("ka ra ta ka tsu ku do . don") == ("........o.o.x...", "x.x.x.x.........")
        @test one("do(doko) (doko)don su ko doKon") == ("x.xxxxx...x.x.X.", "."^16)
        @test one("do don do don -") == one("dodon dodon") == ("x.x...x.x.......", "."^16)     # short, long, short, long
        @test one("kodon doko dokon don") == ("x.x.x.x.x.x.x...", "."^16)                      # but not before two short ones
        @test one("Yo taka doku DOKO") == ("........x.x.X.X.", "....x.x.........")
        @test one("yo ka ta doko don") == one("jo-ga-da doko don") == ("x.x...x.x.x.x...", "."^16)  # a figure of its own, yo alone is a call
        @test one(">yo KA ta <yokata") == ("X.X...x.o.o...o.", "."^16)
        @test first(import_syllables("Takt: 3/4\ndon dongo don")).steps_per_beat == 3 && one("dongo don") == ("x.xx........", "."^12)
        sh = D.sheet(first(import_syllables("don kon doko don | ta ka don tak kon")); rim = :taka)
        @test last.(sh.texts[:syll]) == split("don kon do ko don ta ka don tak kon")                 # the score says what was typed
        s, _ = import_syllables("don yo ka ta doko | YO KA TA <yo ka ta")
        says(sync) = join(last.(D.sheet(s; sync).texts[:syll]), ' ')
        @test says(:yokata) == "don yo ka ta do ko YO KA TA tsu ku su ku"                             # not for ghost notes
        @test says(:dokon) == "don do kon su ko do ko DO KON su KO tsu ku su ku"
        p = Pattern(16); p.grid[D.track_index("Chu"), [1, 3, 7, 11, 15]] .= 0x02                      # a chain off the beat is none
        @test !occursin("yo", join(last.(D.kuchi_shoga(p, D.TAIKO_STAVES[4], 4; sync = :yokata))))
        # soft strokes and the sticks, which sound and stand in the score like a call
        s, _ = import_syllables("don <doko <kon >don klack Klack -")
        @test row(s, 1, "Chu") == "x...o.o.o...X..." && last.(s.patterns[2].calls) == ["Klack", "Klack"]
        @test D.call_sound("Klack").l == D.sticks_sound().l != D.call_sound("Hey").l
        # what is not understood is named and does not move the rest
        s, notes = import_syllables("Hier beginnt das Stück\nSchime: don hallo don 7\nKane: chan chiki \"zu langer Ruf hier\" | don don don don don | kon")
        @test row(s, 1, "Chu") == "x.......x......." && row(s, 1, "Kane") == "x..............." && row(s, 1, "KaneChi") == "....x.x........." && length(notes) == 4
        @test_throws Exception import_syllables("Ein Satz ohne Trommel")
        @test_throws Exception import_syllables("||: ||: don :|| x99 :|| x99")
        # clipboard and files: a text of syllables, not any text; a .txt can still hold Drum-JSON
        @test all(D.is_syllables, ("Don kara ka", "Don hallo kara ka", "Tempo: 120\nShime: doko doko"))
        @test !any(D.is_syllables, ("don", "Do it again, do it now, do so", "x.x.x.x.", "{\"tracks\": 1}", "https://example.org/don/don/don", "don doko don kon der Text ist das nicht"))
        mktempdir() do dir
            f = joinpath(dir, "Übung 1.txt"); j = joinpath(dir, "b.txt")
            write(f, vcat(codeunits("Kit: B"), 0xfc, codeunits("hne\r\nDon kara ka\r\n")))      # old Windows encoding
            cp(joinpath(@__DIR__, "drum_json_example.json"), j)
            res = D.import_song_files([f, j]; dir)
            @test (res[1][2].name, res[1][2].kit, res[2][2].style) == ("Übung 1", "Bühne", "drums")
            @test load_song(res[1][1]).patterns[1].grid == res[1][2].patterns[1].grid
        end
    end

    @testset "MusicXML" begin
        D = DrumMachine
        bars(s) = [(p = s.patterns[c]; (p.steps, p.grid[:, 1:p.steps], p.orn[:, 1:p.steps], D.pattern_bpm(s, p))) for c in s.chain]
        # written and read again: the same bars, grid, tempo and swing (ornaments, triplets, 7/4 with rolls)
        fk = preset("Funk: Ghost Notes"); fk.patterns[1].grid[D.track_index("RideCrash"), 1] = 3
        for s in (fk, preset("Blues: Jump / Swing"),
                  load_song(joinpath(D.SONG_DIR, "Double-Time Swing (Whiplash-Stil).toml")))
            s2, notes = import_musicxml(D.musicxml_string(s))
            @test bars(s2) == bars(s) && (s2.steps_per_beat, s2.bpm, s2.swing, s2.name) == (s.steps_per_beat, s.bpm, s.swing, s.name)
            @test isempty(notes)
        end
        # a score as notation programs write it: two parts, two voices, repeat with two endings
        note(body; dur = 4, voice = 1) = "<note>$body<duration>$dur</duration><voice>$voice</voice></note>"
        hit(id; dur = 4, voice = 1, pre = "", post = "") =
            "<note>$pre<unpitched><display-step>C</display-step><display-octave>5</display-octave></unpitched>" *
            "<duration>$dur</duration><instrument id='P2-I$id'/><voice>$voice</voice>$post</note>"
        hats = join(hit(43; dur = 2, post = k == 1 ? "<notations><articulations><accent/></articulations></notations>" : "") for k in 1:8)
        xml = """<?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE score-partwise PUBLIC "-//Recordare//DTD MusicXML 3.1 Partwise//EN" "http://www.musicxml.org/dtds/partwise.dtd">
        <score-partwise version="3.1"><!-- a comment -->
          <work><work-title>Rock &amp; Roll</work-title></work>
          <part-list>
            <score-part id="P1"><part-name>Piano</part-name></score-part>
            <score-part id="P2"><part-name>Drums</part-name>
              <score-instrument id="P2-I37"><instrument-name>Bass Drum</instrument-name></score-instrument>
              <score-instrument id="P2-I57"><instrument-name>Cowbell</instrument-name></score-instrument>
              <midi-instrument id="P2-I37"><midi-channel>10</midi-channel><midi-unpitched>37</midi-unpitched></midi-instrument>
              <midi-instrument id="P2-I39"><midi-unpitched>39</midi-unpitched></midi-instrument>
              <midi-instrument id="P2-I43"><midi-unpitched>43</midi-unpitched></midi-instrument>
              <midi-instrument id="P2-I57"><midi-unpitched>57</midi-unpitched></midi-instrument>
            </score-part>
          </part-list>
          <part id="P1"><measure number="1"><note><pitch><step>C</step><octave>4</octave></pitch><duration>4</duration></note></measure></part>
          <part id="P2">
            <measure number="1">
              <attributes><divisions>4</divisions><time><beats>4</beats><beat-type>4</beat-type></time><clef><sign>percussion</sign></clef></attributes>
              <barline location="left"><repeat direction="forward"/></barline>
              <direction><direction-type><metronome><beat-unit>quarter</beat-unit><per-minute>96</per-minute></metronome></direction-type><sound tempo="96"/></direction>
              $hats
              <backup><duration>16</duration></backup>
              $(hit(37; voice = 2))
              $(hit(39; dur = 0, voice = 2, pre = "<grace slash='yes'/>") |> x -> replace(x, "<duration>0</duration>" => ""))
              $(hit(39; voice = 2))
              $(hit(37; dur = 1, voice = 2))$(hit(37; dur = 1, voice = 2))$(note("<rest/>"; dur = 2, voice = 2))
              $(hit(39; dur = 3, voice = 2))
              $(hit(39; dur = 1, voice = 2, post = "<notehead parentheses='yes'>normal</notehead>"))
            </measure>
            <measure number="2">
              <barline location="left"><ending number="1" type="start"/></barline>
              $(hit(37))$(hit(57))$(note("<rest/>"; dur = 8))
              <barline location="right"><ending number="1" type="stop"/><repeat direction="backward"/></barline>
            </measure>
            <measure number="3">
              <barline location="left"><ending number="2" type="start"/></barline>
              $(hit(39; dur = 16))
              <barline location="right"><ending number="2" type="discontinue"/></barline>
            </measure>
          </part>
        </score-partwise>"""
        s, notes = import_musicxml(xml)
        k, sn, hh = D.track_index.(("Kick", "Snare", "HiHat"))
        @test (s.name, s.bpm, s.steps_per_beat, s.chain, length(s.patterns)) == ("Rock & Roll", 96, 4, [1, 2, 1, 3], 3)
        p = s.patterns[1]
        @test row_string(p, hh) == "X.x.x.x.x.x.x.x." && row_string(p, k) == "x.......xx......" && row_string(p, sn) == "....x.......x..o"
        @test p.orn[sn, 5] == D.ORN_FLAM && count(!iszero, p.orn) == 1
        @test row_string(s.patterns[2], k) == "x..............." && row_string(s.patterns[3], sn) == "x..............."
        @test length(notes) == 2 && occursin("Cowbell", notes[2])              # two parts; the cowbell has no track
        # no MIDI numbers: the place on the staff and the head decide (a pitched D2 is MIDI note 38); 6/8 counts in dotted quarters
        head(step, oct, h) = "<note><unpitched><display-step>$step</display-step><display-octave>$oct</display-octave></unpitched>" *
                             "<duration>1</duration>" * (h == "" ? "" : "<notehead>$h</notehead>") * "</note>"
        xml = """<score-partwise><part-list><score-part id="P1"/></part-list><part id="P1"><measure number="1">
          <attributes><divisions>2</divisions><time><beats>6</beats><beat-type>8</beat-type></time></attributes>
          <direction><direction-type><metronome><beat-unit>quarter</beat-unit><beat-unit-dot/><per-minute>80</per-minute></metronome></direction-type></direction>
          $(head("F", 4, ""))<note><chord/><unpitched><display-step>G</display-step><display-octave>5</display-octave></unpitched><duration>1</duration><notehead>x</notehead></note>
          $(head("G", 5, "x"))$(head("G", 5, "circle-x"))<note><pitch><step>D</step><octave>2</octave></pitch><duration>1</duration></note>$(head("F", 5, "x"))$(head("F", 5, "diamond"))
          </measure></part></score-partwise>"""
        s, notes = import_musicxml(xml; name = "Sechs")
        p = only(s.patterns)
        @test (s.name, s.bpm, s.steps_per_beat, p.steps, isempty(notes)) == ("Sechs", 80, 3, 6, true)
        @test [findfirst(>(0), p.grid[:, c]) for c in 2:6] == D.track_index.(["HiHat", "HHOpen", "Snare", "Ride", "RideBell"])
        @test p.grid[D.track_index("Kick"), 1] == 2 && p.grid[hh, 1] == 2
        # a file that writes MIDI notes as instrument numbers (38 = snare) instead of counting from 1: the names tell;
        # an instrument without a number goes by its name
        xml = """<score-partwise><part-list><score-part id="P1">
          <score-instrument id="S"><instrument-name>Snare Drum</instrument-name></score-instrument>
          <score-instrument id="H"><instrument-name>Closed Hi-Hat</instrument-name></score-instrument>
          <score-instrument id="T"><instrument-name>Floor Tom</instrument-name></score-instrument>
          <midi-instrument id="S"><midi-unpitched>38</midi-unpitched></midi-instrument>
          <midi-instrument id="H"><midi-unpitched>42</midi-unpitched></midi-instrument></score-part></part-list>
          <part id="P1"><measure number="1"><attributes><divisions>1</divisions></attributes>
          $(join("<note><unpitched/><duration>1</duration><instrument id='$i'/></note>" for i in "SHTH"))</measure></part></score-partwise>"""
        s, notes = import_musicxml(xml)
        @test [findfirst(>(0), only(s.patterns).grid[:, c]) for c in 1:4:13] == D.track_index.(["Snare", "HiHat", "FloorTom", "HiHat"]) && length(notes) == 1
        # the packed form, and the file written by the export
        mktempdir() do d
            f = export_musicxml(joinpath(d, "g.musicxml"), preset("Funk: Ghost Notes"))
            mkpath(joinpath(d, "META-INF"))
            write(joinpath(d, "META-INF", "container.xml"), """<container><rootfiles><rootfile full-path="g.musicxml"/></rootfiles></container>""")
            run(pipeline(`$(D.bsdtar()) --format zip -cf $(joinpath(d, "g.mxl")) -C $d META-INF/container.xml g.musicxml`; stderr = devnull))
            a, _ = import_musicxml(f); b, _ = import_musicxml(joinpath(d, "g.mxl"))
            @test D.archive_names("META-INF/container.xml\r\ng.musicxml\r\n") == ["META-INF/container.xml", "g.musicxml"]   # listing on Windows
            @test bars(a) == bars(b) == bars(preset("Funk: Ghost Notes")) && b.name == "Funk: Ghost Notes"
        end
        @test_throws ErrorException import_musicxml("<html><body/></html>")
        # printing: a PDF in pages, with the table of its objects in order
        long = Song(name = "Lang (ä)", patterns = [preset("Funk: Ghost Notes").patterns[1]], chain = fill(1, 60))
        pdf = D.notation_pdf(long)
        has(pat) = findfirst(Vector{UInt8}(pat), pdf) !== nothing
        tail = String(pdf[first(findlast(Vector{UInt8}("startxref"), pdf)):end])
        xref = parse(Int, split(tail, '\n')[2])
        @test pdf[1:8] == Vector{UInt8}("%PDF-1.4") && pdf[xref+1:xref+4] == Vector{UInt8}("xref") && endswith(tail, "%%EOF\n")
        @test has("/Count 3 ") && has("(1 / 3)") && has("(3 / 3)") && has(vcat(Vector{UInt8}("(Lang \\("), 0xe4))
        obj1 = parse(Int, split(String(pdf[xref+1:xref+60]), '\n')[4][1:10])
        @test pdf[obj1+1:obj1+7] == Vector{UInt8}("1 0 obj") && length(D.notation_pdf(long; paper = :letter, sp = 8)) > length(pdf) ÷ 2
        # the order of the bars: three passes with endings 1, 2 and 3; D.S. al Coda
        xbar(; kw...) = (b = D.XmlBar(); foreach(((k, v),) -> setfield!(b, k, v), pairs(kw)); b)
        @test D.musicxml_order([xbar(forward = true), xbar(volta = [1, 2], times = 3), xbar(volta = [3]), xbar()]) == [1, 2, 1, 2, 1, 3, 4]
        @test D.musicxml_order([xbar(), xbar(segno = true), xbar(tocoda = true), xbar(dalsegno = true), xbar(coda = true)]) == [1, 2, 3, 4, 2, 3, 5]
    end

    @testset "Beispiel-Songs" begin
        for f in filter(endswith(".toml"), readdir(DrumMachine.SONG_DIR; join = true))
            s = load_song(f)
            @test !isempty(s.chain) && all(1 <= i <= length(s.patterns) <= DrumMachine.MAXPATTERNS for i in s.chain)
        end
        s = load_song(joinpath(DrumMachine.SONG_DIR, "Double-Time Swing (Whiplash-Stil).toml"))
        @test s.bpm == 330 && length(s.chain) == 60 && 28 in [p.steps for p in s.patterns]
        @test DrumMachine.orn_string(s.patterns[7], DrumMachine.track_index("Snare")) == "2"^16 * "z"^16   # roll intro
        @test sum(s.patterns[c].steps for c in s.chain) == 73 * 16 + 8 * 28   # 81 bars, 8 of them in 7/4
        @test length(s.patterns) == 17 && s.tracks[DrumMachine.track_index("Crash")].swap
    end

    @testset "Speichern/Laden" begin
        s = preset("Funk: Ghost Notes"); s.tracks[2].mute = true; s.bpm = 97; s.swing_on = 8; s.mono = true; s.human = 0.35
        s.tracks[2].feel = 7.5
        mktempdir() do d
            f = save_song(joinpath(d, "x.toml"), s)
            s2 = load_song(f)
            @test s2.patterns[1].grid == s.patterns[1].grid
            @test s2.tracks[2].mute && s2.bpm == 97 && s2.swing_on == 8 && s2.mono && s2.human == 0.35
            @test s2.tracks[2].feel == 7.5 && s2.tracks[1].feel == 0 && !haskey(DrumMachine.track_to_dict(s2.tracks[1]), "feel_ms")
            # old file (no swing_version) with triplets and 0.5 -> exact triplets
            d = DrumMachine.song_to_dict(preset("Blues: Jump / Swing"))
            d["swing"] = 0.5; delete!(d, "swing_version")
            @test DrumMachine.song_from_dict(d).swing == 2 / 3
            d["swing_version"] = 2
            @test DrumMachine.song_from_dict(d).swing == 0.5
            x = DrumMachine.song_from_dict(Dict{String,Any}("bpm" => 0, "countin" => -1, "steps_per_beat" => 0, "repeats" => 0))
            @test (x.bpm, x.countin, x.steps_per_beat, x.repeats) == (100.0, 0, 4, 1)        # nonsense clamped
            y = DrumMachine.song_from_dict(Dict{String,Any}("human" => 5, "track" => Dict("Snare" => Dict("feel_ms" => -90))))
            @test y.human == 2.0 && y.tracks[2].feel == -40
            x = DrumMachine.song_from_dict(Dict{String,Any}("bpm" => 1000, "countin" => 9))
            @test (x.bpm, x.countin) == (400.0, 4)
            save_song(f, s2); @test !isfile(f * ".tmp")                                         # written via temp file
        end
    end

    @testset "Letzte Sitzung" begin
        D = DrumMachine
        cfg = mktempdir()
        withenv("XDG_CONFIG_HOME" => cfg) do
            @test D.load_session() === nothing                    # first start: nothing stored
            s = D.preset("Rock: 8tel")
            push!(s.patterns, copy(s.patterns[1]))
            s.bpm = 123; s.kit = "808 (Synth)"; s.chain = [1, 2, 2]
            eng = D.Engine(s, syn)
            eng.edit_pat = 2; eng.songmode = true
            ses = D.new_session()
            f = joinpath(cfg, "mein.toml"); D.save_song(f, s)
            ses.edit_path[] = f; ses.edit_name[] = s.name
            @test D.save_session(eng, ses)
            @test !D.save_session(eng, ses)                       # unchanged: not written again
            r = D.load_session()
            @test r.song.bpm == 123 && r.song.kit == "808 (Synth)" && r.song.chain == [1, 2, 2]
            @test r.edit_pat == 2 && r.songmode && r.edit_path == f && r.edit_name == s.name
            @test !r.edit_on                                      # toggle was not switched on
            ses.edit_on[] = true; D.save_session(eng, ses)
            @test D.load_session().edit_on
            rm(f)                                                 # edited file gone: edit mode off
            r = D.load_session()
            @test r.edit_path == "" && r.edit_name == "" && !r.edit_on
            write(D.last_song_path(), "kaputt = [")              # unreadable file: fresh start
            @test D.load_session() === nothing
        end
    end
    @testset "Lo-Fi behält die Dynamik" begin
        D = DrumMachine
        x = Float32.(0.5 .* sin.(2π .* 200 .* (0:4409) ./ 44100))
        pk(a) = maximum(abs, D.lofi(hcat(a .* x, a .* x)))
        @test pk(1.8f0) ≈ 0.95f0 atol = 1e-4                     # loud: limited to 0.95
        @test pk(0.02f0) < 0.1                                    # quiet stays quiet
        @test pk(0.2f0) > pk(0.02f0)
    end
    @testset "GC-Pause" begin
        D = DrumMachine
        g = D.GCPause(0, false, 0.0, false, 0)
        up(a; free = 8 * 1024^3) = D.gcpause_update!(a; g, free)
        @test up(true) == :none && !g.off                        # off: nothing happens
        D.gcpause_set!(5; g)
        @test up(false) == :none && !g.off                       # not playing
        @test up(true) == :paused && g.off && g.until > time() + 290
        @test up(true) == :none && g.off
        @test up(false) == :stopped && !g.off
        @test up(true) == :paused
        g.until = time() - 1
        @test up(true) == :time && !g.off && g.spent
        @test up(true) == :none && !g.off                        # used up until the next stop
        @test up(false) == :none && !g.spent
        @test up(true; free = 0) == :none && !g.off              # too little memory: no pause
        @test up(true) == :paused
        @test up(true; free = 0) == :memory && !g.off
        up(false); up(true); D.gcpause_set!(0; g)                # choosing "off" releases right away
        @test !g.off && GC.enable(true)                          # collector is on again
    end
end
