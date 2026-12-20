param([string]$Directory = 'res://gsc/custom', [string]$Output = 'res://build/scan', [string[]]$AdditionalDirectory = @())
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot -Parent)
. (Join-Path $PSScriptRoot godot.ps1)
$arguments = '--headless --script tools/scan.gd -- "' + $Directory + '" "' + $Output + '"'
foreach ($root in $AdditionalDirectory) { $arguments += ' "' + $root + '"' }
$exe = Find-T6Godot
$process = Start-Process -FilePath $exe -ArgumentList $arguments -PassThru -WindowStyle Hidden -Wait
exit $process.ExitCode
