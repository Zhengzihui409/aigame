# 素材登记表

[美术方向](art.md) · [视觉计划](visual-plan.md) · [旧成果复用评估](restart.md)

**当前范围**　本表仅登记纯净军团版（`D:\aigame`）实际保留的素材；旧版 V0.5 专属素材已随旧版归档至 `D:\aigame-v0.5`。导入外部或 AI 生成的美术、音频、字体、模型等素材时，在同一提交中登记。

| 项目内路径 | 来源与作者 | 许可或使用条款 | 署名与限制 | 当前用途 |
| --- | --- | --- | --- | --- |
| `game/army/art/road1280.png`、`road1600.png` | 项目内军团战场代码，由 [Godot 烘焙脚本](../game/army/tools/bake_army.gd) 生成 | 项目自制，复用本表中的山谷与光效 | 无外部底图，按下方命令重建 | 两档古道背景 |
| `game/army/art/poses.png`、`organs.png` | [角色造型与挂点](../game/army/view/army_actors.gd)和[器官烘焙代码](../game/army/tools/bake_army.gd)，Godot 4.8 离线生成 | 项目自制，复用本表光晕 | 无外部底图。保留 mipmaps，按原画布尺寸重绘旧区 | V0.9 的 19 种造型各 14 帧，4032×4104。原 15 行后追加死灵术士、幽冥怨灵、敌亡灵法师、敌寒霜怨灵。13 列挂件与圆章，2496×384，原 10 列后追加噬魂提灯、寒霜触手、爆裂骨核 |
| `game/army/art/relics.png` | [Godot 烘焙脚本](../game/army/tools/bake_army.gd)内原创轮廓、魂火与缝线 | 项目自制，复用本表光晕 | 无外部底图。保留 mipmaps | V0.9 的 6 件遗物圆章与 3 位领主纹章，1728×192，每格 192×192。按 `Actors.RELICS`、`Actors.LORDS` 顺序排列，界面调用 `draw_relic_icon` 与 `draw_lord_crest` |
| `game/army/art/citadel_ground.png`、`buildings.png` | [城内街区](../game/army/view/army_landscape.gd)与[建筑分层绘图](../game/army/tools/bake_army.gd)，Godot 4.8 离线生成 | 项目自制，沿用本表山谷古道、光晕与阴影 | 无外部底图或新增字体。与军团贴图一起重建，保留两张图的 mipmaps | 两档城墙内侧石街与骸骨城基、六类建筑各三级、地基、营旗、魂晶、矿车和棺盖。工坊二、三级仅为图集预留 |
| `game/art/valley.svg`、`citadel.svg`、`beacon.svg`、`halo.svg`、`ember.svg`、`shadow.svg`、`web.svg` | 项目原创 SVG 路径、渐变与光效 | 项目自制 | 无外部底图或图像模型输入 | 军团版主场景、战场、应用图标与特效复用 |
| `game/art/units/bone.svg`、`iron.svg`、`mint.svg`、`watchtower.svg` | 项目原创矢量图标 | 项目自制 | 无外部底图 | 军团版城建与界面复用图标 |
| `game/army/view/army_sound.gd` | 项目原创运行时合成音效（正弦波与固定种子噪声） | 项目自制 | 无采样音频 | 军团版程序化音效 |
| `game/art/type/` | Adobe，Noto CJK 简体中文 Serif Bold 与 Sans Medium，按游戏文本裁剪并重命名 | [SIL OFL 1.1](../game/art/type/OFL.txt) | 随 APK 保留两份版权声明与完整 OFL | 军团版中文排版（`watch-sans.otf` / `watch-serif.otf`） |

## 重建资源

- **字体子集**：源文件取自 Noto CJK SC（本机 `build/` 下已有 `NotoSerifCJKsc-Bold.otf`、`NotoSansCJKsc-Medium.otf` 与 `Serif-OFL.txt`）。修改中文文本后，在仓库根目录运行 `python tools/subset_fonts.py` 校验 SHA-256 并重建字库。
- **军团贴图**：修改角色/器官绘制或 `game/army/tools/bake_army.gd` 后，使用带图形设备的 Godot 4.8 执行 `--path game --script res://army/tools/bake_army.gd` 并运行 `--headless --path game --import`。
- **图集验收**　在已导入的工程运行 `--path game --audio-driver Dummy --script res://army/tests/check_army_stage.gd`，默认在 `build/verify-v09-art/` 输出肖像、器官与纹章总览、移植矩阵及双画幅战斗截图。图形窗口会检查图集边缘、寒霜恢复和 32 人骨王战的绘制调用。
