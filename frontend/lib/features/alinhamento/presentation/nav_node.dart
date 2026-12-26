import 'package:flutter/material.dart';
import 'business_financeiro_screen.dart' show kBizFinanceiroSubItems;
import 'infra_workspace_config.dart';
import '../data/bu_odisseia_io.dart' show kOdisseiaAlvos;
import '../data/imob_database.dart';
import '../data/infra_products.dart';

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

  /// Em itens "Nome da infra + App": parte fixa do rótulo; o nome vem de Marca (Brand Studio).
  final String? sufixo;

  /// Rota do módulo na zona de alinhamento: mostra a barra de saúde do item.
  final String? saudeRota;
  final String? saudeAlt;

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
    this.sufixo,
    this.saudeRota,
    this.saudeAlt,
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
  String? sufixo,
}) {
  return NavNode(
    id: 'plat-$slug',
    label: label,
    icon: icon,
    cor: cor,
    ecosystem: ecosystem,
    fallbackAsset: fallbackAsset,
    sufixo: sufixo,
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

/// Telas que o menu agrupa dentro de "Planejamento", nesta ordem.
const _kTelasPlanejamento = <InfraScreen>[
  InfraScreen.odisseia,
  InfraScreen.estrategia,
  InfraScreen.funilVendas,
  InfraScreen.mapaMental,
  InfraScreen.relatorios,
  InfraScreen.tarefas,
];

/// Financeiro da infra: Visão geral (margem), Custos, Investimentos e Estoque (as 3 abas da
/// tela de custos), mais a [precificacao] quando a infra tem essa tela.
NavNode _infraFinanceiro(InfraWorkspaceConfig infra, {NavNode? precificacao}) {
  final imob = infra.key == InfraWorkspaceConfig.imobgrowth.key;
  final prefixo = imob ? 'imob' : infra.key;
  final base = '${infra.basePath}/financeiro';
  return NavNode(
    id: '$prefixo-financeiro-grupo',
    label: 'Financeiro',
    icon: Icons.account_balance_wallet_outlined,
    filhos: [
      NavNode(
        id: '$prefixo-financeiro-visao-geral',
        label: 'Visão geral',
        icon: Icons.dashboard_rounded,
        rota: '$base/visao-geral',
      ),
      NavNode(id: '$prefixo-financeiro', label: 'Custos', icon: Icons.repeat_rounded, rota: base),
      NavNode(
        id: '$prefixo-financeiro-investimentos',
        label: 'Investimentos',
        icon: Icons.shopping_bag_rounded,
        rota: '$base/investimentos',
      ),
      NavNode(
        id: '$prefixo-financeiro-estoque',
        label: 'Estoque',
        icon: Icons.inventory_2_rounded,
        rota: '$base/estoque',
      ),
      if (precificacao != null) precificacao,
    ],
  );
}

/// Nó de uma infra gerada por [InfraWorkspaceConfig.screens]: mesmas telas das rotas e do menu lateral.
NavNode _infraNode(
  InfraWorkspaceConfig cfg,
  List<InfraProductCategory> categorias,
  String? nomeMarca,
) {
  NavNode grupoProdutos(NavNode base) => _produtosDoMapa(cfg, base, categorias, nomeMarca);

  NavNode screen(InfraScreen s) {
    if (s == InfraScreen.aplicacoes) {
      return grupoProdutos(NavNode(
        id: '${cfg.key}-aplicacoes',
        label: s.label,
        icon: s.icon,
        cor: cfg.accent,
        filhos: [
          for (final (seg, label, icon) in kInfraApplications)
            NavNode(
              id: '${cfg.key}-app-$seg',
              label: infraApplicationLabel(cfg.label, label),
              icon: icon,
              rota: '${cfg.basePath}/aplicacoes/$seg',
              ecosystem: cfg.brandEcosystem,
              sufixo: label,
            ),
        ],
      ));
    }
    if (s == InfraScreen.usuarios) {
      final prefixo = cfg.key == InfraWorkspaceConfig.imobgrowth.key ? 'imob' : cfg.key;
      return NavNode(
        id: '$prefixo-operacao-grupo',
        label: 'Operação',
        icon: Icons.support_agent_rounded,
        cor: cfg.accent,
        filhos: [_imob(s.seg, s.label, s.icon, infra: cfg)],
      );
    }
    if (s == InfraScreen.financeiro) {
      return _infraFinanceiro(
        cfg,
        precificacao: cfg.screens.contains(InfraScreen.precificacao) ? screen(InfraScreen.precificacao) : null,
      );
    }
    if (s == InfraScreen.mapeamento) {
      return NavNode(
        id: '${cfg.key}-mapeamento-grupo',
        label: s.label,
        icon: s.icon,
        cor: cfg.accent,
        rota: cfg.screenPath(s),
        filhos: [
          _imob(s.seg, 'Visão geral', Icons.dashboard_rounded, infra: cfg),
          for (final m in kInfraMappingScreens)
            if (cfg.screens.contains(m)) screen(m),
        ],
      );
    }
    if (s == InfraScreen.posicionamento) {
      return NavNode(
        id: '${cfg.key}-posicionamento-grupo',
        label: s.label,
        icon: s.icon,
        cor: cfg.accent,
        rota: cfg.screenPath(s),
        filhos: [
          _imob(s.seg, 'Visão geral', Icons.dashboard_rounded, infra: cfg),
          for (final p in kInfraPositioningScreens)
            if (cfg.screens.contains(p)) screen(p),
        ],
      );
    }
    if (s == InfraScreen.odisseia) {
      return NavNode(
        id: '${cfg.key}-odisseia',
        label: s.label,
        icon: s.icon,
        cor: cfg.accent,
        filhos: [
          NavNode(
            id: '${cfg.key}-odisseia-geral',
            label: 'Geral',
            icon: Icons.public_rounded,
            rota: '${cfg.basePath}/odisseia',
            match: _igual('${cfg.basePath}/odisseia'),
          ),
          for (final (seg, nome) in cfg.odisseiaProducts)
            NavNode(
              id: '${cfg.key}-odisseia-$seg',
              label: '${cfg.label} $nome',
              icon: Icons.layers_outlined,
              rota: '${cfg.basePath}/odisseia/$seg',
            ),
        ],
      );
    }
    if (s == InfraScreen.estrategia) {
      final base = cfg.screenPath(s);
      return NavNode(
        id: '${cfg.key}-estrategia',
        label: s.label,
        icon: s.icon,
        cor: cfg.accent,
        filhos: [
          NavNode(
            id: '${cfg.key}-estrategia-geral',
            label: 'Visão geral',
            icon: Icons.dashboard_rounded,
            rota: base,
            match: _igual(base),
          ),
          for (final (tipo, rotulo) in kOdisseiaAlvos)
            NavNode(
              id: '${cfg.key}-estrategia-$tipo',
              label: rotulo,
              icon: switch (tipo) {
                'objetivos' => Icons.outlined_flag_rounded,
                'metas' => Icons.track_changes_rounded,
                _ => Icons.rocket_launch_rounded,
              },
              rota: '$base/$tipo',
            ),
        ],
      );
    }
    if (s != InfraScreen.infraestrutura) {
      return _imob(s.seg, cfg.screenLabel(s), s.icon, prefixo: s.prefix, infra: cfg);
    }
    return NavNode(
      id: '${cfg.key}-infra',
      label: s.label,
      icon: s.icon,
      cor: cfg.accent,
      filhos: [
        NavNode(
          id: '${cfg.key}-infra-conexoes',
          label: 'Mapa de Conexões',
          icon: Icons.schema_rounded,
          rota: '${cfg.basePath}/infraestrutura/conexoes',
        ),
        for (final (seg, label, icon) in kInfraLayers)
          NavNode(id: '${cfg.key}-infra-$seg',label: label, icon: icon, rota: '${cfg.basePath}/infraestrutura/$seg'),
        if (cfg.hasGrillApp)
          NavNode(
            id: '${cfg.key}-infra-recursos',
            label: 'Recursos',
            icon: Icons.inventory_2_rounded,
            cor: cfg.accent,
            filhos: [
              for (final (seg, label, icon) in kInfraResources)
                NavNode(
                  id: '${cfg.key}-infra-recursos-$seg',
                  label: label,
                  icon: icon,
                  rota: '${cfg.basePath}/infraestrutura/recursos/$seg',
                ),
            ],
          ),
        if (cfg.screens.contains(InfraScreen.modulos)) screen(InfraScreen.modulos),
      ],
    );
  }

  // Telas que entram no menu por um grupo, não soltas.
  final agrupadas = <InfraScreen>{
    // A IA da infra é o copilot flutuante, não um item de menu.
    InfraScreen.jarvis,
    ..._kTelasPlanejamento,
    if (cfg.screens.contains(InfraScreen.mapeamento)) ...kInfraMappingScreens,
    if (cfg.screens.contains(InfraScreen.posicionamento)) ...kInfraPositioningScreens,
    if (cfg.screens.contains(InfraScreen.infraestrutura)) InfraScreen.modulos,
    if (cfg.screens.contains(InfraScreen.financeiro)) InfraScreen.precificacao,
  };

  final planejamento = NavNode(
    id: '${cfg.key}-planejamento',
    label: 'Planejamento',
    icon: Icons.event_note_rounded,
    cor: cfg.accent,
    filhos: [
      for (final s in _kTelasPlanejamento)
        if (cfg.screens.contains(s)) screen(s),
      if (cfg.hasImobApp) _imobExtracaoMaps(),
    ],
  );

  return NavNode(
    id: cfg.key,
    label: cfg.label,
    icon: cfg.icon,
    cor: cfg.accent,
    ecosystem: cfg.brandEcosystem,
    filhos: [
      for (final s in cfg.screens.where((s) => !agrupadas.contains(s))) ...[
        screen(s),
        if (s == InfraScreen.infraestrutura && cfg.hasImobApp) _imobBancoDados(cfg),
        // Planejamento entra logo depois da Visão geral.
        if (s == InfraScreen.visaoGeral) planejamento,
      ],
      if (cfg.platformSlug != null) grupoProdutos(_platformAplicacoes(cfg)),
      if (cfg.hasImobApp) grupoProdutos(_imobAplicacoes(cfg)),
    ],
  );
}

/// Google Maps: prospecção de leads por extração no Maps (só ImobGrowth).
NavNode _imobExtracaoMaps() => NavNode(
      id: 'op-maps',
      label: 'Google Maps',
      icon: Icons.travel_explore_rounded,
      rota: '${InfraWorkspaceConfig.imobgrowth.basePath}/extracao-maps',
    );

/// Banco de dados do ImobGrowth: um item por tabela.
NavNode _imobBancoDados(InfraWorkspaceConfig cfg) => NavNode(
      id: 'imob-banco',
      label: 'Banco de dados',
      icon: Icons.storage_rounded,
      cor: cfg.accent,
      filhos: [
        for (final (seg, label, icon) in kImobDbTables)
          NavNode(id: 'imob-banco-$seg', label: label, icon: icon, rota: '${cfg.basePath}/banco-de-dados/$seg'),
      ],
    );

/// Produtos do ImobGrowth: o app do corretor e os sites (no lugar do PDV/App do GrillFlow).
NavNode _imobAplicacoes(InfraWorkspaceConfig cfg) => NavNode(
      id: 'imob-apps',
      label: 'Produtos',
      icon: Icons.apps_rounded,
      filhos: [
        NavNode(
          id: 'imob-app',
          label: '${cfg.label} App',
          icon: Icons.phone_iphone_rounded,
          rota: '${cfg.basePath}/app',
          match: _qualquer([
            _prefixo('${cfg.basePath}/app'),
            _igual('${cfg.basePath}/logs-erros'),
          ]),
        ),
        _imob('sites', '${cfg.label} Sites', Icons.language_rounded, infra: cfg),
      ],
    );

/// Telas de cada app que uma infra pode apontar em [InfraWorkspaceConfig.platformSlug].
const _kTelasDoApp = <String, List<_Tela>>{
  'fitflow': [
    _Tela('Usuários', Icons.people_outline_rounded, 'usuarios'),
    _Tela('Planos', Icons.workspace_premium_rounded, 'planos', ['financas']),
    _Tela('Marca', Icons.brush_rounded, 'whitelabel'),
    _Tela('Versões & Distribuição', Icons.system_update_rounded, 'versoes'),
    _Tela('Relatórios', Icons.assessment_rounded, 'relatorios'),
    _Tela('Financeiro', Icons.account_balance_wallet_rounded, 'custos', ['financeiro']),
  ],
  'autoflow': [
    _Tela('Usuários', Icons.people_outline_rounded, 'usuarios'),
    _Tela('Planos', Icons.workspace_premium_outlined, 'planos'),
    _Tela('Marca', Icons.palette_outlined, 'marca'),
    _Tela('Versões & Distribuição', Icons.system_update_rounded,
        'versoes'),
    _Tela('Relatórios', Icons.analytics_outlined, 'relatorios'),
    _Tela('Financeiro', Icons.account_balance_wallet_outlined,
        'financeiro'),
  ],
};

/// Produtos de uma infra cujo app é uma plataforma (FightGrowth → FitFlow).
/// As rotas seguem em `/plataformas/<slug>/...`.
NavNode _platformAplicacoes(InfraWorkspaceConfig cfg) => NavNode(
      id: '${cfg.key}-aplicacoes',
      label: 'Produtos',
      icon: Icons.apps_rounded,
      cor: cfg.accent,
      filhos: [
        _plataforma(
          slug: cfg.platformSlug!,
          label: infraApplicationLabel(cfg.label, 'App'),
          sufixo: 'App',
          icon: Icons.smartphone_rounded,
          cor: cfg.accent,
          ecosystem: cfg.brandEcosystem,
          telas: _kTelasDoApp[cfg.platformSlug] ?? const [],
        ),
      ],
    );

/// Minúsculas, sem acentos e sem o "s" final, para comparar nomes de produto.
String _semAcento(String s) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüç';
  const para = 'aaaaaeeeeiiiiooooouuuuc';
  var r = s.toLowerCase().trim().replaceAll(RegExp(r'\s+'), ' ');
  for (var i = 0; i < de.length; i++) {
    r = r.replaceAll(de[i], para[i]);
  }
  return r.endsWith('s') ? r.substring(0, r.length - 1) : r;
}

/// Quantas letras separam dois textos (Levenshtein).
int _distancia(String a, String b) {
  var anterior = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final atual = List<int>.filled(b.length + 1, i);
    for (var j = 1; j <= b.length; j++) {
      final troca = anterior[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1);
      final menor = anterior[j] < atual[j - 1] ? anterior[j] : atual[j - 1];
      atual[j] = troca < menor + 1 ? troca : menor + 1;
    }
    anterior = atual;
  }
  return anterior[b.length];
}

