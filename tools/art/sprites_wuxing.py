"""五行司职 · 原创 38×48 像素设施：天工阁、青芽灵田、赤阳灵田。

全部由固定调色板逐像素绘制，输出 RGBA、透明底、底心锚 [19,48]。
本模块不参与运行时逻辑，青芽与赤阳的野生及人工灵田共用绘制器。
"""
from __future__ import annotations

import math

from pixel_kit import Art
from sprites_gardens import draw_chiyang_field, draw_qingya_field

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


DRAWERS = {
    "tiangong_ge": draw_tiangong_ge,
    "qingya_lingpu": draw_qingya_field,
    "chiyang_lingpu": draw_chiyang_field,
}
