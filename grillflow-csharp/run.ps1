# GrillFlow C# - launcher white-label (Windows PowerShell)
# Uso:
#   .\run.ps1                         # menu + escolher restaurante + rodar
#   .\run.ps1 -Slug braga             # restaurante específico
#   .\run.ps1 publish -Slug braga     # publish self-contained (pasta portátil)
#   .\run.ps1 pack -Slug braga -Version 1.0.1
#   .\run.ps1 upload -Slug braga      # sobe feed Velopack para a API
#   .\run.ps1 last                    # reutilizar último slug

[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [ValidateSet("run", "publish", "pack", "upload", "last", "")]
    [string]$Action = "run",

    [Alias("s")]
    [string]$Slug = "",

    [string]$ApiUrl = "",

    [string]$Version = "",

    [string]$Token = ""
)

$ErrorActionPreference = "Stop"
try {
    [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
    $OutputEncoding = [System.Text.Encoding]::UTF8
    chcp 65001 > $null
} catch { }

try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 -bor [Net.SecurityProtocolType]::Tls11 -bor [Net.SecurityProtocolType]::Tls
} catch { }

$Root = $PSScriptRoot
$AppProject = Join-Path $Root "src\GrillFlow.App\GrillFlow.App.csproj"
$AppSettings = Join-Path $Root "src\GrillFlow.App\appsettings.json"
$AppSettingsTemplate = Join-Path $Root "src\GrillFlow.App\appsettings.template.json"
$StateFile = Join-Path $Root ".grillflow-csharp-state.json"
$ClientsDir = Join-Path (Split-Path $Root -Parent) "frontend\clients"
$DefaultVersion = "1.0.0"

if (-not $ApiUrl) {
    $ApiUrl = if ($env:FLOWOS_API_URL) { $env:FLOWOS_API_URL } else { "https://api.fgaos.com.br" }
}
$ApiUrl = $ApiUrl.TrimEnd("/")

$ApiFallbacks = @(
    $ApiUrl,
    "https://api.fgaos.com.br",
    "https://api.fgaos.com.br"
) | Select-Object -Unique

function Write-Info($msg) { Write-Host $msg -ForegroundColor Cyan }
function Write-Ok($msg) { Write-Host $msg -ForegroundColor Green }
function Write-Warn($msg) { Write-Host $msg -ForegroundColor Yellow }
function Write-Err($msg) { Write-Host $msg -ForegroundColor Red }

function Get-DotNetExe {
    $found = New-Object System.Collections.Generic.List[string]
    $cmd = Get-Command dotnet -ErrorAction SilentlyContinue
    if ($cmd -and $cmd.Source) { [void]$found.Add([string]$cmd.Source) }
    foreach ($p in @(
        "$env:LOCALAPPDATA\Microsoft\dotnet\dotnet.exe",
        "$env:ProgramFiles\dotnet\dotnet.exe"
    )) {
        if ($p -and (Test-Path -LiteralPath $p)) { [void]$found.Add($p) }
    }
    if ($found.Count -eq 0) {
        throw "dotnet nao encontrado. Instale o .NET 8 SDK ou adicione-o ao PATH."
    }
    return $found[0]
}

function Ensure-DotNetRoot {
    $dotnet = Get-DotNetExe
    $root = Split-Path $dotnet -Parent
    $env:DOTNET_ROOT = $root
    $tools = Join-Path $env:USERPROFILE ".dotnet\tools"
    if (Test-Path $tools) {
        $env:Path = "$tools;$root;$env:Path"
    } else {
        $env:Path = "$root;$env:Path"
    }
    return $dotnet
}

function Get-VpkExe {
    Ensure-DotNetRoot | Out-Null
    # @(...) em volta: com UM resultado o Where-Object devolve string, e $candidates[0] viraria a 1a letra.
    $candidates = @(@(
        (Get-Command vpk -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -ErrorAction SilentlyContinue),
        "$env:USERPROFILE\.dotnet\tools\vpk.exe"
    ) | Where-Object { $_ -and (Test-Path -LiteralPath $_) })
    if ($candidates.Count -eq 0) {
        Write-Info "Instalando ferramenta global vpk 1.2.0..."
        $dotnet = Get-DotNetExe
        # Out-Host: a saida do install nao pode vazar para o retorno da funcao (virava o caminho do vpk).
        & $dotnet tool install -g vpk --version 1.2.0 | Out-Host
        if ($LASTEXITCODE -ne 0) { throw "Falha ao instalar vpk. Rode: dotnet tool install -g vpk --version 1.2.0" }
        $candidates = @(@("$env:USERPROFILE\.dotnet\tools\vpk.exe") | Where-Object { Test-Path $_ })
    }
    if ($candidates.Count -eq 0) { throw "vpk nao encontrado apos instalacao." }
    return $candidates[0]
}

