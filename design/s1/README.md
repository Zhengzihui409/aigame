# S1 统一卡面

S1 将已确认的 [S0 卡牌](../s0/README.md)做成双门守城可用的图集。这里记录 V0.5 / S1 的实际制作和验证。新方向可评估复用插画、针脚和徽记。旧费用宝石与手牌布局只适用于该版，兵种编组和增援的需求见[现行视觉计划](../../docs/visual-plan.md)。

## 从源稿到游戏

按 [S0 依赖说明](../s0/README.md)准备 Python 3.11+、resvg-py 0.5.0 和校验过的 Noto 字体。下列命令在仓库根目录执行，重新烘焙会覆盖 `game/art/cards/soul_cards.png`，不会改动存档或卡池。

```powershell
$py = ((Get-Content .env.local | Where-Object { $_ -like 'AIGAME_PYTHON=*' }) -split '=', 2)[1]
$env:PYTHONPATH = (Resolve-Path build/visual-s0/packages).Path
& $py -B design/s1/bake.py
if ($LASTEXITCODE) { throw 'Card bake failed' }
```

再按 [README](../../README.md) 的步骤导入和运行测试。图集使用无损压缩和多级缩略图。导出后游戏只读取 PNG 的导入资源，不使用 Python、SVG 制图脚本或网络服务。

| 图集索引 | 内容 |
| --- | --- |
| 0～14 | 按 `CardFace.KINDS` 排列的普通牌 |
| 15～29 | 同一顺序的缝魂底卡 |
| 30～44 | 主体与能力徽记 |
| 45～47 | 蛛网、背塔、缝线 |
| 48～51 | 驻城与战术费用，各有可用和灵力不足两种形态 |
| 52～55 | 损坏、选中、遗物框与提取物框 |

卡面逻辑尺寸 132×172。每格四周留 4 个逻辑像素，再按 1.5 倍烘焙为 210×270。图集共 8 列 7 行。图集不包含配方表。交换主体和副材时，基础形态与徽记顺序随之改变。数字读自 `game/data/cards.gd`，运行时按实际灵力分别选取费用宝石。名称单独绘制。

## 验收路径

- `game/tests/check_card_face.gd` 检查费用、名牌分行、图集范围、满手点击和取消。桌面运行时在脚本参数后加 `-- --visual`，生成 `build/cards-1280/` 或 `build/cards-1600/` 画面。
- 用带图形界面的 Godot 运行 `res://tests/check_journey_ui.gd`，附加 `-- --gray`，可回放无字画面，结果写入 `build/avd-s1/gray-宽度/`。测试专用 HUD 隐藏标签、遮掉已烘焙的费用数字，在写截图时转换灰度。正式游戏不会载入测试组件。
- [安卓回归](../../docs/android.md)检查战斗和跨夜选择，额外使用 `tools/test_card_edges.py` 在两种宽度上检查边牌和灵力状态。
- S1 沿用 V0.5 的版本号、模拟逻辑、包名和存档。要保留旧的 Windows 试玩程序，使用 `& .\tools\package_review.ps1 -Revision HEAD -Suffix S1`，每次只运行一个版本。

## 生成同尺寸对照

两版都运行种子 1214。1600×720 主动邀请，1280×720 跳过邀请，都带断点重启。V0.5 基线输入为 `build/avd-v0.5/cold-1600-1214/`、`build/avd-s1/baseline-1280-rerun/`，S1 输入为 `build/avd-s1/raid-1600/`、`build/avd-s1/quiet-1280/`。这些本地实测记录不进入 Git。

在上面的 Python 环境下运行 `& $py -B design/s1/compare.py`。脚本核对五夜结算、截图大小与日志，再把每组老版和新版分别放到上、下半幅，输出在 `build/review/S1/`。帧率和绘制调用以每 5 秒的调试采样为准，只取步数大于 1 且有活动单位的点，包含暂停。中位数降幅大于 10% 时脚本返回失败，需先排查再合入。
