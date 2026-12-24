# 墨青灵脉像素美术（唯一外观）

当前项目**只维护并使用一套外观：墨青灵脉**，直接位于 `art/inkvein_v1/`。自 2026-12-18（D-009）起，旧的程序化 `classic` 外观、画风切换、活动包指针 `active_pack.json`、`art/packs/` 包装层与 `switch_pack.ps1` 均已移除；墨青灵脉不再作为可回退的“皮肤”，而是游戏的唯一渲染来源。素材包缺失、损坏或校验失败时，游戏显示「美术载入失败」错误页并允许重试（严格失败页），不会静默退回另一套画风。

> **2026-12-22 · r15 五行司职首片：天工阁、青芽灵圃、赤阳灵圃（当前现行）：** 交付三张原创可建设施像素，全部由新模块 `tools/art/sprites_wuxing.py` 确定性绘制，沿用仓库固定 54 色定板、墨线轮廓、二值透明与底心锚。**天工阁 `tiangong_ge`**（凡阶制匣设施，可自动运转或驻派一名弟子将灵石制成营造匣）：冷青玄铁八齿机枢与传动齿咬合、铜拱暖炉白热炉芯、悬臂亮银锤落向赤铜砧，冷机械与暖金火花对照；不绘文字、实体匣或问道台构件。**青芽灵圃 `qingya_lingpu`**（玩家开垦，产青芽草）：七株嫩黄绿心形对子叶带晨露，松软翻耕土垄与青竹五桩矮篱围合，疏落暖阳点尘；区别于无篱的野生青芽草田。**赤阳灵圃 `chiyang_lingpu`**（玩家开垦，产赤阳花）：三朵金蕊赤瓣成熟灵花呈高（中上）—左—右错落，托以六片油绿大叶、金尘与阳火灵屑，同款竹篱土垄成家族，同野生赤阳花田及粉紫花圃一眼可分。三张均为 **38×48 RGBA、透明底、实体底锚 `[19,48]`**，外缘留白、底边贴地：天工阁 1776 bytes、1262 实心像素、29 色，SHA-256 `0e825834540e60bcea71f77336f897bdc10cefd0bc41d0ec8ae8b746b7b5e111`；青芽灵圃 1302 bytes、1048 实心像素、19 色，SHA-256 `fce97eacb5cde3640359d9d3e7568f1f5c21916269686b5ed18e4a009dd39b66`；赤阳灵圃 1676 bytes、1200 实心像素、20 色，SHA-256 `8efcc596351cca4ffd0f9a10eed554547b5fcd3e39f6ddfdde4de28da16ddfb6`。`art/inkvein_v1/pack.json` 现为 `version="1.5.0"`、`integration.status="m3-alpha-art-r15"`，**17 结构/4 向灵渠/11 物品/16 地貌**，`files` **42** 条、`previews` **7** 张（连同 `pack.json` 共 43 文件）；`build_art.py` 登记三材、生成器来源、版本与沿革注记，主联系表重排至十七件（9+8 两行），并新增 `previews/wuxing-r15.png`（1440×1280 RGB、180133 bytes、SHA-256 `508d8dafbaa59ec51bd53e62fd75352aa76f46b4bd17d71d1323a4517293b43f`）：三张卡展示实落盘素材的 nearest 放大、实取色板与轮廓/定位要点，底部将三材按 1×/2×/3× nearest 复合到真实草地地貌上检视可读性。`validate_art.py` 将新三材纳入清单/尺寸/调色板/二值 alpha/底锚/轮廓留白/纹样/新预览检查；**两次连续构建 `pack.json` 同为 30289 bytes、SHA-256 `84174475e82ed56adeb165053eeb4e34d23e7cd7e4acb5a678543c36f30b9729`，独立 `ART VALIDATION: PASS - 755 checks passed, 0 failed`**；更新后的 `previews/contact_sheet.png`（1200×1000、119408 bytes、SHA-256 `6f0751d39127cd105cc1c809d789ed9215c54b5a51e60f82bbbe8e1b8b5f80b1`）与 `previews/wuxing-r15.png` 已实际打开目检，三材在放大稿、联系表与原生 1× 预览中均可辨且气质、用途清晰。以构建前 39 件包内文件为基线，只改 `pack.json` 与 `previews/contact_sheet.png`、新增三张建筑图与 r15 预览，其余 **37 件逐字节不变**（含 `LICENSE.md`、r12 玄阴圃、r13 问道台、r14 玄阴参图标及全部旧物品/灵渠/地貌/旧预览）。本轮仅改美术生成/校验/包与说明；未改脚本、测试、文档、存档或发布包，未运行 Godot/UI 实测，真机呈现由根代理接入验证。
>
> **2026-12-21 · r14 玄阴参物品图标重绘（r14 阶段记录，历史）：** 按用户“玄阴参下端不要分叉，参主体有一点点弧度，只改美术，不改灵田，不用验证”的要求，仅重绘物品图标 `xuanyin_shen.png`：去掉下端双足分叉，改为宽厚参肩向下轻弯、渐收成单一根尾；保留 16×16 RGBA、透明底、冷紫受露与深靛暗缘、薄荷青双叶、冷星和墨线轮廓。`art/inkvein_v1/pack.json` 现为 `version="1.4.0"`、`integration.status="m3-alpha-art-r14"`，仍 54 色定板、**14 结构/4 向灵渠/11 物品/16 地貌**、`files` 38 条、6 张预览（目录含 `pack.json` 共 39 文件）。实际重建成功；重建后的 `xuanyin_shen.png` 为 399 bytes、SHA-256 `7e40e2c059e0b7d3855c9866eb0f33497ac2edebbed921e74496d87042956dd7`，联系表已显示更新后的弯根图标。随图标派生的 `previews/m3-alpha.png`、`previews/contact_sheet.png` 与 `pack.json` 同步更新；玄阴圃 `xuanyin_field.png`、紫霞圃、其他精灵、规则、数值、存档及旧发布包均不改。本轮按用户要求未跑自动验证、未做真窗截图；不更改此前 r13 的验证结论及其适用范围。以下 r13 及更早段落保留为阶段沿革。
>
> **2026-12-21 · r13 问道台原创像素（r13 阶段记录，历史；详见 [问道台首片](../docs/records/v0.24-wendao-recruitment.md)）：** `art/inkvein_v1/pack.json` 现为 `version="1.3.0"`、`integration.status="m3-alpha-art-r13"`，仍为 54 色定板、**14 结构/4 向灵渠/11 物品/16 地貌**、`files` 38 条、6 张预览（目录另有 `pack.json`，共 39 文件）。新增 `sprites/buildings/wendaotai.png`（问道台，38×48 RGBA、底心 `[19,48]`，原创青玉问心拱屏、宝蓝星轨、暖金问心焰与五行色点、两柱莲顶暖灯、八角青石阶台，不绘实体营造匣或文字）及放大检视稿 `previews/wendao-r13.png`（1280×920）；`contact_sheet.png` 加入问道台并重排版式，`tools/art/sprites_wendao.py` 为本轮新绘制程序，构建、预览、清单与校验脚本同步。`LICENSE.md` 及旧素材保持原字节，含 r12 重绘的 `xuanyin_field.png`；`m3-alpha.png` 是 r12 丹途阶段预览，r13 未重画它。两次连续构建摘要一致，独立校验 **`ART VALIDATION: PASS - 649 checks passed, 0 failed`**，Godot 全量 **1498 checks PASS**；九张问道台隔离真窗图归档在 `docs/screenshots/wendao-*.png`。本片不改数值、存档兼容或发布包，旧 r10 ZIP 及 r12 产物是历史基线。以下 r12 与更早段落保留为阶段沿革。
>
> **2026-12-21 · r12 玄阴圃重绘（r12 阶段基线，历史；详见 [首位弟子结金丹 · M3 美术与数据格式](../docs/records/v0.22-m3-jindan.md#4-美术与数据格式)）：** 按用户“玄阴参半埋、露出部分各围一圈泥土、仍是 3×2 且细微交错”的要求重画，并在用户选定“留冰青短叶芽”后定稿。`art/inkvein_v1/pack.json` 现为 `version="1.2.0"`、`integration.status="m3-alpha-art-r12"`；仍 54 色定板、**13 建筑/地标、4 向灵渠、11 物品、16 地形**、`files` 36 条、5 张预览（目录共 37 文件）。**只重绘 `xuanyin_field`：** 仍 38×48 RGBA、底心 `[19,48]`、贴地深绿苔畦，三排两列共六株；右列比左列上提 1 px、中排向右错开 1 px，六株参肩与芽的姿态略异。每株只露半埋冷紫参根的上半，根脚被自己前沿的暖褐松土遮住；暖土从背后绕两侧到前沿，形成每株独立的一圈翻松土环，非盆器、非新地形。土色深褐/暖棕/木褐配少量赭金颗粒，顶端只留一小簇冰青短叶芽，去掉旧版高长叶、整根分叉、冷夜土与冷色小石，苔畦留疏落月露。`zixia_field`、四件 M3 物品、其他素材及全部数值/规则/存档不变。更新 `tools/art/sprites_m3_fields.py`、[pack.json](inkvein_v1/pack.json)、许可、`sprites/buildings/xuanyin_field.png`、`previews/m3-alpha.png` 与 `previews/contact_sheet.png`；其余包文件逐字节保留，包括 `previews/gardens.png`。**验证：** 连续两次重建 `pack.json` SHA-256 同为 `ef5e76ca49af879fb3bd06d3be35a687c29c43d7de58b5a70d877e6fcd4466fb`；独立 `ART VALIDATION: PASS - 602 checks passed, 0 failed`；Godot 美术组 `85 passed, 0 failed`（含新六株造型不变量），全量 `1142 checks`。已实际读取并目检重建后的 r12 画板、联系表与两张真实窗口隔离取证图（[俯览两圃](../docs/screenshots/r12-gardens-100-1920x1080.png)、[玄阴圃放大](../docs/screenshots/r12-xuanyin-field-100-1920x1080.png)）；原 `docs/screenshots/m3-*.png` 八张保留为 r11 阶段证据，其中玄阴圃为旧造型。小屏/玩家实机观感仍待真人判断。

> **2026-12-21 · r11 阶段记录：M3-alpha 首片扩展为原创像素包 `m3-alpha-art-r11`（历史；玄阴圃造型已被上方 r12 取代；详见 [首位弟子结金丹](../docs/records/v0.22-m3-jindan.md)）：** `art/inkvein_v1/pack.json` 升为 `version="1.1.0"`、`integration.status="m3-alpha-art-r11"`，沿用 54 色定板。`pack.json` 的 `files` 清单共 **36 条**（含 LICENSE、联系表与 **5 张预览**，目录另有 `pack.json` 本身，共 37 个文件）；资产计数为 **13 个建筑/地标、4 向灵渠、11 个物品、16 种地形**（新增 4 物品＋2 结构，旧 r10 的 27 张素材保留字节）。四味新物品为 **培元丹** `peiyuan_dan`（青玉丹丸、鎏金月牙，16×16）、**玄阴参** `xuanyin_shen`（冷紫分叉根参、冰青双叶，16×16）、**紫霞芝** `zixia_zhi`（金边层叠紫云芝、弯柄金足，16×16）、**凝金丹** `ningjin_dan`（白热金核、八向日轮金芒，16×16）。两座新野生地标为 **玄阴圃** `xuanyin_field`（冷紫参根、蓝青冰叶、冷色星点与冷寒小石）和 **紫霞圃** `zixia_field`（层叠紫云芝、金铜镶边、暖金小瓣），均 **38×48、底心锚点 `[19,48]`**，贴地深绿苔地、无盆器、无新地形图块。新图由 `tools/art/sprites_m3.py`（四品）与 `tools/art/sprites_m3_fields.py`（两圃）原创像素绘制，`build_art.py`、`build_contact_sheet.py` 与 `validate_art.py` 已登记；新增 `previews/m3-alpha.png`，主联系表 `contact_sheet.png` 更新。**验证：** 重复构建摘要一致、独立 `ART VALIDATION: PASS - 583 checks passed, 0 failed`、Godot 自动回归最终 1122 checks；8 张隔离真窗图已存 `docs/screenshots/m3-*.png` 并目检静态呈现。美术采用、动态呼吸/破境手感与真人试玩未被自动验证替代。**以下是同包 r10 及更早阶段说明；r10 的 11 结构/7 物品/29 文件/446 checks 是历史计数，r10 ZIP 未含本 r11 增量。**

> **2026-12-20 · Windows x64 试玩包已实机验收（r10 美术阶段记录；详见 [Windows 试玩包验收记录](../docs/releases/r10-windows-playtest.md)）**
>
> - `release/kaishan-windows-x64.zip`（40,856,193 字节，SHA-256 `b691fe78e021670ce370b533f7b202f482504d0d46487caabceb5d83a97f2088`）解压后的真实 `Kaishan.exe` 已显示 r10 盒式顶栏、两片六株贴地苔畦与菱形灵石产线图标；从新局实际铺渠、产出并积存灵液，暂停/继续、手动存读、正常退出保存通过。`docs/screenshots/release-windows-*.png` 7 张为本次桌面捕获。
> - 包内 30 个美术文件＝r10 的 29 个清单文件（11 结构、4 灵渠、7 物品、16 地形与 4 预览）＋`pack.json`。`ART VALIDATION: PASS - 446 checks passed, 0 failed`、`integration.status="m2a-art-pack-r10"`、美术包摘要 `6243bfcab90fb20984c34933ae1d1089937695106da5e160e5ab1053539f74b9` 不变。发布构建入口 `python tools/build_windows.py`，美术和运行时代码未因打包而修改。
> - 这是工具操作窗口的试玩候选验收，不是独立真人或美术正式采用；动态呼吸光、全部动画、真人手感与整局通关未验收。M2-B 精修、新地形、音频、M3 仍未做。下方 r10/r4 状态块保留为打包前的阶段记录，其中“未导出”由本块更新。
>
> **2026-12-20 · M2-A 美术 r10 阶段状态（打包前自动验证与静态/开局取证；美术清单仍现行，导出状态见上方）**
>
> - **现行清单与验证：** `art/inkvein_v1/pack.json` 为 `schema inkvein-art-pack-v1`、`integration.status = "m2a-art-pack-r10"`；仍为 54 色定板、**11 个建筑/地标结构、4 向灵渠、7 个物品、16 种地形**，schema/结构不变。`files` 仍 **29 条**、`previews` 仍 **4 张**：`contact_sheet.png`、`gardens.png`（r10 画板，1160×720、60565 bytes、SHA-256 `7d4c2431919198f3191ff9af39996dced6b6db61a305f7cd6353c8eb37b6eb30`）、`terrain_map.png`、`terrain_map_2x.png`。主代理实跑 Python 校验 **`ART VALIDATION: PASS - 446 checks passed, 0 failed`**，Godot headless 全套 **`ALL TESTS PASSED: 726 checks`、exit 0**（sim 148、i18n 140、art 59、save 54、ui 325）。主代理已重建美术、实跑校验，并实际读取目检最终静态两田、两张 r10 开局截图与小幅放大静态图；动态呼吸光、全部界面与动画未目检，以上不构成美术采用、真人试玩或正式验收。本次文档维护只读核实清单/源码/摘要，未重建美术、未重跑 Godot。
> - **现行结构尺寸：** 全部 **11 个 structures 落盘 PNG 均 38×48**、底心锚点 `[19,48]` 贴 2×2 footprint 底边（逻辑占格/尺寸/交互不变）：聚灵阵、丹炉、修炼室、聚灵石阵、野生青芽草田、野生赤阳花田、灵眼甲、灵眼乙沉睡/醒、灵泉沉睡/醒。7 物品与 4 向灵渠仍各 16×16；地形图集仍 128×32、64×48 布局未变；这是最小美术/图标地标迭代，不是新地形集。丹炉沿用 r3 无檐圆拱铜盖、三足双耳、鎏金炉腹、符文火口与炉火等重绘，四普通设施逻辑不变。
> - **两野田现行最小美术（r10，取代 r3 的九株/七朵）：** 两田均为**贴地苔畦**，三排各两株、共**六株**，共用一组两列微错落的六位，无花盆、陶盆、青瓷浅盆、盆沿或架座。`tools/art/sprites_gardens.py`（`GARDEN_SIZE=(38,48)`、`CHIYANG_ROOTS=((11,42),(28,41))`）为专用绘制脚本。**青芽草田 `qingya_field`：** 整幅为层叠叶株的六株三叶嫩芽、叶面晨露，根际仅少量松土与小弯土痕，冷青绿/玉色微光；不再沿用旧 `lingtian` 的 24×32 像素。**赤阳花田 `chiyang_field`：** 六朵原生 16×16、五瓣圆润花冠的赤阳灵花直接摆放、不缩放不拉伸，沿用青芽六位；仅底排两株从花脚露出带侧叶的绿茎，根际带少量暖色松土，暖色微光。两田以叶片/花冠轮廓与青绿/朱红主色区分，远看主色、近看轮廓，不抢灵眼青玉光主角。极轻呼吸光仍在引擎中（主代理报告已实装；最终静态两田与开局静态布局已实际目检，动态呼吸光观感未目检）。`previews/gardens.png` 是主代理提供的 r10 画板；主代理已实际读取目检最终两田、两张 r10 开局截图（100%/125%）与小幅放大静态图的布局、遮挡与工具栏间距，但**美术采用、动态观感与手感/真人试玩仍待用户**，不写成已验收；精修与大改留 M2-B（未做）。
> - **物品图标现行实况：** 7 物品仍为 `qi`、`lingye`、`qingya_cao`、`chiyang_hua`、`lingshi`、`juqi_dan`、`zhuji_dan`。**`lingshi`（灵石）已重绘**：四角对齐的琥珀菱形切面宝石、透明底，白色顶光/金橙切面/下缘暗棱，轮廓外两颗晶尘；只是物品图标，不是新增建筑，建筑名「聚灵石阵」与掉落/配方不变。`qingya_cao` 沿用旧 `lingcao` 像素重命名 ID（未被本轮再绘）；`chiyang_hua` 为 16×16 原生五瓣金蕊，也是赤阳花田六朵的直接来源；`juqi_dan`、`zhuji_dan` 沿用既有图标；`qi`/`lingye` 沿用。旧通用 `lingcao`/`lingtian` 不在新包/新局。两田仍是固定野生地标，无玩家可建/拆除/移栽灵田，也无灵田重画后的新玩法。
> - **历史范围：** 下方 r3/r2 与 M1 原稿均保留供追溯；其中 r3 的 709/446/九株/七朵、r2 的 682/439/28 文件/旧盆器/野田 48×56、旧物品沿用说法与旧截图不再是 r10 现行口径。另案用户要求的“五组灵田重画方案+设计说明”不属本轮已实现范围，本文不写成已完成。M2-B 新地形美术/精修演出、音频（单列未批）、导出验证、真人试玩与 M3 仍未完成。真实 `_local_saves` 未由本轮写入，自动测试/截图只写 `_tmp`；`legacy_m1` 旧测试/旧截图不属当前验收但不删除历史。
>
> **2026-12-20 · M2-A 美术阶段记录 r3（历史，已被上方 r10 取代）**
>
> - **现行清单与验证：** `art/inkvein_v1/pack.json` 为 `schema inkvein-art-pack-v1`、`integration.status = "m2a-art-pack-r3"`；仍为 54 色定板、**11 个建筑/地标结构、4 向灵渠、7 个物品、16 种地形**，结构与 schema 不变。主代理报告 `build_art.py` 成功、`validate_art.py` **`ART VALIDATION: PASS - 446 checks passed, 0 failed`**；`files` 为 **29 条**（r2 的 28 条不含新预览），`previews` 共 **4 张**：`contact_sheet.png`、`gardens.png`（1160×720、RGB 1534 色，专供用户过目两野田）、`terrain_map.png`、`terrain_map_2x.png`。Godot headless 全套 **`ALL TESTS PASSED: 709 checks`、exit 0**（sim 148、i18n 140、art 58、save 54、ui 309）。以上是主代理运行结果；本次文档维护仅只读核对清单/PNG 并运行文档 checker，未重跑 Godot/美术构建，模型无图像输入、未目检成品或截图。
> - **r3 现行美术（2026-12-20）：** 全部 **11 个 structures 实际落盘 PNG 均为 38×48**、底心锚点 `[19,48]` 贴 2×2 footprint 底边（约 2.4×3 格视觉；逻辑占格/尺寸/交互不变）：聚灵阵、丹炉、修炼室、聚灵石阵、野生青芽草田、野生赤阳花田、灵眼甲、灵眼乙沉睡/醒、灵泉沉睡/醒。丹炉保留无檐圆拱铜盖、三足双耳、鎏金炉腹、符文火口与炉火，去瓦檐/宝顶。物品 7 张、灵渠 4 张仍 16×16；地形图集仍 128×32、64×48 布局不变；新对象是最小美术/图标地标，不是新地形集。
> - **两野田最终重绘为贴地野生小圃（取代 r2 盆器）：** 专用绘制脚本为 **`tools/art/sprites_gardens.py`**，`GARDEN_SIZE=(38,48)`，由苔地、根际松土、前景小石与植物直接绘制，不使用花盆、陶盆、青瓷浅盆、厚盆沿、木栅或花坛石座。**青芽草田 `qingya_field`：整幅重绘**，苔床上九株冷青绿三叶嫩芽分三层错落，带叶脉、晨露与青玉微光，不再沿用旧 `lingtian` 的 24×32 像素；**赤阳花田 `chiyang_field`：整幅重绘**，苔地七朵朱红五瓣、金橙花蕊挺出茎叶，暖色微光。两者以叶片/花冠轮廓为主体，根际土壤只少量可见，远看主色、近看轮廓，不抢灵眼青玉光主角。极轻呼吸光由引擎实现（主代理报告已实装，观感未目检）；`previews/gardens.png` 为待用户反馈的独立画板，**最终采用、配色/光效精修与 M2-B 大改未定且未做**。另案用户要求的“五组灵田重画方案+设计说明”不属本轮已实现范围。
> - **物品图标实况沿用：** `qingya_cao`（青芽草）沿用旧 `lingcao` 像素并重命名 ID；`chiyang_hua`（赤阳花）为 r2 新绘 16×16 朱红五瓣金橙蕊；`juqi_dan`、`zhuji_dan` 沿用既有图标；`lingshi`/`lingye`/`qi` 为既有流动/灵气素材。旧通用 `lingcao`/`lingtian` 已移出新包/新局，不是 M2-A 现行资源。两田仍固定野生地标，无玩家可建/拆除/移栽灵田，无灵田重画后的新玩法。
> - **r3 当时历史说明（r3 自身也已被 r10 取代）：** 下方 r2 标题块、§1–§5 中“48×56、青瓷浅盆/赭红陶盆/古金盆沿、五朵花盆器、仅四设施 38×48、439 checks、28 文件、m2a-art-pack-r2、682 checks、旧截图”等保留供追溯，均被本节 r3 事实取代；r3 不改地形/物品/灵渠像素，不声称已重摄 r3 截图或目检。M2-B 新地形美术、精修演出、音频（单列未批）、导出验证与真人试玩仍未完成。
>
> **2026-12-20 · M2-A 美术交付历史快照 r2（已被 r3 与上方 r10 取代；核心与体验修订当时已实现并自动验证）**
>
> - **本文以下原稿是 M1 时期包说明，保留供追溯；当前实况以本节与第 1、3、4 节标注为准。** 主代理已完成 M2-A 体验修订的美术重制并更新 `tools/art/*` 与 `art/inkvein_v1/`：最新 `build_art.py` 构建成功（仍为 11 结构、7 物品、4 灵渠、16 地形图块），`validate_art.py` **439 checks PASS**，包仍 28 个文件，schema `inkvein-art-pack-v1` 与结构不变；主代理报告清单 status 为 `m2a-art-pack-r2`。Godot headless 全套 **682 checks** 通过（sim 148、i18n 140、art 50、save 54、ui 290）。**仅自动像素/清单/加载/回归校验通过；模型无视觉输入、未目检新图或动效，未真人试看，未导出验证。** 下文 401/556/736 等计数、M1 截图、旧资源沿用说法与“只做方向未生成”均为各阶段历史记录，不代表 r2 现状。
> - **地貌（D-026，已交付 M2-A 最小版）：** 用现有 **16 种地形素材**重排为“环谷三景”，由重写后的生成器在 **64×48** 地图上以外围山石/水岸围合中央宽阔可建谷地；镜头、`H` 归位、存档尺寸、遮罩与可建判定统一按新尺寸。最终几何仅外围 3 格不可建：`x=3..60, y=3..44` 可建，内部全可建（含纯装饰古石径）。**这是复用现有素材的分批交付，不是最终新地形美术承诺；新地形集与精修留 M2-B。** 装饰地貌的可建性仍**严格由统一地形规则决定**：不能看得见却不可选，也不能看起来不可建却可选；自动 UI 回归覆盖遮罩/可点资格一致。
> - **赤阳花与野生田最小美术（D-026，r2 已重制并交付）：** 赤阳花为朱红五瓣+金橙花蕊+嫩青三叶，与青芽草田成对、温和地标。两野田现均为 **48×56**：青芽草田 `qingya_field` 本轮**整幅重绘**，不再沿用旧 `lingtian` 的 24×32 像素——青瓷浅盆、青釉厚沿、多层十株三叶嫩芽，配叶脉、露珠、青玉符文与冷青绿玉色微光；赤阳花田 `chiyang_field` 保留 48×56 赭红陶盆/古金盆沿与五朵朱红五瓣、金橙花蕊的珊瑚红花圃方向，配缓慢暖色微光。两田仍为远看主色、近看轮廓的静态精致像素 + 引擎极轻呼吸光；主代理报告呼吸光已实装，模型无视觉输入、未目检图像与观感，自动校验不等同美术验收。**M2-B 的更大精修、新地形美术与大改未做；用户后续另要的“五组灵田重画方案+设计说明”不是本轮已实现内容。**
> - **普通可建设施重制（r2，2026-12-20）：** 聚灵阵、丹炉、修炼室、聚灵石阵四座普通可建设施已重绘并落盘为 **38×48**（约 2.4×3 格视觉，底心锚点与原 2×2 footprint 底心一致）；逻辑占格、尺寸、规则与交互不变。丹炉去除瓦檐/宝顶，改为无檐圆拱铜盖，保留三足双耳、鎏金炉腹、符文、火口与炉火；四设施仍是静态像素，未加入帧动画。
> - **图标与资源名（实装已定）：** 物品 **`qingya_cao`（青芽草）仍沿用旧 `lingcao` 像素并以新 ID 重命名**；**`chiyang_hua`（赤阳花）为新绘 16×16**，朱红五瓣金橙蕊；聚气丹 `juqi_dan`、筑基丹 `zhuji_dan` 沿用既有图标。野生田 **`qingya_field` 已在 r2 整幅重绘为 48×56**；**`chiyang_field` 为 48×56** 赭红陶盆/古金盆沿/五朵花地标。旧通用 `lingcao`/`lingtian` 已从新包与新局移除，不再作为 M2-A 资源。
> - **资源计数（2026-12-20 实装清点，已核对目录）：** `items/` **7 张**：`juqi_dan`、`qingya_cao`、`chiyang_hua`、`lingshi`、`lingye`、`qi`、`zhuji_dan`；`buildings/` **11 张**：`danlu`、`julingshi`、`julingzhen`、`qingya_field`、`chiyang_field`、`lingyan_a`、`lingyan_b_awake`、`lingyan_b_dormant`、`quanyan_awake`、`quanyan_dormant`、`xiulian`；`belts/` **4 张**：`belt_down`、`belt_left`、`belt_right`、`belt_up`；`terrain/` 为 `terrain_atlas.png`（16 种地貌图块）与 `terrain_layout.json`。另有 `pack.json`、`LICENSE.md` 与 `previews/` 预览；整包 28 个文件。
> - 奖励「双璧」为宗门荣誉与文字/小印展示（D-027），不改产线数值；金印/突破卡由 HUD 文本与样式实现，未见专用新 PNG，不在本文宣称已出图；界面实况见 [掌门手札与奖励反馈](../docs/design/features/interface/guidance-journal.md)。

## 1. 目录与清单（2026-12-20 r10 现行清点：11 结构全部实际落盘 38×48、7 物品/4 渠各 16×16、16 地形不变；r10 重绘两田与灵石物品图标；M2-B 精修未做。下方 r3/r2 标注为历史）

```text
art/
├─ .gdignore                  不让 Godot 把素材当资源自动导入（避免 .import 污染清单与校验）
├─ README.md                  本文件
└─ inkvein_v1/                唯一素材包（运行期直接读取原始 PNG）
   ├─ pack.json               清单：schema_version、palette、素材锚点/占地/图集、terrain layout、SHA-256 清单
   ├─ LICENSE.md              原创程序化绘制许可与无第三方素材声明
   ├─ previews/               联系表与地貌实景（仅供预览，不参与游戏渲染；本目录为 r10 当前文件实况）
   │  ├─ contact_sheet.png
   │  ├─ gardens.png           r10 现行：两野田贴地六株苔畦画板（1160×720、60565 bytes；r3 曾为九株/七朵画板，已取代）
   │  ├─ terrain_map.png
   │  └─ terrain_map_2x.png
   ├─ sprites/
   │  ├─ buildings/           danlu / julingshi / julingzhen / qingya_field / chiyang_field / lingyan_a / lingyan_b_awake / lingyan_b_dormant / quanyan_awake / quanyan_dormant / xiulian（11 张，r10 实际落盘全部 38×48、底心锚定；两野田为 r10 重绘贴地六株苔畦，旧 lingtian 已移出新包）
   │  ├─ belts/               belt_down / belt_left / belt_right / belt_up（4 张）
   │  └─ items/               juqi_dan / qingya_cao / chiyang_hua / lingshi / lingye / qi / zhuji_dan（7 张、均 16×16；r10 重绘 `lingshi` 为琥珀菱形切面宝石，其余沿用；旧 lingcao 已移出新包）
   └─ terrain/                terrain_atlas.png（16 种地貌图块：草、土、暗格底、灵田土、石板、水、岸、石、岩、崖、玉脉等，沿用现有素材重排）+ terrain_layout.json（新 64×48 布局）
```

- 定板 **54 色**（全部来自调色板；`player_base`/`clay_pot` 两色目前未被任何像素使用，属保留色，validate 允许）。
- 所有 sprite 的透明通道只有 `0/255` 二值，**无半透明**（锁定半透明暗罩是在运行时由 `GameView` 的遮罩层叠加，不烘焙进素材）。
- **灵眼·乙与灵泉（最终实况，2026-12-20 r2）：** 墨青灵脉包含 `lingyan_b_awake/dormant` 与 `quanyan_awake/dormant`。M2-A 中灵眼·乙由首位弟子筑基解锁；内部 ID `quanyan`、固定地标 (47,29) 的显示名自 r2 起统一为 **「灵泉」**（地脉节点·灵泉），累计 20 灵石后点亮并接入 `vein_awake` 状态，规则/坐标/数值不变；锁定/暗淡与唤醒态由游戏状态驱动。是否为它们新绘唤醒素材以包内实装为准；D-025–D-028 详见 GDD 与各正式分册。

## 2. 清单与运行期接口

- `pack.json` 由 `tools/art/build_art.py` 生成，**不要手改**（改了会与 SHA-256/文件清单不一致，校验直接失败）。
- `scripts/render/art_library.gd` 的 `ArtLibrary` 以 `res://art/inkvein_v1` 为唯一来源，做**整包严格校验**：必需文件存在、`pack.json` schema/字段/调色板/尺寸/锚点/图集与布局不变量、每个文件 SHA-256、逐像素调色板与二值 alpha 等。任何一项失败都返回错误并用错误信息显示到「美术载入失败」页；`F9` 触发重载，重载失败保留当前画面并 toast 提示。
- `scripts/render/game_view.gd` 只按 `ArtLibrary` 载入的图集、地貌布局与元数据绘制；地形/建筑/物品/灵渠/弟子全部来自本包。运行时的不可用区遮罩、锁标与解锁标签由 `GameView` 在美术之上动态绘制，不属于素材包内容。
- 运行期直接读取 PNG，不经过 Godot 资源导入；`art/.gdignore` 保护包目录不被 `.import` 文件混入。**发布/导出前**须把 `art/inkvein_v1/` 作为非资源文件显式包含进产物（或采用外置目录方案）；当前只验证了编辑器与 `--path` 运行，导出产物尚未验证。

## 3. 维护命令（可复现）

> **r10 现行维护说明（2026-12-20）：** 美术包仍由 `tools/art/` 下 Python 脚本构建（需要 Python + Pillow）。`tools/art/sprites_gardens.py` 最终以 `GARDEN_SIZE=(38,48)` 整幅绘制两片贴地苔畦：青芽为层叠叶株六株、赤阳为六朵原生 16×16 五瓣圆冠直接摆放不缩放、仅底排两株带侧叶绿茎与根际少量松土，两田共用两列微错落六位、无盆器，带极轻呼吸光（静态两田及开局布局已由主代理实际目检；动态呼吸光未目检）。`tools/art/sprites_items.py` 的 `draw_lingshi()` 现绘琥珀菱形切面包裹透明底的灵石物品图标（白顶光/金橙切面/下缘暗棱/两颗晶尘）；其余图标沿用，不改物品 ID。`build_art.py` 成功构建 11 结构/7 物品/4 灵渠/16 地形，`validate_art.py` 报告 **446 checks PASS**，清单 `m2a-art-pack-r10`、`files` 29（含 r10 `previews/gardens.png`），schema 不变；本轮文档维护只读复核，未重构建。以下 r2/r3 交付段落保留为历史，其中 48×56、盆器、十株/九株/七朵、旧镜头/旧计数均不再现行。命令区当前预期见代码块；不要以历史计数覆盖现行记录。

美术包由 `tools/art/` 下的 Python 脚本构建（需要 Python + Pillow）。M1 原创像素由脚本绘制；**r2 阶段交付是混合来源（历史；r10 以本节现行说明为准）**：`qingya_cao`（物品图标）仍沿用旧 `lingcao` 像素改名；`chiyang_hua`（16×16）、`qingya_field`（48×56，r2 整幅重绘，不再沿用旧 24×32）与 `chiyang_field`（48×56）为脚本绘制；聚灵阵 `julingzhen`、丹炉 `danlu`、修炼室 `xiulian`、聚灵石阵 `julingshi` 四座普通可建设施在 r2 重绘落盘为 38×48（视觉尺寸，底心锚点与原 2×2 footprint 底心一致；逻辑占地仍为原规则）。`qingya_field` 重绘为青瓷浅盆/青釉厚沿/多层十株三叶嫩芽、叶脉露珠与青玉符文、冷青绿玉光；`chiyang_field` 保持赭红陶盆/古金盆沿/五朵朱红五瓣金橙蕊花；两田均 48×56。`danlu` 去瓦檐/宝顶，改无檐圆拱铜盖、三足双耳、鎏金炉腹符文火口炉火；结构与逻辑规则不变。旧通用 `lingcao`/`lingtian` 从新包移除。以下命令供维护者复现；本次文档同步未重跑构建/校验，结果为主代理报告。

```powershell
# 重新生成所有 PNG、预览、图集布局与 pack.json（含逐文件 SHA-256）
python tools\art\build_art.py

# 校验素材包：尺寸、二值 alpha、调色板、锚点/占地、图集拼装、布局、预览与 SHA-256
python tools\art\validate_art.py
# 当前预期（2026-12-20 M2-A r10 现行实况，主代理实跑报告）：ART VALIDATION: PASS - 446 checks passed, 0 failed（exit 0）
# 主代理报告 Godot headless 全套 ALL TESTS PASSED: 726 checks（sim 148、i18n 140、art 59、save 54、ui 325），exit 0；本轮文档维护未重跑、未重建。
# 历史：r3 当时为 446/709（art 58）、m2a-art-pack-r3；r2 为 439/682/28 文件；r3 起 previews/gardens.png 计入 29 条 files；旧值不改写旧记录。
```

- `build_art.py`：唯一构建入口；`build_contact_sheet.py` / `sprites_*.py` / `pixel_kit.py` / `terrain_layout.py` 是它的绘制与布局模块。`art/.gdignore` 是刻意保留的（用户 m04603 确认方案 A）：整包在 Godot FileSystem 中隐藏，运行时由 `ArtLibrary` 直接读取原始 PNG，图片预览请看 `previews/` 或文件资源管理器。
- `validate_art.py`：只读校验；**不要为了让校验通过而放松阈值或跳过检查**，素材/清单有问题就改素材或修复生成脚本再重新构建。若改动绘制/布局脚本，请按“构建 → 校验 → 游戏回归 → 窗口目检”的顺序重新验收。
- 若替换素材包版本：保持 `art/inkvein_v1/` 目录名与清单要求不变（ArtLibrary 不读其他指针）；构建脚本与校验脚本默认路径同步，无需、也不存在切换脚本。

## 4. 游戏自动验证与目检

```powershell
$godot = "F:\Program Files\Godot\Godot_v4.8-stable_win64_console.exe"
$env:APPDATA = "F:\Dev\game dev00\.tmp_appdata"   # 仅测试/截图临时隔离，结束后删除

# 全部 headless 回归（模拟 + 本地化/主场景/菜单设置/美术/遮罩导航）
& $godot --headless --path "F:\Dev\game dev00" --script res://tests/run_tests.gd
# 当前预期（2026-12-20 r10 现行，主代理实跑报告）：ALL TESTS PASSED: 726 checks（sim 148、i18n 140、art 59、save 54、ui 325），exit 0
# 历史阶段：r3 709（art 58）、r2 682（art 50）、更早 556/736/200 均不改写。
# 注：预期负向用例会打印 JSON parse ERROR，那是被测试的错误输入，不影响最终结果行与退出码。

# 主场景冒烟
& $godot --headless --path "F:\Dev\game dev00" --quit-after 30
```

**r10 现行自动化验证（2026-12-20，主代理实跑报告）：** Godot headless 全套 `ALL TESTS PASSED: 726 checks`、exit 0（sim 148、i18n 140、art 59、save 54、ui 325）；`tests/test_art.gd` 对齐最终六株的茎/土阈值，`tests/test_ui.gd` 覆盖默认手札首目标灵眼·甲 | 在书页右、以及 75/90/100/110/125% 档长手札可滚且书页底在工具栏上方。Python `validate_art.py` 为 `ART VALIDATION: PASS - 446 checks passed, 0 failed`；整包 `m2a-art-pack-r10`、29 文件、4 预览。纯模拟 E2E 结果不变：tick 3036（303.6 秒）、first=1223、second=2264、juqi=20、crafted zhuji=7、offered lingshi=20。真实 `_local_saves` 未由本轮写入，测试/截图只写 `_tmp`；`legacy_m1` 旧测试/截图不属当前验收且不删除。这些只证明自动断言与主代理取证，**不等于模型目检、美术采用、真人试玩或导出通过**；M2-B/M3/音频/另案五组灵田重画未做。

**r2 阶段自动化验证快照（历史，主代理当时报告）：** Godot headless 全套 `ALL TESTS PASSED: 682 checks`、exit 0（sim 148、i18n 140、art 50、save 54、ui 290）；其中自动覆盖连续缩放/双册互斥/滚轮隔离/手动档删除与覆盖二次确认等新交互。美术构建成功生成 11 结构、7 物品、4 灵渠、16 地形，`validate_art.py` 439 checks PASS、整包仍 28 文件；游戏侧真实 Main+Sim+UI 自动回归通过，自动化过程中真实 `_local_saves` 哈希未变，本轮测试只写 `_tmp` 隔离，真实存档未被主代理写入或删除。纯模拟 E2E 结果未变：走正式公共 API，于 tick 3036（303.6 秒）达成仙门初立（first=1223、second=2264、juqi=20、crafted zhuji=7、offered lingshi=20）。主代理报告自动窗口渲染冒烟使用隔离 capture 脚本，不是真人试玩；以上只说明自动断言通过，**不等于模型目检像素/动效/截图、真人试玩通过或正式导出可用**。0.16 阶段的 556 项（sim 148、i18n 105、art 50、save 54、ui 199）与更早 M1 的 736/149、1536 格等均为历史记录，M2-A 断言以当前 `tests/` 为准，本文不逐条声称为已审计。

窗口实拍（`tests/capture_main.gd`，1280×720，默认启动停主菜单）：

```powershell
# 游戏内画面：--shot-page=game 可带 --shot-new / --shot-ticks=N / --shot-select-room / --shot-collapse-guide
#             --shot-cam=X,Y --shot-zoom=Z --shot-freeze --shot-out=<绝对路径>
& $godot --path "F:\Dev\game dev00" --fixed-fps 60 --script res://tests/capture_main.gd -- `
  --shot-page=game --shot-ticks=150 --shot-freeze --shot-out="F:\Dev\game dev00\docs\screenshots\m1-game-demo.png"

# 其他页面：--shot-page=menu | menu-clean | settings | settings-bottom | pause | pause-settings | slots-load | slots-load-bottom | slots-save
#            --shot-corrupt=<slot> 可把演示存档的某手动槽写坏（检查坏档标注）
& $godot --path "F:\Dev\game dev00" --fixed-fps 60 --script res://tests/capture_main.gd -- `
  --shot-page=menu --shot-out="F:\Dev\game dev00\docs\screenshots\m2-menu.png"
```

> **2026-12-20 历史截图说明（r2 更新）：** 下表是**此前版本（M1 与早期界面迭代）**的既有截图，保留作历史参考；其中游戏画面仍是旧 48×32 地图/旧资源/旧单册界面，**不是 M2-A r2 最新成果的目检证据**。上轮主代理曾用真实窗口渲染得到 1920×1080 的 0.16 阶段截图（报告无脚本错误、实存哈希未变），但未获模型目检；本轮 r2 的自动窗口渲染冒烟使用隔离 capture 脚本，不等于真人试玩。§4 末登记的四张 `r4-*` 是主代理报告的真实窗口渲染取证，覆盖双册 HUD、全收与 F 概览，**不覆盖重制四设施/两野田的近景或美术观感**；旧图可能需重摄，模型未目检任何新图或动效，真人对 r2 观感验收仍待做。

| 文件 | 内容 |
| --- | --- |
| `m2-menu.png` | 主菜单（标题区 + 继续游戏/开始新局/读取存档/基础设置/退出游戏） |
| `m2-settings.png` | 基础设置（显示/操作/存档分组入口、恢复默认/返回） |
| `m2-settings-bottom.png` | 基础设置滚到底：操作与存档组，自动存档间隔 1/2/5/10 分钟、默认 5 分钟 |
| `m2-pause.png` | 暂停菜单（继续/手动存档/读取存档/基础设置/返回主菜单/退出游戏） |
| `m2-save-slots.png` | 手动存档面板（自动档说明单行、三个手动槽与覆盖提示） |
| `m2-load-slots-error.png` | 读档面板：手动档 1 坏档，明确标注不可读取且无读取按钮 |
| `m2-load-slots-bottom.png` | 读档面板滚到底：坏档 / 有效档 / 空档三态并存 |
| `m1-map-locked.png` | 真实新局全图：暗纹+锁标覆盖不可用格，锁定地标带标签 |
| `m1-lock-lingyan-b.png` | 灵眼·乙锁定近景：暗罩+锁徽+「未解锁」 |
| `m1-lock-quanyan-rock.png` | 泉眼与右下岩地封禁区近景 |
| `m1-game-demo.png` | demo 产线（灵渠已带物品）与三行键位提示、无画风按钮 |
| `ui-room-expanded.png` | 选中修炼室，详情与手札展开 |
| `ui-room-collapsed.png` | 手札折叠（紧凑提示） |

> 旧的 `m1-art-classic.png`、`m1-art-style-menu.png`、`m1-art-inkvein*.png`、`m1-demo.png` 等灰盒/画风切换时期截图已随 D-009 废弃并清理，不再作为验收依据。

## 5. 已知边界

- **唯一外观，无回退画风**：加载失败走错误页与重试，不做经典回退。
- **r10 现行美术、镜头与范围（2026-12-20）：** 11 结构/地标均 38×48、底心锚定；两田 r10 为无盆器的贴地苔畦六株（三排各两株、共用两列微错落六位），青芽层叠叶株、赤阳六朵原生 16×16 五瓣圆冠不缩放且仅底排两株露带侧叶绿茎与根际少量松土；r3 的九株/七朵与盆器已被取代。灵石物品图标为琥珀菱形切面宝石。`pack.json` `m2a-art-pack-r10`、files 29（含4预览）、`previews/gardens.png` r10 1160×720/60565 bytes/SHA-256 `7d4c2431919198f3191ff9af39996dced6b6db61a305f7cd6353c8eb37b6eb30`；地形/可建规则/固定坐标/数值未变。游戏镜头 `CAMERA_HOME := Vector2(20.0, 22.0)` 聚焦灵眼·甲与两田、避让左上展开手札，不是谷心；地图 64×48 几何中心仍在 (32,24)（地图/坐标未改）。主代理已实际窗口取证并读取目检最终静态两田、两张 r10 开局截图与小放大静态图（布局、遮挡、工具栏间距）；动态呼吸光、全部界面/动画未目检，**美术采用/观感/手感与真人试玩仍待用户**。极轻呼吸光是引擎驱动非逐帧素材；音频、新地形/新地形美术、导出验证、M2-B 精修/大改、M3 与另案五组灵田重画方案未做；两田仍固定野生地标，无玩家建拆移栽入口。
- **r2 阶段美术与可建规则（历史，D-026 首轮；其中盆器/48×56/初始镜头 (32,22) 谷心已被 r3/r10 取代，几何规则仍沿用）：** M1 时期地貌美术有装饰性铺法（例如左下泉池、右上崖屏），可建/不可建只看模拟的 `is_terrain_blocked()`；当时“落在可建公式内的装饰地貌格仍可建造”是美术构图与模拟规则的刻意解耦。**M2-A 实际交付：** 地图为 **64×48**，生成器用现有 16 种地形素材重排“环谷三景”，外围北崖、南岸与左右水/山石围合中央宽阔可建谷地；**仅外围 3 格不可建，可建范围为 `x=3..60, y=3..44`，内部全可建（包括纯装饰古石径，它不参与阻挡规则）**。可建性严格由统一地形规则决定，遮罩、可建判定与实际可点击资格一致，自动 UI 回归通过。最终地标坐标：灵眼甲 (17,21)、野生青芽草田 (22,21)、灵眼乙 (35,15)、野生赤阳花田 (37,27)、灵泉 (47,29)（内部 `quanyan`，旧显示「泉眼」，r2 起统一显示「灵泉」）；初始镜头谷心 (32,22)。旧 48×32 的布局、1536 格遮罩与旧坐标均已被取代；r2 未改坐标、规则与尺寸。
- **静帧素材与当前范围**：当前没有地貌/建筑的逐帧动画素材；两野田有引擎驱动的极轻呼吸光晕（程序化，未目检观感）；音频/音效不做（用户 2A）；存档已由 D-010 落地（自动档 + 3 个手动档，自动存档默认 5 分钟、可调 1/2/5/10 分钟、最低 1 分钟），不再属于未来项；探索式迷雾不做（用户 4A，不可用区用统一遮罩+锁标规则）。另见 `docs/design/gdd.md` D-009、D-010。
- **许可**：本包为仓库内脚本原创生成，无第三方资产；详见包内 `LICENSE.md`。真人在 640×360 逻辑分辨率下的最终观感仍待试玩确认。
- **2026-12-20 r2 最终同步说明：** 本次文档维护只追加/更新了 GDD、相关分册、backlog 与本 README 的 r2 当前口径，保留历史记录；没有改任何代码、PNG、`pack.json`、测试脚本、存档或资源。r2 构建/校验/回归计数、E2E 用时、截图取证与资源实况是主代理实装后的报告；文档维护者未独立重跑 Godot 或美术构建，模型无视觉输入、未目检新像素/动效/截图，真人试玩、M2-A 导出/实机截屏目检、M2-B 精修、音频、M3 及另案五组灵田重画方案均未完成。
- **r2 真实窗口渲染取证（主代理报告，2026-12-20）：** 以下四图位于 `docs/screenshots/`，由主代理在 Godot 4.8 真实 GL Compatibility 窗口 1920×1080、640×360 逻辑视口、Dummy 音频下，以 viewport-local 真实 `InputEvent` 鼠标点击/滚轮/F/H 操作验证并保存；主代理报告 LIVE_CHECK 全部通过、code=0，底层临时探针已删除、不列作自动测试数量：
  - `r4-guide-1920x1080.png`：新局默认仅掌门手札展开，独立营造匣位与入口栏、全图按钮可见；
  - `r4-codex-1920x1080.png`：宗门志较宽左页展开，手札已收起；
  - `r4-guide-collapsed-1920x1080.png`：两册全收，仅余入口栏/全图/营造匣资源；
  - `r4-overview-1920x1080.png`：F 概览实时 fit 整图（报告值 fit 0.46875、全谷居中），暂收工具/选中面板/提示，仅保留两册入口、资源与返回按钮。
  这些是**渲染取证与程序化交互校验**，不是模型或真人的视觉/手感验收；模型无图像输入，未查看这些图，也不据此宣称美术观感。r2 当时报告 headless 重跑全套为 682 checks、真实 `_local_saves` 哈希未变（历史计数；r10 现行见 §4 与文末）。

- **2026-12-20 r3 体验修订同步（历史；已被 r10 取代，上方 r2 记录亦为历史）：** 本次文档维护只更新 docs 与 art/README，不改代码、测试、资源或存档。主代理报告 Godot headless `ALL TESTS PASSED: 709 checks`、exit 0（sim 148、i18n 140、art 58、save 54、ui 309），纯模拟 E2E 仍 tick 3036=303.6 秒、first 1223、second 2264、juqi 20、crafted zhuji 7、offered lingshi 20；真实存档本轮未写，测试只写 `_tmp` 隔离。美术 `ART VALIDATION: PASS - 446 checks passed, 0 failed`，`pack.json` status `m2a-art-pack-r3`、29 条 files、4 张预览（含 `previews/gardens.png` 1160×720/1534 色）、生成脚本包含 `sprites_gardens.py`；11 结构实际 PNG 全部 38×48、底心锚点 `[19,48]`，7 物品/4 灵渠 16×16、16 地形不变。两野田改由 `tools/art/sprites_gardens.py` 绘制为苔地/根际松土/前景石上的贴地野生小圃：青芽九株三叶带露与冷青绿玉光，赤阳七朵朱红五瓣金橙蕊挺出茎叶与暖光，**不再有任何盆器/厚沿造型**；`previews/gardens.png` 供用户过目，最终采用与精修待反馈，M2-B 未开始。极轻呼吸光已实装但未目检。`docs/screenshots/` 既有 `r4-*` 为 r2 取证，`r3-fixed-*` 磁盘时间为 2026-12-19，不是 r3 现行截图；文档维护未获 r3 新截图清单，不声称已重摄或目检，自动验证不等同真人试玩或美术观感验收。真人试玩、导出验证、音频（单列未批）、M2-B、M3 及另案五组灵田重画方案均未完成。

- **2026-12-20 r10 最终美术同步（现行；以上 r3/r2/M1 记录全部为历史）：** 文档维护只读核实 `pack.json`、`tools/art/sprites_gardens.py`、`tools/art/sprites_items.py`、`scripts/ui/hud.gd`、`scripts/sim/game_defs.gd`、测试断言与截图清单，并只改 docs 与 art/README；未改源码、美术源/产物、测试或真实存档，未重建美术、未重跑 Godot。主代理实跑：Godot headless `ALL TESTS PASSED: 726 checks`、exit 0（sim 148、i18n 140、art 59、save 54、ui 325）；Python `ART VALIDATION: PASS - 446 checks passed, 0 failed`。清单 `integration.status="m2a-art-pack-r10"`、`files` 仍 29 条、4 预览（`contact_sheet.png`、`gardens.png`、`terrain_map.png`、`terrain_map_2x.png`），11 结构/地标全 38×48 底心 `[19,48]`、7 物品与 4 灵渠各 16×16、16 地形未变，schema 仍 `inkvein-art-pack-v1`。**最终两田：** `sprites_gardens.py` 以贴地苔畦画三排各两株共六株，共用两列微错落六位；青芽为层叠叶株与晨露，冷青绿玉光；赤阳六朵为 `draw_chiyang_hua()` 原生 16×16 五瓣圆润花冠直接摆放、不缩放，仅底排两株露带侧叶绿茎、根际少量松土，两田无盆器，暖/冷微光不抢灵眼。`previews/gardens.png` r10：1160×720、60565 bytes、SHA-256 `7d4c2431919198f3191ff9af39996dced6b6db61a305f7cd6353c8eb37b6eb30`。**灵石图标：** `draw_lingshi()` 四角对齐琥珀菱形切面宝石、透明底、白色顶光/白色高光与金橙切面/下缘暗棱、两颗轮廓外晶尘；仅物品图标，不是新增建筑；其余物品沿用。主代理实跑后以真实窗口取证 `docs/screenshots/r10-onboarding-100-1920x1080.png`、`r10-onboarding-125-1280x720.png`，并已实际读取目检最终静态两田、两张 r10 开局截图与小幅放大静态图，确认最终静态两田、盒式入口/资源框、默认与 125% 开局布局、遮挡及工具栏间距；未目检动态呼吸光、全部界面与动画。美术采用/观感/手感与真人试玩仍待用户反馈，不写成正式验收或美术采用。未做：新地形、M2-B 精修/演出、音频、新导出验证、M3、另案五组灵田重画方案；`legacy_m1` 旧测试/截图不属当前验收且保留历史。
