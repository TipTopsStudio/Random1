function Find-T6Godot {
    if ($env:GODOT_EXE -and (Test-Path -LiteralPath $env:GODOT_EXE)) { return $env:GODOT_EXE }
    foreach ($name in @('godot4','godot','godot.windows.opt.tools.64.exe')) {
        $command = Get-Command $name -CommandType Application -ErrorAction SilentlyContinue
        if ($command) { return $command.Source }
    }
    $process = Get-Process '*godot*' -ErrorAction SilentlyContinue |
        Where-Object { $_.Path -and $_.Path -match 'editor|opt\.tools' } |
        Select-Object -First 1
    if ($process) { return $process.Path }
    foreach ($drive in @(Get-PSDrive -PSProvider FileSystem)) {
        $guess = Join-Path $drive.Root 'SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe'
        if (Test-Path -LiteralPath $guess) { return $guess }
    }
    throw 'Godot 4 was not found. Set GODOT_EXE to its executable path.'
}

function Invoke-T6Godot([string]$Arguments, [string]$Log) {
    $exe = Find-T6Godot
    $allArguments = '--log-file "' + $Log + '" ' + $Arguments
    $process = Start-Process -FilePath $exe -ArgumentList $allArguments -WorkingDirectory (Get-Location).Path -WindowStyle Hidden -PassThru -Wait
    if (Test-Path -LiteralPath $Log) { Get-Content -LiteralPath $Log | Out-Host }
    return $process.ExitCode
}
