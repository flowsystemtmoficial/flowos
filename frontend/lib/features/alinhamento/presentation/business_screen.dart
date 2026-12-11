import 'business_social_screen.dart';
import 'business_contents_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/flow_app_bar_title.dart';
import '../data/business.dart';
import '../data/business_market.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'business_cards.dart';
import 'business_forms.dart';
import 'assistente_bot.dart' show abrirAssistente;
import 'business_widgets.dart';
import 'widgets/business_supreme_mapping_card.dart';
import 'business_systems.dart';
import 'business_growth_workspace.dart';
import 'business_markets.dart';
import 'business_personas.dart';
import 'business_brands.dart';
import 'business_leads_screen.dart';
import 'business_financeiro_screen.dart';
import 'business_fornecedores_screen.dart';
import 'niche_playbook_screen.dart';

/// Business do Triforce: infraestruturas de IA (stacks) montadas com módulos reutilizáveis do banco.
class BusinessScreen extends ConsumerStatefulWidget {
  final int? initialTab;
  const BusinessScreen({super.key, this.initialTab});

  @override
  ConsumerState<BusinessScreen> createState() => _BusinessScreenState();
}

class _BusinessScreenState extends ConsumerState<BusinessScreen> {
  static const _inicio = 9;
  int _aba = _inicio;
  bool _iniciando = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialTab != null) {
      _aba = widget.initialTab!;
    }
  }

  @override
  void didUpdateWidget(covariant BusinessScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTab != null && widget.initialTab != oldWidget.initialTab) {
      setState(() => _aba = widget.initialTab!);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    try {
      final uri = GoRouterState.of(context).uri;
      final abaParam = uri.queryParameters['aba'];
      final targetAba = abaParam != null
          ? (int.tryParse(abaParam) ?? (widget.initialTab ?? 9))
          : (widget.initialTab ?? 9);
      if (targetAba != _aba) {
        setState(() => _aba = targetAba);
      }
    } catch (_) {}
  }

  Future<void> _iniciar() async {
    setState(() => _iniciando = true);
    try {
      await ref.read(businessRepositoryProvider).iniciar();
      ref.invalidate(businessProvider);
    } catch (e) {
      if (mounted) avisoBiz(context, e);
    } finally {
      if (mounted) setState(() => _iniciando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_aba == 13 && GoRouterState.of(context).uri.queryParameters['sub'] == '5') {
      return const AlnScaffold(
        backgroundColor: kAlnBackground,
        bottomNavigationBar: AlnBottomNav(index: AlnBottomNav.business),
        body: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 110),
          child: BusinessFornecedoresScreen(),
        ),
      );
    }
    if (_aba == 16) {
      return AlnScaffold(
        backgroundColor: kAlnBackground,
        bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.business),
        appBar: AppBar(
          title: const Text('Conteúdos'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, size: 24, color: Colors.white),
            tooltip: 'Voltar para Gestão',
            onPressed: () => context.go('/alinhamento/business?aba=9'),
          ),
          actions: [
            Builder(
              builder: (ctx) => IconButton(
                icon: const Icon(Icons.menu, size: 24, color: Colors.white),
                tooltip: 'Menu de Navegação',
                onPressed: () => Scaffold.of(ctx).openDrawer(),
              ),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: const BusinessContentsScreen(),
      );
    }
    if (_aba == 15) {
      final network = GoRouterState.of(context).uri.queryParameters['rede'];
      return BusinessSocialScreen(platform: ['instagram', 'whatsapp'].contains(network) ? network : null);
    }
    if (_aba == 14) {
      final nicheId = GoRouterState.of(context).uri.queryParameters['nicheId'];
      final marketId = GoRouterState.of(context).uri.queryParameters['marketId'];
      return AlnScaffold(
        backgroundColor: kAlnBackground,
        bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.business),
        body: NichePlaybookScreen(
          embedded: true,
          initialNicheId: nicheId,
          initialMarketId: marketId,
        ),
      );
    }

    if (_aba == 8) {
      return AlnScaffold(
        backgroundColor: kAlnBackground,
        bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.business),
        body: RefreshIndicator(
          color: kAlnPrimary,
          onRefresh: () async {
            ref.invalidate(businessMarketsProvider);
            await ref.read(businessMarketsProvider.future);
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 110),
            children: const [
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: BusinessMarkets(),
              ),
            ],
          ),
        ),
      );
    }

    final business = ref.watch(businessProvider);
    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.business),
      appBar: _aba == 8
          ? null
          : AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              iconTheme: const IconThemeData(color: Colors.white),
              title: const FlowAppBarTitle(title: 'Business · Infra de crescimento', icon: Icons.hub_rounded),
              actions: _aba == 3 ? const [] : [
                TextButton.icon(
                  onPressed: () => context.go('/alinhamento/business?aba=14'),
                  icon: Icon(
                    Icons.menu_book_rounded,
                    size: 18,
                    color: _aba == 14 ? Colors.white : const Color(0xFF818CF8),
                  ),
                  label: Text(
                    'Playbook AI-First',
                    style: alnText(
                      13,
                      weight: _aba == 14 ? FontWeight.w800 : FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    backgroundColor: _aba == 14
                        ? const Color(0xFF6366F1).withValues(alpha: 0.35)
                        : const Color(0xFF6366F1).withValues(alpha: 0.15),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: BorderSide(
                        color: _aba == 14
                            ? const Color(0xFF818CF8)
                            : const Color(0xFF6366F1).withValues(alpha: 0.5),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: () => context.go('/alinhamento/business?aba=10'),
                  icon: Icon(
                    Icons.person_search_rounded,
                    size: 18,
                    color: _aba == 10 ? const Color(0xFFFDA4AF) : const Color(0xFFA78BFA),
                  ),
                  label: Text(
                    'Personas',
                    style: alnText(
                      13,
                      weight: _aba == 10 ? FontWeight.w800 : FontWeight.w600,
                      color: _aba == 10 ? const Color(0xFFFDA4AF) : Colors.white,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    backgroundColor: _aba == 10
                        ? const Color(0xFFFDA4AF).withValues(alpha: 0.12)
                        : Colors.white.withValues(alpha: 0.05),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: BorderSide(
                        color: _aba == 10
                            ? const Color(0xFFFDA4AF).withValues(alpha: 0.4)
                            : Colors.white.withValues(alpha: 0.1),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
            ),
      body: business.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        error: (e, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Não foi possível carregar o Business.', style: alnText(14, color: kAlnTextSec)),
              TextButton(onPressed: () => ref.invalidate(businessProvider), child: const Text('Tentar novamente')),
            ],
          ),
        ),
        data: (data) => RefreshIndicator(
          color: kAlnPrimary,
          onRefresh: () async {
            ref.invalidate(businessProvider);
            await ref.read(businessProvider.future);
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 110),
            children: [
              AlnCentro(
                maxWidth: _aba == 8 ? double.infinity : 1040,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_aba == _inicio) ...[
                      const AlnCitacao(
                        'Dados → Inteligência → Orquestração → Interface → Governança. '
                        'Dado bruto → dado com contexto · Resposta → ação · Interno → cliente · Operar → provar.',
                      ),
                      const SizedBox(height: 8),
                      _Kpis(data: data),
                      const SizedBox(height: 16),
                      const BusinessSupremeMappingCard(),
                      const SizedBox(height: 16),
                      if (data.modules.isEmpty && data.tools.isEmpty && data.strategies.isEmpty && data.offers.isEmpty && data.agents.isEmpty) ...[
                        _CtaIniciar(carregando: _iniciando, onTap: _iniciar),
                        const SizedBox(height: 16),
                      ],
                      _Abas(aba: _aba, stacks: data.infrastructures.length, modulos: data.modules.length, ferramentas: data.tools.length, agentes: data.agents.length, estrategias: data.strategies.length, ofertas: data.offers.length, sistemas: data.systems.length, personas: data.personas.length, marcas: data.brands.length, onChanged: (v) => context.go('/alinhamento/business?aba=$v')),
                    ] else ...[
                      if (_aba != 8 && _aba != 5 && _aba != 12) ...[
                        _BusinessAreaHeader(aba: _aba, onOpenHome: () => context.go('/alinhamento/business')),
                        const SizedBox(height: 14),
                      ],
                      if (_aba == 13)
                        BusinessFinanceiroScreen(
                          data: data,
                          initialSubTab: int.tryParse(GoRouterState.of(context).uri.queryParameters['sub'] ?? '0') ?? 0,
                        )
                      else if (_aba == 12)
                        const BusinessLeadsScreen()
                      else if (_aba == 11)
                        BusinessBrands(data: data)
                      else if (_aba == 10)
                        BusinessPersonas(data: data)
                      else if (_aba == 8)
                        const BusinessMarkets()
                      else if (_aba == 7)
                        BizGrowthWorkspace(data: data)
                      else if (_aba == 6)
                        BizSystems(data: data)
                      else if (_aba == 0)
                        _Stacks(data: data)
                      else if (_aba == 1)
                        _Modulos(data: data)
                      else if (_aba == 2)
                        BusinessFinanceiroScreen(data: data, initialSubTab: 2)
                      else if (_aba == 3)
                        _Agentes(data: data)
                      else if (_aba == 4)
                        _Estrategias(data: data)
                      else
                        _Ofertas(data: data),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Kpis extends StatelessWidget {
  final BusinessData data;
  const _Kpis({required this.data});

  @override
  Widget build(BuildContext context) {
    final operantes = data.infrastructures.where((i) => i.readiness.state == ProntidaoBusiness.operante).length;
    final margem = data.receitaTotal - data.custoTotal;
    final itens = [
      ('Conexões prontas', '$operantes / ${data.infrastructures.length}', kBizGreen, Icons.check_circle_rounded),
      ('Receita mensal manual', brl(data.receitaTotal), kBizCyan, Icons.trending_up_rounded),
      ('Custo estimado das conexões', brl(data.custoTotal), kBizAmber, Icons.receipt_long_rounded),
      ('Saldo estimado das conexões', brl(margem), margem >= 0 ? kBizGreen : const Color(0xFFF87171), Icons.savings_rounded),
    ];
    return LayoutBuilder(
      builder: (context, c) {
        final colunas = c.maxWidth >= 760 ? 4 : 2;
        final largura = (c.maxWidth - (colunas - 1) * 10) / colunas;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final (rotulo, valor, cor, icone) in itens)
              SizedBox(
                width: largura,
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: kAlnSurface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: cor.withValues(alpha: 0.25)),
                  ),
                  child: Row(
                    children: [
                      Icon(icone, color: cor, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(rotulo, style: alnText(11, color: kAlnTextSec)),
                            const SizedBox(height: 2),
                            Text(valor, maxLines: 1, overflow: TextOverflow.ellipsis, style: alnText(16, weight: FontWeight.w800, color: cor)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Abas extends StatelessWidget {
  final int aba, stacks, modulos, ferramentas, agentes, estrategias, ofertas, sistemas, personas, marcas;
  final ValueChanged<int> onChanged;
  const _Abas({
    required this.aba,
    required this.stacks,
    required this.modulos,
    required this.ferramentas,
    required this.agentes,
    required this.estrategias,
    required this.ofertas,
    required this.sistemas,
    required this.personas,
    required this.marcas,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      ChoiceChip(selected: aba == 16, showCheckmark: false, avatar: const Icon(Icons.post_add_rounded, size: 16), label: const Text('Conteúdos'), onSelected: (_) => onChanged(16)),
      ChoiceChip(selected: aba == 15, showCheckmark: false, avatar: const Icon(Icons.share_outlined, size: 16), label: const Text('Redes sociais'), onSelected: (_) => onChanged(15)),
      ChoiceChip(selected: aba == 9, showCheckmark: false, avatar: const Icon(Icons.dashboard_rounded, size: 16), label: const Text('Dashboard'), onSelected: (_) => onChanged(9)),
      ChoiceChip(selected: aba == 8, showCheckmark: false, avatar: const Icon(Icons.public, size: 16), label: const Text('Mercados'), onSelected: (_) => onChanged(8)),
      ChoiceChip(
        selected: aba == 0,
        showCheckmark: false,
        avatar: const Icon(Icons.hub_rounded, size: 16),
        label: Text('Infraestruturas · $stacks'),
        onSelected: (_) => onChanged(0),
      ),
      ChoiceChip(
        selected: aba == 5,
        showCheckmark: false,
        avatar: const Icon(Icons.diamond_rounded, size: 16),
        label: Text('Ofertas · $ofertas'),
        onSelected: (_) => onChanged(5),
      ),
      ChoiceChip(
        selected: aba == 14,
        showCheckmark: false,
        avatar: const Icon(Icons.menu_book_rounded, size: 16),
        label: const Text('Playbooks AI-First'),
        onSelected: (_) => onChanged(14),
      ),
      ChoiceChip(selected: aba == 12, showCheckmark: false, avatar: const Icon(Icons.person_pin_circle_rounded, size: 16), label: const Text('Leads & Diagnósticos'), onSelected: (_) => onChanged(12)),
      ChoiceChip(selected: aba == 10, showCheckmark: false, avatar: const Icon(Icons.person_search_rounded, size: 16), label: Text('Personas · $personas'), onSelected: (_) => onChanged(10)),
      ChoiceChip(selected: aba == 11, showCheckmark: false, avatar: const Icon(Icons.palette_outlined, size: 16), label: Text('Marca · $marcas'), onSelected: (_) => onChanged(11)),
      ChoiceChip(
        selected: aba == 7,
        showCheckmark: false,
        avatar: const Icon(Icons.route_outlined, size: 16),
        label: const Text('Clientes e jornadas'),
        onSelected: (_) => onChanged(7),
      ),
      ChoiceChip(
        selected: aba == 6,
        showCheckmark: false,
        avatar: const Icon(Icons.account_tree_rounded, size: 16),
        label: Text('Sistemas · $sistemas'),
        onSelected: (_) => onChanged(6),
      ),
      ChoiceChip(
        selected: aba == 1,
        showCheckmark: false,
        avatar: const Icon(Icons.extension_rounded, size: 16),
        label: Text('Banco de módulos · $modulos'),
        onSelected: (_) => onChanged(1),
      ),
      ChoiceChip(
        selected: aba == 13,
        showCheckmark: false,
        avatar: const Icon(Icons.attach_money_rounded, size: 16),
        label: const Text('Financeiro & Sobrevivência'),
        onSelected: (_) => onChanged(13),
      ),
      ChoiceChip(
        selected: aba == 2,
        showCheckmark: false,
        avatar: const Icon(Icons.handyman_rounded, size: 16),
        label: Text('Ferramentas & Preços · $ferramentas'),
        onSelected: (_) => onChanged(2),
      ),
      ChoiceChip(
        selected: aba == 3,
        showCheckmark: false,
        avatar: const Icon(Icons.psychology_rounded, size: 16),
        label: Text('Agentes de IA · $agentes'),
        onSelected: (_) => onChanged(3),
      ),
      ChoiceChip(
        selected: aba == 4,
        showCheckmark: false,
        avatar: const Icon(Icons.map_rounded, size: 16),
        label: Text('Mapas Estratégicos · $estrategias'),
        onSelected: (_) => onChanged(4),
      ),
    ],
  );
}

class _BusinessAreaHeader extends StatelessWidget {
  final int aba;
  final VoidCallback onOpenHome;
  const _BusinessAreaHeader({required this.aba, required this.onOpenHome});

  static const _titles = {
    9: ('Dashboard', Icons.dashboard_rounded),
    0: ('Infraestruturas', Icons.hub_rounded),
    1: ('Banco de módulos', Icons.extension_rounded),
    2: ('Ferramentas e preços', Icons.handyman_rounded),
    3: ('Agentes de IA', Icons.psychology_rounded),
    4: ('Mapas estratégicos', Icons.map_rounded),
    5: ('Ofertas', Icons.diamond_rounded),
    6: ('Sistemas integrados', Icons.account_tree_rounded),
    7: ('Clientes e jornadas', Icons.route_outlined),
    8: ('Mercados', Icons.public),
    14: ('Playbooks AI-First de Nicho', Icons.menu_book_rounded),
    12: ('Leads & Diagnóstico', Icons.person_pin_circle_rounded),
    13: ('Financeiro da Operação · Piso & Sobrevivência', Icons.attach_money_rounded),
    10: ('Personas', Icons.person_search_rounded),
    11: ('Marca', Icons.palette_outlined),
  };

  @override
  Widget build(BuildContext context) {
    final item = _titles[aba] ?? _titles[0]!;
    return Row(children: [
      Icon(item.$2, size: 20, color: kAlnPrimary),
      const SizedBox(width: 8),
      Expanded(child: Text(item.$1, style: alnText(18, weight: FontWeight.w800))),
      if (aba != 10 && aba != 3) ...[
        TextButton.icon(
          onPressed: () => context.go('/alinhamento/business?aba=10'),
          icon: const Icon(Icons.person_search_rounded, size: 16, color: Color(0xFFFDA4AF)),
          label: const Text('Personas', style: TextStyle(color: Color(0xFFFDA4AF), fontWeight: FontWeight.w700)),
        ),
        const SizedBox(width: 4),
      ],
      if (aba != 3) TextButton.icon(onPressed: onOpenHome, icon: const Icon(Icons.dashboard_outlined, size: 17), label: const Text('Dashboard')),
    ]);
  }
}

class _Stacks extends StatelessWidget {
  final BusinessData data;
  const _Stacks({required this.data});

  @override
  Widget build(BuildContext context) {
    if (data.infrastructures.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 36),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Nenhuma stack configurada ainda.',
                textAlign: TextAlign.center,
                style: alnText(15, weight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'As infraestruturas e os módulos são criados exclusivamente pelo chatbot TRI.',
                textAlign: TextAlign.center,
                style: alnText(13, color: kAlnTextSec),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: kBizCyan,
                  foregroundColor: const Color(0xFF05222A),
                ),
                onPressed: () => abrirAssistente(context, fluxo: 'business_infra'),
                icon: const Icon(Icons.auto_awesome_rounded),
                label: const Text('Criar stack com o TRI'),
              ),
            ],
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, c) {
        final colunas = c.maxWidth >= 1800
            ? 4
            : (c.maxWidth >= 1350
                ? 3
                : (c.maxWidth >= 850 ? 2 : 1));
        final largura = (c.maxWidth - (colunas - 1) * 14) / colunas;
        return Wrap(
          spacing: 14,
          runSpacing: 14,
          children: [
            for (final i in data.infrastructures)
              SizedBox(width: largura, child: BizStackCard(key: ValueKey(i.id), infra: i, data: data)),
          ],
        );
      },
    );
  }
}

class _Modulos extends StatelessWidget {
  final BusinessData data;
  const _Modulos({required this.data});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF8B5CF6),
              foregroundColor: Colors.white,
            ),
            onPressed: () => showDialog(context: context, builder: (_) => const BizModuleDialog()),
            icon: const Icon(Icons.add_rounded, size: 16),
            label: const Text('Novo módulo'),
          ),
        ],
      ),
      const SizedBox(height: 12),
      LayoutBuilder(
        builder: (context, c) {
          final colunas = c.maxWidth >= 1800
              ? 4
              : (c.maxWidth >= 1350
                  ? 3
                  : (c.maxWidth >= 850 ? 2 : 1));
          final largura = (c.maxWidth - (colunas - 1) * 14) / colunas;
          return Wrap(
            spacing: 14,
            runSpacing: 14,
            children: [
              for (final m in data.modules) SizedBox(width: largura, child: BizModuleCard(key: ValueKey(m.id), module: m)),
            ],
          );
        },
      ),
      const SizedBox(height: 24),
      BizIdeias(modules: data.modules),
    ],
  );
}


class _CtaIniciar extends StatelessWidget {
  final bool carregando;
  final VoidCallback onTap;
  const _CtaIniciar({required this.carregando, required this.onTap});

  @override
  Widget build(BuildContext context) => BizCard(
    color: kBizCyan,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('🧩 Comece pelo banco de módulos', style: alnText(16, weight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text(
          'Crie as duas peças base da sua infraestrutura de IA: Atendimento · WhatsApp (Evolution API) e '
          'Inteligência · LLMs. Depois encaixe-as em quantas stacks quiser.',
          style: alnText(13, color: kAlnTextSec),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: kBizCyan, foregroundColor: const Color(0xFF05222A)),
          onPressed: carregando ? null : onTap,
          icon: carregando
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.auto_awesome_rounded),
          label: Text(carregando ? 'Criando…' : 'Criar os 2 módulos base'),
        ),
      ],
    ),
  );
}


class _Estrategias extends StatelessWidget {
  final BusinessData data;
  const _Estrategias({required this.data});

  @override
  Widget build(BuildContext context) {
    if (data.strategies.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 36),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Nenhum mapa estratégico configurado ainda.',
                textAlign: TextAlign.center,
                style: alnText(15, weight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'Mapeie o nicho do negócio, ICP (gatilhos de compra, objeções, crenças limitantes), canais e pontos de conversão pelo assistente TRI.',
                textAlign: TextAlign.center,
                style: alnText(13, color: kAlnTextSec),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF818CF8),
                  foregroundColor: Colors.white,
                ),
                onPressed: () => abrirAssistente(context, fluxo: 'business_strategy'),
                icon: const Icon(Icons.auto_awesome_rounded),
                label: const Text('Criar mapa estratégico'),
              ),
            ],
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, c) {
        final colunas = c.maxWidth >= 1800
            ? 4
            : (c.maxWidth >= 1350
                ? 3
                : (c.maxWidth >= 850 ? 2 : 1));
        final largura = (c.maxWidth - (colunas - 1) * 14) / colunas;
        return Wrap(
          spacing: 14,
          runSpacing: 14,
          children: [
            for (final s in data.strategies)
              SizedBox(width: largura, child: BizStrategyCard(key: ValueKey(s.id), strategy: s)),
          ],
        );
      },
    );
  }
}

