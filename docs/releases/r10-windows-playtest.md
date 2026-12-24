# Windows 64 位可试玩包验收记录（M2-A · 美术 r10）

**日期：** 2026-12-20 · **状态：** 可试玩候选，已由主代理在真实桌面窗口完成本轮实机流程；**不是正式发行，不是真人试玩验收。**

> **后续增量提示（2026-12-21）：** 本记录固定描述 r10 打包与实机验收，文件与摘要保持原样。之后源码先加入 M2-B 方案 A“产线诊断与铺渠引导”（796 checks），再实装 M3-alpha 首片“首位弟子结成金丹”及 r11 美术（1122 checks、美术 583 checks）；两者均未重建、未重验本 ZIP，因此本包不含新提示、培元丹/凝金丹、新药圃或新图标。之后仅玄阴圃按用户要求做 r12 美术重绘（半埋参肩、每株暖土环、短冰青芽；美术包 1.2.0，全量 1142 checks、美术 602 checks），同样不在本包内。现行源码范围与验证见 [M3-alpha 首片：首位弟子结金丹](../records/v0.22-m3-jindan.md)（其前身见 [M2-B 产线诊断与铺渠引导](../records/v0.21-m2b-production-guidance.md)）。

## 交付物

- 试玩包：[`release/kaishan-windows-x64.zip`](../../release/kaishan-windows-x64.zip)，40,856,193 字节，SHA-256 `b691fe78e021670ce370b533f7b202f482504d0d46487caabceb5d83a97f2088`。
- 完整解压后双击 `Kaishan.exe`。同目录的 `Kaishan.pck`、`art/`、`i18n/` 都是运行所需文件，不能只复制可执行文件；无需另装 Godot 或 Python。
- 随包有 `PLAYING.txt`（启动与操作）、`BUILD-INFO.json`（构建元数据）、`SHA256SUMS.txt`（各文件摘要）。交付目录已移除本轮产生的 `saves/`；压缩包自始至终不含验收存档。
- 只读核对：`SHA256SUMS.txt` 列出的 35 个文件逐个重算，35 项一致。可执行文件 104,444,928 字节、`Kaishan.pck` 5,126,880 字节；包内墨青灵脉美术 30 个文件，清单状态 `m2a-art-pack-r10`，与当前源码、最终美术一致。

## 真实窗口已完成的流程

从压缩包解出的目录直接启动发布版 `Kaishan.exe`，在独立的桌面窗口用鼠标、键盘与滚轮操作，未用测试替身代替窗口。证据截图位于 [`docs/screenshots/`](../screenshots/)，均为桌面捕获的 1924×1127 PNG（含系统标题栏）。

1. **主菜单与新局：** 标题、继续/新局/读档/设置/退出入口可读；开始新游戏后，展开的手札不挡灵眼·甲与两片灵田，盒式顶栏、营造匣资源与右下赤阳花田可见。见 [主菜单](../screenshots/release-windows-main-menu.png)、[新局](../screenshots/release-windows-new-game.png)。
2. **选工具与铺渠：** 按 `1` 出现灵渠预览，能把下游灵渠铺到灵眼·甲相邻格；`0`/右键可退出工具预览。几次不连通的试铺保留为普通灵渠，未发现因此阻断后续操作。
3. **实际产出与输送：** 在真窗口继续模拟到流动灵气珠进入聚灵阵，建成可工作的“灵眼·甲 → 灵渠 → 聚灵阵”产线；取消工具高亮后可见青蓝晶阵、红蓝物品珠与产线进度。手札首要目标从“凝出第一滴灵液 0/1”变成“制出第一炉聚气丹 0/1”，证明首滴灵液目标确实达成，而非只检查画面。见 [运行中的产线](../screenshots/release-windows-production-running.png)、[暂停查看产线](../screenshots/release-windows-production-paused.png)。
4. **暂停、继续与速度档：** 暂停按钮/`P` 能打开完整暂停菜单并暂停生产；继续后恢复运行；`2×`、`3×` 按钮可点选高亮且模拟继续。这里只验证按钮状态与继续运行，未精测倍速倍率数值或帧率。
5. **手动存档与读取：** 从暂停菜单实际保存到 `manual_2`，出现“存档已保存”提示；新进度另行保存到 `manual_3`。读档面板列出实际槽位，读取 `manual_2` 后恢复较早的产线进度，再继续运行后更新。见 [手动存档提示](../screenshots/release-windows-manual-save.png)、[读档后恢复的产线](../screenshots/release-windows-loaded.png)。
6. **正常退出保存：** 从暂停菜单选择退出，出现“退出游戏前会自动保存当前进度到自动档”确认框；确认后应用进程正常退出，未强杀或关闭开发者工具进程。见 [退出确认](../screenshots/release-windows-quit-confirm.png)。写入独立目录 `release/kaishan-windows-x64/saves/auto.json`：`kind=auto`、记录 `play_seconds=760`、`tick=7598`，进度中三格灵渠、聚灵阵、4 份灵液积存与已完成目标均保留。该自动档比此前手动 `manual_2` 的 `tick=6731` 更新；对应 `manual_2.json` 亦在同一发布版独立目录，未写入项目 `_local_saves`。

