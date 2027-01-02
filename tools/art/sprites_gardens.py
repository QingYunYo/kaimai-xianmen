"""青芽灵田与赤阳灵圃：贴地小菜畦，沿用青芽的六株微错落排布（38×48）。

灵田美术标准：六个种植位，三排各两株，整体是清楚的两列三排，只保留像素级
的轻微偏差：上排右株低一像素，中排两株各向畦心挪一步，下排右株高一像素，
上下排向两侧略微放开。不做大幅收腰或夸张的锯齿错位；后排先落笔，中排、
前排依次叠上，让每株的叶冠或花冠都保有可辨轮廓。
青芽以层叠叶片成株；赤阳的六朵花保留物品「赤阳花」原生五瓣圆冠，不拉伸，
六朵直接沿用上述六个青芽落点。只有最下面两朵从花脚露出带侧叶的绿茎，
接住根脚一小弯暖松土。整畦只铺苔地，前景压两块苔石。
赤阳及其他灵田的花株排布都以这套青芽六位为准，只替换本畦的植物特征。
"""
from __future__ import annotations

from functools import lru_cache

from PIL import Image

from pixel_kit import Art
from sprites_items import draw_chiyang_hua, draw_qingya_cao

GARDEN_SIZE = (38, 48)
STANDARD_PLANT_COUNT = 6
STANDARD_ROW_COUNTS = (2, 2, 2)

# 青芽六位：(叶幅宽, 高, 左上 x/y, 根土中心 x/y, 左右镜像)。
# 上一版排布原样保留：上排(2,0)/(20,1)，中排一起往畦心各挪一步到(3,12)/(19,12)，
# 下排右株略高为(20,22)、左株(3,23)。左右错开一像素，两列仍清晰可辨。
QINGYA_PLANTS = (
    (16, 24, 2, 0, 10, 24, True), (16, 23, 20, 1, 28, 24, False),
    (16, 23, 3, 12, 10, 35, False), (16, 23, 19, 12, 27, 35, True),
    (15, 19, 3, 23, 10, 42, True), (15, 19, 20, 22, 27, 41, False),
)
# 赤阳六朵直接用物品「赤阳花」的原生16×16花朵，不缩放不拉伸。
# (左上 x, 左上 y, 左右镜像)：六个左上角落点逐一沿用上一版青芽的六株：
# 上排(2,0)/(20,1)，中排(3,12)/(19,12)，下排(3,23)/(20,22)。中排稍近，其余微差一像素。
CHIYANG_BLOOMS = (
    (2, 0, False), (20, 1, True),
    (3, 12, True), (19, 12, False),
    (3, 23, False), (20, 22, True),
)
# 根脚跟着底排的花心走：左花略低、右花略高，各留一小弯暖松土。
CHIYANG_ROOTS = ((11, 42), (28, 41))
# 只有最下面两朵露茎：(根端 x/y, 花脚下起笔 y, ((分叶 y, 左 -1 / 右 +1), ...))。
# 底排两朵的绿茎各自从实际花脚向下长到土窝，两朵可见茎长相近。每三像素
# 轻摆一格，两像素粗的绿茎亮面朝左上，两片小叶分向左右，再以墨线收边。
_CHIYANG_STALKS = (
    (11, 43, 33, ((41, -1), (42, 1))),
    (28, 42, 32, ((40, -1), (41, 1))),
)

# 不规则的圆角菜畦边缘：上窄下宽，边沿有浅浅的叶团起伏，但保留整块田形。
_BED_OUTLINE = [
    (9, 24), (12, 24), (15, 25), (18, 24), (21, 25), (24, 24), (27, 24), (30, 25),
    (32, 26), (33, 28), (32, 30), (34, 32), (33, 34), (34, 36), (34, 38), (32, 40),
    (33, 42), (30, 43), (27, 43), (25, 44), (22, 43), (19, 44), (16, 43), (13, 44),
    (10, 43), (8, 42), (5, 42), (4, 40), (4, 38), (3, 36), (4, 34), (3, 32),
    (5, 30), (4, 28), (6, 26), (8, 25),
]


@lru_cache(maxsize=None)
def _qingya_icon(width: int, height: int) -> Image.Image:
    return draw_qingya_cao().img.resize((width, height), Image.Resampling.NEAREST)



