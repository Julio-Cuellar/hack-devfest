"""Genera los logotipos SVG de Bóveda PyME con texto convertido a trazos (sin dependencia de fuentes)."""
import sys
from fontTools.ttLib import TTFont
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.boundsPen import BoundsPen

FONTS = sys.argv[1]
OUT = sys.argv[2]

def text_path(font_file, text, size, x0, baseline, tracking=0.0):
    f = TTFont(font_file)
    gs = f.getGlyphSet()
    cmap = f.getBestCmap()
    upm = f["head"].unitsPerEm
    s = size / upm
    pen = SVGPathPen(gs)
    x = x0
    hmtx = f["hmtx"]
    for ch in text:
        g = cmap[ord(ch)]
        tp = TransformPen(pen, (s, 0, 0, -s, x, baseline))
        gs[g].draw(tp)
        x += hmtx[g][0] * s + tracking * size
    return pen.getCommands(), x

# Isotipo: puerta de bóveda. Marco cuadrado, anillo del disco, tres pernos de cierre y núcleo de latón.
def isotipo(fill, ring, core, x=0, y=0, size=48):
    k = size / 48
    def t(v):
        return round(v * k, 3)
    cx, cy = x + t(24), y + t(24)
    bolts = []
    # pernos a 0°, 120°, 240° (derecha, abajo-izq, arriba-izq): cerrojos de la puerta
    import math
    for ang in (0, 120, 240):
        a = math.radians(ang)
        r1, r2 = t(13.5), t(19)
        x1, y1 = cx + r1 * math.cos(a), cy + r1 * math.sin(a)
        x2, y2 = cx + r2 * math.cos(a), cy + r2 * math.sin(a)
        bolts.append(f'<line x1="{x1:.2f}" y1="{y1:.2f}" x2="{x2:.2f}" y2="{y2:.2f}" stroke="{ring}" stroke-width="{t(3.5)}" stroke-linecap="round"/>')
    return (
        f'<rect x="{x}" y="{y}" width="{size}" height="{size}" rx="{t(11)}" fill="{fill}"/>'
        f'<circle cx="{cx}" cy="{cy}" r="{t(11)}" fill="none" stroke="{ring}" stroke-width="{t(3.5)}"/>'
        + "".join(bolts) +
        f'<circle cx="{cx}" cy="{cy}" r="{t(4)}" fill="{core}"/>'
    )

TINTA, LATON, ACERO, BLANCO = "#15233B", "#9A7432", "#636E82", "#FFFFFF"
bold = f"{FONTS}/ibm-plex-sans-latin-700-normal.woff"
med = f"{FONTS}/ibm-plex-sans-latin-500-normal.woff"

def write(name, w, h, body, title="Bóveda PyME"):
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" width="{w}" height="{h}" role="img" aria-labelledby="t">'
           f'<title id="t">{title}</title>{body}</svg>\n')
    open(f"{OUT}/{name}", "w").write(svg)

# Isotipos
write("isotipo.svg", 48, 48, isotipo(TINTA, BLANCO, LATON))
write("isotipo-oscuro.svg", 48, 48, isotipo(BLANCO, TINTA, LATON))
write("isotipo-mono-negro.svg", 48, 48, isotipo("#000000", "#FFFFFF", "#FFFFFF"))
write("isotipo-mono-blanco.svg", 48, 48, isotipo("#FFFFFF", "#000000", "#000000"))

# Horizontal: isotipo 48 + 14 gap + wordmark
def horizontal(fname, iso_fill, iso_ring, iso_core, word_col, pyme_col):
    p1, x1 = text_path(bold, "Bóveda", 30, 62, 35, tracking=-0.01)
    p2, x2 = text_path(med, "PyME", 30, x1 + 8, 35, tracking=0.0)
    w = int(x2 + 2)
    body = isotipo(iso_fill, iso_ring, iso_core) + f'<path d="{p1}" fill="{word_col}"/><path d="{p2}" fill="{pyme_col}"/>'
    write(fname, w, 48, body)
    return w

horizontal("logo-horizontal.svg", TINTA, BLANCO, LATON, TINTA, ACERO)
horizontal("logo-horizontal-oscuro.svg", BLANCO, TINTA, LATON, BLANCO, "#B8C2D3")
horizontal("logo-horizontal-mono-negro.svg", "#000000", "#FFFFFF", "#FFFFFF", "#000000", "#000000")
horizontal("logo-horizontal-mono-blanco.svg", "#FFFFFF", "#000000", "#000000", "#FFFFFF", "#FFFFFF")

# Vertical / apilado
p1, x1 = text_path(bold, "Bóveda", 26, 0, 0)
pw = x1
p2, x2 = text_path(med, "PyME", 26, 0, 0)
W = int(max(pw, x2)) + 4
pa, _ = text_path(bold, "Bóveda", 26, (W - pw) / 2, 100)
pb, _ = text_path(med, "PyME", 26, (W - x2) / 2, 130)
write("logo-vertical.svg", W, 140, isotipo(TINTA, BLANCO, LATON, x=(W - 56) / 2, y=0, size=56) + f'<path d="{pa}" fill="{TINTA}"/><path d="{pb}" fill="{ACERO}"/>')

# Favicon (simplificado: sin pernos para legibilidad a 16px)
fav = (f'<rect width="32" height="32" rx="7" fill="{TINTA}"/>'
       f'<circle cx="16" cy="16" r="8" fill="none" stroke="#FFFFFF" stroke-width="3"/>'
       f'<line x1="24" y1="16" x2="28" y2="16" stroke="#FFFFFF" stroke-width="3" stroke-linecap="round"/>'
       f'<circle cx="16" cy="16" r="3" fill="#C9A15A"/>')
write("favicon.svg", 32, 32, fav)
print("ok")
