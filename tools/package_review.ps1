# Create a self-contained Windows preview from a committed revision.
# The game checkout is left untouched. Run separately from ADB tests.
param(
    [string]$Revision = 'HEAD',
    [ValidatePattern('^[A-Za-z0-9_-]*$')][string]$Suffix = ''
)

$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$entry = Get-Content -LiteralPath (Join-Path $repo '.env.local') | Where-Object { $_ -like 'AIGAME_TOOLS_ROOT=*' } | Select-Object -First 1
if (-not $entry) { throw 'AIGAME_TOOLS_ROOT is missing' }
$godot = Join-Path (($entry -split '=',2)[1]) 'Godot-4.8\Godot_v4.8-stable_win64_console.exe'
$hash = git -C $repo rev-parse --verify --end-of-options "$Revision^{commit}"
if ($LASTEXITCODE -ne 0 -or $hash -notmatch '^[a-f0-9]{40}$') { throw "Invalid revision $Revision" }

$stage = Join-Path $repo ('build\windows-' + $hash.Substring(0,8) + '-' + [guid]::NewGuid().ToString('N').Substring(0,6))
$out = Join-Path $repo 'build\review'
New-Item -ItemType Directory -Force -Path $stage,$out | Out-Null
git -C $repo archive --format=zip --output="$stage\source.zip" $hash -- game
if ($LASTEXITCODE -ne 0) {throw 'git archive failed'}
Expand-Archive -LiteralPath "$stage\source.zip" -DestinationPath $stage
$project = Join-Path $stage 'game'
$version = [regex]::Match([IO.File]::ReadAllText("$project\project.godot"),'(?m)^config/version="([0-9.]+)"').Groups[1].Value
if ($version -notmatch '^\d+\.\d+\.\d+$') {throw 'Version missing'}
$name = "Nightwatch-$version"
if ($Suffix) { $name += "-$Suffix" }
$file = Join-Path $out "$name.exe"
$preset = @'

[preset.1]
name="Windows"
platform="Windows Desktop"
runnable=false
export_filter="all_resources"
include_filter="art/type/OFL.txt"
exclude_filter="tests/*,tools/*"

[preset.1.options]
binary_format/architecture="x86_64"
binary_format/embed_pck=true
application/modify_resources=false
debug/export_console_wrapper=0
'@
[IO.File]::AppendAllText("$project\export_presets.cfg",$preset,[Text.UTF8Encoding]::new($false))
function Invoke-NightwatchBuild {
    param([string]$Name, [string[]]$Arguments)
    $ErrorActionPreference = 'Continue'
    $report = & $godot --headless --path $project @Arguments 2>&1
    $rc = $LASTEXITCODE
    $report | ForEach-Object { $_.ToString() } | Set-Content -Encoding UTF8 -LiteralPath "$stage\$Name.log"
    if ($rc -ne 0 -or $report -match 'ERROR:|SCRIPT ERROR|FATAL') {
        $report | Select-Object -Last 10
        throw "See $stage\$Name.log"
    }
}
Invoke-NightwatchBuild 'import' @('--import')
Invoke-NightwatchBuild 'windows' @('--export-release','Windows',"$stage\Nightwatch.exe")
if ((Get-Item -LiteralPath "$stage\Nightwatch.exe").Length -lt 1MB -or (Test-Path -LiteralPath "$stage\Nightwatch.pck")) {
    throw 'Expected one Windows executable with embedded resources'
}
$run = Start-Process -FilePath "$stage\Nightwatch.exe" -WorkingDirectory $stage -WindowStyle Hidden -PassThru -ArgumentList @('--headless','--quit-after','8','--log-file',"$stage\smoke.log")
if (-not $run.WaitForExit(40000) -or $run.ExitCode -ne 0) { throw "Startup failed: $stage" }
$log = Get-Content -LiteralPath "$stage\smoke.log" -Encoding UTF8
if ($log -match 'ERROR:|SCRIPT ERROR' -or -not ($log -match "NIGHTWATCH ready version=$version")) {throw "Check $stage\smoke.log"}
Copy-Item -LiteralPath "$stage\Nightwatch.exe" -Destination $file
Write-Output "OK $version $hash $file"
Get-FileHash -LiteralPath $file | Select-Object -ExpandProperty Hash
