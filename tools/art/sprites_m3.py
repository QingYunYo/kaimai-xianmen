"""M3-alpha 专用美术：四枚物品图标 + 两方野生药圃。

全部为本仓库内原创程序像素画：只使用 pixel_kit 的 54 色固定调色板与二值透明，
不读取外部图片。既有 r10 绘制器不受本模块影响；这里只定义新的资产。
"""
from __future__ import annotations

import math

from pixel_kit import Art

ICON = 16


def _put(a: Art, cmap_: dict[str, str], spans: list[tuple[int, int, str]]) -> Art:
    """按 (y, x, 颜色串) 落笔；空格只分隔色码，点号留给底色透明。"""
    for y, x, cells in spans:
        raw = cells.replace(" ", "")
        for i, ch in enumerate(raw):
            if ch != ".":
                a.px(x + i, y, cmap_[ch])
    return a


# --------------------------------------------------------------------------
# 物品 1/4 · 培元丹：温润青玉丹丸，青玉渐变 + 鎏金月牙托，顶光一点凝白。
# --------------------------------------------------------------------------
def draw_peiyuan_dan() -> Art:
    palette = {
        "w": "white", "i": "ice", "f": "foam", "l": "teal_l", "t": "teal", "j": "jade", "d": "jade_d",
        "G": "gold_l", "A": "amber", "O": "gold", "D": "gold_d",
    }
    a = Art(ICON, ICON)
    _put(a, palette, [
        (2, 5, "l f i i f l"),
        (3, 3, "l f i f f l l t t j"),
        (4, 2, "l f i f f l l l t t j j"),
        (5, 2, "f i f f l l l l t t j j"),
        (6, 2, "f i f l l l l t t t j j"),
        (7, 2, "f f i l l l l t t t j j"),
        (8, 2, "f f l l l l t t t j j d"),
        (9, 2, "f l l l l t t t j j d d"),
        (10, 2, "l l l l t t t j j d d d"),
        (11, 2, "l l l t t t j j d d d d"),
        (12, 3, "l l t t j j d d d d"),
        (13, 5, "l t t j d d"),
    ])
    # 鎏金月牙自右下环抱玉丹：外沿迎光、内沿沉入古金，两端收成尖梢。
    for y in range(ICON):
        for x in range(ICON):
            if not a.opaque(x, y):
                continue
            dx, dy = x - 7.5, y - 7.5
            r = math.hypot(dx, dy)
            deg = math.degrees(math.atan2(dy, dx))
            if r >= 5.05 and -18 <= deg <= 112:
                if r >= 5.9:
                    c = "G" if -18 <= deg <= 68 else "A"
                elif r >= 5.5:
                    c = "A" if deg <= 52 else "O"
                else:
                    c = "O" if deg <= 58 else "D"
                a.px(x, y, palette[c])
    a.outline("ink")
    for x, y, c in [(3, 1, "gold_l"), (13, 2, "ice"), (14, 7, "foam"), (1, 8, "gold_l"), (12, 14, "gold_l")]:
        if not a.opaque(x, y):
            a.px(x, y, c)
    return a


# --------------------------------------------------------------------------
# 物品 2/4 · 玄阴参：深靛冷紫的整条根身，参肩宽厚、向下轻轻弯出弧度，
# 渐收成单一根尾，下端不分叉；顶端舒开一大一小两片薄荷青灵叶，叶脉与露光取冷色。
# --------------------------------------------------------------------------
def _cold_leaf(base: tuple[float, float], tip: tuple[float, float], width: float) -> Art:
    """沿 base→tip 轴画一枚尖头薄叶：teal 叶脉、foam/cyan_l 受光、teal 背光。"""
    leaf = Art(ICON, ICON)
    bx, by = base
    tx, ty = tip
    dx, dy = tx - bx, ty - by
    length = math.hypot(dx, dy)
    ux, uy = dx / length, dy / length
    px, py = -uy, ux
    for y in range(ICON):
        for x in range(ICON):
            rx, ry = x - bx, y - by
            u = rx * ux + ry * uy
            v = rx * px + ry * py
            if u < 0 or u > length:
                continue
            half = width * math.sin(math.pi * u / length) ** 0.72
            if abs(v) > half + 0.18:
                continue
            t = u / length
            lit = -(v * px + v * py)
            if abs(v) < 0.38 and 0.12 < t < 0.9:
                c = "teal_l" if t > 0.35 else "teal"
            elif lit > 0.15:
                c = "foam" if t < 0.45 else ("cyan_l" if t < 0.8 else "ice")
            elif lit < -0.35:
                c = "teal" if t < 0.6 else "teal_l"
            else:
                c = "teal_l" if t < 0.5 else "cyan"
            leaf.px(x, y, c)
    return leaf


def draw_xuanyin_shen() -> Art:
    pal = {"q": "plum", "r": "plum_l", "s": "lilac", "t": "lav_l", "p": "plum_d", "B": "blue_d"}
    root = Art(ICON, ICON)
    # 参身手排：左侧冷紫受露，右缘沉入深靛；亮脊随参身略向右下弯，根尾单一渐细。
    _put(root, pal, [
        (3, 6, "q t r q p"),
        (4, 5, "q r t r q p B"),
        (5, 5, "q r t s r q p"),
        (6, 4, "p q r s r r q B"),
        (7, 4, "p q r s r q p B"),
        (8, 4, "p q q r r q p B"),
        (9, 5, "q r t r q p B"),
        (10, 5, "p q r s r q p"),
        (11, 6, "p q r s r q B"),
        (12, 7, "p q r s r p"),
        (13, 8, "p q r s p"),
        (14, 10, "q r p"),
    ])
    root.outline("ink")
    leaves = Art(ICON, ICON)
    leaves.img.alpha_composite(_cold_leaf((6, 3), (1, 0), 1.65).img)
    leaves.img.alpha_composite(_cold_leaf((9, 3), (14, 1), 1.5).img)
    leaves.outline("ink")
    root.img.alpha_composite(leaves.img)
    for x, y, c in [(14, 6, "cyan_l"), (1, 7, "lav_l"), (15, 10, "cyan_l"), (0, 13, "lav_l")]:
        if not root.opaque(x, y):
            root.px(x, y, c)
    return root