def _stamp(a: Art, layer: Image.Image, x: int, y: int, *, flip: bool = False) -> None:
    imprint = layer.transpose(Image.Transpose.FLIP_LEFT_RIGHT) if flip else layer
    a.img.paste(imprint, (x, y), imprint)


def _tint_inside(a: Art, paint: Art) -> None:
    """只把明暗/肌理写在已有地皮上，轮廓线保持干净，不产生半透明像素。"""
    for y in range(a.height):
        for x in range(a.width):
            if a.opaque(x, y) and paint.opaque(x, y):
                a.img.putpixel((x, y), paint.img.getpixel((x, y)))


def _moss_floor() -> Art:
    bed = Art(*GARDEN_SIZE)
    bed.poly(_BED_OUTLINE, "moss")

    # 苔皮受左上来光：上沿偏左是暖绿亮斑，右缘和近处渐入深青。
    tones = Art(*GARDEN_SIZE)
    tones.ellipse(4, 25, 25, 34, "moss_l")
    tones.ellipse(6, 25, 17, 29, "moss_h")
    tones.ellipse(12, 28, 26, 35, "moss_l")
    tones.ellipse(24, 28, 35, 39, "moss_d")
    tones.ellipse(6, 37, 34, 44, "moss_d")
    tones.ellipse(11, 35, 25, 40, "moss")
    tones.ellipse(4, 34, 13, 39, "moss")
    _tint_inside(bed, tones)

    # 苔面不是一整片平涂：亮处有短绒，暗处有细小孔隙；只用固定色板上的像素。
    flecks = [
        (6, 28, "moss_l"), (7, 29, "moss_h"), (10, 27, "moss_h"), (14, 26, "moss_h"),
        (17, 27, "moss_l"), (20, 26, "moss_l"), (23, 27, "moss_l"), (27, 26, "moss_l"),
        (29, 28, "moss"), (8, 32, "moss_l"), (16, 31, "moss_l"), (19, 32, "moss_l"),
        (27, 31, "moss"), (31, 33, "moss_d"), (8, 36, "moss"), (12, 34, "moss_l"),
        (20, 34, "moss"), (23, 36, "moss"), (29, 35, "moss_d"), (30, 37, "moss_mid"),
        (10, 40, "moss_mid"), (14, 38, "moss_l"), (18, 38, "moss_l"), (22, 39, "moss"),
        (27, 38, "moss"), (31, 40, "moss_d"), (7, 41, "moss"), (12, 42, "moss_mid"),
        (16, 41, "moss"), (21, 42, "moss_mid"), (25, 41, "moss"), (29, 42, "moss_mid"),
        (9, 30, "moss_h"), (11, 29, "moss_l"), (13, 26, "moss_l"), (21, 28, "moss_h"),
        (5, 30, "moss_l"), (24, 26, "moss"), (7, 34, "moss_d"), (20, 37, "moss_l"),
        (26, 34, "moss_d"), (32, 36, "moss_d"), (33, 40, "moss_mid"), (17, 40, "moss_d"),
    ]
    for x, y, color in flecks:
        if bed.opaque(x, y):
            bed.px(x, y, color)
    bed.outline("ink")
    return bed


def _root_pocket(a: Art, cx: int, cy: int, half: int = 3, *, warm: bool = False) -> None:
    """只在植株根际翻开一小片松土，边缘让苔色参差渗入，不铺满整块田。"""
    soil = Art(*GARDEN_SIZE)
    soil.ellipse(cx - half, cy - 1, cx + half, cy + 2, "brown_d")
    soil.ellipse(cx - half + 1, cy, cx + half - 1, cy + 1, "brown")
    _tint_inside(a, soil)
    rim = "wood_l" if warm else "wood"
    for dx, dy, color in [(-half + 2, cy + 1, "brown_d"), (-3, cy + 2, rim), (1, cy + 2, "wood"),
                          (3, cy + 1, rim), (half - 2, cy + 1, "brown_d"), (5, cy, "brown_d")]:
        x, y = cx + dx, cy + dy
        if a.opaque(x, y):
            current = a.img.getpixel((x, y))
            if current[1] > current[0]:
                a.px(x, y, color)


