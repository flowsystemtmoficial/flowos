# Contrato Técnico: [Nome do Slot]
- **Milestone:** M1
- **Responsável:** Arquiteto

## 1. Schema de Dados / Interfaces
```typescript
// Interfaces estritas. NUNCA use 'any'.
export interface EntradaDados {
  id: string;
  nome: string;
  ativo: boolean;
}

export interface RespostaOperacao {
  sucesso: boolean;
  mensagem?: string;
}
```

## 2. Assinatura de Endpoints / Mutations / Providers
- **Função / Endpoint:** `salvarRegistro(dados: EntradaDados): Promise<RespostaOperacao>`
- **Erros Esperados:**
  - `400 Bad Request`: Validação de schema falhou.
  - `401 Unauthorized`: Sessão expirada ou token ausente.
  - `500 Internal Error`: Falha de conexão/banco tratada com fallback.

## 3. Contratos de Componentes (Props de UI)
- **Componente:** `ExemploCard(props: { item: EntradaDados, onSelect: (id: string) => void })`
- **Invariante:** Não pode ter side-effects no `build` / `render`.
