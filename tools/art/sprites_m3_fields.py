"""M3-alpha 灵田：玄阴灵田（半埋月露参畦）与紫霞灵田（层霞芝畦）。

两方都是 38×48 RGBA 的固定野外药圃，底心锚定，沿用 r10 灵田的落地苔畦：
三排两列六株、不设花盆或屋檐。玄阴灵田的六株冷紫参根半埋在自己的一圈翻松暖土里，
只露参肩与冰青短叶芽；紫霞灵田以金紫层叠的灵芝云盖与暮霞余金为特征。
全部由固定 54 色程序绘制。
"""
from __future__ import annotations

import math

from pixel_kit import Art

GARDEN_SIZE = (38, 48)
STANDARD_PLANT_COUNT = 6
STANDARD_ROW_COUNTS = (2, 2, 2)


def _tint_inside(a: Art, paint: Art) -> None:
    for y in range(a.height):
        for x in range(a.width):
            if a.opaque(x, y) and paint.opaque(x, y):
                a.img.putpixel((x, y), paint.img.getpixel((x, y)))


# ==========================================================================
# 玄阴灵田
# ==========================================================================
_XUANYIN_BED = [
    (5, 17), (4, 19), (4, 21), (4, 23), (3, 25), (4, 27), (3, 29), (4, 31),
    (3, 33), (4, 35), (3, 37), (4, 39), (4, 41), (5, 42), (7, 43), (9, 44),
    (12, 43), (14, 44), (17, 43), (19, 44), (22, 43), (24, 44), (27, 43),
    (29, 44), (31, 43), (33, 42), (35, 40), (34, 38), (35, 36), (34, 34),
    (35, 32), (34, 30), (35, 28), (34, 26), (35, 24), (34, 22), (35, 20),
    (34, 18), (35, 16), (33, 14), (31, 13), (29, 13), (27, 12), (24, 13),
    (22, 12), (19, 13), (17, 12), (14, 13), (12, 14), (10, 14), (8, 15),
    (6, 16),
]


def _xuanyin_bed() -> Art:
    """月露苔畦：夜青、玉蓝与月白高光，边缘不规则，整片贴地生长。"""
    bed = Art(*GARDEN_SIZE)
    bed.poly(_XUANYIN_BED, "jade_d")
    tones = Art(*GARDEN_SIZE)
    tones.ellipse(4, 25, 25, 34, "slate_d")
    tones.ellipse(5, 25, 17, 29, "slate")
    tones.ellipse(11, 26, 24, 31, "stone_d")
    tones.ellipse(23, 28, 36, 39, "night")
    tones.ellipse(5, 37, 33, 44, "night")
    tones.ellipse(8, 35, 27, 40, "jade_d")
    tones.ellipse(4, 32, 14, 38, "slate_d")
    tones.ellipse(26, 32, 35, 36, "slate_d")
    _tint_inside(bed, tones)
    # 月露：暝青苔面上的点点冷光；银露只点最亮处，不铺满。
    flecks = [
        (6, 28, "stone_d"), (7, 27, "cyan"), (9, 26, "teal"), (11, 27, "stone_d"),
        (13, 26, "cyan"), (15, 28, "stone_d"), (18, 26, "teal"), (20, 27, "stone_d"),
        (23, 26, "teal"), (26, 27, "stone_d"), (29, 26, "cyan"), (31, 28, "slate"),
        (8, 31, "teal"), (10, 30, "stone_d"), (13, 31, "cyan_l"), (16, 30, "stone_d"),
        (19, 31, "teal"), (22, 30, "slate"), (27, 30, "slate_d"), (31, 32, "night"),
        (6, 34, "stone_d"), (11, 34, "teal"), (15, 34, "stone_d"), (20, 35, "slate_d"),
        (25, 34, "night"), (30, 35, "slate_d"), (32, 37, "night"), (9, 38, "slate_d"),
        (13, 38, "teal"), (18, 38, "cyan_l"), (22, 39, "stone_d"), (28, 38, "night"),
        (30, 40, "slate_d"), (7, 41, "slate_d"), (12, 42, "slate_d"), (16, 41, "teal"),
        (21, 42, "slate_d"), (25, 41, "stone_d"), (29, 42, "night"), (8, 29, "cyan"),
        (12, 29, "stone_d"), (14, 27, "teal"), (17, 29, "teal"), (22, 28, "stone_d"),
        (25, 28, "slate"), (28, 30, "stone_d"), (10, 33, "stone_d"), (17, 33, "slate"),
        (23, 33, "night"), (4, 35, "slate"), (32, 40, "slate_d"), (17, 42, "night"),
    ]
    for x, y, color in flecks:
        if bed.opaque(x, y):
            bed.px(x, y, color)
    # 紫露与月华：稀疏落在朝光处，给冷畦添一点灵光而不喧宾夺主。
    for x, y, color in [(10, 28, "lav_l"), (24, 31, "lav_l"), (7, 36, "lav_l"), (21, 37, "lilac"),
                        (33, 34, "lav_l"), (14, 40, "lav_l"), (34, 39, "lilac")]:
        if bed.opaque(x, y):
            bed.px(x, y, color)
    bed.outline("ink")
    return bed


