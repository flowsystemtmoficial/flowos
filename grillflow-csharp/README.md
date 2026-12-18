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

### Fluxo de atualização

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
