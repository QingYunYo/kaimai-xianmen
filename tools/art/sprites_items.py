"""物品与图标：7 张 16x16 RGBA（二值透明、无底色、无文字）。"""
from __future__ import annotations

from pixel_kit import Art

SIZE = 16


def _outlined(a: Art) -> Art:
    a.outline("ink")
    return a


def draw_qi() -> Art:
    """灵气：淡青灵雾团，一条向上卷起的尾焰 + 两粒灵尘。"""
    a = Art(SIZE, SIZE)
    # 尾焰（上卷）
    a.poly([(9, 8), (10, 5), (11, 3), (12, 1), (13, 1), (13, 3), (12, 5), (12, 7), (11, 9)], "teal_l")
    a.poly([(11, 4), (12, 2), (12, 3), (11, 6), (11, 8)], "foam")
    a.px(12, 2, "ice")
    # 雾团主体
    a.ellipse(2, 5, 12, 14, "teal_l")
    # 右下暗面（只作用在轮廓内，手绘月牙）
    for x, y in [(11, 10), (11, 11), (11, 12), (10, 12), (10, 13), (9, 13), (8, 13), (9, 12)]:
        a.px(x, y, "teal")
    for x, y in [(12, 11), (12, 12), (11, 13), (10, 13)]:
        a.px(x, y, "teal")
    # 亮面与旋涡
    a.ellipse(4, 7, 10, 12, "foam")
    a.ellipse(5, 7, 9, 10, "ice")
    for x, y in [(6, 8), (7, 7), (8, 8), (7, 9), (6, 10), (5, 10)]:
        a.px(x, y, "white")
    a.px(9, 11, "foam")
    a.px(8, 12, "foam")
    a.px(4, 11, "teal_l")
    _outlined(a)
    # 灵尘（轮廓后加，避免被描边放大成实心团）
    for x, y, c in [(2, 3, "cyan_l"), (3, 2, "foam"), (14, 8, "foam"), (13, 11, "cyan_l"), (2, 8, "cyan_l")]:
        a.px(x, y, c)
    return a


def draw_lingye() -> Art:
    """灵液：青蓝水滴，左侧受光、右下深影，旁边一粒小水珠。"""
    a = Art(SIZE, SIZE)
    # 主水滴轮廓
    a.poly([(8, 1), (9, 2), (11, 5), (12, 7), (13, 9), (13, 11), (12, 13), (10, 14), (6, 14), (4, 13), (3, 11), (3, 9), (4, 7), (6, 4), (7, 2)], "blue")
    # 右下暗面
    for y, xs in [(8, [12]), (9, [11, 12, 13]), (10, [11, 12, 13]), (11, [10, 11, 12, 13]), (12, [9, 10, 11, 12]), (13, [8, 9, 10, 11, 12])]:
        for x in xs:
            if a.opaque(x, y) and a.opaque(x, y - 1) and a.img.getpixel((x, y))[3] == 255:
                pass
    # 用安全裁剪的 polygon 覆盖暗面
    a.poly([(12, 8), (13, 9), (13, 11), (12, 13), (10, 14), (7, 14), (10, 12), (11, 10)], "blue_d")
    # 左侧亮面
    a.poly([(7, 3), (6, 5), (4, 8), (4, 11), (6, 10), (8, 7), (8, 4)], "cyan")
    a.poly([(7, 4), (6, 6), (5, 9), (5, 10), (7, 8), (7, 5)], "cyan_l")
    # 高光
    for x, y in [(6, 6), (6, 7), (5, 9), (5, 10), (6, 10), (7, 6)]:
        a.px(x, y, "ice")
    a.px(6, 6, "white")
    a.px(6, 7, "white")
    a.px(9, 11, "blue")
    # 小水珠
    a.ellipse(12, 11, 14, 14, "cyan")
    a.px(13, 12, "ice")
    _outlined(a)
    # 极小灵光点（轮廓之外）
    a.px(2, 7, "cyan_l")
    a.px(1, 10, "foam")
    return a


