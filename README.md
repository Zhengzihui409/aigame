# 长夜孤城（暂名）

一款横屏、离线的 Android 守城游戏。当前可玩版本为 **V0.1 雾谷守夜**。在约一分钟内调遣骷髅守卫，保护城火，挡住东西两门的三波敌军。卡牌、合成和主动邀敌安排在后续版本。

## 试玩

这台 Windows 电脑可直接双击 [Play.cmd](Play.cmd)。其他机器用 Godot 4.8 标准版导入 [game/project.godot](game/project.godot)，按 F5 运行。首次导入会生成本地资源缓存。

| 操作 | 电脑快捷键 | 效果 |
| --- | --- | --- |
| 开始守夜 / 暂停 / 继续 | 空格 | 暂停时仍可下令，恢复后生效 |
| 西门 / 东门增援 | A、D 或左右方向键 | 两门共用待命守卫。每 6 秒补 1 名，最多待命 3 名，每门最多驻守 2 名 |
| 城火震荡 | S | 对两侧在场敌人造成伤害并将其推开，冷却 14 秒 |
| 切换 1 倍与 2 倍速度 | F | 只改变时间推进速度 |
| 声音开关 / 立即重开 | M / R | 触屏可在暂停或结算页面重开 |

开局两门各派一名，看守卫血条决定下一次增援方向。城火归零就会失守，第三波清场且城火仍在即获胜。每次重开使用同一波次和种子，可比较不同打法。切到后台自动暂停，尚未支持进程被回收后的续玩。

## 开发

**接手项目先读 [进度与交接](docs/progress.md)，再读 [开发手册](docs/handbook.md)。** 在仓库根目录运行下面的 PowerShell 命令。测试只依赖 Godot，不需要启动模拟器。

```powershell
$root = ((Get-Content .env.local | Where-Object { $_ -like 'AIGAME_TOOLS_ROOT=*' }) -split '=', 2)[1]
$Godot = Join-Path $root 'Godot-4.8\Godot_v4.8-stable_win64_console.exe'
& $Godot --headless --path game --import
& $Godot --headless --path game --script res://tests/check_watch.gd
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
