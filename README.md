# 长夜孤城（暂名）

一款横屏、离线的卡牌守城 Roguelike。守住最后一团城火，把战败敌人的能力移植到自己的守军或建筑上。**V0.5 可玩五夜远征，也保留了双夜试炼。**

## 试玩

这台 Windows 电脑可直接双击 [Play.cmd](Play.cmd)。其他机器用 Godot 4.8 标准版导入 [game/project.godot](game/project.godot)，按 F5 运行。首次导入会生成本地资源缓存。

**S6 整合试玩版**位于本机 `build/verify-final/Nightwatch-0.5-Final.exe`，同目录的 `REPORT.md` 记录验证范围和文件摘要。旧版对照操作见[三版验收指南](docs/playtest.md)。

和原 V0.5 共用续玩进度，避免同时运行两个版本写同一局。手牌左上的盾形标驻城费用，菱形标战术费用，红色斜线表示当前灵力不足。冰蓝针脚表示缝魂造物，紫色第二圈表示二次异变。轻触可跳过入夜幕卡与缝合演出。

**点「开始守夜」进入出征准备。** 默认选择「五夜远征」和种子 1214。展开「自定义种子」可切换到 1785、6402 或随机种子，选好后点「出发守夜」。第一夜点「开始守夜」，给两门各建一座塔。过关后选新牌和遗物，第二夜尝试合成，第三、四夜可主动邀请敌军，第五夜迎战无冕骨王。想直接比较两种造物，选「双夜试炼」。

| 环节 | 操作提示 |
| --- | --- |
| 缝魂 | 先点主体，再点副材。也可把副材拖到主体上。点「交换」比较两种结果，确认前不消耗牌。驻城主体原位升级，其他成品优先进入起手 |
| 侦察 | 查看每波开始时间和两门压力。可跳过额外邀请，也能改选队伍、切换方向。守住后从复活、提取、变卖中选一种 |
| 调防 | 满格时，在开战前收回一座完好建筑或一名驻军，腾出位置。用金币修复损坏牌或在岗受损建筑 |
| 遗物 | 远征战前点「领主遗物」，或战斗暂停后点「查看遗物」。第三夜结算可选「二次异变」，让一件已合成的造物再获得一种不同能力。双夜试炼的同一位置可查看「试炼指南」 |

**中途退出**可点击「保存并返回」。重新打开游戏后选「继续守夜」，战斗恢复到暂停状态。每个原型版本使用自己的本地进度。V0.5 的两种模式共用一个进度，开始新征程时会在出发前确认替换。首页和战术暂停页均可打开「设置」，调整音乐、音效、震动、自动暂停和倍速记忆。偏好单独保存在 `user://settings.json`，损坏时原文件备份为 `settings.json.bak`。首页「缝魂录」可查看图鉴、勋章，或从守夜纪事复刻同种子战局。有续玩时须确认替换。档案保存在 `user://profile.json`，可在设置里独立重置。首页两秒内再按一次返回键或 Esc 退出。

| 操作 | 电脑操作 | 效果 |
| --- | --- | --- |
| 点牌后选目标，或拖牌到目标 | 鼠标点按或拖动 | 拿起牌时默认自动暂停。上排是驻城，下排是战术 |
| 再次点选中的牌或点空白 | Esc | 取消选牌，不扣灵力。原本的手动暂停保留 |
| 点左下抽牌堆或右下弃牌堆 | Esc 或点弹窗外 | 查看时自动暂停，关闭后恢复原暂停状态 |
| 开始守夜 / 暂停 / 继续 | 空格 | 暂停时仍可下令，恢复后生效 |
| 切换 1 倍与 2 倍速度 | F | 只改变时间推进速度 |
| 声音开关 / 重开 | M / R | 远征中重开须再次确认，会回到第一夜。死亡后可按原种子重来 |

基础起手 5 张、3 灵力，每 4 秒抽 1 张，每 3 秒回 1 灵，手牌与灵力上限均为 8。每门可驻 2 塔、1 卫。生物可长期驻防或临时增援 6 秒。战术牌可洗回，驻城牌暂离牌库。城火归零或首领突破时失败。最后一波清场且城火仍在时本夜获胜。

## 开发

**接手项目先读 [进度与交接](docs/progress.md)，再读 [开发手册](docs/handbook.md)。** 在仓库根目录运行下面的 PowerShell 命令。测试只依赖 Godot，不需要启动模拟器。

```powershell
$root = ((Get-Content .env.local | Where-Object { $_ -like 'AIGAME_TOOLS_ROOT=*' }) -split '=', 2)[1]
$Godot = Join-Path $root 'Godot-4.8\Godot_v4.8-stable_win64_console.exe'
& $Godot --headless --path game --import
if ($LASTEXITCODE) { throw 'Import failed' }
foreach ($file in Get-ChildItem game/tests/check_*.gd) {
    & $Godot --headless --path game --script "res://tests/$($file.Name)"
    if ($LASTEXITCODE) { throw "Test failed $($file.Name)" }
}
& $Godot --headless --path game --script res://tests/check_journey_ui.gd -- --skip
& $Godot --headless --path game --script res://tests/check_battle_fx.gd -- --skip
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
