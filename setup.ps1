$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path

Write-Host "=== FraudShield AI Setup ===" -ForegroundColor Cyan

# 1. Backend Python virtual environment
$VenvDir = "C:\dev\venvs\fraudshield-backend"
if (-not (Test-Path "$VenvDir\Scripts\python.exe")) {
    New-Item -ItemType Directory -Force -Path "C:\dev\venvs" | Out-Null
    & "$env:LOCALAPPDATA\Programs\Python\Python311\python.exe" -m venv $VenvDir
}
& "$VenvDir\Scripts\pip.exe" install -r "$Root\backend\requirements.txt"

if (-not (Test-Path "$Root\backend\.env")) {
    Copy-Item "$Root\backend\.env.example" "$Root\backend\.env"
    Write-Host "Created backend\.env from .env.example — add GEMINI_API_KEY when ready." -ForegroundColor Yellow
}

# 2. Flutter dependencies
$Flutter = if (Get-Command flutter -ErrorAction SilentlyContinue) { "flutter" } else { "C:\dev\flutter\bin\flutter.bat" }
Push-Location "$Root\frontend"
try {
    & $Flutter pub get
} finally {
    Pop-Location
}

Write-Host "Setup complete!" -ForegroundColor Green
