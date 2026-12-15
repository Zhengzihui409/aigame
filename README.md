# 长夜孤城（暂名）

**新的玩法方向**　章节制 Roguelike。每次远征选择一个地区，从头建设亡灵城，用金币发展城市、用灵力召唤和改造生物。两路兵营自动出兵，玩家可以分路指挥、跨路调兵，也能花灵力召唤援军。普通波可以守住全波，或抢先攻破敌营。特殊波按战前公布的任务取胜。

**雾谷军团实验**　在本机工具链已配置时双击 [Play-Army.cmd](Play-Army.cmd)，或用 Godot 4.8 打开 [军团场景](game/army.tscn) 后按 F6。默认主场景和 [Play.cmd](Play.cmd) 仍保留双门守城。军团存档单独使用 `user://army-fog-*`。

从侦察页出征，默认骷髅和蜘蛛分路进攻。点上路或下路下令，也能调兵或点召唤卡在己方控制区落兵。战斗中点 `?` 暂停查看图例。波后免费招募，处理遗骸，再到城建扩营或去工坊连续移植。第 4 波须在 75 秒内攻破要塞，第 5 波须击败无冕骨王。

## 讨论新玩法

先读[开发手册](docs/handbook.md)与[当前进度](docs/progress.md)。雾谷五波基础版已在电脑 Android 模拟器上用两套构筑通关，下一步复测密集战斗帧率并集中调平衡。所有界面按[开发规范](AGENTS.md)精简，合成示例见[视觉计划](docs/visual-plan.md)。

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

接手时按 [AGENTS.md](AGENTS.md) 核实工作区、版本和授权范围。目标平台为横屏离线 Android 独立应用，开发期先用电脑模拟器。

[开发环境](docs/android.md) · [素材来源与许可](docs/assets.md) · [玩法提案](.github/ISSUE_TEMPLATE/gameplay.md) · [缺陷报告](.github/ISSUE_TEMPLATE/bug.md) · [合并请求模板](.github/pull_request_template.md)
