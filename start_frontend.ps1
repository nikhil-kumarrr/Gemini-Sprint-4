$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$Flutter = if (Get-Command flutter -ErrorAction SilentlyContinue) { "flutter" } else { "C:\dev\flutter\bin\flutter.bat" }

Push-Location "$Root\frontend"
try {
    Write-Host "Starting FraudShield AI Flutter Web on http://localhost:3000" -ForegroundColor Cyan
    & $Flutter run -d web-server --web-hostname 127.0.0.1 --web-port 3000 --dart-define=API_BASE_URL=http://localhost:8000
} finally {
    Pop-Location
}