function Read-State {
    if (-not (Test-Path $StateFile)) { return $null }
    try {
        return Get-Content $StateFile -Raw | ConvertFrom-Json
    } catch {
        return $null
    }
}

function Get-StateValue([string]$key) {
    $state = Read-State
    if ($null -eq $state) { return $null }
    return $state.$key
}

function Save-State([string]$key, [string]$value) {
    $obj = @{ }
    $existing = Read-State
    if ($null -ne $existing) {
        $existing.PSObject.Properties | ForEach-Object { $obj[$_.Name] = $_.Value }
    }
    $obj[$key] = $value
    ($obj | ConvertTo-Json) | Set-Content -Path $StateFile -Encoding UTF8
}

function Get-LocalClientOrgs {
    $list = @()
    if (-not (Test-Path $ClientsDir)) { return $list }
    Get-ChildItem -Path $ClientsDir -Directory | Where-Object {
        $_.Name -notlike "_template*" -and $_.Name -notin @("barberflow", "fitflow", "irongym", "ctjhowntopteam", "ctfenix", "lobomauteam", "test_client")
    } | ForEach-Object {
        $cfgPath = Join-Path $_.FullName "config.json"
        $slug = $_.Name
        $name = $_.Name
        if (Test-Path $cfgPath) {
            try {
                $cfg = Get-Content $cfgPath -Raw -Encoding UTF8 | ConvertFrom-Json
                if ($cfg.org_slug) { $slug = $cfg.org_slug }
                if ($cfg.app_name) { $name = $cfg.app_name }
            } catch { }
        }
        $list += [pscustomobject]@{ slug = $slug; name = $name; source = "local" }
    }
    return ,$list
}

function Get-OrgsFromApi([string]$baseUrl) {
    $uri = "$baseUrl/api/grillflow/organizations"
    $resp = Invoke-WebRequest -Uri $uri -UseBasicParsing -TimeoutSec 25
    if ($resp.StatusCode -lt 200 -or $resp.StatusCode -ge 300) {
        throw "HTTP $($resp.StatusCode) em $uri"
    }
    $json = $resp.Content | ConvertFrom-Json
    $orgs = @()
    if ($null -ne $json.organizations) {
        $orgs = @($json.organizations)
    }
    $mapped = @()
    foreach ($o in $orgs) {
        if ($o.slug) {
            $mapped += [pscustomobject]@{
                slug = [string]$o.slug
                name = if ($o.name) { [string]$o.name } else { [string]$o.slug }
                source = "api"
            }
        }
    }
    return ,$mapped
}

function Get-Organizations {
    Write-Info "Carregando restaurantes GrillFlow..."
    $all = @()
    $errors = @()

    foreach ($base in $ApiFallbacks) {
        try {
            Write-Info "  Tentando $base ..."
            $batch = @(Get-OrgsFromApi $base)
            if ($batch.Count -gt 0) {
                Write-Ok "  OK: $($batch.Count) restaurante(s) em $base"
                $script:ApiUrl = $base
                $all = $batch
                break
            }
            $errors += "Lista vazia em $base"
        } catch {
            $errors += "$base -> $($_.Exception.Message)"
            Write-Warn "  Falhou: $base ($($_.Exception.Message))"
        }
    }

    if ($all.Count -eq 0) {
        $local = @(Get-LocalClientOrgs)
        if ($local.Count -gt 0) {
            Write-Warn "API indisponivel; usando clientes locais em frontend/clients ($($local.Count))."
            $all = $local
        }
    }

    if ($all.Count -eq 0 -and $errors.Count -gt 0) {
        Write-Warn ($errors -join "; ")
    }

    return ,$all
}

function Test-OrgSlug([string]$slug) {
    foreach ($base in $ApiFallbacks) {
        try {
            $null = Invoke-WebRequest -Uri "$base/api/grillflow/whitelabel/config?slug=$([uri]::EscapeDataString($slug))" -UseBasicParsing -TimeoutSec 15
            $script:ApiUrl = $base
            return $true
        } catch { }
    }

    $local = @(Get-LocalClientOrgs | Where-Object { $_.slug -eq $slug })
    if ($local.Count -gt 0) {
        Write-Warn "Slug '$slug' aceito via cliente local (API nao validou)."
        return $true
    }

    Write-Err "Slug '$slug' nao encontrado na API nem em frontend/clients."
    return $false
}

