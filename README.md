# 长夜孤城（军团版）

**V0.9 · 构筑远征。** 暗黑非像素 2D 军团游戏。雾谷六座关卡，每局走四关八波。两路兵营自动出兵，你可以跨路调兵、落点召援，也可以给骷髅缝上蛛丝，派死灵术士治疗伤兵，或让幽冥怨灵拖慢敌军。

## 快速启动

- 双击 [Play.cmd](Play.cmd)，或在 Godot 4.8 打开 [game/project.godot](game/project.godot) 按 F5，主场景为 [army.tscn](game/army.tscn)。
- 本机验收目录 `build/verify-v09-final/` 存放 Windows 单文件 `Nightwatch-Army-V0.9.exe`、电脑模拟器调试包 `Nightwatch-Army-V0.9-debug.apk` 和 `REPORT.md`。构建物不入库。
- 单局进度 `user://army-fog-campaign.save` 与领主档案 `user://army-meta-profile-profile.save` 独立保存。Android 包名 `org.aigame.nightwatch.army`。

## 第一次远征

1. 领主大厅分别选择领主和起手编组。初次出征由孤城守夜人率骷髅与蜘蛛上阵。在主城点「出征」，在世界地图确认「雾谷 → 启程远征」。其余四章仅供预览。另开新局前会确认是否覆盖未完进度。
2. 整备时看上下路敌情和战术。战中左划进城，时间降至 0.25×，可建矿、修门、升级和换产。右划或点告警回防。波后免费招募、处理遗骸，在工坊移植器官。
3. 第 1、3、5 波获胜后可选遗物。点「先看城建 / 侦察」收起，点右上入口重开。直接出征会跳过未选项。战中点右上遗物图标可查看效果。
4. 第 2、4、6 波获胜后选路迁城，抵达新关时可能遇到随机事件。预览两波目标、敌军和潜在器官，再决定走峡谷或蛛巢、要塞或墓园。迁城保留整城资产，孤城守夜人免费修复已损门血的 40%，其他领主修复 30%，向上取整。
5. 普通波守城清敌或提前破营。黑铁要塞第二波须在 75 秒内破垒，无冕王陵第二波须斩杀骨王。纪念碑记录整局胜败，可按原种子、领主、起手与章节再战。

整备、领奖、选路或暂停时可回主城。「继续征程」回到原阶段，恢复战斗时会先暂停。旧版经典五波可续玩或再战。缝魂工坊可回看造物，万灵图鉴收录 9 种可用兵、13 种器官和 9 种敌军。

九套无界面和两套窗口测试通过。电脑模拟器 Aigame_API36 在 1280×720 完成强停续玩与全章通关，1600×720 同种子重试走蛛巢支路，未测实体手机。下一步为 **V0.10 第一章完整体验**，V0.11 待用户试玩后集中优化。详见[进度与交接](docs/progress.md)。

## 文档导航

先读[开发手册](docs/handbook.md)与[当前进度](docs/progress.md)。所有界面按[开发规范](AGENTS.md)精简，合成示例见[视觉计划](docs/visual-plan.md)。

| 想解决的问题 | 阅读入口 |
| --- | --- |
| 当前做到哪一步、验收数据与下一步计划 | [当前进度与交接](docs/progress.md) |
| 核心玩法、双资源与五波设计 | [开发手册](docs/handbook.md) · [玩法分册](docs/gameplay.md) |
| 局外主城、缝魂录、战绩与横向解锁 | [局外系统与分期](docs/game-shell-plan.md) |
| 遗物、事件及雾谷八波排期 | [遗物与局内随机事件](docs/relics-events.md) |
| 战线、出兵、存档与数据架构 | [技术分册](docs/architecture.md) |
| 美术风格与界面精简规范 | [美术分册](docs/art.md) · [视觉计划](docs/visual-plan.md) · [游戏外壳计划](docs/game-shell-plan.md) |
| 纸面推演与重开评估记录 | [纸面推演与试玩记录](docs/playtest.md) · [重开评估](docs/restart.md) |

## 旧版 V0.5 归档

旧版双门守城（V0.5 + S6 视觉与外壳终版）已从本目录彻底剥离，完整备用副本位于独立目录 `D:\aigame-v0.5`，并在 Git 中保留归档标签 `archive/v0.5-s6`（提交 `236da03`）。

## 协作与环境

接手时按 [AGENTS.md](AGENTS.md) 核实工作区、版本和授权范围。目标平台为横屏离线 Android 独立应用，开发期 Android 验收优先在电脑模拟器上完成。

[开发环境](docs/android.md) · [素材来源与许可](docs/assets.md) · [玩法提案](.github/ISSUE_TEMPLATE/gameplay.md) · [缺陷报告](.github/ISSUE_TEMPLATE/bug.md) · [合并请求模板](.github/pull_request_template.md)
