$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot -Parent)
Get-Command git, python, g++ | Select-Object Name, Source
New-Item -ItemType Directory -Force build,third_party,addons/t6_runtime/bin | Out-Null
Set-Content build/.gdignore ''
Set-Content third_party/.gdignore ''
if (!(Test-Path third_party/godot-cpp/SConstruct)) {
    git clone --depth 1 --branch godot-4.3-stable https://github.com/godotengine/godot-cpp.git third_party/godot-cpp
    if ($LASTEXITCODE) { exit $LASTEXITCODE }
}
if ((git -C third_party/godot-cpp rev-parse HEAD) -ne 'fbbf9ec4efd8f1055d00edb8d926eef8ba4c2cce') {
    throw 'Expected the pinned godot-4.3-stable godot-cpp checkout.'
}
if (!(Test-Path build/python/SCons/__init__.py)) {
    python -m pip install --target build/python SCons==4.10.1
    if ($LASTEXITCODE) { exit $LASTEXITCODE }
}