class _Ofertas extends StatelessWidget {
  final BusinessData data;
  const _Ofertas({required this.data});

  @override
  Widget build(BuildContext context) {
    if (data.offers.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 36),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Nenhuma oferta cadastrada ainda.',
                textAlign: TextAlign.center,
                style: alnText(15, weight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'Estruture suas ofertas como entidades separadas com headline, preço, entregáveis, garantia e bônus pelo assistente TRI.',
                textAlign: TextAlign.center,
                style: alnText(13, color: kAlnTextSec),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF34D399),
                  foregroundColor: const Color(0xFF064E3B),
                ),
                onPressed: () => abrirAssistente(context, fluxo: 'business_offer'),
                icon: const Icon(Icons.auto_awesome_rounded),
                label: const Text('Criar oferta'),
              ),
            ],
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, c) {
        final colunas = c.maxWidth >= 1800
            ? 4
            : (c.maxWidth >= 1350
                ? 3
                : (c.maxWidth >= 850 ? 2 : 1));
        final largura = (c.maxWidth - (colunas - 1) * 14) / colunas;
        return Wrap(
          spacing: 14,
          runSpacing: 14,
          children: [
            for (final o in data.offers)
              SizedBox(width: largura, child: BizOfferCard(key: ValueKey(o.id), offer: o)),
          ],
        );
      },
    );
  }
}


