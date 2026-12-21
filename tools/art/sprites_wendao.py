"""问道台：青玉问心屏、五行灵根星点与两柱招贤灯。

38×48 RGBA，底心锚定；只从固定 54 色调色板逐像素取色，无随机、无半透明。
落成时消耗凡阶营造匣，自身不画实体匣子。
"""
from __future__ import annotations

import math
from pathlib import Path
import sys

from pixel_kit import Art

WENDAO_ID = "wendaotai"
WENDAO_NAME_ZH = "问道台"
WENDAO_SIZE = (38, 48)
WENDAO_ANCHOR = (19, 48)

# 五行灵根：木火土金水按相生次序顺时针环拱中央问心灯火。
# 每项为 (行名, 左上角 x, 左上角 y, 亮色, 辅色)。坐标是最终 38×48 的像素位置。
WENDAO_ROOT_MOTES = (
    ("木", 18, 15, "lime_l", "lime"),
    ("火", 23, 19, "peach", "red_l"),
    ("土", 21, 26, "gold_l", "amber"),
    ("金", 15, 26, "ice", "white"),
    ("水", 13, 19, "cyan_l", "cyan"),
)

# --------------------------------------------------------------------------
# 八角层台：青石台面、玉色镶边、暖光映照的正面石阶
# --------------------------------------------------------------------------
def _paint_dais(a: Art) -> None:
    # 须先画台身；顶面稍后覆盖其上半。
    body = [
        (3, 35), (2, 37), (2, 39), (3, 41), (5, 44), (7, 46),
        (30, 46), (32, 44), (34, 41), (35, 39), (35, 37), (34, 35),
    ]
    a.poly(body, "stone_d")
    # 台身下部收暗
    a.poly([(3, 42), (5, 45), (7, 46), (30, 46), (32, 45), (34, 42), (31, 45), (6, 45)], "slate_d")
    a.hline(7, 30, 46, "slate")
    # 正面腰线：玉色束带与嵌金小钉
    a.hline(5, 32, 43, "teal")
    a.hline(4, 33, 42, "stone")
    a.px(6, 42, "teal_l")
    a.px(9, 42, "stone_l")
    a.px(28, 42, "stone_l")
    a.px(31, 42, "teal_l")
    for x in (7, 9, 11, 26, 28, 30):
        a.px(x, 43, "gold" if x < 19 else "gold_d")
    # 台身左右斜面的暗边
    a.line([(3, 38), (4, 41), (6, 45)], "slate_d")
    a.line([(34, 38), (33, 41), (31, 45)], "slate_d")
    a.px(4, 40, "stone")
    a.px(5, 42, "stone")
    a.px(33, 40, "stone_d")
    a.px(6, 44, "teal")
    a.px(31, 44, "gold_d")

    # 顶面：宽展的八角青石盘
    top = [
        (10, 31), (27, 31), (32, 33), (34, 35), (35, 37), (35, 38),
        (33, 40), (4, 40), (2, 38), (2, 37), (3, 35), (5, 33),
    ]
    a.poly(top, "stone_d")
    # 外沿迎光：左上缘偏亮，右下缘偏冷暗
    a.line([(10, 31), (5, 33), (3, 35), (2, 37)], "stone_l")
    a.line([(11, 31), (6, 33), (4, 35), (3, 37)], "stone")
    a.px(9, 32, "teal_l")
    a.px(8, 32, "stone_h")
    a.px(5, 34, "stone_l")
    a.px(3, 37, "stone_l")
    a.line([(27, 31), (32, 33), (34, 35), (35, 37)], "stone_l")
    a.line([(26, 31), (31, 33), (33, 35), (34, 37)], "stone")
    a.hline(11, 26, 31, "stone")
    # 顶面内圈：下沉的半阶，用更深的板岩青承托玉屏
    inner = [
        (12, 32), (25, 32), (29, 34), (33, 37), (31, 39), (6, 39),
        (4, 37), (8, 34),
    ]
    a.poly(inner, "slate")
    a.line([(12, 32), (8, 34), (4, 37)], "teal")
    a.line([(13, 33), (9, 35), (6, 37)], "stone_d")
    a.line([(25, 32), (29, 34), (33, 37)], "slate_d")
    # 台面石纹与碎光
    for x, y, col in [
        (7, 35, "stone_d"), (9, 34, "stone"), (6, 36, "stone_d"),
        (30, 35, "stone_d"), (31, 36, "slate_d"), (29, 34, "stone_d"),
        (8, 38, "teal"), (10, 39, "stone_d"), (27, 39, "stone_d"),
        (29, 38, "teal"), (30, 39, "slate_d"), (6, 38, "stone_d"),
        (31, 38, "stone_d"), (7, 39, "slate_d"), (30, 38, "slate_d"),
    ]:
        a.px(x, y, col)
    # 前沿受光
    a.hline(6, 31, 39, "stone_l")
    a.hline(8, 29, 38, "stone")

    # 正面灯影：两盏灯的暖光落在台沿
    for x, y, col in [
        (4, 39, "stone_l"), (5, 38, "gold_d"), (6, 37, "amber"),
        (33, 39, "stone_l"), (32, 38, "gold_d"), (31, 37, "gold"),
    ]:
        a.px(x, y, col)

    _paint_stairs(a)


