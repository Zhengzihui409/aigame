# 长夜孤城（军团版）

**V0.11.4 · 第一章「雾谷」融合美术专项 D 与战场精修版**　离线横屏、暗黑非像素 2D。带着一座亡灵城穿过雾谷，给骷髅缝上蛛丝，或让骨弓手长出狼牙。每局从六处关卡中走过四关十波，最后迎战无冕骨王。

## 开始试玩

- **Windows 单文件**　在 GitHub Releases（`v0.11.4`）下载或双击本机 `build/verify-v0.11.4/Nightwatch-Army-V0.11.4.exe` 即可进入主城。游戏资源已内嵌。
- **源码运行**　配置好 [Godot 4.8 工具目录](docs/android.md) 后双击 [Play.cmd](Play.cmd)，也可以在 Godot 4.8 打开 [game/project.godot](game/project.godot) 按 F5。主场景为 [army.tscn](game/army.tscn)。
- **电脑 Android 模拟器**　GitHub Releases（`v0.11.4`）及本机同一验收目录存放 `Nightwatch-Army-V0.11.4-debug.apk`（本机另含 `REPORT.md`）。包名 `org.aigame.nightwatch.army`，版本 0.11.4（15），支持 arm64-v8a 与 x86_64。构建产物不纳入 Git 源码树，历史各版包（`verify-v10-final`、`verify-v11-art`、`verify-v0.11.1`、`verify-v0.11.2`、`verify-v0.11.3`）留在本机供对比与回退。

## 第一次远征

1. 在主城点「出征」，选「雾谷 → 启程远征」。默认由孤城守夜人带骷髅和蜘蛛出战。领主大厅可分别选择领主与起手。其余四章仅供预览。
2. 从城内整备开始，点兵营换兵或切换出兵方向，右划到战场侦察上下路。兵营自动出兵，战中能跨路调兵，选兵后点己方控制区可花灵力召援。向左拖进城，时间降至 0.25×，可以建营、升级、修门、换产。右划或点告警回防。
3. 波后免费招募，遗骸可复活、提取器官、寄存或放弃换金。在工坊选择主体和材料，确认缝魂后，新造物随下一批出战。留意确认前显示的消耗和超载代价。
4. 第 1、4、6、8 胜后选遗物，最多带四件。第 2、5、7 胜后遇事件，第 2、5、8 胜后选路迁城。可先收起选择查看城建与侦察，点右上入口重开。直接出征会跳过待选项。

| 波次 | 关卡与目标 |
| --- | --- |
| 1–2 | 荒废哨站。扩营或升级大厅，给后续建造留块空地。 |
| 3–5 | 饿狼峡谷或腐化蛛巢。第 4 波可选稳健前锋或猎器官强袭，强袭获胜多 6 金并保底掉落遗骸。击败噬月狼王或毒巢蛛后，再得 8 金和血肉熔炉蓝图。 |
| 6–8 | 黑铁要塞第 7 波须在 75 秒内破垒，亡者墓园则须守住城门 55 秒，敌营有结界。击败黑铁巨像或墓园巫妖多得 10 金。熔炉可在整备或战中建造、升级，己方战亡时回灵。 |
| 9–10 | 无冕王陵。盯住骨王所在路，半血时留意血月狂怒、双路禁卫和重锤红圈。击败骨王即通关。 |

首次通关后，世界地图会为雾谷加冕，并开放血月试炼。血月敌军威胁预算和首领生命各提高 20%，大厅与矿场收入提高 15%。纪念碑显示 8 枚勋章和最近 30 局战绩，可沿用种子、难度、领主和起手再战。缝魂工坊可回看造物，万灵图鉴收录 9 个兵种、13 种器官和 13 种敌军，阶段首领在敌军第二页。