/// O nome escrito no mapa aponta para a tela pronta [real]? A última palavra (App, Sites, PDV) tem
/// de bater; o nome da infra antes dela aceita até 2 letras erradas ("Imobgrowht App").
bool _mesmoProduto(String noMapa, NavNode real, List<String> nomesInfra) {
  final partes = _semAcento(noMapa).split(' ');
  if (partes.last != _semAcento(real.label.split(' ').last)) return false;
  final prefixo = partes.sublist(0, partes.length - 1).join(' ');
  if (prefixo.isEmpty) return true;
  return nomesInfra.any((n) => _distancia(prefixo, _semAcento(n)) <= 2);
}

/// Grupo "Produtos" espelhando o mapa mental (categoria → produto). Produto com tela pronta usa o
/// nó de [base]; os demais abrem o aviso "em desenvolvimento". Telas prontas fora do mapa ficam no
/// fim, para não perderem o acesso.
NavNode _produtosDoMapa(
  InfraWorkspaceConfig cfg,
  NavNode base,
  List<InfraProductCategory> categorias,
  String? nomeMarca,
) {
  if (categorias.isEmpty) return base;
  final reais = [...base.filhos];
  final nomesInfra = [cfg.label, if (nomeMarca != null && nomeMarca.isNotEmpty) nomeMarca];

  NavNode produto(String id, String nome) {
    for (final real in reais) {
      if (_mesmoProduto(nome, real, nomesInfra)) {
        reais.remove(real);
        return real;
      }
    }
    return NavNode(
      id: '${cfg.key}-produto-$id',
      label: nome,
      icon: Icons.construction_rounded,
      rota: '${cfg.basePath}/produtos/${Uri.encodeComponent(id)}',
    );
  }

  final itens = [
    for (final c in categorias)
      c.products.isEmpty
          ? produto(c.id, c.name)
          : NavNode(
              id: '${cfg.key}-categoria-${c.id}',
              label: c.name,
              icon: Icons.folder_outlined,
              filhos: [for (final p in c.products) produto(p.id, p.name)],
            ),
  ];
  return NavNode(
    id: base.id,
    label: base.label,
    icon: base.icon,
    cor: cfg.accent,
    filhos: [...itens, ...reais],
  );
}

