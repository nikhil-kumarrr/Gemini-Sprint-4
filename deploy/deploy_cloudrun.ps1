param(
    [string]$ProjectId = "geminisprint26del-4681",
    [string]$Region = "asia-south1",
    [string]$ServiceName = "fraudshield-api"
)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)

if (-not (Get-Command gcloud -ErrorAction SilentlyContinue)) {
    Write-Error "gcloud CLI not found. Install Google Cloud SDK and run 'gcloud auth login' first."
    exit 1
}

Push-Location $Root
try {
    gcloud config set project $ProjectId
    $hasSecret = $false
    gcloud secrets describe GEMINI_API_KEY --project=$ProjectId 2>$null | Out-Null
    if ($LASTEXITCODE -eq 0) { $hasSecret = $true }

    $args = @(
        "run", "deploy", $ServiceName,
        "--source", ".",
        "--dockerfile", "deploy/Dockerfile",
        "--region", $Region,
        "--platform", "managed",
        "--allow-unauthenticated",
        "--memory", "1Gi",
        "--set-env-vars", "APP_ENV=production,FIREBASE_PROJECT_ID=$ProjectId,GEMINI_MODEL=gemini-4-hydrogen,ENABLE_DEMO_MODE=true,SERVE_WEB_UI=true"
    )
    if ($hasSecret) {
        $args += @("--set-secrets", "GEMINI_API_KEY=GEMINI_API_KEY:latest")
    } else {
        Write-Host "Note: Secret 'GEMINI_API_KEY' not found in Secret Manager; deploying with fallback demo mode enabled." -ForegroundColor Yellow
    }
    & gcloud @args
} finally {
    Pop-Location
}
