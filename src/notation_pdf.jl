# Printing the notation: the sheet of notation.jl as a PDF, black on white, in pages.
# The PDF is written directly (lines, curves and text in the standard fonts of every PDF reader),
# so it is sharp at any size and needs no extra package.

const PDF_PAPER = Dict(:a4 => (595.28, 841.89), :letter => (612.0, 792.0))      # points (1/72 inch)

# Widths of the characters 32 to 126 in Helvetica, in 1/1000 of the font size (for centred text).
const PDF_WIDTHS = (278, 278, 355, 556, 556, 889, 667, 191, 333, 333, 389, 584, 278, 333, 278, 278,
                    556, 556, 556, 556, 556, 556, 556, 556, 556, 556, 278, 278, 584, 584, 584, 556,
                    1015, 667, 667, 722, 722, 667, 611, 778, 722, 278, 500, 667, 556, 833, 722, 778,
                    667, 778, 722, 667, 611, 722, 667, 944, 667, 667, 611, 278, 278, 278, 469, 556,
                    333, 556, 556, 500, 556, 556, 278, 556, 556, 222, 222, 500, 222, 833, 556, 556,
                    556, 556, 333, 500, 278, 556, 500, 722, 500, 500, 500, 334, 260, 334, 584)
pdf_width(s::AbstractString, size) = sum(c -> ' ' <= c <= '~' ? PDF_WIDTHS[Int(c)-31] : 556, s; init = 0) * size / 1000

# Characters outside Latin-1 that the standard encoding of PDF (WinAnsi) has
const PDF_CHARS = Dict('€' => 0x80, '„' => 0x84, '…' => 0x85, '‘' => 0x91, '’' => 0x92, '“' => 0x93, '”' => 0x94,
                       '•' => 0x95, '–' => 0x96, '—' => 0x97)

"A string as a PDF text literal, in the WinAnsi encoding."
function pdf_text(s::AbstractString)
    out = UInt8[UInt8('(')]
    for c in s
        b = c <= '~' ? UInt8(c) : '\u00a0' <= c <= 'ÿ' ? UInt8(UInt32(c)) : get(PDF_CHARS, c, UInt8('?'))
        b in (UInt8('('), UInt8(')'), UInt8('\\')) && push!(out, UInt8('\\'))
        push!(out, b < 0x20 ? UInt8(' ') : b)
    end
    push!(out, UInt8(')'))
    return out
end

pdf_num(x) = (s = string(round(Float64(x); digits = 2)); endswith(s, ".0") ? s[1:end-2] : s)