/// Árvore completa de navegação do Triforce.
///
/// [mostrarComece] / [mostrarCheckin] controlam itens condicionais da seção
/// CENTRAL; [onCheckin] é a ação do Check-in Matinal. [incluirOcultas] traz também as infras com
/// `oculta` (testes da árvore).
List<NavSecao> triforceNavSecoes({
  bool mostrarComece = false,
  bool mostrarCheckin = false,
  VoidCallback? onCheckin,
  Map<String, List<InfraProductCategory>> produtos = const {},
  Map<String, String> nomesMarca = const {},
  bool incluirOcultas = false,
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
      cor: const Color(0xFFA78BFA),
      rota: '/alinhamento/zona',
      filhos: [
        NavNode(
          id: 'aln-zona',
          label: 'Visão Geral',
          icon: Icons.explore_rounded,
          rota: '/alinhamento/zona',
          match: _igual('/alinhamento/zona'),
        ),
        NavNode(
          id: 'aln-valores',
          label: 'Valores & ID',
          icon: Icons.person_rounded,
          rota: '/alinhamento/governantes',
          match: _qualquer([_prefixo('/alinhamento/governantes'), _prefixo('/alinhamento/valores')]),
          saudeRota: '/alinhamento/ids',
        ),
        NavNode(
          id: 'aln-pilares',
          label: 'Pilares',
          icon: Icons.account_balance_rounded,
          rota: '/alinhamento/pilares',
          match: _prefixo('/alinhamento/pilares'),
          saudeRota: '/alinhamento/pilares',
        ),
        NavNode(
          id: 'aln-metas',
          label: 'Planner de Metas',
          icon: Icons.track_changes_rounded,
          rota: '/alinhamento/metas-planner',
          match: _prefixo('/alinhamento/metas-planner'),
          saudeRota: '/alinhamento/metas',
          saudeAlt: '/alinhamento/metas-planner',
        ),
        NavNode(
          id: 'aln-odisseia',
          label: 'Odisseia',
          icon: Icons.auto_stories_rounded,
          rota: '/alinhamento/odisseia',
          match: _prefixo('/alinhamento/odisseia'),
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
          saudeRota: '/alinhamento/ids',
        ),
        NavNode(
          id: 'aln-visoes',
          label: 'Vision Board',
          icon: Icons.auto_awesome_rounded,
          rota: '/alinhamento/visoes',
          match: _prefixo('/alinhamento/visoes'),
          saudeRota: '/alinhamento/visoes',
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
          match: _igual('/alinhamento/acao'),
        ),
        NavNode(
          id: 'acao-tarefas',
          label: 'Tarefas',
          icon: Icons.check_circle_outline_rounded,
          rota: '/alinhamento/tarefas',
          match: _prefixo('/alinhamento/tarefas'),
          saudeRota: '/alinhamento/calendario',
        ),
        NavNode(
          id: 'acao-habitos',
          label: 'Hábitos',
          icon: Icons.repeat_rounded,
          rota: '/alinhamento/habitos',
          match: _prefixo('/alinhamento/habitos'),
          saudeRota: '/alinhamento/habitos',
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
          match: _igual('/alinhamento/planner-financeiro'),
          saudeRota: '/alinhamento/planner-financeiro',
        ),
        NavNode(
          id: 'fin-entradas',
          label: 'Entradas',
          icon: Icons.south_west_rounded,
          rota: '/alinhamento/entradas',
          match: _igual('/alinhamento/entradas'),
        ),
        NavNode(
          id: 'fin-saidas',
          label: 'Contas e Saídas',
          icon: Icons.north_east_rounded,
          rota: '/alinhamento/saidas',
          match: _igual('/alinhamento/saidas'),
        ),
        NavNode(
          id: 'fin-contas',
          label: 'Contas',
          icon: Icons.credit_card_rounded,
          rota: '/alinhamento/contas',
          match: _igual('/alinhamento/contas'),
        ),
        NavNode(
          id: 'fin-areas',
          label: 'Áreas e Categorias',
          icon: Icons.folder_special_rounded,
          rota: '/alinhamento/areas-categorias',
          match: _igual('/alinhamento/areas-categorias'),
        ),
        NavNode(
          id: 'fin-emprestimos',
          label: 'Empréstimos',
          icon: Icons.handshake_rounded,
          rota: '/alinhamento/emprestimos',
          match: _igual('/alinhamento/emprestimos'),
        ),
        NavNode(
          id: 'fin-planejamento',
          label: 'Planejamento',
          icon: Icons.flag_rounded,
          rota: '/alinhamento/planejamento',
          match: _igual('/alinhamento/planejamento'),
        ),
        NavNode(
          id: 'fin-patrimonio',
          label: 'Patrimônio',
          icon: Icons.account_balance_rounded,
          rota: '/alinhamento/patrimonio',
          match: _igual('/alinhamento/patrimonio'),
        ),
        NavNode(
          id: 'fin-investimentos',
          label: 'Investimentos',
          icon: Icons.trending_up_rounded,
          rota: '/alinhamento/investimentos',
          match: _igual('/alinhamento/investimentos'),
        ),
        NavNode(
          id: 'fin-rendimentos',
          label: 'Rendimentos Ativos',
          icon: Icons.rocket_launch_rounded,
          rota: '/alinhamento/rendimentos-ativos',
          match: _igual('/alinhamento/rendimentos-ativos'),
        ),
        NavNode(
          id: 'fin-relatorios',
          label: 'Relatórios',
          icon: Icons.assessment_rounded,
          rota: '/alinhamento/relatorios',
          match: _igual('/alinhamento/relatorios'),
        ),
      ],
    ),
    NavNode(
      id: 'revisao',
      label: 'Revisão',
      icon: Icons.autorenew_rounded,
      cor: const Color(0xFFA78BFA),
      rota: '/alinhamento/revisao',
      filhos: [
        NavNode(
          id: 'rev-geral',
          label: 'Visão Geral',
          icon: Icons.hourglass_bottom_rounded,
          rota: '/alinhamento/revisao',
          match: _igual('/alinhamento/revisao'),
        ),
        NavNode(
          id: 'rev-dia',
          label: 'Dia',
          icon: Icons.today_rounded,
          rota: '/alinhamento/dias',
          match: _prefixo('/alinhamento/dias'),
        ),
        NavNode(
          id: 'rev-semana',
          label: 'Semana',
          icon: Icons.date_range_rounded,
          rota: '/alinhamento/semanas',
          match: _prefixo('/alinhamento/semanas'),
        ),
        NavNode(
          id: 'rev-mes',
          label: 'Mês',
          icon: Icons.calendar_month_rounded,
          rota: '/alinhamento/meses',
          match: _prefixo('/alinhamento/meses'),
        ),
        NavNode(
          id: 'rev-trimestre',
          label: 'Trimestre',
          icon: Icons.track_changes_rounded,
          rota: '/alinhamento/trimestre/revisao',
          match: _prefixo('/alinhamento/trimestre'),
        ),
        NavNode(
          id: 'rev-ano',
          label: 'Ano',
          icon: Icons.explore_rounded,
          rota: '/alinhamento/anos/${DateTime.now().year}',
          match: _prefixo('/alinhamento/anos'),
        ),
      ],
    ),
    NavNode(
      id: 'bem-estar',
      label: 'Bem-estar',
      icon: Icons.self_improvement_rounded,
      cor: Colors.tealAccent,
      rota: '/alinhamento/bem-estar',
      filhos: [
        NavNode(
          id: 'bem-estar-geral',
          label: 'Visão Geral',
          icon: Icons.self_improvement_rounded,
          rota: '/alinhamento/bem-estar',
          match: _igual('/alinhamento/bem-estar'),
        ),
        NavNode(
          id: 'bem-estar-sono',
          label: 'Sono',
          icon: Icons.bedtime_rounded,
          rota: '/alinhamento/sono',
          match: _prefixo('/alinhamento/sono'),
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
      badge: 'CHAT & CRM',
      rota: '$opBase/atendimento',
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
          label: 'Clientes',
          icon: Icons.people_alt_rounded,
          rota: '$opBase/clientes',
          match: _qualquer([
            _prefixo('$opBase/clientes'),
            _prefixo('$infraBase/clientes'),
            _prefixo('$opBase/infra-ia/growth-restaurante/clientes'),
          ]),
        ),
        NavNode(
          id: 'op-leads',
          label: 'Leads & Diagnósticos',
          icon: Icons.person_pin_circle_rounded,
          rota: '$opBase/leads',
          match: _qualquer([
            _prefixo('$opBase/leads'),
            (u) => u.path == _rotaBusiness && u.queryParameters['aba'] == '12',
          ]),
        ),
        NavNode(
          id: 'op-conexao',
          label: 'Canais & Conexões',
          icon: Icons.link_rounded,
          rota: '$opBase/conexao',
        ),
        NavNode(
          id: 'operacao-dominios',
          label: 'Domínios',
          icon: Icons.language_rounded,
          rota: '$opBase/dominios',
          match: _prefixo('$opBase/dominios'),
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
          match: _prefixo('$opBase/chips'),
        ),
      ],
    ),
    // Plataformas e Infraestruturas de IA são grupos de topo (irmãos de Operação).
    NavNode(
          id: 'op-infra',
          label: 'Infraestruturas de IA',
          icon: Icons.auto_awesome_rounded,
          cor: ciano,
          badge: 'IA',
          filhos: [
            for (final c in InfraWorkspaceConfig.generated)
              if (incluirOcultas || !c.oculta)
                _infraNode(c, produtos[c.key] ?? const [], nomesMarca[c.brandEcosystem]),
          ],
        ),
        NavNode(
          id: 'op-plataformas',
          label: 'Plataformas',
          icon: Icons.layers_rounded,
          cor: ciano,
          badge: 'SAAS',
          filhos: [
            _plataforma(
              slug: 'sentinela',
              label: 'Sentinela GPS',
              icon: Icons.gps_fixed_rounded,
              cor: ciano,
              ecosystem: 'guardian_tracker',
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
            NavNode(
              id: 'plat-conectaplay',
              label: 'ConectaPlay',
              icon: Icons.play_circle_filled_rounded,
              cor: const Color(0xFFEC4899),
              ecosystem: 'conecta_play',
              match: _qualquer([_contem('/conectaplay'), _prefixo('/alinhamento/business/iptv')]),
              filhos: [
                NavNode(
                  id: 'plat-conectaplay-clientes',
                  label: 'Clientes',
                  icon: Icons.people_alt_rounded,
                  rota: '/alinhamento/business/iptv/clientes',
                  match: _qualquer([_igual('/alinhamento/business/iptv'), _igual('/alinhamento/business/iptv/clientes')]),
                ),
                NavNode(
                  id: 'plat-conectaplay-paineis',
                  label: 'Painéis',
                  icon: Icons.dns_rounded,
                  rota: '/alinhamento/business/iptv/paineis',
                ),
                for (final (seg, label, icon) in const [
                  ('usuarios', 'Usuários', Icons.people_outline_rounded),
                  ('financas', 'Preço, Margem e Finanças', Icons.attach_money_rounded),
                  ('simulador-contrato', 'Simulador de Contrato', Icons.calculate_rounded),
                  ('ambiente-teste', 'Ambiente de Teste', Icons.science_rounded),
                  ('logs-erros', 'Logs de Erros', Icons.bug_report_outlined),
                  ('instalacoes', 'Instalações', Icons.phonelink_setup_rounded),
                ])
                  NavNode(
                    id: 'plat-conectaplay-$seg',
                    label: label,
                    icon: icon,
                    rota: '$opBase/plataformas/conectaplay/$seg',
                  ),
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
  ]);

  final empresa = NavSecao('EMPRESA', [
      NavNode(
        id: 'op-placar',
        label: 'Placar do Dia',
        icon: Icons.local_fire_department_rounded,
        cor: ciano,
        rota: '$opBase/empresa/placar',
      ),
      NavNode(
        id: 'op-cultura',
        label: 'Cultura & Propósito',
        icon: Icons.favorite_rounded,
        cor: ciano,
        rota: '$opBase/empresa/cultura',
        filhos: [
          NavNode(
            id: 'op-cultura-geral',
            label: 'Visão geral',
            icon: Icons.favorite_outline_rounded,
            rota: '$opBase/empresa/cultura',
          ),
          NavNode(
            id: 'op-cultura-capital',
            label: 'Crescimento & Capital',
            icon: Icons.trending_up_rounded,
            rota: '$opBase/empresa/cultura/crescimento',
          ),
        ],
      ),
      NavNode(
        id: 'op-equipe',
        label: 'Equipe',
        icon: Icons.groups_rounded,
        cor: ciano,
        rota: '$opBase/empresa/equipe',
      ),
      NavNode(
        id: 'op-infraestruturas',
        label: 'Infraestruturas',
        icon: Icons.hub_rounded,
        cor: ciano,
        rota: '$opBase/empresa/infraestruturas',
      ),
      NavNode(
        id: 'op-empresa-financeiro',
        label: 'Financeiro',
        icon: Icons.account_balance_wallet_rounded,
        cor: ciano,
        rota: '$opBase/empresa/financeiro',
      ),
      NavNode(
        id: 'op-funil',
        label: 'Funil de Vendas',
        icon: Icons.filter_alt_rounded,
        cor: ciano,
        filhos: [
          NavNode(
            id: 'op-funil-geral',
            label: 'Visão geral',
            icon: Icons.dashboard_rounded,
            rota: '$opBase/empresa/funil-de-vendas',
            // O detalhe de um funil (`/:id`) também marca este item.
            match: (u) =>
                u.path.startsWith('$opBase/empresa/funil-de-vendas') &&
                !u.path.endsWith('/estrategias'),
          ),
          NavNode(
            id: 'op-funil-estrategias',
            label: 'Estratégias',
            icon: Icons.auto_stories_rounded,
            rota: '$opBase/empresa/funil-de-vendas/estrategias',
          ),
        ],
      ),
      NavNode(
        id: 'op-regiao',
        label: 'Região',
        icon: Icons.place_rounded,
        cor: ciano,
        rota: '$opBase/empresa/regiao',
      ),
      NavNode(
        id: 'op-posicionamento',
        label: 'Posicionamento',
        icon: Icons.track_changes_rounded,
        cor: ciano,
        filhos: [
          NavNode(
            id: 'op-posicionamento-redes',
            label: 'Redes Sociais',
            icon: Icons.share_rounded,
            filhos: [
              NavNode(
                id: 'op-posicionamento-instagram',
                label: 'Instagram',
                icon: Icons.camera_alt_outlined,
                rota: '$opBase/empresa/posicionamento/redes-sociais/instagram',
              ),
            ],
          ),
          NavNode(
            id: 'op-posicionamento-conteudos',
            label: 'Conteúdos',
            icon: Icons.post_add_rounded,
            rota: '$_rotaBusiness?aba=16',
            match: _abaIgual(16),
          ),
          NavNode(
            id: 'op-posicionamento-imagens',
            label: 'Banco de Imagens',
            icon: Icons.photo_library_rounded,
            rota: '$_rotaBusiness/imagens-marketing',
          ),
          NavNode(
            id: 'op-posicionamento-jarvis',
            label: 'Jarvis',
            icon: Icons.auto_awesome_rounded,
            rota: '$opBase/empresa/posicionamento/jarvis',
          ),
        ],
      ),
      NavNode(
        id: 'op-empresa-odisseia',
        label: 'Odisseia',
        icon: Icons.explore_rounded,
        cor: ciano,
        rota: '$opBase/empresa/odisseia',
      ),
  ]);

  // INFRA IA (Gestão): abas do hub de Business. `asset` = ícone em PNG do menu.
  const areasInfraIa = [
    (label: 'Dashboard', icon: Icons.dashboard_rounded, asset: 'assets/icons/dashboard.png', aba: 9),
    (label: 'Mercados', icon: Icons.public, asset: 'assets/icons/mercados.png', aba: 8),
    (label: 'Nichos', icon: Icons.workspaces_rounded, asset: null as String?, aba: 17),
    (label: 'Infraestruturas', icon: Icons.hub_rounded, asset: 'assets/icons/infraestrutura.png', aba: 0),
    (label: 'Sistemas Integrados', icon: Icons.account_tree_rounded, asset: null as String?, aba: 6),
    (label: 'Agentes de IA', icon: Icons.psychology_rounded, asset: null as String?, aba: 3),
    (label: 'Mapas Estratégicos', icon: Icons.map_rounded, asset: null as String?, aba: 4),
  ];

  // Telas próprias do Business que não são abas (/business/nichos etc.).
  String? rotaDedicada(int aba) => switch (aba) {
        17 => '$_rotaBusiness/nichos',
        18 => '$_rotaBusiness/precificacao',
        19 => '$_rotaBusiness/relatorios',
        _ => null,
      };

  final negocio = NavSecao('NEGÓCIO', [
    NavNode(
      id: 'infra-ia',
      label: 'INFRA IA',
      icon: Icons.smart_toy_rounded,
      cor: const Color(0xFFA78BFA),
      rota: '$_rotaBusiness?aba=9',
      badge: '${areasInfraIa.length} ÁREAS',
      // Ativo também em Precificação/Relatórios e em qualquer aba que não seja Financeiro/Marketing.
      match: (u) {
        if (u.path == '$_rotaBusiness/nichos' ||
            u.path == '$_rotaBusiness/precificacao' ||
            u.path == '$_rotaBusiness/relatorios') {
          return true;
        }
        final aba = _aba(u);
        return aba != -1 && aba != 13 && aba != 2 && aba != 15 && aba != 16;
      },
      filhos: [
        for (final a in areasInfraIa)
          NavNode(
            id: 'infra-ia-${a.aba}',
            label: a.label,
            icon: a.icon,
            fallbackAsset: a.asset,
            rota: rotaDedicada(a.aba) ?? '$_rotaBusiness?aba=${a.aba}',
            match: rotaDedicada(a.aba) != null ? _igual(rotaDedicada(a.aba)!) : _abaIgual(a.aba),
          ),
      ],
    ),
    NavNode(
      id: 'biz-financeiro',
      label: 'Financeiro Operação',
      icon: Icons.account_balance_wallet_rounded,
      cor: verde,
      rota: '$_rotaBusiness?aba=13&sub=0',
      badge: '5 TELAS',
      match: (u) => _aba(u) == 13 || _aba(u) == 2,
      filhos: [
        for (final s in kBizFinanceiroSubItems)
          NavNode(
            id: 'biz-fin-${s.sub}',
            label: s.label,
            icon: s.icon,
            rota: '$_rotaBusiness?aba=13&sub=${s.sub}',
            match: (u) {
              final aba = _aba(u);
              if (aba != 13 && aba != 2) return false;
              final sub = int.tryParse(u.queryParameters['sub'] ?? (aba == 2 ? '2' : '0')) ?? 0;
              return sub == s.sub;
            },
          ),
        NavNode(
          id: 'biz-fin-fga',
          label: 'Financeiro FGA',
          icon: Icons.account_balance_wallet_outlined,
          rota: '$opBase/plataformas/sentinela/financeiro',
          match: _igual('$opBase/plataformas/sentinela/financeiro'),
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

  return [central, pilares, operacao, empresa, negocio];
}

/// Item fixo no rodapé do drawer.
NavNode triforceNavConfiguracoes() => NavNode(
      id: 'config',
      label: 'Configurações',
      icon: Icons.settings_outlined,
      rota: '/alinhamento/config',
      cor: Colors.white70,
    );
