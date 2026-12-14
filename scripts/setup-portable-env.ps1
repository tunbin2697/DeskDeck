# Idempotent setup for 100% portable DeskDeck development toolchain inside .tools/
$ErrorActionPreference = 'Stop'

$ScriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
$Root = Split-Path -Parent $ScriptDir
$Tools = Join-Path $Root '.tools'
$Downloads = Join-Path $Tools 'downloads'

. (Join-Path $ScriptDir 'dev-env.ps1')

if (-not (Test-Path $Downloads)) {
    New-Item -ItemType Directory -Path $Downloads -Force | Out-Null
}

function Invoke-Download {
    param(
        [Parameter(Mandatory)][string]$Url,
        [Parameter(Mandatory)][string]$OutFile
    )
    Write-Host "Downloading $Url -> $OutFile"
    & curl.exe -L --fail --retry 3 --retry-delay 2 -o $OutFile $Url
    if ($LASTEXITCODE -ne 0) {
        throw "curl.exe failed with exit code $LASTEXITCODE for $Url"
    }
}

# 1. Portable Python 3.12 via uv
Write-Host '=== [1/4] Setting up Portable Python 3.12 via uv ==='
$uvCmd = Get-Command uv -ErrorAction SilentlyContinue
if (-not $uvCmd) {
    throw 'uv is required but not found on PATH.'
}
& uv python install 3.12
if ($LASTEXITCODE -ne 0) { throw "uv python install 3.12 failed" }

& uv sync --directory (Join-Path $Root 'host') --no-install-project
if ($LASTEXITCODE -ne 0) { throw "uv sync failed" }

# 2. Portable OpenJDK 21 LTS
Write-Host '=== [2/4] Setting up Portable OpenJDK 21 ==='
$jdkBin = Join-Path $Tools 'jdk\bin\java.exe'
if (-not (Test-Path $jdkBin)) {
    $jdkApiUrl = 'https://api.adoptium.net/v3/assets/latest/21/hotspot?architecture=x64&image_type=jdk&os=windows'
    $jsonText = & curl.exe -sL --fail --retry 3 $jdkApiUrl
    if ($LASTEXITCODE -ne 0) { throw "Failed to query Adoptium API" }
    $assets = $jsonText | ConvertFrom-Json
    $jdkZipUrl = $assets[0].binary.package.link
    $jdkZip = Join-Path $Downloads 'openjdk21.zip'
    Invoke-Download -Url $jdkZipUrl -OutFile $jdkZip

    $jdkStage = Join-Path $Tools 'jdk_stage'
    if (Test-Path $jdkStage) { Remove-Item -Recurse -Force $jdkStage }
    New-Item -ItemType Directory -Path $jdkStage -Force | Out-Null
    & tar.exe -xf $jdkZip -C $jdkStage
    if ($LASTEXITCODE -ne 0) { throw "Failed to extract $jdkZip" }

    $innerDir = Get-ChildItem -Path $jdkStage -Directory | Select-Object -First 1
    $jdkTarget = Join-Path $Tools 'jdk'
    if (Test-Path $jdkTarget) { Remove-Item -Recurse -Force $jdkTarget }
    Move-Item -Path $innerDir.FullName -Destination $jdkTarget
    Remove-Item -Recurse -Force $jdkStage
    Remove-Item -Force $jdkZip
}
Write-Host "JDK ready: $jdkBin"

# 3. Portable Android Command-Line Tools & Minimal SDK (No Emulator)
Write-Host '=== [3/4] Setting up Portable Android SDK (No Emulator) ==='
$sdkManager = Join-Path $Tools 'android-sdk\cmdline-tools\latest\bin\sdkmanager.bat'
if (-not (Test-Path $sdkManager)) {
    $cmdUrl = 'https://dl.google.com/android/repository/commandlinetools-win-15859902_latest.zip'
    $cmdZip = Join-Path $Downloads 'cmdline-tools.zip'
    Invoke-Download -Url $cmdUrl -OutFile $cmdZip

    $sdkRoot = Join-Path $Tools 'android-sdk'
    $cmdParent = Join-Path $sdkRoot 'cmdline-tools'
    $cmdStage = Join-Path $Tools 'cmd_stage'
    if (Test-Path $cmdStage) { Remove-Item -Recurse -Force $cmdStage }
    New-Item -ItemType Directory -Path $cmdStage -Force | Out-Null
    & tar.exe -xf $cmdZip -C $cmdStage
    if ($LASTEXITCODE -ne 0) { throw "Failed to extract $cmdZip" }

    New-Item -ItemType Directory -Path $cmdParent -Force | Out-Null
    $latestDir = Join-Path $cmdParent 'latest'
    if (Test-Path $latestDir) { Remove-Item -Recurse -Force $latestDir }
    $extractedCmd = Join-Path $cmdStage 'cmdline-tools'
    if (Test-Path $extractedCmd) {
        Move-Item -Path $extractedCmd -Destination $latestDir
    } else {
        $firstDir = Get-ChildItem -Path $cmdStage -Directory | Select-Object -First 1
        Move-Item -Path $firstDir.FullName -Destination $latestDir
    }
    Remove-Item -Recurse -Force $cmdStage
    Remove-Item -Force $cmdZip
}

# Re-source dev-env so JAVA_HOME/ANDROID_HOME are active for sdkmanager
. (Join-Path $ScriptDir 'dev-env.ps1')

Write-Host 'Accepting Android SDK licenses...'
$yesInput = (1..30 | ForEach-Object { 'y' }) -join "`n"
$yesInput | & $sdkManager --sdk_root="$env:ANDROID_HOME" --licenses | Out-Null

Write-Host 'Installing platform-tools, platforms;android-36, build-tools;36.0.0...'
& $sdkManager --sdk_root="$env:ANDROID_HOME" "platform-tools" "platforms;android-36" "build-tools;36.0.0"
if ($LASTEXITCODE -ne 0) { throw "sdkmanager package installation failed" }

# 4. Portable Flutter SDK 3.50.1
Write-Host '=== [4/4] Setting up Portable Flutter SDK 3.50.1 ==='
$flutterBat = Join-Path $Tools 'flutter\bin\flutter.bat'
if (-not (Test-Path $flutterBat)) {
    $flutterUrl = 'https://storage.googleapis.com/flutter_infra_release/releases/stable/windows/flutter_windows_3.50.1-stable.zip'
    $flutterZip = Join-Path $Downloads 'flutter.zip'
    Invoke-Download -Url $flutterUrl -OutFile $flutterZip

    & tar.exe -xf $flutterZip -C $Tools
    if ($LASTEXITCODE -ne 0) { throw "Failed to extract $flutterZip" }
    Remove-Item -Force $flutterZip
}

if (Test-Path $Downloads) {
    Get-ChildItem -Path $Downloads -Filter '*.zip' -ErrorAction SilentlyContinue | Remove-Item -Force
}

& $flutterBat config --android-sdk "$env:ANDROID_HOME" --no-analytics --no-enable-web --no-enable-windows-desktop --no-enable-macos-desktop --no-enable-linux-desktop
if ($LASTEXITCODE -ne 0) { throw "flutter config failed" }

& $flutterBat precache --android
if ($LASTEXITCODE -ne 0) { throw "flutter precache --android failed" }

Write-Host '=== Running flutter doctor ==='
& $flutterBat doctor
Write-Host 'Portable toolchain setup complete!'
