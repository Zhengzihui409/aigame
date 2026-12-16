# 素材登记表

[美术方向](art.md) · [视觉计划](visual-plan.md) · [旧成果复用评估](restart.md)

**当前范围**　本表仅登记纯净军团版（`D:\aigame`）实际保留的素材；旧版 V0.5 专属素材已随旧版归档至 `D:\aigame-v0.5`。导入外部或 AI 生成的美术、音频、字体、模型等素材时，在同一提交中登记。

| 项目内路径 | 来源与作者 | 许可或使用条款 | 署名与限制 | 当前用途 |
| --- | --- | --- | --- | --- |
| 本机 `build/nightwatch-contact/`、`build/Nightwatch-Contact-Play.zip`、`build/Nightwatch-Contact-Source.zip` | Orca 内置浏览器的 ChatGPT 图片功能生成空场 `valley.png`，沿用原军团 B、C 与蝠翼画稿，参考原敌军与器官图集。脚步、战斗与环境音由 `score.gd` 合成 | 内部评审，正式采用前复核生成服务与参考图权限。中文字体子集附 [OFL](../game/art/type/OFL.txt) | 见包内 `release/sources.csv` 和源码包内 `empty-stage-prompt.txt`。Godot 绘制，FFmpeg 编码 | [石桥相遇](stone-bridge.md)独立试验，未进入 V0.10 |
| 本机 `build/nightwatch-jog/`、`build/Nightwatch-Jog-Play.zip`、`build/Nightwatch-Jog-Source.zip` | 沿用石桥相遇试镜 02 的原画、场景和程序音源。Godot 分件小跑，按新落脚时间合成脚步，FFmpeg 编码 | 与试镜 02 相同，限内部评审。字体子集附 [OFL](../game/art/type/OFL.txt) | 来源见包内 `release/sources.csv`，空场提示词和动作脚本随源码包保留 | [石桥相遇](stone-bridge.md)试镜 03，未进入 V0.10 |
| 本机 `build/nightwatch-bridge/`、`build/Nightwatch-Bridge-Play.zip`、`build/Nightwatch-Bridge-Source.zip` | 沿用石桥空场和角色画稿。黑铁巨像取自军团美术评审原有的 Flow Nano Banana 3 `bossgrid.jpg`，按部位驱动。程序合成脚步、蓄力和交战声 | 内部评审，正式采用前复核生成服务与参考图权限。字体子集附 [OFL](../game/art/type/OFL.txt) | 来源见 `release/sources.csv`，工程含原始画稿、Godot 分件图集和录制说明 | [石桥驰援](stone-bridge.md)试镜 04，未进入 V0.10 |
| 本机 `build/nightwatch-motion/`、`build/Nightwatch-Motion-Play.zip`、`build/Nightwatch-Motion-Source.zip` | 沿用上一轮 ChatGPT 图片 4 张及 Flow Nano Banana 3 原画 6 张，按身体局部与场景层调用。骨骼、程序绘制、月灯图标、分帧图集和录制由项目制作 | 沿用原图的内部评审范围，正式采用前复核。中文字体子集保留 [OFL](../game/art/type/OFL.txt) | `release/sources.csv` 列出图源，视频为 Godot 画面，使用 FFmpeg 编码，无音频 | [战线试镜](motion-study.md)，未装入 V0.10 |
| 本机 `build/nightwatch-frontline/` 与 `build/Nightwatch-Frontline-Study.zip` | 复用前两轮的 `panB.jpg`、`balanced.png`、`wings.png`、`foes.jpg` 和 `bossgrid.jpg`，详见同目录 `sources.csv` | 沿用原图的内部评审范围，字体附[完整 OFL](../game/art/type/OFL.txt) | 原图内嵌于 `plates.js`，浏览器按画格显示，另存两张对照截图 | [动态战线静态构图](art-studio.md)，未进入游戏 |
| 本机 `build/nightwatch-character-study/` 与 `build/Nightwatch-Character-Study.zip` | Orca 内置浏览器的 ChatGPT 图片功能生成 3 张九宫格与 2 张双路战场。复用上一轮 Flow 的兵种、蝠翼和全景原图，另存本轮 4 张浏览器截图 | 仅供内部评审，发行前核对生成服务和参考素材授权。项目字体附[完整 OFL](../game/art/type/OFL.txt) | 图片来源及生成关系见包内 `sources.csv`，文字起稿和微调提示词见 `prompts.txt` | [兵种比例对照](art-studio.md)，不进入游戏发行包 |
| 本机 `build/nightwatch-art-studio/` 和 `build/Nightwatch-Art-Studio.zip` | Google Flow · Nano Banana 3。新增 2 张全景、17 张方格原画、3 张领主、5 张首领与 1 张工坊室内图，复用主城与远征 21 张。7 张游戏截图来自本作，18 张浏览器截图见 `evidence/` | 仅内部评审，正式采用前复查服务条款与参考图权利。字体附[完整 OFL](../game/art/type/OFL.txt) | 37 种示意搭配使用项目自绘 SVG 挂件，见 `combinations.csv`。原图及来源见 `sources.csv`，本轮提示词见 `prompts.txt` | [军团美术评审](art-studio.md)。不进入游戏发行包，未提交大图 |
| 本机 `build/expedition-design-v11/` 和 `build/Nightwatch-Expedition-Preview.zip` | Google Flow · Nano Banana 3。本轮世界地图初稿与夜稿各一，雾谷选路一幅。渡溪用第四轮迁城与石书夜景作参考，再派生五幅目的地图，六幅均有独立宽屏扩画，共新增 15 张。见 `sources.csv` 与 `prompts.txt` | 仅供内部评审，发行前核对生成服务条款和参考素材授权。沿用项目字体与[完整 OFL](../game/art/type/OFL.txt) | 保留主城样稿、项目 SVG 图标、V0.10 截图和六张浏览器预览，未进入发行包 | 世界地图、雾谷两处岔路、迁城与抵达交互设计 |
| 本机 `build/home-design-v11/` 与 `build/Nightwatch-Hub-Preview.zip` | Google Flow · Nano Banana 3。文字起稿 `moon-court.jpg`，据此微调 `court-night.jpg`，再向两侧扩画 `court-wide.jpg`。另复用第四轮主城、迁城、战场夜色稿及 V0.10 模拟器截图。原图关系与提示词见 `sources.csv`、`prompts.txt` | 仅供内部评审。正式采用前核对生成服务条款和授权。项目字体子集随附[完整 OFL](../game/art/type/OFL.txt) | SVG 图标为本项目绘制，预览截图取自本地样稿。未入库或发行包 | 局外主城双画幅构图、地标识别和存档入口演示 |
| 本机 `build/flow-muted-v10/`，四景初稿与夜色稿各 4 张 | Google Flow · Nano Banana 3。迁城由文字起稿，主城沿用巨兽背上建筑，城内与战场复用主城和第二轮 B3c 参考。详见同目录 `sources.csv` 和 `prompts.txt` | 仅内部选型，正式采用前核对生成服务条款和授权 | 未入库、未入包。`prev-` 开头的对照图来自上轮内置模型 | 第四轮水彩夜色与界面试画 |
| 本机 `build/storybook-city-v10/` 的 01–04 四张概念图 | OpenAI 内置图像模型，以第二轮 Flow 的 B1c、B3c 为风格参考，复用新主城图统一其余场景。具体对应见同目录 `sources.csv` | 仅内部选型，正式采用前核对参考图与生成服务的使用条款 | 未入库、未入包。V010 前缀文件是本作模拟器截图 | 对照主城、迁城、城内与战场的统一风格 |
| 本机 `build/flow-storybook-v10/`，B1、B2、B3 各 a–d 四稿 | Google Flow 的 Nano Banana 3。每组 a、b 参考上轮 B1 绘制，c、d 按同一战斗设定独立构图。媒体标识见同目录 `sources.csv` | 仅内部风格对照，正式采用前核对服务条款和发行授权 | 未入库，未入游戏包 | 暗黑童话第二轮，待选 |
| 本机 `build/flow-art-v10/`，A0–A2、B1–B2、C1–C2、D1–D2 | 本作 V0.10 骨王战截图作构图参考，经 Google Flow 生成。原图与媒体标识对应表见同目录 `sources.csv` | 仅内部选型，正式采用前核对生成服务条款及发行授权 | 不能据此认定发行许可，原图不入游戏包 | 四种画风与少字战斗界面对照，尚未定稿 |
| `game/army/art/road1280.png`、`road1600.png` | 项目内军团战场代码，由 [Godot 烘焙脚本](../game/army/tools/bake_army.gd) 生成 | 项目自制，复用本表中的山谷与光效 | 无外部底图，按下方命令重建 | 两档古道背景 |
| `game/army/art/poses.png`、`organs.png` | [角色造型与挂点](../game/army/view/army_actors.gd)和[器官烘焙代码](../game/army/tools/bake_army.gd)，Godot 4.8 离线生成 | 项目自制，复用本表光晕 | 无外部底图。保留 mipmaps，按原画布尺寸重绘旧区 | V0.10 主图集 4032×3240，保留原 15 行角色，每行 9 帧行进、5 帧攻击。13 列挂件与圆章，2496×384 |
| `game/army/art/poses_ext.png` | [首领与施法者绘制代码](../game/army/view/army_actors.gd)，由 Godot 4.8 离线烘焙 | 项目自制，复用本表光晕 | 无外部底图，启用 mipmaps | V0.10 扩展图集 4032×1728，8 行 × 14 帧。前四行沿用死灵术士、幽冥怨灵、敌亡灵法师、敌寒霜怨灵，后四行依次为朝左的噬月狼王、毒巢蛛后、黑铁巨像、墓园巫妖。肖像统一调用 `Actors.draw_portrait` |
| `game/army/art/relics.png` | [Godot 烘焙脚本](../game/army/tools/bake_army.gd)内原创轮廓、魂火与缝线 | 项目自制，复用本表光晕 | 无外部底图。保留 mipmaps | V0.9 的 6 件遗物圆章与 3 位领主纹章，1728×192，每格 192×192。按 `Actors.RELICS`、`Actors.LORDS` 顺序排列，界面调用 `draw_relic_icon` 与 `draw_lord_crest` |
| `game/army/art/citadel_ground.png`、`buildings.png` | [城内街区](../game/army/view/army_landscape.gd)与[建筑分层绘图](../game/army/tools/bake_army.gd)，Godot 4.8 离线生成 | 项目自制，沿用本表山谷古道、光晕与阴影 | 无外部底图或新增字体。保留两张图的 mipmaps | 两档城墙内侧石街与骸骨城基。V0.10 建筑图集 2688×3600，4 列 × 6 行，格 0–19 保留六类建筑、地基、营旗、魂晶、矿车和棺盖。格 20–22 为三级血肉熔炉，23 留空。工坊二、三级仅为图集预留。图标调用 `Citadel.draw_building_icon` |
| `game/art/valley.svg`、`citadel.svg`、`beacon.svg`、`halo.svg`、`ember.svg`、`shadow.svg`、`web.svg` | 项目原创 SVG 路径、渐变与光效 | 项目自制 | 无外部底图或图像模型输入 | 军团版主场景、战场、应用图标与特效复用 |
| `game/art/units/bone.svg`、`iron.svg`、`mint.svg`、`watchtower.svg` | 项目原创矢量图标 | 项目自制 | 无外部底图 | 军团版城建与界面复用图标 |
| `game/army/view/army_sound.gd` | 项目原创运行时合成音效（正弦波与固定种子噪声） | 项目自制 | 无采样音频 | 军团版程序化音效 |
| `game/art/type/` | Adobe，Noto CJK 简体中文 Serif Bold 与 Sans Medium，按游戏文本裁剪并重命名 | [SIL OFL 1.1](../game/art/type/OFL.txt) | 随 APK 保留两份版权声明与完整 OFL | 军团版中文排版（`watch-sans.otf` / `watch-serif.otf`） |