_SOIL = {"d": "brown_d", "b": "brown", "w": "wood", "l": "wood_l", "g": "gold_d"}
# 每株自己的翻松暖土环：上三行从参根背后绕到两侧，下两行是压住根脚的前沿土粒。
_XUANYIN_RING = [
    "blwlwwbwd",
    "bwwlwbbwwgbwb",
    "blwwlwbbwbgwwdb",
    "bwwbdbdbbgwbd",
    "bbddbbbbd",
]


def _soil_strip(layer: Art, cx: int, top: int, rows: list[str]) -> None:
    for offset, row in enumerate(rows):
        x0 = cx - len(row) // 2
        for col, key in enumerate(row):
            layer.px(x0 + col, top + offset, _SOIL[key])


def _xuanyin_ring_back(cx: int, gy: int) -> Art:
    layer = Art(*GARDEN_SIZE)
    _soil_strip(layer, cx, gy - 2, _XUANYIN_RING)
    layer.outline("ink")
    return layer


def _xuanyin_ring_front(cx: int, gy: int) -> Art:
    layer = Art(*GARDEN_SIZE)
    _soil_strip(layer, cx, gy + 1, _XUANYIN_RING[3:])
    return layer


# 冷蓝叶的五阶色：暗部沉靛，迎光一侧带冰青，中脉留一线月白。
_MOONBLUE = {"dark": "blue_d", "mid": "blue", "light": "cyan", "edge": "cyan_l", "vein": "foam"}
_DEEPBLUE = {"dark": "blue_d", "mid": "blue_d", "light": "blue", "edge": "cyan", "vein": "cyan"}


def _leaf(layer: Art, base: tuple[float, float], tip: tuple[float, float], bend: float,
          halfw: float, style: dict[str, str]) -> None:
    """沿一条二次贝塞尔叶轴画尖头参叶；迎光侧提亮，背光侧沉色，中脉一线。"""
    bx, by = base
    tx, ty = tip
    dx, dy = tx - bx, ty - by
    length = math.hypot(dx, dy)
    nx, ny = -dy / length, dx / length
    cx, cy = (bx + tx) / 2 + nx * bend, (by + ty) / 2 + ny * bend
    steps = 72
    samples = []
    for i in range(steps + 1):
        t = i / steps
        x = (1 - t) ** 2 * bx + 2 * (1 - t) * t * cx + t * t * tx
        y = (1 - t) ** 2 * by + 2 * (1 - t) * t * cy + t * t * ty
        txv = 2 * (1 - t) * (cx - bx) + 2 * t * (tx - cx)
        tyv = 2 * (1 - t) * (cy - by) + 2 * t * (ty - cy)
        tl = math.hypot(txv, tyv) or 1.0
        hw = halfw * math.sin(math.pi * t) ** 0.68
        if hw < 0.2:
            continue
        # 法线朝左上者受光；迎光面随叶轴方向自然改变，不机械左右分色。
        px, py = -tyv / tl, txv / tl
        facing = px * -0.62 + py * -0.78
        samples.append((x, y, txv / tl, tyv / tl, px, py, hw, t, 1 if facing >= 0 else -1))
    if not samples:
        return
    x0 = int(min(s[0] - s[6] for s in samples)) - 1
    x1 = int(max(s[0] + s[6] for s in samples)) + 1
    y0 = int(min(s[1] - s[6] for s in samples)) - 1
    y1 = int(max(s[1] + s[6] for s in samples)) + 1
    for y in range(max(0, y0), min(layer.height, y1 + 1)):
        for x in range(max(0, x0), min(layer.width, x1 + 1)):
            best = None
            for (sx, sy, ux, uy, px, py, hw, t, lit) in samples:
                ex, ey = x - sx, y - sy
                along = ex * ux + ey * uy
                if abs(along) > 0.62:
                    continue
                side = ex * px + ey * py
                if abs(side) > hw:
                    continue
                dep = hw - abs(side)
                if best is None or dep > best[0]:
                    best = (dep, side, hw, t, lit)
            if best is None:
                continue
            _, side, hw, t, lit = best
            q = abs(side) / hw
            is_lit = side * lit >= 0
            if abs(side) <= 0.48 and 0.10 < t < 0.90:
                color = style["vein"]
            elif is_lit:
                color = style["edge"] if q > 0.62 else style["light"]
            else:
                color = style["dark"] if q > 0.58 else style["mid"]
            if t < 0.08:
                color = style["dark"] if not is_lit else style["mid"]
            elif t > 0.93:
                color = style["edge"] if is_lit else style["dark"]
            layer.px(x, y, color)


