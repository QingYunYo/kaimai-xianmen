# 开脉仙门 · 文档导航

本目录区分**现行设计**、**未决策建议**、**阶段验收记录**与**发布取证**。先读现行规则，再查历史记录；旧记录保留当时的版本、数字和边界，不自动代表最新状态。

## 现行设计

| 文档 | 用途 |
| --- | --- |
| [游戏设计文档](design/gdd.md) | 总规则、决策 D-001–D-039、开放问题、里程碑与逐版本变更 |
| [待决策池](design/backlog.md) | 专家建议、未锁定方向与明确尚未批准的后续范围 |

功能分册按领域归档，文件名描述功能，不再全部叫 `design.md`：

| 领域 | 功能分册 |
| --- | --- |
| 弟子 `design/features/disciples/` | [问道台招募](design/features/disciples/dao-hall-recruitment.md) · [修炼与破境](design/features/disciples/disciple-cultivation.md) · [五行灵根与驻派](design/features/disciples/five-element-roots.md) |
| 产线 `design/features/production/` | [营造匣与建筑](design/features/production/construction-and-crafting.md) · [灵草、丹药与丹方](design/features/production/herbs-and-pills.md) · [灵脉产线](design/features/production/spirit-production.md) |
| 世界 `design/features/world/` | [地脉节点点亮](design/features/world/earth-vein-awakening.md) · [墨色境界雾与整域开放](design/features/world/realm-fog.md) · [传送阵](design/features/world/teleport-array.md) |
| 界面 `design/features/interface/` | [掌门手札与奖励反馈](design/features/interface/guidance-journal.md) |

分册同时保留早期占位与已交付切片；状态为 `designed` 的占位不等同于已实现。具体范围以现行 GDD 及各分册顶部增量为准。

## 阶段记录

`records/` 按引入该阶段的主设计版本命名，不是游戏安装包版本。较新的补丁沿用原记录时，以 GDD 和对应功能分册为准。

| 记录 | 主题 |
| --- | --- |
| [v0.21 · M2-B](records/v0.21-m2b-production-guidance.md) | 产线诊断与铺渠引导 |
| [v0.22 · M3 金丹](records/v0.22-m3-jindan.md) | 首位弟子结金丹、高阶丹药与引种 |
| [v0.24 · 问道台](records/v0.24-wendao-recruitment.md) | 测灵招募与定向问道 |
| [v0.26 · 五行司职](records/v0.26-wuxing-assignment.md) | 两圃、天工阁、气运与驻派 |
| [v0.27 · 宗门治理](records/v0.27-sect-governance.md) | 名额、荣誉、弟子状态、手选丹方与储物戒 |
| [v0.28 · 储物与品牌](records/v0.28-storage-ring-and-brand.md) | 储物戒入口、凡阶制匣文案与青玉灵印 |
| [v0.29 · 自动轮值](records/v0.29-cultivation-auto-rotation.md) | 双璧后的按境换班、即时补位与手动召回 |
| [v0.32 · 游戏历法](records/v0.32-game-calendar.md) | 现实一秒即一天、以天配置与显示、存档时间字段兼容 |
| [v0.31 · 储物闭环](records/v0.31-casket-ledger.md) | 营造匣入戒、制匣满格等待、原子拆除返还与 schema 8 迁移 |
| [v0.33 · 自动结缘](records/v0.33-wendao-auto-recruitment.md) | 问道台四石自动招收、取消手动与定向、schema 9 与旧保底退款 |
| [v0.34 · 三处原位墨雾（历史）](records/v0.34-realm-fog.md) | 已由整图门控取代的三处封存与首破散雾特例 |
| [v0.35 · 整图墨色境界雾](records/v0.35-realm-fog-world.md) | 开局中心 20×20、筑基 40×32、金丹整图、雾下禁经营、schema 11 与真窗取证 |
| [v0.36 · 野生灵田迁植](records/v0.36-wild-field-transplant.md) | 青芽／赤阳野生田起出返还、四株同草重种与反复换址、待重种栏与 2×2 预览、schema 12 与旧档保留原位 |
| [v0.37 · 灵泉产液与自然岸线](records/v0.37-spring-and-natural-shore.md) | 醒前供奉不变、醒后每 4 天 1 灵液与缓冲停等、经空外送渠外运、只读 UX 诊断、schema 13 旧档兼容；最终只在原开放矩形外侧绘几像素宽的有界自然岸线，开放格零改动。含重拍真窗四图、SHA-256、实测状态与验证边界，岸线边界专项 177、全量 22 套件 4173 checks 通过、退出码 0；首版宽岸与 4177/181、同名旧图仅作历史 |

## 发布与证据

- `releases/` 存档可下载构建的验收记录：[r10 · Windows 64 位试玩包](releases/r10-windows-playtest.md)（M2-A、美术 r10；不是当前源码的重新打包）。
- `screenshots/` 保存真窗取证、图标与界面审阅稿；这些是程序化隔离取证的静态材料，不等同真人试玩或美术观感验收。
- 美术包内部源文件、生成器和版本沿革在 [`art/`](../art/README.md)；构建与下载边界见根 [README](../README.md)。

## 维护约定

- 根目录只保留仓库入口 `README.md`；其它 Markdown 文件名统一小写 kebab-case。GDD 放在 `design/`，功能分册用语义文件名，阶段记录用 `v主版本-主题.md`，发布记录用 `r美术版本-平台-用途.md`。
- 新功能记录归入 `design/features/<领域>/`，历史阶段验收归入 `records/`，可下载构建的验收归入 `releases/`。不再为每篇文档新建同名通用文件夹。
- 移动或重命名时同步入链并保留锚点。截图目录保持稳定，避免破坏已有证据路径；历史文档中的旧路径和旧称只在其历史语境中保留。
- 0.30 仅整理文档结构和命名，不改变当时游戏规则、数值、存档、源码或测试；0.31–0.36 的阶段规则与当时计数保留为历史（0.35 整图门控与既定功能沿用）；0.37 的现行灵泉产液、只在开放矩形外侧的有界自然岸线、重拍真窗四图的实测与 SHA-256、统一为“天”与百分比的玩家文案及验证边界，以其 GDD、功能分册和[阶段记录](records/v0.37-spring-and-natural-shore.md)为准；最终全量 22 套件 4173 checks 通过、退出码 0，岸线边界专项 177 通过。首版宽岸、其 4177/181 记录与同名旧图已撤回，仅由 `bdcf4ff` 留作历史，不属最终交付。真窗为脚本化隔离取证，不是全程人工自然试玩，未打包、未真人试玩。