def draw_qingya_cao() -> Art:
    """青芽草：沿用旧灵草素材，三片灵叶托一枚青芽。"""
    a = Art(SIZE, SIZE)
    # 根须/底部阴影
    for x, y in [(5, 13), (6, 13), (7, 12), (8, 12), (9, 13), (10, 13), (6, 14), (9, 14)]:
        a.px(x, y, "leaf_d")
    # 茎
    a.vline(8, 6, 13, "leaf_l")
    a.px(7, 11, "leaf")
    a.px(8, 9, "lime")
    # 左大叶
    a.poly([(8, 10), (5, 10), (2, 9), (1, 6), (3, 6), (6, 8), (8, 9)], "leaf")
    a.poly([(7, 10), (4, 9), (2, 7), (2, 6), (4, 7), (6, 8), (8, 9)], "leaf_l")
    a.poly([(6, 9), (4, 8), (3, 7), (5, 8), (7, 9)], "lime")
    a.px(3, 7, "lime_l")
    # 右大叶
    a.poly([(8, 10), (11, 10), (14, 9), (15, 7), (13, 7), (10, 8), (8, 9)], "leaf")
    a.poly([(8, 9), (11, 8), (13, 7), (14, 8), (12, 9), (10, 10), (8, 10)], "leaf_l")
    a.poly([(9, 9), (11, 9), (13, 8), (12, 9), (10, 10)], "leaf")
    a.px(13, 8, "lime")
    # 中央花苞（从小到大的三簇）
    a.poly([(8, 1), (10, 3), (11, 5), (10, 7), (8, 8), (6, 7), (5, 5), (6, 3)], "lime")
    a.poly([(8, 1), (9, 3), (7, 3), (6, 5), (6, 3)], "lime_l")
    a.poly([(9, 3), (11, 5), (10, 7), (9, 6), (10, 5)], "leaf_l")
    a.px(8, 2, "lime_l")
    a.px(7, 3, "lime_l")
    a.px(8, 4, "gold_l")
    a.px(8, 5, "gold_l")
    a.px(8, 6, "lime_l")
    a.px(10, 6, "leaf_d")
    a.px(6, 6, "leaf_d")
    _outlined(a)
    # 灵光微粒
    for x, y, c in [(12, 3, "lime_l"), (14, 5, "lime"), (2, 3, "lime_l"), (4, 1, "leaf_l")]:
        a.px(x, y, c)
    return a


def draw_chiyang_hua() -> Art:
    """赤阳花：五瓣朱红花瓣围一团丹金花心，是筑基丹的阳属引药。"""
    a = Art(SIZE, SIZE)
    petals = [
        ("top", 7.5, 3.2, 2.6),
        ("left", 3.2, 6.0, 2.5),
        ("right", 11.8, 6.0, 2.5),
        ("lower_left", 4.1, 11.0, 2.5),
        ("lower_right", 10.9, 11.0, 2.5),
    ]
    for y in range(1, 15):
        for x in range(1, 15):
            petal = None
            for name, cx, cy, radius in petals:
                if (x - cx) ** 2 + (y - cy) ** 2 <= radius * radius:
                    petal = name
                    break
            if petal == "top":
                color = "peach" if (x, y) in {(7, 1), (6, 2), (7, 2)} else ("red" if y >= 4 and x >= 8 else "red_l")
            elif petal == "left":
                color = "peach" if (x, y) in {(2, 5), (3, 5)} else ("red" if y >= 7 else "red_l")
            elif petal == "right":
                color = "peach" if (x, y) in {(11, 5), (12, 5)} else ("red" if y >= 7 or x >= 13 else "red_l")
            elif petal == "lower_left":
                color = "peach" if (x, y) in {(3, 10), (4, 10)} else ("red" if y >= 12 or x <= 2 else "red_l")
            elif petal == "lower_right":
                color = "peach" if (x, y) in {(10, 10), (11, 10)} else ("red" if y >= 12 or x >= 12 else "red_l")
            elif (x - 7.5) ** 2 + (y - 7.5) ** 2 <= 4.0:
                color = "gold_l" if x in (7, 8) and y in (7, 8) else "amber"
            else:
                continue
            a.px(x, y, color)
    # 花心一点高光，让核心像将燃未燃的赤金。
    a.px(7, 7, "white")
    a.px(10, 11, "red_d")
    a.px(4, 11, "red_d")
    _outlined(a)
    # 轮廓外的两点丹霞火星，不参与实体碰撞或图标占位。
    for x, y, color in [(2, 2, "gold_l"), (13, 2, "amber"), (2, 13, "amber"), (14, 11, "gold_l")]:
        a.px(x, y, color)
    return a


def draw_juqi_dan() -> Art:
    """聚气丹：暖金圆丹，内嵌回旋丹纹，左上一撮丹粉高光。"""
    a = Art(SIZE, SIZE)
    a.ellipse(1, 2, 14, 15, "amber")
    # 右下暗面（月牙覆盖）
    a.poly([(10, 4), (13, 7), (14, 9), (13, 12), (11, 14), (7, 15), (9, 13), (11, 11), (12, 9), (11, 6)], "gold")
    a.poly([(12, 8), (14, 9), (13, 12), (11, 14), (7, 15), (10, 13), (12, 11)], "gold_d")
    # 亮面
    a.ellipse(3, 3, 9, 9, "gold_l")
    a.ellipse(4, 4, 7, 7, "amber")
    for x, y in [(4, 5), (5, 4), (6, 5), (5, 6), (4, 6)]:
        a.px(x, y, "gold_l")
    for x, y in [(4, 5), (5, 4)]:
        a.px(x, y, "white")
    # 回旋丹纹：从中心向外的小螺旋
    for x, y in [(8, 8), (9, 8), (10, 9), (10, 10), (9, 11), (8, 11), (7, 10), (7, 9), (6, 8), (6, 7), (7, 6), (8, 6), (9, 6)]:
        a.px(x, y, "gold_d")
    for x, y in [(8, 8), (9, 9), (8, 10), (7, 9)]:
        a.px(x, y, "gold_l")
    a.px(10, 6, "white")
    a.px(11, 5, "gold_l")
    _outlined(a)
    # 丹晕微粒
    for x, y, c in [(1, 1, "gold_l"), (2, 0, "amber"), (14, 4, "gold_l"), (14, 11, "amber"), (13, 14, "gold_d"), (0, 7, "gold_l")]:
        a.px(x, y, c)
    return a