_ROOT = {"h": "lav_l", "l": "lilac", "m": "plum_l", "p": "plum", "b": "blue_d"}
# 半埋参根的八行参肩：上部宽、入土处收窄，左肩受月露、右缘沉入冷靛。
_ROOT_UPRIGHT = [
    (4, "lmhp"),
    (3, "lmmhmp"),
    (2, "lmhmmppb"),
    (1, "lmmlmppb"),
    (2, "mlmmlppb"),
    (2, "lmmppbp"),
    (3, "mmppb"),
    (3, "mppbp"),
]
_ROOT_LEAN_LEFT = [
    (start + shift, tones)
    for (start, tones), shift in zip(_ROOT_UPRIGHT, (-1, -1, -1, 0, -1, 0, 0, 0))
]
_ROOT_LEAN_RIGHT = [
    (start + shift, tones)
    for (start, tones), shift in zip(_ROOT_UPRIGHT, (1, 1, 1, 2, 0, 0, 0, 0))
]
_ROOT_POSES = ((_ROOT_UPRIGHT, 0), (_ROOT_LEAN_LEFT, -1), (_ROOT_LEAN_RIGHT, 1))

# 每个株位一小撮冰青短叶芽；芽根依参肩微倾，叶尖压低，不再遮住身后的土环。
# (芽根相对参肩, 芽尖相对参肩, 弯度, 半宽, 明暗色组)
_XUANYIN_SPROUTS = [
    [((-0.2, -7.2), (-4.0, -10.3), -0.4, 1.12, _MOONBLUE),
     ((0.9, -7.1), (1.5, -11.0), 0.2, 1.0, _MOONBLUE),
     ((1.4, -7.2), (4.6, -10.1), 0.4, 1.12, _DEEPBLUE)],
    [((0.0, -7.2), (-3.5, -10.0), -0.55, 1.15, _MOONBLUE),
     ((0.9, -7.1), (1.4, -11.1), 0.3, 1.0, _MOONBLUE),
     ((1.3, -7.2), (4.3, -10.2), 0.55, 1.08, _DEEPBLUE)],
    [((0.2, -7.2), (-3.2, -10.3), -0.25, 1.08, _MOONBLUE),
     ((1.0, -7.2), (1.0, -11.0), 0.15, 1.0, _MOONBLUE),
     ((1.2, -7.2), (4.2, -10.0), 0.30, 1.08, _DEEPBLUE)],
    [((0.1, -7.2), (-3.0, -10.2), -0.35, 1.08, _DEEPBLUE),
     ((0.9, -7.1), (1.3, -11.0), 0.2, 0.98, _MOONBLUE),
     ((1.3, -7.2), (4.0, -10.1), 0.45, 1.08, _DEEPBLUE)],
    [((0.2, -7.2), (-2.8, -9.8), -0.2, 0.98, _DEEPBLUE),
     ((1.0, -7.1), (1.0, -11.0), 0.12, 1.0, _MOONBLUE),
     ((1.3, -7.2), (3.8, -9.8), 0.25, 0.98, _DEEPBLUE)],
    [((0.0, -7.2), (-2.6, -10.0), -0.5, 1.08, _DEEPBLUE),
     ((1.0, -7.2), (2.0, -11.0), 0.25, 1.0, _MOONBLUE),
     ((1.4, -7.2), (4.4, -9.8), 0.55, 1.08, _DEEPBLUE)],
]
# 三排两列：(参肩中心 x, 根脚 y, 根姿, 叶芽姿态)。右列略高 1 像素，中排右移 1 像素。
_XUANYIN_PLANTS = [
    (10, 17, 0, 0), (27, 16, 1, 3),
    (11, 31, 2, 4), (28, 30, 0, 1),
    (10, 44, 1, 2), (27, 43, 2, 5),
]


