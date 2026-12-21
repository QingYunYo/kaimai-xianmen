"""G3 地貌图集：16 格 16×16 不透明地表，128×32 atlas 顺序绘制的原始像素画。

地貌词汇：苔甸三变体、青岩土二变体、古迹石板、崖顶/崖壁/崖脚四件套、
水面二变体、岸线四邻件（上/下/左/右，右岸为左岸镜像）。全部整格不透明。
整体刻意压低对比度，让灵渠、建筑与物品的亮色成为画面第一层级。
"""
from __future__ import annotations

from PIL import Image, ImageDraw

from pixel_kit import Art

T = 16


def _fill(color: str = "moss_d") -> Art:
    a = Art(T, T)
    a.rect(0, 0, 15, 15, color)
    return a


def _mirror_x(src: Art) -> Art:
    out = Art(src.width, src.height)
    out.img = src.img.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    out.d = ImageDraw.Draw(out.img)
    return out


def _soft_tuft(a: Art, x: int, y: int, tone: int = 0) -> None:
    """低对比度草簇：只用苔色系，不出现亮绿/白色（避免大图出现点阵噪点）。"""
    hi = ["moss_l", "moss_h", "moss_l"][tone % 3]
    side = ["leaf", "moss_l", "moss"][tone % 3]
    a.px(x, y, "moss")
    a.px(x, y - 1, hi)
    a.px(x - 1, y - 1, side)
    a.px(x + 1, y - 2, hi)
    a.px(x + 2, y - 1, side)
    a.px(x - 1, y, "moss_mid")


def _pebble(a: Art, x: int, y: int, light: bool = False) -> None:
    """贴地小石子：低对比度 3×2 像素。"""
    top = "slate" if light else "slate_d"
    edge = "stone_d" if light else "slate"
    a.px(x, y, top)
    a.px(x + 1, y, edge)
    a.px(x + 2, y, top)
    a.px(x + 1, y + 1, "moss_deep")
    a.px(x, y + 1, "moss_deep") if not light else None


# --------------------------------------------------------------------------
# 0-2 苔甸三变体（主可建地表：安静、无缝、四边留纯底色）
# --------------------------------------------------------------------------
def draw_meadow_a() -> Art:
    a = _fill("moss_d")
    # 柔和苔斑：亮一档 moss_mid、暗一档 moss_deep，无高亮色
    for x0, y0, x1, y1, c in [
        (2, 2, 5, 2, "moss_mid"), (3, 3, 4, 3, "moss_mid"),
        (11, 1, 13, 1, "moss_deep"), (12, 2, 12, 2, "moss_deep"),
        (7, 5, 9, 5, "moss_mid"), (8, 6, 8, 6, "moss_deep"),
        (1, 9, 3, 9, "moss_deep"), (2, 10, 2, 10, "moss_deep"),
        (10, 8, 12, 8, "moss_mid"), (11, 9, 11, 9, "moss_mid"),
        (4, 12, 6, 12, "moss_mid"), (5, 13, 5, 13, "moss_deep"),
        (11, 13, 12, 14, "moss_deep"), (14, 5, 14, 6, "moss_mid"),
    ]:
        if y0 == y1:
            a.hline(x0, x1, y0, c)
        else:
            a.rect(x0, y0, x1, y1, c)
    for x, y, c in [(6, 2, "moss_mid"), (13, 4, "moss_mid"), (5, 7, "moss_mid"), (14, 10, "moss_deep"),
                    (8, 12, "moss_mid"), (1, 14, "moss_mid"), (9, 10, "moss_mid"), (15, 3, "moss_mid")]:
        a.px(x, y, c)
    _soft_tuft(a, 4, 6, 0)
    _pebble(a, 12, 11, False)
    return a


def draw_meadow_b() -> Art:
    a = _fill("moss_d")
    for x0, y0, x1, y1, c in [
        (8, 2, 10, 2, "moss_mid"), (9, 3, 11, 3, "moss_mid"),
        (2, 6, 4, 6, "moss_mid"), (3, 7, 4, 7, "moss_mid"),
        (12, 6, 13, 7, "moss_deep"), (1, 11, 3, 11, "moss_mid"),
        (11, 11, 13, 12, "moss_mid"), (6, 12, 8, 12, "moss_deep"),
    ]:
        a.rect(x0, y0, x1, y1, c)
    # 一小簇三叶草（只用暗苔绿/叶绿，不刺眼）
    for x, y, c in [(5, 8, "moss_h"), (6, 8, "moss_l"), (7, 9, "leaf"), (4, 9, "moss"),
                    (5, 9, "leaf"), (6, 9, "moss_h"), (5, 10, "moss_deep"), (6, 10, "moss")]:
        a.px(x, y, c)
    _soft_tuft(a, 11, 4, 1)
    _soft_tuft(a, 3, 14, 2)
    _pebble(a, 13, 9, False)
    return a