def _fieldstone(a: Art, x: int, y: int, *, wide: bool = False) -> None:
    """一小块半埋苔中的溪石，只作菜畦前景的压角。"""
    stone = Art(11 if wide else 9, 7)
    if wide:
        stone.poly([(1, 4), (2, 2), (5, 1), (8, 1), (9, 3), (9, 4), (7, 5), (4, 6), (2, 5)], "ink")
        stone.poly([(2, 4), (3, 2), (5, 1), (8, 1), (8, 3), (7, 4), (4, 5)], "stone_d")
        stone.poly([(2, 3), (4, 2), (7, 1), (6, 3), (3, 4)], "stone")
        stone.line([(2, 3), (4, 2), (6, 2)], "stone_l")
        stone.px(3, 2, "moss_l")
        stone.px(4, 2, "moss_l")
        stone.px(7, 4, "slate")
        stone.px(2, 4, "slate_d")
    else:
        stone.poly([(1, 4), (2, 2), (4, 1), (6, 1), (7, 3), (7, 4), (5, 5), (3, 6), (1, 5)], "ink")
        stone.poly([(2, 3), (3, 2), (5, 1), (6, 2), (6, 4), (5, 4), (3, 5)], "stone_d")
        stone.poly([(2, 3), (3, 2), (5, 1), (5, 3), (3, 4)], "stone")
        stone.px(2, 3, "stone_l")
        stone.px(3, 2, "stone_l")
        stone.px(4, 2, "moss_l")
        stone.px(6, 4, "slate")
        stone.px(2, 4, "slate_d")
    a.img.paste(stone.img, (x, y), stone.img)


def _chiyang_stalks() -> Art:
    stalks = Art(*GARDEN_SIZE)
    for cx, root_y, start_y, joints in _CHIYANG_STALKS:
        for y in range(start_y, root_y + 1):
            x = cx + (1 if (y // 3) % 2 == 0 else 0)
            stalks.px(x, y, "leaf_l")
            stalks.px(x + 1, y, "leaf")
        for ly, side in joints:
            x = cx + (1 if (ly // 3) % 2 == 0 else 0)
            if side < 0:
                stalks.line([(x - 1, ly), (x - 2, ly - 1), (x - 3, ly - 1)], "leaf_l")
                stalks.px(x - 3, ly - 2, "leaf")
            else:
                stalks.line([(x + 2, ly), (x + 3, ly - 1), (x + 4, ly - 1)], "leaf_l")
                stalks.px(x + 4, ly - 2, "leaf")
    stalks.outline("ink")
    return stalks


def _grounded_bed(roots: tuple[tuple[int, int], ...], *, warm: bool) -> Art:
    a = _moss_floor()
    for root_x, root_y in roots:
        _root_pocket(a, root_x, root_y, warm=warm)
    # 左石略探出左边界，与右侧宽石一道把整块田的可见宽度撑满38像素。
    _fieldstone(a, -1, 41)
    _fieldstone(a, 28, 40, wide=True)
    return a


def draw_qingya_field() -> Art:
    """青芽灵田：上一版的两列微错落六株，叶面晨露、根脚一小弯松土。"""
    a = _grounded_bed(tuple((plant[4], plant[5]) for plant in QINGYA_PLANTS), warm=False)
    for width, height, sx, sy, _, _, flip in QINGYA_PLANTS:
        _stamp(a, _qingya_icon(width, height), sx, sy, flip=flip)
        if flip:
            a.px(sx + width // 3, sy + height // 4, "foam")
        elif width >= 12:
            a.px(sx + (width * 2) // 3, sy + height // 3, "ice")
    return a


def draw_chiyang_field() -> Art:
    """赤阳灵圃：原生六朵沿用上一版青芽排布，仅底排两朵露出绿茎，根脚带土。"""
    a = _grounded_bed(CHIYANG_ROOTS, warm=True)
    a.img.alpha_composite(_chiyang_stalks().img)
    flower = draw_chiyang_hua().img
    for sx, sy, flip in CHIYANG_BLOOMS:
        _stamp(a, flower, sx, sy, flip=flip)
    return a
