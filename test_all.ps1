$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$Flutter = if (Get-Command flutter -ErrorAction SilentlyContinue) { "flutter" } else { "C:\dev\flutter\bin\flutter.bat" }

Write-Host "1/4 Running preserved ml-reference tests..." -ForegroundColor Cyan
Push-Location "$Root\ml-reference"
try {
    & ".\.venv\Scripts\pytest.exe" --cov
    & ".\.venv\Scripts\ruff.exe" check src tests
} finally {
    Pop-Location
}

Write-Host "2/4 Running FraudShield backend ruff & pytest..." -ForegroundColor Cyan
Push-Location "$Root\backend"
try {
    & "C:\dev\venvs\fraudshield-backend\Scripts\ruff.exe" check app tests
    & "C:\dev\venvs\fraudshield-backend\Scripts\pytest.exe" -v
} finally {
    Pop-Location
}

Write-Host "3/4 Running Flutter analyze..." -ForegroundColor Cyan
Push-Location "$Root\frontend"
try {
    & $Flutter analyze
    Write-Host "4/4 Running Flutter tests..." -ForegroundColor Cyan
    & $Flutter test
} finally {
    Pop-Location
}

Write-Host "All test suites completed!" -ForegroundColor Green
