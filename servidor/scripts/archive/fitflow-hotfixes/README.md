# Hotfixes antigos do FitFlow (arquivados — NÃO executar)

Scripts de uso único que editavam `src/routes/fitflow_routes.js` por substituição de texto, direto na VPS. Ficam aqui só para consulta, porque o histórico do repositório foi reiniciado.

**Motivo do arquivamento:** todas as mudanças já estão no código. Além disso, `fitflow_routes.js` foi dividido em módulos (`src/routes/fitflow/*.js`) e hoje tem só a composição dos handlers, então esses scripts não encontram mais os trechos que procuram.

## Patches (já aplicados no código)

| Script | Onde está hoje |
|---|---|
| `enable-student-instagram-20261014.mjs` | `routes/fitflow/members.js` (cadastro de aluno com `instagram`) |
| `patch_member_username.cjs` | `routes/fitflow/members.js` (`getStudentById`) |
| `patch_members_list.js` | `routes/fitflow/members.js` (`members:listByCTPaginated`) |
| `patch_partnership_mutations.js` | `routes/fitflow/members.js` e `helpers.js` |
| `patch_partnership_sync.cjs` | `routes/fitflow/schema_bootstrap.js` |
| `patch_sponsors_public_api.cjs` | `routes/fitflow/catalog.js` e `organizations.js` |
| `patch_update_registration_birthdate.js` | `routes/fitflow/events.js` |

## Scripts de deploy de arquivo único (perigosos)

`deploy_file_to_vps.js`, `deploy_file_chunks.js` e `deploy_fitflow_routes_vps.js` enviam **somente** `fitflow_routes.js` para a VPS. Sem a pasta `routes/fitflow/`, a API do FitFlow não sobe. Usam também um caminho local de outra máquina. O deploy correto é o push em `main` (`deploy-server.yml`).

Os 6 patches que estavam na whitelist `ADMIN_NODE_SCRIPTS` (`src/mcp_helpers.js`) foram removidos de lá, então `fitflow_run_admin_script` não os executa mais.
