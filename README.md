# 长夜孤城（军团版）

**V0.8 · 章节远征已跑通。** 暗黑非像素 2D 军团构筑游戏。雾谷有六座关卡，沿线选四关，每关两波。两路兵营自动出兵，玩家可以分路指挥、跨路调兵、落点召援，也可以把蛛丝缝进一营的骷髅，看看下一批出城的造物如何迎敌。

## 快速启动

- 双击 [Play.cmd](Play.cmd)，或在 Godot 4.8 打开 [game/project.godot](game/project.godot) 按 F5，主场景为 [army.tscn](game/army.tscn)。
- 本机验收目录 `build/verify-v08-final/` 存放 Windows 单文件 `Nightwatch-Army-V0.8.exe`、电脑模拟器调试包 `Nightwatch-Army-V0.8-debug.apk` 和 `REPORT.md`。构建物不入库。
- 单局进度 `user://army-fog-campaign.save` 与领主档案 `user://army-meta-profile-profile.save` 独立保存。Android 包名 `org.aigame.nightwatch.army`。

## 第一次远征

1. 在主城点「出征」，在世界地图选「雾谷 → 启程远征」。其余四章仅供预览。领主大厅决定起手，开新局前会确认是否覆盖未完进度。
2. 荒废哨站可先建矿。默认骷髅与蜘蛛分路进攻。战中左划进城，时间降至 0.25×，可建造、修门、升级和换产。右划或点告警回防。波后免费招募、处理遗骸，在整备工坊继续移植器官。
3. 关末领完奖励选路。饿狼峡谷或腐化蛛巢之后，可选黑铁要塞或亡者墓园。点亮的关卡可预览敌军、潜在器官与两波目标。「迁城启程」保留整城资产，免费修复已损门血的 30%，向上取整。过场可点按跳过。
4. 普通波守城清敌或提前破营。黑铁要塞第二波须在 75 秒内破垒，无冕王陵第二波须斩杀骨王。胜败时才写入整局战绩。纪念碑可查看路线并按原种子、起手与章节再战。

整备、领奖、选路或战斗暂停时均可回主城。「继续征程」回到相同阶段，战斗恢复时先暂停。经典五波旧档保留续玩与再战。下一步为 **V0.9 Roguelike 构筑**，包括随机敌军、遗物、随机事件、领主和更多兵种、器官。双画幅验收见[进度与交接](docs/progress.md)。

本版在 Aigame_API36 横屏 1280×720 实测强停续玩、三次迁城及全章通关，1600×720 另开新局验证蛛巢支路和暂停恢复。八套无界面与两套窗口测试均通过，未测实体手机。

## 文档导航

先读[开发手册](docs/handbook.md)与[当前进度](docs/progress.md)。所有界面按[开发规范](AGENTS.md)精简，合成示例见[视觉计划](docs/visual-plan.md)。

| 想解决的问题 | 阅读入口 |
| --- | --- |
| 当前做到哪一步、验收数据与下一步计划 | [当前进度与交接](docs/progress.md) |
| 核心玩法、双资源与五波设计 | [开发手册](docs/handbook.md) · [玩法分册](docs/gameplay.md) |
| 局外主城、缝魂录、战绩与横向解锁 | [局外系统与分期](docs/game-shell-plan.md) |
| 遗物与局内随机事件（远期规划） | [遗物与局内随机事件](docs/relics-events.md) |
| 战线、出兵、存档与数据架构 | [技术分册](docs/architecture.md) |
| 美术风格与界面精简规范 | [美术分册](docs/art.md) · [视觉计划](docs/visual-plan.md) · [游戏外壳计划](docs/game-shell-plan.md) |
| 纸面推演与重开评估记录 | [纸面推演与试玩记录](docs/playtest.md) · [重开评估](docs/restart.md) |

## 旧版 V0.5 归档

旧版双门守城（V0.5 + S6 视觉与外壳终版）已从本目录彻底剥离，完整备用副本位于独立目录 `D:\aigame-v0.5`，并在 Git 中保留归档标签 `archive/v0.5-s6`（提交 `236da03`）。

## 协作与环境

接手时按 [AGENTS.md](AGENTS.md) 核实工作区、版本和授权范围。目标平台为横屏离线 Android 独立应用，开发期 Android 验收优先在电脑模拟器上完成。

[开发环境](docs/android.md) · [素材来源与许可](docs/assets.md) · [玩法提案](.github/ISSUE_TEMPLATE/gameplay.md) · [缺陷报告](.github/ISSUE_TEMPLATE/bug.md) · [合并请求模板](.github/pull_request_template.md)