def _xuanyin_plant(cx: int, gy: int, pose: int, leaf_style: int) -> Art:
    layer = Art(*GARDEN_SIZE)
    root_rows, leaf_dx = _ROOT_POSES[pose]
    for base, tip, bend, halfw, style in _XUANYIN_SPROUTS[leaf_style]:
        _leaf(layer, (cx + leaf_dx + base[0], gy + base[1]),
              (cx + leaf_dx + tip[0], gy + tip[1]), bend, halfw, style)
    for row, (start, tones) in enumerate(root_rows):
        for col, key in enumerate(tones):
            layer.px(cx - 5 + start + col, gy - 7 + row, _ROOT[key])
    layer.outline("ink")
    return layer


def draw_xuanyin_field() -> Art:
    """玄阴灵田：六株冷紫参根半埋入各自的暖土环，只露上半、冰青短芽与冷畦月露。"""
    a = _xuanyin_bed()
    for cx, gy, pose, leaf_style in _XUANYIN_PLANTS:
        a.img.alpha_composite(_xuanyin_ring_back(cx, gy).img)
        a.img.alpha_composite(_xuanyin_plant(cx, gy, pose, leaf_style).img)
        a.img.alpha_composite(_xuanyin_ring_front(cx, gy).img)
    return a


# ==========================================================================
# 紫霞灵田
# ==========================================================================
_ZIXIA_BED = [
    (8, 25), (10, 23), (13, 22), (16, 23), (19, 24), (22, 23), (25, 22),
    (28, 23), (31, 24), (33, 26), (34, 28), (33, 30), (35, 32), (34, 34),
    (36, 36), (35, 38), (34, 40), (35, 42), (32, 43), (30, 42), (28, 44),
    (25, 43), (22, 44), (20, 43), (17, 44), (15, 43), (12, 44), (10, 42),
    (8, 43), (6, 42), (5, 40), (4, 39), (5, 37), (3, 35), (4, 33), (3, 31),
    (5, 29), (4, 27), (6, 26),
]


def _zixia_bed() -> Art:
    """暮霞苔畦：暮绿厚苔托住灵芝，暖赭根际与细碎金紫霞露只在贴地边缘闪现。"""
    bed = Art(*GARDEN_SIZE)
    bed.poly(_ZIXIA_BED, "moss_d")
    tones = Art(*GARDEN_SIZE)
    tones.ellipse(4, 24, 34, 34, "moss_deep")
    tones.ellipse(8, 24, 27, 30, "moss_mid")
    tones.ellipse(12, 24, 21, 29, "moss")
    tones.ellipse(24, 28, 34, 37, "moss_deep")
    tones.ellipse(7, 33, 27, 39, "moss_mid")
    tones.ellipse(4, 34, 13, 39, "moss_deep")
    tones.ellipse(26, 31, 34, 35, "moss_mid")
    tones.ellipse(9, 39, 29, 43, "moss_deep")
    _tint_inside(bed, tones)
    # 暮苔的绒面：暗处沉入夜绿，朝霞一侧的苔尖略暖。
    flecks = [
        (6, 27, "moss_mid"), (8, 26, "moss"), (10, 25, "moss_l"), (13, 25, "moss_mid"),
        (15, 26, "moss"), (18, 25, "moss_mid"), (21, 25, "moss"), (24, 25, "moss_mid"),
        (27, 26, "moss"), (30, 26, "moss_mid"), (32, 28, "moss_h"), (12, 28, "moss_l"),
        (16, 28, "moss_mid"), (20, 28, "moss_mid"), (25, 28, "moss_d"), (29, 29, "moss"),
        (7, 32, "moss_mid"), (11, 32, "moss"), (15, 32, "moss_mid"), (23, 31, "moss_d"),
        (31, 32, "moss_mid"), (6, 35, "moss_d"), (10, 36, "moss_mid"), (15, 35, "moss_mid"),
        (20, 34, "moss_deep"), (27, 35, "moss_mid"), (32, 35, "moss_d"), (8, 39, "moss_mid"),
        (12, 38, "moss_d"), (18, 38, "moss_mid"), (24, 38, "moss_deep"), (30, 39, "moss_mid"),
        (33, 40, "moss_d"), (7, 41, "moss_d"), (11, 41, "moss_mid"), (16, 41, "moss_d"),
        (22, 41, "moss_d"), (27, 41, "moss_mid"), (31, 42, "moss_d"), (13, 30, "moss_l"),
        (6, 30, "moss"), (17, 30, "moss_d"), (28, 31, "moss_h"), (9, 37, "moss_d"),
        (23, 42, "moss_mid"), (18, 36, "moss_mid"), (33, 30, "moss_d"),
    ]
    for x, y, color in flecks:
        if bed.opaque(x, y):
            bed.px(x, y, color)
    # 晚霞金露与芝粉：极少量暖金/桃色/丁香色点，给暮绿加暖意但不淹没芝盖。
    for x, y, color in [(9, 27, "gold_l"), (19, 27, "peach"), (31, 27, "lav_l"), (6, 34, "amber"),
                        (22, 33, "lilac"), (33, 37, "gold_l"), (10, 40, "peach"), (25, 40, "lav_l"),
                        (14, 42, "amber"), (29, 43, "lilac")]:
        if bed.opaque(x, y):
            bed.px(x, y, color)
    bed.outline("ink")
    return bed


