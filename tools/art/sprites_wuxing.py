"""五行司职 · 原创 38×48 像素设施：天工阁、青芽灵田、赤阳灵田。

全部由固定调色板逐像素绘制，输出 RGBA、透明底、底心锚 [19,48]。
本模块不参与运行时逻辑，青芽与赤阳的野生及人工灵田共用绘制器。
"""
from __future__ import annotations

import math

from pixel_kit import Art, PALETTE

WUXING_SIZE = (38, 48)
WUXING_IDS = ("tiangong_ge", "qingya_lingpu", "chiyang_lingpu")


def _gear(a: Art, ox: int = 1, oy: int = 3) -> None:
    """玄铁机枢：八枚方齿、冷青受光轮缘、镂空辐窗与黄铜轴帽。"""
    cx = cy = 12
    hub_x, hub_y = ox + cx, oy + cy
    for ly in range(25):
        for lx in range(25):
            dx, dy = lx - cx, ly - cy
            r = math.hypot(dx, dy)
            disk = dx * dx + dy * dy <= 7.25 ** 2
            axis = (abs(dx) <= 2 and 6 <= abs(dy) <= 10) or (abs(dy) <= 2 and 6 <= abs(dx) <= 10)
            u = (abs(dx) + abs(dy)) / math.sqrt(2)
            v = abs(abs(dx) - abs(dy)) / math.sqrt(2)
            diagonal = 5.4 <= u <= 9.9 and v <= 1.95
            if not (disk or axis or diagonal):
                continue
            x, y = ox + lx, oy + ly
            if disk:
                tone = "night"
                if r > 5.9:
                    tone = "slate"
                    if -dx - dy > 2:
                        tone = "teal"
                    if -dx - dy > 6:
                        tone = "teal_l"
                    if dx - dy > 6 or dy - dx > 7:
                        tone = "slate_d"
                elif r > 4.5:
                    tone = "slate_d"
                ang = math.atan2(dy, dx)
                if 2.7 <= r <= 4.55 and abs(math.sin(ang * 3)) < 0.38:
                    tone = "deep"
                if 2.7 <= r <= 4.55 and abs(math.sin(ang * 3)) < 0.16:
                    tone = "ink"
                a.px(x, y, tone)
            else:
                tone = "slate_d"
                if dy <= -7 or dx <= -7:
                    tone = "slate"
                if dx <= -5 and dy <= -5:
                    tone = "teal"
                if -dx - dy > 4:
                    tone = "teal"
                if dx >= 7 and dy >= 7:
                    tone = "night"
                if dy >= 8 and dx <= 0:
                    tone = "night"
                if dx >= 8 and dy <= 0:
                    tone = "slate"
                a.px(x, y, tone)
    for y in range(hub_y - 3, hub_y + 4):
        for x in range(hub_x - 3, hub_x + 4):
            dx, dy, r = x - hub_x, y - hub_y, math.hypot(x - hub_x, y - hub_y)
            if r <= 2.75:
                a.px(x, y, "gold_d")
            if r <= 2.05:
                a.px(x, y, "amber")
            if r <= 1.1:
                a.px(x, y, "gold")
            if r <= 1.0 and dx <= 0 and dy <= 0:
                a.px(x, y, "gold_l")
    a.px(hub_x, hub_y, "gold_l")
    a.px(hub_x - 1, hub_y - 1, "gold_l")
    a.px(hub_x - 1, hub_y, "white")


