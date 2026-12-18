$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$Python = "C:\dev\venvs\fraudshield-backend\Scripts\python.exe"

Push-Location "$Root\backend"
try {
    Write-Host "Starting FraudShield AI FastAPI backend on http://localhost:8000 (Swagger: http://localhost:8000/docs)" -ForegroundColor Cyan
    & $Python -m uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
} finally {
    Pop-Location
}