# --------------------------------------------------------------------------
# 物品 3/4 · 紫霞芝：金边晕染的扇形云芝盖，层叠紫晕自柄根向外铺开；
# 灵芝短柄自盖底向右下弯曲，柄脚包一道古金。
# --------------------------------------------------------------------------
def draw_zixia_zhi() -> Art:
    a = Art(ICON, ICON)
    # 短柄藏在芝盖之后，自盖底探出并向右下回弯。
    stem = []
    for i in range(81):
        t = i / 80
        px = 9.6 + 2.0 * t * t + 1.1 * t
        py = 8.0 + (13.3 - 8.0) * t
        rad = 1.4 + 0.2 * t
        stem.append((px, py, rad, t))
    for y in range(ICON):
        for x in range(ICON):
            hit = None
            for px, py, rad, t in stem:
                if math.hypot(x - px, y - py) <= rad:
                    hit = (px, t)
            if hit is None:
                continue
            px, t = hit
            off = x - px
            if y >= 12.6 and x >= 10:
                c = "gold"
            elif y >= 12.6:
                c = "amber"
            elif off < -1.4 * 0.35:
                c = "lilac" if t < 0.55 else "plum_l"
            elif off < 1.4 * 0.3:
                c = "plum_l"
            else:
                c = "plum"
            a.px(x, y, c)
    # 扇形芝盖：以右下柄根为圆心，170°→356° 铺开，边缘随九瓣云褶起伏。
    hx, hy, radius = 8.0, 8.1, 7.38
    bands = [(0.16, "plum_d"), (0.30, "plum"), (0.43, "plum_l"), (0.54, "lilac"), (0.65, "plum_l"), (0.75, "lilac"), (0.82, "lav_l")]
    for y in range(ICON):
        for x in range(ICON):
            dx, dy = x - hx, y - hy
            d = math.hypot(dx, dy)
            deg = math.degrees(math.atan2(dy, dx)) % 360
            if deg < 170:
                deg += 360
            if not 170 <= deg <= 356:
                continue
            rim_r = radius * (1 + 0.055 * math.cos(9 * math.radians(deg - 170)))
            if d > rim_r:
                continue
            t = d / rim_r
            lit = -0.75 * math.cos(math.radians(deg)) - 0.55 * math.sin(math.radians(deg))
            if t > 0.885:
                c = "gold_l" if lit > 0.05 else ("amber" if lit > -0.45 else "gold")
            else:
                c = "plum_d"
                for lim, col in bands:
                    if t >= lim:
                        c = col
                if t > 0.885 - 0.055 and c in ("plum_l", "lilac"):
                    c = "lav_l" if lit > 0.45 else "lilac"
                if lit > 0.55 and c in ("plum_l", "plum", "lilac"):
                    c = {"plum": "plum_l", "plum_l": "lilac", "lilac": "lav_l"}[c]
            a.px(x, y, c)
    a.outline("ink")
    for x, y, c in [(1, 2, "lilac"), (14, 0, "white"), (1, 13, "lav_l")]:
        if not a.opaque(x, y):
            a.px(x, y, c)
    return a


# --------------------------------------------------------------------------
# 物品 4/4 · 凝金丹：八瓣火焰金芒托起白热金丹，白金为体、鎏金为芒。
# --------------------------------------------------------------------------
def draw_ningjin_dan() -> Art:
    # 日轮金核：白金丹珠居中，金芒自左上鎏亮、向右下渐沉，尖端溅出白星。
    a = Art(ICON, ICON)
    cx = cy = 7.5
    for y in range(ICON):
        for x in range(ICON):
            dx, dy = x - cx, y - cy
            r = math.hypot(dx, dy)
            th = math.atan2(dy, dx)
            c8 = math.cos(8 * th)
            lobe = max(0.0, c8)
            edge_r = 4.2 + 2.6 * lobe ** 1.6
            if r > edge_r + 0.15:
                continue
            light = -(dx + dy) / (2 * math.sqrt(max(r * r, 0.01)))
            if r <= 3.6:
                if r > 2.8:
                    c = "plaster_l" if light > -0.25 else "gold_l"
                elif r > 1.8:
                    c = "white" if light > -0.45 else "plaster_l"
                else:
                    c = "white"
            else:
                if c8 > 0.72:
                    c = "gold_l"
                elif c8 > 0.28:
                    c = "gold_l" if light > 0 else "amber"
                elif c8 > 0.02:
                    c = "amber" if light > -0.2 else "gold"
                else:
                    c = "gold" if light > -0.1 else "gold_d"
                if r / edge_r > 0.86 and c8 > 0.5 and light > -0.05:
                    c = "gold_l"
                if r / edge_r > 0.88 and light > 0.25 and c8 > 0.75:
                    c = "white"
            a.px(x, y, c)
    a.outline("ink")
    return a


ITEM_DRAWERS = {
    "peiyuan_dan": draw_peiyuan_dan,
    "xuanyin_shen": draw_xuanyin_shen,
    "zixia_zhi": draw_zixia_zhi,
    "ningjin_dan": draw_ningjin_dan,
}
