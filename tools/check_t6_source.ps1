param([string]$Compiler = 'build/xsk/gsc-tool.exe')
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot -Parent)
$compilerPath = (Resolve-Path -LiteralPath $Compiler).Path
New-Item -ItemType Directory -Force build/oracle-fixtures/library | Out-Null
Copy-Item -LiteralPath gsc/custom/main.gsc -Destination build/oracle-fixtures/main.gsc
Copy-Item -LiteralPath gsc/custom/library/math.gsc -Destination build/oracle-fixtures/library/math.gsc
Push-Location build/oracle-fixtures
try {
    $output = & $compilerPath -m comp -g t6 -s pc -w . -y .
    $output | Out-Host
    if ($LASTEXITCODE -or !($output -match 'compiled t6/main.gsc') -or
        !($output -match 'compiled t6/library/math.gsc')) {
        throw 'T6 PC compiler did not confirm both sample sources.'
    }
} finally {
    Pop-Location
}
Push-Location gsc/arena
try {
    $output = & $compilerPath -m comp -g t6 -s pc -w . -y .
    $output | Out-Host
    if ($LASTEXITCODE -or !($output -match 'compiled t6/brain.gsc') -or !($output -match 'compiled t6/combat.gsc')) {
        throw 'T6 PC compiler did not confirm the arena GSC.'
    }
} finally {
    Pop-Location
}