## 重建资源

- **字体子集**：源文件取自 Noto CJK SC（本机 `build/` 下已有 `NotoSerifCJKsc-Bold.otf`、`NotoSansCJKsc-Medium.otf` 与 `Serif-OFL.txt`）。修改中文文本后，在仓库根目录运行 `python tools/subset_fonts.py` 校验 SHA-256 并重建字库。
- **军团贴图**：修改角色/器官绘制或 `game/army/tools/bake_army.gd` 后，使用带图形设备的 Godot 4.8 执行 `--path game --script res://army/tools/bake_army.gd` 并运行 `--headless --path game --import`。
- **第一章局部烘焙**　在脚本命令末尾加 `-- --chapter`，只生成两张角色图集及建筑图集，直接沿用旧版或现有扩展图集前四行的抗锯齿像素。修改这四种造型时使用完整烘焙。
- **图集验收**　在已导入的工程运行 `--path game --audio-driver Dummy --script res://army/tests/check_army_stage.gd`，默认在 `build/verify-v10-art/` 输出肖像、器官与纹章总览、移植矩阵及双画幅战斗截图。图形窗口会检查全部军团贴图尺寸、图集边缘、寒霜恢复和 32 人首领战的绘制调用。在输出目录的 `base/` 下解出 `git archive f4617cb game/army/art` 后还会逐像素比对迁移前的角色和建筑。