def draw_meadow_c() -> Art:
    a = _fill("moss_d")
    for x0, y0, x1, y1, c in [
        (3, 2, 5, 2, "moss_mid"), (4, 3, 6, 3, "moss_mid"), (5, 4, 5, 4, "moss_deep"),
        (11, 1, 13, 1, "moss_deep"), (12, 2, 13, 2, "moss_deep"),
        (1, 7, 2, 8, "moss_mid"), (11, 6, 12, 7, "moss_mid"),
        (6, 8, 8, 8, "moss_mid"), (7, 9, 8, 9, "moss_mid"),
        (2, 12, 4, 12, "moss_deep"), (3, 13, 4, 13, "moss_deep"),
        (10, 11, 12, 12, "moss_mid"),
    ]:
        a.rect(x0, y0, x1, y1, c)
    # 裸土斑（柔和）
    for x, y, c in [(5, 8, "moss"), (6, 9, "moss_mid"), (9, 12, "moss"), (4, 13, "moss_mid")]:
        a.px(x, y, c)
    _pebble(a, 8, 5, True)
    _pebble(a, 12, 9, False)
    _pebble(a, 2, 11, True)
    _soft_tuft(a, 10, 6, 0)
    _soft_tuft(a, 8, 14, 2)
    return a


# --------------------------------------------------------------------------
# 3-4 青岩土二变体（可建足迹：苔甸中嵌入青石，与草地自然衔接）
# --------------------------------------------------------------------------
def draw_rocky_a() -> Art:
    a = _fill("moss_d")
    # 嵌入地表的一块大青石
    a.poly([(2, 2), (8, 2), (12, 5), (12, 10), (6, 10), (2, 6)], "moss_deep")
    a.poly([(3, 3), (7, 3), (11, 5), (11, 9), (6, 9), (3, 6)], "slate_d")
    a.poly([(3, 3), (7, 3), (10, 5), (10, 7), (6, 7), (3, 5)], "slate")
    a.poly([(4, 4), (6, 4), (8, 5), (8, 6), (5, 6), (4, 5)], "stone_d")
    # 受光边 / 背光边 / 裂隙
    a.line([(3, 3), (7, 3), (10, 5)], "stone_d")
    a.px(4, 3, "stone"); a.px(5, 3, "stone"); a.px(6, 4, "stone")
    a.line([(2, 6), (6, 10), (12, 10)], "night")
    a.line([(11, 5), (11, 9)], "slate_d")
    a.line([(8, 5), (8, 6), (7, 7), (7, 8)], "slate_d")
    a.px(9, 6, "slate_d"); a.px(5, 7, "slate_d"); a.px(4, 5, "slate")
    a.px(10, 6, "stone_d"); a.px(10, 7, "slate")
    # 石头脚下阴影与青苔
    for x, y, c in [(3, 10, "moss_deep"), (4, 10, "moss_deep"), (5, 11, "moss_mid"), (12, 8, "moss"),
                    (11, 11, "moss_mid"), (1, 5, "moss"), (2, 4, "moss_mid"), (1, 13, "moss_mid")]:
        a.px(x, y, c)
    # 散落碎石/裂纹
    for x, y, c in [(12, 4, "slate_d"), (13, 5, "slate"), (13, 6, "slate_d"), (10, 2, "moss_mid"), (8, 11, "slate_d"), (9, 12, "slate"), (9, 13, "moss_deep")]:
        a.px(x, y, c)
    _soft_tuft(a, 4, 14, 0)
    _soft_tuft(a, 13, 12, 1)
    return a


