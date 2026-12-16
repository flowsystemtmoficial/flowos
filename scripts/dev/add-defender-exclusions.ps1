<#
  Exclui do Microsoft Defender as pastas de build do Flutter para acelerar o `flutter run`/`build`.
  Rode em um PowerShell COMO ADMINISTRADOR:
      powershell -ExecutionPolicy Bypass -File scripts\dev\add-defender-exclusions.ps1
  Use -Remove para desfazer. Não altera nada se o Defender não estiver ativo (ex.: outro antivírus).
#>
param([switch]$Remove)

$ErrorActionPreference = 'Stop'

$principal = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Error 'Execute este script em um PowerShell como Administrador.'
}

try { $null = Get-MpPreference } catch {
    Write-Warning "Defender não respondeu ($($_.Exception.Message.Trim())). Provavelmente há outro antivírus: adicione as pastas abaixo nas exclusões dele."
    $semDefender = $true
}

$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$paths = @(
    (Join-Path $env:LOCALAPPDATA 'fga'),
    (Join-Path $env:LOCALAPPDATA 'Pub\Cache'),
    (Join-Path $repo 'frontend')
)
$flutter = Get-Command flutter -ErrorAction SilentlyContinue
if ($flutter) {
    # flutter\bin\flutter.bat -> raiz do SDK
    $paths += (Split-Path (Split-Path $flutter.Source -Parent) -Parent)
}

foreach ($p in $paths | Select-Object -Unique) {
    if ($semDefender) { Write-Host "  $p"; continue }
    if ($Remove) { Remove-MpPreference -ExclusionPath $p; Write-Host "Removida: $p" }
    else { Add-MpPreference -ExclusionPath $p; Write-Host "Excluída: $p" }
}
