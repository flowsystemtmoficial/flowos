# GrillFlow (C# / WPF)

Port desktop do GrillFlow (PDV) para Windows, reutilizando a API Node (`grill:*`) em `https://api.fgaos.com.br`.

## Requisitos (desenvolvimento)

- [.NET 8 SDK](https://dotnet.microsoft.com/download/dotnet/8.0)
- Windows 10/11
- Ferramenta `vpk` (instalada automaticamente pelo `pack`)

## Rodar em desenvolvimento

```bat
cd grillflow-csharp
run.cmd
run.cmd -Slug braga
run.cmd last
```

## Entregar para um cliente

### 1) Pasta portátil (sem instalador)

```bat
run.cmd publish -Slug braga -Version 1.0.0
```

Saída: `dist\braga\portable\GrillFlow.exe` (self-contained — o cliente **não** precisa instalar .NET).

### 2) Instalador + auto-update (recomendado)

```bat
run.cmd pack -Slug braga -Version 1.0.0
run.cmd upload -Slug braga
```

- Instalador para enviar ao cliente: `dist\braga\GrillFlow-braga-Setup.exe`
- Feed de updates sobe para: `https://api.fgaos.com.br/desktop/grillflow/braga/`

No PC do cliente: execute o Setup uma vez. Nas próximas aberturas o app checa o feed e oferece reiniciar quando houver versão nova.

### Publicar pela GitHub Action (sem usar o PC)

Actions › **Build GrillFlow Desktop (PDV Windows)** › Run workflow: informe `slug`, `version` (maior que a publicada) e `publish`.

- `publish` desligado (padrão): só gera os artefatos (Setup + feed). Útil para testar o Setup antes de publicar.
- `publish` ligado: também envia o feed para a API, confere o resultado e os PCs atualizam sozinhos.
- Requer o secret `DESKTOP_UPLOAD_TOKEN` no GitHub, com o mesmo valor de `DESKTOP_UPLOAD_TOKEN` no `.env` da API (mín. 32 caracteres; gere com `openssl rand -hex 32`). Esse token só publica feed de PDV, mas quem o tem manda código para os PCs dos restaurantes: não reutilize outros tokens.
- Também dá para subir o feed à mão em Triforce › Growth Restaurante › Versões do PDV.

### Como o PC do cliente atualiza

Com `Update:AutoApply` (padrão `true`), o app checa o feed ao abrir e a cada `Update:CheckIntervalMinutes` (padrão 240; 15–1440), baixa a versão nova em segundo plano e a aplica **quando o app fecha**: sem pergunta e sem reiniciar no meio do atendimento. Se uma versão ficou baixada e o app foi aberto de novo antes de aplicar, ela é aplicada na abertura (janela "Atualizando o PDV"). Com `AutoApply: false` volta o modo antigo (pergunta na abertura). Falhas de rede só vão para o log (`%LocalAppData%\GrillFlow\logs`).

### Fluxo de atualização manual

1. Altere o código
2. `run.cmd pack -Slug braga -Version 1.0.1` (suba o número da versão)
3. `run.cmd upload -Slug braga` (login `flowos_admin`)
4. Cliente abre o app → baixa e aplica

## Configuração

`src/GrillFlow.App/appsettings.json` é **gerado por cliente e não é versionado** (o `run.ps1`/`run.sh` gravam o slug, o banco local e o feed). Se não existir, nasce de `appsettings.template.json`. Campos:

- `Api:BaseUrl` — URL do Convex emu
- `Api:OrgSlug` — slug white-label do restaurante
- `Offline:DatabasePath` — SQLite local (isolado por slug)
- `Update:FeedUrl` — feed Velopack do cliente
- `Update:AutoApply` / `Update:CheckIntervalMinutes` — atualização automática (ver acima)

## Estrutura

| Projeto | Função |
|---------|--------|
| `GrillFlow.Core` | Cliente HTTP, modelos, serviços de domínio |
| `GrillFlow.Offline` | SQLite + fila de sync |
| `GrillFlow.App` | UI WPF (MVVM) + Velopack |
| `GrillFlow.Core.Tests` | Testes unitários |

## Pastas geradas (gitignored)

| Pasta | Conteúdo |
|-------|----------|
| `publish\<slug>\` | Output do `dotnet publish` |
| `releases\<slug>\` | Pacotes Velopack (nupkg, RELEASES, Setup) |
| `dist\<slug>\` | Artefatos para o cliente (Setup + portable) |

## Atalhos PDV

- **F2** — Venda balcão (tela de Caixa)
