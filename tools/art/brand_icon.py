"""开脉 · 青玉灵印 — original pixel application icon (style A).

Run: python tools/art/brand_icon.py
Dependencies: Python 3.10+ and Pillow. No network, fonts or third-party art are
used for the icon itself. Every icon pixel is painted from the matrices and
integer geometry in this file with a fixed, fully opaque sRGB palette.

The 64 px master has hand-set 23x27 「开」 and 25x27 「脉」 bitmaps. The 32 px
and 16 px icons are separate native drawings, not resampled masters. Preview
captions use a system font when available; fonts never enter the icon pixels.
"""
from __future__ import annotations

import hashlib
import os
import struct
import xml.etree.ElementTree as ET
from io import BytesIO
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
BRAND = ROOT / "assets" / "brand"
SHOTS = ROOT / "docs" / "screenshots"
ROOT_ICON = ROOT / "icon.svg"
NEAREST = Image.Resampling.NEAREST

# Fixed opaque sRGB palette — no alpha blending, antialiasing or gradients in icons.
PALETTE = {
    # Deep ink field
    "INK0": "#031218", "INK1": "#04151C", "BG0": "#05171E", "BG1": "#08232A",
    # Stepped jade plaque: engraved groove -> shadow -> face -> lit rim
    "J0": "#061F27", "J1": "#0A2A33", "J2": "#0D343D", "J3": "#10424A",
    "J4": "#16545A", "J5": "#21706D",
    # Warm gold: umber shadow, body, lit facet, hot glint
    "G0": "#8F4C23", "G1": "#C47B32", "G2": "#F2B24C", "G3": "#FFD778", "G4": "#FFF0B3",
    # Jade / mint 脉: deep shade, body, light, lit edge, hot
    "M0": "#0B5C57", "M1": "#168D80", "M2": "#32C3A8", "M3": "#67E8C4", "M4": "#A9FBD9", "M5": "#E8FFF1",
}
PALETTE_RGB = {name: tuple(bytes.fromhex(hexv.lstrip("#"))) for name, hexv in PALETTE.items()}
RGB_TO_HEX = {v: k for k, v in PALETTE_RGB.items()}
ICO_SIZES = (16, 24, 32, 48, 64, 128, 256)


def rgb(name: str) -> tuple[int, int, int, int]:
    return (*PALETTE_RGB[name], 255)


# ---------------------------------------------------------------------------
# 64 px master glyphs. '#' is a solid brush pixel; '.' is open jade.
# ---------------------------------------------------------------------------
KAI_MASTER = [  # 开, 23 x 27: two crowns, crossed by a longer central bar.
    ".......................",  # 00
    "...##################..",  # 01  swept top bar
    ".#####################.",  # 02  flared ends
    "..####################.",  # 03
    ".......####....####....",  # 04  stems drop from the crown
    ".......####....####....",  # 05
    ".......####....####....",  # 06
    ".......####....####....",  # 07
    ".......####....####....",  # 08
    ".......####....####....",  # 09
    ".......####....####....",  # 10
    ".#####################.",  # 11  long gold cross-bar
    "#######################",  # 12
    "######################.",  # 13
    "......####.....####....",  # 14  left leg drifts outward
    "......####.....####....",  # 15
    "......####.....####....",  # 16
    ".....####......####....",  # 17
    ".....####......####....",  # 18
    ".....####......####....",  # 19
    "....#####......####....",  # 20  brush belly
    "...#####.......####....",  # 21
    "..#####........####....",  # 22
    ".#####.........#####...",  # 23  right foot flares
    ".####..........#####...",  # 24
    "..###..........#####...",  # 25
    "...##...........####...",  # 26  tapered left tip
]