def _paint_stairs(a: Art) -> None:
    # 三级如意踏阶，自台面向下逐级放宽
    # 踏面（亮）与踢面（暗）交替，左右立边加暖金收口
    a.poly([(14, 39), (23, 39), (24, 41), (25, 44), (26, 46), (11, 46), (12, 44), (13, 41)], "slate_d")
    # 第一级
    a.rect(14, 39, 23, 39, "stone_l")
    a.rect(14, 40, 23, 40, "stone_d")
    a.hline(15, 22, 39, "stone_h")
    # 第二级
    a.rect(13, 41, 24, 41, "stone_l")
    a.rect(13, 42, 24, 42, "stone_d")
    a.hline(14, 23, 41, "stone_h")
    # 第三级
    a.rect(12, 43, 25, 43, "stone_l")
    a.rect(12, 44, 25, 44, "stone_d")
    a.rect(11, 45, 26, 45, "stone_l")
    a.rect(11, 46, 26, 46, "slate")
    a.hline(13, 24, 43, "stone_h")
    # 阶心嵌玉带：中轴一线玉色引路
    for x, y, col in [(18, 39, "teal_l"), (19, 39, "foam"), (18, 41, "foam"), (19, 41, "teal_l"),
                      (18, 43, "teal_l"), (19, 43, "foam"), (18, 45, "teal"), (19, 45, "teal_l")]:
        a.px(x, y, col)
    # 两侧石缘
    for y, xl, xr in [(39, 13, 24), (40, 13, 24), (41, 12, 25), (42, 12, 25),
                      (43, 11, 26), (44, 11, 26), (45, 10, 27), (46, 10, 27)]:
        a.px(xl, y, "stone" if y % 2 else "stone_d")
        a.px(xr, y, "stone_d" if y % 2 else "slate")
    # 暖金尘屑般的反光点在阶角
    for x, y, col in [(14, 42, "gold_d"), (23, 42, "amber"), (13, 44, "gold_d"), (24, 44, "gold"),
                      (12, 46, "amber"), (25, 46, "gold_d")]:
        a.px(x, y, col)


# --------------------------------------------------------------------------
# 问心玉屏：圆拱青玉牌首、深青内屏、五行灵根星点
# --------------------------------------------------------------------------
SCREEN_TOP_ROWS: dict[int, tuple[int, list[str]]] = {
    5: (16, ["teal_l", "foam", "foam", "teal_l", "teal_l", "teal"]),
    6: (14, ["teal_l", "foam", "foam", "foam", "teal_l", "teal_l", "teal", "teal", "teal", "jade"]),
    7: (13, ["teal_l", "foam", "foam", "foam", "teal_l", "teal_l", "teal_l", "teal_l", "teal", "teal", "jade", "jade"]),
    8: (12, ["teal_l", "teal_l", "foam", "foam", "teal_l", "teal_l", "teal_l", "teal_l", "teal_l", "teal", "teal", "teal", "jade", "jade"]),
    9: (11, ["teal_l", "teal_l", "foam", "foam", "teal_l", "teal_l", "teal_l", "teal_l", "teal_l", "teal_l", "teal", "teal", "teal", "jade", "jade", "jade"]),
    10: (10, ["teal_l", "teal_l", "foam", "foam", "teal_l", "teal_l", "teal_l", "teal_l", "teal_l", "teal_l", "teal_l", "teal_l", "teal", "teal", "teal", "jade", "jade", "jade"]),
}

