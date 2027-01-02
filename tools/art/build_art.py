#!/usr/bin/env python3
"""墨脉灵卷（墨青灵脉）美术包构建器：生成唯一主线素材包、清单与预览。

用法:
    python tools/art/build_art.py

产物（游戏只维护这一套外观，不再有经典外观或活动包指针）:
    art/inkvein_v1/sprites/{buildings,belts,items}/*.png
    art/inkvein_v1/terrain/terrain_atlas.png + terrain_layout.json
    art/inkvein_v1/previews/{contact_sheet,gardens,terrain_map,terrain_map_2x,m3-alpha,wendao-r13,wuxing-r15}.png
    art/inkvein_v1/pack.json      （清单 + 逐文件 sha256 + 来源/授权记录）
    art/inkvein_v1/LICENSE.md     （手写授权与来源说明；构建器只保留，不覆盖）
"""
from __future__ import annotations

import hashlib
import json
import shutil
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))

import sprites_buildings as SB  # noqa: E402
import sprites_items as SI  # noqa: E402
import sprites_m3 as M3  # noqa: E402
import sprites_m3_fields as M3F  # noqa: E402
import sprites_terrain as ST  # noqa: E402
import sprites_wendao as WD  # noqa: E402
import sprites_wuxing as WX  # noqa: E402
import terrain_layout as TL  # noqa: E402
from build_contact_sheet import build_previews  # noqa: E402

PACK_ID = "inkvein_v1"
PACK_SCHEMA = "inkvein-art-pack-v1"
PACK_DIR_REL = Path("art") / PACK_ID
ATLAS_SIZE = (128, 32)
TILE = 16

STRUCTURES = [
    {"id": "lingyan_a", "name_zh": "灵眼·甲", "tags": ["extractor", "tier1"]},
    {"id": "julingzhen", "name_zh": "聚灵阵", "tags": ["collector"]},
    {"id": "danlu", "name_zh": "丹炉", "tags": ["refinery"]},
    {"id": "xiulian", "name_zh": "修炼室", "tags": ["mastery"]},
    {"id": "lingyan_b_dormant", "name_zh": "灵眼·乙（休眠）", "tags": ["extractor", "dormant"]},
    {"id": "lingyan_b_awake", "name_zh": "灵眼·乙（觉醒）", "tags": ["extractor", "awake"]},
    {"id": "julingshi", "name_zh": "聚灵石阵", "tags": ["advanced"]},
    {"id": "quanyan_dormant", "name_zh": "泉眼（休眠）", "tags": ["spring", "dormant"]},
    {"id": "quanyan_awake", "name_zh": "泉眼（觉醒）", "tags": ["spring", "awake"]},
    {"id": "qingya_field", "name_zh": "青芽灵田", "tags": ["producer", "tier1"]},
    {"id": "chiyang_field", "name_zh": "赤阳灵田", "tags": ["producer", "tier2", "m2-a"]},
    {"id": "xuanyin_field", "name_zh": "玄阴灵田", "tags": ["producer", "tier3", "m3-alpha"]},
    {"id": "zixia_field", "name_zh": "紫霞灵田", "tags": ["producer", "tier3", "m3-alpha"]},
    {"id": "wendaotai", "name_zh": "问道台", "tags": ["recruiter", "neutral"]},
    {"id": "tiangong_ge", "name_zh": "天工阁", "tags": ["crafter", "tier1", "m3-alpha"]},
    {"id": "qingya_lingpu", "name_zh": "青芽灵田", "tags": ["producer", "tier1", "cultivated", "m3-alpha"]},
    {"id": "chiyang_lingpu", "name_zh": "赤阳灵田", "tags": ["producer", "tier2", "cultivated", "m3-alpha"]},
]

BELTS = [
    {"id": "belt_right", "name_zh": "灵渠·右", "direction": "right"},
    {"id": "belt_down", "name_zh": "灵渠·下", "direction": "down"},
    {"id": "belt_left", "name_zh": "灵渠·左", "direction": "left"},
    {"id": "belt_up", "name_zh": "灵渠·上", "direction": "up"},
    {"id": "belt_right_right", "name_zh": "灵渠·右弯（出口右）", "direction": "right", "shape": "right"},
    {"id": "belt_right_down", "name_zh": "灵渠·右弯（出口下）", "direction": "down", "shape": "right"},
    {"id": "belt_right_left", "name_zh": "灵渠·右弯（出口左）", "direction": "left", "shape": "right"},
    {"id": "belt_right_up", "name_zh": "灵渠·右弯（出口上）", "direction": "up", "shape": "right"},
    {"id": "belt_left_right", "name_zh": "灵渠·左弯（出口右）", "direction": "right", "shape": "left"},
    {"id": "belt_left_down", "name_zh": "灵渠·左弯（出口下）", "direction": "down", "shape": "left"},
    {"id": "belt_left_left", "name_zh": "灵渠·左弯（出口左）", "direction": "left", "shape": "left"},
    {"id": "belt_left_up", "name_zh": "灵渠·左弯（出口上）", "direction": "up", "shape": "left"},
]

