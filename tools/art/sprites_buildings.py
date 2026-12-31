"""G1 原创像素建筑与灵渠（墨青灵脉风格）。

所有资产均为 3/4 斜俯视、二值透明、无抗锯齿；建筑与灵渠占位内不透明，
轮廓外保持 alpha=0，直接透出运行时地面。阴影烘焙在资产内部。
"""
from __future__ import annotations

from PIL import Image

from pixel_kit import Art
import sprites_gardens as SG

B_SIZE = (48, 56)
BUILDING_SIZE = (38, 48)
BELT_SIZE = (16, 16)


# --------------------------------------------------------------------------
# 通用构件
# --------------------------------------------------------------------------
def _shadow(a: Art, x0: int, x1: int, y0: int, y1: int) -> None:
    """烘焙投影：轮廓内深一档的暗色椭圆形落影。"""
    a.ellipse(x0, y0, x1, y1, "deep")
    ex0, ex1 = x0 + 4, x1 - 4
    ey0, ey1 = max(y0, y1 - 4), y1 - 2
    a.ellipse(ex0, ey0, ex1, ey1, "night")


def _stone_plinth(a: Art, cx: int = 24, y: int = 44, half: int = 21) -> None:
    """石质八角基座：顶面菱形 + 侧壁 + 底部收边，落在 y+11 以内。"""
    # 侧壁
    a.poly(
        [(cx - half, y), (cx + half, y), (cx + half, y + 3), (cx + 12, y + 10), (cx - 12, y + 10), (cx - half, y + 3)],
        "stone_d",
    )
    # 侧壁底部暗带
    a.poly([(cx - 11, y + 8), (cx + 11, y + 8), (cx + 10, y + 10), (cx - 10, y + 10)], "slate_d")
    # 顶面
    a.poly([(cx - half, y), (cx - 12, y - 6), (cx + 12, y - 6), (cx + half, y), (cx + 12, y + 6), (cx - 12, y + 6)], "stone")
    # 顶面内圈
    a.poly([(cx - half + 4, y), (cx - 10, y - 4), (cx + 10, y - 4), (cx + half - 4, y), (cx + 10, y + 4), (cx - 10, y + 4)], "stone_d")
    a.poly([(cx - half + 7, y), (cx - 9, y - 2), (cx + 9, y - 2), (cx + half - 7, y), (cx + 9, y + 2), (cx - 9, y + 2)], "slate_d")
    # 高光边与阴影边
    a.line([(cx - half + 1, y - 1), (cx - 12, y - 6), (cx + 9, y - 6)], "stone_l")
    a.line([(cx - 12, y + 6), (cx + 9, y + 7)], "slate")
    a.line([(cx + 13, y - 5), (cx + half - 1, y), (cx + 12, y + 5)], "stone_d")
    # 侧壁砖缝与铆钉
    for dx in (-14, -6, 7, 15):
        a.vline(cx + dx, y + 2, y + 6, "slate_d")
        a.px(cx + dx, y + 3, "stone")
    a.px(cx - 3, y + 8, "stone")
    a.px(cx + 3, y + 8, "stone")
    for dx in (-7, 0, 7):
        a.px(cx + dx, y + 5, "stone")
        a.px(cx + dx, y + 2, "stone_l")
    # 侧壁左右暗边
    a.vline(cx - half, y + 1, y + 3, "slate")
    a.vline(cx + half, y + 1, y + 3, "slate")
    a.line([(cx + half, y + 3), (cx + 12, y + 9)], "ink")
    a.line([(cx - half, y + 3), (cx - 12, y + 9)], "slate_d")


