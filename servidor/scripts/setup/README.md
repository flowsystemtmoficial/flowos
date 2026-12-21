# 🛠️ Scripts de Setup da VPS

Scripts de provisionamento e configuração de infraestrutura. Devem ser executados **em ordem numérica** na primeira configuração da VPS.

> **Ambiente:** VPS Ubuntu com Docker. Executar como root.

## Ordem de Execução

| Script | Descrição |
|---|---|
| `00_master_setup.sh` | Orquestra todos os outros scripts em sequência |
| `01_setup_swap.sh` | Configura swap para evitar OOM em VPS com pouca RAM |
| `02_setup_postgres.sh` | Instala e configura PostgreSQL com PostGIS em container Docker |
| `03_generate_env.sh` | Gera o arquivo `.env` a partir das variáveis de ambiente |
| `04_run_migrations.sh` | Executa todas as migrações SQL pendentes |
| `05_setup_traccar.sh` | Instala o Traccar (servidor GPS) via Docker |
| `verify_setup.sh` | Valida que todos os serviços estão rodando corretamente |
| `backup_postgres.sh` | Backup diário criptografado (ver abaixo); roda pelo cron, não faz parte do setup |

## Uso

```bash
# Primeira instalação completa:
chmod +x 00_master_setup.sh && ./00_master_setup.sh

# Só rodar migrations:
./04_run_migrations.sh

# Verificar saúde do sistema:
./verify_setup.sh
```

## Backup (`backup_postgres.sh`)

Cron (03:00): `0 3 * * * /bin/bash /root/servidor_tcp/scripts/setup/backup_postgres.sh >> /var/log/backup_postgres.log 2>&1`

| O quê | Como | No remoto |
|---|---|---|
| Bancos dos dois containers Postgres | `pg_dump -Fc`, validado | `arquivos/` |
| Volume `servidor_tcp_evolution-sessions` | tar com o Evolution ligado | `arquivos/` |
| Volume `servidor_tcp_traccar-data` (H2) | tar com o `traccar` parado (~30 s), religado por `trap` | `arquivos/` |
| `.env`, `traccar/traccar.xml`, `/etc/nginx`, `/etc/letsencrypt` | tar | `arquivos/` |
| `public/uploads` | `rclone copy` (nunca `sync`) | `uploads/` |

Tudo sai da VPS **somente** pelo remoto `rclone crypt`. Se ele não existir, **nada é enviado** (nem os dumps), o script sai com erro e avisa. Por isso, **configure o crypt antes de publicar esta versão**.

Localmente, em `/root/backups` (sem criptografia, só root): dumps por 14 dias, tars por 3 dias. No remoto nada é apagado, então acompanhe o espaço no Drive.

Depois de um `docker stop`, o `restart: unless-stopped` não religa o container. O `trap` cobre erros, Ctrl+C e TERM, mas não `kill -9` nem queda da VPS no meio do tar. Nesses casos, rode `docker start traccar`.

### 1. Configurar o remoto criptografado (uma vez, pelo dono)

1. Crie **duas senhas longas** (senha e salt) no seu gerenciador de senhas. Guarde-as **fora da VPS**. Sem elas o backup não abre, e não há recuperação. Nunca as coloque no repositório, no `.env` ou em chat.
2. Na VPS, rode `rclone config` (interativo, para a senha não ficar no histórico do shell):
   - `n` (novo remoto), nome `flowos-crypt`, tipo `crypt`;
   - `remote`: `gdrive:FlowOS_Backups_Crypt`;
   - `filename_encryption`: `standard`; `directory_name_encryption`: `true`;
   - digite a senha e o salt do passo 1 (opção `y`, "type in my own").
3. Proteja o arquivo: `chmod 600 /root/.config/rclone/rclone.conf`. Ele guarda as senhas apenas ofuscadas: quem for root na VPS consegue lê-las. A criptografia protege o que está no Drive.
4. Rode o script uma vez e confira com `rclone ls flowos-crypt:arquivos`. Em `gdrive:FlowOS_Backups_Crypt` os nomes devem aparecer ilegíveis.

Os dumps antigos em `gdrive:FlowOS_Backups` continuam **sem criptografia**. Depois de testar a restauração do novo backup, decida se vai apagá-los.

### 2. Aviso de falha

O script usa o que o servidor já tem, lendo o `.env`:

1. **Telegram** (preferido): `TELEGRAM_BOT_TOKEN` e o primeiro ID de `TELEGRAM_ALLOWED_CHAT_IDS`. Para outro destino, defina `BACKUP_TELEGRAM_CHAT_ID`.
2. **E-mail** (reserva, se o Telegram falhar): `RESEND_API_KEY` e `BACKUP_ALERT_EMAIL`.

Teste o canal: `bash /root/servidor_tcp/scripts/setup/backup_postgres.sh --testar-aviso`

O aviso só sai se o script rodar. Cron desativado ou VPS fora do ar não geram mensagem, então confira de vez em quando a data do arquivo mais recente no remoto.

### 3. Testar a restauração do `db_guardian`

Faça de preferência **no seu computador** (com Docker e rclone): o teste não pesa na VPS e prova que a senha guardada fora dela funciona. Configure o `flowos-crypt` como no passo 1, com as mesmas senhas. Comandos em bash (no Windows, Git Bash ou WSL):

```bash
mkdir restore-test && cd restore-test
rclone lsf flowos-crypt:arquivos --include 'flowos-postgres__db_guardian__*' | sort | tail -n 3
rclone copyto flowos-crypt:arquivos/<arquivo-mais-recente>.dump guardian.dump

# Postgres temporário, sem porta publicada, mesma imagem de produção
docker run -d --name restore-test -e POSTGRES_PASSWORD="$(openssl rand -hex 16)" postgis/postgis:15-3.4
# espere o log mostrar "PostgreSQL init process complete" antes de continuar
docker logs restore-test 2>&1 | grep 'init process complete'

docker exec restore-test createdb -U postgres -T template0 guardian_teste
docker exec -i restore-test pg_restore -U postgres -d guardian_teste --no-owner --no-privileges --exit-on-error < guardian.dump

# Conferência: tabelas presentes e contagens plausíveis
docker exec restore-test psql -U postgres -d guardian_teste -c '\dt'
docker exec restore-test psql -U postgres -d guardian_teste -c 'select count(*) from auth_users'

# Limpeza: o dump tem dados de clientes
docker rm -f -v restore-test
cd .. && rm -rf restore-test
```

O teste passou se o `pg_restore` terminar sem erro e as contagens baterem com o esperado. Repita a cada 3 meses.

Para os outros itens, baixe o `.tar.gz` de `flowos-crypt:arquivos` e liste com `tar -tzf`. Para restaurar um volume, pare o container, extraia o tar no diretório de `docker volume inspect -f '{{.Mountpoint}}' <volume>` e ligue o container de novo.
