#!/usr/bin/env python3
"""从已落盘的美术包文件生成预览：总览接触表、灵田详图、地貌拼图（1×/2×）、M3-alpha 新材检视稿、r13 问道台检视稿与 r15 五行司职检视稿。

可单独运行：
    python tools/art/build_contact_sheet.py [inkvein_v1 或绝对路径]
或被 build_art.py 作为函数调用（build_previews）。
预览中的中文仅用于浏览，字体走系统字体回退，不进入游戏包资产。
"""
from __future__ import annotations

import json
import sys
from collections import Counter
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))
from pixel_kit import PALETTE  # noqa: E402

# 预览配色（取自游戏固定调色板）
BG = (10, 23, 29)
PANEL = (15, 34, 41)
PANEL_2 = (19, 43, 50)
BORDER = (28, 59, 67)
TITLE = (241, 234, 215)
TEXT = (207, 199, 174)
DIM = (110, 164, 151)
ACCENT = (72, 179, 166)
GOLD = (223, 163, 69)


def _font(size: int, bold: bool = False):
    candidates = [
        r"C:\Windows\Fonts\msyhbd.ttc" if bold else r"C:\Windows\Fonts\msyh.ttc",
        r"C:\Windows\Fonts\msyh.ttc",
        r"C:\Windows\Fonts\simhei.ttf",
        r"C:\Windows\Fonts\segoeui.ttf",
        r"C:\Windows\Fonts\arial.ttf",
    ]
    for c in candidates:
        if Path(c).exists():
            try:
                return ImageFont.truetype(c, size)
            except Exception:
                continue
    return ImageFont.load_default()


def _tw(font, text: str) -> int:
    try:
        box = font.getbbox(text)
        return int(box[2] - box[0])
    except Exception:
        return int(font.getlength(text)) if hasattr(font, "getlength") else len(text) * 6


