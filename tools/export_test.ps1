param([string]$OutputDir = 'build/export')
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot -Parent)
. (Join-Path $PSScriptRoot godot.ps1)
$preset = Get-Content export_presets.cfg -Raw
if ($preset -match '(?m)^exclude_filter="assets/\*' -or $preset -notmatch 'gsc/sunset/') {
    throw 'The Windows preset excludes gameplay files. Restore the Sunset filters before exporting.'
}
New-Item -ItemType Directory -Force "$OutputDir" | Out-Null
& (Join-Path $PSScriptRoot build.ps1) -Target template_release
if ($LASTEXITCODE) { exit $LASTEXITCODE }
$code = Invoke-T6Godot ('--headless --export-release "Windows Desktop" "' + $OutputDir + '/CodMashUp.exe"') 'build/export.log'
if ($code) { exit $code }
if (Select-String -Path build/export.log -SimpleMatch 'res://gsc/original/') {
    throw 'Export included reference-only scripts.'
}
Copy-Item -LiteralPath third_party/godot-cpp/LICENSE.md -Destination "$OutputDir/godot-cpp-LICENSE.md"
$log = Join-Path (Get-Location) 'build/standalone.log'
$arguments = '--headless --fixed-fps 60 --log-file "' + $log + '" --quit-after 800 -- --sunset-export-test'
$binary = (Resolve-Path "$OutputDir/CodMashUp.exe").Path
$process = Start-Process -FilePath $binary -ArgumentList $arguments -PassThru -WindowStyle Hidden -Wait
if ($process.ExitCode) { exit $process.ExitCode }
if (!(Select-String -Path $log -SimpleMatch 'PASS Sunset export tdm')) {
    throw 'The exported project exited without completing its scripted smoke test.'
}
if (Select-String -Path $log -SimpleMatch 'ERROR:') { throw 'Standalone match logged errors.' }
Get-Content -LiteralPath $log

$ffaLog = Join-Path (Get-Location) 'build/standalone-ffa.log'
$arguments = '--headless --fixed-fps 60 --log-file "' + $ffaLog + '" --quit-after 800 -- --sunset-export-test --ffa'
$process = Start-Process -FilePath $binary -ArgumentList $arguments -PassThru -WindowStyle Hidden -Wait
Get-Content -LiteralPath $ffaLog
if ($process.ExitCode -or !(Select-String -Path $ffaLog -SimpleMatch 'PASS Sunset export ffa') -or (Select-String -Path $ffaLog -SimpleMatch 'ERROR:')) {
    throw 'Free-for-All export failed.'
}

# Publish only after the standalone release passes both match tests.
$desktop = [Environment]::GetFolderPath('DesktopDirectory')
if (!$desktop) { throw 'Windows Desktop folder unavailable.' }
python (Join-Path $PSScriptRoot 'publish_friends.py') (Split-Path -Parent $binary) $desktop
if ($LASTEXITCODE) { throw 'Desktop friends ZIP update failed.' }