def draw_rocky_b() -> Art:
    a = _fill("moss_d")
    for x0, y0, x1, y1, c in [(2, 10, 6, 11, "moss_mid"), (11, 1, 13, 2, "moss_mid"), (10, 13, 14, 13, "moss_deep")]:
        a.rect(x0, y0, x1, y1, c)
    # 主石（扁圆）
    a.ellipse(2, 2, 10, 9, "moss_deep")
    a.ellipse(3, 2, 9, 8, "slate_d")
    a.ellipse(3, 2, 8, 6, "slate")
    a.ellipse(4, 2, 7, 4, "stone_d")
    a.px(5, 3, "stone"); a.px(6, 3, "stone"); a.px(4, 4, "stone_d")
    a.hline(4, 8, 8, "slate_d"); a.px(8, 7, "night")
    a.line([(6, 4), (7, 5), (6, 6), (7, 7)], "slate_d")
    # 伴石（右下小石）
    a.ellipse(8, 7, 14, 12, "moss_deep")
    a.ellipse(9, 7, 13, 11, "slate")
    a.ellipse(9, 7, 12, 9, "stone_d")
    a.px(10, 8, "stone"); a.px(11, 8, "stone_d"); a.px(12, 10, "slate_d"); a.hline(10, 12, 11, "slate_d")
    # 小碎石
    for x, y, c in [(1, 13, "slate_d"), (2, 13, "slate"), (4, 14, "slate_d"), (13, 4, "slate_d"), (13, 5, "slate"), (14, 12, "slate_d"), (7, 12, "slate"), (8, 12, "slate_d")]:
        a.px(x, y, c)
    # 青苔与草簇
    for x, y, c in [(2, 3, "moss"), (2, 4, "moss_l"), (3, 9, "moss"), (9, 9, "moss_l"), (10, 12, "moss"), (14, 2, "moss_mid"), (14, 3, "moss")]:
        a.px(x, y, c)
    _soft_tuft(a, 13, 14, 2)
    _soft_tuft(a, 6, 14, 0)
    _soft_tuft(a, 3, 12, 1)
    return a


# --------------------------------------------------------------------------
# 5 古迹石板（古坛遗址铺地：青石回纹 + 一点残金）
# --------------------------------------------------------------------------
def draw_path_a() -> Art:
    a = _fill("stone_d")
    # 外框（左/上受光、右/下投影）
    a.hline(0, 15, 0, "stone")
    a.vline(0, 0, 15, "stone")
    a.hline(0, 15, 15, "slate_d")
    a.vline(15, 0, 15, "slate_d")
    # 内嵌面
    a.rect(2, 2, 13, 13, "slate_d")
    a.hline(2, 13, 2, "slate")
    a.vline(2, 2, 13, "slate")
    a.hline(2, 13, 13, "night")
    a.vline(13, 2, 13, "night")
    a.rect(3, 3, 12, 12, "slate")
    # 内芯回纹
    a.rect(5, 5, 10, 10, "slate_d")
    a.rect(6, 6, 9, 9, "slate")
    a.line([(8, 4), (11, 7), (11, 9), (8, 12), (4, 8), (4, 7), (8, 3)], "slate_d")
    a.line([(8, 4), (11, 7)], "stone_d")
    for x, y, c in [(8, 6, "stone_d"), (8, 7, "stone_d"), (7, 8, "stone_d"), (9, 8, "stone_d"),
                    (8, 9, "stone_d"), (7, 7, "slate"), (9, 9, "slate_d"), (6, 7, "stone_d"), (7, 5, "stone_d")]:
        a.px(x, y, c)
    # 中央一点老化金漆（唯一一点暖色）
    a.px(8, 8, "gold_d")
    a.px(8, 7, "amber")
    # 缺角/苔痕
    for x, y, c in [(1, 1, "stone_l"), (14, 1, "stone"), (2, 5, "moss"), (1, 11, "moss"), (2, 12, "moss_l"),
                    (11, 14, "moss"), (12, 14, "moss_l"), (14, 10, "slate_d"), (13, 11, "stone_d")]:
        a.px(x, y, c)
    return a


# --------------------------------------------------------------------------
# 6 崖顶
# --------------------------------------------------------------------------
def draw_cliff_top() -> Art:
    a = _fill("slate_d")
    grass_bottom = [5, 5, 5, 6, 6, 6, 5, 5, 4, 5, 5, 6, 6, 6, 5, 5]
    for x in range(16):
        g = grass_bottom[x]
        for y in range(0, g + 1):
            a.px(x, y, "moss_d")
        # 草皮柔和色斑
        if (x * 5 + g) % 6 == 0:
            a.px(x, 1 + (x * 3) % max(1, g - 1), "moss_mid")
        if (x * 3 + 1) % 7 == 0:
            a.px(x, g, "moss_mid")
        # 岩沿：亮面很克制
        top = g + 1
        a.px(x, top, "stone_l" if x in (2, 3, 8, 12) else ("stone" if x % 4 != 0 else "stone_d"))
        a.px(x, top + 1, "stone" if x % 5 == 1 else "stone_d")
        a.px(x, top + 2, "slate" if x % 4 != 0 else "stone_d")
        a.px(x, top + 3, "slate")
        # 短崖壁（底部几行）
        for y in range(top + 4, 16):
            if x in (0, 1, 7, 8, 9):
                c = "stone_d"
            elif x in (2, 3, 11, 12):
                c = "slate"
            else:
                c = "slate_d"
            if y >= 13:
                c = "slate_d" if x % 4 != 1 else "slate"
            if x == 14 and y >= top + 6:
                c = "night"
            a.px(x, y, c)
    # 岩沿裂纹
    for x, y, c in [(4, 8, "slate"), (4, 9, "night"), (5, 10, "slate_d"), (10, 8, "slate"), (10, 9, "night"),
                    (7, 7, "slate"), (13, 10, "slate_d"), (2, 11, "slate"), (8, 12, "night"), (11, 12, "slate_d")]:
        a.px(x, y, c)
    # 苔藓垂挂
    for x, y, c in [(1, 7, "moss"), (2, 8, "moss_l"), (5, 7, "moss"), (6, 8, "moss_l"), (9, 7, "moss"),
                    (10, 8, "moss_l"), (14, 8, "moss"), (14, 9, "moss_l")]:
        a.px(x, y, c)
    _soft_tuft(a, 3, 4, 0)
    _soft_tuft(a, 8, 3, 1)
    _soft_tuft(a, 12, 4, 2)
    _pebble(a, 5, 3, False)
    return a


