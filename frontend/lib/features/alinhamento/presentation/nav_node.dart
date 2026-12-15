import 'package:flutter/material.dart';
import 'business_financeiro_screen.dart' show kBizFinanceiroSubItems;
import 'infra_workspace_config.dart';

/// Predicado que diz se um nó corresponde à rota atual.
typedef NavMatch = bool Function(Uri uri);

/// Nó da navegação do Triforce. Folha = item navegável; grupo = tem [filhos].
///
/// O menu inteiro é descrito como dados (ver [triforceNavSecoes]) e renderizado
/// de forma recursiva pelo drawer (e, futuramente, pela sidebar desktop e pela
/// busca Ctrl K, via [folhas]).
class NavNode {
  final String id;
  final String label;
  final IconData icon;

  /// Cor do nó. Se nula, herda a cor do grupo pai.
  final Color? cor;

  /// Rota de destino. Em grupos, é a "visão geral" aberta ao tocar no título
  /// quando o grupo já está expandido (sem rota, o toque só recolhe).
  final String? rota;

  final List<NavNode> filhos;
  final String? badge;

  /// Ação customizada (em vez de navegar), ex.: abrir o Check-in Matinal.
  final VoidCallback? acao;

  /// Logo dinâmico do ecossistema (`ecosystemLogosProvider`) e fallback local.
  final String? ecosystem;
  final String? fallbackAsset;

  final NavMatch? _match;

  NavNode({
    required this.id,
    required this.label,
    required this.icon,
    this.cor,
    this.rota,
    this.filhos = const [],
    this.badge,
    this.acao,
    this.ecosystem,
    this.fallbackAsset,
    NavMatch? match,
  }) : _match = match ?? _matchPadrao(rota, filhos.isEmpty);

  bool get isGrupo => filhos.isNotEmpty;

  static NavMatch? _matchPadrao(String? rota, bool folha) {
    if (rota == null || !folha) return null;
    final path = Uri.parse(rota).path;
    return (uri) => uri.path == path;
  }

  /// O nó (ou algum descendente) corresponde à rota atual?
  bool ativo(Uri uri) =>
      (_match?.call(uri) ?? false) || filhos.any((f) => f.ativo(uri));

  /// Preenche [abertos] com os ids dos grupos que precisam ficar expandidos
  /// para mostrar o item ativo. Retorna se este nó está ativo.
  bool expandirPara(Uri uri, Set<String> abertos) {
    var filhoAtivo = false;
    for (final f in filhos) {
      if (f.expandirPara(uri, abertos)) filhoAtivo = true;
    }
    final proprio = _match?.call(uri) ?? false;
    if (isGrupo && (filhoAtivo || proprio)) abertos.add(id);
    return filhoAtivo || proprio;
  }

  /// Todas as folhas navegáveis (para busca / atalhos).
  Iterable<NavNode> folhas() sync* {
    if (isGrupo) {
      for (final f in filhos) {
        yield* f.folhas();
      }
    } else if (rota != null) {
      yield this;
    }
  }
}

/// Seção de topo (CENTRAL, PILARES, OPERAÇÃO, NEGÓCIO).
class NavSecao {
  final String titulo;
  final List<NavNode> nos;
  const NavSecao(this.titulo, this.nos);
}

// ── Helpers de match ─────────────────────────────────────────────────────────
NavMatch _igual(String path) => (u) => u.path == path;
NavMatch _prefixo(String path) => (u) => u.path.startsWith(path);
NavMatch _contem(String trecho) => (u) => u.path.contains(trecho);
NavMatch _qualquer(List<NavMatch> ms) => (u) => ms.any((m) => m(u));

const _rotaBusiness = '/alinhamento/business';

int _aba(Uri u) => u.path == _rotaBusiness
    ? int.tryParse(u.queryParameters['aba'] ?? '9') ?? 9
    : -1;

int _sub(Uri u) => u.path == _rotaBusiness
    ? int.tryParse(u.queryParameters['sub'] ?? '0') ?? 0
    : -1;

NavMatch _abaIgual(int aba) => (u) => _aba(u) == aba;

// ── Plataformas (SaaS) ───────────────────────────────────────────────────────
class _Tela {
  final String label;
  final IconData icon;
  final String seg;

