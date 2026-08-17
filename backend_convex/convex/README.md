# FightFlow Backend (Convex)

Este é o diretório de funções do Convex para o projeto FightFlow. Ele gerencia as regras de negócio centrais, persistência de dados no banco Convex e integrações com serviços como CRM, Firebase (Push Notifications) e Mercado Pago.

## Estrutura de Arquivos

*   **`convex/` (Raiz)**: Contém as funções de entrada (queries, mutations e actions) públicas e internas. Cada arquivo TS exposto aqui define um módulo na API (ex: `api.auth.login`, `api.students.registerStudent`).
    *   `schema.ts`: Define a estrutura oficial das tabelas e índices do banco de dados.
    *   `http.ts`: Endpoints HTTP/REST expostos para webhooks externos (ex: Mercado Pago).
    *   `crons.ts`: Agendador de tarefas recorrentes do sistema.
    *   `utils.ts`, `cryptoUtils.ts`, `constants.ts`: Arquivos de re-exportação para retrocompatibilidade.
*   **`convex/lib/`**: Lógicas de suporte que auxiliam a execução das rotas públicas, sem expor endpoints diretamente ao cliente.
    *   `lib/utils/`: Utilitários básicos puros (criptografia, validação de tokens e constantes globais).

## Convenções de Código

1.  **Funções do Convex**:
    *   `query` / `mutation`: Devem ser usadas para interações com o banco de dados.
    *   `action`: Usada para efeitos colaterais que acessam serviços externos (APIs REST, e-mails, push notifications).
2.  **Validação de Parâmetros**:
    *   Sempre use os validadores de valores do Convex (`v.string()`, `v.number()`, etc.) em `args` para garantir a tipagem estática e segurança em tempo de execução.
3.  **Segurança e Acesso**:
    *   Use as funções helper do `utils.ts` (ex: `getUserId(ctx, token)`, `getAuthAdminCTId(ctx, token)`) no início do handler para validar sessões e permissões de Centro de Treinamento (CT).
