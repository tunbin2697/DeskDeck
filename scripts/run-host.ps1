# Start DeskDeck Windows Host using portable Python environment
$ErrorActionPreference = 'Stop'
$ScriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
$Root = Split-Path -Parent $ScriptDir

. (Join-Path $ScriptDir 'dev-env.ps1')

$PythonExe = Join-Path $Root '.tools\venv\Scripts\python.exe'
if (-not (Test-Path $PythonExe)) {
    throw "Portable Python venv not found at $PythonExe. Run scripts\setup-portable-env.ps1 first."
}

Push-Location $Root
try {
    & $PythonExe -m host
} finally {
    Pop-Location
}