def _wood_plank_lines(a: Art, x0: int, x1: int, y0: int, y1: int, base: str = "wood", line_color: str = "brown") -> None:
    """木板底纹：横向色带 + 交错短竖缝。"""
    a.rect(x0, y0, x1, y1, base)
    for y in range(y0 + 3, y1 + 1, 4):
        a.hline(x0, x1, y, line_color)
        for x in range(x0 + 2 + ((y - y0) // 4 % 2) * 3, x1, 7):
            a.px(x, y - 1, line_color)
            a.px(x, y - 2, line_color)


def _stone_block(a: Art, x0: int, y0: int, x1: int, y1: int, base: str = "stone_d", light: str = "stone", dark: str = "slate_d") -> None:
    """简单的立体石块：正面 + 1px 受光顶边。"""
    a.rect(x0, y0, x1, y1, base)
    a.hline(x0, x1, y0, light)
    a.vline(x0, y0, y1, light)
    a.vline(x1, y0, y1, dark)
    a.hline(x0, x1, y1, dark)


def _jade_lantern(a: Art, x: int, y: int, awake: bool = True) -> None:
    """青玉灯：悬挂或立柱皆可用的小灯，x/y 为左上角。"""
    cap = "gold_l" if awake else "gold"
    body = "teal_l" if awake else "stone"
    glow = "ice" if awake else "stone_l"
    # 顶帽
    a.rect(x + 1, y, x + 3, y, cap)
    a.rect(x, y + 1, x + 4, y + 1, "gold_d")
    # 灯身
    a.rect(x + 1, y + 2, x + 3, y + 5, body)
    a.px(x + 2, y + 3, glow)
    a.px(x + 2, y + 4, glow if awake else body)
    a.px(x + 1, y + 3, "foam" if awake else body)
    # 底座与流苏
    a.rect(x, y + 6, x + 4, y + 6, "gold_d")
    a.px(x + 2, y + 7, "amber" if awake else "wood")


def _rune_diamond(a: Art, x: int, y: int, color: str, size: int = 1) -> None:
    """菱形符文点，size=1 时 3 像素高。"""
    if size <= 1:
        a.px(x, y - 2, color)
        a.px(x - 1, y - 1, color)
        a.px(x, y - 1, color)
        a.px(x + 1, y - 1, color)
        a.px(x - 2 if size > 1 else x - 1, y, color)
        a.px(x, y, "white")
        a.px(x + 1, y, color)
        a.px(x - 1, y + 1, color)
        a.px(x, y + 1, color)
        a.px(x + 1, y + 1, color)
        a.px(x, y + 2, color)


# --------------------------------------------------------------------------
# 1) 灵眼甲：古井井架 + 黄铜虹吸环，凝练灵气
# --------------------------------------------------------------------------
def draw_lingyan_a() -> Art:
    a = Art(*B_SIZE)
    _shadow(a, 2, 45, 48, 55)
    _stone_plinth(a, 24, 44, 21)

    # 井架柱体（石木混合）
    a.rect(18, 15, 29, 44, "jade_d")
    a.vline(18, 15, 44, "ink")
    a.vline(29, 15, 44, "ink")
    a.vline(19, 17, 43, "jade")
    a.vline(20, 20, 42, "teal")
    a.vline(27, 18, 43, "night")
    a.hline(19, 28, 39, "gold_d")
    a.hline(19, 28, 40, "gold")
    a.hline(19, 28, 27, "gold_d")
    a.hline(19, 28, 28, "gold")
    for y in (22, 31, 35):
        a.px(22, y, "teal_l")
        a.px(25, y, "teal_l")
        a.px(22, y + 1, "jade")
        a.px(25, y + 1, "jade")

    # 左侧导灵管：黄铜弯管从虹吸环接入井架底部
    pipe_pts = [(15, 16), (11, 19), (9, 23), (8, 29), (9, 35), (12, 40), (18, 42)]
    a.line(pipe_pts, "ink", 5)
    a.line(pipe_pts, "gold_d", 3)
    a.line([(13, 17), (10, 20), (8, 24), (7, 29), (8, 35), (11, 39), (17, 41)], "gold", 1)
    a.px(11, 20, "gold_l")
    a.px(9, 23, "gold_l")
    a.px(8, 26, "gold_l")
    a.px(8, 32, "amber")
    a.px(10, 37, "gold_l")
    for px_, py_ in [(12, 21), (10, 27), (10, 34), (14, 40)]:
        a.px(px_, py_, "gold_l")

    # 右侧灵压表盘与支架
    a.rect(29, 33, 35, 36, "gold_d")
    a.hline(30, 35, 33, "gold")
    a.hline(29, 36, 36, "ink")
    a.disc(38, 34, 5, "ink")
    a.disc(38, 34, 4, "gold_d")
    a.disc(38, 34, 3, "slate_d")
    a.px(38, 31, "ice")
    a.px(39, 34, "foam")
    a.px(36, 33, "gold_l")
    a.px(38, 34, "amber")
    a.px(40, 35, "foam")

    # 塔顶：墨青瓦檐 + 铜脊
    roof = [(12, 12), (17, 8), (21, 4), (24, 2), (27, 4), (31, 8), (36, 12), (31, 12), (27, 14), (24, 15), (21, 14), (17, 12)]
    a.poly(roof, "slate_d")
    a.poly([(13, 12), (17, 8), (21, 4), (24, 2), (24, 7), (20, 10), (17, 12)], "jade")
    a.poly([(24, 2), (27, 4), (31, 8), (36, 12), (31, 11), (27, 9), (24, 7)], "night")
    a.line([(12, 12), (17, 8), (21, 4), (24, 2)], "gold_l")
    a.line([(15, 11), (19, 7), (22, 4)], "amber")
    for i, x in enumerate(range(21, 28)):
        a.px(x, 13 - (i // 2), "teal_l" if i % 2 == 0 else "jade")
    a.hline(13, 35, 12, "ink")
    a.px(13, 12, "gold_l")
    a.px(35, 12, "gold_l")

    # 顶部灵珠与焰尖
    a.rect(23, 0, 25, 2, "gold_d")
    a.px(24, 0, "gold_l")
    a.px(23, 2, "amber")
    a.px(25, 2, "gold")
    # 悬浮灵珠（在塔尖上方，边缘留白）
    a.ellipse(21, 1, 27, 6, "teal")
    a.ellipse(22, 2, 26, 5, "teal_l")
    a.ellipse(23, 2, 25, 4, "foam")
    a.px(24, 3, "white")
    a.px(23, 2, "ice")

    # 黄铜虹吸环（横向大齿轮环）
    a.ellipse(8, 11, 40, 22, "ink")
    a.ellipse(9, 11, 39, 21, "gold_d")
    a.ellipse(11, 11, 37, 19, "gold")
    a.ellipse(14, 12, 34, 18, "amber")
    a.ellipse(18, 12, 30, 17, "jade_d")
    a.ellipse(20, 13, 28, 16, "night")
    a.px(24, 15, "foam")
    # 环齿
    for x in (9, 13, 18, 24, 30, 35, 39):
        a.px(x, 10, "gold_l" if x in (13, 24, 35) else "gold")
        a.px(x + 1, 10, "gold_d")
    for x in (11, 16, 24, 32, 37):
        a.px(x, 22, "gold_d")
        a.px(x + 1, 22, "amber")
    # 环上高光与符文铆钉
    a.line([(10, 15), (13, 12), (18, 11)], "gold_l")
    a.line([(30, 11), (35, 12), (38, 15)], "amber")
    for x in (12, 17, 23, 29, 36):
        a.px(x, 14, "ice")
        a.px(x + 1, 15, "teal_l")
    a.hline(13, 35, 20, "gold_l")
    a.hline(15, 21, 21, "amber")
    a.hline(27, 33, 21, "gold_d")
    a.px(9, 16, "gold_l")
    a.px(39, 16, "gold_l")

    # 井口：前方聚灵水池
    a.ellipse(16, 42, 32, 50, "ink")
    a.ellipse(17, 42, 31, 49, "teal")
    a.ellipse(19, 43, 29, 48, "jade_d")
    a.ellipse(21, 44, 27, 47, "teal_l")
    a.px(23, 45, "foam")
    a.px(25, 46, "foam")
    a.px(24, 44, "ice")
    a.arc_px(24, 45, 5, 200, 330, "foam")

    a.outline("ink")
    # 灵气微粒（轮廓外，不被描边放大）
    for x, y, c in [(5, 11, "foam"), (6, 8, "teal_l"), (42, 9, "teal_l"), (43, 12, "foam"), (3, 31, "teal_l"), (45, 30, "teal_l"), (24, 7, "ice"), (30, 25, "teal_l"), (17, 25, "teal_l")]:
        a.px(x, y, c)
    return a.fit_display(*BUILDING_SIZE)


# --------------------------------------------------------------------------
# 2) 聚灵阵：环形法阵石台 + 悬浮主灵晶与两颗卫晶
# --------------------------------------------------------------------------
def draw_julingzhen() -> Art:
    a = Art(*B_SIZE)
    _shadow(a, 2, 45, 49, 55)
    # 环形石台侧壁
    a.ellipse(4, 39, 43, 54, "ink")
    a.ellipse(5, 39, 42, 53, "stone_d")
    a.poly([(6, 47), (42, 47), (40, 52), (36, 54), (11, 54), (7, 52)], "slate_d")
    # 台面
    a.ellipse(4, 36, 43, 50, "stone")
    a.ellipse(6, 38, 41, 49, "stone_d")
    a.ellipse(7, 39, 40, 48, "slate_d")
    # 外沿受光
    a.arc_px(24, 43, 19, 190, 300, "stone_l", 1.0)
    a.arc_px(24, 44, 15, 190, 285, "stone", 1.0)
    # 发光法阵刻纹
    a.ring(11, 40, 36, 48, "teal_l")
    a.ring(15, 41, 32, 47, "teal")
    a.ring(19, 42, 28, 46, "foam")
    for deg in range(20, 180, 30):
        import math

        for rad in (13.5, 16.5):
            x = int(round(24 + math.cos(math.radians(deg)) * rad * 1.45))
            y = int(round(43 + math.sin(math.radians(deg)) * rad * 0.52))
            a.px(x, y, "foam")
            a.px(x + 1, y - 1, "teal_l")
    # 台沿符文铆钉
    for x in (8, 14, 20, 28, 34, 39):
        a.px(x, 47, "gold_l")
        a.px(x, 48, "gold_d")

    # 中央石础
    a.poly([(16, 44), (18, 38), (30, 38), (32, 44), (30, 49), (18, 49)], "ink")
    a.poly([(17, 43), (19, 38), (29, 38), (31, 43), (29, 47), (19, 47)], "stone_d")
    a.poly([(19, 38), (29, 38), (27, 42), (21, 42)], "stone")
    a.hline(20, 28, 43, "gold")
    a.hline(20, 28, 44, "gold_d")
    a.px(24, 45, "gold_l")
    a.px(21, 45, "teal_l")
    a.px(27, 45, "teal_l")
    a.px(24, 41, "foam")

    # 悬浮主灵晶（上尖下收）
    crystal = [(24, 2), (28, 7), (30, 13), (31, 20), (29, 27), (25, 32), (24, 34), (23, 32), (19, 27), (17, 20), (18, 13), (20, 7)]
    a.poly(crystal, "ink")
    a.poly([(24, 3), (28, 8), (30, 14), (30, 20), (28, 27), (25, 31), (24, 33), (22, 25), (21, 16), (21, 8)], "teal")
    a.poly([(24, 3), (20, 8), (18, 14), (17, 20), (19, 27), (23, 32), (22, 25), (21, 16), (21, 8)], "teal_l")
    a.poly([(25, 5), (28, 9), (29, 14), (29, 20), (28, 24), (26, 18), (25, 11)], "jade_d")
    # 晶体高光
    a.line([(23, 6), (22, 12), (21, 19), (22, 25)], "foam")
    a.px(23, 7, "white")
    a.px(23, 8, "ice")
    a.px(22, 9, "white")
    a.px(22, 13, "ice")
    a.px(21, 17, "foam")
    a.px(23, 23, "foam")
    a.px(24, 11, "ice")
    a.px(26, 15, "teal_l")
    a.px(25, 28, "teal_l")
    a.px(24, 31, "foam")

    # 两颗卫晶（左小右小）
    left = [(12, 11), (15, 15), (16, 20), (15, 25), (12, 29), (9, 25), (8, 20), (9, 15)]
    a.poly(left, "ink")
    a.poly([(12, 12), (15, 16), (15, 20), (14, 25), (12, 28), (11, 23), (10, 19), (10, 15)], "cyan")
    a.poly([(12, 12), (9, 15), (8, 20), (10, 25), (12, 28), (11, 21), (11, 16)], "cyan_l")
    a.px(12, 14, "white")
    a.px(12, 15, "ice")
    a.px(11, 17, "ice")
    a.px(13, 21, "blue")
    a.px(13, 22, "blue")
    a.px(12, 26, "blue_d")

    right = [(36, 13), (39, 17), (40, 22), (39, 26), (36, 31), (33, 27), (32, 22), (33, 17)]
    a.poly(right, "ink")
    a.poly([(36, 14), (39, 18), (39, 22), (38, 26), (36, 30), (35, 25), (34, 21), (34, 17)], "teal_l")
    a.poly([(36, 14), (33, 17), (32, 22), (34, 27), (36, 30), (35, 23), (35, 18)], "teal")
    a.px(36, 16, "white")
    a.px(36, 17, "ice")
    a.px(35, 19, "foam")
    a.px(37, 23, "teal")
    a.px(37, 24, "jade_d")

    # 法阵能量弧（连接卫晶与主晶的微光）
    for x, y, c in [(17, 22, "foam"), (18, 19, "teal_l"), (19, 15, "teal_l"), (30, 16, "foam"), (31, 21, "teal_l"), (32, 25, "foam")]:
        a.px(x, y, c)
    a.px(10, 8, "teal_l")
    a.px(9, 6, "foam")
    a.px(38, 9, "teal_l")
    a.px(39, 7, "foam")

    a.outline("ink")
    # 周围灵尘
    for x, y, c in [(4, 24, "foam"), (2, 28, "teal_l"), (43, 21, "teal_l"), (45, 26, "foam"), (6, 35, "teal_l"), (41, 34, "foam"), (24, 0, "ice"), (24, 1, "foam"), (29, 6, "teal_l"), (18, 5, "teal_l")]:
        a.px(x, y, c)
    return a.fit_display(*BUILDING_SIZE)


# --------------------------------------------------------------------------
# 3–4) 两片灵田：落地菜畦由独立 sprites_gardens 绘制，与其他建筑同画布同锚点
# --------------------------------------------------------------------------
def draw_qingya_field() -> Art:
    return SG.draw_qingya_field()


def draw_chiyang_field() -> Art:
    return SG.draw_chiyang_field()


# --------------------------------------------------------------------------
# 4) 丹炉：扁弧铸铜盖 + 黄铜炉腹 + 炉火口
# --------------------------------------------------------------------------
def _flame(a: Art, cx: int, base: int, big: bool) -> None:
    """炉火：先画红底，再叠金焰芯，最后白热芯。"""
    if big:
        a.poly([(cx - 5, base), (cx - 4, base - 4), (cx - 2, base - 2), (cx - 1, base - 7), (cx + 1, base - 4), (cx + 3, base - 8), (cx + 4, base - 3), (cx + 5, base)], "red_l")
        a.poly([(cx - 3, base), (cx - 2, base - 4), (cx - 1, base - 2), (cx, base - 6), (cx + 1, base - 3), (cx + 2, base - 5), (cx + 3, base)], "amber")
        a.poly([(cx - 1, base), (cx - 1, base - 3), (cx, base - 5), (cx + 1, base - 3), (cx + 1, base)], "gold_l")
        a.px(cx, base - 1, "white")
    else:
        a.poly([(cx - 3, base), (cx - 2, base - 3), (cx, base - 5), (cx + 1, base - 2), (cx + 3, base)], "red_l")
        a.poly([(cx - 1, base), (cx - 1, base - 3), (cx, base - 4), (cx + 1, base - 2), (cx + 1, base)], "gold_l")
        a.px(cx, base - 1, "white")


def draw_danlu() -> Art:
    a = Art(*B_SIZE)
    _shadow(a, 2, 45, 48, 55)
    _stone_plinth(a, 24, 44, 21)

    # 丹炉三足（前二后一）
    for pts in (
        [(16, 42), (20, 42), (18, 51), (13, 51), (12, 49)],
        [(28, 42), (32, 42), (35, 49), (34, 51), (29, 51)],
    ):
        a.poly([(p[0] - 1, p[1] - 1) for p in pts], "ink")
        a.poly(pts, "gold_d")
        a.line([pts[0], pts[3]], "gold")
        a.px(pts[0][0] + 1, pts[1][1] + 2, "amber")
    # 炉足铜垫
    a.rect(11, 50, 19, 52, "gold_d")
    a.hline(12, 18, 50, "amber")
    a.hline(12, 18, 52, "ink")
    a.rect(29, 50, 37, 52, "gold_d")
    a.hline(30, 36, 50, "amber")
    a.hline(30, 36, 52, "ink")

    # 两侧炉耳（铜环）
    for side in ("left", "right"):
        if side == "left":
            a.ellipse(4, 25, 13, 38, "ink")
            a.ellipse(5, 26, 12, 37, "gold_d")
            a.ellipse(7, 28, 10, 35, "ink")
            a.arc_px(8.5, 31.5, 4.0, 120, 240, "gold_l")
            a.px(6, 28, "amber")
            a.px(6, 33, "gold_l")
        else:
            a.ellipse(34, 25, 43, 38, "ink")
            a.ellipse(35, 26, 42, 37, "gold_d")
            a.ellipse(37, 28, 40, 35, "ink")
            a.arc_px(38.5, 31.5, 4.0, -60, 60, "gold")
            a.px(41, 29, "amber")
            a.px(40, 34, "gold_l")

    # 炉腹
    a.ellipse(10, 26, 38, 47, "ink")
    a.ellipse(11, 26, 37, 46, "gold_d")
    a.ellipse(13, 29, 35, 45, "gold")
    a.ellipse(15, 30, 27, 42, "amber")
    # 右腹暗面
    a.poly([(31, 30), (35, 30), (35, 42), (31, 45), (33, 39), (32, 33)], "gold_d")
    a.poly([(30, 42), (34, 39), (32, 45), (27, 46), (29, 44)], "gold_d")
    # 腹部受光
    a.arc_px(24, 36, 13, 200, 290, "amber", 1.0)
    a.arc_px(24, 35, 12, 195, 245, "gold_l", 1.0)
    a.px(15, 33, "gold_l")
    a.px(17, 34, "amber")
    a.px(34, 36, "amber")
    # 腹部符文带
    for x in (13, 16, 19, 22, 25, 28, 31, 34):
        a.px(x, 43, "jade_d")
        a.px(x + 1, 44, "gold_d")
    for i, x in enumerate((15, 19, 23, 27, 31)):
        color = "jade_d" if i % 2 == 0 else "teal"
        a.px(x, 40, color)
        a.px(x - 1, 41, color)
        a.px(x, 41, "jade_d")
        a.px(x + 1, 41, color)
        a.px(x, 42, color)

    # 炉火口
    a.ellipse(17, 30, 31, 41, "ink")
    a.ellipse(18, 31, 30, 40, "gold_d")
    a.ellipse(19, 32, 29, 39, "red_d")
    a.ellipse(20, 33, 28, 39, "red")
    _flame(a, 24, 39, True)
    for x, y in [(17, 34), (31, 34), (16, 38), (32, 38), (20, 30), (28, 30), (24, 29)]:
        a.px(x, y, "gold_l")
        a.px(x + 1, y + 1, "amber")

    # 扁弧铸铜盖：压低为一顶浅圆铜帽，只用炉腹同系的古铜、暗铜与窄琥珀高光。
    for y in range(18, 29):
        for x in range(10, 39):
            dx: float = (x - 24.0) / 14.0
            dy: float = (y - 27.5) / 9.5
            radius_sq: float = dx * dx + dy * dy
            if radius_sq > 1.0:
                continue
            if radius_sq > 0.82:
                a.px(x, y, "gold_d")
                continue
            light: float = -dx * 0.64 - (y - 23.0) * 0.085
            if light > 0.55:
                color: str = "amber"
            elif light > 0.08:
                color = "gold"
            elif light > -0.38:
                color = "gold_d"
            else:
                color = "gold"
            a.px(x, y, color)
    # 右半受背光，用暗铜收住，避免整顶亮成另一种金色。
    for y in range(19, 25):
        for x in range(24, 38):
            if not a.opaque(x, y):
                continue
            edge: float = (x - 24.0) / 14.0
            if edge > 0.38 and (y >= 21 or edge > 0.58):
                a.px(x, y, "gold_d")
    # 铸缝筋线顺着扁弧从上往下舒展，右侧筋线稍亮，左侧筋线沉入铜色。
    for t in (0.38, 0.70):
        for y in range(18, 24):
            norm_y: float = ((y - 27.5) / 9.5) ** 2
            if norm_y >= 1.0:
                continue
            half_w: float = 14.0 * (1.0 - norm_y) ** 0.5
            for side in (-1, 1):
                x = int(round(24.0 + side * half_w * t))
                if a.opaque(x, y):
                    a.px(x, y, "gold_d" if side < 0 else "gold")
    # 铜帽左上只留一弯薄亮边，铆钉嵌在沿上，不做大面积白金反光。
    for x, y, color in [(17, 19, "gold_l"), (18, 19, "gold_l"), (19, 19, "amber"), (20, 19, "amber"), (21, 20, "amber"), (13, 21, "amber"), (14, 21, "amber"), (12, 22, "amber")]:
        a.px(x, y, color)
    for x in range(14, 35, 4):
        if a.opaque(x, 22):
            a.px(x, 22, "gold")
            a.px(x + 1, 22, "gold_d")
    # 矮圆铜钮：坐落在帽顶中心，只比帽面高出几像素。
    a.ellipse(21, 15, 27, 21, "ink")
    a.ellipse(22, 16, 26, 20, "gold_d")
    a.ellipse(22, 16, 25, 19, "gold")
    a.px(23, 17, "amber")
    a.px(23, 16, "gold_l")

    # 炉口铜沿：与炉腹同宽，压住铜帽下缘，形成一圈结实的铸铜箍。
    a.rect(9, 24, 39, 28, "ink")
    a.rect(10, 24, 38, 27, "gold_d")
    a.hline(11, 37, 24, "gold_l")
    a.hline(11, 37, 25, "amber")
    for x in range(12, 37, 3):
        a.px(x, 25, "amber")
        a.px(x + 1, 26, "gold_d")
    a.hline(12, 36, 28, "ink")

    # 铜钮旁两缕轻汽与炉旁火星；蒸汽不拉高炉体轮廓。
    for x, y, c in [(19, 13, "foam"), (18, 11, "teal_l"), (30, 13, "teal_l"), (31, 11, "foam")]:
        a.px(x, y, c)
    a.outline("ink")
    for x, y, c in [(6, 20, "gold_l"), (42, 18, "amber"), (4, 15, "teal_l"), (44, 14, "teal_l"), (38, 11, "amber"), (10, 11, "gold_l"), (34, 48, "amber"), (13, 47, "gold_l")]:
        a.px(x, y, c)
    return a.fit_display(*BUILDING_SIZE)


# --------------------------------------------------------------------------
# 5) 修炼室：粉墙黛瓦的灵舍，月光窗与暖灯
# --------------------------------------------------------------------------
def draw_xiulian() -> Art:
    a = Art(*B_SIZE)
    _shadow(a, 2, 45, 48, 55)
    _stone_plinth(a, 24, 45, 20)

    # 屋身粉墙
    a.rect(9, 23, 39, 48, "ink")
    a.rect(10, 24, 38, 47, "plaster")
    # 左受光 / 右暗面
    a.rect(10, 24, 13, 47, "plaster_l")
    a.rect(35, 26, 38, 47, "plaster_d")
    a.vline(34, 27, 47, "plaster_d")
    # 墙面斑驳与砖脚
    a.px(12, 41, "plaster_d")
    a.px(15, 33, "plaster_d")
    a.px(33, 43, "plaster_d")
    a.rect(10, 45, 38, 47, "stone_d")
    a.hline(10, 38, 45, "stone")
    for x in range(12, 37, 4):
        a.px(x, 46, "slate_d")
        a.px(x + 1, 47, "slate_d")

    # 木构架：立柱与横梁
    for x in (9, 20, 28, 38):
        a.rect(x, 24, x + 1, 48, "wood")
        a.vline(x, 24, 48, "wood_l")
        a.vline(x + 1, 24, 48, "brown")
    a.hline(10, 38, 23, "ink")
    a.hline(10, 38, 24, "wood")
    a.hline(10, 38, 25, "wood_l")
    a.hline(10, 38, 43, "wood")
    a.hline(10, 38, 44, "brown")

    # 左侧格窗（暖光）
    a.rect(12, 28, 19, 40, "ink")
    a.rect(13, 29, 18, 39, "slate_d")
    a.rect(14, 30, 17, 38, "amber")
    a.rect(14, 30, 17, 34, "gold_l")
    a.px(15, 32, "white")
    a.px(16, 33, "white")
    a.vline(15, 29, 39, "wood")
    a.vline(16, 29, 39, "brown")
    a.vline(15, 29, 39, "brown")
    for y in (30, 33, 35, 37):
        a.hline(13, 18, y, "brown")
    a.px(14, 39, "wood_l")
    a.px(17, 39, "wood_l")

    # 右侧圆月窗（冷光格栅）
    a.ellipse(26, 27, 35, 38, "ink")
    a.disc(31, 32.5, 4.2, "stone_d")
    a.disc(31, 32.5, 3.2, "jade")
    a.disc(31, 32.5, 2.2, "teal_l")
    a.px(30, 31, "white")
    a.px(31, 34, "foam")
    a.px(31, 31, "wood")
    a.px(32, 32, "wood")
    a.px(31, 33, "wood")
    a.px(30, 32, "wood")
    a.hline(27, 35, 32, "wood")
    a.vline(31, 28, 37, "wood")

    # 中央拱门：墨青门框 + 暖光
    a.rect(21, 32, 29, 48, "ink")
    a.rect(22, 33, 28, 47, "jade_d")
    # 拱顶半圆
    a.ellipse(21, 29, 29, 38, "ink")
    a.ellipse(22, 30, 28, 37, "jade_d")
    # 门内暖光
    a.rect(23, 38, 27, 47, "red_d")
    a.rect(23, 40, 27, 47, "amber")
    a.rect(24, 42, 27, 47, "gold_l")
    a.px(25, 44, "white")
    a.px(24, 45, "white")
    a.px(26, 46, "white")
    a.px(25, 38, "red")
    a.px(25, 39, "gold_l")
    # 门扉半掩（左侧木门扇）
    a.rect(22, 36, 23, 46, "wood")
    a.vline(22, 36, 46, "wood_l")
    a.rect(22, 42, 23, 44, "gold")
    a.px(23, 43, "gold_l")

    # 门前石阶
    a.rect(20, 48, 30, 50, "ink")
    a.rect(21, 48, 29, 49, "stone_d")
    a.hline(21, 29, 48, "stone")
    a.rect(19, 51, 31, 53, "ink")
    a.rect(20, 51, 30, 52, "stone_d")
    a.hline(20, 30, 51, "stone_l")
    a.hline(20, 30, 53, "stone")

    # 屋顶：歇山式墨青瓦顶 + 上翘檐角
    roof_outline = [(3, 25), (5, 21), (12, 19), (16, 14), (21, 11), (27, 11), (32, 14), (36, 19), (43, 21), (45, 25), (41, 27), (35, 24), (24, 27), (13, 24), (7, 27)]
    a.poly([(2, 26), (4, 20), (11, 18), (15, 13), (20, 10), (28, 10), (33, 13), (37, 18), (44, 20), (46, 26), (41, 28), (35, 25), (24, 28), (13, 25), (7, 28)], "ink")
    a.poly(roof_outline, "slate_d")
    # 左侧坡面（受光）
    a.poly([(5, 21), (12, 19), (16, 14), (21, 11), (24, 11), (24, 24), (13, 23), (7, 25)], "jade")
    a.poly([(16, 14), (21, 11), (24, 11), (24, 16), (19, 18), (14, 20), (10, 21), (12, 19)], "teal")
    # 右侧坡面（背光）
    a.poly([(24, 11), (27, 11), (32, 14), (36, 19), (43, 21), (41, 25), (35, 24), (24, 24)], "night")
    a.poly([(24, 24), (35, 24), (41, 25), (41, 27), (35, 24), (24, 27)], "deep")
    # 瓦垄
    for x in (11, 15, 19, 23):
        a.line([(x, 23 - (x - 10) // 2), (x + 3, 13 + (23 - x) // 2)], "jade_d")
    for x in (27, 31, 35, 39):
        a.line([(x, 23 - (x - 24) // 3), (x - 2, 14 + (x - 25) // 4)], "slate_d")
    for x in range(8, 41, 3):
        a.px(x, 22 - abs(x - 24) // 7, "teal_l")
        a.px(x + 1, 23 - abs(x - 24) // 7, "jade_d")
    # 屋脊（粗正脊 + 两端翘角）
    a.line([(13, 17), (16, 14), (21, 11), (27, 11), (32, 14), (35, 17)], "ink", 3)
    a.line([(14, 16), (17, 13), (21, 11), (24, 11)], "gold_l", 1)
    a.line([(24, 11), (27, 11), (31, 13), (34, 16)], "teal_l", 1)
    a.px(13, 13, "gold_l")
    a.px(14, 12, "amber")
    a.px(35, 13, "amber")
    a.px(36, 14, "gold_l")
    # 檐角起翘与金边
    a.line([(4, 22), (3, 25), (7, 26)], "gold_l")
    a.line([(44, 22), (45, 25), (41, 26)], "amber")
    a.px(2, 22, "gold_l")
    a.px(45, 22, "gold_l")
    # 檐下阴影
    a.line([(8, 26), (13, 24), (24, 27), (35, 24), (40, 26)], "ink")
    # 屋面小脊兽/宝顶
    a.rect(23, 8, 25, 11, "gold_d")
    a.px(24, 7, "gold_l")
    a.px(24, 9, "amber")
    a.px(24, 10, "gold")
    a.px(22, 8, "gold_l")
    a.px(26, 8, "amber")

    # 烟囱（左侧）与灵烟
    a.rect(12, 9, 16, 20, "ink")
    a.rect(13, 10, 15, 20, "stone_d")
    a.vline(13, 10, 20, "stone")
    a.vline(15, 10, 20, "slate_d")
    a.rect(12, 8, 16, 9, "stone") if False else None
    a.rect(11, 9, 17, 10, "stone_d")
    a.hline(11, 17, 9, "stone_l")
    a.px(12, 12, "stone_l")
    # 灵烟
    for x, y, c in [(14, 7, "foam"), (15, 6, "cyan_l"), (14, 5, "cyan_l"), (16, 4, "foam"), (15, 3, "cyan_l"), (17, 2, "foam"), (16, 1, "cyan_l"), (18, 1, "foam")]:
        a.px(x, y, c)

    # 檐下悬挂灯笼
    a.vline(8, 28, 31, "ink")
    _jade_lantern(a, 6, 32, True)
    a.vline(40, 28, 31, "ink")
    _jade_lantern(a, 38, 32, True)
    # 右侧暖色小灯笼（红）
    a.vline(37, 26, 29, "ink")
    a.rect(36, 30, 38, 33, "red_l")
    a.px(37, 31, "gold_l")
    a.px(37, 32, "gold_l")
    a.hline(36, 38, 29, "gold_d")
    a.hline(36, 38, 34, "gold_d")
    a.px(37, 35, "amber")

    # 基座角落绿植
    for x, y, c in [(5, 47, "leaf_l"), (4, 46, "lime"), (6, 46, "leaf_l"), (7, 45, "lime_l")]:
        a.px(x, y, c)
    for x, y, c in [(41, 47, "leaf_l"), (42, 46, "lime"), (40, 46, "leaf_l"), (43, 45, "leaf_l")]:
        a.px(x, y, c)
    # 门前右侧石灯柱
    a.rect(34, 46, 36, 50, "stone_d")
    a.px(35, 45, "teal_l")
    a.px(35, 46, "foam")
    a.px(35, 47, "teal_l")

    a.outline("ink")
    # 灵舍周围的浮游光点
    for x, y, c in [(2, 17, "teal_l"), (46, 16, "teal_l"), (23, 5, "foam"), (28, 4, "cyan_l"), (2, 37, "foam"), (45, 40, "foam"), (19, 3, "ice"), (7, 6, "teal_l")]:
        a.px(x, y, c)
    return a.fit_display(*BUILDING_SIZE)


# --------------------------------------------------------------------------
# 6) 聚灵石阵：四根符文石柱 + 悬浮金环琥珀灵石
# --------------------------------------------------------------------------
def _stele(a: Art, x0: int, y0: int, x1: int, y1: int, front: bool) -> None:
    """符文石柱：带受光面、顶帽、金符与凿痕。"""
    a.rect(x0 - 1, y0 - 1, x1 + 1, y1 + 1, "ink")
    # 柱身
    a.rect(x0, y0, x1, y1, "stone_d")
    a.rect(x0, y0, x0 + 2, y1, "stone")
    a.vline(x0, y0, y1, "stone_l")
    a.vline(x1, y0, y1, "slate_d")
    a.vline(x1 - 1, y0, y1, "slate")
    # 柱顶帽
    a.rect(x0 - 1, y0 - 2, x1 + 1, y0, "gold_d")
    a.hline(x0 - 1, x1 + 1, y0 - 2, "gold_l")
    a.hline(x0, x1, y0 - 1, "amber")
    a.px(x0 + 1, y0 - 2, "white")
    # 柱础
    a.rect(x0 - 1, y1 - 2, x1 + 1, y1, "slate_d")
    a.hline(x0 - 1, x1 + 1, y1 - 2, "stone")
    a.hline(x0 - 1, x1 + 1, y1, "ink")
    # 裂纹与苔痕
    if front:
        a.px(x0 + 1, y1 - 5, "moss_l")
        a.px(x0 + 2, y1 - 6, "moss")
        a.px(x1 - 2, y0 + 7, "slate_d")
    else:
        a.px(x0 + 1, y1 - 7, "moss")
    # 发光符文竖列
    cx = (x0 + x1) // 2
    glyphs = [(cx, y0 + 5), (cx - 1, y0 + 8), (cx, y0 + 8), (cx + 1, y0 + 8), (cx, y0 + 11), (cx - 1, y0 + 14), (cx + 1, y0 + 14), (cx, y0 + 17)]
    for i, (x, y) in enumerate(glyphs):
        if y > y1 - 4:
            continue
        a.px(x, y, "amber")
        if i in (1, 4, 6):
            a.px(x, y, "gold_l")
            a.px(x, y - 1, "amber")
    a.px(cx, y0 + 20, "gold_l") if y0 + 20 < y1 - 3 else None
    a.px(cx + 1, y0 + 22, "amber") if y0 + 22 < y1 - 3 else None


def draw_julingshi() -> Art:
    a = Art(*B_SIZE)
    _shadow(a, 2, 45, 50, 55)
    # 石台（矮而宽）
    _stone_plinth(a, 24, 46, 22)

    # 后两根石柱
    _stele(a, 7, 22, 13, 41, False)
    _stele(a, 35, 22, 41, 41, False)

    # 中央石坛
    a.poly([(19, 45), (21, 38), (28, 38), (30, 45), (28, 51), (20, 51)], "ink")
    a.poly([(20, 44), (22, 39), (27, 39), (29, 44), (27, 50), (21, 50)], "stone_d")
    a.poly([(22, 39), (27, 39), (26, 43), (22, 43)], "stone_l")
    a.hline(21, 28, 45, "gold")
    a.hline(21, 28, 46, "gold_d")
    a.px(24, 47, "gold_l")
    a.px(23, 41, "amber")
    a.px(25, 41, "amber")
    a.px(24, 40, "gold_l")

    # 悬浮金环（粗环），核心嵌琥珀灵石
    a.ellipse(13, 11, 35, 35, "ink")
    a.ellipse(14, 11, 34, 34, "gold_d")
    a.ellipse(15, 11, 33, 32, "gold")
    a.ellipse(16, 13, 32, 30, "amber")
    a.ellipse(19, 16, 29, 27, "ink")
    a.ellipse(20, 17, 28, 26, "night")
    a.ellipse(21, 18, 27, 25, "slate_d")
    # 金环高光与鎏金纹
    a.arc_px(24, 22.5, 10.2, 195, 285, "gold_l", 1.0)
    a.arc_px(24, 22.5, 8.2, 250, 340, "gold_l", 1.0)
    a.arc_px(24, 22.5, 10.0, 20, 150, "gold_d", 1.0)
    for deg in range(0, 360, 30):
        import math

        x = int(round(24 + math.cos(math.radians(deg)) * 8.4))
        y = int(round(22.5 + math.sin(math.radians(deg)) * 8.4))
        a.px(x, y, "ice" if deg in (210, 240) else "amber")
    a.px(16, 16, "white")
    a.px(17, 14, "gold_l")
    a.px(31, 28, "gold_l")
    # 金环两侧外伸的耳翼
    a.poly([(9, 19), (13, 17), (14, 22), (10, 24)], "gold_d")
    a.poly([(10, 19), (12, 18), (13, 22), (10, 23)], "amber")
    a.poly([(34, 17), (38, 19), (37, 24), (33, 22)], "gold_d")
    a.px(36, 19, "gold")
    a.px(35, 21, "amber")

    # 环心悬浮琥珀灵石（菱形晶）
    gem = [(24, 12), (29, 18), (30, 23), (27, 30), (24, 33), (21, 30), (18, 23), (19, 18)]
    a.poly(gem, "ink")
    a.poly([(24, 13), (28, 18), (29, 22), (27, 29), (24, 32), (24, 22), (23, 17)], "amber")
    a.poly([(24, 13), (20, 18), (19, 22), (21, 29), (24, 32), (23, 24), (22, 18)], "gold_l")
    a.poly([(25, 16), (28, 19), (29, 23), (26, 29), (26, 21)], "gold")
    # 晶棱高光
    a.vline(24, 15, 29, "white")
    a.px(23, 17, "white")
    a.px(23, 18, "gold_l")
    a.px(21, 22, "white")
    a.px(22, 25, "gold_l")
    a.px(26, 21, "amber")
    a.px(26, 26, "gold_d")
    a.px(24, 31, "gold_l")

    # 前两根石柱（略低，遮住部分基座）
    _stele(a, 5, 29, 11, 45, True)
    _stele(a, 37, 29, 43, 45, True)

    # 能量光束：从四柱指向中央金环
    for pts, c in [([(13, 29), (16, 26), (18, 24)], "amber"), ([(35, 29), (32, 26), (30, 24)], "amber"), ([(11, 38), (14, 34), (17, 31)], "gold_l"), ([(37, 38), (34, 34), (31, 31)], "gold_l")]:
        for i, (x, y) in enumerate(pts):
            a.px(x, y, c)
            if i % 2 == 0:
                a.px(x, y + 1, "gold_l")
    for x, y, c in [(24, 34, "amber"), (24, 35, "gold_l"), (23, 36, "amber"), (25, 37, "gold_l"), (24, 38, "amber")]:
        pass

    a.outline("ink")
    # 周围灵光
    for x, y, c in [(24, 3, "gold_l"), (24, 5, "amber"), (25, 7, "gold_l"), (22, 6, "amber"), (5, 18, "amber"), (43, 18, "gold_l"), (2, 26, "amber"), (45, 27, "gold_l"), (17, 9, "amber"), (31, 9, "gold_l"), (24, 8, "gold_l")]:
        a.px(x, y, c)
    return a.fit_display(*BUILDING_SIZE)


# --------------------------------------------------------------------------
# 7) 灵眼乙：双塔提灵拱门，休眠 / 觉醒两态
# --------------------------------------------------------------------------
def _lingyan_b(awake: bool) -> Art:
    a = Art(*B_SIZE)
    _shadow(a, 2, 45, 48, 55)
    _stone_plinth(a, 24, 45, 22)

    metal_hi = "gold_l" if awake else "stone_l"
    metal = "amber" if awake else "stone"
    metal_mid = "gold" if awake else "stone_d"
    metal_dk = "gold_d" if awake else "wood"
    metal_deep = "wood" if awake else "brown"

    # 后部拱桥（双塔顶相连的铜拱与悬挂灵核）
    arch_out = "ink"
    a.arc_px(24, 20, 16, 205, 335, arch_out, 3.2)
    a.arc_px(24, 20, 16, 205, 335, metal_dk, 2.2)
    a.arc_px(24, 20, 16, 205, 250, metal_hi, 1.0)
    a.arc_px(24, 20, 16, 280, 330, metal_mid, 1.0)
    # 拱顶钥石
    a.rect(22, 3, 26, 8, "ink")
    a.rect(23, 4, 25, 7, metal_mid)
    a.hline(23, 25, 4, metal_hi)
    a.px(24, 6, "white" if awake else "slate_d")
    # 拱上垂链
    for y in (8, 10, 12):
        a.px(24, y, metal_dk)
        a.px(24, y + 1, metal)

    # 中央主晶（自底部汲灵，尖端指向悬核）
    crystal = [(24, 5), (28, 11), (29, 17), (29, 25), (27, 32), (24, 37), (21, 32), (19, 25), (19, 17), (20, 11)]
    a.poly([(px, py + 5) for px, py in crystal], "ink")
    if awake:
        a.poly([(24, 10), (28, 16), (29, 22), (29, 30), (27, 37), (24, 42), (22, 34), (21, 24), (22, 16)], "teal")
        a.poly([(24, 10), (20, 16), (19, 22), (19, 27), (23, 35), (24, 42), (22, 30), (22, 18)], "teal_l")
        a.poly([(25, 12), (28, 17), (29, 23), (29, 30), (27, 36), (26, 28), (25, 20)], "jade_d")
        a.line([(23, 13), (22, 20), (22, 28), (24, 38)], "foam")
        a.px(23, 14, "white")
        a.px(23, 15, "ice")
        a.px(22, 20, "white")
        a.px(22, 21, "ice")
        a.px(22, 27, "foam")
        a.px(24, 32, "ice")
        a.px(24, 34, "foam")
    else:
        a.poly([(24, 10), (28, 16), (29, 22), (29, 30), (27, 37), (24, 42), (22, 34), (21, 24), (22, 16)], "slate_d")
        a.poly([(24, 10), (20, 16), (19, 22), (19, 27), (23, 35), (24, 42), (22, 30), (22, 18)], "slate")
        a.poly([(25, 12), (28, 17), (29, 23), (29, 30), (27, 36), (26, 28), (25, 20)], "slate_d")
        a.line([(23, 13), (22, 20), (22, 28), (24, 38)], "stone")
        # 裂纹
        a.line([(24, 18), (26, 22), (25, 25), (27, 29), (26, 33)], "ink")
        a.px(25, 22, "stone_d")
        a.px(26, 26, "ink")
        a.px(24, 24, "stone_h" if False else "stone_l")
        for x, y, c in [(23, 27, "teal"), (23, 34, "jade")]:
            a.px(x, y, c)

    # 底部灵井（主晶插入的基座）
    a.ellipse(17, 40, 31, 49, "ink")
    a.ellipse(18, 40, 30, 48, "stone_d")
    a.ellipse(20, 41, 28, 47, "jade_d" if awake else "night")
    if awake:
        a.ellipse(21, 42, 27, 46, "teal")
        a.ellipse(22, 43, 26, 46, "teal_l")
        a.px(24, 44, "white")
        a.px(23, 45, "foam")
        a.px(25, 43, "foam")
    else:
        a.ellipse(21, 42, 27, 46, "slate_d")
        a.px(24, 45, "stone")
        a.px(25, 43, "slate")
    a.arc_px(24, 44.5, 6.5, 185, 320, metal_hi if awake else "slate", 1.0)

    # 左右铜塔（双塔）
    for side in ("left", "right"):
        if side == "left":
            x0, x1 = 9, 14
            x2, x3 = 7, 15
        else:
            x0, x1 = 34, 39
            x2, x3 = 33, 41
        # 塔身
        a.rect(x0 - 1, 17, x1 + 1, 46, "ink")
        a.rect(x0, 17, x1, 45, metal_dk)
        a.vline(x0, 18, 44, metal_mid)
        a.vline(x0 + 1, 19, 43, metal)
        a.vline(x1 - 1, 19, 44, metal_dk)
        a.vline(x1, 19, 44, metal_deep)
        # 塔身铜箍
        for y in (22, 30, 38):
            a.hline(x0, x1, y, metal_hi)
            a.hline(x0, x1, y + 1, metal_dk)
            a.px(x0, y, "white" if awake else "stone_l")
        # 塔顶方帽
        a.rect(x2, 13, x3, 17, "ink")
        a.rect(x2 + 1, 14, x3 - 1, 16, metal_mid)
        a.hline(x2 + 1, x3 - 1, 14, metal_hi)
        a.hline(x2 + 1, x3 - 1, 17, "ink")
        # 帽尖晶石
        cx = (x0 + x1) // 2
        a.poly([(cx - 1, 9), (cx + 2, 9), (cx + 2, 14), (cx - 1, 14)], "ink")
        a.rect(cx, 10, cx + 1, 13, "teal_l" if awake else "stone_d")
        if awake:
            a.px(cx, 11, "white")
            a.px(cx, 12, "foam")
        else:
            a.px(cx, 12, "slate")
            a.px(cx + 1, 11, "stone")
        # 塔身导灵竖槽
        slot = "teal_l" if awake else "night"
        a.vline(cx, 19, 44, slot)
        if awake:
            a.vline(cx + 1, 20, 43, "teal")
            for y in (21, 26, 32, 37, 42):
                a.px(cx, y, "ice")
        else:
            for y in (21, 26, 32, 37, 42):
                a.px(cx, y, "slate")
                a.px(cx, y + 1, "stone_d")
        # 塔脚
        a.rect(x0 - 1, 43, x1 + 1, 46, "ink")
        a.rect(x0, 44, x1, 45, metal_dk)
        a.hline(x0, x1, 44, metal_mid)

    # 悬核（拱下、晶尖上）
    if awake:
        a.ellipse(18, 11, 30, 23, "ink")
        a.disc(24, 17.0, 5.0, "teal")
        a.disc(24, 17.0, 4.0, "teal_l")
        a.disc(24, 17.0, 2.6, "foam")
        a.disc(24, 17.0, 1.4, "ice")
        a.px(23, 15, "white")
        a.px(24, 16, "white")
        for x, y in [(18, 15), (30, 15), (19, 20), (29, 20), (24, 10), (24, 24)]:
            a.px(x, y, "foam")
            a.px(x + 1, y - 1, "cyan_l")
        # 光弧
        for pts in [[(18, 17), (16, 16), (14, 16)], [(30, 17), (32, 16), (34, 16)], [(20, 22), (18, 25)], [(28, 22), (30, 25)]]:
            for x, y in pts:
                a.px(x, y, "ice")
                a.px(x, y + 1, "teal_l")
    else:
        a.ellipse(19, 13, 29, 22, "ink")
        a.ellipse(20, 14, 28, 21, "slate_d")
        a.ellipse(21, 15, 27, 20, "slate")
        a.line([(23, 15), (24, 17), (26, 17), (26, 19), (24, 20)], "ink")
        a.px(23, 16, "stone_l")
        a.px(22, 18, "stone")
        a.px(25, 19, "stone_d")

    # 平台圆周法阵（觉醒时激活）
    ring_color = "amber" if awake else "slate"
    a.ring(16, 51, 32, 55, ring_color)
    for x in (14, 18, 22, 26, 30, 34):
        a.px(x, 53, "gold_l" if awake else "stone")
        if awake:
            a.px(x, 54, "gold")

    a.outline("ink")
    if awake:
        for x, y, c in [(3, 10, "foam"), (4, 7, "teal_l"), (43, 9, "foam"), (44, 6, "teal_l"), (24, 0, "ice"), (23, 1, "foam"), (27, 1, "foam"), (2, 24, "teal_l"), (45, 25, "teal_l"), (16, 7, "cyan_l"), (32, 7, "cyan_l"), (24, 24, "white")]:
            a.px(x, y, c)
    else:
        # 休眠：微弱的余烬
        for x, y, c in [(6, 20, "stone_l"), (42, 30, "stone_l"), (16, 8, "slate"), (32, 10, "slate")]:
            a.px(x, y, c)
    return a.fit_display(*BUILDING_SIZE)


def draw_lingyan_b_dormant() -> Art:
    return _lingyan_b(False)


def draw_lingyan_b_awake() -> Art:
    return _lingyan_b(True)


# --------------------------------------------------------------------------
# 8) 泉眼：石围灵泉 + 竹水槽，休眠 / 觉醒两态
# --------------------------------------------------------------------------
def _quanyan(awake: bool) -> Art:
    a = Art(*B_SIZE)
    _shadow(a, 1, 46, 50, 55)

    # 泉池暗底与外圈岩岸
    a.ellipse(4, 24, 43, 54, "ink")
    # 岩岸（不规则岩石环）
    rocks = [
        (5, 27, 15, 38, "stone_d"),
        (3, 33, 12, 43, "stone"),
        (33, 26, 44, 38, "stone_d"),
        (36, 34, 45, 44, "stone"),
        (4, 40, 14, 51, "stone_d"),
        (32, 41, 43, 51, "stone_d"),
        (10, 47, 21, 54, "stone"),
        (20, 48, 30, 55, "stone_d"),
        (29, 47, 39, 54, "stone"),
        (15, 23, 24, 31, "stone_d"),
        (24, 23, 37, 30, "stone"),
    ]
    for x0, y0, x1, y1, base in rocks:
        a.ellipse(x0 - 1, y0 - 1, x1 + 1, y1 + 1, "ink")
    for x0, y0, x1, y1, base in rocks:
        a.ellipse(x0, y0, x1, y1, base)
    # 岩面受光斑与裂缝
    for x0, y0, x1, y1 in [(6, 28, 12, 33), (34, 27, 41, 32), (5, 41, 11, 46), (34, 42, 40, 46), (11, 48, 17, 51), (24, 49, 29, 51), (30, 48, 35, 50), (15, 24, 21, 27), (25, 24, 33, 26)]:
        a.arc_px((x0 + x1) / 2, (y0 + y1) / 2 + 1, (x1 - x0) / 2, 195, 300, "stone_l" if awake else "stone", 1.0)
    for x, y, c in [(7, 36, "slate_d"), (9, 37, "slate_d"), (40, 34, "slate_d"), (38, 38, "slate_d"), (9, 49, "slate_d"), (36, 49, "slate_d"), (27, 52, "slate_d"), (12, 51, "slate_d"), (6, 31, "stone_l" if awake else "stone"), (8, 30, "stone_h" if False else "stone_l")]:
        a.px(x, y, c)
    # 苔痕/藤蔓（共享细节；休眠时偏暗）
    for x, y, c in [(8, 33, "moss"), (9, 32, "moss_l"), (11, 32, "moss"), (36, 41, "moss"), (38, 40, "moss_l"), (13, 47, "moss")]:
        a.px(x, y, c if awake else "slate_d")

    # 池水
    a.ellipse(7, 30, 40, 51, "ink")
    if awake:
        a.ellipse(8, 30, 39, 50, "blue_d")
        a.ellipse(10, 31, 37, 49, "blue")
        a.ellipse(12, 32, 35, 48, "teal")
        a.ellipse(15, 33, 32, 46, "teal_l")
        a.ellipse(18, 34, 29, 44, "cyan")
        a.ellipse(20, 35, 27, 42, "foam")
        a.ellipse(21, 36, 26, 41, "ice")
        # 旋涡纹
        a.arc_px(24, 40, 10, 20, 140, "cyan_l", 1.0)
        a.arc_px(24, 40, 7.5, 190, 310, "white", 1.0)
        a.arc_px(24, 40, 5.0, 20, 120, "foam", 1.0)
        a.arc_px(24, 40, 3.0, 200, 300, "teal", 1.0)
        # 水面高光
        for x, y, c in [(12, 38, "foam"), (13, 38, "foam"), (14, 37, "foam"), (33, 43, "foam"), (34, 43, "ice"), (35, 42, "foam"), (17, 46, "teal_l"), (30, 37, "cyan_l"), (18, 36, "white"), (11, 42, "cyan_l"), (36, 39, "cyan_l")]:
            a.px(x, y, c)
        # 中心泉眼叠层（上方再画喷流）
        a.ellipse(20, 37, 28, 43, "teal")
        a.ellipse(21, 38, 27, 42, "foam")
        a.ellipse(22, 39, 26, 41, "ice")
    else:
        a.ellipse(8, 30, 39, 50, "deep")
        a.ellipse(10, 31, 37, 49, "night")
        a.ellipse(13, 33, 34, 47, "slate_d")
        a.ellipse(17, 35, 30, 45, "slate")
        a.ellipse(20, 37, 27, 43, "slate_d")
        # 暗水微光
        for x, y, c in [(12, 38, "slate"), (13, 38, "stone_d"), (33, 44, "slate"), (34, 43, "stone_d"), (18, 46, "slate"), (28, 36, "slate")]:
            a.px(x, y, c)
        # 石封印记（封住泉眼的八角石盘）
        a.ellipse(20, 37, 28, 43, "ink")
        a.ellipse(21, 37, 27, 43, "stone_d")
        a.ellipse(22, 38, 26, 42, "slate_d")
        a.line([(22, 38), (23, 40), (22, 42)], "wood")
        a.line([(26, 38), (25, 40), (26, 42)], "wood")
        a.px(24, 40, "gold_d")
        a.px(24, 39, "gold")
        a.px(24, 41, "gold")
        a.px(23, 40, "gold_d")
        a.px(25, 40, "gold_d")

    # 右后方竹/石水槽：从岩岸向池中注水
    # 支架石墩
    a.poly([(34, 24), (37, 20), (43, 20), (44, 24), (41, 28), (35, 28)], "ink")
    a.poly([(35, 23), (37, 21), (42, 21), (43, 24), (40, 27), (36, 27)], "stone_d")
    a.poly([(37, 21), (42, 21), (40, 24), (36, 24)], "stone")
    a.px(38, 22, "stone_l")
    # 水槽（粗竹/古铜色，略倾）
    a.line([(31, 19), (44, 22)], "ink", 6)
    a.line([(31, 19), (44, 22)], "wood" if awake else "brown", 4)
    a.line([(32, 18), (44, 21)], "wood_l", 1)
    a.line([(32, 17), (44, 20)], "gold_d" if awake else "wood", 1)
    a.px(34, 21, "brown")
    a.px(38, 22, "brown")
    a.px(42, 23, "brown")
    a.px(35, 17, "gold_l")
    a.px(43, 19, "gold_l")
    # 槽口
    a.rect(30, 17, 32, 22, "ink")
    a.rect(31, 18, 31, 21, "jade_d" if awake else "slate_d")
    a.px(31, 20, "teal_l" if awake else "stone_d")

    # 前景左侧莲叶/水草
    if awake:
        a.ellipse(11, 44, 17, 48, "leaf")
        a.ellipse(12, 44, 16, 46, "leaf_l")
        a.px(14, 45, "lime")
        a.px(13, 42, "leaf_l")
        a.px(13, 43, "lime_l")
        a.px(13, 44, "foam")
        a.px(15, 43, "leaf")
    else:
        a.ellipse(11, 45, 16, 48, "moss")
        a.px(13, 45, "moss_l")
        a.px(14, 46, "moss_l")

    # 觉醒：中轴喷流 + 蒸汽；休眠：稀薄余汽
    if awake:
        # 喷流（从池心到上方，收尖并带飞溅）
        a.poly([(23, 17), (25, 17), (26, 24), (27, 31), (28, 39), (20, 39), (21, 31), (22, 24)], "ink")
        a.poly([(23, 18), (25, 18), (26, 25), (27, 31), (27, 38), (21, 38), (21, 31), (22, 25)], "foam")
        a.poly([(23, 18), (24, 18), (24, 37), (22, 38), (22, 30), (23, 24)], "white")
        a.vline(25, 22, 37, "cyan_l")
        a.px(24, 20, "ice")
        a.px(24, 16, "white")
        a.px(23, 14, "foam")
        a.px(25, 15, "cyan_l")
        a.px(24, 12, "ice")
        a.px(26, 20, "cyan_l")
        a.px(21, 22, "cyan_l")
        a.px(20, 29, "foam")
        a.px(19, 34, "cyan_l")
        a.px(29, 27, "foam")
        a.px(30, 34, "cyan_l")
        a.px(28, 22, "foam")
        a.px(26, 16, "white")
        # 从水槽口落入池中的水线
        a.line([(31, 21), (31, 32)], "ink", 3)
        a.line([(31, 22), (31, 32)], "foam", 1)
        a.px(30, 24, "cyan_l")
        a.px(32, 27, "cyan_l")
        a.px(31, 30, "ice")
        # 蒸汽（向上飘散）
        for x, y, c in [(16, 24, "foam"), (15, 22, "cyan_l"), (14, 19, "foam"), (13, 16, "cyan_l"), (12, 13, "foam"), (20, 21, "cyan_l"), (19, 18, "foam"), (21, 15, "cyan_l"), (28, 16, "cyan_l"), (33, 17, "foam"), (35, 14, "cyan_l"), (37, 11, "foam"), (38, 8, "cyan_l"), (36, 22, "foam"), (17, 10, "cyan_l")]:
            a.px(x, y, c)
        for x, y, c in [(18, 10, "cyan_l"), (16, 15, "cyan_l"), (11, 10, "foam"), (14, 8, "teal_l"), (30, 10, "foam"), (34, 8, "cyan_l"), (24, 8, "foam"), (22, 10, "cyan_l"), (26, 6, "foam")]:
            try:
                a.px(x, y, c)
            except IndexError:
                pass
    else:
        # 微弱水汽
        for x, y, c in [(16, 26, "slate"), (15, 24, "stone_d"), (17, 23, "slate"), (31, 25, "stone_d"), (30, 23, "slate"), (34, 15, "slate")]:
            a.px(x, y, c)

    a.outline("ink")
    if awake:
        for x, y, c in [(2, 18, "foam"), (3, 15, "cyan_l"), (45, 12, "foam"), (44, 16, "cyan_l"), (4, 22, "teal_l"), (46, 22, "teal_l"), (24, 3, "ice"), (23, 5, "foam"), (26, 5, "foam"), (20, 9, "cyan_l"), (29, 7, "cyan_l"), (9, 25, "foam"), (40, 8, "cyan_l"), (13, 12, "white"), (35, 4, "foam"), (22, 1, "foam"), (27, 0, "cyan_l"), (8, 44, "foam")]:
            a.px(x, y, c)
    else:
        for x, y, c in [(3, 21, "slate"), (44, 13, "slate_d"), (24, 9, "stone_d"), (24, 11, "slate")]:
            a.px(x, y, c)
    return a.fit_display(*BUILDING_SIZE)


def draw_quanyan_dormant() -> Art:
    return _quanyan(False)


def draw_quanyan_awake() -> Art:
    return _quanyan(True)


# --------------------------------------------------------------------------
# 9) 灵渠四向：连续铺装 + 金属导轨 + 流向箭纹
# --------------------------------------------------------------------------
def draw_belt_right() -> Art:
    a = Art(*BELT_SIZE)
    # 连续铺装基底
    a.rect(0, 0, 15, 15, "night")
    a.hline(0, 15, 0, "slate_d")
    a.hline(0, 15, 1, "slate")
    a.hline(0, 15, 2, "gold_d")
    a.hline(0, 15, 3, "stone_d")
    # 渠槽
    a.hline(0, 15, 4, "jade")
    a.rect(0, 5, 15, 10, "jade_d")
    a.hline(0, 15, 5, "jade_d")
    a.hline(0, 15, 6, "jade")
    a.hline(0, 15, 10, "night")
    a.hline(0, 15, 11, "night")
    a.hline(0, 15, 12, "stone_d")
    a.hline(0, 15, 13, "gold_d")
    a.hline(0, 15, 14, "slate_d")
    a.hline(0, 15, 15, "ink")
    # 细部高光线
    a.hline(0, 15, 7, "jade")
    a.hline(0, 15, 8, "jade_d")
    # 金属铆钉（两侧）
    for x in (1, 14):
        for y in (1, 14):
            a.px(x, y, "stone_l")
            a.px(x, y + 1, "gold_d")
    # 首尾铜接缝（使同向连接自然）
    a.vline(0, 0, 15, "slate_d")
    a.vline(15, 4, 12, "ink")
    a.px(0, 3, "gold_l")
    a.px(15, 3, "gold_l")
    # 流向箭纹：每 8px 一枚，共两枚
    for xc in (1, 9):
        for dx, dy, c in [
            (0, 4, "teal_l"), (1, 5, "teal_l"), (2, 6, "foam"), (3, 7, "ice"),
            (0, 11, "teal_l"), (1, 10, "teal_l"), (2, 9, "foam"), (3, 8, "ice"),
            (1, 4, "teal"), (2, 5, "teal_l"), (3, 6, "teal_l"),
            (1, 11, "teal"), (2, 10, "teal_l"), (3, 9, "teal_l"),
        ]:
            a.px(xc + dx, dy, c)
        # 箭尾亮点
        a.px(xc - 1, 7, "teal_l")
        a.px(xc - 1, 8, "teal_l")
    return a


def _rotated(base: Art, transpose: Image.Transpose) -> Art:
    out = Art(base.width, base.height)
    out.img = base.img.transpose(transpose)
    out.d = __import__("PIL.ImageDraw", fromlist=["ImageDraw"]).Draw(out.img)
    return out


def draw_belt_down() -> Art:
    return _rotated(draw_belt_right(), Image.Transpose.ROTATE_270)


def draw_belt_left() -> Art:
    return _rotated(draw_belt_right(), Image.Transpose.ROTATE_180)


def draw_belt_up() -> Art:
    return _rotated(draw_belt_right(), Image.Transpose.ROTATE_90)


def _belt_corner_base() -> Art:
    """右弯角砖基形：自上方入、向右出；另一基形取其水平镜像。"""
    a = Art(*BELT_SIZE)
    a.rect(0, 0, 15, 15, "night")
    for y, c in [(0, "slate_d"), (1, "slate"), (2, "gold_d"), (3, "stone_d"),
                 (12, "stone_d"), (13, "gold_d"), (14, "slate_d"), (15, "ink")]:
        a.hline(0, 15, y, c)
    for x, c in [(0, "slate_d"), (15, "ink")]:
        a.vline(x, 0, 15, c)
    for x, y in [(1, 1), (14, 1), (1, 14), (14, 14)]:
        a.px(x, y, "stone_l")
        a.px(x, y + 1, "gold_d")
    for y in range(16):
        for x in range(16):
            # 圆接宽笔：竖臂 x=8、横臂 y=7，肘部在 (8, 7)。
            d = min(
                abs(x - 8) if y <= 7 else ((x - 8) ** 2 + (y - 7) ** 2) ** 0.5,
                abs(y - 7) if x >= 8 else ((x - 8) ** 2 + (y - 7) ** 2) ** 0.5,
            )
            if d > 4.8:
                continue
            if d > 3.2:
                a.px(x, y, "gold_d" if d > 4.15 else "stone_d")
            elif d <= 0.35:
                a.px(x, y, "teal_l")
            elif d <= 1.05:
                a.px(x, y, "teal")
            elif d <= 2.05:
                a.px(x, y, "jade")
            else:
                a.px(x, y, "jade_d")
    # 出口方向箭纹：白亮折线自渠心指向右方。
    for i, c in enumerate(("teal_l", "foam", "ice", "ice")):
        a.px(10 + i, 4 + i, c)
        a.px(10 + i, 10 - i, c)
    a.px(14, 7, "ice")
    return a


def draw_belt_corner_right() -> Art:
    return _belt_corner_base()


def draw_belt_corner_left() -> Art:
    return _rotated(_belt_corner_base(), Image.Transpose.FLIP_LEFT_RIGHT)


DRAWERS = {
    "lingyan_a": draw_lingyan_a,
    "julingzhen": draw_julingzhen,
    "qingya_field": draw_qingya_field,
    "danlu": draw_danlu,
    "xiulian": draw_xiulian,
    "julingshi": draw_julingshi,
    "lingyan_b_dormant": draw_lingyan_b_dormant,
    "lingyan_b_awake": draw_lingyan_b_awake,
    "quanyan_dormant": draw_quanyan_dormant,
    "quanyan_awake": draw_quanyan_awake,
    "chiyang_field": draw_chiyang_field,
    "belt_right": draw_belt_right,
    "belt_down": draw_belt_down,
    "belt_left": draw_belt_left,
    "belt_up": draw_belt_up,
    "belt_right_right": draw_belt_corner_right,
    "belt_right_down": lambda: _rotated(draw_belt_corner_right(), Image.Transpose.ROTATE_270),
    "belt_right_left": lambda: _rotated(draw_belt_corner_right(), Image.Transpose.ROTATE_180),
    "belt_right_up": lambda: _rotated(draw_belt_corner_right(), Image.Transpose.ROTATE_90),
    "belt_left_left": draw_belt_corner_left,
    "belt_left_right": lambda: _rotated(draw_belt_corner_left(), Image.Transpose.ROTATE_180),
    "belt_left_down": lambda: _rotated(draw_belt_corner_left(), Image.Transpose.ROTATE_90),
    "belt_left_up": lambda: _rotated(draw_belt_corner_left(), Image.Transpose.ROTATE_270),
}