function Select-Organization {
    param([string]$Preferred)

    if ($Preferred) {
        if (Test-OrgSlug $Preferred) {
            Save-State "grill_wl_slug" $Preferred
            return $Preferred
        }
        throw "Slug inválido: $Preferred"
    }

    $orgs = @(Get-Organizations)
    $last = Get-StateValue "grill_wl_slug"
    $filter = ""

    while ($true) {
        $filtered = if ($filter) {
            @($orgs | Where-Object { ("$($_.slug) $($_.name)") -like "*$filter*" })
        } else {
            @($orgs)
        }

        Write-Host ""
        Write-Host "     Selecione o Restaurante GrillFlow (WPF):     " -ForegroundColor Black -BackgroundColor Cyan
        Write-Host ""

        if ($filtered.Count -gt 0) {
            for ($i = 0; $i -lt $filtered.Count; $i++) {
                $src = if ($filtered[$i].source) { " [$($filtered[$i].source)]" } else { "" }
                Write-Host ("  [{0}] {1} ({2}){3}" -f ($i + 1), $filtered[$i].slug, $filtered[$i].name, $src) -ForegroundColor Cyan
            }
        } else {
            Write-Warn "Lista vazia ou indisponivel. Use [M] para digitar o slug (ex.: braga)."
        }

        if ($filter) { Write-Warn "  Filtro ativo: $filter" }
        if ($last) { Write-Host "  [L] Último slug: $last" -ForegroundColor Cyan }
        Write-Host "  [F] Filtrar lista" -ForegroundColor Cyan
        Write-Host "  [M] Digitar slug manualmente" -ForegroundColor Cyan
        Write-Host "  [0] Cancelar" -ForegroundColor Red
        Write-Host ""

        $opt = Read-Host "Opcao [1-$($filtered.Count), F, M, L, 0]"

        if ($opt -match '^\d+$') {
            $n = [int]$opt
            if ($n -eq 0) { throw "Cancelado." }
            if ($n -ge 1 -and $n -le $filtered.Count) {
                $chosen = $filtered[$n - 1].slug
                Save-State "grill_wl_slug" $chosen
                return $chosen
            }
        }
        elseif ($opt -match '^[fF]$') {
            $filter = Read-Host "Filtrar por"
            continue
        }
        elseif ($opt -match '^[mM]$') {
            $manual = (Read-Host "Digite o slug do restaurante").Trim().ToLowerInvariant()
            if ($manual -and (Test-OrgSlug $manual)) {
                Save-State "grill_wl_slug" $manual
                return $manual
            }
            throw "Slug inválido."
        }
        elseif ($opt -match '^[lL]$' -and $last) {
            if (Test-OrgSlug $last) { return $last }
            throw "Último slug inválido."
        }
        else {
            Write-Err "Opção inválida."
        }
    }
}

function Resolve-AppVersion {
    if ($Version) { return $Version.Trim() }
    $saved = Get-StateValue "grill_wl_version"
    if ($saved) { return [string]$saved }
    return $DefaultVersion
}

function Get-PackId([string]$orgSlug) {
    return "com.fgaos.grillflow.$orgSlug"
}

function Get-FeedUrl([string]$orgSlug) {
    return "$ApiUrl/desktop/grillflow/$orgSlug/"
}

function Normalize-MediaUrl([string]$url) {
    if ([string]::IsNullOrWhiteSpace($url)) { return $null }
    $u = $url.Trim()
    $u = $u -replace 'http://167\.172\.136\.42:4000', 'https://api.fgaos.com.br'
    $u = $u -replace 'https://167\.172\.136\.42:4000', 'https://api.fgaos.com.br'
    $u = $u -replace 'http://167\.172\.136\.42', 'https://api.fgaos.com.br'
    $u = $u -replace 'https://167\.172\.136\.42', 'https://api.fgaos.com.br'
    if ($u.StartsWith('http://api.fgaos.com.br')) {
        $u = 'https://' + $u.Substring('http://'.Length)
    }
    if ($u.StartsWith('/')) { $u = "https://api.fgaos.com.br$u" }
    elseif ($u.StartsWith('uploads/')) { $u = "https://api.fgaos.com.br/$u" }
    return $u
}

