param([ValidateSet('template_debug','template_release')][string]$Target = 'template_debug')
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot -Parent)
if (!(Test-Path build/python/SCons/__init__.py) -or !(Test-Path third_party/godot-cpp/SConstruct)) {
    & (Join-Path $PSScriptRoot setup.ps1)
    if ($LASTEXITCODE) { exit $LASTEXITCODE }
}
$env:PYTHONPATH = (Resolve-Path build/python).Path
if (!$env:PROCESSOR_ARCHITECTURE) { $env:PROCESSOR_ARCHITECTURE = 'AMD64' }
python -m SCons -j 8 platform=windows arch=x86_64 use_mingw=yes disable_exceptions=no build_profile=tools/bindings.json target=$Target
if ($LASTEXITCODE) { exit $LASTEXITCODE }

# Windows editors keep their loaded DLL open. Publish a separate file for each build.
$staged = "build/dll/t6.windows.$Target.x86_64.dll"
$algorithm = [Security.Cryptography.SHA256]::Create()
$stream = [IO.File]::OpenRead((Resolve-Path $staged).Path)
try {
    $hash = [BitConverter]::ToString($algorithm.ComputeHash($stream)).Replace('-', '').Substring(0, 16).ToLowerInvariant()
} finally {
    $stream.Dispose()
    $algorithm.Dispose()
}
$name = "t6.$hash.windows.$Target.x86_64.dll"
$relative = "addons/t6_runtime/bin/$name"
New-Item -ItemType Directory -Force addons/t6_runtime/bin | Out-Null
if (!(Test-Path -LiteralPath $relative)) { Copy-Item -LiteralPath $staged -Destination $relative }

$configPath = (Resolve-Path addons/t6_runtime/t6.gdextension).Path
$before = [IO.File]::ReadAllText($configPath)
$configuration = if ($Target -eq 'template_debug') { 'debug' } else { 'release' }
$selector = "(?m)^windows\.$configuration\.x86_64\s*=[^\r\n]+"
if (![regex]::IsMatch($before, $selector)) { throw "Missing Windows $configuration extension mapping." }
$after = [regex]::Replace($before, $selector, "windows.$configuration.x86_64 = ""res://$relative""")
if ($after -ne $before) { [IO.File]::WriteAllText($configPath, $after) }
exit 0

