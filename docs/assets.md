# 素材登记表

[美术方向](art.md) · [视觉计划](visual-plan.md) · [旧成果复用评估](restart.md)

**转向说明**　军团战场和卡面共用项目自制的素骨兵种。下表保留原作者、许可和署名记录。

导入外部或 AI 生成的美术、音频、字体、模型等素材时，在同一提交中登记。同一来源、同一许可的一组文件可按目录登记。

| 项目内路径 | 来源与作者 | 许可或使用条款 | 署名与限制 | 当前用途 |
| --- | --- | --- | --- | --- |
| `game/army/art/` | 项目内军团战场与兵种代码，由 [Godot 烘焙脚本](../game/army/tools/bake_army.gd) 生成 | 项目自制，复用本表中的山谷与光效 | 无外部底图，更新原画后用 Godot 4.8 运行 `--path game --script res://army/tools/bake_army.gd` 并重新导入 | 两档古道背景、15 种敌我造型各 14 帧的 poses.png、十种移植挂件和对应徽章共用的 organs.png。均为项目内程序绘制，未引入外部素材 |
| `game/art/cards/soul_cards.png` 与 [制图脚本](../design/s1/bake.py) | 2026-12-14 项目 Codex 协作。以已确认 S0 的原创部件为基础，在 `design/s0/art/` 增加铸币坊、熔炉、重甲兵和缚影 SVG。渡鸦复用本项目的 `raven.svg` 和 `wing.svg` | 项目自制，数字沿用 Noto Sans CJK | 无外部底图和图像模型。游戏包继续包含 OFL。复用 S0 的离线渲染依赖 | S1 卡面图集，8 列、7 行，按 1.5 倍烘焙。卡名、组合和状态由游戏绘制 |
| [design/s0](../design/s0/README.md) 的 SVG、Python 绘图模块和预览页 | 2026-12-14 本项目 Codex 协作，依据项目 V0.5 截图原创描绘夜谷、骨王、守卫、狼、建筑、蜘蛛、法术和缝具 | 项目自制 | 未用外部底图或图像模型。渲染用下列 Noto 字体。旧画面对照仅来自本机专用模拟器 | S0 静态样稿，未进入游戏 |
| `game/art/valley.svg`、`citadel.svg`、`beacon.svg`、`halo.svg`、`ember.svg`、`shadow.svg` | 2026-12-14 本项目 AI 编程协作，原创 SVG 路径、渐变和程序化布景 | 项目自制 | 无外部底图或图像模型输入 | V0.1 原型 |
| `game/art/units/` | 本项目原创 SVG 分件、程序化骨兵与蜘蛛步态，Godot 4.8 烘焙动作图集 | 项目自制 | 见下方重建方式 | V0.1 原型 |
| `game/art/units/watchtower.svg`、`game/view/hud.gd` | 2026-12-14 本项目 AI 编程协作，矢量箭塔、卡面和目标框复用现有原创图案 | 项目自制 | 无外部底图 | V0.2 原型 |
| `game/art/units/silk.svg`、`game/art/web.svg`、`game/view/emblems.gd` | 2026-12-14 本项目原创 SVG 蜘蛛、蛛网及组合标记。友方蜘蛛沿用已有图集和独立着色 | 项目自制 | 无外部底图 | V0.3 工坊和战场 |
| `game/art/units/hound.svg`、`paw.svg`、`iron.svg` | 本项目原创疾狼身体与四肢、重甲盾徽。使用游戏时钟驱动奔跑姿态 | 项目自制 | 无外部底图 | V0.4 邀敌与奖励 |
| `game/art/units/` 中的 `frost`、`bell`、`mint`、`furnace`、`healer`、`raven`、`wing`、`monarch`、`gauntlet` SVG | 2026-12-14 本项目原创矢量建筑、新守军与无冕骨王分件。渡鸦和骨王动作由战斗时间驱动 | 项目自制 | 无外部参考图和模型输入 | V0.5 远征 |
| `game/art/relics/`、`game/art/bind.svg`、`chain.svg`、`heal.svg` | 2026-12-14 本项目原创遗物和法术图示 | 项目自制 | 无外部底图 | V0.5 远征 |
| `game/view/sound.gd` | 本项目原创运行时合成音效，正弦波与固定种子噪声 | 项目自制 | 无采样音频 | V0.1 原型 |
| `game/art/type/` | Adobe，Noto CJK 简体中文 Serif Bold 与 Sans Medium，按游戏文本裁剪并重命名 | [SIL OFL 1.1](../game/art/type/OFL.txt) | 随 APK 保留两份版权声明与完整 OFL | V0.2～0.5 中文排版 |

## 重建资源

字体源文件取自 [Noto Serif CJK SC Bold](https://github.com/notofonts/noto-cjk/blob/main/Serif/OTF/SimplifiedChinese/NotoSerifCJKsc-Bold.otf)、[Noto Sans CJK SC Medium](https://github.com/notofonts/noto-cjk/blob/main/Sans/OTF/SimplifiedChinese/NotoSansCJKsc-Medium.otf) 和 [LICENSE](https://github.com/notofonts/noto-cjk/blob/main/Serif/LICENSE)。本机 `build/` 下已有原文件，许可文件名为 `Serif-OFL.txt`。增加中文文本后，在仓库根目录用 Python 3.11+ 和 fontTools（本机 4.61.1）运行 `python tools/subset_fonts.py`。脚本按 SHA-256 校验来源、检查字形并写出两种子集。上游文件版本变化时，先核对来源和许可。

修改角色分件或 `game/view/actors.gd` 后，先用 Godot 导入资源，再使用带图形设备的控制台程序执行 `& $Godot --path game --script res://tools/bake_actors.gd`。它将三套角色的待机、移动和出击共 96 帧写入 `poses.png`。重新导入后检查 `unit_sprite.gd` 的帧序及脚底对齐，连同导入设置提交。常规试玩无需重新生成。

来源填写原始链接或可追溯的凭据编号。AI 生成内容记录工具、模型、生成日期和所用参考素材的来源。购买凭证等私人资料保存在仓库外。

当前用途标明「原型占位」或「正式使用」。发布前核对许可范围，将要求的署名写入游戏或随包文档，并替换仍待确认的素材。