class _Agentes extends ConsumerWidget {
  final BusinessData data;
  const _Agentes({required this.data});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final insights = ref.watch(businessAgentInsightsProvider);
    final insightByAgent = <String, BizAgentInsight>{
      for (final row in (insights.valueOrNull?['agents'] as List? ?? const []))
        if (row is Map)
          BizAgentInsight.fromJson(Map<String, dynamic>.from(row)).agentId:
              BizAgentInsight.fromJson(Map<String, dynamic>.from(row)),
    };
    if (data.agents.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 36),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Nenhum agente de IA configurado ainda.',
                textAlign: TextAlign.center,
                style: alnText(15, weight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'Peça ao TRI para criar o agente. Ele abrirá o fluxo certo e configurará a base de atuação.',
                textAlign: TextAlign.center,
                style: alnText(13, color: kAlnTextSec),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF818CF8),
                  foregroundColor: Colors.white,
                ),
                onPressed: () => abrirAssistente(context),
                icon: const Icon(Icons.auto_awesome_rounded),
                label: const Text('Conversar com o TRI'),
              ),
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BizAgentsObservatory(agents: data.agents, insights: insights),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, c) {
            final colunas = c.maxWidth >= 1800
                ? 4
                : (c.maxWidth >= 1350
                    ? 3
                    : (c.maxWidth >= 850 ? 2 : 1));
            final largura = (c.maxWidth - (colunas - 1) * 14) / colunas;
            return Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                for (final a in data.agents)
                  SizedBox(width: largura, child: BizAgentCard(key: ValueKey(a.id), agent: a, insight: insightByAgent[a.id])),
              ],
            );
          },
        ),
      ],
    );
  }
}
