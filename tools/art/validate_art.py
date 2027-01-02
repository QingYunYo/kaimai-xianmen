#!/usr/bin/env python3
"""Validate the Ink-vein art pack against schema, palette, alpha, layout and checksums (read-only).

用法:
    python tools/art/validate_art.py [--pack-dir PATH]

退出码 0 = 全部通过；1 = 有错误。只读校验，不修改任何文件。
"""
from __future__ import annotations

import hashlib
import json
import re
import sys
from collections import Counter
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))
from pixel_kit import PALETTE  # noqa: E402

PACK_SCHEMA = "inkvein-art-pack-v1"
PACK_ID = "inkvein_v1"
LAYOUT_SCHEMA = "inkvein-layout-v1"
TILE = 16
ATLAS_SIZE = (128, 32)
MAP_W, MAP_H = 64, 48

EXPECTED_STRUCTURES = [
    ("lingyan_a", 38, 48), ("julingzhen", 38, 48), ("danlu", 38, 48), ("xiulian", 38, 48),
    ("lingyan_b_dormant", 38, 48), ("lingyan_b_awake", 38, 48), ("julingshi", 38, 48),
    ("quanyan_dormant", 38, 48), ("quanyan_awake", 38, 48), ("qingya_field", 38, 48),
    ("chiyang_field", 38, 48),
    ("xuanyin_field", 38, 48), ("zixia_field", 38, 48),
    ("wendaotai", 38, 48),
    ("tiangong_ge", 38, 48), ("qingya_lingpu", 38, 48), ("chiyang_lingpu", 38, 48),
]
EXPECTED_BELTS = ["belt_right", "belt_down", "belt_left", "belt_up"]
R16_CORNER_BELTS = {
    "belt_right_right": ("灵渠·右弯（出口右）", "right", "right"),
    "belt_right_down": ("灵渠·右弯（出口下）", "down", "right"),
    "belt_right_left": ("灵渠·右弯（出口左）", "left", "right"),
    "belt_right_up": ("灵渠·右弯（出口上）", "up", "right"),
    "belt_left_right": ("灵渠·左弯（出口右）", "right", "left"),
    "belt_left_down": ("灵渠·左弯（出口下）", "down", "left"),
    "belt_left_left": ("灵渠·左弯（出口左）", "left", "left"),
    "belt_left_up": ("灵渠·左弯（出口上）", "up", "left"),
}
R16_CORNER_ORDER = list(R16_CORNER_BELTS)
EXPECTED_BELTS += R16_CORNER_ORDER
R16_STRAIGHT_META = {
    "belt_right": ("灵渠·右", "right"), "belt_down": ("灵渠·下", "down"),
    "belt_left": ("灵渠·左", "left"), "belt_up": ("灵渠·上", "up"),
}
R16_OPEN_SIDES = {
    "belt_right_right": {"top", "right"}, "belt_right_down": {"right", "bottom"},
    "belt_right_left": {"bottom", "left"}, "belt_right_up": {"left", "top"},
    "belt_left_right": {"bottom", "right"}, "belt_left_down": {"left", "bottom"},
    "belt_left_left": {"top", "left"}, "belt_left_up": {"right", "top"},
}
EXPECTED_ITEMS = [
    "qi", "lingye", "qingya_cao", "chiyang_hua", "juqi_dan", "lingshi", "zhuji_dan",
    "peiyuan_dan", "xuanyin_shen", "zixia_zhi", "ningjin_dan",
]
EXPECTED_COUNTS = {"structures": 17, "belts": 12, "items": 11, "terrain_tiles": 16}
M3_NEW_STRUCTURES = {"xuanyin_field": "玄阴灵田", "zixia_field": "紫霞灵田"}
M3_NEW_ITEMS = {"peiyuan_dan": "培元丹", "xuanyin_shen": "玄阴参", "zixia_zhi": "紫霞芝", "ningjin_dan": "凝金丹"}
R15_NEW_STRUCTURES = {"tiangong_ge": "天工阁", "qingya_lingpu": "青芽灵田", "chiyang_lingpu": "赤阳灵田"}
WENDAO_ID = "wendaotai"
WENDAO_NAME = "问道台"
WENDAO_SIZE = (38, 48)
WENDAO_ANCHOR = [19, 48]
WENDAO_PREVIEW = "previews/wendao-r13.png"
R15_PREVIEW = "previews/wuxing-r15.png"
R16_PREVIEW = "previews/belts-r16.png"
EXPECTED_VERSION = "1.7.0"
EXPECTED_STATUS = "m3-alpha-art-r17"
XUANYIN_REDRAW_PLANTS = ((10, 17), (27, 16), (11, 31), (28, 30), (10, 44), (27, 43))
EXPECTED_TILE_ORDER = [
    "meadow_a", "meadow_b", "meadow_c", "rocky_a", "rocky_b", "path_a", "cliff_top",
    "cliff_wall_a", "cliff_wall_b", "cliff_base", "water_a", "water_b", "shore_top",
    "shore_bottom", "shore_left", "shore_right",
]
EXPECTED_PREVIEWS = {
    "previews/contact_sheet.png": (1200, 1000),
    "previews/gardens.png": (1160, 720),
    "previews/terrain_map.png": (MAP_W * TILE, MAP_H * TILE),
    "previews/terrain_map_2x.png": (MAP_W * TILE * 2, MAP_H * TILE * 2),
    "previews/m3-alpha.png": (1280, 1000),
    WENDAO_PREVIEW: (1280, 920),
    R15_PREVIEW: (1440, 1280),
    R16_PREVIEW: (1040, 744),
}


class Checker:
    def __init__(self) -> None:
        self.passed = 0
        self.failed = 0
        self.errors: list[str] = []

    def check(self, cond: bool, msg: str) -> bool:
        if cond:
            self.passed += 1
            return True
        self.failed += 1
        self.errors.append(msg)
        return False

    def fail(self, msg: str) -> None:
        self.check(False, msg)