def draw_lingshi() -> Art:
    """灵石：四角对齐的琥珀菱形切面宝石，左上高光、下缘暖暗面。"""
    a = Art(SIZE, SIZE)
    # 每行从最宽处向上下尖端收束；crown 亮、pavilion 深，外轮廓由描边统一补墨线。
    rows = {
        1: "wl",
        2: "lwla",
        3: "llwlag",
        4: "llllaagg",
        5: "lllllaaaag",
        6: "llllllaaaaag",
        7: "llllllllaaaaag",
        8: "laaaaalagggggd",
        9: "laaaalgggggd",
        10: "laaalggggd",
        11: "laalgggd",
        12: "lalggd",
        13: "algd",
        14: "ag",
    }
    colors = {"w": "white", "l": "gold_l", "a": "amber", "g": "gold", "d": "gold_d"}
    for y, colors_row in rows.items():
        x0 = (SIZE - len(colors_row)) // 2
        for i, ch in enumerate(colors_row):
            a.px(x0 + i, y, colors[ch])
    _outlined(a)
    # 两点晶尘留在轮廓外，不改变菱形主体。
    for x, y, c in [(2, 2, "gold_l"), (13, 12, "amber")]:
        a.px(x, y, c)
    return a


def draw_zhuji_dan() -> Art:
    """筑基丹：朱砂丹丸，金环封纹 + 顶部三瓣丹焰，比聚气丹更浓烈。"""
    a = Art(SIZE, SIZE)
    # 丹丸主体
    a.ellipse(1, 2, 14, 15, "red_l")
    # 右下暗面
    a.poly([(10, 4), (13, 6), (14, 9), (13, 12), (11, 14), (8, 15), (10, 13), (12, 11), (12, 8), (11, 6)], "red")
    a.poly([(12, 9), (14, 9), (13, 12), (11, 14), (8, 15), (10, 13), (12, 11)], "red_d")
    # 左上亮面
    a.ellipse(3, 4, 9, 9, "red_l")
    a.ellipse(4, 5, 8, 8, "red_l")
    for x, y in [(4, 7), (5, 6), (6, 6), (5, 8), (6, 9), (7, 8)]:
        a.px(x, y, "peach")
    for x, y in [(4, 6), (5, 5), (6, 5)]:
        a.px(x, y, "gold_l")
    # 金环封纹
    a.ring(3, 4, 12, 13, "gold")
    a.ring(4, 5, 11, 12, "gold_d")
    # 下方金环的高光段
    for x, y in [(5, 12), (6, 13), (7, 13), (8, 13)]:
        a.px(x, y, "gold_l")
    # 中央丹焰/灵印
    for x, y in [(8, 7), (7, 8), (8, 8), (9, 8), (8, 9), (7, 9)]:
        a.px(x, y, "gold_l")
    a.px(8, 6, "gold_l")
    a.px(8, 7, "gold_l")
    a.px(8, 8, "white")
    a.px(9, 10, "red_d")
    _outlined(a)
    # 顶部三瓣丹焰（在轮廓外加，用暖金强调贵重）
    for x, y, c in [(8, 0, "gold_l"), (7, 1, "amber"), (9, 1, "gold"), (6, 2, "gold_l"), (10, 2, "amber"), (8, 1, "gold_l")]:
        a.px(x, y, c)
    for x, y, c in [(1, 4, "gold_l"), (0, 8, "amber"), (14, 5, "gold_l"), (15, 10, "amber"), (2, 14, "gold"), (13, 14, "gold_l")]:
        a.px(x, y, c)
    return a


DRAWERS = {
    "qi": draw_qi,
    "lingye": draw_lingye,
    "qingya_cao": draw_qingya_cao,
    "chiyang_hua": draw_chiyang_hua,
    "juqi_dan": draw_juqi_dan,
    "lingshi": draw_lingshi,
    "zhuji_dan": draw_zhuji_dan,
}
