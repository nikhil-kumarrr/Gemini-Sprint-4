param(
    [string]$ApiUrl = "https://fraudshield-api.example.run.app",
    [switch]$Release
)
$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$Flutter = if (Get-Command flutter -ErrorAction SilentlyContinue) { "flutter" } else { "C:\dev\flutter\bin\flutter.bat" }

Push-Location "$Root\frontend"
try {
    if ($Release) {
        Write-Host "Building Release APK with API_BASE_URL=$ApiUrl..." -ForegroundColor Cyan
        & $Flutter build apk --release --dart-define="API_BASE_URL=$ApiUrl"
    } else {
        Write-Host "Building Debug APK with API_BASE_URL=$ApiUrl..." -ForegroundColor Cyan
        & $Flutter build apk --debug --dart-define="API_BASE_URL=$ApiUrl"
    }
} finally {
    Pop-Location
}
