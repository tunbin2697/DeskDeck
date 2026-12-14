param(
    [switch]$Clean
)

$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
Push-Location $RepoRoot
try {
    . .\scripts\dev-env.ps1

    if ($Clean) {
        if (Test-Path dist) { Remove-Item -Recurse -Force dist }
        if (Test-Path build) { Remove-Item -Recurse -Force build }
    }

    Write-Host "Building DeskDeck.exe (Windows System Tray App - NO secrets bundled)..." -ForegroundColor Green
    python -m PyInstaller `
        --noconfirm `
        --windowed `
        --onedir `
        --name DeskDeck `
        --icon host\assets\deskdeck.ico `
        --add-data "host\ui;host\ui" `
        --add-data "host\assets;host\assets" `
        --add-data "host\config.example.json;host" `
        --add-data "docs\DESIGN_RULES.md;docs" `
        --hidden-import pystray._win32 `
        --hidden-import PIL._tkinter_finder `
        host\tray_app.py

    if ($LASTEXITCODE -ne 0) {
        throw "PyInstaller failed with exit code $LASTEXITCODE"
    }

    Copy-Item -Force .env.example dist\DeskDeck\.env.example
    Write-Host ""
    Write-Host "=== Built DeskDeck Windows App ===" -ForegroundColor Cyan
    Write-Host "  Executable : $RepoRoot\dist\DeskDeck\DeskDeck.exe"
    Write-Host "  Modes      :"
    Write-Host "    .\dist\DeskDeck\DeskDeck.exe             (Double-click to run with System Tray)"
    Write-Host "    .\dist\DeskDeck\DeskDeck.exe --studio    (Mo kem cua so Studio)"
    Write-Host "    .\dist\DeskDeck\DeskDeck.exe --mini-deck (Mo kem Mini Deck cho man hinh roi HDMI)"
    Write-Host "  Note       : Copy your .env next to DeskDeck.exe to enable Gemini Vision AI."
} finally {
    Pop-Location
}
