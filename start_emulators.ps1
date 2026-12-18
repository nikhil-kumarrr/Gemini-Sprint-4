$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path

if (-not (Get-Command firebase -ErrorAction SilentlyContinue)) {
    Write-Host "Firebase CLI not found. Install with: npm install -g firebase-tools" -ForegroundColor Yellow
    exit 1
}

Push-Location "$Root\firebase"
try {
    firebase emulators:start --only auth,firestore
} finally {
    Pop-Location
}
