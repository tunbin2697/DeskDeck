# Build release split-per-abi APKs for Realme C12 (armeabi-v7a / arm64-v8a)
$ErrorActionPreference = 'Stop'
$ScriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
$Root = Split-Path -Parent $ScriptDir
$MobileDir = Join-Path $Root 'mobile'

. (Join-Path $ScriptDir 'dev-env.ps1')

Push-Location $MobileDir
try {
    & flutter build apk --release --split-per-abi
    if ($LASTEXITCODE -ne 0) {
        throw "flutter build apk failed with exit code $LASTEXITCODE"
    }
} finally {
    Pop-Location
}

$ApkDir = Join-Path $MobileDir 'build\app\outputs\flutter-apk'
Write-Host "`n=== Built Release APKs ==="
Get-ChildItem -Path $ApkDir -Filter 'app-*-release.apk' | ForEach-Object {
    $sizeMb = [Math]::Round($_.Length / 1MB, 2)
    Write-Host ("  {0} ({1} MB)" -f $_.FullName, $sizeMb)
}
Write-Host "Tip: Realme C12 often runs 32-bit Android (armeabi-v7a) or 64-bit (arm64-v8a). Use scripts\install-apk.ps1 to auto-detect via ADB."
