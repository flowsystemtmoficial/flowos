# Memory Index

> Índice de memória do agente. Cada linha aponta para o arquivo de origem onde o detalhe completo está documentado — use este índice para localizar rapidamente o contexto antes de qualquer alteração no projeto.

---

## 👤 Usuário
- [user] Gabriel — sócio operador CTO + receita B2B (SaaS/white-label) → `user-preferences.md`
- [user] Idioma de comunicação padrão: Português (pt-BR) → `user-preferences.md`
- [user] Modo sócio estratégico alwaysApply; hierarquia caixa > build → `socio-estrategico.md`
- [project] Alavanca OPEN Itapipoca (patrocínio ~30%, WhatsApp); triagem 2026-09-03 → `socio-estrategico.md`
- [project] Entrega FitFlow CT anti–Lobo Mau; Fenix `ct_code` 4892 + msgs WhatsApp → `fitflow-ct-delivery.md`

---

## 🏗️ Arquitetura do Projeto
- [project] Migração completa de Convex/Clerk para PostgreSQL local + PostGIS em container Docker na VPS → `tech-decisions.md`
- [project] Multi-tenancy via header `X-App-Flavor`: `flowos` = bypass de Admin; `tracker` = filtrado por JWT de Cliente → `tech-decisions.md`
- [project] Registro de um segundo App Firebase (background) para criação de usuários email/senha no painel Admin → `tech-decisions.md`
- [project] Servidor TCP do Tracker faz parsing de respostas SMS como fallback de localização quando o GPS está offline/desabilitado → `tech-decisions.md`
- [project] Sincronização em tempo real das mutations de rastreadores com o Traccar, respeitando o ciclo de vida do equipamento (`estoque` → `configurado` → `instalado`) → `tech-decisions.md`
- [project] Integração do FitFlow com a VPS e remoção completa do Clerk, migrando para login direto via Convex → `tech-decisions.md`
- [project] Validação de formato de e-mail compartilhada: `frontend/lib/core/utils/email_validator.dart` + `servidor/src/lib/email_validator.js` (não é 2FA) → `tech-decisions.md`
- [project] FitFlow Billing: Cobrança enviada estritamente a partir do dia do vencimento (due_date UTC sem +1), atrasos cobrados diariamente (LATE_GRACE_DAYS = 1), e faturas canceladas blindadas com `payment_status = 'cancelled_month'` sem reativação ou cobrança residual → `tech-decisions.md`
- [project] Entradas financeiras do mês (`fin_incomes`): fluxo de caixa, saldo previsto e renda mensal dinâmica → `tech-decisions.md`
- [project] Responsividade full-width no PC, modal de edição de saídas e UI clean sem botões redundantes → `tech-decisions.md`
- [project] Suíte de gráficos estratégicos no Planner Financeiro (Cash Flow, Donut de Categorias, Timeline 1-31, Combustível dos Planos) → `tech-decisions.md`
- [project] Card premium de Contas e Saídas do Mês (`PlannerContasSaidasCard`) com KPIs, barra de quitação, categorias e próximos vencimentos com ações rápidas → `tech-decisions.md`
- [project] Segundo Cérebro: Garimpo de Materiais Épicos 💎, Anatomia do Resumo Perfeito e Anotações Estratégicas (As 6 Perguntas + Hábitos Atômicos) → `tech-decisions.md`
- [project] Triforce Business (Infra de IA): stacks + banco de módulos com portas provides/needs + encaixes por stack, prontidão, clonagem → `triforce-business.md`
- [project] Playbook AI-First (GrowthAI Playbook): Modelo de dados unificado (`PlaybookData`), tela centralizada de visualização por nicho (`NichePlaybookScreen`) em `/alinhamento/business/playbook`, importação de JSON e exportação de PDF de 19 páginas fiel ao modelo (`PlaybookPdfService` via `printing`) → `tech-decisions.md`
- [project] Fábrica de Software Multi-Agente A360: Personas (.agents/personas/), Skills (/a360:*), Motor CLI (scripts/ai-team/cli.js), Slots em specs/slots/ e Guardrails de Zoning/Contratos → `docs/A360-FABRICA.md`
- [project] Mercados (Triforce Business): Grid em 3 colunas com cards minimalistas, botão "Visualizar Mercado" para Tela Dedicada (`MarketDetailScreen`) e Playbook de Nichos abrindo lateralmente (`MarketNichePlaybookPanel`) em 3 abas (Oportunidade, Solução, A conta com Simulador) → `triforce-business.md`


