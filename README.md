# 长夜孤城（军团版）

**核心玩法**　暗黑非像素 2D 章节制 Roguelike 军团构筑手游。每次远征从头建设亡灵城，用金币发展城建、用灵力召唤和自由改造生物；两路兵营自动出兵，玩家实时分路指挥、跨路调兵与灵力增援。普通波可守住全波或提前破营，第 4 波须在 75 秒内攻破黑铁要塞，第 5 波须讨伐无冕骨王。

## 快速启动

- **源码启动**：在已配置工具链的 Windows 电脑上双击 [Play.cmd](Play.cmd)，或用 Godot 4.8 打开 [game/project.godot](game/project.godot) 按 F5（默认主场景即为 [game/army.tscn](game/army.tscn)）。
- **免环境试玩**　若本机存在 `build/verify-v07-final/Nightwatch-Army-V0.7.exe`，可直接双击运行。电脑模拟器调试包为同目录的 `Nightwatch-Army-V0.7-debug.apk`。
- **独立存档与包名**　单局快照 `user://army-fog-campaign.save`，长期档案 `user://army-meta-profile-profile.save`，Android 包名 `org.aigame.nightwatch.army`。

**V0.7 局外主城与横向成长已跑通。** 点远征之门「出征雾谷」进入侦察页。未完局优先「继续征程」。整备、领奖或战斗暂停时可从菜单返回主城。缝魂工坊收录已确认的造物和 24 项图鉴，纪念碑保留最近 30 局战绩，可按原种子与原起手再战。带骨弓主体造物过一波或通关五波，领主大厅就会开放新的平级编组。

默认骷髅与蜘蛛分路进攻。点上路或下路下令，也能跨路调兵或点召唤卡在己方控制区落兵。战斗中左划进城以 0.25× 建造、修门或换产，右划或点告警回防，点 `?` 暂停查看图例。波后免费三选一招募、处理遗骸，在城建扩营或在工坊连续移植器官。下一步为 V0.8 章节远征，现版只开放雾谷五波。

V0.7 在电脑模拟器 Aigame_API36 横屏 1280×720 与 1600×720 验收。同种子再战通关 5/5、90 杀、门血 800/800，原战败记录仍可查。完整数据见[进度与交接](docs/progress.md)。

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