def _tiangong_core() -> Art:
    a = Art(*WUXING_SIZE)

    # 玄铁地座：低矮斜切基台，炉火在左半侧映出暖铜反光。
    a.poly([(4, 41), (33, 41), (35, 43), (34, 46), (3, 46), (2, 44)], "night")
    a.hline(4, 32, 41, "slate_d")
    a.hline(3, 34, 42, "slate")
    a.hline(4, 32, 42, "slate_d")
    a.hline(3, 34, 43, "slate_d")
    a.hline(4, 33, 44, "night")
    a.hline(4, 33, 45, "deep")
    a.hline(5, 32, 46, "deep")
    for x, y, c in ((3, 44, "stone_d"), (5, 42, "gold_d"), (6, 42, "clay"), (8, 42, "gold_d"),
                    (12, 42, "gold_d"), (15, 42, "clay_d")):
        a.px(x, y, c)
    for x in (5, 10, 16, 21, 27, 32):
        a.px(x, 43, "stone_d" if x < 18 else "slate")
    for x in (27, 30, 31):
        a.px(x, 45, "gold_d")

    # 铸铁暖炉：八角玄铁壳嵌黄铜火门，是机枢的动力炉，不是三足丹鼎。
    a.poly([(5, 26), (16, 26), (18, 28), (18, 41), (3, 41), (3, 28)], "slate_d")
    a.hline(5, 16, 26, "stone_d")
    a.hline(4, 17, 27, "slate")
    a.hline(3, 18, 28, "slate")
    a.hline(3, 18, 29, "slate_d")
    a.hline(4, 17, 40, "night")
    a.hline(4, 17, 41, "night")
    a.vline(3, 29, 39, "stone_d")
    a.vline(4, 30, 38, "slate")
    a.vline(18, 29, 39, "night")
    a.hline(4, 17, 28, "gold_d")
    a.hline(5, 13, 28, "gold")
    a.px(6, 27, "gold_l")
    a.px(9, 27, "amber")
    a.hline(3, 18, 29, "brown")
    for x in (4, 8, 14, 17):
        a.px(x, 29, "gold")
    for y in (31, 35, 39):
        a.px(4, y, "gold_d")
        a.px(17, y, "stone_d")
    a.px(4, 33, "amber")

    # 铜拱火门与深墨炉膛。
    a.ellipse(4, 29, 17, 42, "gold_d")
    a.rect(4, 36, 17, 41, "gold_d")
    a.ellipse(5, 30, 16, 41, "amber")
    a.rect(5, 36, 16, 41, "amber")
    a.ellipse(6, 31, 15, 41, "gold")
    a.rect(6, 37, 15, 41, "gold")
    a.ellipse(7, 32, 14, 41, "ink")
    a.rect(7, 38, 14, 41, "ink")
    for x, y, c in ((6, 35, "gold_l"), (7, 33, "gold_l"), (8, 32, "gold_l"), (8, 31, "amber"),
                    (7, 37, "amber"), (8, 36, "gold_l"), (6, 38, "gold"), (16, 38, "gold"),
                    (15, 39, "amber"), (16, 39, "gold_d"), (8, 40, "amber")):
        a.px(x, y, c)
    a.hline(8, 13, 41, "red_d")
    for x, y, c in ((8, 40, "clay"), (9, 40, "red_l"), (10, 40, "amber"), (11, 40, "peach"),
                    (12, 40, "amber"), (13, 40, "clay_l"), (8, 39, "red"), (13, 39, "red_l"),
                    (9, 38, "clay"), (14, 39, "red")):
        a.px(x, y, c)
    fire = (
        (11, 33, "clay_l"), (12, 34, "amber"), (10, 34, "amber"), (11, 34, "gold_l"),
        (9, 35, "gold_l"), (10, 35, "amber"), (11, 35, "white"), (12, 35, "gold_l"), (13, 35, "amber"),
        (8, 36, "amber"), (9, 36, "gold_l"), (10, 36, "white"), (11, 36, "white"), (12, 36, "gold_l"), (13, 36, "amber"),
        (8, 37, "amber"), (9, 37, "gold_l"), (10, 37, "gold_l"), (11, 37, "white"), (12, 37, "gold_l"), (13, 37, "gold_l"), (14, 37, "amber"),
        (8, 38, "clay_l"), (9, 38, "gold_l"), (10, 38, "gold_l"), (11, 38, "gold_l"), (12, 38, "gold_l"), (13, 38, "amber"), (14, 38, "amber"),
        (8, 39, "red_l"), (9, 39, "amber"), (10, 39, "amber"), (11, 39, "gold_l"), (12, 39, "amber"), (13, 39, "amber"), (14, 39, "clay_l"),
    )
    for x, y, c in fire:
        a.px(x, y, c)
    a.hline(6, 9, 26, "gold_d")
    for x, y, c in ((7, 25, "amber"), (8, 25, "gold_l"), (9, 25, "gold_d"), (15, 26, "teal_l"), (16, 27, "cyan_l")):
        a.px(x, y, c)

    # 悬臂：藏在机枢后的斜向上玄铁梁，右端探出到吊锤上方。
    a.poly([(15, 12), (30, 6), (34, 6), (35, 8), (34, 10), (16, 17)], "night")
    a.line([(18, 13), (31, 8), (34, 8)], "slate_d")
    a.hline(22, 34, 8, "teal")
    for x, y, c in ((22, 8, "cyan"), (23, 8, "teal_l"), (24, 8, "cyan"), (30, 8, "teal"),
                    (33, 7, "amber"), (34, 7, "gold_l"), (35, 8, "gold"), (34, 9, "gold_d"),
                    (23, 12, "slate"), (28, 11, "teal"), (28, 12, "gold_d")):
        a.px(x, y, c)
    # 右端黄铜轴承座。
    a.rect(31, 6, 34, 9, "gold_d")
    a.hline(32, 34, 6, "amber")
    a.px(32, 6, "gold_l")
    a.px(34, 9, "brown")
    a.px(31, 9, "brown_d")
    a.px(33, 10, "gold_d")

    # 玄铁机枢（绘于斜梁之上，轮齿保持完整八向轮廓）。
    _gear(a, 1, 3)

    # 赤铜砧：先铺各层受光面，再补高光、棱线与砧孔。
    anvil_rows = {
        30: (21, 31, "gold_l"), 31: (19, 32, "amber"), 32: (18, 35, "gold"), 33: (18, 34, "gold"),
        34: (19, 32, "gold_d"), 35: (23, 29, "gold_d"), 36: (24, 29, "gold_d"),
        37: (24, 30, "gold_d"), 38: (23, 31, "gold"), 39: (21, 33, "gold"),
        40: (19, 34, "gold_d"), 41: (19, 34, "brown"),
    }
    for y, (x0, x1, tone) in anvil_rows.items():
        a.hline(x0, x1, y, tone)
    # 砧面：左上暖亮，右伸砧角渐收。
    a.hline(21, 27, 30, "peach")
    a.hline(23, 29, 30, "gold_l")
    a.hline(19, 23, 31, "gold_l")
    a.hline(21, 24, 31, "gold_l")
    a.hline(19, 25, 32, "amber")
    a.hline(20, 26, 32, "gold_l")
    for x, c in ((33, "gold"), (34, "gold"), (35, "amber"), (32, "amber"), (19, "peach"), (20, "peach")):
        a.px(x, 32, c)
    a.px(35, 32, "gold_l")
    a.px(34, 33, "amber")
    a.px(33, 33, "gold")
    a.hline(18, 22, 33, "amber")
    a.hline(19, 23, 34, "gold")
    a.px(19, 34, "brown")
    a.px(20, 34, "gold")
    # 腰部窄脊、足面受光与底部压暗。
    a.vline(25, 35, 38, "amber")
    a.vline(26, 35, 37, "gold")
    a.px(23, 35, "amber")
    a.hline(25, 30, 38, "amber")
    a.hline(23, 28, 39, "amber")
    a.hline(25, 31, 39, "gold_l")
    a.hline(20, 24, 40, "amber")
    a.hline(21, 27, 40, "gold")
    a.hline(20, 24, 41, "gold_d")
    a.px(19, 40, "gold")
    # 暗铜侧影/砧孔/铆点与火色反光。
    for x, y, c in ((31, 33, "gold_d"), (32, 33, "gold_d"), (30, 34, "gold_d"), (31, 34, "brown"),
                    (28, 35, "slate_d"), (29, 35, "gold_d"), (30, 36, "brown"), (30, 37, "brown"),
                    (31, 38, "gold_d"), (32, 39, "gold_d"), (33, 39, "brown"), (34, 40, "brown"),
                    (32, 31, "brown_d"), (33, 31, "brown"), (32, 32, "gold_d"), (30, 39, "gold"),
                    (27, 36, "amber"), (28, 37, "amber"), (31, 40, "amber"), (33, 40, "gold_d"),
                    (22, 41, "amber"), (23, 41, "gold")):
        a.px(x, y, c)

    # 悬锤：冷钢八角锤头、黄铜箍与短柄，悬停砧面上方留出 1px 间隙。
    a.poly([(24, 18), (31, 18), (33, 19), (34, 20), (34, 23), (32, 24), (23, 24), (21, 23), (21, 20), (22, 19)], "plaster_d")
    a.hline(24, 31, 18, "plaster")
    a.hline(23, 32, 19, "plaster")
    a.hline(22, 33, 20, "plaster_d")
    a.hline(22, 33, 21, "plaster_d")
    a.hline(22, 33, 22, "stone_d")
    a.hline(22, 32, 23, "stone_d")
    a.hline(24, 31, 24, "stone_d")
    # 冷钢鎚面：上缘映冷青光，下缘压入玄色，暖光从砧面反到右端。
    a.hline(24, 29, 18, "plaster_l")
    a.hline(24, 30, 19, "plaster_l")
    a.hline(22, 28, 20, "plaster")
    a.hline(23, 27, 21, "plaster")
    a.hline(23, 28, 22, "plaster_d")
    a.hline(25, 30, 23, "plaster_d")
    for x, y, c in ((23, 18, "cyan_l"), (24, 19, "cyan_l"), (22, 19, "stone_h"), (21, 20, "stone_h"),
                    (22, 20, "plaster_l"), (21, 21, "plaster_d"), (24, 21, "stone_l"), (25, 22, "stone_d"),
                    (31, 19, "plaster"), (32, 20, "plaster_d"), (33, 21, "plaster_d"), (32, 21, "plaster_d"),
                    (33, 22, "gold_d"), (32, 22, "gold_d"), (31, 22, "stone_d"), (32, 23, "amber"),
                    (31, 23, "gold_d"), (30, 24, "gold_d"), (31, 24, "gold")):
        a.px(x, y, c)
    # 锤头两端的锻打斜面各留一道暗槽。
    for x, y in ((24, 20), (25, 21), (24, 22), (24, 23), (31, 20), (32, 21), (31, 22), (31, 23)):
        a.px(x, y, "stone_d" if y == 20 else "stone")
    # 铜箍：像一道包住锤心的腰带，左侧受光，右侧渐暗。
    a.rect(26, 18, 29, 24, "gold_d")
    a.vline(27, 18, 24, "amber")
    a.vline(28, 18, 23, "gold")
    a.px(27, 19, "gold_l")
    a.px(27, 20, "gold_l")
    a.px(28, 21, "gold_l")
    a.px(26, 24, "gold")
    a.px(29, 24, "brown")
    # 木柄从锤心向下探出。
    a.rect(27, 24, 28, 28, "amber")
    a.vline(27, 24, 28, "gold_l")
    a.vline(28, 25, 28, "gold")
    a.px(27, 28, "amber")
    a.px(28, 28, "gold_d")

    a.outline("ink")
    # 吊链与炉火星屑：位于轮廓之后，细小亮像素不烘入半透明光晕。
    for y, tone in ((10, "gold_d"), (11, "amber"), (12, "gold_l"), (13, "gold"), (14, "amber"),
                    (15, "gold_l"), (16, "gold"), (17, "gold_d")):
        a.px(28, y, tone)
    for x, y, c in ((3, 15, "amber"), (5, 6, "gold_l"), (2, 24, "clay_l"), (22, 3, "teal"), (25, 2, "cyan_l"),
                    (35, 3, "amber"), (36, 15, "gold_l"), (31, 28, "gold"), (2, 34, "gold_l"), (36, 26, "amber")):
        a.px(x, y, c)
    return a