# --------------------------------------------------------------------------
# 7-8 崖壁二变体（互为章法的天然石块崖面）
# --------------------------------------------------------------------------
def draw_cliff_wall_a() -> Art:
    a = _fill("slate_d")
    # 左上巨石
    a.poly([(0, 0), (8, 0), (10, 2), (10, 7), (8, 9), (0, 9)], "stone_d")
    a.line([(0, 0), (8, 0), (10, 2)], "stone")
    a.px(1, 1, "stone_l"); a.px(2, 1, "stone_l"); a.px(3, 1, "stone"); a.px(4, 1, "stone")
    a.poly([(6, 2), (8, 2), (9, 3), (9, 6), (7, 7), (5, 6), (4, 4)], "slate")
    a.poly([(6, 2), (8, 2), (9, 3), (8, 5), (6, 4)], "stone")
    a.px(7, 3, "stone_l"); a.px(5, 4, "stone_d"); a.px(6, 5, "slate_d")
    a.line([(0, 9), (8, 9), (10, 7)], "night")
    for x, y, c in [(1, 8, "slate"), (2, 8, "slate"), (3, 8, "slate_d"), (4, 8, "slate"), (5, 8, "slate_d")]:
        a.px(x, y, c)
    a.line([(3, 2), (4, 3), (4, 5), (5, 7)], "slate_d")
    a.px(2, 3, "stone"); a.px(3, 5, "stone_d")
    # 右上岩柱
    a.poly([(11, 0), (15, 0), (15, 7), (13, 8), (11, 6)], "slate")
    a.hline(11, 15, 0, "stone_d")
    a.vline(11, 0, 6, "stone_d")
    a.px(12, 1, "stone"); a.px(13, 1, "stone_d"); a.px(14, 3, "stone_d"); a.px(12, 4, "stone_d")
    a.line([(13, 2), (12, 3), (13, 4), (12, 6)], "slate_d")
    a.px(14, 6, "night"); a.px(14, 7, "night")
    # 左下石
    a.poly([(0, 11), (5, 11), (7, 13), (6, 15), (0, 15)], "stone_d")
    a.hline(0, 5, 11, "slate")
    a.px(1, 11, "stone"); a.px(2, 11, "stone"); a.px(3, 11, "stone_d")
    a.px(1, 13, "slate"); a.px(2, 13, "stone_d"); a.px(4, 14, "slate_d")
    a.hline(0, 5, 14, "slate_d"); a.px(6, 14, "night")
    # 右下主石
    a.poly([(7, 10), (12, 10), (15, 12), (15, 15), (6, 15), (5, 12)], "stone_d")
    a.line([(7, 10), (12, 10), (15, 12)], "stone")
    a.line([(7, 10), (5, 12), (6, 15)], "slate")
    a.poly([(10, 11), (13, 11), (14, 12), (14, 14), (10, 14), (8, 13), (8, 12)], "slate")
    a.poly([(10, 11), (12, 11), (13, 12), (12, 13), (9, 13), (9, 12)], "stone_d")
    a.px(11, 12, "stone_l"); a.px(12, 12, "stone")
    a.hline(7, 14, 15, "night")
    a.line([(9, 14), (10, 12), (11, 11)], "slate_d")
    a.px(8, 14, "night")
    # 缝隙阴影与垂苔
    for x, y, c in [(9, 8, "night"), (10, 8, "night"), (9, 9, "slate_d"), (10, 9, "night"), (9, 10, "slate_d"),
                    (0, 10, "moss"), (1, 10, "moss_l"), (5, 10, "moss"), (10, 9, "moss"), (11, 9, "moss_l"),
                    (13, 8, "moss"), (14, 9, "moss_l"), (6, 14, "moss_d")]:
        a.px(x, y, c)
    return a


