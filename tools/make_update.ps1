# Makes the files of the next GitHub release from the tested game in build\resolution_export. Only what changed since the
# newest release goes in. Notes for the players: launcher\notes.txt, one per line.
# -Publish also uploads it with GitHub's own tool (gh). Without it the files are left in build\github.
# Never delete earlier releases: the launcher still takes unchanged pieces from them.
param([string]$Version, [switch]$Publish)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$config = @{}
foreach ($line in Get-Content "$root\launcher\config.txt") { if ($line -match '^(\w+)=(.*)$') { $config[$Matches[1]] = $Matches[2].Trim() } }
if ($config.repo -notmatch '^[\w.-]+/[\w.-]+$') { throw 'Write your GitHub page into launcher\config.txt first, like repo=owner/name' }
$page = "https://github.com/$($config.repo)"
$work = "$root\build\github"
New-Item -ItemType Directory -Force "$work\files" | Out-Null
$before = "$work\before.gz"
if (Test-Path $before) { Remove-Item $before }
[Net.ServicePointManager]::SecurityProtocol = 'Tls12'
$ProgressPreference = 'SilentlyContinue'
$last = $null
try { $text = (Invoke-WebRequest -UseBasicParsing "$page/releases/latest/download/update.txt").Content; if ($text -is [byte[]]) { $text = [Text.Encoding]::UTF8.GetString($text) } }
catch { if ($_.Exception.Response.StatusCode.value__ -ne 404) { throw }; $text = '' }
if ($text -match '(?m)^version\t(\S+)') {
    $last = [version]$Matches[1]
    Invoke-WebRequest -UseBasicParsing "$page/releases/download/v$last/manifest.gz" -OutFile $before
} else { "No release on $page yet. This is the first one, with the whole game." }
if (-not $Version) { $Version = if ($last) { "$($last.Major).$($last.Minor).$($last.Build + 1)" } else { '1.0.0' } }
if ($last -and [version]$Version -le $last) { throw "Version $Version is not newer than $last" }
& "$PSScriptRoot\build_launcher.ps1" -NoDesktop
dotnet build "$root\launcher\Pack" -c Release -v q -nologo
if ($LASTEXITCODE -ne 0) { throw 'Pack does not build' }
$from = "$root\build\resolution_export"
$dll = [regex]::Match((Get-Content -Raw "$root\addons\t6_runtime\t6.gdextension"), '(?m)^windows\.release\.x86_64\s*=\s*"res://[^"]+/(t6\.[0-9a-f]{16}\.windows\.template_release\.x86_64\.dll)"').Groups[1].Value
Copy-Item "$from\CodMashUp.exe" "$work\files\RMW.exe" -Force
Copy-Item "$root\build\export\lobby.txt", "$root\THIRD_PARTY_LICENSES.md" "$work\files" -Force
Copy-Item "$root\third_party\godot-cpp\LICENSE.md" "$work\files\godot-cpp-LICENSE.md" -Force
$out = "$work\v$Version"
if (Test-Path $out) { Remove-Item "$out\*" }
$args_ = @("out=$out", "version=$Version", "launcher=$root\build\launcher\RMWLauncher.exe", "launcher-version=$($config.version)", "notes=$root\launcher\notes.txt")
if (Test-Path $before) { $args_ += "before=$before" }
& "$root\build\launcher\bin\Pack\Release\net48\Pack.exe" @args_ "$work\files\RMW.exe" "$from\$dll" "$work\files\lobby.txt" "$work\files\THIRD_PARTY_LICENSES.md" "$work\files\godot-cpp-LICENSE.md"
if ($LASTEXITCODE -ne 0) { throw 'Packing failed' }
if ($Publish) {
    if (-not (Get-Command gh -ErrorAction SilentlyContinue)) { throw 'GitHub''s tool gh is not installed: winget install GitHub.cli, then gh auth login' }
    # A draft until everything is there, so nobody sees half an update.
    gh release create "v$Version" --repo $config.repo --draft --title "RMW $Version" --notes-file "$root\launcher\notes.txt" (Get-ChildItem $out -File | ForEach-Object FullName)
    if ($LASTEXITCODE -ne 0) { throw 'Upload failed. Delete the draft on GitHub and try again.' }
    gh release edit "v$Version" --repo $config.repo --draft=false --latest
    if ($LASTEXITCODE -ne 0) { throw 'Uploaded, but still a draft. Press Publish on GitHub.' }
    "Published: $page/releases/tag/v$Version"
} else { "Files for release v$Version are in $out" }
