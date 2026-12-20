$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot -Parent)
. (Join-Path $PSScriptRoot godot.ps1)
$preset = Get-Content export_presets.cfg -Raw
if ($preset -match '(?m)^exclude_filter="assets/\*' -or $preset -notmatch 'gsc/sunset/') {
    throw 'The Windows preset excludes gameplay files. Restore the Sunset filters before exporting.'
}
New-Item -ItemType Directory -Force build/slider_export | Out-Null
& (Join-Path $PSScriptRoot build.ps1) -Target template_release
if ($LASTEXITCODE) { exit $LASTEXITCODE }
$code = Invoke-T6Godot '--headless --export-release "Windows Desktop" build/slider_export/CodMashUp.exe' 'build/slider_export.log'
if ($code) { exit $code }
if (Select-String -Path build/slider_export.log -SimpleMatch 'res://gsc/original/') {
    throw 'Export included reference-only scripts.'
}
Copy-Item -LiteralPath third_party/godot-cpp/LICENSE.md -Destination build/slider_export/godot-cpp-LICENSE.md
$log = Join-Path (Get-Location) 'build/standalone.log'
$arguments = '--headless --fixed-fps 60 --log-file "' + $log + '" --quit-after 800 -- --sunset-export-test'
$binary = (Resolve-Path build/slider_export/CodMashUp.exe).Path
$process = Start-Process -FilePath $binary -ArgumentList $arguments -PassThru -WindowStyle Hidden -Wait
if ($process.ExitCode) { exit $process.ExitCode }
if (!(Select-String -Path $log -SimpleMatch 'PASS Sunset export tdm')) {
    throw 'The exported project exited without completing its scripted smoke test.'
}
if (Select-String -Path $log -SimpleMatch 'ERROR:') { throw 'Standalone match logged errors.' }
Get-Content -LiteralPath $log
