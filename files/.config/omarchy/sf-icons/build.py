# Build "Omarchy SF Icons": Nerd Font codepoints used by the Omarchy shell, drawn with
# SF Symbols from SF-Pro.ttf. fontconfig puts it behind SF Pro Text for quickshell only,
# so shell widgets show SF Symbols without cloning them.
# Run: uv run --with fonttools==4.55.0 --with skia-pathops python build.py   (output: ~/.local/share/fonts/omarchy-sf-icons.ttf)
# (fonttools 4.56+ writes cubic glyf flags the subset cannot keep: "Cubic flags require the extended GLYF table")
import os
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer
from fontTools import subset

SRC = os.path.expanduser("~/.local/share/fonts/apple/SF-Pro.ttf")
OUT = os.environ.get("OUT") or os.path.expanduser("~/.local/share/fonts/omarchy-sf-icons.ttf")
FAMILY = "Omarchy SF Icons"

# Nerd codepoint -> SF Symbols offset from U+100000
MAP = {
    0xEEE8: 0x2A3,   # volume muted -> speaker.slash.fill
    0xF026: 0x2A5,   # volume low -> speaker.wave.1.fill
    0xF027: 0x2A7,   # volume medium -> speaker.wave.2.fill
    0xF028: 0x2A9,   # volume high -> speaker.wave.3.fill
    0xF02CB: 0x448,  # headphones
    0xF036C: 0x2B1,  # microphone -> mic.fill
    0xF036D: 0x2B3,  # microphone off -> mic.slash.fill
    0xF092F: 0x647, 0xF091F: 0x647, 0xF0922: 0x647, 0xF0925: 0x647, 0xF0928: 0x647,  # wifi
    0xF092E: 0x648,  # wifi off -> wifi.slash
    0xF0200: 0x886,  # ethernet -> point.3.filled.connected
    0xF0379: 0x8B9, 0xF037A: 0x8B9,  # monitor(s) -> display
    # Weather (Weather Icons codepoints of the weather widget/panel, Model.js iconForCode):
    # the thin outline set read as smudges in the bar; filled SF weather symbols instead.
    0xE30D: 0x1AE,  # day sunny -> sun.max.fill
    0xE32B: 0x1C1,  # night clear -> moon.stars.fill
    0xE302: 0x1D5,  # day cloudy -> cloud.sun.fill
    0xE32E: 0x1DB,  # night cloudy -> cloud.moon.fill
    0xE33D: 0x1C3,  # cloudy / default -> cloud.fill
    0xE313: 0x1CB, 0xE346: 0x1CB,  # fog -> cloud.fog.fill
    0xE308: 0x1D7,  # day showers -> cloud.sun.rain.fill
    0xE333: 0x1DD,  # night showers -> cloud.moon.rain.fill
    0xE30A: 0x1CF, 0xE327: 0x1CF, 0xE31A: 0x1CF,  # snow -> cloud.snow.fill
    0xE3AD: 0x1D1,  # sleet -> cloud.sleet.fill
    0xE31D: 0x1E1,  # thunderstorm -> cloud.bolt.rain.fill
    0xE318: 0x1C7,  # rain -> cloud.rain.fill
    # media (Now Playing in the bar, its popup, players in the sound panel)
    0xF040A: 0x284,  # play -> play.fill
    0xF03E4: 0x286,  # pause -> pause.fill
    0xF04AE: 0x28A,  # skip previous -> backward.fill
    0xF04AD: 0x28C,  # skip next -> forward.fill
}

font = TTFont(SRC)
font = instancer.instantiateVariableFont(font, {"wght": 500, "wdth": 100, "opsz": 17})
cmap = font.getBestCmap()
glyphs = {nerd: cmap[0x100000 + sf] for nerd, sf in MAP.items()}

opts = subset.Options()
opts.name_IDs = ["*"]
opts.notdef_outline = True
sub = subset.Subsetter(opts)
sub.populate(glyphs=sorted(set(glyphs.values())))
sub.subset(font)

