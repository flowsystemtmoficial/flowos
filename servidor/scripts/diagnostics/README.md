# 🔍 Scripts de Diagnóstico

Scripts avulsos para consultas rápidas ao banco de dados em ambiente de desenvolvimento/debug. **Não fazem parte do pipeline de produção.**

> **Requisito:** variáveis de ambiente carregadas. Executar com `node <script>.js`.

## Scripts

| Script | Descrição |
|---|---|
| `query_fga_permissions.js` | Lista permissões da tabela `fga_user_permissions` |
| `query_fitflow_org_columns.js` | Inspeciona colunas da organização FitFlow |
| `query_fitflow_user.js` | Consulta dados de um usuário FitFlow específico |
| `query_grill_users.js` | Lista usuários do GrillFlow |
| `query_user_info.js` | Retorna informações completas de um usuário pelo email |
| `test_email.js` | Testa o envio de email via serviço de notificações |

## Como usar

```bash
# A partir do diretório servidor/
node scripts/diagnostics/query_user_info.js
```
