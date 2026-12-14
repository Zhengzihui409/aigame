# 缝魂 · S0 矢量样稿

这是双门守城阶段的静态设计档案。新方案沿用缝魂主题，单战线构图仍需验证。见[现行美术分册](../../docs/art.md)。

2026-12-14 确认采用冰蓝魂光 `#A7ECFF`、132×172 手牌，以及城火居中、首领预警跟随进场侧的构图。S0 不参与游戏导出。

打开本机 `build/review/S0/index.html`。点「卡牌」看四类卡面和四种状态。工坊点「交换主次」先收回西门箭塔，再展示箭塔作副材的移动蜘蛛。右上角可切换画幅，下方可拖动新旧分界线或查看无字灰度。这里切换的是静态稿。

## 交付与复现

- 三张主稿为 `01-cards.png`、`02-workshop.png`、`03-battle.png`。同名分层 SVG 在 `svg/`，文字可编辑，需安装与 [字体登记](../../docs/assets.md) 相同的 Noto CJK 字体才能复现相同字宽。宽幅文件以 `-wide` 结尾。
- `04-*-compare*.png` 上半为 V0.5 原始实测截图，下半为同像素尺寸样稿。战斗按种子 1214 第五夜 01:11 取材。1280 用跳过邀请路线，1600 用主动邀敌路线，各自保留原始手牌、构筑与数值。工坊对照采用第二夜同一时刻的箭塔、蜘蛛组合。`05-recalled` 和 `06-mobile` 是额外的交换对照。
- `ink.py` 定义色彩、织纹和画笔，`art/` 保存原创角色与场景。修改夜谷时运行 `python design/s0/valley.py`。其余物件在 `relics.py`，卡面在 `faces.py`，工坊在 `loom.py`，战斗在 `fortress.py`。主卡、缝线、徽记与魂光按层复用。
- 导出器使用 Python 3.11+ 和固定版本的 resvg-py。后者只负责离线矢量栅格化。先按素材登记准备两份已校验的字体。没有本地模拟器截图时仍可生成新稿，查看器会隐藏缺失的对照入口。

在仓库根目录使用 PowerShell。本机用隔离目录安装依赖，游戏运行无需 Python。

```powershell
$py = ((Get-Content .env.local | Where-Object { $_ -like 'AIGAME_PYTHON=*' }) -split '=', 2)[1]
uv pip install --python "$py" --target build/visual-s0/packages resvg-py==0.5.0
$env:PYTHONPATH = (Resolve-Path build/visual-s0/packages).Path
& $py -B design/s0/render.py
if ($LASTEXITCODE) { throw 'Render failed' }
```

渲染时检查主稿内的 ID、引用、实际文字尺寸与画幅。灰度稿先隐藏所有文字，再对完整图层去色。三秒识别和操作手感仍需真人试玩评估。