  /// Segmentos extras de URL que também marcam a tela como ativa.
  final List<String> alt;
  const _Tela(this.label, this.icon, this.seg, [this.alt = const []]);
}

NavNode _plataforma({
  required String slug,
  required String label,
  required IconData icon,
  required Color cor,
  required List<_Tela> telas,
  String? ecosystem,
  String? fallbackAsset,
}) {
  return NavNode(
    id: 'plat-$slug',
    label: label,
    icon: icon,
    cor: cor,
    ecosystem: ecosystem,
    fallbackAsset: fallbackAsset,
    filhos: [
      for (final t in telas)
        NavNode(
          id: 'plat-$slug-${t.seg}',
          label: t.label,
          icon: t.icon,
          rota: '/alinhamento/operacao/plataformas/$slug/${t.seg}',
          match: _qualquer([
            for (final s in [t.seg, ...t.alt]) _contem('/$slug/$s'),
          ]),
        ),
    ],
  );
}

NavNode _imob(String seg, String label, IconData icon,
    {bool prefixo = false,
    InfraWorkspaceConfig infra = InfraWorkspaceConfig.imobgrowth}) {
  final rota = '${infra.basePath}/$seg';
  return NavNode(
    id: infra.key == InfraWorkspaceConfig.imobgrowth.key
        ? 'imob-$seg'
        : '${infra.key}-$seg',
    label: label,
    icon: icon,
    rota: rota,
    match: prefixo ? _prefixo(rota) : _igual(rota),
  );
}