发布版本次实际写入的是其解压目录内的 `saves/`（界面显示为备用存档目录），不是源码试玩所用的项目 `_local_saves`。验收结束后只清理了本轮发布版独立目录中的测试存档与临时文件；交付包保留干净目录。项目真实 `_local_saves` 未由本轮发布试玩写入或更改。

## 自动验证与复现

- **Godot 完整回归：** 构建前主代理实跑 `tools/godot-4.8.exe --headless --path "F:\Dev\game dev00" --script res://tests/run_tests.gd`，退出码 0，`ALL TESTS PASSED: 726 checks`（sim 148、i18n 140、art 59、save 54、ui 325），无脚本解析错误；纯模拟端到端仍为 `tick 3036 (303.6 s), first=1223, second=2264, juqi=20, crafted zhuji=7, offered lingshi=20`。打包后没有重跑整套；打包阶段只新增/调整发布工具与文档，不改运行时代码、数值或美术。
- **美术构建与校验：** 构建 `ART BUILD OK`，`ART VALIDATION: PASS - 446 checks passed, 0 failed`，11 个建筑/地标结构、4 向灵渠、7 物品、16 地形、29 个包内文件与 4 张预览；`pack.json` 摘要 `6243bfcab90fb20984c34933ae1d1089937695106da5e160e5ab1053539f74b9`。Windows 候选包仅额外计入 `pack.json`，故构建元数据记美术文件 30。
- **重新打包：** 在项目根运行 `python tools/build_windows.py`。脚本校验美术与导出模板、在工作区临时目录组装发布文件、导出并生成摘要/元数据后压缩为上述 ZIP；`release/`、模板和缓存不作为源码提交。首次缺少模板时可显式运行 `python tools/build_windows.py --download-templates`，会从 Godot 官方 4.8-stable 发布地址获取并校验固定摘要；本次所需模板与归档已位于 `tools/export_templates/` 与 `tools/.cache/`。

## 未覆盖的范围

- 本轮是本地自动化/模型操作真实桌面窗口，不是独立真人 10–15 分钟试玩；手感、真人时长、玩家理解难度与美术采用仍待真实反馈。
- 实机走到“首滴灵液已产出、聚灵阵积存灵液、引导进入炼丹目标”。未在发布版实际建丹炉、炼制丹药、完成整局、到达仙君或验证全部界面/动态美术演出。
- 未验证其他机器/干净系统环境、高 DPI 多屏、手柄、代码签名、安装器、自动更新或商店分发；可执行文件未签名，只应从可信来源取得。
- M2-B 精修与完整演出、音频、新地形美术、M3 高阶内容均未包含。既有模拟与自动测试通过不等同于这些内容完成。