def _sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def _px(im: Image.Image) -> list:
    """Pillow 12+ 提供 get_flattened_data；旧版回退 getdata（校验器只读）。"""
    if hasattr(im, "get_flattened_data"):
        return list(im.get_flattened_data())
    return list(im.getdata())


def _safe_path(pack_dir: Path, rel: str) -> Path | None:
    if not isinstance(rel, str) or not rel or rel.startswith("/") or rel.startswith("\\") or ":" in rel:
        return None
    if ".." in Path(rel).parts:
        return None
    p = (pack_dir / rel).resolve()
    try:
        p.relative_to(pack_dir.resolve())
    except ValueError:
        return None
    return p


def _palette_values() -> set[tuple[int, int, int]]:
    return {tuple(v) for v in PALETTE.values()}


def _check_xuanyin_redraw(c: Checker, pack_dir: Path, ent: dict) -> None:
    """r12：六株半埋冷紫参肩，每株环有暖土、左右包根并以前沿压住根脚，上区只留短冰青芽。"""
    with Image.open(pack_dir / ent["path"]).convert("RGBA") as im:
        def named_count(cx: int, gy: int, xs: range, ys: range, names: tuple[str, ...]) -> int:
            tones = {tuple(PALETTE[n]) for n in names}
            return sum(im.getpixel((x, y))[:3] in tones and im.getpixel((x, y))[3] == 255
                       for x in xs for y in ys)
        warm = ("brown_d", "brown", "wood", "wood_l", "gold_d")
        purple = ("plum_d", "plum", "plum_l", "lilac", "lav_l")
        frost = ("blue", "cyan", "cyan_l", "foam")
        total_soil = 0
        for i, (cx, gy) in enumerate(XUANYIN_REDRAW_PLANTS, 1):
            label = f"xuanyin_field r12 plant #{i} at ({cx},{gy})"
            xs, back = range(cx - 8, cx + 9), range(gy - 2, gy + 4)
            soil = named_count(cx, gy, xs, back, warm)
            left = named_count(cx, gy, range(cx - 8, cx), back, warm)
            right = named_count(cx, gy, range(cx + 1, cx + 9), back, warm)
            front = named_count(cx, gy, xs, range(gy + 1, gy + 4), warm)
            total_soil += soil
            c.check(soil >= 24 and left >= 10 and right >= 10 and front >= 12,
                    f"{label}: missing enclosing warm soil ring (total={soil}, left={left}, right={right}, front={front})")
            shoulder = named_count(cx, gy, xs, range(gy - 8, gy + 3), purple)
            c.check(shoulder >= 36, f"{label}: cold-purple root shoulder missing or over-buried ({shoulder} px)")
            bud = named_count(cx, gy, range(cx - 9, cx + 10), range(gy - 12, gy - 3), frost)
            c.check(bud >= 12, f"{label}: short ice-cyan sprout missing ({bud} px)")
        c.check(total_soil >= 180, f"xuanyin_field r12: warm soil ring coverage too sparse ({total_soil} px)")


def _check_wendaotai(c: Checker, pack_dir: Path, ent: dict) -> None:
    """r13：亮青问心拱屏与双灯、蓝星轨与暖焰、五处灵根双色点，以及触底而立的中心像素锚。"""
    with Image.open(pack_dir / ent["path"]).convert("RGBA") as im:
        def count(xs: range, ys: range, names: tuple[str, ...]) -> int:
            tones = {tuple(PALETTE[n]) for n in names}
            return sum(im.getpixel((x, y))[3] == 255 and im.getpixel((x, y))[:3] in tones for x in xs for y in ys)

        alpha = [[im.getpixel((x, y))[3] for x in range(im.width)] for y in range(im.height)]
        opaque = [(x, y) for y in range(im.height) for x in range(im.width) if alpha[y][x] == 255]
        c.check(len(opaque) >= 1100, f"wendao r13: too little solid art ({len(opaque)} opaque px)")
        c.check(all(a == 0 for a in alpha[0]), "wendao r13: top row must stay fully transparent")
        c.check(all(alpha[y][0] == 0 and alpha[y][-1] == 0 for y in range(im.height)),
                "wendao r13: left/right edges must stay transparent (no clipping)")
        c.check(im.getpixel((19, 47))[3] == 255, "wendao r13: entity bottom-center anchor [19,48] is not on an opaque pixel")
        c.check(sum(alpha[47]) >= 16, "wendao r13: bottom row must form a broad grounded base, not a floating sprite")
        c.check(count(range(10, 28), range(4, 34), ("teal_l", "teal", "jade", "jade_d", "cyan_l", "foam")) >= 140,
                "wendao r13: bright jade crown and arch framing missing")
        c.check(count(range(12, 26), range(15, 26), ("blue", "blue_d")) >= 40,
                "wendao r13: indigo star-orbit screen motif missing")
        warm = ("gold_l", "gold", "amber", "white", "peach", "gold_d")
        left_lamp = count(range(3, 12), range(19, 35), warm)
        right_lamp = count(range(26, 35), range(19, 35), warm)
        c.check(left_lamp >= 24 and right_lamp >= 24,
                f"wendao r13: two warm lantern cores required (left={left_lamp}, right={right_lamp})")
        c.check(count(range(17, 22), range(18, 27), ("gold_l", "white")) >= 10,
                "wendao r13: central warm gold-and-white heart flame missing")
        c.check(sum(alpha[y][x] == 255 for y in range(33, 48) for x in range(im.width)) >= 250,
                "wendao r13: broad octagonal stone dais missing")
        roots = {
            "wood": ((16, 13, 22, 18), {"lime_l": 2, "lime": 2}),
            "fire": ((22, 17, 27, 22), {"peach": 1, "red_l": 2}),
            "earth": ((20, 25, 25, 29), {"gold_l": 2, "amber": 2}),
            "metal": ((14, 25, 18, 29), {"ice": 2, "white": 1}),
            "water": ((11, 18, 16, 22), {"cyan_l": 2, "cyan": 2}),
        }
        for label, ((x0, y0, x1, y1), tones) in roots.items():
            for tone, minimum in tones.items():
                got = count(range(x0, x1), range(y0, y1), (tone,))
                c.check(got >= minimum,
                        f"wendao r13: {label} root sigil lost its {tone} light ({got} < {minimum} px)")


