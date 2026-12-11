# infra — Configurações de Infraestrutura

Arquivos de configuração de serviços externos usados pelos apps do ecossistema FlowOS.

## Conteúdo

| Arquivo | Descrição |
|---|---|
| `google-services.json` | Configuração Firebase para o app principal (BarberFlow/Admin/SentinelaGPS) |
| `sentinelaGPS.json` | Configuração Firebase específica do flavor SentinelaGPS |
| `grillflow.json` | Configuração Firebase do flavor GrillFlow |

> **Nota:** Estes arquivos contêm chaves de API e **não devem ser commitados** em repositórios públicos. O `.gitignore` raiz deve incluir `infra/*.json` se houver risco de exposição.
