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

## Uso

```bash
# Primeira instalação completa:
chmod +x 00_master_setup.sh && ./00_master_setup.sh

# Só rodar migrations:
./04_run_migrations.sh

# Verificar saúde do sistema:
./verify_setup.sh
```