def _check_wuxing(c: Checker, pack_dir: Path, ent: dict) -> None:
    """r15：三件五行司职新结构共守留白与底锚，再分别校验机枢炉锤砧、青芽竹篱、赤花大叶。"""
    sid = ent["id"]
    with Image.open(pack_dir / ent["path"]).convert("RGBA") as im:
        def count(xs: range, ys: range, names: tuple[str, ...]) -> int:
            tones = {tuple(PALETTE[n]) for n in names}
            return sum(im.getpixel((x, y))[3] == 255 and im.getpixel((x, y))[:3] in tones for x in xs for y in ys)

        alpha = [[im.getpixel((x, y))[3] for x in range(im.width)] for y in range(im.height)]
        opaque = sum(a == 255 for row in alpha for a in row)
        c.check(1000 <= opaque <= 1300, f"{sid} r15: solid coverage outside expected structural mass ({opaque} opaque px)")
        c.check(all(a == 0 for a in alpha[0]), f"{sid} r15: top row must stay fully transparent")
        c.check(all(alpha[y][0] == 0 and alpha[y][-1] == 0 for y in range(im.height)),
                f"{sid} r15: left/right edges must stay transparent (no clipped silhouette)")
        c.check(im.getpixel((19, 47))[3] == 255, f"{sid} r15: entity bottom-center anchor [19,48] is not on an opaque pixel")
        c.check(sum(alpha[47]) >= 24, f"{sid} r15: bottom row must form a broad grounded base (got {sum(alpha[47])} px)")

        if sid == "tiangong_ge":
            c.check(opaque >= 1180, f"tiangong r15: too little solid machinery detail ({opaque} opaque px)")
            gear = count(range(1, 26), range(3, 28), ("teal", "teal_l", "cyan_l", "cyan", "jade", "jade_d", "foam"))
            c.check(gear >= 55, f"tiangong r15: cold teal eight-tooth gear train missing ({gear} px)")
            fire = count(range(7, 20), range(31, 46), ("gold_l", "white", "amber", "peach", "red_l"))
            c.check(fire >= 55, f"tiangong r15: warm copper-arch furnace glow missing ({fire} px)")
            core = count(range(7, 20), range(31, 46), ("gold_l", "white"))
            c.check(core >= 14, f"tiangong r15: furnace lost its white-hot core ({core} px)")
            steel = count(range(20, 37), range(12, 28), ("plaster_d", "plaster", "plaster_l"))
            c.check(steel >= 28, f"tiangong r15: suspended bright steel hammer head missing ({steel} px)")
            warm = count(range(38), range(48), ("gold_d", "gold", "gold_l", "amber", "peach", "clay_l", "red_l", "white"))
            c.check(warm >= 330, f"tiangong r15: forged copper anvil and gilded mechanical accents too sparse ({warm} px)")
        elif sid == "qingya_lingpu":
            c.check(opaque <= 1100, f"qingya r15: sprouts and fence should leave open air, not fill the tile ({opaque} opaque px)")
            c.check(all(alpha[y][x] == 0 for y in range(8) for x in range(im.width)),
                    "qingya r15: top margin must stay open above the low bamboo fence")
            lime = count(range(38), range(48), ("lime", "lime_l"))
            c.check(lime >= 120, f"qingya r15: yellow-green tender cotyledons missing ({lime} px)")
            leaf_l = count(range(38), range(48), ("leaf_l",))
            c.check(leaf_l >= 130, f"qingya r15: sunlit leaf faces too sparse ({leaf_l} px)")
            fence = count(range(38), range(48), ("teal", "teal_l", "jade", "jade_d", "foam"))
            c.check(fence >= 110, f"qingya r15: teal bamboo stake fence missing ({fence} px)")
            dew = count(range(38), range(48), ("cyan_l", "cyan", "foam", "ice"))
            c.check(dew >= 8, f"qingya r15: morning dew clusters missing ({dew} px)")
            soil = count(range(38), range(48), ("brown_d", "brown", "wood", "wood_l"))
            c.check(soil >= 300, f"qingya r15: loose tilled soil bed too sparse ({soil} px)")
            warm = count(range(38), range(48), ("gold", "gold_d", "amber"))
            c.check(warm >= 12, f"qingya r15: warm sunlit dew/spark accents missing ({warm} px)")
            red = count(range(38), range(48), ("red", "red_d", "red_l"))
            c.check(red == 0, f"qingya r15: green sprout stage must not contain mature red blossoms ({red} px)")
        elif sid == "chiyang_lingpu":
            c.check(opaque >= 1140, f"chiyang r15: mature blossoms and broad foliage unexpectedly sparse ({opaque} opaque px)")
            c.check(all(alpha[y][x] == 0 for y in range(5) for x in range(im.width)),
                    "chiyang r15: top margin must stay open above the tall blossoms")
            red = count(range(38), range(48), ("red", "red_d", "red_l"))
            c.check(red >= 180, f"chiyang r15: crimson-gold flower crowns missing ({red} px)")
            cores = {
                "tall crown": (range(17, 22), range(11, 15)),
                "left crown": (range(4, 11), range(19, 23)),
                "right crown": (range(29, 33), range(17, 21)),
            }
            for label, (xs, ys) in cores.items():
                gold_l = count(xs, ys, ("gold_l",))
                amber = count(xs, ys, ("amber",))
                c.check(gold_l >= 1 and amber >= 2,
                        f"chiyang r15: {label} lost its gold center (gold_l={gold_l}, amber={amber})")
            leaf = count(range(38), range(48), ("leaf", "leaf_d", "leaf_l"))
            c.check(leaf >= 380, f"chiyang r15: six broad oil-green leaves too sparse ({leaf} px)")
            leaf_d = count(range(38), range(48), ("leaf_d",))
            c.check(leaf_d >= 80, f"chiyang r15: deep-green mature leaf shading missing ({leaf_d} px)")
            lime = count(range(38), range(48), ("lime", "lime_l"))
            c.check(lime == 0, f"chiyang r15: mature solar garden must keep its deeper leaf palette, not sprout lime ({lime} px)")
            fence = count(range(38), range(48), ("teal", "teal_l", "jade", "jade_d", "foam"))
            c.check(fence >= 95, f"chiyang r15: matching teal bamboo enclosure missing ({fence} px)")
            soil = count(range(38), range(48), ("brown_d", "brown", "wood", "wood_l"))
            c.check(soil >= 160, f"chiyang r15: matching raised soil bed too sparse ({soil} px)")
            motes = count(range(38), range(48), ("amber", "gold_l"))
            c.check(motes >= 25, f"chiyang r15: golden pollen and solar sparks missing ({motes} px)")