def draw_cliff_wall_b() -> Art:
    a = _fill("slate_d")
    # 左上石
    a.poly([(0, 0), (5, 0), (6, 2), (6, 8), (4, 10), (0, 10)], "stone_d")
    a.line([(0, 0), (5, 0), (6, 2)], "stone")
    a.px(1, 1, "stone_l"); a.px(2, 1, "stone_l"); a.px(3, 1, "stone")
    a.poly([(0, 4), (3, 3), (5, 4), (5, 7), (3, 8), (0, 8)], "slate")
    a.px(1, 4, "stone"); a.px(2, 4, "stone_d"); a.px(1, 6, "stone_d"); a.px(4, 5, "stone_d")
    a.line([(0, 10), (4, 10), (6, 8)], "night")
    a.line([(2, 1), (3, 3), (2, 5), (3, 7)], "slate_d")
    a.px(1, 8, "slate_d"); a.px(5, 8, "slate_d")
    # 右上主巨石
    a.poly([(7, 1), (13, 0), (15, 2), (15, 12), (12, 14), (8, 13), (6, 10), (7, 5)], "stone_d")
    a.line([(7, 1), (13, 0), (15, 2)], "stone")
    a.px(8, 1, "stone_l"); a.px(9, 1, "stone"); a.px(11, 1, "stone")
    a.poly([(11, 2), (14, 2), (14, 6), (12, 8), (10, 6), (9, 4)], "slate")
    a.hline(11, 14, 2, "stone_d")
    a.px(12, 3, "stone"); a.px(10, 3, "stone_d"); a.px(13, 4, "stone_d"); a.px(12, 6, "slate_d")
    a.poly([(12, 8), (15, 7), (15, 12), (12, 14), (10, 12)], "slate")
    a.px(13, 9, "stone_d"); a.px(13, 10, "stone_d"); a.px(14, 11, "slate_d")
    # 主裂缝（斜向）
    a.line([(9, 1), (10, 3), (9, 5), (10, 7), (9, 9), (11, 11), (10, 13)], "slate")
    a.px(10, 4, "night"); a.px(9, 6, "stone"); a.px(10, 8, "night"); a.px(11, 12, "stone")
    a.vline(15, 2, 12, "stone_d")
    # 左下石块
    a.poly([(0, 12), (4, 12), (6, 14), (5, 15), (0, 15)], "slate")
    a.hline(0, 4, 12, "stone_d")
    a.px(1, 12, "stone"); a.px(2, 13, "stone_d"); a.px(4, 14, "slate_d"); a.px(3, 14, "slate")
    a.poly([(6, 14), (9, 13), (10, 15), (6, 15)], "slate")
    a.px(7, 14, "stone_d"); a.px(8, 15, "night")
    # 缝隙与垂苔
    for x, y, c in [(5, 1, "moss"), (5, 2, "moss_l"), (6, 3, "moss"), (6, 10, "night"), (7, 11, "night"),
                    (11, 12, "moss"), (12, 13, "moss_l"), (13, 14, "moss"), (0, 11, "moss"), (1, 11, "moss_l"),
                    (14, 13, "moss"), (15, 13, "moss_l")]:
        a.px(x, y, c)
    return a


# --------------------------------------------------------------------------
# 9 崖脚（墙根阴影 + 落石 + 柔和过渡到苔甸）
# --------------------------------------------------------------------------
def draw_cliff_base() -> Art:
    a = _fill("moss_d")
    # 墙根延续（低对比，仅约 4px）
    for x in range(16):
        a.px(x, 0, "stone_d" if x % 5 in (1, 2) else "slate")
        a.px(x, 1, "slate_d")
        a.px(x, 2, "night")
        a.px(x, 3, "deep")
    # 不规则投影拖尾
    for x in range(16):
        if x % 3 == 0:
            a.px(x, 4, "moss_deep")
        if x % 5 == 1:
            a.px(x, 5, "moss_deep")
        if x in (2, 7, 12):
            a.px(x, 4, "night")
            a.px(x + 1, 4, "night")
    # 落石 1（左）
    a.ellipse(0, 7, 6, 12, "moss_deep")
    a.ellipse(1, 7, 6, 11, "stone_d")
    a.ellipse(1, 7, 5, 10, "stone_d")
    a.px(2, 8, "stone"); a.px(3, 8, "stone_l"); a.px(4, 8, "stone")
    a.px(2, 10, "slate"); a.px(3, 10, "slate"); a.px(4, 10, "slate_d"); a.px(5, 9, "slate")
    a.hline(1, 5, 11, "slate_d"); a.px(2, 12, "night"); a.px(3, 12, "moss_deep")
    # 落石 2（中）
    a.ellipse(7, 8, 11, 12, "moss_deep")
    a.ellipse(8, 8, 11, 11, "slate")
    a.hline(9, 10, 8, "stone_d"); a.px(8, 9, "stone_d"); a.px(9, 9, "stone")
    a.hline(9, 11, 11, "slate_d"); a.px(10, 10, "slate_d"); a.px(8, 12, "moss_deep")
    # 落石 3（右）
    a.ellipse(12, 7, 17, 12, "moss_deep")
    a.ellipse(12, 8, 16, 12, "stone_d")
    a.hline(13, 15, 8, "slate")
    a.px(13, 9, "stone"); a.px(14, 9, "stone_l"); a.px(15, 9, "stone")
    a.px(13, 11, "slate"); a.px(14, 11, "slate_d"); a.px(15, 11, "slate_d"); a.hline(12, 15, 12, "moss_deep")
    # 石脚苔藓与碎石
    for x, y, c in [(1, 12, "moss"), (2, 13, "moss_l"), (5, 11, "moss"), (7, 12, "moss"), (8, 13, "moss_l"),
                    (11, 12, "moss"), (12, 13, "moss_l"), (15, 13, "moss"), (6, 12, "moss_deep"), (10, 13, "moss_deep")]:
        a.px(x, y, c)
    _soft_tuft(a, 4, 14, 0)
    _soft_tuft(a, 9, 15, 1)
    _soft_tuft(a, 13, 14, 2)
    _pebble(a, 5, 13, False)
    _pebble(a, 11, 14, True)
    for x, y, c in [(0, 15, "moss_mid"), (1, 15, "slate_d"), (6, 15, "moss_mid"), (8, 14, "moss_mid"), (14, 15, "moss_mid"), (15, 14, "slate_d")]:
        a.px(x, y, c)
    return a


