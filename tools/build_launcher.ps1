# Builds the launcher into build\launcher\RMWLauncher.exe and puts it on the desktop. -NoDesktop leaves the desktop alone.
param([switch]$NoDesktop)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$config = @{}
foreach ($line in Get-Content "$root\launcher\config.txt") { if ($line -match '^(\w+)=(.*)$') { $config[$Matches[1]] = $Matches[2].Trim() } }
if ($config.repo -and $config.repo -notmatch '^[\w.-]+/[\w.-]+$') { throw 'repo in launcher\config.txt has to look like owner/name' }
# The level shown in the launcher has to use the game's table.
$game = [regex]::Match((Get-Content -Raw "$root\sunset\progress.gd"), '(?s)const RANKS := \[(.*?)\]').Groups[1].Value -replace '#.*', ''
$mine = [regex]::Match((Get-Content -Raw "$root\launcher\Core\Ranks.cs"), '(?s)Values = \{(.*?)\}').Groups[1].Value
if ((([regex]::Matches($game, '\d+') | ForEach-Object Value) -join ',') -ne (([regex]::Matches($mine, '\d+') | ForEach-Object Value) -join ',')) { throw 'launcher\Core\Ranks.cs differs from RANKS in sunset\progress.gd' }
$lobby = (Get-Content -Raw "$root\build\export\lobby.txt").Trim()
if ($lobby -notmatch '^wss://[\w.-]+(:\d{1,5})?/?$') { throw 'build\export\lobby.txt has no public address' }
New-Item -ItemType Directory -Force "$root\build\launcher" | Out-Null
$made = "$root\build\launcher\config.txt"
[IO.File]::WriteAllText($made, "repo=$($config.repo)`nlobby=$lobby`n")
dotnet build "$root\launcher\App" -c Release -v q -nologo "-p:Version=$($config.version)" "-p:ConfigFile=$made"
if ($LASTEXITCODE -ne 0) { throw 'The launcher does not build' }
$exe = "$root\build\launcher\RMWLauncher.exe"
Copy-Item "$root\build\launcher\bin\App\Release\net48\RMWLauncher.exe" $exe -Force
if (-not $NoDesktop) { Copy-Item $exe (Join-Path ([Environment]::GetFolderPath('Desktop')) 'RMWLauncher.exe') -Force }
"Launcher $($config.version) built for $(if ($config.repo) { 'github.com/' + $config.repo } else { 'no GitHub page yet' })"