def draw_tiangong_ge() -> Art:
    return _tiangong_core()


# ---------------------------------------------------------------------------
# 灵田共用的竹篱与培土畦面。坐标以 38×48 原尺寸手工排定，不使用缩放滤镜。
# ---------------------------------------------------------------------------
_PLANT_KEYS = {
    "h": "lime_l", "x": "lime", "l": "leaf_l", "m": "leaf", "d": "leaf_d", "v": "leaf_d",
    "p": "foam", "w": "ice", "t": "teal_l", "f": "foam",
    "y": "gold_l", "o": "amber", "g": "gold", "b": "gold_d",
    "r": "red", "R": "red_l", "D": "red_d", "c": "clay_l", "C": "clay", "e": "peach", "E": "clay_d",
}


def _stamp(a: Art, ox: int, oy: int, rows: list[str]) -> None:
    width = len(rows[0])
    if any(len(row) != width for row in rows):
        raise ValueError("设施植株字形每行必须等宽")
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            if ch != ".":
                a.px(ox + i, oy + j, _PLANT_KEYS[ch])


def _soil_rows() -> dict[int, tuple[int, int]]:
    return {
        30: (11, 27), 31: (9, 29), 32: (8, 30), 33: (7, 31), 34: (6, 32), 35: (5, 33),
        36: (4, 34), 37: (4, 34), 38: (3, 35), 39: (3, 35), 40: (2, 35), 41: (2, 35),
        42: (2, 35), 43: (2, 35), 44: (3, 35), 45: (4, 34), 46: (5, 33),
    }