# --------------------------------------------------------------------------
# 10-11 水面二变体（深青蓝静水，波纹克制，无重复条纹感）
# --------------------------------------------------------------------------
def draw_water_a() -> Art:
    a = _fill("blue_d")
    # 深水很安静：不加成片暗块，只留低对比的蓝斑
    for x, y in [(1, 1), (2, 1), (6, 4), (7, 4), (12, 2), (13, 2), (3, 9), (4, 9),
                 (9, 12), (10, 12), (14, 14)]:
        a.px(x, y, "blue")
    # 稀疏短波纹 + 微光；一块水面最多 4 个亮点
    a.hline(2, 3, 4, "blue"); a.px(3, 4, "teal")
    a.hline(9, 11, 8, "blue"); a.px(10, 8, "teal"); a.px(11, 8, "teal_l")
    a.hline(5, 6, 12, "blue"); a.px(6, 12, "teal")
    a.hline(12, 13, 13, "blue"); a.px(12, 13, "teal_l")
    # 波光下方 1px 暗影（不是成片矩形）
    for x, y in [(3, 5), (10, 9), (6, 13), (12, 14)]:
        a.px(x, y, "night")
    for x, y, c in [(7, 2, "teal"), (1, 10, "teal"), (14, 6, "teal_l"), (8, 14, "teal")]:
        a.px(x, y, c)
    return a


def draw_water_b() -> Art:
    a = _fill("blue_d")
    # 低对比蓝斑（比底色亮一档，不用深色矩形）
    for x, y in [(2, 2), (3, 2), (10, 4), (11, 4), (6, 9), (7, 9), (13, 10), (1, 13)]:
        a.px(x, y, "blue")
    # 两圈小涟漪（每块只一圈半）+ 三条短波纹
    a.arc_px(4, 5, 2.6, 190, 330, "blue", 1.0)
    a.px(2, 5, "teal"); a.px(3, 5, "teal_l")
    a.arc_px(11, 12, 2.2, 180, 320, "blue", 1.0)
    a.px(9, 11, "teal"); a.px(10, 11, "teal_l")
    a.hline(12, 14, 3, "blue"); a.px(13, 3, "teal")
    a.hline(1, 3, 10, "blue"); a.px(2, 10, "teal")
    # 纹下暗影
    for x, y in [(4, 7), (10, 13), (2, 11), (13, 4)]:
        a.px(x, y, "night")
    for x, y, c in [(7, 3, "teal"), (14, 8, "teal"), (1, 14, "teal_l")]:
        a.px(x, y, c)
    return a


