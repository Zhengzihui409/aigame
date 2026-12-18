# 西墙纹理生成

四个 Java 源文件是本项目的原创 Java2D 绘制程序。JDK 17 仅用于重制纹理。游戏直接读取已入库 PNG 和 Godot 导入设置。

在仓库根目录用 PowerShell 运行以下命令。每次创建独立空目录，避免改写原图。

```powershell
$src = (Resolve-Path tools/westwall).Path
$out = New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString()))
Push-Location $out.FullName
try {
    javac -encoding UTF-8 -d . "$src/*.java"
    if ($LASTEXITCODE -ne 0) { throw "javac failed" }
    java "-Djava.awt.headless=true" -cp . WestWall
    if ($LASTEXITCODE -ne 0) { throw "WestWall failed" }
    Get-FileHash -Algorithm SHA256 *.png
} finally {
    Pop-Location
}
Get-FileHash -Algorithm SHA256 game/army/art/rampart/*.png
```

按文件名比对摘要。水岸 `quay_stream.png` 和接地阴影 `wall_apron.png` 画在地面，立面 `western_curtain.png` 位于内外两组士兵之间。三层共用门楼原点，按两倍密度生成。`proof.png` 仅供对齐检查，连同编译产物留在输出目录。
