# 长夜孤城（暂名）

**新的玩法方向**　章节制 Roguelike。每次远征选择一个地区，从头建设亡灵城，用金币发展城市、用灵力召唤和改造生物。两路兵营自动出兵，玩家可以分路指挥、跨路调兵，也能花灵力召唤援军。普通波可以守住全波，或抢先攻破敌营。特殊波按战前公布的任务取胜。

**现在能玩的版本**　这个工作区仍是 V0.5 / S1 的双门卡牌守城。新方向处于策划阶段，还没有对应的游戏包。是否另起工程尚未决定。

## 讨论新玩法

先读[开发手册](docs/handbook.md)中的一局示例，再看[玩法分册](docs/gameplay.md)。用雾谷的两波纸面例子比较提前破营、守满等遗骸、跨路调兵和灵力增援，再评估五波原型。

| 想解决的问题 | 阅读入口 |
| --- | --- |
| 哪些已经定了，哪一步还不能当作完成 | [当前进度与交接](docs/progress.md) |
| 遗物怎样影响编组，什么时候遇见随机事件 | [遗物与局内随机事件](docs/relics-events.md) |
| 是否值得重新开始，旧成果怎么留 | [重开评估](docs/restart.md) |
| 不写代码，怎样先判断合成、经营和增援是否有趣 | [纸面推演与试玩记录](docs/playtest.md) |
| 如果立项，战线、出兵、存档如何分开处理 | [技术分册](docs/architecture.md) |
| 战场、兵种牌、工坊和界面什么时候调整 | [美术分册](docs/art.md) · [视觉计划](docs/visual-plan.md) |
| 首页、引导、图鉴、设置、声音如何取舍 | [游戏外壳计划](docs/game-shell-plan.md) |

## 试玩旧版作对照

在已配置工具链的 Windows 电脑上双击 [Play.cmd](Play.cmd)，或用 Godot 4.8 标准版导入 [game/project.godot](game/project.godot)，按 F5。此处的「五夜远征」与「双夜试炼」都采用旧规则。

- 想快速看方向性合成，进「双夜试炼」，在工坊里交换箭塔和蜘蛛。想体验完整的旧版循环，进「五夜远征」，选择种子 1214。
- 本机若保留 `build/review/Nightwatch-0.5.0-S1.exe`，也可直接启动。S1 与原 V0.5 共用续玩位置。新开局会替换已有进度。
- [旧版试玩与开发命令](docs/archive/v0.5/project.md) · [三版对照路线](docs/archive/v0.5/playtest.md) · [原始规则与实测档案](docs/archive/v0.5/README.md)

## 协作

接手时按 [AGENTS.md](AGENTS.md) 核实工作区、版本和授权范围。现阶段先讨论玩法，文档里的实验设想不自动转成制作任务。目标平台仍是横屏离线 Android 独立应用，开发期先用电脑模拟器。

[开发环境](docs/android.md) · [素材来源与许可](docs/assets.md) · [玩法提案](.github/ISSUE_TEMPLATE/gameplay.md) · [缺陷报告](.github/ISSUE_TEMPLATE/bug.md) · [合并请求模板](.github/pull_request_template.md)