ITEMS = [
    {"id": "qi", "name_zh": "灵气"},
    {"id": "lingye", "name_zh": "灵液"},
    {"id": "qingya_cao", "name_zh": "青芽草"},
    {"id": "chiyang_hua", "name_zh": "赤阳花"},
    {"id": "juqi_dan", "name_zh": "聚气丹"},
    {"id": "lingshi", "name_zh": "灵石"},
    {"id": "zhuji_dan", "name_zh": "筑基丹"},
    {"id": "peiyuan_dan", "name_zh": "培元丹", "tags": ["pill", "foundation_daily"]},
    {"id": "xuanyin_shen", "name_zh": "玄阴参", "tags": ["harvest", "xuanyin_field"]},
    {"id": "zixia_zhi", "name_zh": "紫霞芝", "tags": ["harvest", "zixia_field"]},
    {"id": "ningjin_dan", "name_zh": "凝金丹", "tags": ["pill", "breakthrough"]},
]

PROVENANCE = {
    "origin": "original",
    "method": "in-repo procedural pixel art (Python + Pillow)",
    "third_party_assets": [],
    "external_images_or_fonts_in_sprites": False,
    "note": "全部游戏精灵为仓库内脚本逐像素绘制；预览图文字使用系统字体渲染，不进入游戏资产。",
}


