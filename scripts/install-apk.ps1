# Auto-detect connected Android device ABI via ADB and install matching release APK
$ErrorActionPreference = 'Stop'
$ScriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
$Root = Split-Path -Parent $ScriptDir
$ApkDir = Join-Path $Root 'mobile\build\app\outputs\flutter-apk'

. (Join-Path $ScriptDir 'dev-env.ps1')

$devices = & adb devices | Select-String '\tdevice$'
if (-not $devices) {
    throw "No authorized Android device detected. Enable USB Debugging on Realme C12 and connect via USB."
}

$abi = (& adb shell getprop ro.product.cpu.abi).Trim()
Write-Host "Detected device ABI: $abi"

$apkName = switch ($abi) {
    'armeabi-v7a' { 'app-armeabi-v7a-release.apk' }
    'arm64-v8a'   { 'app-arm64-v8a-release.apk' }
    'x86_64'      { 'app-x86_64-release.apk' }
    default       { 'app-armeabi-v7a-release.apk' }
}

$apkPath = Join-Path $ApkDir $apkName
if (-not (Test-Path $apkPath)) {
    throw "APK not found at $apkPath. Run scripts\build-apk.ps1 first."
}

Write-Host "Installing $apkPath..."
& adb install -r $apkPath
if ($LASTEXITCODE -ne 0) {
    throw "adb install failed with exit code $LASTEXITCODE"
}
Write-Host "DeskDeck installed successfully!"