def _lingpu_backbone(a: Art) -> None:
    """五根青竹桩、上下两道微微拱起的横竿，节点用暖金绳结收束。"""
    posts = ((5, 16), (12, 14), (19, 13), (26, 14), (33, 16))
    for px, top in posts:
        for y in range(top, 32):
            # 竹青圆柱：左缘受天光，右缘落到深青；竹节处压一道暗环再挑高光。
            node = (y - top) in (4, 10)
            left = "teal_l" if y == top else ("jade" if node else "teal")
            right = "jade" if (y == top or node) else "teal"
            a.px(px, y, left)
            a.px(px + 1, y, right)
        a.px(px, top + 1, "teal_l")
        a.px(px, top + 5, "teal_l")
    for x in range(4, 35):
        bend = int(round(0.012 * (x - 19.5) ** 2))
        # 上横竿
        cy = 20 + bend
        lit = (5 <= x <= 8) or (13 <= x <= 17) or (23 <= x <= 25) or (31 <= x <= 33)
        a.px(x, cy, "teal_l" if lit else "teal")
        a.px(x, cy + 1, "jade" if x in (12, 20, 27) else "teal")
        # 下横竿
        cy = 26 + bend
        lit = (5 <= x <= 7) or (15 <= x <= 18) or (24 <= x <= 26) or (32 <= x <= 34)
        a.px(x, cy, "teal" if lit else "jade")
        a.px(x, cy + 1, "jade")
        if x in (11, 21, 30):
            a.px(x, cy + 1, "jade_d")
    for px, top in posts:
        bend = int(round(0.012 * (px - 19.5) ** 2))
        cy = 20 + bend
        a.px(px, cy, "amber")
        a.px(px + 1, cy, "gold")
        a.px(px, cy + 1, "gold")
        a.px(px + 1, cy + 1, "gold_d")
        cy = 26 + bend
        a.px(px, cy, "gold")
        a.px(px + 1, cy, "amber")
        a.px(px, cy + 1, "gold_d")