function Get-ClientBranding([string]$orgSlug) {
    $appName = "GrillFlow-$orgSlug"
    $logoUrl = $null

    foreach ($base in $ApiFallbacks) {
        try {
            $cfg = Invoke-RestMethod -Uri "$base/api/grillflow/whitelabel/config?slug=$([uri]::EscapeDataString($orgSlug))" -TimeoutSec 20
            if ($cfg.app_name) { $appName = [string]$cfg.app_name }
            if ($cfg.logo_url) { $logoUrl = [string]$cfg.logo_url }
            $script:ApiUrl = $base.TrimEnd('/')
            break
        } catch { }
    }

    $localCfg = Join-Path $ClientsDir "$orgSlug\config.json"
    if (Test-Path $localCfg) {
        try {
            $j = Get-Content $localCfg -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($j.app_name) { $appName = [string]$j.app_name }
            if (-not $logoUrl -and $j.logo_url) { $logoUrl = [string]$j.logo_url }
        } catch { }
    }

    return [pscustomobject]@{
        AppName = $appName.Trim()
        LogoUrl = Normalize-MediaUrl $logoUrl
    }
}

function ConvertTo-IcoFile([string]$PngPath, [string]$IcoPath) {
    Add-Type -AssemblyName System.Drawing
    $src = [System.Drawing.Bitmap]::FromFile((Resolve-Path $PngPath))
    try {
        $sizes = @(16, 32, 48, 64, 128, 256)
        $images = New-Object System.Collections.ArrayList
        foreach ($size in $sizes) {
            $bmp = New-Object System.Drawing.Bitmap $size, $size
            $g = [System.Drawing.Graphics]::FromImage($bmp)
            $g.Clear([System.Drawing.Color]::Transparent)
            $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
            $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
            $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
            $g.DrawImage($src, 0, 0, $size, $size)
            $g.Dispose()
            $ms = New-Object System.IO.MemoryStream
            $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
            $bmp.Dispose()
            [void]$images.Add($ms.ToArray())
            $ms.Dispose()
        }

        $fs = [System.IO.File]::Create($IcoPath)
        try {
            $bw = New-Object System.IO.BinaryWriter $fs
            $bw.Write([uint16]0)
            $bw.Write([uint16]1)
            $bw.Write([uint16]$images.Count)
            $offset = 6 + (16 * $images.Count)
            for ($i = 0; $i -lt $images.Count; $i++) {
                $bytes = $images[$i]
                $dim = $sizes[$i]
                $dimByte = [byte]0
                if ($dim -lt 256) { $dimByte = [byte]$dim }
                $bw.Write($dimByte)
                $bw.Write($dimByte)
                $bw.Write([byte]0)
                $bw.Write([byte]0)
                $bw.Write([uint16]1)
                $bw.Write([uint16]32)
                $bw.Write([uint32]$bytes.Length)
                $bw.Write([uint32]$offset)
                $offset += $bytes.Length
            }
            foreach ($bytes in $images) { $bw.Write($bytes) }
            $bw.Flush()
        } finally {
            $fs.Dispose()
        }
    } finally {
        $src.Dispose()
    }
}

function Resolve-ClientIcon([string]$orgSlug) {
    $branding = Get-ClientBranding $orgSlug
    $iconsDir = Join-Path $Root ".icons"
    New-Item -ItemType Directory -Force -Path $iconsDir | Out-Null
    $icoPath = Join-Path $iconsDir "$orgSlug.ico"
    $pngPath = Join-Path $iconsDir "$orgSlug.png"

    if ([string]::IsNullOrWhiteSpace($branding.LogoUrl)) {
        Write-Warn "Sem logo_url para '$orgSlug' - atalho usara icone padrao."
        return [pscustomobject]@{ AppName = $branding.AppName; IconPath = $null }
    }

    Write-Info "Baixando logo: $($branding.LogoUrl)"
    try {
        Invoke-WebRequest -Uri $branding.LogoUrl -OutFile $pngPath -UseBasicParsing -TimeoutSec 60
    } catch {
        Write-Warn "Falha ao baixar logo: $($_.Exception.Message)"
        return [pscustomobject]@{ AppName = $branding.AppName; IconPath = $null }
    }

    if (-not (Test-Path $pngPath) -or (Get-Item $pngPath).Length -lt 100) {
        Write-Warn "Logo invalida/baixada vazia."
        return [pscustomobject]@{ AppName = $branding.AppName; IconPath = $null }
    }

    try {
        ConvertTo-IcoFile -PngPath $pngPath -IcoPath $icoPath
        Write-Ok "Icone gerado: $icoPath"
        return [pscustomobject]@{ AppName = $branding.AppName; IconPath = $icoPath }
    } catch {
        Write-Warn "Falha ao converter logo para .ico: $($_.Exception.Message)"
        return [pscustomobject]@{ AppName = $branding.AppName; IconPath = $null }
    }
}

