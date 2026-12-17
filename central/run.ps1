# FGA OS Dashboard (C#) - launcher (Windows PowerShell)
# Uso:
#   .\run.ps1              # dotnet run (dev)
#   .\run.ps1 build         # compila sem abrir; se o dashboard estiver aberto, avisa (use -Force para fechá-lo)
#   .\run.ps1 publish       # publish self-contained (pasta portátil, dist\)
#   .\run.ps1 pack -Version 1.0.1   # instalador Velopack (precisa `dotnet tool install -g vpk`)

[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [ValidateSet("run", "build", "publish", "pack", "")]
    [string]$Action = "run",

    [string]$Version = "1.0.0",

    # Fecha o dashboard aberto (se houver) antes de compilar, em vez de abortar.
    [switch]$Force
)

$ErrorActionPreference = "Stop"
try {
    [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
    chcp 65001 > $null
} catch { }

$Root = $PSScriptRoot
$AppProject = Join-Path $Root "src\FgaDashboard.App\FgaDashboard.App.csproj"

function Write-Info($msg) { Write-Host $msg -ForegroundColor Cyan }
function Write-Ok($msg) { Write-Host $msg -ForegroundColor Green }
function Write-Err($msg) { Write-Host $msg -ForegroundColor Red }

function Get-DotNetExe {
    $cmd = Get-Command dotnet -ErrorAction SilentlyContinue
    if ($cmd -and $cmd.Source) { return $cmd.Source }
    foreach ($p in @("$env:LOCALAPPDATA\Microsoft\dotnet\dotnet.exe", "$env:ProgramFiles\dotnet\dotnet.exe")) {
        if (Test-Path -LiteralPath $p) { return $p }
    }
    throw "dotnet nao encontrado. Instale o .NET 8 SDK: https://dotnet.microsoft.com/download"
}

$dotnet = Get-DotNetExe

# O dashboard aberto trava FgaDashboard.exe e o build falha com MSB3027. Detecta e avisa (ou fecha com -Force).
function Assert-DashboardClosed {
    $running = @(Get-Process -Name FgaDashboard -ErrorAction SilentlyContinue)
    if ($running.Count -eq 0) { return }
    if (-not $Force) {
        throw "O FGA OS Dashboard esta aberto (PID $($running.Id -join ', ')) e trava o build. Feche-o ou rode de novo com -Force."
    }
    Write-Info "Fechando o dashboard aberto (PID $($running.Id -join ', '))..."
    $running | Stop-Process -Force
    $running | Wait-Process -Timeout 10 -ErrorAction SilentlyContinue
}

switch ($Action) {
    "build" {
        Assert-DashboardClosed
        Write-Info "Compilando o dashboard..."
        & $dotnet build $AppProject
        if ($LASTEXITCODE -ne 0) { throw "Nao foi possivel compilar o dashboard. Veja o erro acima." }
        Write-Ok "Build concluido."
    }
    "run" {
        Assert-DashboardClosed
        Write-Info "Atualizando os arquivos do dashboard..."
        & $dotnet build $AppProject -t:Rebuild
        if ($LASTEXITCODE -ne 0) { throw "Nao foi possivel compilar o dashboard. Veja o erro acima." }
        Write-Info "Iniciando FGA OS Dashboard..."
        & $dotnet run --project $AppProject --no-build
        if ($LASTEXITCODE -ne 0) { throw "O dashboard encerrou com erro. Consulte startup.log na pasta do executavel." }
    }
    "publish" {
        $outDir = Join-Path $Root "dist\portable"
        if (Test-Path $outDir) { Remove-Item -Recurse -Force $outDir }
        Write-Info "Publicando self-contained ($Version) em $outDir ..."
        & $dotnet publish $AppProject -c Release -r win-x64 --self-contained true `
            -p:Version=$Version -p:InformationalVersion=$Version -o $outDir
        if ($LASTEXITCODE -ne 0) { throw "dotnet publish falhou" }
        Write-Ok "Pronto: $outDir\FgaDashboard.exe"
    }
    "pack" {
        $publishDir = Join-Path $Root "publish"
        if (Test-Path $publishDir) { Remove-Item -Recurse -Force $publishDir }
        & $dotnet publish $AppProject -c Release -r win-x64 --self-contained true `
            -p:Version=$Version -p:InformationalVersion=$Version -o $publishDir
        if ($LASTEXITCODE -ne 0) { throw "dotnet publish falhou" }

        $vpk = Get-Command vpk -ErrorAction SilentlyContinue
        if (-not $vpk) {
            Write-Info "Instalando ferramenta vpk..."
            & $dotnet tool install -g vpk
            $vpk = "$env:USERPROFILE\.dotnet\tools\vpk.exe"
        } else {
            $vpk = $vpk.Source
        }

        $releasesDir = Join-Path $Root "releases"
        if (Test-Path $releasesDir) { Remove-Item -Recurse -Force $releasesDir }
        & $vpk pack --packId "com.fgaos.dashboard" --packVersion $Version --packDir $publishDir `
            --mainExe "FgaDashboard.exe" --outputDir $releasesDir --packTitle "FGA OS Dashboard"
        if ($LASTEXITCODE -ne 0) { throw "vpk pack falhou" }
        Write-Ok "Instalador em: $releasesDir"
    }
}