MAI_MASTER = [  # 脉, 25 x 27: 月 on the left, 永-like right hand with hooked 月 foot.
    "...............##........",  # 00  spirit dot
    "...............###.......",  # 01
    ".#########......###......",  # 02
    "##########......####.....",  # 03
    "##########.......####....",  # 04
    ".###...###...............",  # 05  gap under the dot
    ".###...###..##########...",  # 06  roof of the right component
    ".###...###.##############",  # 07
    ".###...###.###########.##",  # 08
    ".###...###......###...##.",  # 09
    ".#########.####.###..##..",  # 10  left wing of 永
    ".#########.####.###.##...",  # 11
    ".#########..###.#####....",  # 12  right wing meets the spine
    ".###...###..###.#####....",  # 13
    ".###...###..###.######...",  # 14
    ".###...###..##..###.###..",  # 15
    ".###...###..##..###.###..",  # 16
    ".#########..##..###..###.",  # 17
    ".#########.###..###..###.",  # 18
    ".#########.###..###...###",  # 19
    ".###...###.###..###...###",  # 20
    "####...###.##..####....##",  # 21
    "####...###.##..###.....##",  # 22
    "###....###.##.####......#",  # 23  hooked foot turns inward
    "###...####....###........",  # 24
    "##...####....###.........",  # 25
    "#...####....###..........",  # 26  left sweep and centre hook taper
]

# Native 32 px drawings: 开 11 x 16, 脉 14 x 17. Thicker strokes and fewer
# interior turns than the 64 px glyphs keep both marks separate at 1:1.
KAI_32 = [
    ".#########.",
    ".#########.",
    "..###.###..",
    "..###.###..",
    "..###.###..",
    "..###.###..",
    "###########",
    "###########",
    "..###.###..",
    "..###.###..",
    ".###..###..",
    ".###..###..",
    "###...###..",
    "###...###..",
    "##....###..",
    "##....####.",
]

MAI_32 = [
    "#####....##...",
    "#####....##...",
    "##.##.....##..",
    "##.##.........",
    "##.##..######.",
    "#####.########",
    "#####....##.##",
    "##.##.##.##.#.",
    "##.##.##.###..",
    "#####.##.###..",
    "#####.##.####.",
    "##.##.##.##.##",
    "##.##.##.##.##",
    "##.##.#..##.##",
    "##.##.#.###.##",
    "#.###..###...#",
    ".###..###....#",
]

# Native 16 px reduced drawings: 开 keeps its two bars/two legs in five pixels;
# 脉 keeps the jade 月 frame and a compact flowing right-hand spark.
KAI_16 = [
    "#####",
    "#####",
    "##.##",
    "##.##",
    "#####",
    "#####",
    "##.##",
    "#..##",
    "..###",
]

MAI_16 = [
    "###..#",
    "#.#.##",
    "#.#...",
    "###.##",
    "#.#.##",
    "#.#..#",
    "###.##",
    "#.#.#.",
    ".##.#.",
]

MASKS = (
    ("KAI_MASTER", KAI_MASTER, 23, 27),
    ("MAI_MASTER", MAI_MASTER, 25, 27),
    ("KAI_32", KAI_32, 11, 16),
    ("MAI_32", MAI_32, 14, 17),
    ("KAI_16", KAI_16, 5, 9),
    ("MAI_16", MAI_16, 6, 9),
)


def validate_masks() -> None:
    for name, rows, w, h in MASKS:
        assert len(rows) == h, (name, "height", len(rows))
        for i, row in enumerate(rows):
            assert len(row) == w, (name, i, len(row), row)
            assert set(row) <= {".", "#"}, (name, i)
        assert any("#" in row for row in rows), name


validate_masks()


def stamp_mask(pixels, ox: int, oy: int, rows) -> set[tuple[int, int]]:
    return {(ox + x, oy + y) for y, row in enumerate(rows) for x, c in enumerate(row) if c == "#"}


def outline_of(mask: set[tuple[int, int]]) -> set[tuple[int, int]]:
    out = set()
    for x, y in mask:
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                if dx or dy:
                    out.add((x + dx, y + dy))
    return out - mask


def paint_bevel(pixels, mask, outline_col, hi, main, shadow, glint=None) -> None:
    """Chisel the brush: one-pixel ink outline, upper-left key light, lower-right shade."""
    for x, y in outline_of(mask):
        pixels[x, y] = rgb(outline_col)
    for x, y in mask:
        up = (x, y - 1) not in mask
        left = (x - 1, y) not in mask
        down = (x, y + 1) not in mask
        right = (x + 1, y) not in mask
        if glint is not None and up and left:
            color = glint
        elif up or left:
            color = hi
        elif down or right:
            color = shadow
        else:
            color = main
        pixels[x, y] = rgb(color)


