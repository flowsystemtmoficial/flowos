import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/core/network/convex_client.dart';

/// Site público da infraestrutura (Triforce › Infraestrutura › Recursos › Site).
/// O conteúdo é um JSON livre salvo como rascunho e publicado no servidor (`infraSite:*`);
/// o site em `pagina/app/growth-restaurante` lê só o publicado. O formato abaixo espelha
/// `pagina/components/growth-restaurante/content.ts` (que também tem o fallback estático).

const kGrowthRestauranteSiteUrl = 'https://chefgrowth.fgaos.com.br';

/// Conteúdo inicial do editor quando ainda não há rascunho. Sem números inventados:
/// só fatos da própria infraestrutura (camadas e aplicações).
Map<String, dynamic> defaultInfraSiteContent() => {
      'theme': {'accent': '#FF6B00'},
      'hero': {
        'eyebrow': 'Infraestrutura de IA para restaurantes',
        'title': 'O sistema nervoso do seu restaurante.',
        'subtitle':
            'Dados, inteligência, orquestração, interface e governança trabalhando juntos: do pedido na mesa à decisão no fim do mês.',
        'ctaLabel': 'Conhecer a infraestrutura',
        'ctaUrl': '#camadas',
      },
      'metrics': [
        {'value': '5', 'label': 'camadas integradas'},
        {'value': '4', 'label': 'aplicações conectadas'},
        {'value': '1', 'label': 'operação, uma visão'},
      ],
      'layers': [
        {'id': 'dados', 'title': 'Dados', 'text': 'Cada pedido, venda e cliente vira dado confiável e em tempo real.'},
        {'id': 'inteligencia', 'title': 'Inteligência', 'text': 'IA que lê o salão e a cozinha e aponta onde está o lucro.'},
        {'id': 'orquestracao', 'title': 'Orquestração', 'text': 'Automação que conecta pedido, cozinha, entrega e cobrança.'},
        {'id': 'interface', 'title': 'Interface', 'text': 'App, PDV, garçom e cozinha falando a mesma língua.'},
        {'id': 'governanca', 'title': 'Governança', 'text': 'Controle de acesso, auditoria e segurança de ponta a ponta.'},
      ],
      'modules': [
        {'title': 'App do restaurante', 'text': 'Cardápio, pedidos e fidelidade na marca do seu negócio.'},
        {'title': 'PDV', 'text': 'Frente de caixa rápida, que continua vendendo sem internet.'},
        {'title': 'Cozinha', 'text': 'Pedidos chegam organizados e na ordem certa.'},
        {'title': 'Gestão', 'text': 'Financeiro, estoque e relatórios num só lugar.'},
      ],
      'testimonials': <Map<String, String>>[],
      'faq': [
        {'q': 'O que é a infraestrutura ChefGrowth?', 'a': 'Um conjunto de 5 camadas que conecta dados, IA e aplicações para operar e fazer crescer um restaurante.'},
        {'q': 'Funciona sem internet?', 'a': 'O PDV opera offline e sincroniza quando a conexão volta.'},
      ],
      'contact': {'whatsapp': '', 'email': ''},
    };

class InfraSiteState {
  final Map<String, dynamic> draft;
  final Map<String, dynamic>? published;
  final DateTime? publishedAt;
  const InfraSiteState({required this.draft, this.published, this.publishedAt});

  /// Há alterações no rascunho ainda não publicadas.
  bool get hasUnpublishedChanges => published == null || published.toString() != draft.toString();
}

Map<String, dynamic> _map(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

InfraSiteState _parse(Object? res) {
  final m = _map(res);
  final draft = _map(m['draft']);
  final pub = m['published'];
  return InfraSiteState(
    draft: draft.isEmpty ? defaultInfraSiteContent() : draft,
    published: pub is Map ? _map(pub) : null,
    publishedAt: DateTime.tryParse('${m['publishedAt'] ?? ''}')?.toLocal(),
  );
}

class InfraSiteApi {
  final ConvexClient _c;
  InfraSiteApi(this._c);

  Future<InfraSiteState> load(String infraKey) async =>
      _parse(await _c.query('infraSite:get', {'infraKey': infraKey}));

  Future<InfraSiteState> saveDraft(String infraKey, Map<String, dynamic> content) async =>
      _parse(await _c.mutation('infraSite:saveDraft', {'infraKey': infraKey, 'content': content}));

  Future<InfraSiteState> publish(String infraKey) async =>
      _parse(await _c.mutation('infraSite:publish', {'infraKey': infraKey}));
}

final infraSiteApiProvider = Provider<InfraSiteApi>((ref) => InfraSiteApi(ref.watch(convexClientProvider)));