# --------------------------------------------------------------------------
# 12-15 岸线四件（上/下/左/右；右为左镜像）
# --------------------------------------------------------------------------
def draw_shore_top() -> Art:
    """上：上半是苔甸与石岸，下半渐入浅水与静水。"""
    a = _fill("blue_d")
    # 水下柔软暗斑与稀疏水纹
    a.hline(2, 7, 14, "night"); a.hline(10, 13, 14, "blue"); a.px(11, 14, "teal")
    a.hline(9, 12, 13, "night"); a.px(3, 13, "teal")
    a.px(6, 14, "teal_l"); a.px(13, 15, "teal")
    land = [4, 4, 4, 5, 5, 5, 4, 4, 4, 4, 4, 5, 5, 5, 4, 4]  # 草皮最下一行 y
    for x in range(16):
        h = land[x]
        for y in range(0, h + 1):
            a.px(x, y, "moss_d")
        if (x * 5 + h) % 6 == 0:
            a.px(x, 1 + (x * 3) % max(1, h - 1), "moss_mid")
        if x in (2, 5, 11):
            a.px(x, h, "moss_mid")
        # 石岸：受光顶面很少、主体 stone_d、下缘 slate_d
        a.px(x, h + 1, "stone" if x % 4 in (1, 2) else "stone_d")
        a.px(x, h + 2, "stone_d" if x % 5 != 0 else "stone")
        a.px(x, h + 3, "slate" if x % 6 == 2 else "slate_d")
        if x in (2, 3, 10, 11):
            a.px(x, h + 1, "stone_l")
        # 浅水带：teal 细线 + 两点微光
        a.px(x, h + 4, "teal" if x % 4 != 0 else "blue")
        if x in (3, 4, 9, 12, 13):
            a.px(x, h + 4, "blue")
        if x in (5, 11):
            a.px(x, h + 4, "teal_l")
    # 浅水之下的次级暗线，使岸线自然
    for x in (2, 3, 4, 7, 12, 13):
        a.px(x, land[x] + 5, "blue")
    # 草皮点缀（低对比）
    _soft_tuft(a, 2, 3, 0)
    _soft_tuft(a, 8, 3, 1)
    _soft_tuft(a, 13, 3, 2)
    _pebble(a, 6, 3, False)
    _pebble(a, 10, 4, True)
    # 垂苔
    for x, y, c in [(1, 6, "moss"), (2, 7, "moss_l"), (7, 7, "moss"), (8, 8, "moss_l"),
                    (12, 6, "moss"), (13, 7, "moss"), (4, 8, "moss"), (14, 7, "moss_l")]:
        a.px(x, y, c)
    return a


def draw_shore_bottom() -> Art:
    """下：上半是静水渐变浅水，下半是石岸与苔甸。"""
    a = _fill("moss_d")
    land = [9, 9, 9, 10, 10, 10, 10, 9, 9, 9, 9, 10, 10, 10, 9, 9]
    # 远水暗斑与稀疏波纹（只画在对应水域，避免盖到石岸）
    for x0, y0, x1, y1, c in [(0, 0, 3, 0, "night"), (8, 1, 11, 1, "night")]:
        a.rect(x0, y0, x1, y1, c)
    a.hline(4, 6, 2, "blue"); a.px(5, 2, "teal")
    a.hline(10, 12, 3, "blue"); a.px(11, 3, "teal")
    a.px(7, 1, "teal_l"); a.px(1, 3, "teal")
    for x in range(16):
        l = land[x]
        # 上方深水
        for y in range(0, l - 2):
            a.px(x, y, "blue_d")
        # 远水暗斑/水纹重新局部叠加
        if x in (0, 1, 2, 3) and l >= 9:
            a.px(x, 0, "night"); a.px(x, 1, "night")
        if x in (8, 9, 10, 11) and l >= 9:
            a.px(x, 1, "night") if x not in (4, 5, 6, 7, 12, 13, 14, 15) else None
        if x in (4, 5, 6) and l >= 9:
            a.px(x, 2, "blue") if x == 5 else None
        if x in (10, 11, 12) and l >= 9:
            a.px(x, 3, "blue") if x == 11 else None
        # 浅水线
        a.px(x, l - 2, "blue" if x % 3 == 1 else "teal")
        if x in (3, 4, 9, 10, 13):
            a.px(x, l - 2, "blue")
        if x in (5, 11):
            a.px(x, l - 2, "teal_l")
        # 浅水下方暗线
        if x in (1, 2, 6, 7, 12):
            if l - 1 >= 1:
                a.px(x, l - 1, "blue") if False else None
        # 石岸
        a.px(x, l - 1, "stone" if x % 4 in (1, 2) else "stone_d")
        a.px(x, l, "stone_d" if x % 5 != 0 else "stone")
        a.px(x, l + 1, "slate_d")
        if x in (2, 3, 9, 10):
            a.px(x, l - 1, "stone_l")
        # 草皮柔和色斑
        if l + 2 <= 15 and (x * 3 + l) % 6 == 0:
            a.px(x, l + 2, "moss_mid")
        if l + 3 <= 15 and x in (3, 8, 13):
            a.px(x, l + 3, "moss_mid")
    # 让水纹按原位置显示（水面静态细节）
    for x, y, c in [(5, 2, "teal"), (11, 3, "teal"), (1, 1, "teal"), (7, 1, "teal_l"), (2, 4, "teal_l"), (12, 5, "teal_l"), (13, 6, "teal"), (0, 2, "teal_l"), (9, 5, "teal_l"), (3, 6, "teal"), (5, 7, "teal_l")]:
        if y < land[x] - 2:
            a.px(x, y, c)
    for x in (8, 9, 10, 11):
        if land[x] - 2 > 1:
            a.px(x, 1, "night")
    # 草簇与石子
    _soft_tuft(a, 3, 14, 1)
    _soft_tuft(a, 9, 15, 0)
    _soft_tuft(a, 13, 14, 2)
    _pebble(a, 6, 13, True)
    _pebble(a, 11, 14, False)
    # 岸石垂苔
    for x, y, c in [(1, 7, "moss"), (2, 8, "moss"), (2, 9, "moss_l"), (7, 7, "moss"), (8, 8, "moss_l"),
                    (12, 7, "moss"), (13, 8, "moss"), (5, 8, "moss"), (14, 8, "moss_l")]:
        if 0 <= y <= 15:
            a.px(x, y, c)
    return a


