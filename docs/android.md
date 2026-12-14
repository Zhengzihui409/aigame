# Windows 与 Android 开发环境

[返回开发手册](handbook.md) · [本轮实测与交接](progress.md)

在 Windows x64 上编辑并导出横屏 Android 调试 APK。下面使用相对工具根目录的路径，工具、签名文件、SDK 和构建产物均留在 Git 仓库外。保留已有 Java、Gradle、IDE 和系统环境变量。

## 准备工具

1. 从 [Godot 4.8 官方归档](https://godotengine.org/download/archive/4.8-stable/)选择 Windows x86_64 标准版和同版本标准导出模板。下载包按[官方发布页](https://github.com/godotengine/godot-builds/releases/tag/4.8-stable)核对摘要。编辑器与模板必须版本匹配。
2. 使用隔离的编辑器目录。首次启动前在可执行文件旁创建空文件 `_sc_`，让设置、模板、缓存留在同目录的 `editor_data/`。将模板包内 `templates/` 的内容放在 `editor_data/export_templates/4.8.stable/`，应能直接看到 `android_debug.apk`。
3. 使用 [Temurin OpenJDK 17](https://adoptium.net/temurin/releases/?version=17) 和 [Android 命令行工具](https://developer.android.com/studio#command-tools)。按 [Godot 4.8 安卓手册](https://docs.godotengine.org/en/4.8/tutorials/export/exporting_for_android.html)配置 Platform Tools、Build Tools 36.1.0、Android 36 平台、NDK 29.0.14206865、CMake 3.22.1。普通模板导出和需要原生编译的 Gradle 构建分开验收。
4. 在编辑器设置的 Android 导出项中指向本机 JDK 根目录和 SDK 根目录。SDK 下应有 `platform-tools/adb.exe`。只用独立调试密钥做开发。正式包需要单独安排签名与安全备份。

## 接手这台 Windows 机器

仓库根目录的 `.env.local` 已被 Git 忽略，`AIGAME_TOOLS_ROOT` 记录本机工具目录。下列命令只读取该路径。新机器先按上节准备环境，独立样例和检查脚本仅随本机安装保留。

```powershell
$entry = Get-Content -LiteralPath .\.env.local | Where-Object { $_ -like 'AIGAME_TOOLS_ROOT=*' } | Select-Object -First 1
if (-not $entry) { throw 'Missing AIGAME_TOOLS_ROOT' }
$toolsRoot = ($entry -split '=', 2)[1]
$Godot = Join-Path $toolsRoot 'Godot-4.8\Godot_v4.8-stable_win64_console.exe'
$python = ((Get-Content .env.local | Where-Object { $_ -like 'AIGAME_PYTHON=*' }) -split '=', 2)[1]
& $Godot --version
& (Join-Path $toolsRoot 'Verify-Android.ps1')
```

工具目录内的 `Open-Godot.cmd` 打开项目管理器。独立样例位于 `checks/android-smoke/`，包名 `org.aigame.envcheck`。复验会重新导入样例，运行无界面场景，覆盖 `checks/aigame-environment-test.apk` 与三份检查日志，并校验签名、包名及 CPU 架构。脚本不会安装到手机，不影响系统 Java 与 Gradle。样例仅验证工具链。

## 验证顺序

- 用控制台版本查询引擎版本，确认 JDK、ADB 与 SDK 组件可用。通过不依赖游戏的测试工程验证编辑器导入、脚本执行、命令行导出、APK 包信息和签名。记录实际结果及遗漏项。
- 正式工程位于 `game/`，已配置名为 `Android` 的调试导出预设。下例假定当前目录为仓库根目录且 `$Godot` 指向控制台程序。

```powershell
New-Item -ItemType Directory -Force -Path .\build | Out-Null
& $Godot --headless --path .\game --import
if ($LASTEXITCODE -ne 0) { throw 'Import failed' }
& $Godot --headless --path .\game --export-debug Android "$PWD\build\nightwatch-v0.2-debug.apk"
if ($LASTEXITCODE -ne 0) { throw 'Export failed' }
```

- 开发版 APK 勾选 `x86_64` 供本机 Android 模拟器使用，可同时包含 `arm64-v8a`。只含 ARM64 的包不能作为本机 x86_64 模拟器的可靠测试基线。发布架构单独确定。
- 完整版前，先在电脑模拟器验收。不要给用户手机安装测试包，也不要求用户提供手机下载反馈。完整版后再按[技术分册](architecture.md)单列触感、兼容和性能的真机测试。

## V0.2 游戏回归

下例在专用模拟器上重启并测试游戏，保留应用数据。先完成所有 Godot 导入、导出和干净副本检查，再启动或核对模拟器。Godot 的编辑器进程退出时可能重启 ADB，已观察到并行导入会令测试脚本暂时找不到模拟器。若遇到该情况，等目标恢复为 `device`，重新核对 AVD 名再运行脚本。需 Python 3.11+，仅用标准库。

```powershell
& (Join-Path $toolsRoot 'Start-Emulator.ps1')
$adb = Join-Path $toolsRoot 'android-sdk\platform-tools\adb.exe'
$target = 'emulator-5580'
$name = (& $adb -s $target emu avd name | Select-Object -First 1)
if ("$name".Trim() -ne 'Aigame_API36') { throw 'Unexpected AVD' }
& $adb -s $target install --no-incremental -r .\build\nightwatch-v0.2-debug.apk
if ($LASTEXITCODE -ne 0) { throw 'Install failed' }
& $python tools/test_emulator.py
```

回归脚本以 1600×720 横屏为基准，实际点按、拖动、取消、暂停下令、倍速和重开。比较持牌及暂停截图、失败与获胜结果、四次开局初始状态哈希。脚本按暂停时的手牌实例 ID 与数量计算坐标。日志和截图留在 `build/avd-v0.2/`，V0.1 旧证据位于 `build/avd/`。若首次运行有系统全屏提示，先处理提示后重测。若由本次测试启动该 AVD，完成全部检查后再用 `& $adb -s $target emu kill` 关闭。

## 模拟器的使用边界

本机 AVD 名为 `Aigame_API36`，系统镜像为 Android 16 / API 36 AOSP x86_64。配置保存在工具根目录的 `avd/`。使用 [Windows 虚拟化加速](https://developer.android.com/studio/run/emulator-acceleration)和宿主显卡，启动参数包含 `-gpu host -feature -Vulkan`。软件图形后端曾出现着色器链接错误，切到宿主显卡后复验通过。命令行参数见[安卓模拟器手册](https://developer.android.com/studio/run/emulator-commandline)。

**本机快速复验**　先运行「接手这台 Windows 机器」中的环境检查，再执行下列命令。脚本后台启动专用模拟器或复用同名实例，等待安卓启动结束。只在刚刚由你启动的实例上执行后文的关闭命令。

```powershell
& (Join-Path $toolsRoot 'Start-Emulator.ps1')
$adb = Join-Path $toolsRoot 'android-sdk\platform-tools\adb.exe'
$target = 'emulator-5580'
$name = (& $adb -s $target emu avd name | Select-Object -First 1)
if ("$name".Trim() -ne 'Aigame_API36') { throw 'Check the emulator target' }
& $adb -s $target install -r (Join-Path $toolsRoot 'checks\aigame-environment-test.apk')
if ($LASTEXITCODE -ne 0) { throw 'Install failed' }
& $adb -s $target shell am start -W -n org.aigame.envcheck/com.godot.game.GodotAppLauncher
& $adb -s $target logcat -d -s godot:I AndroidRuntime:E
```

等待当前进程打印 `AIGAME_SCENE_OK Android` 后再截图。首次启动可能有 Android 的全屏提示框，先确认画面并关闭提示，再记录应用本身。用 `adb -s emulator-5580 shell screencap -p /data/local/tmp/aigame-check.png` 后通过 `adb pull` 获取 PNG，拉取时同样显式指定 `-s emulator-5580`。结束自启实例用 `& $adb -s $target emu kill`。

1. 按本机约定设置**当前进程**的 `ANDROID_HOME` 为工具目录下的 `android-sdk`，`ANDROID_AVD_HOME` 为 `avd`。先运行 `emulator.exe -accel-check` 和 `emulator.exe -list-avds`。
2. 用未占用的端口启动指定 AVD。当前约定端口 5580，ADB 目标为 `emulator-5580`。安装前检查 `adb -s emulator-5580 emu avd name` 和 `adb -s emulator-5580 shell getprop sys.boot_completed`，确认名称与启动状态。若端口已被其他虚拟机使用，停止对该端口操作。
3. 用显式的模拟器目标安装调试包。记录包名、启动结果、前台场景、截图或日志。遇到黑屏、错位等情况时记录横屏尺寸、图形后端和复现步骤。测试后关掉由本次任务启动的模拟器，避免持续占用资源。
4. 本机独立样例与正式游戏的包名、存档和验收记录要分开。打包、模拟器安装、成功启动和看见预期画面是不同的检查项。

## 首次导出容易遗漏的设置

- 在 `project.godot` 的 `[rendering]` 下启用 `textures/vram_compression/import_etc2_astc=true`，再重新导入资源。
- 在 `[application]` 中设置可用的 `config/icon`，并在导出预设中保留 `include_filter` 和 `exclude_filter` 两项，即使内容为空。提交无凭据的导出预设，排除 `.godot/`、密钥和导出产物。
- 同时检查退出码、日志内的 `ERROR:`、输出时间与签名。此次样例曾在未配置图标时返回 0 并输出错误信息，已修复后复验。
- 若 SDK 管理器下载清单失败，先确认官方仓库的 HTTPS 连接。此次只对安装子进程调整代理，使用 Google 官方清单与 Android CLI，未改系统网络配置。

## 维护

升级引擎时同时核对模板、插件、工具链和旧档。保留上一个通过验收的可用环境。命令行参数见 [Godot CLI](https://docs.godotengine.org/en/4.8/tutorials/editor/command_line_tutorial.html)。未来如扩展到 iOS，还需 [macOS 与 Xcode](https://docs.godotengine.org/en/4.8/tutorials/export/exporting_for_ios.html)。
