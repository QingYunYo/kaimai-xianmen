# 开脉仙门 · 文档导航

这里把**现在怎样设计、还没决定什么、过去交付了什么**分开。想了解或修改当前玩法，从现行设计读起；要追溯某次验收，再查阶段记录。

## 现行设计

| 文档 | 回答什么 |
| --- | --- |
| [游戏设计文档](design/gdd.md) | 游戏定位、核心循环、设计支柱、系统关系、决策与功能入口 |
| [待决策池](design/backlog.md) | 尚未批准的扩展方向、待定参数与专家建议；是讨论材料，不是开发承诺 |

具体规则、数值、交互和边界放在功能分册，避免在总设计里重复：

| 领域 | 功能分册 |
| --- | --- |
| 弟子 | [问道台与自动结缘](design/features/disciples/dao-hall-recruitment.md) · [修炼、破境与轮值](design/features/disciples/disciple-cultivation.md) · [五行灵根与驻派](design/features/disciples/five-element-roots.md) |
| 营造与炼丹 | [营造匣、建筑与拆除](design/features/production/construction-and-crafting.md) · [灵草、丹药与丹方](design/features/production/herbs-and-pills.md) |
| 灵脉 | [灵气、灵液与灵石产线](design/features/production/spirit-production.md) · [地脉点亮、灵泉唤醒与产液](design/features/world/earth-vein-awakening.md) |
| 洞天与界面 | [墨色境界雾与整域开放](design/features/world/realm-fog.md) · [手札、目标与界面反馈](design/features/interface/guidance-journal.md) |
| 美术与未实装构想 | [墨青灵脉美术包](../art/README.md) · [传送阵（未批准提案）](design/features/world/teleport-array.md) |

传送阵目前是设计讨论，不是可玩功能；其余分册描述当前已实现规则。设计文档会注明尚待真人试玩验证的手感或呈现边界，不把自动测试通过当作完整体验验收。

## 阶段记录

`docs/records/` 按引入该阶段的主设计版本命名，不表示安装包版本。它们保留当时的规则、数值、验证结果与局限；后续补丁可能已改变实现，**现行规则以设计文档和功能分册为准**。

| 记录 | 主题 |
| --- | --- |
| [v0.21 · 产线诊断](records/v0.21-m2b-production-guidance.md) | 灵渠引导与产线阻塞提示 |
| [v0.22 · 结金丹](records/v0.22-m3-jindan.md) | 金丹境界、高阶丹药与灵草 |
| [v0.24 · 问道台](records/v0.24-wendao-recruitment.md) | 问道台与测灵（手选旧制由自动结缘取代） |
| [v0.26 · 五行司职](records/v0.26-wuxing-assignment.md) | 玩家灵圃、天工阁、五行气运与驻派；r15 美术 |
| [v0.27 · 宗门治理](records/v0.27-sect-governance.md) | 弟子名额、荣誉、状态、丹方与储物戒 |
| [v0.28 · 储物与品牌](records/v0.28-storage-ring-and-brand.md) | 储物戒入口、制匣说明与青玉灵印 |
| [v0.29 · 自动轮值](records/v0.29-cultivation-auto-rotation.md) | 双璧后的换班、补位与召回 |
| [v0.31 · 储物闭环](records/v0.31-casket-ledger.md) | 营造匣入戒、制匣等待与拆除返还 |
| [v0.32 · 游戏历法](records/v0.32-game-calendar.md) | 统一以“天”计时、配置、显示与存档 |
| [v0.33 · 自动结缘](records/v0.33-wendao-auto-recruitment.md) | 四石自动招收、取消手动与定向、旧保底退款 |
| [v0.34 · 原位墨雾](records/v0.34-realm-fog.md) | 已被整图门控取代的早期雾方案 |
| [v0.35 · 整图境界雾](records/v0.35-realm-fog-world.md) | 20×20 → 40×32 → 64×48、雾下禁经营与开局布局 |
| [v0.36 · 灵田迁植](records/v0.36-wild-field-transplant.md) | 野生田起出、四株同草重种与反复换址 |
| [v0.37 · 灵泉产液与自然岸线](records/v0.37-spring-and-natural-shore.md) | 醒泉凝液、缓冲与外运、有界岸线与最终真窗证据 |
| [v0.39 · 铺渠操作与结丹走查](records/v0.39-playtest.md) | 快速直拖补格、新局铺渠重置、真窗与生产链脚本走查；存档 schema 14、美术 r17 |
| [v0.38 · 灵渠三形与对位取放](records/v0.38-belt-shapes-and-aligned-ports.md) | 直行／左转／右转三形、机器对位取放与渠间三侧汇入；存档 schema 14、美术 r16 |

## 发布与证据

- [r10 Windows 试玩包](releases/r10-windows-playtest.md)记录过一次可下载构建的实机验收；它早于当前源码，不是现行版本的安装包。
- `docs/screenshots/` 保存真实窗口的静态取证、图标与界面审阅稿。各图的采集环境、操作方式与验收边界见对应记录；自动或脚本化取证不等于真人试玩或美术观感验收。
- 美术资产、生成器与许可见[美术包说明](../art/README.md)。

## 维护约定

- **一个事实只写在一个主题文档。** 规则的稳定理由留在总设计，具体操作与数值留在功能分册，实现过程与验收证据留在阶段记录；其它地方用链接，不复制整段。
- **现行文档只写现行设计。** 不追加“本轮更新／验证通过／重拍截图”之类的日记，不保留已废止的规则作为正文。被取代的决定保留简短原因和去向；若历史记录仍需旧细节，在那条历史记录中查。
- **结构固定。** 总设计在 `design/gdd.md`；功能分册在 `design/features/<领域>/` 下用小写 kebab-case 语义文件名；历史验收在 `records/` 用 `v主版本-主题.md`；发布验收在 `releases/` 用 `r美术版本-平台-用途.md`。不为每篇文档单建同名文件夹。
- **记录不追改。** 历史验收保留当时实况；只有更正明显的归档错误时才注明原因。路径移动时同步维护链接，不破坏已有证据定位。
- **说明与证据分开。** 自动测试、脚本化真窗、人工试玩和正式打包各自能证明什么，就写到什么程度，不互相替代。
