# Windows 与 Android 开发环境

[返回开发手册](handbook.md) · [本轮实测与交接](progress.md)

在 Windows x64 上编辑并导出横屏 Android 调试 APK。下面使用相对工具根目录的路径，工具、签名文件、SDK 和构建产物均留在 Git 仓库外。保留已有 Java、Gradle、IDE 和系统环境变量。

## 准备工具

1. 从 [Godot 4.8 官方归档](https://godotengine.org/download/archive/4.8-stable/)选择 Windows x86_64 标准版和同版本标准导出模板。下载包按[官方发布页](https://github.com/godotengine/godot-builds/releases/tag/4.8-stable)核对摘要。编辑器与模板必须版本匹配。
2. 使用隔离的编辑器目录。首次启动前在可执行文件旁创建空文件 `_sc_`，让设置、模板、缓存留在同目录的 `editor_data/`。将模板包内 `templates/` 的内容放在 `editor_data/export_templates/4.8.stable/`，应能直接看到 `android_debug.apk`。
3. 使用 [Temurin OpenJDK 17](https://adoptium.net/temurin/releases/?version=17) 和 [Android 命令行工具](https://developer.android.com/studio#command-tools)。按 [Godot 4.8 安卓手册](https://docs.godotengine.org/en/4.8/tutorials/export/exporting_for_android.html)配置 Platform Tools、Build Tools 36.1.0、Android 36 平台、NDK 29.0.14206865、CMake 3.22.1。普通模板导出和需要原生编译的 Gradle 构建分开验收。
4. 在编辑器设置的 Android 导出项中指向本机 JDK 根目录和 SDK 根目录。SDK 下应有 `platform-tools/adb.exe`。只用独立调试密钥做开发。正式包需要单独安排签名与安全备份。

## 验证顺序

- 用控制台版本查询引擎版本，确认 JDK、ADB 与 SDK 组件可用。通过不依赖游戏的测试工程验证编辑器导入、脚本执行、命令行导出、APK 包信息和签名。记录实际结果及遗漏项。
- 正式工程创建后再运行下列命令。先在 `game/` 配好名为 `Android` 的导出预设，使用调试密钥，确保输出目录在项目导入范围之外。下例假定当前目录为仓库根目录且 `$Godot` 指向控制台程序。

```powershell
New-Item -ItemType Directory -Force -Path .\build | Out-Null
& $Godot --headless --path .\game --import
if ($LASTEXITCODE -ne 0) { throw 'Import failed' }
& $Godot --headless --path .\game --export-debug Android "$PWD\build\aigame-debug.apk"
if ($LASTEXITCODE -ne 0) { throw 'Export failed' }
```

- 在已授权的安卓手机上打开 USB 调试，用数据线连接，确认 ADB 列表中目标处于 `device` 状态。在编辑器选择可运行的 Android 预设并[部署到设备](https://docs.godotengine.org/en/4.8/tutorials/export/one-click_deploy.html)。仅在目标明确且已获准时安装。不要为处理签名冲突直接卸载有存档的应用。
- 真机验收按[技术分册](architecture.md)执行。先验证断网启动、横屏安全区、触控暂停、恢复和重开，再做性能测试。保留构建版本与测试范围，不写入设备标识。

## 维护

升级引擎时同时核对模板、插件、工具链和旧档。保留上一个通过验收的可用环境。命令行参数见 [Godot CLI](https://docs.godotengine.org/en/4.8/tutorials/editor/command_line_tutorial.html)。未来如扩展到 iOS，还需 [macOS 与 Xcode](https://docs.godotengine.org/en/4.8/tutorials/export/exporting_for_ios.html)。
