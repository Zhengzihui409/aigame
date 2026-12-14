# 长夜孤城（暂名）

一款横屏、离线的 Android 卡牌守城游戏。**V0.4 双夜试炼**可以主动邀请一支额外敌军，夺取能力，在次夜投入实战。

## 试玩

这台 Windows 电脑可直接双击 [Play.cmd](Play.cmd)。其他机器用 Godot 4.8 标准版导入 [game/project.godot](game/project.godot)，按 F5 运行。首次导入会生成本地资源缓存。

进入「战前整备」，看箭塔和蜘蛛的预览。点「交换」比较两种结果，只有「确认合成」会消耗卡牌。也可以点「重新选择」后先选主体、再选副材，或直接把副材拖到主体上。成品优先进入起手。

**在「侦察邀敌」里确定风险。** 先看三波敌军会从哪里来，再选织蛛群、重甲队或疾狼群，指定东西门，或者跳过。开战前可以反悔。守住后，复活、提取、变卖只能选一种。次夜可用装备好的塔继续守城，也能在「修复调防」中收回完好驻军或用金币修塔。

**第一张牌可以这样用。** 点一下蛛网箭塔，选西门「驻城」，花 2 灵力放一座能减速的塔。等东门蜘蛛靠近，把第二张普通箭塔拖到东门「战术」，花 1 灵力齐射。想临时改变主意，松到空白处即可取消。

| 操作 | 电脑操作 | 效果 |
| --- | --- | --- |
| 点牌后选目标，或拖牌到目标 | 鼠标点按或拖动 | 拿起牌时自动暂停。上排是驻城，下排是战术 |
| 再次点选中的牌或点空白 | Esc | 取消选牌，不扣灵力。原本的手动暂停保留 |
| 开始守夜 / 暂停 / 继续 | 空格 | 暂停时仍可下令，恢复后生效 |
| 切换 1 倍与 2 倍速度 | F | 只改变时间推进速度 |
| 声音开关 / 立即重开 | M / R | 触屏可在暂停或结算页面重开 |

起手 5 张、3 灵力，每 4 秒抽 1 张，每 3 秒回 1 灵，手牌与灵力上限均为 8。每门可驻 2 塔、1 卫。守卫或蜘蛛可长期驻防或临时增援 6 秒。震荡只能用作战术，会击退所选一路的敌人。战术牌可洗回，驻城牌暂离牌库。城火归零就会失守，第三波清场且城火仍在即获胜。可暂停后保存返回、从首页继续。恢复战斗后手动点击「继续」，不结算后台时间。

## 开发

**接手项目先读 [进度与交接](docs/progress.md)，再读 [开发手册](docs/handbook.md)。** 在仓库根目录运行下面的 PowerShell 命令。测试只依赖 Godot，不需要启动模拟器。

```powershell
$root = ((Get-Content .env.local | Where-Object { $_ -like 'AIGAME_TOOLS_ROOT=*' }) -split '=', 2)[1]
$Godot = Join-Path $root 'Godot-4.8\Godot_v4.8-stable_win64_console.exe'
& $Godot --headless --path game --import
& $Godot --headless --path game --script res://tests/check_watch.gd
& $Godot --headless --path game --script res://tests/check_input.gd
& $Godot --headless --path game --script res://tests/check_forge.gd
& $Godot --headless --path game --script res://tests/check_store.gd
& $Godot --headless --path game --script res://tests/check_workshop.gd
& $Godot --headless --path game --script res://tests/check_invites.gd
& $Godot --headless --path game --script res://tests/check_camp.gd
```

Android 构建与模拟器回归步骤见[环境分册](docs/android.md)。游戏使用单独的包名 `org.aigame.nightwatch`。

| 我要做什么 | 从这里开始 |
| --- | --- |
| 了解已定方向、优先级和验收条件 | [开发手册](docs/handbook.md) |
| 设计一局游戏、卡牌与合成 | [玩法分册](docs/gameplay.md) |
| 实现模拟、触控、存档与性能测试 | [技术分册](docs/architecture.md) |
| 探索非像素 2D 风格、制作分件动画 | [美术分册](docs/art.md) |
| 准备 Windows 和安卓工具链 | [开发环境与验证](docs/android.md) |
| 查询当前状态、证据和下一步 | [进度与交接](docs/progress.md) |

## 协作

- [开发规范](AGENTS.md) 适用于开发者和参与项目的 AI 助手。
- [素材登记表](docs/assets.md) 记录素材来源、使用范围和署名要求。
- GitHub 提供[玩法提案](.github/ISSUE_TEMPLATE/gameplay.md)、[缺陷报告](.github/ISSUE_TEMPLATE/bug.md)和[合并请求](.github/pull_request_template.md)模板。
