$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot -Parent)
. (Join-Path $PSScriptRoot godot.ps1)
Start-Process -FilePath (Find-T6Godot) -ArgumentList 'res://examples/fps_range.tscn' -WorkingDirectory (Get-Location).Path