# 内屏（宝光夜色）的逐行范围；底角收成圆弧。
WINDOW_ROWS: dict[int, tuple[int, int]] = {
    11: (16, 21),
    12: (14, 23),
    13: (13, 24),
    **{y: (13, 24) for y in range(14, 30)},
    30: (14, 23),
}

# 五行星轨：环心 (18.5, 21.5)、半径约 5.9 的细蓝星环，从五枚灵根光点背后穿过。
WENDAO_ORBIT_PIXELS = tuple(
    (x, y)
    for y, (x0, x1) in WINDOW_ROWS.items()
    for x in range(x0, x1 + 1)
    if abs(((x - 18.5) ** 2 + (y - 21.5) ** 2) ** 0.5 - 5.9) <= 0.45
)


def _paint_arch(a: Art) -> None:
    # 牌首拱顶
    for y, (x0, cols) in SCREEN_TOP_ROWS.items():
        for i, col in enumerate(cols):
            a.px(x0 + i, y, col)

    # 两侧玉柱（上段承拱顶，下段收向玉座）
    for y in range(11, 31):
        t = y - 11
        # 左柱迎光：外缘一线泛白，内缘沉入青玉暗部
        left_outer = "teal_l"
        if y in (11, 12, 15, 16, 22, 23):
            left_outer = "foam"
        left_mid = "teal_l" if t < 12 else "teal"
        left_inner = "teal" if t < 14 else "jade"
        a.px(10, y, left_outer)
        a.px(11, y, left_mid)
        a.px(12, y, left_inner)
        # 右柱背光：保留冷玉反光，不压成死黑
        right_outer = "teal_l" if t < 10 else ("teal" if t < 20 else "jade")
        right_mid = "teal" if t < 16 else "jade"
        right_inner = "jade" if t < 19 else "jade_d"
        a.px(27, y, right_outer)
        a.px(26, y, right_mid)
        a.px(25, y, right_inner)
        # 柱身雕一道细弦纹
        if y in (13, 20, 28):
            a.px(12, y, "jade_d")
            a.px(25, y, "deep")

    # 拱肩与立柱交接处的云纹暗线，强调牌面分层
    for x, y, col in [(11, 12, "teal"), (12, 11, "jade"), (26, 11, "jade_d"), (27, 12, "jade")]:
        a.px(x, y, col)

    # 内屏：宝蓝夜胎
    for y, (x0, x1) in WINDOW_ROWS.items():
        for x in range(x0, x1 + 1):
            col = "deep"
            if y <= 12:
                col = "jade_d"
            a.px(x, y, col)

    _paint_sill(a)
    _paint_crown(a)
    _paint_heart_light(a)


def _paint_sill(a: Art) -> None:
    """下闱玉座：镶金回云纹压住屏脚，与石台衔接。"""
    rows = {
        31: (10, ["teal_l", "foam", "teal_l", "teal_l", "teal_l", "teal_l", "teal_l", "teal_l", "teal_l", "teal_l", "teal_l", "teal_l", "teal_l", "teal_l", "teal", "teal", "jade", "jade"]),
        32: (10, ["teal_l", "teal_l", "teal_l", "teal_l", "teal", "teal", "teal", "teal_l", "teal_l", "teal_l", "teal_l", "teal", "teal", "teal", "teal", "jade", "jade", "jade_d"]),
        33: (11, ["teal_l", "teal", "teal", "teal", "teal", "teal", "jade", "jade", "jade", "jade", "jade", "jade", "jade", "jade", "jade_d", "jade_d"]),
        34: (12, ["teal", "jade", "jade", "jade", "jade_d", "jade_d", "jade_d", "jade_d", "jade_d", "jade_d", "jade_d", "deep", "deep", "deep"]),
    }
    for y, (x0, cols) in rows.items():
        for i, col in enumerate(cols):
            a.px(x0 + i, y, col)
    # 镶金回纹：两道相向卷云，中缀一颗小玉珠。
    for x, y, col in [
        (11, 32, "gold"), (12, 32, "gold_l"), (13, 32, "amber"), (14, 32, "gold_d"),
        (15, 33, "gold_d"), (16, 33, "gold"), (17, 33, "amber"),
        (18, 32, "gold_l"), (19, 32, "amber"),
        (20, 33, "amber"), (21, 33, "gold"), (22, 33, "gold_d"),
        (23, 32, "gold_d"), (24, 32, "amber"), (25, 32, "gold_l"), (26, 32, "gold_d"),
        (12, 33, "gold_d"), (25, 33, "gold_d"),
        (11, 31, "gold_l"), (12, 31, "amber"),
        (26, 31, "amber"), (25, 31, "gold"),
        (18, 34, "teal_l"), (19, 34, "teal"),
    ]:
        a.px(x, y, col)