def draw_shore_left() -> Art:
    """左岸：左侧是苔甸，右侧是石岸与静水。"""
    a = _fill("blue_d")
    bank = [8, 8, 8, 7, 7, 7, 8, 8, 8, 8, 8, 7, 7, 7, 8, 8]
    for y in range(16):
        xb = bank[y]
        # 左侧草地
        a.rect(0, y, xb - 3, y, "moss_d")
        if (y * 5 + xb) % 6 == 0:
            a.px(1 + (y * 3) % 3, y, "moss_mid")
        if y in (2, 9, 13):
            a.px(2, y, "moss_mid")
        # 岩岸带：三列、亮面克制（一块岸只点 2 个 stone_l）
        a.px(xb - 2, y, "stone" if y % 5 in (1, 2) else "stone_d")
        a.px(xb - 1, y, "stone_d" if y % 4 != 0 else "slate")
        a.px(xb, y, "slate")
        if y in (2, 9):
            a.px(xb - 2, y, "stone_l")
        # 贴水暗边 + 稀疏浅水反光（不逐行发亮，避免竖向拉链点阵）
        a.px(xb + 1, y, "blue" if y in (4, 6, 11, 14) else "deep")
        # 稀疏短水纹（水面的主要细节留给水图块）
        if y in (3, 8, 12):
            sx = xb + 4
            if sx <= 12:
                a.hline(sx, sx + 2, y, "blue")
                a.px(sx + 1, y, "teal")
                if y == 8:
                    a.px(sx + 2, y, "teal_l")
        if y in (1, 6, 13):
            a.px(14, y, "blue")
            if y == 6:
                a.px(15, y, "teal")
        if y in (5, 10):
            a.px(13, y, "teal")
            a.px(14, y, "night")
        if y == 9:
            a.px(15, y, "teal_l")
    # 草地低对比点缀
    _soft_tuft(a, 2, 4, 0)
    _soft_tuft(a, 2, 12, 2)
    _pebble(a, 1, 7, True)
    _pebble(a, 3, 9, False)
    # 岸苔：一格里只留 1 个 moss_l 高光
    for y, c in [(1, "moss"), (2, "moss_l"), (8, "moss"), (9, "moss"), (14, "moss")]:
        xb = bank[y]
        a.px(xb - 2, y, c)
        if y in (8, 14):
            a.px(xb - 3, y, "moss")
    return a


def draw_shore_right() -> Art:
    return _mirror_x(draw_shore_left())


# 图集顺序：行优先，8 列 × 2 行 = 128×32
TILES = [
    ("meadow_a", draw_meadow_a, "meadow"),
    ("meadow_b", draw_meadow_b, "meadow"),
    ("meadow_c", draw_meadow_c, "meadow"),
    ("rocky_a", draw_rocky_a, "rocky"),
    ("rocky_b", draw_rocky_b, "rocky"),
    ("path_a", draw_path_a, "path"),
    ("cliff_top", draw_cliff_top, "cliff"),
    ("cliff_wall_a", draw_cliff_wall_a, "cliff"),
    ("cliff_wall_b", draw_cliff_wall_b, "cliff"),
    ("cliff_base", draw_cliff_base, "cliff"),
    ("water_a", draw_water_a, "water"),
    ("water_b", draw_water_b, "water"),
    ("shore_top", draw_shore_top, "shore"),
    ("shore_bottom", draw_shore_bottom, "shore"),
    ("shore_left", draw_shore_left, "shore"),
    ("shore_right", draw_shore_right, "shore"),
]

DRAWERS = {name: fn for name, fn, _ in TILES}