def _check_sprite(c: Checker, pack_dir: Path, ent: dict, role: str, exp_size: tuple[int, int],
                  palette: set[tuple[int, int, int]], *, allow_transparent: bool,
                  full_opaque: bool = False, min_opaque_ratio: float = 0.25,
                  min_distinct_colors: int = 1) -> None:
    label = f"{role}:{ent.get('id', '?')}"
    rel = ent.get("path")
    c.check(isinstance(rel, str) and rel.endswith(".png"), f"{label} path must be a .png string")
    if not isinstance(rel, str):
        return
    c.check(rel.startswith({"structures": "sprites/buildings/", "belts": "sprites/belts/", "items": "sprites/items/"}[role]),
            f"{label} path prefix unexpected: {rel}")
    p = _safe_path(pack_dir, rel)
    if not c.check(p is not None and p.is_file(), f"{label} missing file: {rel}"):
        return
    try:
        im = Image.open(p)
        im.load()
    except Exception as exc:
        c.fail(f"{label} cannot decode PNG: {exc}")
        return
    c.check(im.format == "PNG" and im.mode == "RGBA" and im.size == exp_size,
            f"{label} must be RGBA PNG {exp_size}, got {im.format}/{im.mode}/{im.size}")
    c.check(ent.get("size") == list(im.size), f"{label} manifest size {ent.get('size')} != actual {list(im.size)}")
    c.check(ent.get("anchor") == [im.width // 2, im.height] if role == "structures" else ent.get("anchor") == [8, 8],
            f"{label} anchor unexpected: {ent.get('anchor')}")
    c.check(isinstance(ent.get("name_zh"), str) and len(ent["name_zh"]) > 0, f"{label} missing name_zh")
    # alpha 二值化 + 尺寸内像素统计
    alpha = Counter()
    bad_colors = Counter()
    used_colors = set()
    opaque = transparent = 0
    for r, g, b, a in _px(im):
        alpha[a] += 1
        if a == 0:
            transparent += 1
        elif a == 255:
            opaque += 1
            used_colors.add((r, g, b))
            if (r, g, b) not in palette:
                bad_colors[(r, g, b)] += 1
    semi = {k: v for k, v in alpha.items() if k not in (0, 255)}
    c.check(not semi, f"{label} has semi-transparent alpha values: {semi}")
    c.check(not bad_colors, f"{label} has colors outside fixed palette: {len(bad_colors)} e.g. {list(bad_colors)[:3]}")
    c.check(len(used_colors) >= min_distinct_colors,
            f"{label} too flat: only {len(used_colors)} distinct opaque palette colors, need >= {min_distinct_colors}")
    if full_opaque:
        c.check(transparent == 0 and opaque == im.width * im.height, f"{label} must be fully opaque")
    else:
        c.check(transparent > 0 if allow_transparent else True, f"{label} must contain transparent pixels")
        ratio = opaque / float(im.width * im.height)
        c.check(ratio >= min_opaque_ratio, f"{label} opaque ratio too low: {ratio:.2f}")


def _check_belts_r16(c: Checker, pack_dir: Path, belts: list) -> None:
    """r16：四直砖保留旧向；八弯砖自上方入、出口随 direction，左弯为其镜像，箭纹指向出口。"""
    by_id = {e.get("id"): e for e in belts}
    for bid, (name, direction) in R16_STRAIGHT_META.items():
        ent = by_id.get(bid, {})
        c.check(ent.get("name_zh") == name and ent.get("direction") == direction,
                f"r16 straight {bid}: expected {name}/{direction}, got {ent.get('name_zh')}/{ent.get('direction')}")
        c.check("shape" not in ent, f"r16 straight {bid}: must not declare a corner shape")
        c.check(ent.get("path") == f"sprites/belts/{bid}.png", f"r16 straight {bid}: path unexpected")
    for bid, (name, direction, shape) in R16_CORNER_BELTS.items():
        ent = by_id.get(bid, {})
        c.check(ent.get("name_zh") == name and ent.get("direction") == direction and ent.get("shape") == shape,
                f"r16 corner {bid}: expected {name}/{direction}/{shape}, got "
                f"{ent.get('name_zh')}/{ent.get('direction')}/{ent.get('shape')}")
        c.check(ent.get("path") == f"sprites/belts/{bid}.png", f"r16 corner {bid}: path unexpected")
    images = {}
    for bid in EXPECTED_BELTS:
        p = pack_dir / f"sprites/belts/{bid}.png"
        if not p.is_file():
            return
        with Image.open(p) as im:
            images[bid] = im.convert("RGBA")
    transforms = [
        ("belt_down", "belt_right", Image.Transpose.ROTATE_270),
        ("belt_left", "belt_right", Image.Transpose.ROTATE_180),
        ("belt_up", "belt_right", Image.Transpose.ROTATE_90),
        ("belt_right_down", "belt_right_right", Image.Transpose.ROTATE_270),
        ("belt_right_left", "belt_right_right", Image.Transpose.ROTATE_180),
        ("belt_right_up", "belt_right_right", Image.Transpose.ROTATE_90),
        ("belt_left_left", "belt_right_right", Image.Transpose.FLIP_LEFT_RIGHT),
        ("belt_left_right", "belt_left_left", Image.Transpose.ROTATE_180),
        ("belt_left_down", "belt_left_left", Image.Transpose.ROTATE_90),
        ("belt_left_up", "belt_left_left", Image.Transpose.ROTATE_270),
    ]
    for target, base, op in transforms:
        expected = images[base].transpose(op)
        c.check(images[target].tobytes() == expected.tobytes(),
                f"r16 belt {target}: pixels are not {op.name} of {base}")
    c.check(len({im.tobytes() for im in images.values()}) == 12, "r16 belts: all twelve tiles must be visually distinct")

    channel_tones = {tuple(PALETTE[n]) for n in ("jade", "jade_d", "teal", "teal_l", "foam", "ice")}
    ice = tuple(PALETTE["ice"])
    for bid, im in images.items():
        edges = {
            "top": [(x, 0) for x in range(16)],
            "bottom": [(x, 15) for x in range(16)],
            "left": [(0, y) for y in range(16)],
            "right": [(15, y) for y in range(16)],
        }
        direction = by_id.get(bid, {}).get('direction')
        if direction not in ('left', 'right', 'up', 'down'):
            continue
        straight_edges = ('left', 'right') if direction in ('left', 'right') else ('top', 'bottom')
        for side, coords in edges.items():
            tone_count = sum(im.getpixel(xy)[3] == 255 and im.getpixel(xy)[:3] in channel_tones for xy in coords)
            want_open = side in R16_OPEN_SIDES.get(bid, straight_edges)
            c.check(tone_count == 8 if want_open else tone_count == 0,
                    f"r16 belt {bid}: {side} edge channel coverage {tone_count}, expected {'8 (open)' if want_open else '0 (walled)'}")
        toward_exit = {
            "right": lambda x, y: x > 7, "down": lambda x, y: y > 7,
            "left": lambda x, y: x < 8, "up": lambda x, y: y < 8,
        }[direction]
        ice_toward = sum(im.getpixel((x, y))[:3] == ice and toward_exit(x, y)
                         for x in range(16) for y in range(16))
        ice_away = sum(im.getpixel((x, y))[:3] == ice and not toward_exit(x, y)
                       for x in range(16) for y in range(16))
        c.check(ice_toward == 4 and ice_away == 0,
                f"r16 corner {bid}: white-hot arrow must point to {direction} exit (toward={ice_toward}, away={ice_away})")


def validate(pack_dir: Path, pack_id: str = PACK_ID) -> Checker:
    c = Checker()
    palette = _palette_values()
    pack_dir = pack_dir.resolve()
    manifest_path = pack_dir / "pack.json"
    if not c.check(manifest_path.is_file(), f"missing {manifest_path}"):
        return c
    try:
        m = json.loads(manifest_path.read_text(encoding="utf-8"))
    except Exception as exc:
        c.fail(f"pack.json invalid JSON: {exc}")
        return c

    # ---- 顶层元数据 ----
    c.check(m.get("schema") == PACK_SCHEMA, f"schema must be {PACK_SCHEMA}; got {m.get('schema')}")
    c.check(m.get("pack_id") == pack_id, f"pack_id {m.get('pack_id')} != {pack_id}")
    c.check(bool(m.get("name")), "name missing")
    c.check(m.get("version") == EXPECTED_VERSION,
            f"version must be {EXPECTED_VERSION}; got {m.get('version')}")
    c.check(m.get("license") == "LicenseRef-Project-Original", "license identifier unexpected")
    lic = m.get("license_file")
    lic_p = _safe_path(pack_dir, lic) if isinstance(lic, str) else None
    c.check(lic_p is not None and lic_p.is_file(), f"license file missing: {lic}")
    if lic_p and lic_p.is_file():
        txt = lic_p.read_text(encoding="utf-8")
        c.check("原创" in txt and "第三方" in txt, "LICENSE.md must state original provenance and third-party section")
    prov = m.get("provenance", {})
    c.check(isinstance(prov, dict), "provenance missing")
    c.check(prov.get("origin") == "original", "provenance.origin must be original")
    c.check(prov.get("third_party_assets") == [], "provenance.third_party_assets must be [] for this original pack")
    c.check("in-repo procedural" in str(prov.get("method", "")), "provenance.method must document procedural origin")
    c.check(isinstance(m.get("generator"), dict) and m["generator"].get("script") == "tools/art/build_art.py",
            "generator.script unexpected")
    gen_sprites = m.get("generator", {}).get("sprites", []) if isinstance(m.get("generator"), dict) else []
    c.check("tools/art/sprites_m3.py" in gen_sprites and "tools/art/sprites_m3_fields.py" in gen_sprites,
            "generator.sprites must credit the M3 drawers")
    c.check("tools/art/sprites_wendao.py" in gen_sprites, "generator.sprites must credit the r13 wendao drawer")
    c.check("tools/art/sprites_wuxing.py" in gen_sprites, "generator.sprites must credit the r15 wuxing drawers")
    integration = m.get("integration", {})
    c.check(isinstance(integration, dict) and integration.get("status") == EXPECTED_STATUS,
            f"integration.status must be {EXPECTED_STATUS}; got {integration.get('status') if isinstance(integration, dict) else integration}")
    note = integration.get("note", "") if isinstance(integration, dict) else ""
    c.check(all(tag in str(note) for tag in ("r16", "r15", "r14", "r13", "r12", "r11", "r10")),
            "integration.note must document r16 additions, r15/r14 changes and retained r13/r12/r11/r10 art")
    c.check(all(tag in str(note) for tag in ("shape=right", "shape=left", "弯砖", "指向出口的白亮折线", "R 旋转")),
            "integration.note must document r16 corner shapes, exit arrows and rotation")
    c.check(all(tag in str(note) for tag in ("wendaotai", "问道台", "凡阶营造匣")),
            "integration.note must document wendaotai and its mortal-tier rack consumption")
    c.check(all(tag in str(note) for tag in ("五行司职", "tiangong_ge", "天工阁", "玄铁八齿", "营造匣",
                                              "qingya_lingpu", "青芽灵田", "青芽草", "七株",
                                              "chiyang_lingpu", "赤阳灵田", "赤阳花", "三朵")),
            "integration.note must document the r15 three facilities, their motifs and outputs")

    assets = m.get("assets", {})
    structures = assets.get("structures", [])
    belts = assets.get("belts", [])
    items = assets.get("items", [])
    terrain = assets.get("terrain", {})
    c.check([x.get("id") for x in structures] == [x[0] for x in EXPECTED_STRUCTURES], "structure ids/order mismatch")
    c.check([x.get("id") for x in belts] == EXPECTED_BELTS, "belt ids/order mismatch")
    c.check([x.get("id") for x in items] == EXPECTED_ITEMS, "item ids/order mismatch")
    counts_m = m.get("counts", {})
    c.check(isinstance(counts_m, dict) and counts_m == EXPECTED_COUNTS,
            f"manifest counts {counts_m} != {EXPECTED_COUNTS}")
    c.check(len(structures) == EXPECTED_COUNTS["structures"] and len(belts) == EXPECTED_COUNTS["belts"]
            and len(items) == EXPECTED_COUNTS["items"] and terrain.get("tile_count") == EXPECTED_COUNTS["terrain_tiles"],
            "manifest asset arrays disagree with declared r16 counts")
    by_id = {ent["id"]: ent for ent in structures}
    for herb in ("qingya", "chiyang"):
        wild = by_id.get(herb + "_field", {})
        cultivated = by_id.get(herb + "_lingpu", {})
        c.check(all(wild.get(k) == cultivated.get(k) for k in ("path", "anchor", "name_zh")),
                f"{herb} fields must share sprite, anchor and name")
    c.check(len({ent["path"] for ent in structures}) == 15, "expected 15 unique structure sprites")
    for ent in structures:
        exp = next((w, h) for i, w, h in EXPECTED_STRUCTURES if i == ent.get("id"))
        is_new = ent.get("id") in M3_NEW_STRUCTURES
        is_wendao = ent.get("id") == WENDAO_ID
        is_wuxing = ent.get("id") in R15_NEW_STRUCTURES
        if is_new:
            c.check(ent.get("name_zh") == M3_NEW_STRUCTURES[ent["id"]],
                    f"M3 structure {ent.get('id')} name_zh unexpected: {ent.get('name_zh')}")
        if is_wuxing:
            c.check(ent.get("name_zh") == R15_NEW_STRUCTURES[ent["id"]],
                    f"r15 structure {ent.get('id')} name_zh unexpected: {ent.get('name_zh')}")
            c.check(ent.get("size") == [38, 48] and ent.get("anchor") == [19, 48],
                    f"r15 {ent['id']} must be 38x48 RGBA with entity bottom-center anchor [19,48]; got {ent.get('size')}/{ent.get('anchor')}")
        if is_wendao:
            c.check(ent.get("name_zh") == WENDAO_NAME, f"r13 structure name_zh unexpected: {ent.get('name_zh')}")
            c.check(ent.get("size") == list(WENDAO_SIZE) and ent.get("anchor") == WENDAO_ANCHOR,
                    f"r13 wendao must stay 38x48 RGBA with entity bottom-center anchor [19,48]; got {ent.get('size')}/{ent.get('anchor')}")
        _check_sprite(c, pack_dir, ent, "structures", exp, palette, allow_transparent=True, min_opaque_ratio=0.30,
                      min_distinct_colors=8 if is_new or is_wendao or is_wuxing else 1)
        if ent.get("id") == "xuanyin_field":
            _check_xuanyin_redraw(c, pack_dir, ent)
        if is_wendao:
            _check_wendaotai(c, pack_dir, ent)
        if is_wuxing:
            _check_wuxing(c, pack_dir, ent)
    for ent in belts:
        _check_sprite(c, pack_dir, ent, "belts", (16, 16), palette, allow_transparent=False, full_opaque=True)
    _check_belts_r16(c, pack_dir, belts)
    for ent in items:
        is_new = ent.get("id") in M3_NEW_ITEMS
        if is_new:
            c.check(ent.get("name_zh") == M3_NEW_ITEMS[ent["id"]],
                    f"M3 item {ent.get('id')} name_zh unexpected: {ent.get('name_zh')}")
        _check_sprite(c, pack_dir, ent, "items", (16, 16), palette, allow_transparent=True, min_opaque_ratio=0.30,
                      min_distinct_colors=6 if is_new else 1)

    # ---- 地貌图集 ----
    atlas_rel = terrain.get("atlas")
    atlas_p = _safe_path(pack_dir, atlas_rel) if isinstance(atlas_rel, str) else None
    if c.check(atlas_p is not None and atlas_p.is_file(), f"terrain atlas missing: {atlas_rel}"):
        im = Image.open(atlas_p)
        im.load()
        c.check(im.format == "PNG" and im.mode == "RGBA" and im.size == ATLAS_SIZE,
                f"atlas must be RGBA PNG {ATLAS_SIZE}, got {im.format}/{im.mode}/{im.size}")
        c.check(terrain.get("atlas_size") == list(ATLAS_SIZE), "terrain.atlas_size mismatch")
        c.check(terrain.get("tile_size") == TILE, "terrain.tile_size mismatch")
        c.check(terrain.get("tile_count") == 16, "terrain.tile_count must be 16")
        c.check(terrain.get("tile_order") == EXPECTED_TILE_ORDER, "terrain.tile_order mismatch")
        bad_alpha = bad_colors = 0
        for r, g, b, a in _px(im):
            if a != 255:
                bad_alpha += 1
            elif (r, g, b) not in palette:
                bad_colors += 1
        c.check(bad_alpha == 0, f"terrain atlas must be fully opaque: {bad_alpha} non-opaque pixels")
        c.check(bad_colors == 0, f"terrain atlas has {bad_colors} pixels outside fixed palette")
        # 防止空图/单色图通过尺寸检查：本图集 16 格实际用到约 20 个固定调色板颜色
        distinct = Counter(_px(im.crop((0, 0, 128, 32))))
        c.check(len(distinct) >= 15, f"terrain atlas too flat: only {len(distinct)} distinct RGBA values")
        tiles_m = terrain.get("tiles", [])
        c.check(len(tiles_m) == 16, "terrain.tiles must list 16 tiles")
        if len(tiles_m) == 16:
            c.check([t["id"] for t in tiles_m] == EXPECTED_TILE_ORDER, "terrain tiles ids/order mismatch")
            c.check([t["index"] for t in tiles_m] == list(range(16)), "terrain tile indices must be 0..15")
            rects = [tuple(t["rect"]) for t in tiles_m]
            c.check(all(list(r) == [(i % 8) * 16, (i // 8) * 16, TILE, TILE] for i, r in enumerate(rects)),
                    "terrain tile rects must follow row-major 8-col 16px atlas grid")
            c.check(len(set(rects)) == 16, "terrain tile rects must be distinct")
            c.check(all(t.get("kind") in {"meadow", "rocky", "path", "cliff", "water", "shore"} for t in tiles_m),
                    "terrain tile kind unexpected")
            # 每格 16 个像素块至少有变化（不是单色）
            for t in tiles_m:
                l, tp, w, h = t["rect"]
                tile = im.crop((l, tp, l + w, tp + h))
                cnt = len(set(_px(tile)))
                c.check(cnt >= 4, f"terrain tile {t['id']} too flat: only {cnt} distinct RGBA values")

    # ---- 布局 ----
    layout_rel = terrain.get("layout")
    layout_p = _safe_path(pack_dir, layout_rel) if isinstance(layout_rel, str) else None
    layout = None
    if c.check(layout_p is not None and layout_p.is_file(), f"terrain layout missing: {layout_rel}"):
        try:
            layout = json.loads(layout_p.read_text(encoding="utf-8"))
        except Exception as exc:
            c.fail(f"terrain layout invalid JSON: {exc}")
    if isinstance(layout, dict):
        c.check(layout.get("schema") == LAYOUT_SCHEMA, f"layout schema must be {LAYOUT_SCHEMA}")
        c.check(layout.get("tile_size") == TILE and layout.get("atlas_size") == list(ATLAS_SIZE), "layout tile/atlas size mismatch")
        c.check(layout.get("atlas") == atlas_rel == "terrain/terrain_atlas.png", "layout atlas path mismatch")
        c.check(layout.get("map_size") == [MAP_W, MAP_H] and terrain.get("map_size") == [MAP_W, MAP_H], "layout map_size mismatch")
        c.check(layout.get("origin") in ([0, 0], [0, 0, 0]), "layout origin unexpected")
        tiles = layout.get("tiles", [])
        grid = layout.get("grid", [])
        c.check(len(tiles) == 16 and [t.get("id") for t in tiles] == EXPECTED_TILE_ORDER, "layout tiles mismatch")
        c.check(len(grid) == MAP_H and all(isinstance(row, list) and len(row) == MAP_W for row in grid),
                "layout grid must be 48 rows x 64 cols")
        if len(grid) == MAP_H and all(len(row) == MAP_W for row in grid):
            c.check(all(isinstance(v, int) and 0 <= v < 16 for row in grid for v in row), "layout grid has invalid tile index")
            counts = Counter(EXPECTED_TILE_ORDER[v] for row in grid for v in row)
            # 关键地标不变量：北崖、南岸、东西环水与中央 58×42 可建腹地
            idx = {name: i for i, name in enumerate(EXPECTED_TILE_ORDER)}
            c.check(all(grid[0][x] == idx["cliff_top"] for x in range(MAP_W)), "north cliff top rim invariant broken")
            c.check(all(grid[1][x] in (idx["cliff_wall_a"], idx["cliff_wall_b"]) for x in range(MAP_W)),
                    "north cliff wall row invariant broken")
            c.check(all(grid[2][x] == idx["cliff_base"] for x in range(MAP_W)), "north cliff base row invariant broken")
            c.check(all(grid[45][x] == idx["shore_top"] for x in range(MAP_W)), "south shore top row invariant broken")
            c.check(all(grid[46][x] in (idx["water_a"], idx["water_b"]) for x in range(MAP_W)), "south water row invariant broken")
            c.check(all(grid[47][x] == idx["shore_bottom"] for x in range(MAP_W)), "south shore bottom row invariant broken")
            c.check(all(grid[r][0] in (idx["rocky_a"], idx["rocky_b"]) for r in range(3, 45)), "west rocky rim invariant broken")
            c.check(all(grid[r][1] == idx["shore_left"] for r in range(3, 45)), "west shore invariant broken")
            c.check(all(grid[r][2] in (idx["water_a"], idx["water_b"]) for r in range(3, 45)), "west water channel invariant broken")
            c.check(all(grid[r][61] == idx["water_a"] and grid[r][62] in (idx["water_a"], idx["water_b"]) for r in range(3, 45)),
                    "east water channel invariant broken")
            c.check(all(grid[r][63] == idx["shore_right"] for r in range(3, 45)), "east shore invariant broken")
            interior = {idx["meadow_a"], idx["meadow_b"], idx["meadow_c"], idx["path_a"]}
            c.check(all(grid[r][col] in interior for r in range(3, 45) for col in range(3, 61)),
                    "central 58x42 buildable interior contains cliff/water/rocky tiles")
            c.check(counts["path_a"] == 56, f"path_a count must be 56, got {counts['path_a']}")
            c.check(sum(counts[k] for k in ("meadow_a", "meadow_b", "meadow_c")) == 58 * 42 - 56,
                    "meadow + path must tile the central 58x42 buildable interior")
            c.check(counts["cliff_top"] == MAP_W and counts["cliff_base"] == MAP_W
                    and counts["cliff_wall_a"] + counts["cliff_wall_b"] == MAP_W, "cliff composition counts unexpected")
            c.check(counts["shore_top"] == MAP_W and counts["shore_bottom"] == MAP_W, "south shore counts unexpected")
            c.check(counts["shore_left"] == 42 and counts["shore_right"] == 42, "side shore counts unexpected")
            c.check(counts["rocky_a"] + counts["rocky_b"] == 42, "west rocky rim counts unexpected")
            c.check(sum(counts[k] for k in ("water_a", "water_b")) == 190, "ring water cell count must be 190")
            # 副本（1×）预览与布局一致：尺寸与颜色数
            prev_map = pack_dir / "previews/terrain_map.png"
            if prev_map.is_file():
                pm = Image.open(prev_map)
                c.check(pm.size == (MAP_W * TILE, MAP_H * TILE), "terrain_map.png size mismatch")
                c.check(len(set(_px(pm.convert("RGB")))) >= 12, "terrain_map preview too flat")

    # ---- 预览 ----
    previews = m.get("previews", [])
    c.check(set(previews) == set(EXPECTED_PREVIEWS), f"manifest previews list unexpected: {previews}")
    for rel, exp_size in EXPECTED_PREVIEWS.items():
        p = _safe_path(pack_dir, rel)
        if not c.check(p is not None and p.is_file(), f"preview missing: {rel}"):
            continue
        im = Image.open(p)
        c.check(im.format == "PNG" and im.size == exp_size, f"preview {rel} expected PNG {exp_size}, got {im.format}/{im.size}")
        min_colors = 24 if rel in ("previews/contact_sheet.png", "previews/m3-alpha.png", WENDAO_PREVIEW, R15_PREVIEW, R16_PREVIEW) else 12
        c.check(len(set(_px(im.convert("RGB")))) >= min_colors, f"preview {rel} looks blank/flat")
    c.check(len(previews) == len(EXPECTED_PREVIEWS) and len(set(previews)) == len(previews),
            "manifest previews list must contain each r16 preview exactly once")
    c.check("previews/wendao-r13.png" in previews and "previews/wuxing-r15.png" in previews and R16_PREVIEW in previews,
            "r13, r15 and r16 dedicated previews must all remain listed")

    # ---- 逐文件校验和 + 清单完整性 ----
    files = m.get("files", [])
    c.check(isinstance(files, list) and len(files) > 0, "manifest.files missing/empty")
    listed = set()
    actual_files = {p.relative_to(pack_dir).as_posix() for p in pack_dir.rglob("*") if p.is_file()} - {"pack.json"}
    for ent in files:
        rel = ent.get("path")
        p = _safe_path(pack_dir, rel) if isinstance(rel, str) else None
        if not c.check(p is not None and p.is_file(), f"manifest file missing on disk: {rel}"):
            continue
        c.check(rel not in listed, f"duplicate manifest file entry: {rel}")
        listed.add(rel)
        c.check(p.stat().st_size == ent.get("bytes"), f"size mismatch for {rel}: {p.stat().st_size} != {ent.get('bytes')}")
        c.check(_sha256(p) == ent.get("sha256"), f"sha256 mismatch for {rel}")
    c.check(actual_files == listed, f"manifest/files mismatch: unlisted={sorted(actual_files - listed)} missing={sorted(listed - actual_files)}")

    return c


def main() -> int:
    args = sys.argv[1:]
    pack_id = PACK_ID
    pack_dir = ROOT / "art" / PACK_ID
    if args:
        if len(args) == 2 and args[0] == "--pack-dir":
            pack_dir = Path(args[1])
        elif len(args) == 2 and args[0] == "--pack":
            pack_id = args[1]
            pack_dir = ROOT / "art" / pack_id
        else:
            print("usage: validate_art.py [--pack-dir PATH | --pack ID]")
            return 2
    c = validate(pack_dir, pack_id)
    if c.failed:
        print(f"ART VALIDATION: FAIL - {c.failed} failed, {c.passed} passed")
        for e in c.errors[:60]:
            print("  FAIL:", e)
        if len(c.errors) > 60:
            print(f"  ... and {len(c.errors) - 60} more")
        return 1
    print(f"ART VALIDATION: PASS - {c.passed} checks passed, 0 failed")
    print(f"  pack: {pack_id}  at  {pack_dir}")
    manifest = json.loads((pack_dir / "pack.json").read_text(encoding="utf-8"))
    print(f"  release={manifest.get('integration', {}).get('status')} version={manifest.get('version')} counts={manifest.get('counts')}; manifest_files={len(manifest.get('files', []))}")
    final_counts = manifest.get("counts", {})
    print(f"  structures={final_counts.get('structures')} (all 38x48, incl. wendaotai + r15 tiangong_ge/qingya_lingpu/chiyang_lingpu) belts={final_counts.get('belts')} (4 straight + 8 r16 corners) items={final_counts.get('items')} terrain_tiles={final_counts.get('terrain_tiles')}; atlas=128x32; map=64x48; previews={len(manifest.get('previews', []))}; checksums+palette+alpha+Wuxing/Wendao motives+r16 corner rotation/mirror/open-edge/arrow+layout invariants OK")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