def _dusk_pocket(a: Art, cx: int, cy: int) -> None:
    """芝脚的一小圈暮色根际：赭紫湿苔，不设盆沿，只染已有地皮。"""
    soil = Art(*GARDEN_SIZE)
    soil.ellipse(cx - 4, cy - 1, cx + 4, cy + 2, "plum_d")
    soil.ellipse(cx - 3, cy - 1, cx + 3, cy, "brown_d")
    soil.ellipse(cx - 2, cy, cx + 2, cy + 1, "plum")
    _tint_inside(a, soil)
    for dx, dy, color in [(-4, cy, "amber"), (4, cy, "gold"), (-2, cy + 2, "gold_d"), (3, cy + 2, "plum_l")]:
        x, y = cx + dx, dy
        if a.opaque(x, y) and a.img.getpixel((x, y))[3] != 0:
            a.px(x, y, color)


def _zixia_cap(layer: Art, hx: float, hy: float, radius: float, aim: float, halfspan: float,
               lobes: int, phase: float, *, peach_tint: bool = False, lift: float = 0.0) -> None:
    """一瓣灵芝云盖：自柄根向外铺开同心紫晕，金边随暮光由桃金过渡到沉铜。"""
    cap = Art(*GARDEN_SIZE)
    for y in range(GARDEN_SIZE[1]):
        for x in range(GARDEN_SIZE[0]):
            dx, dy = x - hx, y - hy
            d = math.hypot(dx, dy)
            deg = math.degrees(math.atan2(dy, dx))
            theta = (deg - aim + 180) % 360 - 180
            if abs(theta) > halfspan:
                continue
            u = theta / halfspan
            # 云头主褶决定外形，细波只在瓣缘起伏；下缘略收，成不对称的灵芝扇面。
            ruffle = 0.050 * math.cos(lobes * math.radians(theta) + phase) + 0.016 * math.cos((lobes * 2 + 1) * math.radians(theta) - phase)
            rim = radius * (1.0 + ruffle - lift * u * u)
            if d > rim or d < radius * 0.13:
                continue
            t = d / rim
            lit = -0.58 * math.cos(math.radians(deg)) - 0.82 * math.sin(math.radians(deg))
            if t > 0.90:
                if abs(u) > 0.96:
                    c = "plum_l" if lit > -0.1 else "plum"
                elif lit > 0.58:
                    c = "gold_l"
                elif lit > 0.20:
                    c = "peach" if peach_tint else "amber"
                elif lit > -0.20:
                    c = "gold"
                else:
                    c = "gold_d"
            else:
                c = "plum_d"
                for lim, col in [(0.22, "plum_d"), (0.36, "plum"), (0.48, "plum_l"),
                                 (0.58, "lilac"), (0.66, "plum_l"), (0.745, "plum"),
                                 (0.82, "plum_l"), (0.885, "lilac")]:
                    if t >= lim:
                        c = col
                # 朝光处的年轮晕一层霞粉；背光处保留沉紫沟纹。
                if lit > 0.70 and t > 0.835:
                    c = "lav_l" if c in ("lilac", "plum_l") else c
                elif lit > 0.86 and 0.50 < t < 0.58:
                    c = "lav_l"
            cap.px(x, y, c)
    cap.outline("ink")
    layer.img.alpha_composite(cap.img)