# 琉璃金莲冠：三瓣莲焰，中心一点月白灯芯，压在拱顶正中。
CROWN_PIXELS: tuple[tuple[int, int, str], ...] = (
    # 中央高瓣（焰尖略向左上受光）
    (19, 2, "gold_l"),
    (18, 3, "gold_l"), (19, 3, "amber"),
    (18, 4, "gold_l"), (19, 4, "white"),
    (19, 5, "gold_l"),
    # 左瓣
    (16, 5, "amber"), (17, 5, "gold_l"),
    (15, 6, "amber"), (16, 6, "gold_l"), (17, 6, "gold_l"),
    (15, 7, "gold"), (16, 7, "amber"), (17, 7, "gold"),
    # 右瓣
    (21, 5, "gold"), (22, 5, "gold_d"),
    (21, 6, "amber"), (22, 6, "gold"), (23, 6, "gold_d"),
    (21, 7, "gold"), (22, 7, "amber"), (23, 7, "gold_d"),
    # 莲座金箍
    (16, 8, "gold_d"), (17, 8, "gold_l"), (18, 8, "amber"), (19, 8, "amber"), (20, 8, "gold_l"), (21, 8, "gold_d"),
    (18, 7, "amber"), (19, 7, "gold_l"), (20, 7, "gold"),
    # 冠沿垂珠
    (14, 8, "gold_l"), (24, 8, "gold"),
)


def _paint_crown(a: Art) -> None:
    for x, y, col in CROWN_PIXELS:
        a.px(x, y, col)


def _paint_heart_light(a: Art) -> None:
    """内屏：问心灯焰居中，五行灵根按相生次序环列。"""
    cx, cy = 18.5, 21.5
    for y, (x0, x1) in WINDOW_ROWS.items():
        for x in range(x0, x1 + 1):
            d = math.hypot(x - cx, y - cy)
            if d <= 2.6:
                a.px(x, y, "blue")
            elif d <= 4.7:
                a.px(x, y, "blue_d")
    # 星轨：宝蓝细环托起五行灵根，像一面悬在屏中的小型测灵盘。
    for x, y in WENDAO_ORBIT_PIXELS:
        a.px(x, y, "blue")
    # 中央灯焰
    flame = {
        18: {18: "gold_l", 19: "amber"},
        19: {17: "amber", 18: "gold_l", 19: "gold_l", 20: "amber"},
        20: {17: "gold_l", 18: "white", 19: "white", 20: "amber"},
        21: {17: "gold_l", 18: "white", 19: "white", 20: "gold_l"},
        22: {17: "amber", 18: "white", 19: "gold_l", 20: "amber"},
        23: {17: "gold", 18: "gold_l", 19: "gold_l", 20: "amber"},
        24: {18: "amber", 19: "amber"},
        25: {18: "gold", 19: "amber"},
    }
    for y, cols in flame.items():
        for x, col in cols.items():
            a.px(x, y, col)
    # 五行灵根星点：每枚 2×2，左上受光、右下略沉，像悬在镜中的小灯。
    for _name, x, y, bright, assist in WENDAO_ROOT_MOTES:
        a.px(x, y, bright)
        a.px(x + 1, y, bright)
        a.px(x, y + 1, assist)
        a.px(x + 1, y + 1, assist)
        if _name == "木":
            a.px(x + 1, y + 1, "lime")
        elif _name == "火":
            a.px(x + 1, y, "red_l")
        elif _name == "土":
            a.px(x + 1, y + 1, "amber")
        elif _name == "金":
            a.px(x + 1, y + 1, "ice")
        elif _name == "水":
            a.px(x + 1, y + 1, "cyan")