for table in font["cmap"].tables:
    if table.isUnicode():
        table.cmap = {}
        if table.format in (12, 13) or table.platEncID in (10,):
            table.cmap = dict(glyphs)
        else:
            table.cmap = {cp: g for cp, g in glyphs.items() if cp <= 0xFFFF}

# Bluetooth has no SF Symbol (Apple ships it as an image), so draw the rune here with the
# same height, round caps and stroke weight as the medium SF Symbols above.
import pathops
from fontTools.pens.ttGlyphPen import TTGlyphPen

STROKE, BOTTOM, TOP, ADV = int(os.environ.get("BT_STROKE", 290)), -110, 1550, 2111

def stroked(points, closed=False):
    path = pathops.Path()
    path.moveTo(*points[0])
    for pt in points[1:]:
        path.lineTo(*pt)
    if closed:
        path.close()
    path.stroke(STROKE, pathops.LineCap.ROUND_CAP, pathops.LineJoin.ROUND_JOIN, 4)
    path.convertConicsToQuads()
    return path

def dot(x, y, r):
    path = pathops.Path()
    k = 0.5523 * r
    path.moveTo(x + r, y)
    path.cubicTo(x + r, y + k, x + k, y + r, x, y + r)
    path.cubicTo(x - k, y + r, x - r, y + k, x - r, y)
    path.cubicTo(x - r, y - k, x - k, y - r, x, y - r)
    path.cubicTo(x + k, y - r, x + r, y - k, x + r, y)
    path.close()
    return path

def rune(cx):
    h = TOP - BOTTOM
    w = h * float(os.environ.get("BT_W", 0.29))
    lo, hi = BOTTOM + h * 0.25, TOP - h * 0.25
    return stroked([(cx - w, hi), (cx + w, lo), (cx, BOTTOM), (cx, TOP), (cx + w, hi), (cx - w, lo)])

def union(*paths):
    out = pathops.Path()
    for p in paths:
        out = pathops.op(out, p, pathops.PathOp.UNION)
    return out

cx = ADV / 2
mid = (BOTTOM + TOP) / 2
plain = union(rune(cx))
connected = union(rune(cx), dot(cx - 0.42 * (TOP - BOTTOM), mid, STROKE * 0.6),
                  dot(cx + 0.42 * (TOP - BOTTOM), mid, STROKE * 0.6))
# Off: the rune crossed out, top-left to bottom-right, with a thin gap cut around the
# bar so the two read apart even at the bar's 13 px.
h = TOP - BOTTOM
slash_pts = [(cx - 0.36 * h, TOP - 0.02 * h), (cx + 0.36 * h, BOTTOM + 0.02 * h)]
gap = pathops.Path(); gap.moveTo(*slash_pts[0]); gap.lineTo(*slash_pts[1])
gap.stroke(STROKE * float(os.environ.get("BT_GAP", 1.8)), pathops.LineCap.ROUND_CAP, pathops.LineJoin.ROUND_JOIN, 4)
gap.convertConicsToQuads()
off = union(pathops.op(rune(cx), gap, pathops.PathOp.DIFFERENCE), stroked(slash_pts))

for cp, path in ((0xF00AF, plain), (0xF00B1, connected), (0xF00B2, off)):
    gname = "bt%X" % cp
    pen = TTGlyphPen(None)
    path.draw(pen)
    glyph = pen.glyph()
    glyph.recalcBounds(font["glyf"])
    font["glyf"][gname] = glyph
    font["hmtx"][gname] = (ADV, glyph.xMin)
    glyphs[cp] = gname
# glyf appends new names to its own order; make the font use it.
font.setGlyphOrder(list(font["glyf"].glyphOrder))
for table in font["cmap"].tables:
    if table.isUnicode() and (table.format in (12, 13) or table.platEncID in (10,)):
        table.cmap = dict(glyphs)

name = font["name"]
for rec in list(name.names):
    if rec.nameID in (1, 4, 16):
        rec.string = FAMILY
    elif rec.nameID == 6:
        rec.string = FAMILY.replace(" ", "")
    elif rec.nameID in (2, 17):
        rec.string = "Regular"
font.save(OUT)
print("wrote", OUT, len(glyphs), "codepoints")
