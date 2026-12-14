# DeskDeck Portable Development Environment
# Dot-source this file in PowerShell: . .\scripts\dev-env.ps1

$ErrorActionPreference = 'Stop'

$ScriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
$DeskDeckRoot = Split-Path -Parent $ScriptDir
$ToolsDir = Join-Path $DeskDeckRoot '.tools'

# Ensure portable directories exist
$dirs = @(
    $ToolsDir,
    (Join-Path $ToolsDir 'android-user-home'),
    (Join-Path $ToolsDir 'gradle-home'),
    (Join-Path $ToolsDir 'pub-cache'),
    (Join-Path $ToolsDir 'uv-python'),
    (Join-Path $ToolsDir 'uv-cache')
)
foreach ($d in $dirs) {
    if (-not (Test-Path $d)) {
        New-Item -ItemType Directory -Path $d -Force | Out-Null
    }
}

$env:DESKDECK_ROOT = $DeskDeckRoot
$env:DESKDECK_TOOLS = $ToolsDir

# Portable JDK / Android / Gradle / Flutter
$env:JAVA_HOME = Join-Path $ToolsDir 'jdk'
$env:ANDROID_HOME = Join-Path $ToolsDir 'android-sdk'
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
$env:ANDROID_USER_HOME = Join-Path $ToolsDir 'android-user-home'
$env:GRADLE_USER_HOME = Join-Path $ToolsDir 'gradle-home'
$env:PUB_CACHE = Join-Path $ToolsDir 'pub-cache'
$env:FLUTTER_SUPPRESS_ANALYTICS = 'true'

# Portable Python via uv
$env:UV_PYTHON_INSTALL_DIR = Join-Path $ToolsDir 'uv-python'
$env:UV_CACHE_DIR = Join-Path $ToolsDir 'uv-cache'
$env:UV_PROJECT_ENVIRONMENT = Join-Path $ToolsDir 'venv'
$env:UV_PYTHON_PREFERENCE = 'only-managed'
$env:PYTHONPATH = $DeskDeckRoot

$prependPaths = @(
    (Join-Path $ToolsDir 'flutter\bin'),
    (Join-Path $ToolsDir 'jdk\bin'),
    (Join-Path $ToolsDir 'android-sdk\platform-tools'),
    (Join-Path $ToolsDir 'android-sdk\cmdline-tools\latest\bin'),
    (Join-Path $ToolsDir 'venv\Scripts')
)

$currentParts = $env:PATH -split ';' | Where-Object { $_ -and ($prependPaths -notcontains $_) }
$env:PATH = ($prependPaths + $currentParts) -join ';'
