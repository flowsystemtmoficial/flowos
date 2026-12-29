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

**Pelo painel:** Triforce › Growth Restaurante › **Versões do PDV** › *Gerar nova versão* (informa a versão e se publica ao terminar). O servidor dispara esta Action com o `GITHUB_ACTIONS_TOKEN` do `.env` da VPS (o mesmo da aba de APK) e a tela mostra o andamento em "Builds recentes". O título da execução (`run-name` do workflow) é lido pelo painel: não mude o formato.

O Setup de cada build também vai para o servidor (mesmo com publicar desligado) e aparece no card do restaurante como **Baixar instalador vX.Y.Z**: é o arquivo para a primeira instalação num PC novo (quem já tem o PDV atualiza sozinho). Fica em `public/desktop/grillflow-setup/<slug>/`, fora do feed; só a versão mais nova é mantida.

**Direto no GitHub:**

Actions › **Build GrillFlow Desktop (PDV Windows)** › Run workflow: informe `slug`, `version` (maior que a publicada) e `publish`.

- `publish` desligado (padrão): só gera os artefatos (Setup + feed). Útil para testar o Setup antes de publicar.
- `publish` ligado: também envia o feed para a API, confere o resultado e os PCs atualizam sozinhos.
- Token: a Action usa o secret `DESKTOP_UPLOAD_TOKEN` e, se ele não existir, o `APK_UPLOAD_TOKEN` (já cadastrado no GitHub). A API valida com a mesma precedência da rota de APK: `DESKTOP_UPLOAD_TOKEN` > `APK_UPLOAD_TOKEN` > `MCP_SECRET_TOKEN` do `.env` da VPS, e o valor do secret precisa bater com o efetivo lá. Atenção: sem `APK_UPLOAD_TOKEN` no `.env`, o efetivo é o `MCP_SECRET_TOKEN` (chave-mestra do MCP da VPS), então a Action passa a guardar um segredo com poder total. Para separar, crie `DESKTOP_UPLOAD_TOKEN` (32+ caracteres, `openssl rand -hex 32`) no GitHub e no `.env` da VPS e reinicie a API; nenhum código muda. Um passo da Action confere o token antes do build.
- Também dá para subir o feed à mão em Triforce › Growth Restaurante › Versões do PDV.

### Como o PC do cliente atualiza

Com `Update:AutoApply` (padrão `true`), o app checa o feed ao abrir e a cada `Update:CheckIntervalMinutes` (padrão 240; 15–1440), baixa a versão nova em segundo plano e a aplica **quando o app fecha**: sem pergunta e sem reiniciar no meio do atendimento. Se uma versão ficou baixada e o app foi aberto de novo antes de aplicar, ela é aplicada na abertura (janela "Atualizando o PDV"). Com `AutoApply: false` volta o modo antigo (pergunta na abertura). Falhas de rede só vão para o log (`%LocalAppData%\GrillFlow\logs`).

**Pausa de fim de semana:** de sexta a domingo (relógio do PC) o app não verifica, não baixa e não aplica versão nova, nem pelo botão "Verificar agora". Na segunda o ciclo volta sozinho. O PC só passa a respeitar a pausa depois de receber a versão que a traz.

### Fluxo de atualização manual

1. Altere o código
2. `run.cmd pack -Slug braga -Version 1.0.1` (suba o número da versão)
3. `run.cmd upload -Slug braga` (login `flowos_admin`)
4. Cliente abre o app → baixa e aplica

## Módulos escondidos

Delivery, estoque, DRE, franquia, cupons e assinatura estão escondidos para todos em `GrillAccess.HiddenModules` (tire a chave da lista para reativar). Também estão ocultos direto nas telas a aba "A pagar" de Contas, o bloco Delivery da Retaguarda e o atalho "Estoque" do Financeiro. Pedidos de delivery feitos pela web não aparecem nem avisam no PDV.

## Configuração

`src/GrillFlow.App/appsettings.json` é **gerado por cliente e não é versionado** (o `run.ps1`/`run.sh` gravam o slug, o banco local e o feed). Se não existir, nasce de `appsettings.template.json`. Campos:

- `Api:BaseUrl` — URL do Convex emu
- `Api:OrgSlug` — slug white-label do restaurante
- `Offline:DatabasePath` — SQLite local (isolado por slug)
- `Update:FeedUrl` — feed Velopack do cliente
- `Update:AutoApply` / `Update:CheckIntervalMinutes` — atualização automática (ver acima)

## Backup e restauração

Em **Configurações** (menu do perfil), cartão **BACKUP**. O PDV gera um backup automático por dia (mantém os 14 últimos) e permite gerar manualmente. Padrão: `Documentos\GrillFlow\Backups`; o administrador pode trocar a pasta (pendrive, OneDrive etc.).

- O `.zip` leva o banco local, `printer.json`, `ui.json` e um manifesto com hashes. Não leva o login nem o `appsettings.json`. **Não é criptografado** e pode conter dados de clientes.
- **Só administrador restaura**, e só backup da mesma loja. Antes de restaurar, o estado atual é salvo num backup `antes-restauracao`.
- Restaurar **recupera, não volta no tempo**: nada do banco atual é apagado; operações que só existem no backup ficam em "Conflitos de sync" para revisão e nenhuma é enviada sozinha.
- Banco corrompido na abertura é renomeado para `.corrompido-<data>` (nunca apagado) e um novo é criado.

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