def _zixia_stem(layer: Art, rx: int, ry: int, bend: float = 0.0, top: int = 8) -> None:
    """短而略弯的紫灵芝柄，迎光一侧染霞粉，入苔处收一圈古金。"""
    stem = Art(*GARDEN_SIZE)
    for y in range(ry - top - 2, ry + 2):
        for x in range(rx - 4, rx + 6):
            t = (ry - y) / max(1, top)
            cx = rx + 0.6 + bend * t + 1.3 * t * t
            rad = 1.35 + 0.55 * max(0.0, t - 0.55) + 0.45 * max(0.0, (y - (ry - 2)) / 2)
            off = x - cx
            if abs(off) > rad or y > ry + 0.6:
                continue
            if y >= ry - 1:
                c = "gold_l" if off < -0.4 else ("amber" if off < 0.45 else "gold")
            elif y == ry - 2:
                c = "amber" if off < 0 else "gold"
            elif off < -0.55 * rad:
                c = "lilac" if t > 0.25 else "plum_l"
            elif off < 0.05 * rad:
                c = "plum_l"
            elif off < 0.62 * rad:
                c = "plum"
            else:
                c = "plum_d"
            stem.px(x, y, c)
    stem.outline("ink")
    layer.img.alpha_composite(stem.img)


def _zixia_plant(a: Art, rx: int, ry: int, variant: int) -> None:
    """一株紫霞芝：金足短柄上先立大云盖，再叠一瓣偏侧小芝，左右交替迎霞。"""
    layer = Art(*GARDEN_SIZE)
    _zixia_stem(layer, rx, ry, bend=(-1.0, 0.8, -0.3, 0.5, -0.6, 0.4)[variant], top=(8, 8, 8, 8, 7, 7)[variant])
    # (柄根偏移, 半径, 朝向角度, 半展角, 云瓣数, 相位, 是否桃金边, 下缘收束)
    poses = [
        [((-3, -3.5), 6.0, 232, 82, 5, 0.4, False, 0.03), ((1, -7), 9.6, 268, 86, 7, 0.2, False, 0.05)],
        [((3, -4), 6.0, 306, 80, 5, 1.8, False, 0.03), ((-1, -7), 9.4, 274, 85, 7, 0.6, False, 0.05)],
        [((-3, -3), 5.6, 236, 80, 5, 1.0, True, 0.04), ((1, -6), 8.7, 270, 86, 6, 0.3, False, 0.05)],
        [((3, -3), 5.5, 304, 78, 5, 2.2, True, 0.03), ((-1, -6), 8.5, 272, 84, 6, 0.8, False, 0.05)],
        [((-3, -2), 5.0, 240, 76, 4, 0.7, True, 0.04), ((1, -5), 7.8, 268, 84, 6, 0.1, False, 0.05)],
        [((3, -2), 4.9, 302, 76, 4, 2.0, True, 0.03), ((-1, -5), 7.6, 272, 84, 6, 0.5, False, 0.05)],
    ]
    # 大云盖在后，小芝盖在前；各自独立描墨边，层叠处仍分得清两瓣。
    for (ox, oy), rad, aim, span, lobes, phase, peach, lift in reversed(poses[variant]):
        _zixia_cap(layer, rx + ox, ry + oy, rad, aim, span, lobes, phase, peach_tint=peach, lift=lift)
    a.img.alpha_composite(layer.img)


def draw_zixia_field() -> Art:
    """紫霞灵田：与玄阴灵田同阶段开放的暮色芝田；紫霞云盖、金铜边与短柄金足。"""
    a = _zixia_bed()
    placements = [(10, 24, 0), (28, 24, 1), (10, 35, 2), (27, 35, 3), (10, 42, 4), (28, 42, 5)]
    for rx, ry, variant in placements:
        _dusk_pocket(a, rx, ry)
    for rx, ry, variant in placements:
        _zixia_plant(a, rx, ry, variant)
    # 飘散在芝盖外缘的霞光：暖金、桃色与一两缕丁香紫，只点透明空隙。
    for x, y, color in [(2, 19, "peach"), (35, 22, "gold_l"), (3, 28, "lav_l"), (35, 31, "peach"),
                        (1, 35, "gold"), (36, 38, "lav_l"), (5, 17, "lilac"), (32, 17, "amber")]:
        if not a.opaque(x, y):
            a.px(x, y, color)
    return a


FIELD_DRAWERS = {
    "xuanyin_field": draw_xuanyin_field,
    "zixia_field": draw_zixia_field,
}