# --------------------------------------------------------------------------
# 两柱矮灯：青玉灯楼、莲瓣宝顶、暖金透光笼
# --------------------------------------------------------------------------
def _paint_lantern(a: Art, cx: int) -> None:
    """一盏立在小八角玉座上的矮灯柱，cx 为灯芯中线。"""
    # 宝顶灯刹
    a.px(cx, 15, "gold_l")
    # 青玉小檐：上收下展，檐角镀金上翘
    for dx, col in [(-1, "teal_l"), (0, "foam"), (1, "teal")]:
        a.px(cx + dx, 16, col)
    for dx, col in [(-2, "teal_l"), (-1, "foam"), (0, "teal_l"), (1, "teal_l"), (2, "teal")]:
        a.px(cx + dx, 17, col)
    for dx, col in [(-3, "amber"), (-2, "teal_l"), (-1, "foam"), (0, "teal_l"), (1, "teal_l"), (2, "jade"), (3, "amber")]:
        a.px(cx + dx, 18, col)
    # 灯笼上沿的鎏金压条
    for dx, col in [(-2, "gold_l"), (-1, "gold_l"), (0, "amber"), (1, "gold"), (2, "gold_d")]:
        a.px(cx + dx, 19, col)
    # 透光暖笼：正中一线月白灯芯，金黄向两侧渐暗
    glow_rows = {
        20: ["gold", "amber", "gold_l", "gold_l", "gold_d"],
        21: ["gold_l", "gold_l", "white", "gold_l", "gold"],
        22: ["gold_l", "gold_l", "white", "gold_l", "gold"],
        23: ["gold", "gold_l", "gold_l", "amber", "gold_d"],
        24: ["gold", "amber", "gold_l", "gold", "gold_d"],
    }
    for y, cols in glow_rows.items():
        for dx, col in zip(range(-2, 3), cols):
            a.px(cx + dx, y, col)
    # 下沿鎏金托盘与莲瓣承托
    for dx, col in [(-2, "gold"), (-1, "amber"), (0, "gold_l"), (1, "amber"), (2, "gold_d")]:
        a.px(cx + dx, 25, col)
    for dx, col in [(-2, "teal"), (-1, "teal_l"), (0, "teal"), (1, "teal"), (2, "jade_d")]:
        a.px(cx + dx, 26, col)
    # 青玉灯柱：左缘反光，右缘沉入玉青
    shaft = {
        27: ["foam", "teal_l", "jade"],
        28: ["teal_l", "teal", "jade"],
        29: ["teal_l", "teal_l", "jade"],
        30: ["gold_l", "amber", "gold_d"],
        31: ["foam", "teal_l", "jade"],
        32: ["teal_l", "teal", "jade"],
        33: ["teal", "jade", "jade_d"],
    }
    for y, cols in shaft.items():
        for dx, col in zip((-1, 0, 1), cols):
            a.px(cx + dx, y, col)
    # 小玉座：上五下七，受灯光映照泛出暖冷交界的玉色
    foot = {
        34: (-2, ["teal_l", "foam", "teal_l", "teal", "jade"]),
        35: (-2, ["stone_l", "foam", "teal_l", "teal", "jade"]),
        36: (-3, ["stone", "stone_l", "teal_l", "teal_l", "teal", "jade", "jade_d"]),
        37: (-3, ["slate", "stone_d", "stone_d", "teal", "teal", "jade", "jade_d"]),
    }
    for y, (dx0, cols) in foot.items():
        for i, col in enumerate(cols):
            a.px(cx + dx0 + i, y, col)


# 描边之后点上的浮光：灯柱上飘的暖烬与玉冠旁两点冷萤，不参与实体轮廓。
WENDAO_SPARKS: tuple[tuple[int, int, str], ...] = (
    (3, 12, "amber"), (1, 9, "gold"), (7, 11, "gold_d"),
    (34, 12, "gold_l"), (36, 9, "amber"), (30, 11, "gold_d"),
    (11, 4, "cyan_l"), (27, 3, "cyan"), (9, 8, "teal"),
)


def draw_wendaotai() -> Art:
    a = Art(*WENDAO_SIZE)
    _paint_dais(a)
    _paint_arch(a)
    _paint_lantern(a, 5)
    _paint_lantern(a, 32)
    a.outline("ink")
    for x, y, col in WENDAO_SPARKS:
        a.px(x, y, col)
    return a


if __name__ == "__main__":
    out = draw_wendaotai()
    if len(sys.argv) > 1:
        out.save(Path(sys.argv[1]))
