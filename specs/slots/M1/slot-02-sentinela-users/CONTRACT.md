# CONTRACT.md: Slot 02 - Sentinela GPS Users Screen

## 1. Rotas e Navigation
- `/alinhamento/operacao/plataformas/sentinela/usuarios`:
  - Rota de primeiro nível registrada no `GoRouter` em `frontend/lib/core/router/router.dart`.
  - Constrói `TriforceSentinelaUsersScreen()`.

## 2. Componentes e Assinaturas
- `TriforceSentinelaUsersScreen` (`ConsumerStatefulWidget`):
  - Localização: `frontend/lib/features/alinhamento/presentation/triforce_sentinela_users_screen.dart`
  - Não requer parâmetros obrigatórios no construtor.
  - Carrega dados assíncronos das queries Convex:
    - `gt_clients:list` -> `List<dynamic>` contendo `{ id, name, email, phone, document, status, photo_url, created_at, ... }`
    - `vehicles:list` -> `List<dynamic>` contendo `{ id, client_id, plate, model, tracker_id, ... }`

- `TriforceSentinelaUserDetailScreen` (`ConsumerWidget` ou `StatefulWidget`):
  - Localização: `frontend/lib/features/alinhamento/presentation/triforce_sentinela_user_detail_screen.dart`
  - Construtor: `TriforceSentinelaUserDetailScreen({required Map<String, dynamic> client, required List<Map<String, dynamic>> vehicles, super.key})`

- Menu Lateral em `aln_page_widgets.dart`:
  - Adição do grupo expansível `_sentinelaExpanded` e rota `/alinhamento/operacao/plataformas/sentinela/usuarios`.
  - Destaque ativo condicionado a `currentPath.contains('/alinhamento/operacao/plataformas/sentinela')`.

## 3. Invariantes de Design
- Paleta Ciano Neon do Sentinela GPS: `Color(0xFF00E5FF)`.
- Cards escuros translúcidos com bordas suaves e badges temáticos.
- Nenhuma string de status hardcoded sem fallback de segurança.