def _lingpu_soil(a: Art) -> None:
    rows = _soil_rows()
    inside = {(x, y) for y, (x0, x1) in rows.items() for x in range(x0, x1 + 1)}

    def put(x: int, y: int, tone: str) -> None:
        if (x, y) in inside:
            a.px(x, y, tone)

    for y, (x0, x1) in rows.items():
        a.hline(x0, x1, y, "brown")
    # 土面背光处渐深：右坡与近足压成赭褐，左坡受一层暖天光。
    for y in range(43, 47):
        x0, x1 = rows[y]
        a.hline(x0, x1, y, "brown_d")
    for y in range(37, 43):
        x0, x1 = rows[y]
        for x in range(max(x0, 32), x1 + 1):
            put(x, y, "brown_d")
    # 顶缘是刚翻过的松土，亮边只落在左上受光处。
    a.hline(12, 25, 30, "wood")
    for x in range(14, 23):
        put(x, 30, "wood_l")
    a.hline(11, 26, 31, "wood")
    for x in range(12, 20):
        put(x, 31, "wood_l")
    # 四条略呈弧形的垄线：亮脊、圆肩与暗沟一气呵成，避免均匀条纹。
    ridges = ((32, 11, 2, 0), (36, 14, 2, 3), (40, 16, 2, 1), (43, 15, 1, 2))
    for y0, half, amp, off in ridges:
        for x in range(19 - half, 19 + half + 1):
            t = abs(x - 19) / half
            y = y0 + int(round(amp * t * t))
            dash = (x + off * 3) % 11
            lit = dash in (1, 2, 3, 4, 5) and x < 30
            put(x, y, "wood_l" if lit else "wood")
            if dash in (1, 2, 6, 7, 8) and y + 2 <= 45:
                put(x, y + 2, "brown_d")
    # 零星土粒与蚯蚓翻出的新泥，成簇而不满铺。
    for x, y, tone in ((10, 32, "wood_l"), (11, 32, "wood_l"), (23, 34, "wood"), (24, 35, "wood_l"),
                       (6, 38, "brown_d"), (7, 38, "brown_d"), (8, 39, "wood"), (20, 39, "wood_l"),
                       (30, 37, "brown_d"), (31, 38, "wood"), (32, 38, "brown"), (13, 41, "wood_l"),
                       (14, 41, "wood_l"), (28, 42, "wood"), (10, 44, "wood"), (24, 44, "wood"),
                       (25, 44, "wood_l"), (16, 46, "wood"), (17, 46, "brown_d"), (21, 45, "wood")):
        put(x, y, tone)


