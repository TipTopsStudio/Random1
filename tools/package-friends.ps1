param([string]$Address)
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot
$session = Join-Path $PSScriptRoot 'lobby.txt'
if (!$Address -and (Test-Path -LiteralPath $session)) { $Address = [IO.File]::ReadAllText($session).Trim() }
if (!$Address) { $Address = Read-Host 'Host setup only - public HTTPS or WSS relay URL' }
$Address = $Address.Trim() -replace '^https://','wss://'
if ($Address -ne 'ws://127.0.0.1:28746' -and ($Address -notmatch '^wss://[a-zA-Z0-9.-]+(:[0-9]{1,5})?/?$' -or ![Uri]::IsWellFormedUriString($Address,'Absolute'))) { throw 'Expected the HTTPS or WSS address of the lobby relay.' }
[IO.File]::WriteAllText($session,$Address,[Text.Encoding]::ASCII)
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = Join-Path $PSScriptRoot ("Friends-"+(Get-Date -Format 'yyyyMMdd-HHmmss')+".zip")
$archive = [IO.Compression.ZipFile]::Open($zip,'Create')
try {
    foreach ($file in Get-ChildItem -LiteralPath $PSScriptRoot -File) {
        if ($file.Name -in @('CodMashUp.exe','lobby.txt','THIRD_PARTY_LICENSES.md','godot-cpp-LICENSE.md') -or $file.Name -like 't6.*.dll') {
            [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive,$file.FullName,'CodMashUp/'+$file.Name,[IO.Compression.CompressionLevel]::NoCompression) | Out-Null
        }
    }
} finally { $archive.Dispose() }
Write-Host "Share this file privately: $zip"