function Set-AppSettingsOrg([string]$orgSlug) {
    # appsettings.json não é versionado: nasce do template na primeira execução.
    if (-not (Test-Path $AppSettings)) {
        if (-not (Test-Path $AppSettingsTemplate)) {
            throw "Template não encontrado: $AppSettingsTemplate"
        }
        Copy-Item $AppSettingsTemplate $AppSettings
    }

    $json = Get-Content $AppSettings -Raw | ConvertFrom-Json
    if (-not $json.Api) { $json | Add-Member -NotePropertyName Api -NotePropertyValue (@{}) }
    $json.Api.OrgSlug = $orgSlug
    $json.Api.BaseUrl = $ApiUrl
    $json.Api.Flavor = "grillflow"

    if (-not $json.Offline) { $json | Add-Member -NotePropertyName Offline -NotePropertyValue (@{}) }
    $json.Offline.DatabasePath = "grillflow-$orgSlug.db"

    if (-not $json.Update) { $json | Add-Member -NotePropertyName Update -NotePropertyValue (@{}) }
    $json.Update.Enabled = $true
    $json.Update.FeedUrl = Get-FeedUrl $orgSlug

    # Número do suporte embutido: aparece no login mesmo num PC que nunca conectou.
    try {
        $cfg = Invoke-RestMethod -Uri "$ApiUrl/api/grillflow/whitelabel/config?slug=$([uri]::EscapeDataString($orgSlug))" -TimeoutSec 10
        if ($cfg.support_whatsapp) {
            if (-not $json.Support) { $json | Add-Member -NotePropertyName Support -NotePropertyValue ([pscustomobject]@{ Whatsapp = ""; Email = "" }) }
            $json.Support.Whatsapp = [string]$cfg.support_whatsapp
        }
    } catch {
        Write-Info "Numero do suporte nao obtido da API; mantido o do appsettings."
    }

    $json | ConvertTo-Json -Depth 6 | Set-Content -Path $AppSettings -Encoding UTF8
    Write-Ok "Configurado OrgSlug='$orgSlug' FeedUrl='$($json.Update.FeedUrl)'"
}

function Invoke-GrillFlowRun([string]$orgSlug) {
    $dotnet = Ensure-DotNetRoot
    Set-AppSettingsOrg $orgSlug
    Write-Ok "Iniciando GrillFlow WPF para '$orgSlug'..."
    Write-Info "Usando: $dotnet"
    Push-Location $Root
    try {
        & "$dotnet" run --project "$AppProject"
        if ($LASTEXITCODE -ne 0) { throw "dotnet run falhou (exit $LASTEXITCODE)" }
    } finally {
        Pop-Location
    }
}

function Invoke-GrillFlowPublish([string]$orgSlug, [string]$appVersion) {
    $dotnet = Ensure-DotNetRoot
    Set-AppSettingsOrg $orgSlug
    $iconInfo = Resolve-ClientIcon $orgSlug
    $outDir = Join-Path $Root "publish\$orgSlug"
    if (Test-Path $outDir) { Remove-Item -Recurse -Force $outDir }
    New-Item -ItemType Directory -Force -Path $outDir | Out-Null
    Write-Ok "Publicando self-contained Release $appVersion em $outDir ..."

    $publishArgs = @(
        "publish", "$AppProject",
        "-c", "Release",
        "-r", "win-x64",
        "--self-contained", "true",
        "-p:PublishSingleFile=false",
        "-p:PublishReadyToRun=true",
        "-p:Version=$appVersion",
        "-p:InformationalVersion=$appVersion",
        "-o", "$outDir"
    )
    if ($iconInfo.IconPath -and (Test-Path $iconInfo.IconPath)) {
        $publishArgs += "-p:ApplicationIcon=$($iconInfo.IconPath)"
        Write-Info "ApplicationIcon: $($iconInfo.IconPath)"
    }

    & "$dotnet" @publishArgs | Out-Host
    if ($LASTEXITCODE -ne 0) { throw "dotnet publish falhou (exit $LASTEXITCODE)" }

    $portableDir = Join-Path $Root "dist\$orgSlug\portable"
    if (Test-Path $portableDir) { Remove-Item -Recurse -Force $portableDir }
    New-Item -ItemType Directory -Force -Path $portableDir | Out-Null
    Copy-Item -Path (Join-Path $outDir "*") -Destination $portableDir -Recurse -Force

    $displayName = if ($iconInfo.AppName) { $iconInfo.AppName } else { "GrillFlow-$orgSlug" }
    $readme = @(
        "GrillFlow Desktop - $displayName ($orgSlug)"
        "Versao: $appVersion"
        ""
        "1) Extraia/copie esta pasta para o PC do cliente."
        "2) Execute GrillFlow.exe (nao precisa instalar .NET)."
        "3) Para instalador com auto-update: run.cmd pack -Slug $orgSlug -Version $appVersion"
    ) -join [Environment]::NewLine
    Set-Content -Path (Join-Path $portableDir "LEIA-ME.txt") -Value $readme -Encoding UTF8

    Save-State "grill_wl_version" $appVersion
    Save-State "grill_wl_app_name" $displayName
    if ($iconInfo.IconPath) { Save-State "grill_wl_icon" $iconInfo.IconPath }
    Write-Ok "Pronto (portatil): $portableDir\GrillFlow.exe"
    return $outDir
}

