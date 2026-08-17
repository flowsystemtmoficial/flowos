# Biblioteca do Backend Convex (`convex/lib/`)

Esta pasta contém módulos utilitários e de lógica interna que oferecem suporte às funções públicas (queries, mutations e actions) expostas na raiz de `convex/`.

## Estrutura do Diretório

Para manter o backend do FightFlow limpo, sustentável e bem estruturado, organizamos a pasta da seguinte forma:

```
convex/lib/
├── utils/                 # Utilitários de baixo nível (autenticação, criptografia, constantes)
│   ├── constants.ts       # Constantes compartilhadas globais
│   ├── cryptoUtils.ts     # Funções de hash (PBKDF2) e tokens de segurança
│   └── utils.ts           # Auxiliares de contexto e assertivas de acesso/permissão
│
├── authHelpers.ts         # Auxiliares específicos para sessões e validações de login
├── crmLeadDb.ts           # Interações diretas com banco de dados para leads CRM
├── crmLeadLogic.ts        # Regras de negócio e status para leads CRM
├── ensureMonthlyPayments.ts # Regras para faturamento mensal e renovações
├── staticPix.ts           # Geração e resolução de chaves Pix estáticas
├── ...
```

## Regras de Organização

1. **Evite exportar funções públicas diretamente em `lib/`:** Nenhuma query/mutation exposta ao cliente deve residir diretamente sob `lib/`. A raiz `convex/` serve como o roteador da API.
2. **Separação de Preocupações:** Se uma lógica crescer demais dentro de um arquivo de endpoint (ex. `auth.ts`), extraia a lógica de banco de dados ou regras de negócio para uma função pura dentro de `lib/` e importe-a no endpoint.
