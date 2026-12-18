$ErrorActionPreference = "Stop"
param(
    [string]$ApiUrl = "http://10.0.2.2:8000"
)
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$Flutter = if (Get-Command flutter -ErrorAction SilentlyContinue) { "flutter" } else { "C:\dev\flutter\bin\flutter.bat" }

Push-Location "$Root\frontend"
try {
    & $Flutter run --dart-define="API_BASE_URL=$ApiUrl"
} finally {
    Pop-Location
}