function Invoke-GrillFlowPack([string]$orgSlug, [string]$appVersion) {
    Invoke-GrillFlowPublish $orgSlug $appVersion | Out-Null
    $publishDir = Join-Path $Root "publish\$orgSlug"
    if (-not (Test-Path (Join-Path $publishDir "GrillFlow.exe"))) {
        throw "Publish incompleto: GrillFlow.exe nao encontrado em $publishDir"
    }

    $vpk = Get-VpkExe
    $releasesDir = Join-Path $Root "releases\$orgSlug"
    $distDir = Join-Path $Root "dist\$orgSlug"
    if (Test-Path $releasesDir) { Remove-Item -Recurse -Force $releasesDir }
    New-Item -ItemType Directory -Force -Path $releasesDir | Out-Null
    New-Item -ItemType Directory -Force -Path $distDir | Out-Null

    $packId = Get-PackId $orgSlug
    $packTitle = Get-StateValue "grill_wl_app_name"
    if (-not $packTitle) { $packTitle = "GrillFlow-$orgSlug" }
    $iconPath = Get-StateValue "grill_wl_icon"
    if (-not $iconPath -or -not (Test-Path $iconPath)) {
        $iconPath = Join-Path $Root ".icons\$orgSlug.ico"
    }

    Write-Ok ("Empacotando Velopack ({0} v{1}) titulo='{2}'..." -f $packId, $appVersion, $packTitle)
    $vpkArgs = @(
        "pack",
        "--packId", $packId,
        "--packVersion", $appVersion,
        "--packDir", $publishDir,
        "--mainExe", "GrillFlow.exe",
        "--outputDir", $releasesDir,
        "--packTitle", $packTitle
    )
    if ($iconPath -and (Test-Path $iconPath)) {
        $vpkArgs += @("--icon", $iconPath)
        Write-Info "Velopack icon: $iconPath"
    } else {
        Write-Warn "Sem .ico - Setup/atalho ficarao com icone generico."
    }

    & "$vpk" @vpkArgs
    if ($LASTEXITCODE -ne 0) { throw "vpk pack falhou (exit $LASTEXITCODE)" }

    $setup = Get-ChildItem -Path $releasesDir -Filter "*Setup*.exe" -File -Recurse -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending |
        Select-Object -First 1
    if (-not $setup) {
        $setup = Get-ChildItem -Path $releasesDir -Filter "*.exe" -File -Recurse -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -notlike "GrillFlow.exe" } |
            Sort-Object LastWriteTime -Descending |
            Select-Object -First 1
    }
    if ($setup) {
        $destSetup = Join-Path $distDir "GrillFlow-$orgSlug-Setup.exe"
        Copy-Item -LiteralPath $setup.FullName -Destination $destSetup -Force
        Write-Ok "Instalador para o cliente: $destSetup"
    } else {
        Write-Warn "Setup.exe nao encontrado em $releasesDir - verifique a pasta Releases do Velopack."
    }

    Write-Ok "Feed local: $releasesDir"
    Write-Info "Proximo passo: .\run.ps1 upload -Slug $orgSlug"
}