整备、领奖、选路或暂停时可回主城。点「继续征程」回到原阶段，战斗续玩时先暂停。另开新局会提示覆盖未完进度。单局 `user://army-fog-campaign.save` 与长期档案 `user://army-meta-profile-profile.save` 独立保存，旧版经典五波可续玩或再战。

## 验证范围

当前交付基线为 V0.11.4（`7802c2a`，里程碑 `milestone/v0.11.4-fusion-plan-d-fixes`），玩法与存档沿用 V0.10（`game/army/sim` 与 `game/army/data` 相对 `ce4e6d9` 零差异）。已完成桌面 16 套 68,063 项 + 18 组矩阵全量回归、108 组单件实绘覆盖、六项修复复测与三组免费外形同种子等价验证；并在电脑模拟器 `Aigame_API36` 双画幅（1280×720 / 1600×720）通过无注档首波、12 组冷启、V0.11.3/经典五波旧档续玩、第 6/7/9 波 422 帧零建筑重叠及两段原速 1× 实录（完整四关十波沿用 V0.11.3 `934bd5e` 无注档通关基线）。模拟器无录屏 ABBA 性能对比观察到中位 FPS 43.5→35，已作为性能风险单列记录。未验证实体手机、真机 ARM64 运行与物理扬声器。详见[进度与交接](docs/progress.md)、[融合覆盖表](docs/fusion-coverage.md)与本机 `build/verify-v0.11.4/REPORT.md`。

**下一步**　V0.11.4 已完成独立新档十波复审。详见本机 `build/review-v114-7802c2a/index.html`。定向优化与即时战略玩法按[本轮安排](docs/parallel-upgrade.md)并行开发。

## 文档导航

先读[开发手册](docs/handbook.md)与[当前进度](docs/progress.md)。所有界面按[开发规范](AGENTS.md)精简，合成示例见[视觉计划](docs/visual-plan.md)。

| 想解决的问题 | 阅读入口 |
| --- | --- |
| 当前做到哪一步、验收数据与下一步计划 | [当前进度与交接](docs/progress.md) |
| 核心玩法、双资源与十波远征 | [开发手册](docs/handbook.md) · [玩法分册](docs/gameplay.md) |
| 局外主城、缝魂录、战绩与横向解锁 | [局外系统与分期](docs/game-shell-plan.md) |
| 十波遗物、事件与选敌排期 | [遗物与局内随机事件](docs/relics-events.md) |
| 战线、出兵、存档与数据架构 | [技术分册](docs/architecture.md) |
| 美术风格与界面精简规范 | [美术分册](docs/art.md) · [视觉计划](docs/visual-plan.md) · [游戏外壳计划](docs/game-shell-plan.md) |
| 试玩记录与重开决策归档 | [试玩与纸面对照](docs/playtest.md) · [重开评估](docs/restart.md) |

## 旧版 V0.5 归档

旧版双门守城（V0.5 + S6 视觉与外壳终版）已从本目录彻底剥离，完整备用副本位于独立目录 `D:\aigame-v0.5`，并在 Git 中保留归档标签 `archive/v0.5-s6`（提交 `236da03`）。

查阅旧版[交接索引](docs/progress.md#各版本验收记录)时，历史路径按对应标签解释。以下命令直接读取归档，保留当前工作区。

```powershell
git show archive/v0.5-s6:README.md
git show archive/v0.5-s6:docs/progress.md
git show archive/v0.5-s6:docs/playtest.md
git show archive/v0.5-s6:design/s1/README.md
```

## 协作与环境

接手时按 [AGENTS.md](AGENTS.md) 核实工作区、版本和授权范围。目标平台为横屏离线 Android 独立应用，开发期 Android 验收优先在电脑模拟器上完成。

[开发环境](docs/android.md) · [素材来源与许可](docs/assets.md) · [玩法提案](.github/ISSUE_TEMPLATE/gameplay.md) · [缺陷报告](.github/ISSUE_TEMPLATE/bug.md) · [合并请求模板](.github/pull_request_template.md)