/// Árvore completa de navegação do Triforce.
///
/// [mostrarComece] / [mostrarCheckin] controlam itens condicionais da seção
/// CENTRAL; [onCheckin] é a ação do Check-in Matinal.
List<NavSecao> triforceNavSecoes({
  bool mostrarComece = false,
  bool mostrarCheckin = false,
  VoidCallback? onCheckin,
}) {
  const ciano = Color(0xFF00E5FF);
  const roxo = Color(0xFF8B5CF6);
  const verde = Color(0xFF10B981);

  final central = NavSecao('CENTRAL', [
    NavNode(
      id: 'inicio',
      label: 'Início',
      icon: Icons.home_rounded,
      rota: '/alinhamento/inicio',
      cor: ciano,
    ),
    NavNode(
      id: 'jarvis',
      label: 'Jarvis',
      icon: Icons.auto_awesome,
      rota: '/alinhamento/mentor',
      cor: Colors.amberAccent,
    ),
    if (mostrarComece)
      NavNode(
        id: 'comece',
        label: 'Comece Aqui',
        icon: Icons.flag_rounded,
        rota: '/alinhamento/comece?ver=1',
        cor: Colors.blueAccent,
        badge: 'ONBOARDING',
        match: _igual('/alinhamento/comece'),
      ),
    NavNode(
      id: 'memoria',
      label: 'Memória',
      icon: Icons.bookmarks_rounded,
      rota: '/alinhamento/memoria',
      cor: roxo,
    ),
    if (mostrarCheckin)
      NavNode(
        id: 'checkin',
        label: 'Check-in Matinal',
        icon: Icons.wb_sunny_rounded,
        cor: Colors.amberAccent,
        badge: 'HOJE',
        acao: onCheckin,
      ),
  ]);

  final pilares = NavSecao('PILARES', [
    NavNode(
      id: 'alinhamento',
      label: 'Alinhamento',
      icon: Icons.explore_rounded,
      cor: ciano,
      rota: '/alinhamento/zona',
      filhos: [
        NavNode(
          id: 'aln-zona',
          label: 'Visão Geral',
          icon: Icons.explore_rounded,
          rota: '/alinhamento/zona',
        ),
        NavNode(
          id: 'aln-valores',
          label: 'Valores & ID',
          icon: Icons.person_rounded,
          rota: '/alinhamento/governantes',
          match: _qualquer([
            _prefixo('/alinhamento/governantes'),
            _prefixo('/alinhamento/valores'),
          ]),
        ),
        NavNode(
          id: 'aln-pilares',
          label: 'Pilares',
          icon: Icons.account_balance_rounded,
          rota: '/alinhamento/pilares',
          match: _prefixo('/alinhamento/pilares'),
        ),
        NavNode(
          id: 'aln-metas',
          label: 'Planner de Metas',
          icon: Icons.track_changes_rounded,
          rota: '/alinhamento/metas-planner',
          match: _prefixo('/alinhamento/metas-planner'),
        ),
        NavNode(
          id: 'aln-ferramentas',
          label: 'Ferramentas',
          icon: Icons.handyman_rounded,
          cor: ciano,
          filhos: [
            NavNode(
              id: 'aln-bussola',
              label: 'Bússola de Decisão',
              icon: Icons.compass_calibration_rounded,
              rota: '/alinhamento/bussola',
              match: _prefixo('/alinhamento/bussola'),
            ),
          ],
        ),
        NavNode(
          id: 'aln-banco',
          label: 'Banco de Dados',
          icon: Icons.storage_rounded,
          cor: ciano,
          filhos: [
            NavNode(
              id: 'aln-ids',
              label: 'ID Pessoal',
              icon: Icons.fingerprint_rounded,
              rota: '/alinhamento/ids',
              match: _prefixo('/alinhamento/ids'),
            ),
            NavNode(
              id: 'aln-visoes',
              label: 'Vision Board',
              icon: Icons.auto_awesome_rounded,
              rota: '/alinhamento/visoes',
              match: _prefixo('/alinhamento/visoes'),
            ),
            NavNode(
              id: 'aln-pessoas',
              label: 'True Fans',
              icon: Icons.people_alt_rounded,
              rota: '/alinhamento/pessoas',
              match: _prefixo('/alinhamento/pessoas'),
            ),
            NavNode(
              id: 'aln-capsulas',
              label: 'Cápsula do tempo',
              icon: Icons.hourglass_bottom_rounded,
              rota: '/alinhamento/capsulas',
              match: _prefixo('/alinhamento/capsulas'),
            ),
          ],
        ),
        NavNode(
          id: 'aln-odisseia',
          label: 'Odisseia',
          icon: Icons.auto_stories_rounded,
          rota: '/alinhamento/odisseia',
          match: _prefixo('/alinhamento/odisseia'),
        ),
      ],
    ),
    NavNode(
      id: 'acao',
      label: 'Ação',
      icon: Icons.sports_martial_arts_rounded,
      cor: Colors.orangeAccent,
      rota: '/alinhamento/acao',
      filhos: [
        NavNode(
          id: 'acao-geral',
          label: 'Visão Geral',
          icon: Icons.sports_martial_arts_rounded,
          rota: '/alinhamento/acao',
        ),
        NavNode(
          id: 'acao-dia',
          label: 'Dia',
          icon: Icons.wb_sunny_rounded,
          rota: '/alinhamento/dia',
          match: _prefixo('/alinhamento/dia'),
        ),
        NavNode(
          id: 'acao-tarefas',
          label: 'Tarefas',
          icon: Icons.check_circle_outline_rounded,
          rota: '/alinhamento/tarefas',
          match: _prefixo('/alinhamento/tarefas'),
        ),
      ],
    ),
    NavNode(
      id: 'planner',
      label: 'Planner',
      icon: Icons.bolt_rounded,
      rota: '/alinhamento/planner',
      cor: Colors.yellowAccent,
    ),
    NavNode(
      id: 'financeiro',
      label: 'Financeiro',
      icon: Icons.account_balance_wallet_rounded,
      cor: verde,
      rota: '/alinhamento/planner-financeiro',
      filhos: [
        NavNode(
          id: 'fin-planner',
          label: 'Planner Financeiro',
          icon: Icons.account_balance_wallet_rounded,
          rota: '/alinhamento/planner-financeiro',
        ),
        NavNode(
          id: 'fin-patrimonio',
          label: 'Patrimônio',
          icon: Icons.account_balance_rounded,
          rota: '/alinhamento/patrimonio',
        ),
      ],
    ),
    NavNode(
      id: 'revisao',
      label: 'Revisão',
      icon: Icons.autorenew_rounded,
      rota: '/alinhamento/revisao',
      cor: Colors.cyanAccent,
    ),
    NavNode(
      id: 'bem-estar',
      label: 'Bem-estar',
      icon: Icons.self_improvement_rounded,
      rota: '/alinhamento/bem-estar',
      cor: Colors.tealAccent,
      filhos: [
        NavNode(
          id: 'bem-estar-geral',
          label: 'Visão Geral',
          icon: Icons.self_improvement_rounded,
          rota: '/alinhamento/bem-estar',
          match: _igual('/alinhamento/bem-estar'),
        ),
        NavNode(
          id: 'bem-estar-rotina-vital',
          label: 'Rotina Vital',
          icon: Icons.event_repeat_rounded,
          rota: '/alinhamento/rotina-vital',
          match: _prefixo('/alinhamento/rotina-vital'),
        ),
        NavNode(
          id: 'bem-estar-habitos',
          label: 'Hábitos',
          icon: Icons.repeat_rounded,
          rota: '/alinhamento/habitos',
          match: _prefixo('/alinhamento/habitos'),
        ),
        NavNode(
          id: 'bem-estar-sono',
          label: 'Sono',
          icon: Icons.bedtime_rounded,
          rota: '/alinhamento/sono',
          match: _prefixo('/alinhamento/sono'),
        ),
        NavNode(
          id: 'bem-estar-cardapio',
          label: 'Itens & Cardápio',
          icon: Icons.restaurant_rounded,
          rota: '/alinhamento/cardapio',
          match: _prefixo('/alinhamento/cardapio'),
        ),
        NavNode(
          id: 'bem-estar-corridas',
          label: 'Corridas',
          icon: Icons.directions_run_rounded,
          rota: '/alinhamento/corridas',
          match: _prefixo('/alinhamento/corridas'),
        ),
        NavNode(
          id: 'bem-estar-gratidao',
          label: 'Diário de Gratidão',
          icon: Icons.volunteer_activism_rounded,
          rota: '/alinhamento/gratidao',
          match: _prefixo('/alinhamento/gratidao'),
        ),
      ],
    ),
    NavNode(
      id: 'cerebro',
      label: 'Segundo Cérebro',
      icon: Icons.psychology_outlined,
      rota: '/alinhamento/cerebro',
      cor: roxo,
    ),
  ]);

  const opBase = '/alinhamento/operacao';
  const infraBase = '$opBase/infra-ia/imobgrowth';

  final operacao = NavSecao('OPERAÇÃO', [
    NavNode(
      id: 'operacao',
      label: 'Operação',
      icon: Icons.forum_rounded,
      cor: const Color(0xFF22C55E),
      filhos: [
        NavNode(
          id: 'op-atendimento',
          label: 'Central de Atendimento',
          icon: Icons.forum_rounded,
          rota: '$opBase/atendimento',
          match: _qualquer([_igual('$opBase/atendimento'), _igual(opBase)]),
        ),
        NavNode(
          id: 'op-clientes',
          label: 'Clientes & Leads',
          icon: Icons.people_alt_rounded,
          rota: '$opBase/clientes',
          match: _qualquer([
            _prefixo('$opBase/clientes'),
            _prefixo('$opBase/leads'),
            _prefixo('$infraBase/clientes'),
          ]),
        ),
        NavNode(
          id: 'op-conexao',
          label: 'Canais & Conexões',
          icon: Icons.link_rounded,
          rota: '$opBase/conexao',
        ),
        NavNode(
          id: 'op-vps',
          label: 'Monitor VPS',
          icon: Icons.dns_rounded,
          rota: '$opBase/vps',
          match: _qualquer([_igual('$opBase/vps'), _igual('$opBase/monitor-vps')]),
        ),
        NavNode(
          id: 'op-api',
          label: 'Consumo de API',
          icon: Icons.query_stats_rounded,
          rota: '$opBase/consumo-api',
        ),
        NavNode(
          id: 'op-chips',
          label: 'Chips',
          icon: Icons.sim_card_rounded,
          rota: '$opBase/chips',
        ),
        NavNode(
          id: 'op-infra',
          label: 'Infraestruturas de IA',
          icon: Icons.auto_awesome_rounded,
          cor: ciano,
          filhos: [
            NavNode(
              id: 'imobgrowth',
              label: 'ImobGrowth',
              icon: Icons.real_estate_agent_rounded,
              cor: ciano,
              filhos: [
                _imob('mercado', 'Mercado', Icons.public_rounded),
                _imob('nichos', 'Nichos', Icons.hub_rounded, prefixo: true),
                _imob('dores', 'Dores', Icons.healing_rounded),
                _imob('personas', 'Persona', Icons.person_search_rounded),
                _imob('marca', 'Marca', Icons.palette_outlined),
                _imob('oferta', 'Mecanismo / Oferta', Icons.diamond_rounded),
                NavNode(
                  id: 'op-maps',
                  label: 'Extração Maps',
                  icon: Icons.travel_explore_rounded,
                  rota: '$infraBase/extracao-maps',
                ),
                _imob('prospeccao', 'Prospecção', Icons.person_search_rounded),
                NavNode(
                  id: 'imob-infra',
                  label: 'Infraestrutura',
                  icon: Icons.layers_rounded,
                  cor: const Color(0xFF0EA5E9),
                  filhos: [
                    for (final (seg, label, icon) in const [
                      ('dados', 'Dados', Icons.storage_rounded),
                      ('inteligencia', 'Inteligência', Icons.psychology_rounded),
                      ('orquestracao', 'Orquestração', Icons.account_tree_rounded),
                      ('interface', 'Interface', Icons.forum_rounded),
                      ('governanca', 'Governança', Icons.verified_user_rounded),
                    ])
                      NavNode(
                        id: 'imob-infra-$seg',
                        label: label,
                        icon: icon,
                        rota: '$infraBase/infraestrutura/$seg',
                      ),
                  ],
                ),
                _imob('kpis', 'KPIs', Icons.insights_rounded),
                _imob('clientes', 'Clientes', Icons.people_alt_rounded),
                _imob('suporte', 'Suporte', Icons.support_agent_rounded),
                _imob('modulos', 'Banco de Módulos', Icons.extension_rounded),
                _imob('precificacao', 'Precificação',
                    Icons.price_change_outlined),
                _imob('relatorios', 'Relatórios', Icons.assignment_outlined),
                _imob('tarefas', 'Tarefas', Icons.task_alt_rounded),
                _imob('versoes', 'Versões & Distribuição',
                    Icons.system_update_rounded),
                _imob('financeiro', 'Financeiro',
                    Icons.account_balance_wallet_outlined),
                _imob('logs-erros', 'Logs de Erros',
                    Icons.bug_report_outlined),
                _imob('sites', 'Sites', Icons.language_rounded),
                _imob('playbook', 'Playbook', Icons.menu_book_rounded),
              ],
            ),
            NavNode(
              id: 'growth-restaurante',
              label: 'Growth Restaurante',
              icon: Icons.restaurant_rounded,
              cor: const Color(0xFFFF6B00),
              filhos: [
                _imob('mercado', 'Mercado', Icons.public_rounded,
                    infra: InfraWorkspaceConfig.growthRestaurante),
                _imob('nichos', 'Nichos', Icons.hub_rounded,
                    prefixo: true,
                    infra: InfraWorkspaceConfig.growthRestaurante),
                _imob('dores', 'Dores', Icons.healing_rounded,
                    infra: InfraWorkspaceConfig.growthRestaurante),
                _imob('personas', 'Persona', Icons.person_search_rounded,
                    infra: InfraWorkspaceConfig.growthRestaurante),
                _imob('marca', 'Marca', Icons.palette_outlined,
                    infra: InfraWorkspaceConfig.growthRestaurante),
                _imob('oferta', 'Mecanismo / Oferta', Icons.diamond_rounded,
                    infra: InfraWorkspaceConfig.growthRestaurante),
                NavNode(
                  id: 'growth-restaurante-infra',
                  label: 'Infraestrutura',
                  icon: Icons.layers_rounded,
                  cor: const Color(0xFFFF6B00),
                  filhos: [
                    for (final (seg, label, icon) in const [
                      ('dados', 'Dados', Icons.storage_rounded),
                      ('inteligencia', 'Inteligência', Icons.psychology_rounded),
                      ('orquestracao', 'Orquestração', Icons.account_tree_rounded),
                      ('interface', 'Interface', Icons.forum_rounded),
                      ('governanca', 'Governança', Icons.verified_user_rounded),
                    ])
                      NavNode(
                        id: 'growth-restaurante-infra-$seg',
                        label: label,
                        icon: icon,
                        rota:
                            '${InfraWorkspaceConfig.growthRestaurante.basePath}/infraestrutura/$seg',
                      ),
                  ],
                ),
                _imob('modulos', 'Banco de Módulos', Icons.extension_rounded,
                    infra: InfraWorkspaceConfig.growthRestaurante),
                _imob('precificacao', 'Precificação',
                    Icons.price_change_outlined,
                    infra: InfraWorkspaceConfig.growthRestaurante),
                _imob('relatorios', 'Relatórios', Icons.assignment_outlined,
                    infra: InfraWorkspaceConfig.growthRestaurante),
                _imob('tarefas', 'Tarefas', Icons.task_alt_rounded,
                    infra: InfraWorkspaceConfig.growthRestaurante),
                _imob('financeiro', 'Financeiro',
                    Icons.account_balance_wallet_outlined,
                    infra: InfraWorkspaceConfig.growthRestaurante),
              ],
            ),
          ],
        ),
        NavNode(
          id: 'op-plataformas',
          label: 'Plataformas (SaaS)',
          icon: Icons.layers_rounded,
          cor: ciano,
          filhos: [
            _plataforma(
              slug: 'fitflow',
              label: 'FitFlow',
              icon: Icons.fitness_center_rounded,
              cor: ciano,
              ecosystem: 'fit_flow',
              fallbackAsset: 'assets/images/logo-atualizada.png',
              telas: const [
                _Tela('Usuários', Icons.people_outline_rounded, 'usuarios'),
                _Tela('Planos', Icons.workspace_premium_rounded, 'planos',
                    ['financas']),
                _Tela('Marca', Icons.brush_rounded, 'whitelabel'),
                _Tela('Versões & Distribuição', Icons.system_update_rounded,
                    'versoes'),
                _Tela('Relatórios', Icons.assessment_rounded, 'relatorios'),
                _Tela('Financeiro', Icons.account_balance_wallet_rounded,
                    'custos'),
              ],
            ),
            _plataforma(
              slug: 'sentinela',
              label: 'Sentinela GPS',
              icon: Icons.gps_fixed_rounded,
              cor: ciano,
              ecosystem: 'guardian_tracker',
              fallbackAsset: 'assets/logos/sentinelagps/sentinelagps.png',
              telas: const [
                _Tela('Usuários', Icons.people_outline_rounded, 'usuarios'),
                _Tela('Rastreadores', Icons.sensors_rounded, 'rastreadores'),
                _Tela('Veículos', Icons.directions_car_rounded, 'veiculos'),
                _Tela('Mapa em Tempo Real', Icons.map_rounded, 'mapa'),
                _Tela('Histórico', Icons.history_rounded, 'historico'),
                _Tela('Comandos', Icons.terminal_rounded, 'comandos'),
                _Tela('Planos', Icons.workspace_premium_rounded, 'planos',
                    ['financas']),
                _Tela('Marca', Icons.brush_rounded, 'marca'),
                _Tela('Versões & Distribuição', Icons.system_update_rounded,
                    'versoes'),
                _Tela('Relatórios', Icons.assessment_rounded, 'relatorios'),
                _Tela('Financeiro', Icons.account_balance_wallet_rounded,
                    'custos'),
              ],
            ),
            _plataforma(
              slug: 'agenda',
              label: 'Agenda OS',
              icon: Icons.calendar_month_rounded,
              cor: roxo,
              ecosystem: 'barber_flow',
              fallbackAsset: 'assets/logos/agendaos/logo-agendaos.png',
              telas: const [
                _Tela('Usuários', Icons.people_outline_rounded, 'usuarios'),
                _Tela('Biblioteca de Imagens', Icons.image_search_rounded,
                    'biblioteca-imagens'),
                _Tela('Preço, Margem e Finanças', Icons.attach_money_rounded,
                    'financas'),
                _Tela('Simulador de Contrato', Icons.calculate_rounded,
                    'simulador-contrato'),
                _Tela('Tarefas', Icons.task_alt_rounded, 'tarefas'),
                _Tela('Ambiente de Teste', Icons.science_rounded,
                    'ambiente-teste'),
                _Tela('Branding White Label', Icons.palette_rounded,
                    'whitelabel'),
                _Tela('Personalizar Marca', Icons.brush_rounded,
                    'personalizar-marca'),
              ],
            ),
            _plataforma(
              slug: 'grillflow',
              label: 'GrillFlow',
              icon: Icons.restaurant_rounded,
              cor: const Color(0xFFFF6B00),
              ecosystem: 'grill_flow',
              telas: const [
                _Tela('Usuários', Icons.people_outline_rounded, 'usuarios'),
                _Tela('Preço, Margem e Finanças', Icons.attach_money_rounded,
                    'financas'),
                _Tela('Simulador de Contrato', Icons.calculate_rounded,
                    'simulador-contrato'),
                _Tela('Ambiente de Teste', Icons.science_rounded,
                    'ambiente-teste'),
                _Tela('Branding White Label', Icons.palette_rounded,
                    'whitelabel'),
              ],
            ),
            _plataforma(
              slug: 'autoflow',
              label: 'AutoFlow',
              icon: Icons.directions_car_filled_rounded,
              cor: verde,
              ecosystem: 'auto_flow',
              telas: const [
                _Tela('Usuários', Icons.people_outline_rounded, 'usuarios'),
                _Tela('Planos', Icons.workspace_premium_outlined, 'planos'),
                _Tela('Marca', Icons.palette_outlined, 'marca'),
                _Tela('Versões & Distribuição', Icons.system_update_rounded,
                    'versoes'),
                _Tela('Relatórios', Icons.analytics_outlined, 'relatorios'),
                _Tela('Financeiro', Icons.account_balance_wallet_outlined,
                    'financeiro'),
              ],
            ),
            _plataforma(
              slug: 'triforce',
              label: 'Triforce',
              icon: Icons.auto_awesome_rounded,
              cor: const Color(0xFFA855F7),
              ecosystem: 'alinhamento',
              fallbackAsset: 'assets/icons/trident.png',
              telas: const [
                _Tela('Usuários', Icons.people_outline_rounded, 'usuarios'),
                _Tela('Planos', Icons.workspace_premium_rounded, 'planos'),
                _Tela('Logs de Erros', Icons.bug_report_outlined,
                    'logs-erros'),
                _Tela('Instalações do App', Icons.install_mobile_outlined,
                    'instalacoes'),
                _Tela('Marca', Icons.brush_rounded, 'marca'),
                _Tela('Versões & Distribuição', Icons.system_update_rounded,
                    'versoes'),
                _Tela('Relatórios', Icons.analytics_outlined, 'relatorios'),
                _Tela('Financeiro', Icons.account_balance_wallet_outlined,
                    'financeiro'),
              ],
            ),
            _plataforma(
              slug: 'bioflow',
              label: 'BioFlow',
              icon: Icons.nfc_rounded,
              cor: roxo,
              ecosystem: 'bioflow',
              telas: const [
                _Tela('BioSites', Icons.web_rounded, 'biosites'),
                _Tela('Plaquinhas NFC', Icons.nfc_rounded, 'plaquinhas'),
                _Tela('Análises', Icons.insights_rounded, 'analises'),
                _Tela('Usuários', Icons.people_outline_rounded, 'usuarios'),
                _Tela('Planos', Icons.workspace_premium_rounded, 'planos'),
                _Tela('Marca', Icons.palette_outlined, 'marca'),
                _Tela('Versões & Distribuição', Icons.system_update_rounded,
                    'versoes'),
                _Tela('Relatórios', Icons.analytics_outlined, 'relatorios'),
                _Tela('Financeiro', Icons.account_balance_wallet_outlined,
                    'financeiro'),
              ],
            ),
            NavNode(
              id: 'plat-logs',
              label: 'Logs de Erros',
              icon: Icons.bug_report_outlined,
              rota: '$opBase/plataformas/logs-erros',
              match: _contem('/plataformas/logs-erros'),
            ),
            NavNode(
              id: 'plat-sites',
              label: 'Gerenciamento de Sites',
              icon: Icons.language_rounded,
              rota: '$opBase/plataformas/sites',
              match: _contem('/plataformas/sites'),
            ),
          ],
        ),
      ],
    ),
    NavNode(
      id: 'op-empresa',
      label: 'Empresa',
      icon: Icons.business_rounded,
      cor: ciano,
      filhos: [
        NavNode(
          id: 'op-cultura',
          label: 'Cultura & Propósito',
          icon: Icons.favorite_rounded,
          rota: '$opBase/empresa/cultura',
        ),
      ],
    ),
  ]);

  const areasInfraIa = [
    (label: 'Dashboard', icon: Icons.dashboard_rounded, aba: 9),
    (label: 'Mercados', icon: Icons.public, aba: 8),
    (label: 'Infraestruturas', icon: Icons.hub_rounded, aba: 0),
    (label: 'Sistemas Integrados', icon: Icons.account_tree_rounded, aba: 6),
    (label: 'Agentes de IA', icon: Icons.psychology_rounded, aba: 3),
    (label: 'Mapas Estratégicos', icon: Icons.map_rounded, aba: 4),
  ];

  final telasMarketing = [
    NavNode(
      id: 'mkt-conteudos',
      label: 'Conteúdos',
      icon: Icons.post_add_rounded,
      rota: '$_rotaBusiness?aba=16',
      match: _abaIgual(16),
    ),
    NavNode(
      id: 'mkt-imagens',
      label: 'Imagens de Marketing',
      icon: Icons.photo_library_rounded,
      rota: '$_rotaBusiness/imagens-marketing',
    ),
    NavNode(
      id: 'mkt-links',
      label: 'Links',
      icon: Icons.link_rounded,
      rota: '$_rotaBusiness/links',
    ),
  ];

  final negocio = NavSecao('NEGÓCIO', [
    NavNode(
      id: 'infra-ia',
      label: 'INFRA IA (Gestão)',
      icon: Icons.smart_toy_rounded,
      cor: const Color(0xFFA78BFA),
      rota: '$_rotaBusiness?aba=9',
      badge: '${areasInfraIa.length}',
      match: _qualquer([
        _igual('$_rotaBusiness/precificacao'),
        _igual('$_rotaBusiness/relatorios'),
      ]),
      filhos: [
        for (final a in areasInfraIa)
          NavNode(
            id: 'infra-ia-${a.aba}',
            label: a.label,
            icon: a.icon,
            rota: '$_rotaBusiness?aba=${a.aba}',
            match: _abaIgual(a.aba),
          ),
      ],
    ),
    NavNode(
      id: 'marketing',
      label: 'Marketing',
      icon: Icons.campaign_rounded,
      cor: const Color(0xFFEC4899),
      rota: '$_rotaBusiness?aba=16',
      badge: '${telasMarketing.length}',
      filhos: telasMarketing,
    ),
    NavNode(
      id: 'biz-financeiro',
      label: 'Financeiro Operação',
      icon: Icons.account_balance_wallet_rounded,
      cor: verde,
      rota: '$_rotaBusiness?aba=13&sub=0',
      badge: '${kBizFinanceiroSubItems.length + 2}',
      match: (u) => _aba(u) == 2,
      filhos: [
        for (final s in kBizFinanceiroSubItems)
          NavNode(
            id: 'biz-fin-${s.sub}',
            label: s.label,
            icon: s.icon,
            rota: '$_rotaBusiness?aba=13&sub=${s.sub}',
            match: (u) => _aba(u) == 13 && _sub(u) == s.sub,
          ),
        NavNode(
          id: 'op-dominios',
          label: 'Domínios',
          icon: Icons.language_rounded,
          rota: '$opBase/dominios',
        ),
        NavNode(
          id: 'biz-fin-fga',
          label: 'Financeiro FGA',
          icon: Icons.account_balance_wallet_outlined,
          rota: '$opBase/plataformas/sentinela/financeiro',
          match: _contem('/sentinela/financeiro'),
        ),
      ],
    ),
    NavNode(
      id: 'consultoria',
      label: 'Consultoria',
      icon: Icons.person_search_rounded,
      rota: '/alinhamento/consultoria',
      cor: Colors.amberAccent,
    ),
  ]);

  return [central, pilares, operacao, negocio];
}

/// Item fixo no rodapé do drawer.
NavNode triforceNavConfiguracoes() => NavNode(
      id: 'config',
      label: 'Configurações',
      icon: Icons.settings_outlined,
      rota: '/alinhamento/config',
      cor: Colors.white70,
    );