---

- [project] Mentor IA do Triforce: contexto por conta, Gemini real, histórico, cotas e piloto restrito por allowlist → `triforce-mentor.md`
- [project] Isolamento de WhatsApp Triforce vs FitFlow: desacoplamento total do FitFlow (sem Lia, sem Johntopteam, modo 100% humano sem IA) → `tech-decisions.md`

## ⚙️ Fluxo de Deploy e Edição (por escopo)
- [reference] **Backend (Node.js)**: editar com `vps_write_file` → reiniciar com `vps_restart_service` (nunca rsync/SSH manual local) → `tech-decisions.md`
- [reference] **Frontend (Dart/Flutter)**: editar localmente → `flutter build web` → deploy da pasta `/build/web` → `tech-decisions.md`
- [reference] **SQL na VPS**: usar `docker exec flowos-postgres psql -U flowos_user -d db_guardian -c "SQL;"` — o binário `psql` não está no PATH do shell → `tech-decisions.md`
- [reference] **Prisma na VPS**: comandos devem ser executados dentro de `/root/servidor_tcp/prisma` para usar o pacote local → `tech-decisions.md`
- [reference] Diretrizes para migrações e scripts locais seguros via túnel SSH + dotenv → `tech-decisions.md`

---

## 🎨 Branding e Assets
- [reference] `ecosystem_configs.video_url` e `logo_url` têm precedência absoluta sobre os assets locais do Flutter → `tech-decisions.md`
- [reference] Ao trocar a logo de um flavor, é obrigatório rodar `dart run flutter_launcher_icons -f flutter_launcher_icons-<flavor>.yaml` (senão a splash nativa mantém a logo antiga) → `tech-decisions.md`
- [reference] Splash de vídeo multi-flavor: usar chave de `SharedPreferences` isolada por flavor + condição correspondente em `app.dart` → `tech-decisions.md`

---

## 📡 Sentinela GPS (Tracker)
- [reference] Configuração remota do servidor no dispositivo J16 via SMS deve priorizar o IP direto da VPS (evita falhas silenciosas por DNS não propagado) → `tech-decisions.md`
- [project] Lembretes mensalidade 10/5/3/1d + overdue diário (e-mail + app + FCM) → `tech-decisions.md`

---

## ⚠️ Regras Críticas / Feedback do Usuário
- [feedback] **NUNCA** usar `deploy_vps.sh` para alterações de backend — interfere no IDE. Usar sempre o MCP `fgaos-vps` diretamente → `user-preferences.md`

- [project] GrillFlow Windows auto-update via Velopack (`wl-velopack`, releases em `/downloads/windows/{slug}/`) → `velopack-windows.md`
- [project] APK white-label (GrillFlow/FitFlow) publica em `/baixar` via `publish_apk_outputs`; logo = `frontend/clients/{slug}/icon.png` → `scripts/lib/apk_downloads.sh`
- [project] Triforce Operação (FitFlow): Gestão completa de usuários, alternância rápida de ativo/inativo, alteração de segmento (academia vs martial_arts), planos da plataforma, módulos do Command Center e tela dedicada com histórico de faturamento completo → `tech-decisions.md`

---

## 📎 Arquivos de Origem
| Arquivo | Conteúdo |
|---|---|
| `velopack-windows.md` | Velopack Windows GrillFlow: pack, publish, CI |
| `user-preferences.md` | Dados do usuário e preferências de fluxo de trabalho |
| `socio-estrategico.md` | Papel CTO+receita, produtos, OPEN, hierarquia, triagem semanal |
| `fitflow-ct-delivery.md` | Playbook entrega APK CT + kit WhatsApp Fenix |
| `triforce-business.md` | Triforce Business: infraestruturas de IA, banco de módulos e encaixes |
| `tech-decisions.md` | Decisões técnicas, arquitetura e procedimentos operacionais |- [project] Piloto de comunicação/IA: Evolution QR, Gemini fictício e VPS enxuta → communications-ai.md
- [project] FitFlow -> infraestrutura por CT: autorização, 24 fontes, memória e histórico observado -> triforce-business.md