def bevel_edges(mask: set[tuple[int, int]]) -> tuple[set, set]:
    edge = set()
    for x, y in mask:
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            if (x + dx, y + dy) not in mask:
                edge.add((x, y))
    return edge, outline_of(mask)


# ---------------------------------------------------------------------------
# 64 x 64 master: full-bleed ink field, stepped jade seal, gold rim, motes.
# ---------------------------------------------------------------------------
def plaque_rows() -> dict[int, tuple[int, int]]:
    rows = {}
    for y, w in ((3, 42), (4, 46), (5, 50), (6, 54), (57, 54), (58, 50), (59, 46), (60, 42)):
        rows[y] = (32 - w // 2, 32 + w // 2 - 1)
    for y in range(7, 57):
        rows[y] = (3, 60)
    return rows


def _star(pixels, x: int, y: int, center: str, inner: str, outer: str) -> None:
    pixels[x, y] = rgb(center)
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        pixels[x + dx, y + dy] = rgb(inner)
    for dx, dy in ((2, 0), (-2, 0), (0, 2), (0, -2)):
        pixels[x + dx, y + dy] = rgb(outer)


def _plus(pixels, x: int, y: int, center: str, arms: str) -> None:
    pixels[x, y] = rgb(center)
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        pixels[x + dx, y + dy] = rgb(arms)


def paint_spirit_vein(pixels) -> None:
    """Luminous motes: a jade seed below 开, weaving up the gutter to a warm star above 脉."""
    # Rising seed-burst beneath the gold character.
    pixels[19, 54] = rgb("M2")
    _star(pixels, 23, 52, "M5", "M4", "M2")
    pixels[27, 54] = rgb("M3")
    pixels[28, 52] = rgb("M4")
    _plus(pixels, 30, 50, "M5", "M2")
    pixels[32, 48] = rgb("M4")
    pixels[31, 46] = rgb("M3")
    # A winding, deliberately broken trail of dust between the two glyphs.
    for x, y, color in (
        (31, 42, "M4"), (32, 38, "M3"), (30, 35, "M4"), (31, 31, "M3"),
        (32, 28, "M4"), (31, 25, "M3"), (30, 23, "M2"), (31, 21, "M4"), (30, 18, "M3"),
    ):
        pixels[x, y] = rgb(color)
    # Warm counterpart at the crown, then a jade-to-gold arc over the 永 dot.
    _star(pixels, 32, 13, "G4", "G3", "G2")
    for x, y, color in ((37, 12, "M4"), (40, 11, "M3"), (43, 12, "M4"), (45, 14, "M3")):
        pixels[x, y] = rgb(color)


def build_master() -> Image.Image:
    im = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    px = im.load()
    rows = plaque_rows()
    plate = {(x, y) for y, (x0, x1) in rows.items() for x in range(x0, x1 + 1)}

    # Full-bleed ink field; a single quieter halo step hugs the seal silhouette.
    for y in range(64):
        for x in range(64):
            if (x, y) in plate:
                continue
            near = any((x + dx, y + dy) in plate for dx in (-1, 0, 1) for dy in (-1, 0, 1))
            px[x, y] = rgb("BG1" if near else "BG0")

    boundary = {
        p for p in plate
        if any((p[0] + dx, p[1] + dy) not in plate for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
    }

    # Carved jade face with broad quiet tonal steps. The stepped rim is warm gold,
    # catching light at the upper-left and cooling to bronze at the foot.
    for y, (x0, x1) in rows.items():
        for x in range(x0, x1 + 1):
            if (x, y) in boundary:
                if y <= 6:
                    c = "G3"
                elif y >= 57:
                    c = "G1"
                elif x < 32:
                    c = "G3" if y < 26 else "G2"
                else:
                    c = "G2" if y < 38 else "G1"
                px[x, y] = rgb(c)
                continue
            dx = (x - 31.5) / 25.0
            dy = (y - 30.0) / 26.0
            d = dx * dx + dy * dy
            if d < 0.26:
                c = "J3"
            elif d < 0.62:
                c = "J2"
            else:
                c = "J1"
            if y >= 53:
                c = "J1"
            px[x, y] = rgb(c)

    # Inner cool shadow groove: upper-left catches the rim light, rest recesses.
    for x in range(64):
        for y in range(64):
            if (x, y) not in plate or (x, y) in boundary:
                continue
            if any((x + dx, y + dy) in boundary for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                px[x, y] = rgb("J4" if (y <= 8 or x <= 8) else "J0")

    paint_spirit_vein(px)

    kai = stamp_mask(px, 6, 18, KAI_MASTER)
    mai = stamp_mask(px, 34, 18, MAI_MASTER)
    for mask in (kai, mai):
        assert not ((mask | outline_of(mask)) & boundary), "glyph must not erase the gold rim"
    paint_bevel(px, kai, "INK0", "G3", "G2", "G1", glint="G4")
    paint_bevel(px, mai, "INK0", "M4", "M3", "M1", glint="M5")
    return im


# ---------------------------------------------------------------------------
# Native 32 px: a separately drawn mini seal, never a filtered master.
# ---------------------------------------------------------------------------
def plaque_rows_32() -> dict[int, tuple[int, int]]:
    rows = {}
    for y, w in ((1, 14), (2, 22), (3, 26), (4, 28), (27, 28), (28, 26), (29, 22), (30, 14)):
        rows[y] = ((32 - w) // 2, (32 - w) // 2 + w - 1)
    for y in range(5, 27):
        rows[y] = (1, 30)
    return rows


def build_32() -> Image.Image:
    im = Image.new("RGBA", (32, 32), rgb("BG0"))
    px = im.load()
    rows = plaque_rows_32()
    plate = {(x, y) for y, (a, b) in rows.items() for x in range(a, b + 1)}
    boundary = {
        p for p in plate
        if any((p[0] + dx, p[1] + dy) not in plate for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
    }
    for y in range(32):
        for x in range(32):
            if (x, y) not in plate:
                near = any((x + dx, y + dy) in plate for dx in (-1, 0, 1) for dy in (-1, 0, 1))
                px[x, y] = rgb("BG1" if near else "BG0")
    for y, (a, b) in rows.items():
        for x in range(a, b + 1):
            if (x, y) in boundary:
                if y <= 3:
                    c = "G3"
                elif y >= 29:
                    c = "G1"
                elif x < 16:
                    c = "G3" if y < 13 else "G2"
                else:
                    c = "G2" if y < 19 else "G1"
                px[x, y] = rgb(c)
                continue
            dx = (x - 15.5) / 12.5
            dy = (y - 15.0) / 13.0
            d = dx * dx + dy * dy
            c = "J3" if d < 0.26 else ("J2" if d < 0.62 else "J1")
            if y >= 26:
                c = "J1"
            px[x, y] = rgb(c)
    for x, y in plate - boundary:
        if any((x + dx, y + dy) in boundary for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
            px[x, y] = rgb("J4" if (y <= 4 or x <= 4) else "J0")
    kai = stamp_mask(px, 3, 8, KAI_32)
    mai = stamp_mask(px, 15, 8, MAI_32)
    for mask in (kai, mai):
        assert not ((mask | outline_of(mask)) & boundary), "32 px glyph must stay inside the rim"
    paint_bevel(px, kai, "INK0", "G3", "G2", "G1", glint="G4")
    paint_bevel(px, mai, "INK0", "M4", "M3", "M1", glint="M5")
    return im


# ---------------------------------------------------------------------------
# Native 16 px: a hand-reduced jade seal with enlarged 1 px warm/cool accents.
# ---------------------------------------------------------------------------
def plaque_rows_16() -> dict[int, tuple[int, int]]:
    rows = {}
    for y, a, w in ((0, 4, 8), (1, 2, 12), (2, 1, 14), (13, 1, 14), (14, 2, 12), (15, 4, 8)):
        rows[y] = (a, a + w - 1)
    for y in range(3, 13):
        rows[y] = (0, 15)
    return rows


def build_16() -> Image.Image:
    im = Image.new("RGBA", (16, 16), rgb("BG0"))
    px = im.load()
    rows = plaque_rows_16()
    plate = {(x, y) for y, (a, b) in rows.items() for x in range(a, b + 1)}
    boundary = {
        p for p in plate
        if any((p[0] + dx, p[1] + dy) not in plate for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
    }
    for y in range(16):
        for x in range(16):
            if (x, y) not in plate:
                near = any((x + dx, y + dy) in plate for dx in (-1, 0, 1) for dy in (-1, 0, 1))
                px[x, y] = rgb("BG1" if near else "BG0")
    for y, (a, b) in rows.items():
        for x in range(a, b + 1):
            if (x, y) in boundary:
                if y <= 1:
                    c = "G3"
                elif y >= 14:
                    c = "G1"
                elif x < 8:
                    c = "G3" if y < 7 else "G2"
                else:
                    c = "G2" if y < 10 else "G1"
                if y == 0 and 6 <= x <= 9:
                    c = "G4"
                if y == 1 and x in (3, 12):
                    c = "G4"
                px[x, y] = rgb(c)
                continue
            dx = (x - 7.5) / 6.6
            dy = (y - 7.5) / 6.6
            d = dx * dx + dy * dy
            c = "J3" if d < 0.32 else ("J2" if d < 0.82 else "J1")
            if y >= 12:
                c = "J1"
            px[x, y] = rgb(c)
    for x, y in plate - boundary:
        if any(q in boundary for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1))):
            px[x, y] = rgb("J4" if (y <= 3 and x < 10) else "J0")
    kai = stamp_mask(px, 2, 4, KAI_16)
    mai = stamp_mask(px, 8, 4, MAI_16)
    for mask in (kai, mai):
        assert not ((mask | outline_of(mask)) & boundary), "16 px glyph must stay inside the rim"
    paint_bevel(px, kai, "INK0", "G3", "G2", "G1", glint="G4")
    paint_bevel(px, mai, "INK0", "M4", "M3", "M1", glint="M5")
    return im


def scaled(im: Image.Image, size: int) -> Image.Image:
    return im.resize((size, size), NEAREST)


# ---------------------------------------------------------------------------
# SVG: the master redrawn as hard-edged unit rectangles (no embedded raster).
# ---------------------------------------------------------------------------
def make_svg(master: Image.Image) -> str:
    px = master.load()
    rects = []
    for y in range(64):
        x = 0
        while x < 64:
            r, g, b, a = px[x, y]
            assert a == 255
            start = x
            x += 1
            while x < 64 and px[x, y] == (r, g, b, a):
                x += 1
            hex_color = PALETTE[RGB_TO_HEX[(r, g, b)]]
            rects.append(f'    <rect x="{start}" y="{y}" width="{x - start}" height="1" fill="{hex_color}"/>')
    lines = [
        '<?xml version="1.0" encoding="UTF-8"?>',
        '<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64" shape-rendering="crispEdges">',
        "  <title>Kai Shan — Jade Spirit Seal (开脉 · 青玉灵印)</title>",
        "  <desc>Original pixel master; horizontal unit rectangles from tools/art/brand_icon.py. No embedded raster or live text.</desc>",
        "  <g shape-rendering=\"crispEdges\">",
        *rects,
        "  </g>",
        "</svg>",
        "",
    ]
    return "\n".join(lines)


def expected_svg_rects(master: Image.Image) -> int:
    px = master.load()
    runs = 0
    for y in range(64):
        previous = None
        for x in range(64):
            here = px[x, y]
            if here != previous:
                runs += 1
                previous = here
    return runs


# ---------------------------------------------------------------------------
# Preview-only typography and presentation layers. Icon pixels are RGBA above.
# ---------------------------------------------------------------------------
def _font(size: int, bold: bool = False, latin: bool = False) -> ImageFont.ImageFont:
    windir = Path(os.environ.get("WINDIR", "C:/Windows"))
    if latin:
        names = ("seguisb.ttf", "segoeui.ttf", "msyh.ttc")
    else:
        names = ("msyhbd.ttc", "msyh.ttc", "simhei.ttf") if bold else ("msyh.ttc", "msyhbd.ttc", "simhei.ttf")
    for name in names:
        path = windir / "Fonts" / name
        if path.exists():
            return ImageFont.truetype(str(path), size)
    return ImageFont.load_default(size=size)


def _mix(a: str, b: str, t: float) -> tuple[int, int, int]:
    aa = tuple(bytes.fromhex(a.lstrip("#")))
    bb = tuple(bytes.fromhex(b.lstrip("#")))
    return tuple(round(aa[i] + (bb[i] - aa[i]) * t) for i in range(3))  # type: ignore[return-value]


def make_hero(master: Image.Image) -> Image.Image:
    W, H = 1360, 900
    bg = Image.new("RGB", (W, H), "#06151A")
    px = bg.load()
    for y in range(H):
        c = _mix("#071A20", "#0A2026", y / (H - 1))
        for x in range(W):
            px[x, y] = c
    d = ImageDraw.Draw(bg)
    # Gallery plinth: rounded ink panels frame the square app tile without touching it.
    d.rounded_rectangle((42, 62, 830, 850), radius=38, fill="#0C2027")
    d.rounded_rectangle((56, 76, 816, 836), radius=30, outline="#1A3A41", width=2)
    # Tiny corner glints in the brand colours.
    for cx, cy, col in ((76, 92, "#8F4C23"), (798, 818, "#168D80")):
        d.rectangle((cx - 3, cy, cx + 3, cy + 1), fill=col)
        d.rectangle((cx, cy - 3, cx + 1, cy + 3), fill=col)
    bg.paste(master.resize((704, 704), NEAREST), (84, 102))
    x0 = 884
    d.text((x0, 104), "STYLE A   /   ORIGINAL PIXEL ICON", font=_font(22, latin=True), fill="#67E8C4")
    d.text((x0 - 4, 142), "开脉", font=_font(98, bold=True), fill="#FFD778")
    d.text((x0, 282), "青玉灵印", font=_font(50, bold=True), fill="#A9FBD9")
    d.text((x0 + 2, 354), "KAISHAN   ·   JADE SPIRIT SEAL", font=_font(21, latin=True), fill="#8EBDB4")
    d.line((x0, 404, 1298, 404), fill="#2D565A", width=2)
    body = _font(28)
    for i, line in enumerate(("深墨青阶梯玉牌，嵌暖金细边。", "「开」为暖金，「脉」为青玉。", "灵脉微光穿行字间，蜿蜒向上。")):
        d.text((x0, 440 + i * 47), line, font=body, fill="#D5E7DE")
    d.text((x0, 616), "定色板   /   FIXED PALETTE", font=_font(21, bold=True), fill="#67E8C4")
    swatches = [("G2", "暖金", "#F2B24C"), ("G3", "亮金", "#FFD778"), ("M3", "青玉", "#67E8C4"), ("M4", "浅玉", "#A9FBD9"), ("BG0", "墨底", "#05171E"), ("J2", "玉面", "#0D343D")]
    for i, (code, name, col) in enumerate(swatches):
        sx = x0 + i * 70
        d.rounded_rectangle((sx, 662, sx + 44, 706), radius=8, fill=col, outline="#42656A", width=1)
        d.text((sx, 718), code, font=_font(16, latin=True), fill="#D5E7DE")
        d.text((sx - 1, 741), name, font=_font(16), fill="#83A9A6")
    d.text((x0, 812), "64 × 64 MASTER   ·   ENLARGED ×11   ·   NEAREST NEIGHBOUR", font=_font(17, latin=True), fill="#7D9FA0")
    return bg


def make_size_sheet(frames: dict[int, Image.Image]) -> Image.Image:
    W, H = 1320, 1010
    bg = Image.new("RGB", (W, H), "#0B171B")
    px = bg.load()
    for y in range(H):
        c = _mix("#0B171B", "#0D1B20", y / (H - 1))
        for x in range(W):
            px[x, y] = c
    d = ImageDraw.Draw(bg)
    d.text((58, 38), "开脉 · 青玉灵印", font=_font(44, bold=True), fill="#FFD778")
    d.text((62, 100), "多尺寸原生呈现   ·   ORIGINAL PIXELS, NATIVE SIZE", font=_font(21), fill="#8CBAB2")
    d.text((1260, 58), "STYLE A  /  SIZE AUDIT", font=_font(20, latin=True), fill="#67E8C4", anchor="ra")
    cards = (
        ("dark", 150, "#061A20", "#254B52", "#A9FBD9", "#5F918C", "#D5E7DE"),
        ("light", 562, "#EFE6CF", "#C8AE74", "#124247", "#6D7566", "#344E50"),
    )
    order = (16, 32, 48, 64, 256)
    xs = {16: 282, 32: 398, 48: 520, 64: 648, 256: 782}
    for kind, top, fill, outline, title_col, sub_col, label_col in cards:
        bottom = top + 386
        d.rounded_rectangle((54, top, 1266, bottom), radius=24, fill=fill, outline=outline, width=2)
        heading = "墨底  /  DARK" if kind == "dark" else "宣纸底  /  LIGHT"
        d.text((88, top + 24), heading, font=_font(26, bold=True), fill=title_col)
        d.text((1232, top + 31), "1 : 1   NO RESAMPLING", font=_font(18, latin=True), fill=sub_col, anchor="ra")
        baseline = top + 296
        for size in order:
            icon = frames[size]
            x = xs[size]
            bg.paste(icon.convert("RGB"), (x, baseline - size))
            d.text((x + size // 2, baseline + 22), f"{size} px", font=_font(20, latin=True), fill=title_col if kind == "dark" else label_col, anchor="ma")
    return bg


# ---------------------------------------------------------------------------
# Output and independent checks against the files actually written.
# ---------------------------------------------------------------------------
def _sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def _rgb_triplets(im: Image.Image) -> set[tuple[int, int, int]]:
    assert im.mode == "RGBA"
    colors = set()
    for r, g, b, a in im.getdata():
        assert a == 255, "icon must be fully opaque"
        assert (r, g, b) in RGB_TO_HEX, f"off-palette pixel {(r, g, b)}"
        colors.add((r, g, b))
    return colors


def generate() -> dict[str, object]:
    BRAND.mkdir(parents=True, exist_ok=True)
    SHOTS.mkdir(parents=True, exist_ok=True)
    master = build_master()
    i32 = build_32()
    i16 = build_16()
    frames = {s: scaled(master, s) for s in ICO_SIZES}
    frames.update({32: i32, 16: i16, 64: master})
    pngs = {
        "kaishan_icon_64.png": master,
        "kaishan_icon_32.png": i32,
        "kaishan_icon_16.png": i16,
        "kaishan_icon_256.png": frames[256],
        "kaishan_icon_512.png": scaled(master, 512),
    }
    for name, im in pngs.items():
        im.save(BRAND / name, format="PNG")
    # Pillow's ICO writer embeds each supplied size as an RGBA PNG payload.
    frames[256].save(
        BRAND / "kaishan_icon.ico",
        format="ICO",
        sizes=[(s, s) for s in ICO_SIZES],
        append_images=[frames[s] for s in ICO_SIZES if s != 256],
    )
    svg_text = make_svg(master)
    (BRAND / "kaishan_icon.svg").write_text(svg_text, encoding="utf-8", newline="\n")
    ROOT_ICON.write_text(svg_text, encoding="utf-8", newline="\n")
    hero = make_hero(master)
    sizesheet = make_size_sheet(frames)
    hero.save(SHOTS / "kaishan-icon-jade-seal.png", format="PNG")
    sizesheet.save(SHOTS / "kaishan-icon-sizes.png", format="PNG")
    return {"master": master, "frames": frames}


def validate_outputs(built: dict[str, object]) -> None:
    master: Image.Image = built["master"]  # type: ignore[assignment]
    frames: dict[int, Image.Image] = built["frames"]  # type: ignore[assignment]
    print("== icon files ==")
    expected_png = {"kaishan_icon_64.png": 64, "kaishan_icon_32.png": 32, "kaishan_icon_16.png": 16, "kaishan_icon_256.png": 256, "kaishan_icon_512.png": 512}
    for name, size in expected_png.items():
        path = BRAND / name
        data = path.read_bytes()
        with Image.open(BytesIO(data)) as im:
            im.load()
            assert im.format == "PNG" and im.size == (size, size) and im.mode == "RGBA"
            colors = _rgb_triplets(im)
            assert im.getextrema()[3] == (255, 255)
            print(f"OK {name:24s} {im.width}x{im.height} {im.mode} alpha=255 colors={len(colors):2d} bytes={len(data):6d} sha256={_sha(data)}")
            if size in frames:
                assert im.tobytes() == frames[size].tobytes()
    for size in (128, 256):
        assert frames[size].tobytes() == scaled(master, size).tobytes()
    assert Image.open(BRAND / "kaishan_icon_512.png").tobytes() == scaled(master, 512).tobytes()
    assert len(_rgb_triplets(built["master"])) > 15  # type: ignore[arg-type]

    ico_data = (BRAND / "kaishan_icon.ico").read_bytes()
    reserved, kind, count = struct.unpack_from("<HHH", ico_data, 0)
    assert (reserved, kind, count) == (0, 1, len(ICO_SIZES))
    got = []
    for i in range(count):
        w, h, color_count, rsv, planes, bits, length, offset = struct.unpack_from("<BBBBHHII", ico_data, 6 + i * 16)
        w = w or 256
        h = h or 256
        assert (h, color_count, rsv, bits) == (w, 0, 0, 32)
        payload = ico_data[offset:offset + length]
        assert payload[:8] == b"\x89PNG\r\n\x1a\n" and len(payload) == length
        with Image.open(BytesIO(payload)) as fr:
            fr.load()
            assert fr.size == (w, h) and fr.mode == "RGBA" and fr.getextrema()[3] == (255, 255)
            _rgb_triplets(fr)
            assert fr.tobytes() == frames[w].tobytes(), f"ICO frame {w} differs from supplied raster"
        got.append(w)
    assert tuple(got) == ICO_SIZES
    print(f"OK kaishan_icon.ico         entries={got} bitdepth=32 payload=PNG/RGBA alpha=255 bytes={len(ico_data)} sha256={_sha(ico_data)}")

    svg_path = BRAND / "kaishan_icon.svg"
    svg_text = svg_path.read_text(encoding="utf-8")
    root = ET.fromstring(svg_text)
    ns = "{http://www.w3.org/2000/svg}"
    assert root.tag == ns + "svg" and root.attrib["viewBox"] == "0 0 64 64"
    assert root.attrib["shape-rendering"] == "crispEdges"
    rects = list(root.iter(ns + "rect"))
    assert len(rects) == expected_svg_rects(master)
    rebuilt = [[None] * 64 for _ in range(64)]
    for rect in rects:
        x, y, w, h = (int(rect.attrib[k]) for k in ("x", "y", "width", "height"))
        r, g, b, a = (*bytes.fromhex(rect.attrib["fill"].lstrip("#")), 255)
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                assert rebuilt[yy][xx] is None
                rebuilt[yy][xx] = (r, g, b, a)
    assert all(tuple(pixel) == master.getpixel((x, y)) for y in range(64) for x, pixel in enumerate(rebuilt[y]) if pixel is not None)
    assert all(all(p is not None for p in row) for row in rebuilt)
    assert "<image" not in svg_text and "<text" not in svg_text
    svg_bytes = svg_path.read_bytes()
    print(f"OK kaishan_icon.svg         viewBox=0 0 64 64 crispEdges rects={len(rects)} raster-free bytes={len(svg_bytes)} sha256={_sha(svg_bytes)}")
    assert ROOT_ICON.read_bytes() == svg_bytes, "root icon.svg must match the canonical brand SVG"
    print(f"OK icon.svg (repo root)     identical to brand SVG, bytes={len(svg_bytes)} sha256={_sha(svg_bytes)}")

    print("== previews (presentation RGB; icon pixels stay RGBA above) ==")
    for name, size in (("kaishan-icon-jade-seal.png", (1360, 900)), ("kaishan-icon-sizes.png", (1320, 1010))):
        path = SHOTS / name
        data = path.read_bytes()
        with Image.open(BytesIO(data)) as im:
            im.load()
            assert im.format == "PNG" and im.mode == "RGB" and im.size == size
            print(f"OK {name:28s} {im.width}x{im.height} {im.mode} bytes={len(data)} sha256={_sha(data)}")
    print("== glyph matrix audit ==")
    for name, rows, w, h in MASKS:
        count = sum(row.count("#") for row in rows)
        print(f"OK {name:11s} {w:2d}x{h:<2d} solid={count:3d} ink=. open, # brush")


def main() -> None:
    built = generate()
    validate_outputs(built)
    master: Image.Image = built["master"]  # type: ignore[assignment]
    print("master opaque pixels:", sum(1 for p in master.getdata() if p[3] == 255), "/ 4096")
    print("master colours used:", len(_rgb_triplets(master)), "/", len(PALETTE))


if __name__ == "__main__":
    main()
