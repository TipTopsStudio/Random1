param([switch]$Benchmark)
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot -Parent)
. (Join-Path $PSScriptRoot godot.ps1)
New-Item -ItemType Directory -Force build | Out-Null
& g++ -std=c++17 -O2 -Wall -Wextra -Wpedantic -static -Inative tests/native.cpp native/frontend.cpp native/runtime.cpp -o build/t6_tests.exe -lpsapi
if ($LASTEXITCODE) { exit $LASTEXITCODE }
if ($Benchmark) { & build/t6_tests.exe --benchmark } else { & build/t6_tests.exe }
if ($LASTEXITCODE) { exit $LASTEXITCODE }
if ($Benchmark) { exit 0 }
& (Join-Path $PSScriptRoot build.ps1) -Target template_debug
if ($LASTEXITCODE) { exit $LASTEXITCODE }
$code = Invoke-T6Godot '--headless --editor --import --quit --quit-after 600' 'build/editor-test.log'
if ($code) { exit $code }
$code = Invoke-T6Godot '--headless --script tests/godot_smoke.gd --quit-after 300' 'build/integration-test.log'
if ($code) { exit $code }
if (!(Select-String -Path build/integration-test.log -SimpleMatch 'PASS Godot integration')) {
    throw 'Godot exited without completing its integration assertions.'
}
$code = Invoke-T6Godot '--headless --fixed-fps 60 --quit-after 300 res://examples/bot_arena.tscn -- --bot-arena-smoke' 'build/bot-arena-test.log'
if ($code) { exit $code }
if (!(Select-String -Path build/bot-arena-test.log -SimpleMatch 'PASS bot arena:')) {
    throw 'Godot exited without completing the bot arena assertions.'
}
$code = Invoke-T6Godot '--headless --fixed-fps 60 --quit-after 300 res://examples/fps_range.tscn -- --fps-range-smoke' 'build/fps-range-test.log'
if ($code) { exit $code }
if (!(Select-String -Path build/fps-range-test.log -SimpleMatch 'PASS FPS range:')) {
    throw 'Godot exited without completing the FPS range assertions.'
}
exit 0