def _center_text(draw: ImageDraw.ImageDraw, cx: int, y: int, text: str, font, fill) -> None:
    draw.text((cx - _tw(font, text) // 2, y), text, font=font, fill=fill)


def _sprite(sheet: Image.Image, src_path: Path, x: int, y: int, scale: int) -> tuple[int, int]:
    im = Image.open(src_path).convert("RGBA")
    out = im.resize((im.width * scale, im.height * scale), Image.Resampling.NEAREST)
    sheet.paste(out, (x, y), out)
    return out.size


def _draw_contact_sheet(pack_dir: Path, manifest: dict) -> Path:
    W, H = 1200, 1000
    sheet = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(sheet)

    f_title = _font(30, bold=True)
    f_sub = _font(14)
    f_sec = _font(17, bold=True)
    f_sec_en = _font(12)
    f_name = _font(13)
    f_id = _font(11)
    f_item_id = _font(10)
    f_dim = _font(9)
    f_small = _font(11)

    # 顶部标题区
    d.text((36, 26), "墨脉灵卷 · 青岚初稿", font=f_title, fill=TITLE)
    d.text((36, 68), "inkvein_v1  ·  Ink-vein art pack  ·  16 px  ·  54-color fixed palette  ·  M3-alpha r17 preview", font=f_sub, fill=DIM)
    pill = "ORIGINAL  ·  NO 3RD-PARTY ASSETS"
    pw = _tw(f_id, pill) + 24
    d.rounded_rectangle((W - 36 - pw, 34, W - 36, 34 + 26), radius=6, fill=PANEL_2, outline=BORDER)
    d.text((W - 36 - pw + 12, 40), pill, font=f_id, fill=ACCENT)

    def section(x: int, y: int, w: int, h: int, zh: str, en: str) -> None:
        d.rounded_rectangle((x, y, x + w, y + h), radius=10, fill=PANEL, outline=BORDER, width=1)
        d.text((x + 18, y + 12), zh, font=f_sec, fill=TITLE)
        d.text((x + 18 + _tw(f_sec, zh) + 10, y + 17), en, font=f_sec_en, fill=DIM)

    # A. 建筑与药圃（17 件，9×2；末三位为 r15 天工阁、青芽灵田、赤阳灵田）
    sx, sy, sw, sh = 36, 104, W - 72, 372
    section(sx, sy, sw, sh, "建筑 · 十七个 ID 共十五张图", "STRUCTURES & GARDENS / M3-alpha r17 — all 38×48 px, bottom-center anchors")
    cells = manifest["assets"]["structures"]
    cols = 9
    inner_x = sx + 16
    cell_w = (sw - 32) // cols
    plate_w = cell_w - 12
    for i, ent in enumerate(cells):
        col, row = i % cols, i // cols
        cx = inner_x + col * cell_w + cell_w // 2
        cy_top = sy + 44 + row * 156
        p = pack_dir / ent["path"]
        im = Image.open(p).convert("RGBA")
        out = im.resize((im.width * 2, im.height * 2), Image.Resampling.NEAREST)
        # 底板与描边
        left = cx - plate_w // 2
        d.rounded_rectangle((left, cy_top - 2, left + plate_w, cy_top + 142), radius=6, fill=PANEL_2, outline=(25, 54, 62))
        sheet.paste(out, (cx - out.width // 2, cy_top + (112 - out.height) // 2), out)
        _center_text(d, cx, cy_top + 114, ent["name_zh"], f_name, TEXT)
        _center_text(d, cx, cy_top + 131, ent["id"], f_id, DIM)
        # 尺寸角标
        dim_txt = f"{im.width}×{im.height}"
        d.text((left + 5, cy_top + 2), dim_txt, font=f_dim, fill=(74, 124, 121))

    # B. 灵渠四向（左） + 物品（右）
    by = 492
    bh = 182
    left_x, left_w = 36, 300
    right_x, right_w = 352, 812
    section(left_x, by, left_w, bh, "灵渠 · 四向", "BELTS / G1 — 16×16 arrows")
    belts = manifest["assets"]["belts"]
    bw_cell = (left_w - 36) // 4
    for i, ent in enumerate(belts):
        cx = left_x + 18 + i * bw_cell + bw_cell // 2
        p = pack_dir / ent["path"]
        out = Image.open(p).convert("RGBA").resize((64, 64), Image.Resampling.NEAREST)
        sheet.paste(out, (cx - 32, by + 54), out)
        _center_text(d, cx, by + 126, ent["name_zh"], f_name, TEXT)
        _center_text(d, cx, by + 145, ent["id"], f_id, DIM)

    section(right_x, by, right_w, bh, "物品 · 十一件", "ITEMS / M3-alpha r15 — 16×16 RGBA, 4× preview")
    items = manifest["assets"]["items"]
    iw_cell = (right_w - 24) // len(items)
    for i, ent in enumerate(items):
        cx = right_x + 12 + i * iw_cell + iw_cell // 2
        p = pack_dir / ent["path"]
        out = Image.open(p).convert("RGBA").resize((64, 64), Image.Resampling.NEAREST)
        sheet.paste(out, (cx - 32, by + 54), out)
        _center_text(d, cx, by + 126, ent["name_zh"], f_name, TEXT)
        _center_text(d, cx, by + 145, ent["id"], f_item_id, DIM)

    # C. 地貌 16 格（8×2，3× 预览）
    ty, th = 690, 224
    section(36, ty, W - 72, th, "地貌 · 十六格", "TERRAIN / G3 — 16×16 opaque tiles, atlas 128×32, 3× preview")
    atlas = Image.open(pack_dir / manifest["assets"]["terrain"]["atlas"]).convert("RGBA")
    tiles = manifest["assets"]["terrain"]["tiles"]
    tcells = 8
    tinner_x = 36 + 16
    tcell_w = (W - 72 - 32) // tcells
    for i, t in enumerate(tiles):
        col, row = i % tcells, i // tcells
        cx = tinner_x + col * tcell_w + tcell_w // 2
        top = ty + 46 + row * 84
        r = t["rect"]
        tile = atlas.crop((r[0], r[1], r[0] + r[2], r[1] + r[3])).resize((48, 48), Image.Resampling.NEAREST)
        # 背板衬底，避免透明或暗色贴边看不清
        d.rectangle((cx - 28, top - 4, cx + 28, top + 52), fill=BG, outline=BORDER)
        sheet.paste(tile, (cx - 24, top), tile)
        _center_text(d, cx, top + 54, t["id"], f_id, TEXT)

    # 底部脚注
    foot = "Original procedural pixel art generated in-repo · LicenseRef-Project-Original · see art/README.md"
    d.text((36, 942), foot, font=f_small, fill=DIM)
    rt = "M3-alpha r17 art pack — 17 IDs / 15 sprites · 11 items · 16 terrain tiles"
    d.text((W - 36 - _tw(f_small, rt), 942), rt, font=f_small, fill=GOLD)
    d.line((36, 932, W - 36, 932), fill=BORDER, width=1)

    out_path = pack_dir / "previews/contact_sheet.png"
    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path, format="PNG", optimize=False)
    return out_path


def _draw_map_preview(pack_dir: Path) -> tuple[Path, Path]:
    atlas_path = pack_dir / "terrain/terrain_atlas.png"
    layout_path = pack_dir / "terrain/terrain_layout.json"
    atlas = Image.open(atlas_path).convert("RGBA")
    layout = json.loads(layout_path.read_text(encoding="utf-8"))
    cols, rows = layout["map_size"]
    ts = int(layout["tile_size"])
    tiles = {t["index"]: t["rect"] for t in layout["tiles"]}
    grid = layout["grid"]
    out = Image.new("RGB", (cols * ts, rows * ts), BG)
    for y in range(rows):
        for x in range(cols):
            idx = grid[y][x]
            if idx not in tiles:
                raise ValueError(f"grid cell ({x},{y}) references unknown tile {idx}")
            l, t, w, h = tiles[idx]
            if (w, h) != (ts, ts):
                raise ValueError(f"tile {idx} rect size mismatch: {(w, h)}")
            out.paste(atlas.crop((l, t, l + ts, t + ts)).convert("RGB"), (x * ts, y * ts))
    p1 = pack_dir / "previews/terrain_map.png"
    p2 = pack_dir / "previews/terrain_map_2x.png"
    p1.parent.mkdir(parents=True, exist_ok=True)
    out.save(p1, format="PNG", optimize=False)
    out.resize((cols * ts * 2, rows * ts * 2), Image.Resampling.NEAREST).save(p2, format="PNG", optimize=False)
    return p1, p2


def _draw_garden_preview(pack_dir: Path, manifest: dict) -> Path:
    """两片灵田的 8× 像素检视稿：原画直接落在真实的环谷草地瓦片上，不重绘、不补帧。"""
    W, H = 1160, 720
    BG_RGB = (10, 23, 29)
    sheet = Image.new("RGB", (W, H), BG_RGB)
    d = ImageDraw.Draw(sheet)
    f_title, f_sub = _font(34, bold=True), _font(16)
    f_name, f_meta, f_cap = _font(28, bold=True), _font(12), _font(15)
    d.text((40, 30), "两片灵田 · 野生与人工共用", font=f_title, fill=TITLE)
    d.text((40, 82), "墨青灵脉 / 像素检视稿 r17  ·  38×48 px  ·  8× 最近邻放大  ·  背景取自环谷真实草地瓦片", font=f_sub, fill=DIM)
    d.line((40, 112, W - 40, 112), fill=BORDER, width=1)

    atlas = Image.open(pack_dir / manifest["assets"]["terrain"]["atlas"]).convert("RGBA")
    tiles = {t["id"]: tuple(t["rect"]) for t in manifest["assets"]["terrain"]["tiles"]}
    entries = [
        ("qingya_field", "青芽灵田", "QINGYA FIELD  /  cool jade sprouts", "青竹矮篱 · 松软土垄 · 七株带露心形青芽", ACCENT),
        ("chiyang_field", "赤阳灵田", "CHIYANG GARDEN  /  warm vermilion blooms", "青竹矮篱 · 六片油绿大叶 · 三朵金蕊赤瓣灵花", GOLD),
    ]
    for index, (sid, name, en, caption, accent) in enumerate(entries):
        px = 40 + index * 560
        py, pw, ph = 132, 520, 540
        d.rounded_rectangle((px, py, px + pw, py + ph), radius=12, fill=PANEL, outline=BORDER, width=1)
        d.text((px + 30, py + 22), name, font=f_name, fill=TITLE)
        tw = _tw(f_meta, en)
        d.text((px + pw - 30 - tw, py + 36), en, font=f_meta, fill=accent)
        d.line((px + 30, py + 66, px + 90, py + 66), fill=accent, width=2)

        # 原生 40×50 小场景：真实地貌瓦片 + 建筑原画，随后整体最近邻放大。
        native = Image.new("RGBA", (40, 50), (0, 0, 0, 0))
        meadow = ("meadow_a", "meadow_b", "meadow_c")
        for ty in range(0, 50, 16):
            for tx in range(0, 40, 16):
                tid = meadow[((tx // 16) * 5 + (ty // 16) * 3 + index) % len(meadow)]
                l, t, w, h = tiles[tid]
                native.alpha_composite(atlas.crop((l, t, l + w, t + h)), (tx, ty))
        path = next(e["path"] for e in manifest["assets"]["structures"] if e["id"] == sid)
        sprite = Image.open(pack_dir / path).convert("RGBA")
        native.alpha_composite(sprite, ((40 - sprite.width) // 2, (50 - sprite.height) // 2))
        enlarged = native.resize((320, 400), Image.Resampling.NEAREST)
        sx, sy = px + (pw - 320) // 2, py + 82
        sheet.paste(enlarged.convert("RGB"), (sx, sy))
        d.rectangle((sx - 1, sy - 1, sx + 320, sy + 400), outline=BORDER, width=1)
        d.text((px + 30, py + 496), caption, font=f_cap, fill=TEXT)

    d.line((40, 690, W - 40, 690), fill=BORDER, width=1)
    d.text((40, 699), "同源原画：sprites/buildings/qingya_lingpu.png · chiyang_lingpu.png", font=f_cap, fill=DIM)
    rt = "38×48 · bottom-center anchor · original in-repo pixel art"
    d.text((W - 40 - _tw(f_cap, rt), 699), rt, font=f_cap, fill=GOLD)
    out_path = pack_dir / "previews/gardens.png"
    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path, format="PNG", optimize=False)
    return out_path


def _draw_m3_preview(pack_dir: Path, manifest: dict) -> Path:
    """M3-alpha r12 专用检视稿：四味新物品 8× 放大，两方新药圃以真实草地 8× 呈现并附说明。"""
    W, H = 1280, 1000
    sheet = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(sheet)
    f_title, f_sub = _font(32, bold=True), _font(15)
    f_sec, f_meta = _font(21, bold=True), _font(12)
    f_name, f_id, f_desc = _font(25, bold=True), _font(12), _font(14)
    f_gname, f_gen, f_gsmall = _font(30, bold=True), _font(11), _font(11)

    d.text((40, 24), "M3-alpha · 筑基新篇", font=f_title, fill=TITLE)
    d.text((40, 72), "墨脉灵卷 / inkvein_v1 r12  ·  原创程序像素增量包  ·  固定 54 色调色板  ·  无外图、无第三方素材", font=f_sub, fill=DIM)
    pill = "M3-ALPHA  ·  ORIGINAL PIXEL ART"
    pw = _tw(f_meta, pill) + 24
    d.rounded_rectangle((W - 40 - pw, 34, W - 40, 60), radius=6, fill=PANEL_2, outline=BORDER)
    d.text((W - 40 - pw + 12, 41), pill, font=f_meta, fill=ACCENT)
    d.line((40, 108, W - 40, 108), fill=BORDER, width=1)

    # A. 四味新材：每味独立卡片，上为 8× 最近邻放大，下为名称、ID 与画面/用途说明。
    d.text((40, 122), "新材 · 四味", font=f_sec, fill=TITLE)
    meta = "16×16 RGBA  ·  透明底  ·  8× 放大检视"
    d.text((W - 40 - _tw(f_meta, meta), 131), meta, font=f_meta, fill=DIM)
    cards = [
        ("peiyuan_dan", "培元丹", (111, 214, 193),
         ["青玉丹丸 · 鎏金月牙", "筑基日常丹 · 每颗 +25 修为"]),
        ("xuanyin_shen", "玄阴参", (183, 160, 235),
         ["冷紫弯弧参根 · 冰青双叶", "冷星灵光 · 玄阴灵田所产"]),
        ("zixia_zhi", "紫霞芝", (220, 154, 224),
         ["金边层叠紫云芝 · 弯柄金足", "紫霞芝盖 · 紫霞灵田所产"]),
        ("ningjin_dan", "凝金丹", (255, 215, 132),
         ["白热金核 · 八向日轮金芒", "筑基→金丹破境丹 · 最高规格"]),
    ]
    cy, ch, gap = 158, 270, 16
    cw = (W - 80 - gap * 3) // 4
    for i, (iid, name, accent, lines) in enumerate(cards):
        x = 40 + i * (cw + gap)
        d.rounded_rectangle((x, cy, x + cw, cy + ch), radius=10, fill=PANEL, outline=BORDER, width=1)
        icon = Image.open(pack_dir / "sprites/items" / f"{iid}.png").convert("RGBA")
        big = icon.resize((128, 128), Image.Resampling.NEAREST)
        ix, iy = x + (cw - 128) // 2, cy + 16
        d.rounded_rectangle((ix - 14, iy - 6, ix + 142, iy + 132), radius=12, fill=BG, outline=(25, 54, 62))
        sheet.paste(big, (ix, iy), big)
        _center_text(d, x + cw // 2, cy + 158, name, f_name, accent)
        _center_text(d, x + cw // 2, cy + 193, iid, f_id, DIM)
        for j, line in enumerate(lines):
            _center_text(d, x + cw // 2, cy + 218 + j * 22, line, f_desc, TEXT)

    # B. 两方新灵田：真实环谷草地 + 已落盘原画，整体 8×；右侧为阶段、产物与外观说明。
    d.text((40, 448), "新灵田 · 两方", font=f_sec, fill=TITLE)
    meta = "38×48 RGBA  ·  底心锚点 [19,48]  ·  真实草地 8× 放大检视"
    d.text((W - 40 - _tw(f_meta, meta), 457), meta, font=f_meta, fill=DIM)
    atlas = Image.open(pack_dir / manifest["assets"]["terrain"]["atlas"]).convert("RGBA")
    tiles = {t["id"]: tuple(t["rect"]) for t in manifest["assets"]["terrain"]["tiles"]}
    gardens = [
        ("xuanyin_field", "玄阴灵田", "XUANYIN FIELD / moonlit ginseng", (183, 160, 235),
         ["首位弟子筑基后开放", "野生灵田 · 产出玄阴参", "六株冷紫参根 · 半埋土中", "每株一圈翻松暖土", "只露上半参肩 · 冰青短芽", "三排两列 · 细微交错", "月露苔畦 · 无盆无檐"]),
        ("zixia_field", "紫霞灵田", "ZIXIA FIELD / twilight reishi", (255, 196, 122),
         ["首位弟子筑基后开放", "野生灵田 · 产出紫霞芝", "紫霞层叠云芝 · 金铜镶边", "大云盖叠小芝瓣", "短柄金足 · 桃金霞光", "暮绿苔畦 · 无盆无檐", "贴地融于深绿草地"]),
    ]
    gy, gh, ggap = 484, 468, 24
    gw = (W - 80 - ggap) // 2
    for i, (sid, name, en, accent, lines) in enumerate(gardens):
        gx = 40 + i * (gw + ggap)
        d.rounded_rectangle((gx, gy, gx + gw, gy + gh), radius=12, fill=PANEL, outline=BORDER, width=1)
        native = Image.new("RGBA", (40, 50), (0, 0, 0, 0))
        meadow = ("meadow_a", "meadow_b", "meadow_c")
        for ty in range(0, 50, 16):
            for tx in range(0, 40, 16):
                tid = meadow[((tx // 16) * 5 + (ty // 16) * 3 + i + 1) % len(meadow)]
                l, t, w, h = tiles[tid]
                native.alpha_composite(atlas.crop((l, t, l + w, t + h)), (tx, ty))
        path = next(e["path"] for e in manifest["assets"]["structures"] if e["id"] == sid)
        sprite = Image.open(pack_dir / path).convert("RGBA")
        native.alpha_composite(sprite, ((40 - sprite.width) // 2, (50 - sprite.height) // 2))
        enlarged = native.resize((320, 400), Image.Resampling.NEAREST).convert("RGB")
        ix, iy = gx + 24, gy + 44
        sheet.paste(enlarged, (ix, iy))
        d.rectangle((ix - 1, iy - 1, ix + 320, iy + 400), outline=BORDER, width=1)
        tx0 = gx + 368
        d.text((tx0, gy + 54), name, font=f_gname, fill=accent)
        d.text((tx0, gy + 100), en, font=f_gen, fill=accent)
        d.line((tx0, gy + 124, tx0 + 56, gy + 124), fill=accent, width=2)
        for j, line in enumerate(lines):
            d.text((tx0, gy + 146 + j * 26), line, font=f_desc, fill=TITLE if j < 2 else TEXT)
        d.text((tx0, gy + 420), "38×48 RGBA · anchor [19,48]", font=f_gsmall, fill=DIM)

    d.line((40, 966, W - 40, 966), fill=BORDER, width=1)
    d.text((40, 976), "新增图像由 tools/art/sprites_m3.py 与 sprites_m3_fields.py 逐像素生成；r12 仅重绘玄阴灵田，余图保留。", font=f_gsmall, fill=DIM)
    rt = "M3-alpha r12 — redrawn xuanyin_field · 4 new items · 2 new gardens"
    d.text((W - 40 - _tw(f_gsmall, rt), 976), rt, font=f_gsmall, fill=GOLD)
    out_path = pack_dir / "previews/m3-alpha.png"
    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path, format="PNG", optimize=False)
    return out_path


def _draw_wendao_preview(pack_dir: Path, manifest: dict) -> Path:
    """r13 问道台检视稿：已落盘原图 1×/3×/10× 最近邻放大，附造型、五行灵根与实取色板注释。"""
    W, H = 1280, 920
    sheet = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(sheet)
    f_title, f_sub = _font(30, bold=True), _font(14)
    f_meta, f_small = _font(12), _font(11)
    f_hero, f_ben, f_sub2 = _font(34, bold=True), _font(15), _font(16)
    f_sec, f_cue, f_body = _font(20, bold=True), _font(15, bold=True), _font(14)
    f_root, f_gnames = _font(14, bold=True), _font(10)

    d.text((40, 24), "M3-alpha · r13 新材检视", font=f_title, fill=TITLE)
    d.text((40, 72), "墨脉灵卷 / inkvein_v1 r13  ·  问道台原创程序像素  ·  固定 54 色调色板  ·  无外图、无第三方素材", font=f_sub, fill=DIM)
    pill = "R13  ·  WENDAO PLATFORM"
    pw = _tw(f_meta, pill) + 24
    d.rounded_rectangle((W - 40 - pw, 34, W - 40, 60), radius=6, fill=PANEL_2, outline=BORDER)
    d.text((W - 40 - pw + 12, 41), pill, font=f_meta, fill=GOLD)
    d.line((40, 108, W - 40, 108), fill=BORDER, width=1)

    sprite_path = pack_dir / "sprites/buildings/wendaotai.png"
    original = Image.open(sprite_path).convert("RGBA")
    pixels = list(original.getdata())
    opaque = [px[:3] for px in pixels if px[3] == 255]
    used = Counter(opaque)
    used_names = {tuple(v): k for k, v in PALETTE.items()}

    # A. 左卡：10× 主检视 + 1× 原寸 + 3× 小尺寸实读，均从已落盘 RGBA 以最近邻放大。
    d.rounded_rectangle((40, 140, 680, 856), radius=12, fill=PANEL, outline=BORDER, width=1)
    d.text((68, 163), "问道台", font=f_hero, fill=TITLE)
    badge = "STRUCTURE  ·  wendaotai"
    bw = _tw(f_meta, badge) + 22
    d.rounded_rectangle((652 - bw, 176, 652, 202), radius=6, fill=PANEL_2, outline=(38, 92, 97))
    d.text((652 - bw + 11, 183), badge, font=f_meta, fill=ACCENT)
    d.text((68, 213), "青玉拱屏 · 五行星轨 · 双灯石台", font=f_sub2, fill=ACCENT)

    stage = (64, 254, 492, 772)
    d.rounded_rectangle(stage, radius=12, fill=BG, outline=(25, 54, 62), width=1)
    hero = original.resize((380, 480), Image.Resampling.NEAREST)
    sheet.paste(hero, (88, 270), hero)
    _center_text(d, 278, 788, "10× 最近邻放大 · 直接读取已落盘 RGBA", f_small, DIM)

    _center_text(d, 582, 270, "原寸 · 1×", f_root, ACCENT)
    d.rounded_rectangle((525, 294, 639, 358), radius=8, fill=BG, outline=BORDER, width=1)
    sheet.paste(original, (563, 302), original)
    _center_text(d, 582, 378, "小尺寸 · 3×", f_root, ACCENT)
    d.rounded_rectangle((504, 404, 660, 564), radius=10, fill=BG, outline=BORDER, width=1)
    small = original.resize((114, 144), Image.Resampling.NEAREST)
    sheet.paste(small, (525, 412), small)

    stats = [
        (f"{original.width}×{original.height} px  ·  RGBA", GOLD),
        (f"实心像素 {len(opaque)}  ·  实取 {len(used)} 色", TEXT),
        ("透明底  ·  alpha 仅 0 / 255", TEXT),
        ("实体底心锚 [19,48]", ACCENT),
    ]
    for j, (text, color) in enumerate(stats):
        _center_text(d, 582, 596 + j * 26, text, f_meta, color)

    # B. 右卡：名称、用途与造型注释。
    rx0, rx1 = 728, 1212
    d.rounded_rectangle((700, 140, 1240, 856), radius=12, fill=PANEL, outline=BORDER, width=1)
    d.text((rx0, 162), "问道 · 测灵招贤", font=f_title, fill=GOLD)
    d.text((rx0, 207), "WENDAO PLATFORM  /  original pixel structure", font=f_meta, fill=ACCENT)
    d.line((rx0, 235, rx0 + 56, 235), fill=GOLD, width=2)
    d.text((rx0, 250), "原创青玉登问台：以星轨测灵根，以灯火照问心。", font=f_body, fill=TITLE)
    d.text((rx0, 276), "落成时消耗凡阶营造匣；建筑本体不绘实体匣。", font=f_body, fill=TEXT)
    d.text((rx0, 302), "不使用可读文字、不求西式神殿柱廊，独立于旧建筑。", font=f_body, fill=TEXT)
    d.line((rx0, 342, rx1, 342), fill=BORDER, width=1)

    d.text((rx0, 358), "识读要点", font=f_sec, fill=TITLE)
    d.text((rx1 - _tw(f_meta, "FORM NOTES"), 366), "FORM NOTES", font=f_meta, fill=DIM)
    cues = [
        ((72, 179, 166), "青玉拱屏 · 深墨问心镜", "阶梯玉冠收束屏顶，轮廓不似炉鼎、屋檐或悬浮晶阵。"),
        ((255, 215, 132), "宝蓝星轨 · 暖金问心焰", "星轨一圈缀五处芒点，中央白热焰心成为视线落点。"),
        ((240, 164, 119), "矮灯双柱 · 八角青石阶台", "两柱暖笼灯对称守屏，台沿踏垛与灯晕接住星尘。"),
    ]
    for j, (accent, title, body) in enumerate(cues):
        yy = 398 + j * 54
        d.rounded_rectangle((rx0, yy + 4, rx0 + 10, yy + 14), radius=2, fill=accent)
        d.text((rx0 + 21, yy), title, font=f_cue, fill=accent)
        d.text((rx0 + 21, yy + 23), body, font=f_body, fill=TEXT)
    d.line((rx0, 568, rx1, 568), fill=BORDER, width=1)

    d.text((rx0, 586), "五行灵根 · 环焰星点", font=f_sec, fill=TITLE)
    d.text((rx1 - _tw(f_meta, "FIVE ROOTS"), 594), "FIVE ROOTS", font=f_meta, fill=DIM)
    roots = [
        ("木 · 新绿", "lime_l", "lime"),
        ("火 · 桃朱", "peach", "red_l"),
        ("土 · 暖金", "gold_l", "amber"),
        ("金 · 霜白", "ice", "white"),
        ("水 · 冰青", "cyan_l", "cyan"),
    ]
    for i, (label, main, glint) in enumerate(roots):
        cx = rx0 + i * 96 + 42
        d.rounded_rectangle((cx - 17, 632, cx + 17, 666), radius=7, fill=PALETTE[main])
        d.rounded_rectangle((cx - 10, 647, cx + 10, 661), radius=4, fill=PALETTE[glint])
        _center_text(d, cx, 676, label, f_root, TITLE)
        _center_text(d, cx, 698, f"{main} / {glint}", f_gnames, DIM)
    d.line((rx0, 730, rx1, 730), fill=BORDER, width=1)

    d.text((rx0, 746), f"固定色板 · 本材实取 {len(used)} / 54 色", font=f_root, fill=ACCENT)
    d.text((rx1 - _tw(f_meta, "BINARY ALPHA  ·  NO AA"), 750), "BINARY ALPHA  ·  NO AA", font=f_meta, fill=DIM)
    for k, rgb in enumerate(used):
        col, row = k % 15, k // 15
        sx, sy = rx0 + col * 31, 778 + row * 23
        d.rounded_rectangle((sx, sy, sx + 22, sy + 16), radius=3, fill=tuple(rgb), outline=(38, 92, 97))
    names = "  ".join(used_names.get(tuple(rgb), "?") for rgb in list(used)[:9])
    d.text((rx0, 826), "高频色：" + names, font=f_gnames, fill=DIM)

    d.line((40, 878, W - 40, 878), fill=BORDER, width=1)
    d.text((40, 894), "来源：art/inkvein_v1/sprites/buildings/wendaotai.png  ·  tools/art/sprites_wendao.py 逐像素确定性绘制  ·  预览仅作检视", font=f_small, fill=DIM)
    rt = "M3-alpha r13 — wendaotai / 问道台 · 38×48 RGBA"
    d.text((W - 40 - _tw(f_small, rt), 894), rt, font=f_small, fill=GOLD)
    out_path = pack_dir / "previews/wendao-r13.png"
    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path, format="PNG", optimize=False)
    return out_path


def _draw_wuxing_preview(pack_dir: Path, manifest: dict) -> Path:
    """r15 五行司职检视稿：三张已落盘原图 10× 最近邻主视、实取色板、造型注释与真实草地 1×/2×/3× 实尺。"""
    W, H = 1440, 1280
    sheet = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(sheet)
    f_title, f_sub = _font(32, bold=True), _font(15)
    f_meta, f_small, f_gnames = _font(12), _font(11), _font(10)
    f_name, f_en, f_tag = _font(32, bold=True), _font(11), _font(15)
    f_role, f_body = _font(14, bold=True), _font(13)
    f_sec, f_group = _font(19, bold=True), _font(15, bold=True)

    d.text((40, 24), "五行司职 · r15 新材检视", font=f_title, fill=TITLE)
    d.text((40, 74), "墨脉灵卷 / inkvein_v1 r15  ·  天工阁、青芽灵田、赤阳灵田  ·  固定 54 色调色板  ·  全原创程序像素，无外图与第三方素材", font=f_sub, fill=DIM)
    pill = "R15  ·  FIVE-PHASE ARTISANS"
    pw = _tw(f_meta, pill) + 24
    d.rounded_rectangle((W - 40 - pw, 34, W - 40, 60), radius=6, fill=PANEL_2, outline=BORDER)
    d.text((W - 40 - pw + 12, 41), pill, font=f_meta, fill=GOLD)
    d.line((40, 108, W - 40, 108), fill=BORDER, width=1)

    cards = [
        {
            "id": "tiangong_ge", "name": "天工阁",
            "en": "TIANGONG PAVILION  /  forge of creation", "accent": GOLD,
            "tagline": "玄铁八齿机枢 · 铜拱暖炉 · 悬臂银锤落向赤砧",
            "role": "凡阶制匣设施 · 灵石经炉火与悬锤锻成营造匣",
            "body": ["冷青受光轮缘绕着黄铜轴帽；炉腹透出白热暖金。", "可自动运转，也可驻派一名弟子；本体不绘实体匣子与文字。"],
            "notes": "玄铁 / 暖炉 / 悬锤 / 赤砧",
        },
        {
            "id": "qingya_lingpu", "name": "青芽灵田",
            "en": "QINGYA HERB GARDEN  /  cultivated sprouts", "accent": (153, 222, 141),
            "tagline": "青竹五桩矮篱 · 松软培土垄 · 七株带露心形青芽",
            "role": "玩家开垦的灵田 · 培土引种，产出青芽草",
            "body": ["嫩黄绿心形双叶顶着晨露，三株在后、四株在前，错落成行。", "低矮竹篱与翻松土垄整齐有致，野生与人工同用此图。"],
            "notes": "竹篱 / 土垄 / 对子叶 / 晨露",
        },
        {
            "id": "chiyang_lingpu", "name": "赤阳灵田",
            "en": "CHIYANG HERB GARDEN  /  solar blossoms", "accent": (240, 152, 124),
            "tagline": "同款青竹矮篱 · 六片大叶 · 三朵金蕊赤瓣灵花",
            "role": "同系列玩家开垦灵田 · 沃土养出成熟赤阳花",
            "body": ["左中右三花高低错落，五枚圆瓣以晨光勾出赤金层次。", "暖金花粉如阳火灵屑轻扬；根叶丰茂，与青芽灵田同成家族。"],
            "notes": "赤瓣 / 金蕊 / 油绿叶 / 阳火灵屑",
        },
    ]

    cy, ch, gap = 128, 836, 32
    cw = 432
    for i, card in enumerate(cards):
        sid, accent = card["id"], card["accent"]
        cx = 40 + i * (cw + gap)
        d.rounded_rectangle((cx, cy, cx + cw, cy + ch), radius=12, fill=PANEL, outline=BORDER, width=1)
        original = Image.open(pack_dir / f"sprites/buildings/{sid}.png").convert("RGBA")
        opaque = [px[:3] for px in list(original.getdata()) if px[3] == 255]
        used = Counter(opaque)

        d.text((cx + 26, cy + 18), card["name"], font=f_name, fill=TITLE)
        badge = f"STRUCTURE  ·  {sid}"
        bw = _tw(f_meta, badge) + 20
        d.rounded_rectangle((cx + cw - 24 - bw, cy + 33, cx + cw - 24, cy + 58), radius=6, fill=PANEL_2, outline=(38, 92, 97))
        d.text((cx + cw - 24 - bw + 10, cy + 40), badge, font=f_meta, fill=accent)
        d.text((cx + 27, cy + 67), card["en"], font=f_en, fill=accent)
        d.text((cx + 27, cy + 89), card["tagline"], font=f_tag, fill=TEXT)

        stage = (cx + 20, cy + 122, cx + cw - 20, cy + 630)
        d.rounded_rectangle(stage, radius=12, fill=BG, outline=(25, 54, 62), width=1)
        hero = original.resize((380, 480), Image.Resampling.NEAREST)
        sheet.paste(hero, (cx + (cw - 380) // 2, cy + 135), hero)

        d.text((cx + 27, cy + 642), card["role"], font=f_role, fill=accent)
        for j, line in enumerate(card["body"]):
            d.text((cx + 27, cy + 669 + j * 22), line, font=f_body, fill=TEXT)
        d.text((cx + 27, cy + 722), f"实心像素 {len(opaque)}  ·  实取 {len(used)} / 54 色  ·  alpha 仅 0 / 255", font=f_meta, fill=GOLD)
        for k, rgb in enumerate(used):
            col, row = k % 18, k // 18
            sx0, sy0 = cx + 28 + col * 20, cy + 752 + row * 21
            d.rounded_rectangle((sx0, sy0, sx0 + 15, sy0 + 15), radius=3, fill=tuple(rgb), outline=(38, 92, 97))

    # B. 实尺速览：把三张已落盘 RGBA 原图直接叠在真实环谷草地瓦片上，再整体最近邻放大。
    py, ph = 984, 250
    d.rounded_rectangle((40, py, W - 40, py + ph), radius=12, fill=PANEL, outline=BORDER, width=1)
    d.text((64, py + 15), "实尺速览", font=f_sec, fill=TITLE)
    d.text((162, py + 20), "三材置入真实环谷草地，按 1× / 2× / 3× 最近邻呈现；不补帧、不修边、不加滤镜。", font=f_body, fill=DIM)

    atlas = Image.open(pack_dir / manifest["assets"]["terrain"]["atlas"]).convert("RGBA")
    tiles = {t["id"]: tuple(t["rect"]) for t in manifest["assets"]["terrain"]["tiles"]}
    meadow = ("meadow_a", "meadow_b", "meadow_c")
    for i, card in enumerate(cards):
        sid, accent = card["id"], card["accent"]
        gx = 64 + i * (cw + gap)
        d.text((gx, py + 49), card["name"], font=f_group, fill=accent)
        d.text((gx + _tw(f_group, card["name"]) + 10, py + 52), f"{sid}  ·  38×48 RGBA  ·  anchor [19,48]", font=f_meta, fill=DIM)
        ground = Image.new("RGBA", (48, 48), (0, 0, 0, 255))
        for ty in range(0, 48, 16):
            for tx in range(0, 48, 16):
                tid = meadow[((tx // 16) * 5 + (ty // 16) * 3 + i * 2 + 1) % len(meadow)]
                l, t, w, h = tiles[tid]
                ground.paste(atlas.crop((l, t, l + w, t + h)), (tx, ty))
        native = ground.crop((0, 0, 38, 48))
        original = Image.open(pack_dir / f"sprites/buildings/{sid}.png").convert("RGBA")
        native.alpha_composite(original, (0, 0))
        cursor, top = gx + 39, py + 78
        for scale in (1, 2, 3):
            sw, sh = 38 * scale, 48 * scale
            small = native.resize((sw, sh), Image.Resampling.NEAREST).convert("RGB")
            d.rectangle((cursor - 1, top - 1, cursor + sw, top + sh), outline=BORDER, width=1)
            sheet.paste(small, (cursor, top))
            _center_text(d, cursor + sw // 2, top + sh + 3, f"{scale}×", f_gnames, DIM)
            cursor += sw + 39

    d.line((40, 1250, W - 40, 1250), fill=BORDER, width=1)
    d.text((40, 1258), "来源：art/inkvein_v1/sprites/buildings/{tiangong_ge,qingya_lingpu,chiyang_lingpu}.png  ·  tools/art/sprites_wuxing.py 逐像素确定性绘制  ·  预览仅作检视", font=f_small, fill=DIM)
    rt = "M3-alpha r15 — 天工阁 · 青芽灵田 · 赤阳灵田"
    d.text((W - 40 - _tw(f_small, rt), 1258), rt, font=f_small, fill=GOLD)
    out_path = pack_dir / "previews/wuxing-r15.png"
    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path, format="PNG", optimize=False)
    return out_path


def _draw_belt_r16_preview(pack_dir: Path) -> Path:
    """r16 灵渠三砖：直行、右弯、左弯各四向，按 6× 最近邻展示。"""
    W, H = 1040, 744
    sheet = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(sheet)
    f_title = _font(30, bold=True)
    f_sub = _font(14)
    f_tag = _font(14, bold=True)
    f_label = _font(15, bold=True)
    f_note = _font(13)
    d.text((40, 24), "灵渠三砖 · r16 新材检视", font=f_title, fill=TITLE)
    d.text((42, 68), "12 枚 16×16 像素 · 最近邻 6× 放大 · 4 直行 + 4 右弯 + 4 左弯", font=f_sub, fill=TEXT)
    tag = "M3-alpha r16 · 墨青灵脉"
    d.text((W - 40 - _tw(f_tag, tag), 40), tag, font=f_tag, fill=GOLD)
    d.line((40, 96, W - 40, 96), fill=BORDER)

    rows = [
        ("直行", [
            ("belt_right", "直行 · 朝右"), ("belt_down", "直行 · 朝下"),
            ("belt_left", "直行 · 朝左"), ("belt_up", "直行 · 朝上"),
        ]),
        ("右弯", [
            ("belt_right_right", "右弯 · 出口右"), ("belt_right_down", "右弯 · 出口下"),
            ("belt_right_left", "右弯 · 出口左"), ("belt_right_up", "右弯 · 出口上"),
        ]),
        ("左弯", [
            ("belt_left_right", "左弯 · 出口右"), ("belt_left_down", "左弯 · 出口下"),
            ("belt_left_left", "左弯 · 出口左"), ("belt_left_up", "左弯 · 出口上"),
        ]),
    ]
    card_w, card_h, gap = 220, 160, 25
    y0, row_gap = 118, 18
    for r, (_group, items) in enumerate(rows):
        cy = y0 + r * (card_h + row_gap)
        for c, (key, label) in enumerate(items):
            cx = 40 + c * (card_w + gap)
            accent = ACCENT if r == 0 else (GOLD if r == 1 else DIM)
            d.rounded_rectangle((cx, cy, cx + card_w - 1, cy + card_h - 1), radius=10, fill=PANEL, outline=BORDER, width=1)
            d.rounded_rectangle((cx, cy, cx + 5, cy + card_h - 1), radius=2, fill=accent)
            src = pack_dir / "sprites" / "belts" / f"{key}.png"
            sw, sh = _sprite(sheet, src, cx + (card_w - 96) // 2, cy + 16, 6)
            _center_text(d, cx + card_w // 2, cy + 16 + sh + 10, label, f_label, TITLE)
    note = "弯砖：shape=right 自上方入、出口随 direction；shape=left 为镜像基形。青玉石岸 · 八像素水道 · 白玉流向纹。"
    d.text((42, H - 32), note, font=f_note, fill=DIM)
    out_path = pack_dir / "previews/belts-r16.png"
    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path, format="PNG", optimize=False)
    return out_path


def build_previews(pack_dir: Path, manifest: dict) -> list[str]:
    """生成全部预览，返回已生成的相对路径（posix）。"""
    pack_dir = Path(pack_dir)
    _draw_map_preview(pack_dir)
    _draw_contact_sheet(pack_dir, manifest)
    _draw_garden_preview(pack_dir, manifest)
    _draw_m3_preview(pack_dir, manifest)
    _draw_wendao_preview(pack_dir, manifest)
    _draw_wuxing_preview(pack_dir, manifest)
    _draw_belt_r16_preview(pack_dir)
    return ["previews/contact_sheet.png", "previews/gardens.png", "previews/terrain_map.png", "previews/terrain_map_2x.png", "previews/m3-alpha.png", "previews/wendao-r13.png", "previews/wuxing-r15.png", "previews/belts-r16.png"]


def main() -> int:
    arg = sys.argv[1] if len(sys.argv) > 1 else str(ROOT / "art/inkvein_v1")
    pack_dir = Path(arg)
    if not pack_dir.is_absolute():
        pack_dir = ROOT / pack_dir
    manifest = json.loads((pack_dir / "pack.json").read_text(encoding="utf-8"))
    made = build_previews(pack_dir, manifest)
    print("PREVIEWS OK:", ", ".join(made))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