"""
    notation_pdf(song; paper = :a4, sp = 5.5, margin = 40) -> Vector{UInt8}

The notation of `song` as a PDF document (see [`export_notation_pdf`](@ref)).
"""
function notation_pdf(song::Song; paper::Symbol = :a4, sp::Real = 5.5, margin::Real = 40)
    haskey(PDF_PAPER, paper) || throw(ArgumentError("paper must be :a4 or :letter"))
    pw, ph = PDF_PAPER[paper]
    sp = Float32(sp)
    width = pw - 2margin
    sh = sheet(song; width, sp)
    foot = 22.0                                            # room for the page number
    room = ph - 2margin - foot
    # pages: whole rows, the title belongs to the first one
    pages = Tuple{Float32,Float32}[]                       # y range (top, bottom) of the sheet on each page
    top = 0.0f0
    for (k, (_, rbot)) in enumerate(sh.rows)
        if top - rbot > room && k > 1 && sh.rows[k][1] < top
            push!(pages, (top, sh.rows[k][1])); top = sh.rows[k][1]
        end
    end
    push!(pages, (top, isempty(sh.rows) ? -Float32(room) : sh.rows[end][2]))
    npages = length(pages)

    streams = Vector{UInt8}[]
    k = 0.5523                                             # circle from four curves
    for (n, (ytop, ybot)) in enumerate(pages)
        io = IOBuffer()
        p(xs...) = (print(io, xs...); print(io, '\n'))
        here(y) = ybot <= y <= ytop + 0.01f0 && !(y == ybot && n < npages)     # on this page
        X(x) = pdf_num(margin + x)
        Y(y) = pdf_num(ph - margin + (y - ytop))
        function segments(v, lw; gray = 0, cap = 0)
            any(i -> here(v[i][2]), 1:2:length(v)) || return
            p(pdf_num(lw), " w ", cap, " J ", gray, " G")
            for i in 1:2:length(v)-1
                here(v[i][2]) || continue
                p(X(v[i][1]), " ", Y(v[i][2]), " m ", X(v[i+1][1]), " ", Y(v[i+1][2]), " l")
            end
            p("S")
        end
        # an ellipse with half axes a, b, turned by `rot`: filled, or drawn with a line of width `lw`
        function ellipse(pt, a, b, rot; lw = 0.0)
            c, s = cos(rot), sin(rot)
            p("q ", pdf_num(c * a), " ", pdf_num(s * a), " ", pdf_num(-s * b), " ", pdf_num(c * b), " ", X(pt[1]), " ", Y(pt[2]), " cm")
            lw > 0 && p(pdf_num(lw / a), " w")
            p("1 0 m 1 $k $k 1 0 1 c -$k 1 -1 $k -1 0 c -1 -$k -$k -1 0 -1 c $k -1 1 -$k 1 0 c ", lw > 0 ? "S" : "f", " Q")
        end
        function texts(name, size, font; gray = 0, align = :left, lift = 0.0)
            fs = size * sp
            for (pt, str) in get(sh.texts, name, Tuple{Point2f,String}[])
                here(pt[2]) || continue
                x = margin + pt[1] - (align === :center ? pdf_width(str, fs) / 2 : 0)
                p("BT /", font, " ", pdf_num(fs), " Tf ", gray, " g ", pdf_num(x), " ", Y(pt[2] - lift * fs), " Td ")
                write(io, pdf_text(str)); p(" Tj ET")
            end
        end
        thin = sp / 10                                     # the fixed line widths of the window are meant for a staff space of 10
        segments(sh.staff, 0.8 * thin; gray = 0.35)
        segments(sh.barlines, 0.9 * thin; gray = 0.25)
        segments(sh.stems, 1.2 * thin)
        segments(sh.beams, 0.5 * sp)
        segments(sh.flags, 0.26 * sp)
        segments(sh.xheads, 0.15 * sp)
        segments(sh.xbold, 0.27 * sp)
        segments(sh.strokes, 0.19 * sp; cap = 1)
        p("0 g 0 G")
        for pt in sh.heads
            here(pt[2]) && ellipse(pt, 0.65 * sp, 0.45 * sp, 0.38)
        end
        for pt in sh.graces
            here(pt[2]) && ellipse(pt, 0.4 * sp, 0.275 * sp, 0.38)
        end
        for pt in sh.dots
            here(pt[2]) && ellipse(pt, 0.18 * sp, 0.18 * sp, 0.0)
        end
        for pt in sh.rings
            here(pt[2]) && ellipse(pt, 0.7 * sp, 0.7 * sp, 0.0; lw = 1.3 * thin)
        end
        p("0.8 0.12 0.12 rg")
        for pt in sh.arms
            here(pt[2]) && ellipse(pt, 0.8 * sp, 0.8 * sp, 0.0)
        end
        p("0 g")
        p(pdf_num(1.5 * thin), " w 0 J")
        for pt in sh.diamonds
            here(pt[2]) || continue
            r = 0.62 * sp
            p(X(pt[1] - r), " ", Y(pt[2]), " m ", X(pt[1]), " ", Y(pt[2] + r), " l ", X(pt[1] + r), " ", Y(pt[2]), " l ",
              X(pt[1]), " ", Y(pt[2] - r), " l h S")
        end
        texts(:title, 1.8, "F2")
        texts(:info, 1.25, "F1"; gray = 0.35)
        texts(:barno, 1.15, "F1"; gray = 0.35)
        texts(:pat, 1.0, "F1"; gray = 0.6)
        texts(:timesig, 2.3, "F2"; align = :center, lift = 0.36)
        texts(:tuplet, 1.15, "F3"; align = :center, lift = 0.36)
        texts(:cond, 0.95, "F1"; gray = 0.35, align = :center, lift = 0.36)
        texts(:paren, 1.7, "F1"; align = :center, lift = 0.27)
        texts(:buzz, 1.5, "F2"; align = :center, lift = 0.26)
        texts(:staffname, 1.1, "F1"; gray = 0.25)
        texts(:syll, 1.05, "F1"; align = :center, lift = 0.36)
        texts(:call, 1.05, "F3"; align = :center, lift = 0.36)
        texts(:arm, 1.1, "F2"; gray = 1, align = :center, lift = 0.36)
        # foot: the song on the left, the page in the middle
        p("BT /F1 8 Tf 0.4 g ", pdf_num(margin), " ", pdf_num(margin - 6), " Td "); write(io, pdf_text(song.name)); p(" Tj ET")
        label = string(n, " / ", npages)
        p("BT /F1 8 Tf 0.4 g ", pdf_num(pw / 2 - pdf_width(label, 8) / 2), " ", pdf_num(margin - 6), " Td ")
        write(io, pdf_text(label)); p(" Tj ET")
        push!(streams, take!(io))
    end

    # the document: catalog, page tree, three fonts, then a page and its content for every page
    out = IOBuffer()
    offsets = Int[]
    obj!(body) = (push!(offsets, position(out)); print(out, length(offsets), " 0 obj\n"); body(); print(out, "\nendobj\n"))
    write(out, "%PDF-1.4\n%", UInt8[0xe2, 0xe3, 0xcf, 0xd3], "\n")
    obj!(() -> print(out, "<< /Type /Catalog /Pages 2 0 R >>"))
    kids = join(("$(4 + 2i) 0 R" for i in 1:npages), " ")
    obj!(() -> print(out, "<< /Type /Pages /Count ", npages, " /Kids [", kids, "] >>"))
    for f in ("Helvetica", "Helvetica-Bold", "Helvetica-Oblique")
        obj!(() -> print(out, "<< /Type /Font /Subtype /Type1 /BaseFont /", f, " /Encoding /WinAnsiEncoding >>"))
    end
    for (i, s) in enumerate(streams)
        obj!(() -> print(out, "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ", pdf_num(pw), " ", pdf_num(ph), "] /Contents ", 5 + 2i, " 0 R",
                         " /Resources << /Font << /F1 3 0 R /F2 4 0 R /F3 5 0 R >> >> >>"))
        obj!(() -> (print(out, "<< /Length ", length(s), " >>\nstream\n"); write(out, s); print(out, "\nendstream")))
    end
    xref = position(out)
    print(out, "xref\n0 ", length(offsets) + 1, "\n0000000000 65535 f \n")
    for o in offsets
        print(out, lpad(o, 10, '0'), " 00000 n \n")
    end
    print(out, "trailer\n<< /Size ", length(offsets) + 1, " /Root 1 0 R /Info << /Title ")
    write(out, pdf_text(song.name))
    print(out, " /Creator (DrumMachine.jl) >> >>\nstartxref\n", xref, "\n%%EOF\n")
    return take!(out)
end

"""
    export_notation_pdf(path, song; paper = :a4, sp = 5.5, margin = 40) -> path

Writes the notation of `song` as a PDF for printing: black on white, the rows of the notation
window broken into pages, the title on the first page, song name and page number at the foot.

`paper` is `:a4` or `:letter`, `sp` the staff space in points (1/72 inch; 5.5 gives about three
bars of 16ths in a row, larger notes with a larger value), `margin` the page margin in points.
The file holds lines, curves and text, no pictures, so it stays sharp at any size.
"""
function export_notation_pdf(path::AbstractString, song::Song; kw...)
    mkpath(dirname(abspath(path)))
    write(path, notation_pdf(song; kw...))
    logev("notation PDF exported"; path, song = song.name, bars = length(song.chain))
    return path
end

"Opens `path` with the program the system uses for it (the PDF viewer, to print from there)."
function open_file(path::AbstractString)
    cmd = Sys.isapple() ? `open $path` : Sys.iswindows() ? `cmd /c start "" $path` : `xdg-open $path`
    try
        Base.run(pipeline(cmd; stdout = devnull, stderr = devnull); wait = false)
        return true
    catch
        return false
    end
end
