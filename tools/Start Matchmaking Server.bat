@echo off
setlocal
title RMW - Matchmaking Server
cd /d "%~dp0"
if not exist "CodMashUp.exe" (
  echo Put this file in the same folder as CodMashUp.exe.
  pause
  exit /b 1
)
echo Starting matchmaking server...
powershell.exe -NoProfile -Command ^
  "$ErrorActionPreference = 'Stop';" ^
  "function Test-LobbyPort { return [bool]([Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().GetActiveTcpListeners() | Where-Object { $_.Port -eq 28746 }) };" ^
  "if (Test-LobbyPort) { Write-Host 'Port 28746 is already in use. Check for another lobby server.'; exit 1 };" ^
  "$server = Start-Process -WindowStyle Hidden -FilePath (Join-Path (Get-Location) 'CodMashUp.exe') -ArgumentList '--headless --log-file matchmaking.log -- --lobby-relay --watch-events' -PassThru;" ^
  "try {" ^
  "  for ($i=0; $i -lt 80; $i++) { if ($server.HasExited -or (Test-LobbyPort)) { break }; Start-Sleep -Milliseconds 200 };" ^
  "  if ($server.HasExited -or !(Test-LobbyPort)) { throw 'Startup failed. Check matchmaking.log.' };" ^
  "  Write-Host 'MATCHMAKING SERVER ONLINE' -ForegroundColor Green;" ^
  "  Write-Host 'Keep this window and Tailscale running. You can open or close the game separately.';" ^
  "  Write-Host '6 players needed / 12 per lobby. Press Q here to shut down.';" ^
  "  $log = Join-Path (Get-Location) 'matchmaking-events.log';" ^
  "  $reader = [IO.StreamReader]::new([IO.File]::Open($log,'Open','Read','ReadWrite'));" ^
  "  while (!$server.HasExited) {" ^
  "    while ($null -ne ($line = $reader.ReadLine())) {" ^
  "      if ($line.Substring(12,4) -eq 'JOIN') { Write-Host $line -ForegroundColor Green } else { Write-Host $line -ForegroundColor Yellow }" ^
  "    };" ^
  "    if ([Console]::KeyAvailable -and [Console]::ReadKey($true).Key -eq 'Q') { break }; Start-Sleep -Milliseconds 250" ^
  "  };" ^
  "  if ($server.HasExited) { throw 'Relay exited. Check matchmaking.log.' }" ^
  "} finally { if ($reader) { $reader.Dispose() }; if (!$server.HasExited) { Stop-Process -InputObject $server } }"
if errorlevel 1 pause
endlocal
