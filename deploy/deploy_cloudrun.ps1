param(
    [string]$ProjectId = "geminisprint26del-4681",
    [string]$Region = "asia-south1",
    [string]$ServiceName = "fraudshield-api"
)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)

if (-not (Get-Command gcloud -ErrorAction SilentlyContinue)) {
    Write-Error "gcloud CLI not found. Install Google Cloud SDK and authenticate before deploying."
    exit 1
}

Write-Host "Building & deploying $ServiceName to Cloud Run (project: $ProjectId, region: $Region)..." -ForegroundColor Cyan
Write-Host "Ensure GEMINI_API_KEY is stored in Google Secret Manager as 'GEMINI_API_KEY'." -ForegroundColor Yellow

Push-Location $Root
try {
    gcloud config set project $ProjectId
    gcloud run deploy $ServiceName `
        --source . `
        --dockerfile deploy/Dockerfile `
        --region $Region `
        --platform managed `
        --allow-unauthenticated `
        --memory 1Gi `
        --set-env-vars "APP_ENV=production,FIREBASE_PROJECT_ID=$ProjectId,GEMINI_MODEL=gemini-4-hydrogen,ENABLE_DEMO_MODE=true" `
        --set-secrets "GEMINI_API_KEY=GEMINI_API_KEY:latest"
} finally {
    Pop-Location
}