# 青芽：两片肥厚子叶从紫青芽鞘里张开，嫩黄绿受光，叶脉一深一浅。
_QINGYA_BIG = [
    "..hl...",
    ".hxxl..",
    ".hxxxl.",
    "hxxxxl.",
    "lxxxxm.",
    ".lxxlm.",
    "..lxlm.",
    "...lmm.",
]
_QINGYA_SMALL = [
    "..hl.",
    ".hxxl",
    "hxxxl",
    "hxxlm",
    ".lxxl",
    "..lxm",
    "...mm",
]


def _qingya_sprig(a: Art, ox: int, oy: int, big: bool = True, lean: int = 0, dew: bool = False) -> None:
    glyph = _QINGYA_BIG if big else _QINGYA_SMALL
    half = 4 if big else 3
    _stamp(a, ox, oy, glyph)
    mirrored = []
    for row in glyph:
        chars = list(row[::-1])
        chars = ["x" if ch == "h" else ("l" if ch == "x" and i >= len(chars) // 2 else ch) for i, ch in enumerate(chars)]
        mirrored.append("".join(chars))
    _stamp(a, ox + half, oy, mirrored)
    stem_x = ox + (5 if big else 3) + lean
    height = 3 if big else 2
    for y in range(len(glyph), len(glyph) + height):
        a.px(stem_x, oy + y, "lime" if y == len(glyph) + height - 1 else "leaf_l")
        a.px(stem_x + 1, oy + y, "leaf_l")
    if big:
        a.px(ox + 3, oy + 2, "foam")
        if dew:
            a.px(ox + 2, oy + 3, "ice")
            a.px(ox + 1, oy + 4, "lime_l")
            a.px(ox + 8, oy + 5, "lime_l")
    else:
        a.px(ox + 2, oy + 2, "foam")
        a.px(ox + 5, oy + 4, "lime")


def _qingya_core() -> Art:
    a = Art(*WUXING_SIZE)
    _lingpu_backbone(a)
    _lingpu_soil(a)
    # 后排三株错落成一道新绿，前排四株小芽沿垄线左右铺开，避免上下叠成藤蔓。
    _qingya_sprig(a, 3, 21, big=True, dew=True)
    _qingya_sprig(a, 16, 24, big=False)
    _qingya_sprig(a, 24, 22, big=True)
    _qingya_sprig(a, 2, 34, big=False)
    _qingya_sprig(a, 11, 35, big=False, lean=-1)
    _qingya_sprig(a, 19, 35, big=False)
    _qingya_sprig(a, 28, 34, big=False)
    # 芽鞘顶开的小泥帽。
    for x, y, c in ((5, 44, "brown_d"), (6, 44, "brown_d"), (16, 43, "brown_d"), (24, 44, "brown_d"),
                    (32, 43, "brown_d"), (6, 36, "brown_d"), (7, 36, "brown_d")):
        a.px(x, y, c)
    a.outline("ink")
    # 晨露碎光悬浮在叶尖之外，纯色亮点不引半透明边。
    for x, y, c in ((3, 26, "foam"), (14, 23, "foam"), (22, 26, "cyan_l"), (36, 29, "foam"), (17, 23, "cyan_l")):
        a.px(x, y, c)
    return a


def draw_qingya_lingpu() -> Art:
    return _qingya_core()


# ---------------------------------------------------------------------------
# 赤阳灵田：金蕊赤瓣的五瓣灵花。花头由五枚圆瓣围合，暖光从左上来。
# ---------------------------------------------------------------------------
def _blossom(a: Art, cx: float, cy: float, radius: float, turn: float = 0.0) -> None:
    petal_r = radius * 0.47
    dist = radius * 0.54
    angles = tuple(t + turn for t in (-90, -18, 54, 126, 198))
    petals = [(cx + dist * math.cos(math.radians(t)), cy + dist * math.sin(math.radians(t))) for t in angles]
    for y in range(int(cy - radius - 2), int(cy + radius + 3)):
        for x in range(int(cx - radius - 2), int(cx + radius + 3)):
            gx, gy = x - cx, y - cy
            best = None
            for i, (px, py) in enumerate(petals):
                rr = math.hypot(x - px, y - py)
                if rr <= petal_r and (best is None or rr < best[0]):
                    best = (rr, i, px, py, x - px, y - py)
            if best is None:
                continue
            rr, i, px, py, lx, ly = best
            norm = rr / petal_r
            dirl = (lx * (-0.62) + ly * (-0.78)) / petal_r
            if norm > 0.82:
                if dirl > 0.20:
                    tone = "clay_l" if norm > 0.93 and dirl > 0.42 else "red_l"
                elif dirl < -0.28:
                    tone = "red_d"
                else:
                    tone = "red_l" if gy < 1 else "red"
            elif norm > 0.58:
                if dirl < -0.36 or (gx + gy > radius * 0.56):
                    tone = "red_d" if norm > 0.72 else "red"
                else:
                    tone = "red_l" if dirl > 0.22 and gy < 1.5 else "red"
            else:
                tone = "red_d" if gy > 1.5 or gx > 2.5 else "red"
            a.px(x, y, tone)
    # 三圈金蕊：赤褐花心托住琥珀金粉，左上挑一粒极亮的花粉光。
    a.disc(cx, cy, radius * 0.34, "red_d")
    a.disc(cx, cy, radius * 0.29, "gold_d")
    a.disc(cx - 0.25, cy - 0.15, radius * 0.23, "amber")
    a.px(round(cx - 1), round(cy - 1), "gold_l")
    a.px(round(cx + 1), round(cy + 1), "gold")
    a.px(round(cx - 1), round(cy + 1), "gold")


def _overlay_blossom(a: Art, cx: float, cy: float, radius: float, turn: float = 0.0) -> None:
    """花头独立描边后叠入，只给花缘补墨线，不把旧篱土的外轮廓再加粗一圈。"""
    b = Art(*WUXING_SIZE)
    _blossom(b, cx, cy, radius, turn)
    b.outline("ink")
    ink = PALETTE["ink"][:3]
    for y in range(WUXING_SIZE[1]):
        for x in range(WUXING_SIZE[0]):
            if not b.opaque(x, y):
                continue
            pixel = b.img.getpixel((x, y))
            if pixel[:3] == ink and a.opaque(x, y):
                continue
            a.img.putpixel((x, y), pixel)


def _leaf_blade(a: Art, bx: float, by: float, tx: float, ty: float, width: float) -> None:
    """从叶柄到叶尖渐尖的披针叶，明暗按横向截面而不是随机噪点上色。"""
    vx, vy = tx - bx, ty - by
    length = math.hypot(vx, vy)
    lit = 1 if vy - vx > 0 else -1
    for y in range(int(min(by, ty) - width - 2), int(max(by, ty) + width + 3)):
        for x in range(int(min(bx, tx) - width - 2), int(max(bx, tx) + width + 3)):
            rx, ry = x - bx, y - by
            t = (rx * vx + ry * vy) / (length * length)
            if not (0.02 <= t <= 1.0):
                continue
            half = width * (math.sin(math.pi * t) ** 0.82)
            perp = (rx * (-vy) + ry * vx) / length
            if abs(perp) > half:
                continue
            s = perp * lit / width
            norm = abs(perp) / max(half, 0.01)
            if abs(perp) <= 0.43 and 0.14 <= t <= 0.84:
                tone = "leaf_l"
            elif s > 0.08:
                tone = "leaf_l" if (norm > 0.48 or s > 0.52) else "leaf"
            elif s < -0.22 and norm > 0.55:
                tone = "leaf_d"
            else:
                tone = "leaf"
            a.px(x, y, tone)


def _chiyang_core() -> Art:
    a = Art(*WUXING_SIZE)
    _lingpu_backbone(a)
    _lingpu_soil(a)
    # 三条自根际向上舒展的赤藤，躯干用深叶绿，受光处点叶青。
    stems = (
        [(10, 44), (10, 42), (9, 39), (8, 35), (8, 31), (7, 27), (7, 25)],
        [(20, 44), (20, 41), (19, 37), (19, 33), (18, 29), (18, 24), (19, 20), (19, 17)],
        [(28, 44), (28, 42), (29, 38), (29, 34), (30, 30), (31, 26), (31, 23)],
    )
    for pts in stems:
        a.line(pts, "leaf_d", 3)
        a.line(pts, "leaf", 2)
        for x, y in pts[1:-1]:
            a.px(x - 1, y, "leaf")
    # 六枚成熟大叶分两组向两侧披垂，叶心留冷绿主脉，受光上缘提亮。
    _leaf_blade(a, 8.5, 36, 3.2, 30.5, 3.0)
    _leaf_blade(a, 9.0, 39, 17.0, 34.0, 3.1)
    _leaf_blade(a, 18.5, 34.5, 9.5, 29.0, 3.4)
    _leaf_blade(a, 19.5, 34.5, 28.5, 29.0, 3.4)
    _leaf_blade(a, 29.0, 36.0, 35.0, 31.0, 2.8)
    _leaf_blade(a, 29.0, 38.5, 22.0, 34.0, 3.0)
    # 根际两对较小的新叶，避免三根主茎在土面处显得光秃。
    _leaf_blade(a, 10.0, 42.0, 3.5, 42.5, 2.3)
    _leaf_blade(a, 20.0, 42.5, 26.5, 42.0, 2.5)
    _leaf_blade(a, 28.0, 42.0, 34.0, 42.5, 2.3)
    # 藤身断续的叶光只点在未被叶片覆盖的部位。
    for x, y, c in ((9, 41, "leaf_l"), (9, 40, "leaf_l"), (8, 32, "leaf_l"), (7, 27, "leaf_l"),
                    (20, 39, "leaf_l"), (19, 35, "leaf_l"), (18, 29, "leaf_l"), (19, 20, "leaf_l"),
                    (29, 36, "leaf_l"), (30, 31, "leaf_l"), (31, 26, "leaf_l")):
        a.px(x, y, c)
    a.outline("ink")

    # 三朵成熟花头自左向右渐次升高：左朵向光，中朵最高，右朵略小而低位。
    _overlay_blossom(a, 7.5, 21.0, 5.15)
    _overlay_blossom(a, 19.0, 12.5, 5.65)
    _overlay_blossom(a, 30.5, 19.2, 5.0, turn=-9.0)

    # 金蕊与赤瓣周围逸散的纯色阳火灵屑。
    for x, y, c in ((2, 17, "amber"), (3, 14, "gold_l"), (13, 9, "amber"), (15, 5, "gold_l"),
                    (24, 8, "clay_l"), (26, 11, "gold_l"), (36, 14, "amber"), (34, 11, "gold"),
                    (36, 25, "amber"), (2, 36, "gold_l"), (17, 29, "amber"), (27, 30, "gold_l")):
        a.px(x, y, c)
    return a


def draw_chiyang_lingpu() -> Art:
    return _chiyang_core()


DRAWERS = {
    "tiangong_ge": draw_tiangong_ge,
    "qingya_lingpu": draw_qingya_lingpu,
    "chiyang_lingpu": draw_chiyang_lingpu,
}