def _write_json(path: Path, obj: object) -> None:
    path.write_text(json.dumps(obj, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n")


def _sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def _rel(pack_dir: Path, p: Path) -> str:
    return p.relative_to(pack_dir).as_posix()


def _save(im: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    im.save(path, format="PNG")


def build() -> dict:
    pack_dir = ROOT / PACK_DIR_REL
    pack_dir.mkdir(parents=True, exist_ok=True)
    license_path = pack_dir / "LICENSE.md"
    if not license_path.exists():
        raise FileNotFoundError(f"missing handwritten license/provenance file: {license_path}")

    # 1) 清空并重建生成目录（保留许可证与手工文档）
    for sub in ("sprites/buildings", "sprites/belts", "sprites/items", "terrain", "previews"):
        target = pack_dir / sub
        if target.exists():
            shutil.rmtree(target)
        target.mkdir(parents=True, exist_ok=True)

    # 2) 覆盖检查：绘制器与清单必须一一对应，防止漏图/错名
    drawers = {**SB.DRAWERS, **M3F.FIELD_DRAWERS, WD.WENDAO_ID: WD.draw_wendaotai, **WX.DRAWERS}
    shared = {"qingya_field": "qingya_lingpu", "chiyang_field": "chiyang_lingpu"}
    expected_all = [shared.get(x["id"], x["id"]) for x in STRUCTURES] + [x["id"] for x in BELTS]
    if set(drawers) != set(expected_all):
        raise RuntimeError(f"drawer/manifest mismatch: drawers={sorted(drawers)} expected={sorted(expected_all)}")
    item_drawers = {**SI.DRAWERS, **M3.ITEM_DRAWERS}
    if set(item_drawers) != {x["id"] for x in ITEMS}:
        raise RuntimeError(f"item drawer/manifest mismatch: {sorted(item_drawers)}")
    if [t[0] for t in ST.TILES] != TL.TILE_IDS:
        raise RuntimeError("terrain tile order differs between sprites_terrain.TILES and terrain_layout.TILE_IDS")

    structures_out = []
    images = {}
    for ent in STRUCTURES:
        sprite_id = shared.get(ent["id"], ent["id"])
        rel = f"sprites/buildings/{sprite_id}.png"
        if sprite_id not in images:
            im = drawers[sprite_id]().img
            if im.mode != "RGBA":
                raise RuntimeError(f"{sprite_id} is not RGBA")
            _save(im, pack_dir / rel)
            images[sprite_id] = im
        im = images[sprite_id]
        structures_out.append({
            **ent, "path": rel, "size": [im.width, im.height],
            "anchor": [im.width // 2, im.height],
            "anchor_note": "bottom-center feet line; pixel y=height means directly below the image",
        })
    belts_out = []
    for ent in BELTS:
        im = drawers[ent["id"]]().img
        if im.size != (16, 16) or im.mode != "RGBA":
            raise RuntimeError(f"belt {ent['id']} must be 16x16 RGBA")
        rel = f"sprites/belts/{ent['id']}.png"
        _save(im, pack_dir / rel)
        belts_out.append({**ent, "path": rel, "size": [16, 16], "anchor": [8, 8], "anchor_note": "tile center"})

    # 4) 物品（11 件）
    items_out = []
    for ent in ITEMS:
        im = item_drawers[ent["id"]]().img
        if im.size != (16, 16) or im.mode != "RGBA":
            raise RuntimeError(f"item {ent['id']} must be 16x16 RGBA")
        rel = f"sprites/items/{ent['id']}.png"
        _save(im, pack_dir / rel)
        items_out.append({**ent, "path": rel, "size": [16, 16], "anchor": [8, 8], "anchor_note": "item center"})

    # 5) 地貌图集（128×32=8列×2行，16×16 全不透明）与地图布局
    atlas = Image.new("RGBA", ATLAS_SIZE, (0, 0, 0, 255))
    for i, (name, fn, _tag) in enumerate(ST.TILES):
        tile = fn().img
        if tile.size != (TILE, TILE) or tile.mode != "RGBA":
            raise RuntimeError(f"terrain tile {name} must be 16x16 RGBA")
        atlas.paste(tile, ((i % 8) * TILE, (i // 8) * TILE))
    atlas_path = pack_dir / "terrain/terrain_atlas.png"
    _save(atlas, atlas_path)

    layout = TL.layout_payload()
    if layout.get("schema") != "inkvein-layout-v1" or layout.get("atlas") != "terrain/terrain_atlas.png":
        raise RuntimeError(f"unexpected terrain layout header: {layout.get('schema')} / {layout.get('atlas')}")
    if layout.get("atlas_size") != list(ATLAS_SIZE) or layout.get("tile_size") != TILE:
        raise RuntimeError("terrain layout atlas size/tile size mismatch")
    if len(layout.get("grid", [])) != TL.MAP_H or any(len(row) != TL.MAP_W for row in layout.get("grid", [])):
        raise RuntimeError("terrain layout grid size mismatch")
    layout_path = pack_dir / "terrain/terrain_layout.json"
    _write_json(layout_path, layout)

    tile_kind = {name: tag for name, _fn, tag in ST.TILES}
    terrain_tiles = [{"index": t["index"], "id": t["id"], "kind": tile_kind[t["id"]],
                      "atlas_col": t["atlas_col"], "atlas_row": t["atlas_row"], "rect": t["rect"]}
                     for t in layout["tiles"]]
    terrain = {
        "atlas": "terrain/terrain_atlas.png", "atlas_size": list(ATLAS_SIZE), "tile_size": TILE,
        "layout": "terrain/terrain_layout.json", "layout_schema": layout["schema"],
        "map_size": [TL.MAP_W, TL.MAP_H], "tile_count": len(ST.TILES),
        "tiles": terrain_tiles, "tile_order": [t[0] for t in ST.TILES],
        "preview": "previews/terrain_map.png",
    }

    manifest = {
        "schema": PACK_SCHEMA,
        "pack_id": PACK_ID,
        "name": "墨脉灵卷 · 青岚初稿",
        "version": "1.7.0",
        "description": "开脉仙门原创像素美术包（M3-alpha r17 · 同种灵田共享贴图，17 个建筑 ID 对应 15 张 PNG）。r16 历史（灵渠三砖）：新增 8 枚 16×16 RGBA 不透明灵渠弯砖——形状 shape=right（右弯，上方入口，出口随方向）四枚与 shape=left（左弯，镜像弯形）四枚，各按 direction=right/down/left/up 定方向；沿用墨青玉石铺装、金铜包边、青碧水光与指向出口的白亮折线箭纹。本次统一重绘直行与弯道的青玉石岸和水纹，全部 12 枚 16×16、固定 54 色调色板，新增 previews/belts-r16.png。r15 历史：五行司职首片——建筑/药圃 17 件统一 38×48 像素、底心锚定（r10 的 11 件；r11 追加玄阴灵田与紫霞灵田；r13 追加问道台 wendaotai：青玉拱屏、五行灵根星盘、双柱暖灯与八角青石台；r15 追加天工阁 tiangong_ge：玄铁八齿机枢、铜拱暖炉、悬臂银锤与赤铜砧，青芽灵田 qingya_lingpu：青竹矮篱、松软土垄与七株带露嫩绿心形青芽，赤阳灵田 chiyang_lingpu：同款竹篱土垄、六片大叶与三朵金蕊赤瓣成熟灵花）、灵渠 12 件（含 r16 八枚弯砖）、物品 11 件（r10 七件，r11 追加培元丹、玄阴参、紫霞芝、凝金丹四味 16×16 透明底图标；r14 玄阴参图标改为不分叉、略弯的整条冷紫参根）、16 格 128×32 地貌图集与 64×48 地图布局；全部为仓库内程序像素绘制、固定 54 色调色板。",
        "style": {"name": "墨青灵脉 / Ink-vein", "tile_px": 16, "perspective": "top-down / 3-4 oblique props", "palette": "54-color fixed palette (tools/art/pixel_kit.py)"},
        "license": "LicenseRef-Project-Original",
        "license_file": "LICENSE.md",
        "provenance": PROVENANCE,
        "generator": {"script": "tools/art/build_art.py", "contact_sheet": "tools/art/build_contact_sheet.py", "sprites": ["tools/art/pixel_kit.py", "tools/art/sprites_buildings.py", "tools/art/sprites_items.py", "tools/art/sprites_terrain.py", "tools/art/sprites_m3.py", "tools/art/sprites_m3_fields.py", "tools/art/sprites_wendao.py", "tools/art/sprites_wuxing.py"], "layout": "tools/art/terrain_layout.py"},
        "counts": {"structures": len(structures_out), "belts": len(belts_out), "items": len(items_out), "terrain_tiles": len(terrain_tiles)},
        "assets": {"structures": structures_out, "belts": belts_out, "items": items_out, "terrain": terrain},
        "previews": ["previews/contact_sheet.png", "previews/gardens.png", "previews/terrain_map.png", "previews/terrain_map_2x.png", "previews/m3-alpha.png", "previews/wendao-r13.png", "previews/wuxing-r15.png", "previews/belts-r16.png"],
        "integration": {"target_game": "开脉仙门", "status": "m3-alpha-art-r17", "note": "M3-alpha r17：青芽灵田与赤阳灵田各自的野生、人工来源共用竹篱土垄贴图。玄阴灵田、紫霞灵田沿用原图。M3-alpha r16：灵渠由四直行增至十二枚——shape=right（右弯）与 shape=left（左弯）各配 direction=right/down/left/up 四向，共八枚 16×16 RGBA 弯砖；青玉渠槽、金铜包边、青碧水光与指向出口的白亮折线箭纹，新增 previews/belts-r16.png；十二枚均按八像素渠口重绘，建筑 17、物品 11、地貌 16 均未动。运行时按入口→出口自动选形，支持 R 旋转与 HUD 直行/左转/右转设形。以下为历史增量。M3-alpha r15：交付「五行司职」首片三张原创可建设施——tiangong_ge 天工阁（凡阶制匣设施，可自动运转或驻派一名弟子，将灵石制成营造匣；玄铁八齿机枢、铜拱暖炉、悬臂银锤落向赤铜砧，不绘文字、实体匣或蓝金问道台构件）、qingya_lingpu 青芽灵田（玩家开垦的灵田，产出青芽草；七株带露嫩黄绿心形双叶分列三排，青竹五桩矮篱与松软土垄，与野生青芽灵田共用贴图）、chiyang_lingpu 赤阳灵田（同系列玩家开垦的灵田，产出赤阳花；三朵金蕊赤瓣成熟灵花高低错落，托以六片油绿大叶，阳火灵屑轻扬，同款竹篱土垄成家族）。三材皆 38×48 RGBA、透明底、实体底心锚 [19,48]、固定 54 色调色板；建筑 14→17，物品仍 11、灵渠仍 4、地貌仍 16；新增 previews/wuxing-r15.png，contact_sheet 重排至十七件；旧 14 件结构（含 r12 玄阴灵田与 r13 问道台）、11 物品、4 灵渠、16 地貌及既有专用预览保持原字节。以下为历史增量。r14：仅重绘物品图标 xuanyin_shen 玄阴参，16×16 RGBA、透明底与冷紫调色不变；去除根身下端双足分叉，改为宽厚参肩向下略弯成柔和弧度、单一渐细根尾，左缘冷紫受露、右缘深靛，原有薄荷青双叶、冷星与墨线轮廓保留，玄阴灵田 xuanyin_field 及灵田规则、数值、存档均未动。同步更新物品图、由该图标派生的预览与联系表；其余建筑、灵渠、物品、地形保持原字节。以下为历史增量。r13：新增 wendaotai 问道台，原创像素、38×48 RGBA、透明底、实体底心锚 [19,48]；青玉问心拱屏托一枚宝蓝星轨，绕中央暖金问心焰环列五行灵根色点（木新绿、火桃朱、土暖金、金霜白、水冰青），两柱莲顶暖笼矮灯守在八角青石阶台两侧。落成时消耗凡阶营造匣，建筑本体不绘实体凡阶匣、不含可读文字。建筑由 13 增至 14，物品仍 11、灵渠仍 4、地貌仍 16；新增 previews/wendao-r13.png 放大检视稿，contact_sheet 重排至十四件；除联系表外，旧 13 件结构、物品、灵渠、地形、r12 玄阴灵田重画与既有专用预览保持原字节。以下为历史增量。r12：重绘 xuanyin_field 玄阴灵田，38×48 RGBA、底心锚点 [19,48] 不变。六株冷紫参根半埋入各自一圈翻松的暖褐土粒中，只露上半参肩和一簇冰青短叶芽；三排两列，右列略高、中排微移，土环只围参脚、不设盆器。同步更新玄阴灵田大图、联系表与 previews/m3-alpha.png；紫霞灵田、旧 r10 素材、四件新物品及数值均不变。r11 历史增量：在 r10 美术包上追加专用美术，旧 11 结构、7 物品、4 灵渠、16 地貌及 r10 两田预览保留原绘制路径与字节。物品追加 4 件 16×16 RGBA 透明底图标：peiyuan_dan 培元丹（温润青玉珠、鎏金月牙，筑基日常丹，每颗 +25 修为）、xuanyin_shen 玄阴参（冷紫分叉参根、冰青双叶与冷星）、zixia_zhi 紫霞芝（金边层叠紫云芝、弯柄古金足）、ningjin_dan 凝金丹（白热金核与八向日轮金芒，筑基→金丹破境丹）。结构追加 2 件 38×48 RGBA、底心锚点 [19,48]：xuanyin_field 玄阴灵田（首位弟子筑基后开放的引种药圃，产玄阴参；r11 原为冷蓝紫参苗、月露苔畦与冷溪石，r12 已重绘为半埋参根、逐株土环与冰青短芽）、zixia_field 紫霞灵田（同阶段开放，产紫霞芝；紫霞色层叠云芝、金铜边、暮绿苔畦与短柄金足）。两圃均为两列微错落三排六株的落地苔畦，无盆座、无屋檐，贴地融于深绿草地。新增专用预览 previews/m3-alpha.png；contact_sheet 重排以纳入 13 结构与 11 物品。r10 历史说明：仅将物品「灵石」重绘为四角对齐的琥珀菱形切面宝石；11 座建筑全部 38×48、锚点底边中心，丹炉为无檐铜穹盖，青芽灵田与赤阳灵田为落地苔畦。灵田统一标准：青芽两列微错落六位，三排各两株，上排右株低一像素，中排两株各向畦心挪一步，下排右株高一像素；赤阳六朵沿用物品「赤阳花」原生 16×16 圆润花冠，不缩放不拉伸，仅底排两朵从花脚露出带侧叶的绿茎。ArtLibrary 只加载本包 art/inkvein_v1（整包严格校验）。"},
    }

    # 6) 预览图（由 build_contact_sheet 从已落盘的资产读取，验证的是包内真实文件）
    built = build_previews(pack_dir, manifest)
    for p in manifest["previews"]:
        if p not in built:
            raise RuntimeError(f"preview not produced: {p}")

    # 7) 逐文件校验和（不含 pack.json 自身）
    manifest_path = pack_dir / "pack.json"
    files = []
    for p in sorted(pack_dir.rglob("*"), key=lambda x: _rel(pack_dir, x)):
        if p.is_file() and p.resolve() != manifest_path.resolve():
            files.append({"path": _rel(pack_dir, p), "bytes": p.stat().st_size, "sha256": _sha256(p)})
    manifest["files"] = files
    _write_json(manifest_path, manifest)

    return {"pack_dir": str(pack_dir), "pack_json": str(manifest_path), "pack_sha256": _sha256(manifest_path),
            "counts": manifest["counts"], "files": len(files), "previews": manifest["previews"]}


def main() -> int:
    try:
        summary = build()
    except Exception as exc:  # pragma: no cover - CLI failure path
        print(f"ART BUILD FAILED: {type(exc).__name__}: {exc}", file=sys.stderr)
        return 1
    print("ART BUILD OK")
    print(json.dumps(summary, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
