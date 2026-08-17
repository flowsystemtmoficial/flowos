# Define CONVEX_DEPLOY_KEY no GitHub Actions (repo fightflowoficial-droid/fightflow).
# Pré-requisito: gh auth login
param(
  [string]$Repo = "fightflowoficial-droid/fightflow",
  [string]$EnvFile = ".env.local"
)

$ErrorActionPreference = "Stop"
$gh = "C:\Program Files\GitHub CLI\gh.exe"

if (-not (Test-Path $gh)) {
  $gh = (Get-Command gh -ErrorAction SilentlyContinue).Source
}
if (-not $gh) {
  Write-Error "GitHub CLI (gh) não encontrado. Instale com: winget install GitHub.cli"
}

& $gh auth status 2>&1 | Out-Null
if ($LASTEXITCODE -ne 0) {
  Write-Error "Faça login primeiro: gh auth login"
}

$keyLine = Get-Content $EnvFile | Where-Object { $_ -match '^CONVEX_DEPLOY_KEY=' }
if (-not $keyLine) {
  Write-Error "CONVEX_DEPLOY_KEY não encontrada em $EnvFile"
}

$key = ($keyLine -split '=', 2)[1].Trim()
if ([string]::IsNullOrWhiteSpace($key)) {
  Write-Error "CONVEX_DEPLOY_KEY vazia em $EnvFile"
}

& $gh secret set CONVEX_DEPLOY_KEY --body $key --repo $Repo
Write-Host "Secret CONVEX_DEPLOY_KEY definido em $Repo"
