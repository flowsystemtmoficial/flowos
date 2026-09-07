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

---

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

---

## 📎 Arquivos de Origem
| Arquivo | Conteúdo |
|---|---|
| `velopack-windows.md` | Velopack Windows GrillFlow: pack, publish, CI |
| `user-preferences.md` | Dados do usuário e preferências de fluxo de trabalho |
| `socio-estrategico.md` | Papel CTO+receita, produtos, OPEN, hierarquia, triagem semanal |
| `fitflow-ct-delivery.md` | Playbook entrega APK CT + kit WhatsApp Fenix |
| `tech-decisions.md` | Decisões técnicas, arquitetura e procedimentos operacionais |