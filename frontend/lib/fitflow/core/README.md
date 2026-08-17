# Core Module 🧠

A pasta `core` contém a base compartilhada do FitFlow. Nenhum código aqui deve depender das pastas em `features`.

## Subdiretórios

- **`auth/`**: Gerencia a lógica de sessão e provedores de autenticação.
- **`network/`**: Implementação do `ConvexClient` e interceptores.
- **`theme/`**: Configurações de `ThemeData` (Dark Mode padrão).
- **`router/`**: Definição da malha de navegação do app.
- **`models/`**: Modelos de dados globais e entidades.
- **`repositories/`**: Acesso a dados que podem ser usados por múltiplas features.
- **`widgets/`**: Botões, cards e inputs padronizados seguindo o design do app.
- **`services/`**: Integrações com hardware ou APIs externas (Firebase, Health, Camera).

---

> [!TIP]
> Ao criar um novo componente reutilizável, avalie se ele deve estar em `core/widgets` ou se é específico de uma feature.