function Get-AdminToken {
    if ($Token) { return $Token.Trim() }
    $saved = Get-StateValue "grill_upload_token"
    if ($saved) { return [string]$saved }

    Write-Host ""
    Write-Info "Login admin FlowOS para upload do feed de updates"
    $login = Read-Host "Usuario/email admin"
    $secure = Read-Host "Senha" -AsSecureString
    $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
    try {
        $password = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)
    } finally {
        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
    }

    $body = @{ login = $login; password = $password } | ConvertTo-Json
    $resp = Invoke-RestMethod -Method Post -Uri "$ApiUrl/auth/login" `
        -ContentType "application/json" `
        -Headers @{ "X-App-Flavor" = "flowos" } `
        -Body $body
    $access = $resp.token
    if (-not $access) { $access = $resp.accessToken }
    if (-not $access) { throw "Login admin falhou (sem token)." }
    Save-State "grill_upload_token" $access
    return $access
}

function Ensure-UploadProgressType {
    if ([System.Management.Automation.PSTypeName]'GrillFlowUploadProgress'.Type) { return }
    Add-Type -TypeDefinition @"
using System;
using System.IO;
using System.Threading;

public sealed class GrillFlowUploadProgress
{
    public long Total;
    private long _sent;
    public long Sent { get { return Interlocked.Read(ref _sent); } }
    public void Add(long value) { Interlocked.Add(ref _sent, value); }
    public int Percent
    {
        get
        {
            long total = Total;
            if (total <= 0) return 0;
            long sent = Sent;
            if (sent >= total) return 100;
            return (int)((sent * 100L) / total);
        }
    }
}

public sealed class GrillFlowProgressStreamV2 : Stream
{
    private readonly Stream _inner;
    private readonly GrillFlowUploadProgress _progress;
    private long _position;

    public GrillFlowProgressStreamV2(Stream inner, GrillFlowUploadProgress progress)
    {
        _inner = inner;
        _progress = progress;
        if (inner.CanSeek) _progress.Total = inner.Length;
    }

    public override bool CanRead { get { return true; } }
    public override bool CanSeek { get { return _inner.CanSeek; } }
    public override bool CanWrite { get { return false; } }
    public override long Length { get { return _progress.Total; } }
    public override long Position
    {
        get { return _position; }
        set { _inner.Position = value; _position = value; }
    }

    public override void Flush() { _inner.Flush(); }
    public override long Seek(long offset, SeekOrigin origin)
    {
        _position = _inner.Seek(offset, origin);
        return _position;
    }
    public override void SetLength(long value) { throw new NotSupportedException(); }
    public override void Write(byte[] buffer, int offset, int count) { throw new NotSupportedException(); }

    public override int Read(byte[] buffer, int offset, int count)
    {
        int n = _inner.Read(buffer, offset, count);
        if (n > 0)
        {
            _position += n;
            _progress.Add(n);
        }
        return n;
    }

    protected override void Dispose(bool disposing)
    {
        if (disposing) _inner.Dispose();
        base.Dispose(disposing);
    }
}
"@
}

function Send-DesktopReleaseFile {
    param(
        [string]$Endpoint,
        [string]$Token,
        [System.IO.FileInfo]$File,
        [bool]$ShowProgress
    )

    Ensure-UploadProgressType
    Add-Type -AssemblyName System.Net.Http

    $handler = New-Object System.Net.Http.HttpClientHandler
    $client = New-Object System.Net.Http.HttpClient($handler)
    $client.Timeout = [TimeSpan]::FromMinutes(30)
    $client.DefaultRequestHeaders.Authorization =
        New-Object System.Net.Http.Headers.AuthenticationHeaderValue("Bearer", $Token)
    [void]$client.DefaultRequestHeaders.TryAddWithoutValidation("X-App-Flavor", "flowos")

    $activity = "Upload $($File.Name)"
    $content = $null
    try {
        $fs = [System.IO.File]::OpenRead($File.FullName)
        $progress = New-Object GrillFlowUploadProgress
        $progress.Total = $File.Length
        $progressStream = New-Object GrillFlowProgressStreamV2($fs, $progress)

        $content = New-Object System.Net.Http.MultipartFormDataContent
        $streamContent = New-Object System.Net.Http.StreamContent($progressStream)
        $streamContent.Headers.ContentType =
            New-Object System.Net.Http.Headers.MediaTypeHeaderValue("application/octet-stream")
        $content.Add($streamContent, "file", $File.Name)

        if ($ShowProgress) {
            Write-Progress -Activity $activity -Status "Iniciando..." -PercentComplete 0
        }

        $task = $client.PostAsync($Endpoint, $content)
        while (-not $task.IsCompleted) {
            if ($ShowProgress) {
                $pct = [Math]::Min(99, $progress.Percent)
                $sentMb = [math]::Round($progress.Sent / 1MB, 1)
                $totalMb = [math]::Round($progress.Total / 1MB, 1)
                Write-Progress -Activity $activity -Status ("{0} / {1} MB ({2}%)" -f $sentMb, $totalMb, $pct) -PercentComplete $pct
            }
            Start-Sleep -Milliseconds 200
        }

        $response = $task.GetAwaiter().GetResult()
        $text = $response.Content.ReadAsStringAsync().GetAwaiter().GetResult()
        if (-not $response.IsSuccessStatusCode) {
            throw "HTTP $([int]$response.StatusCode): $text"
        }
        if ($ShowProgress) {
            Write-Progress -Activity $activity -Status "Concluido" -PercentComplete 100 -Completed
            Write-Ok ("    OK {0}" -f $File.Name)
        }
    } finally {
        if ($ShowProgress) {
            Write-Progress -Activity $activity -Completed -ErrorAction SilentlyContinue
        }
        if ($content) { $content.Dispose() }
        if ($client) { $client.Dispose() }
    }
}

function Invoke-GrillFlowUpload([string]$orgSlug) {
    $releasesDir = Join-Path $Root "releases\$orgSlug"
    if (-not (Test-Path $releasesDir)) {
        throw "Pasta de releases nao encontrada: $releasesDir. Rode pack antes."
    }

    # Feed de auto-update so precisa do manifesto + nupkg.
    # Setup/Portable ficam em dist\ para entregar ao cliente (evita subir ~140MB a toa).
    $files = @(Get-ChildItem -Path $releasesDir -File | Where-Object {
        $_.Name -notlike "*.pdb" -and
        $_.Name -notlike "*Portable.zip" -and
        $_.Name -notlike "*Setup*.exe"
    } | Sort-Object Length)
    if ($files.Count -eq 0) { throw "Nenhum arquivo de feed em $releasesDir" }

    $access = Get-AdminToken
    $baseEndpoint = "$ApiUrl/api/grillflow/desktop/$([uri]::EscapeDataString($orgSlug))/upload"
    Write-Ok "Enviando $($files.Count) arquivo(s) de feed para $baseEndpoint ..."
    Write-Info "Setup/Portable nao sobem no feed (ja estao em dist\$orgSlug)."

    $index = 0
    foreach ($f in $files) {
        $index++
        $clear = if ($index -eq 1) { "1" } else { "0" }
        $endpoint = "$baseEndpoint`?clear=$clear"
        $sizeMb = [math]::Round(($f.Length / 1MB), 1)
        $showProgress = $f.Length -ge 256KB
        Write-Info ("  [{0}/{1}] {2} - {3} MB" -f $index, $files.Count, $f.Name, $sizeMb)

        $attempt = 0
        $maxAttempts = 5
        while ($true) {
            $attempt++
            try {
                Send-DesktopReleaseFile -Endpoint $endpoint -Token $access -File $f -ShowProgress $showProgress
                break
            } catch {
                if ($attempt -ge $maxAttempts) {
                    throw ("Upload falhou em {0} apos {1} tentativas: {2}" -f $f.Name, $maxAttempts, $_.Exception.Message)
                }
                Write-Warn ("    Tentativa {0}/{1} falhou: {2}. Nova tentativa em 3s..." -f $attempt, $maxAttempts, $_.Exception.Message)
                Start-Sleep -Seconds 3
            }
        }
    }
    Write-Ok "Upload OK. Feed publico: $(Get-FeedUrl $orgSlug)"
}

# --- main ---
if ($Action -eq "") { $Action = "run" }

$resolvedSlug = $Slug
if ($Action -eq "last") {
    $resolvedSlug = Get-StateValue "grill_wl_slug"
    if (-not $resolvedSlug) { throw "Nenhum slug salvo. Rode .\run.ps1 sem argumentos." }
    $Action = "run"
}

$resolvedSlug = Select-Organization -Preferred $resolvedSlug
$appVersion = Resolve-AppVersion

switch ($Action) {
    "publish" { Invoke-GrillFlowPublish $resolvedSlug $appVersion | Out-Null }
    "pack"    { Invoke-GrillFlowPack $resolvedSlug $appVersion }
    "upload"  { Invoke-GrillFlowUpload $resolvedSlug }
    default   { Invoke-GrillFlowRun $resolvedSlug }
}
