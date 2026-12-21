import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/business.dart';
import '../data/business_layers.dart';
import '../data/imob_capability_contract.dart' show imobCapabilities, resolvePort;
import '../data/business_market.dart' show MarketNiche;
import '../data/imob_niche_io.dart';
import 'alinhamento_theme.dart';
import 'business_forms.dart';
import 'business_widgets.dart';
import 'imob_ai_io_dialogs.dart';
import '../data/imob_screen_export.dart';
import 'imob_export_button.dart';
import 'infra_workspace_config.dart';
import 'triforce_imobgrowth_niche_common.dart';

const _kLayerColors = {
  'dados': Color(0xFF22D3EE),
  'inteligencia': Color(0xFFA78BFA),
  'orquestracao': Color(0xFFFBBF24),
  'interface': Color(0xFF34D399),
  'governanca': Color(0xFFF472B6),
};

const _kLayerIcons = {
  'dados': Icons.storage_rounded,
  'inteligencia': Icons.psychology_rounded,
  'orquestracao': Icons.account_tree_rounded,
  'interface': Icons.forum_rounded,
  'governanca': Icons.verified_user_rounded,
};

Color _layerColor(String id) => _kLayerColors[id] ?? kAlnPrimary;
IconData _layerIcon(String id) => _kLayerIcons[id] ?? Icons.extension_rounded;

/// Banco de Módulos de uma infra: mostra só os módulos cujo `product` é a chave da infra,
/// com capa, entregáveis, portas de capacidade e custo de ferramentas.
class ImobModuleBank extends ConsumerStatefulWidget {
  final BusinessData data;
  final String product;
  const ImobModuleBank({super.key, required this.data, this.product = 'imobgrowth'});

  @override
  ConsumerState<ImobModuleBank> createState() => _ImobModuleBankState();
}

class _ImobModuleBankState extends ConsumerState<ImobModuleBank> {
  String _query = '';
  String? _layer;
  bool _soAtivos = true;

  void _novo() => showDialog<void>(context: context, builder: (_) => BizModuleDialog(product: widget.product));

  List<BizModule> get _mods => [for (final m in widget.data.modules) if (m.product == widget.product) m];

  /// Infra dona deste banco (pela chave do produto; cai no escopo do host se não houver).
  InfraWorkspaceConfig get _cfg => InfraWorkspaceConfig.byKey(widget.product) ?? InfraWorkspaceScope.of(context);

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? const Color(0xFFB91C1C) : const Color(0xFF065F46),
    ));
  }

  void _prompt(({String name, String mechanism, String offer, String niche}) infraCtx, MarketNiche? focus) {
    final cfg = _cfg;
    final mods = _mods;
    showImobPrompt(
      context,
      title: 'Prompt do Banco de Módulos do ${cfg.label}',
      onImport: _import,
      prompt: buildImobModulesPrompt(
        sector: cfg.sector,
        infraName: infraCtx.name,
        mechanism: infraCtx.mechanism,
        offer: infraCtx.offer,
        focusNiche: focus == null ? '' : '${focus.name}${focus.description.isEmpty ? '' : ' (${focus.description})'}',
        existing: [for (final m in mods) (m.name, m.layer)],
        knownCapabilities: {
          for (final m in mods) ...m.provides,
          for (final m in mods) ...m.needs,
          if (cfg.hasImobApp) for (final c in imobCapabilities) c.id,
        }.toList(),
      ),
    );
  }

  Future<void> _import() async {
    final names = _mods.map((m) => m.name).toList();
    final result = await showImobImport<ImobModulesImport>(
      context,
      title: 'Importar módulos da IA',
      parse: (t) => ImobModulesImport.parse(t, existingNames: names),
      counts: (v) => v.counts,
      allowReplace: false,
    );
    if (result == null) return;
    final repo = ref.read(businessRepositoryProvider);
    var done = 0;
    try {
      for (final d in result.$1.modules) {
        await repo.salvar('module', d.toSaveJson(widget.product));
        done++;
      }
      _snack('$done módulo(s) adicionado(s) ao banco.');
    } catch (e) {
      _snack('Importou $done de ${result.$1.modules.length}: ${'$e'.replaceFirst('Exception: ', '')}', error: true);
    } finally {
      ref.invalidate(businessProvider);
    }
  }

  bool _match(BizModule m) {
    if (_layer != null && m.layer != _layer) return false;
    if (_soAtivos && !m.isActive) return false;
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    final haystack = [m.name, m.provider, m.description, ...m.deliverables, ...m.provides, ...m.needs].join(' ').toLowerCase();
    return haystack.contains(q);
  }

  @override
  Widget build(BuildContext context) {
    // Lidos no build (e não no clique) para reagir ao workspace da infra carregando.
    final infraCtx = watchImobInfraContext(ref, fallbackName: _cfg.label);
    final market = watchImobGrowthMarket(ref);
    final focus = market == null ? null : imobFocusNiche(market);
    final mods = [for (final m in widget.data.modules) if (m.product == widget.product) m];
    final filtered = mods.where(_match).toList();
    final entregaveis = mods.fold<int>(0, (a, m) => a + m.deliverables.length);
    final ferramentas = {for (final m in mods) for (final t in m.tools) t.id}.length;
    final custo = mods.fold<double>(0, (a, m) => a + m.totalToolCost);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Hero(
          infraLabel: _cfg.label,
          modulos: mods.length,
          entregaveis: entregaveis,
          ferramentas: ferramentas,
          custo: custo,
          onNovo: _novo,
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: ImobAiButtons(
            onPrompt: () => _prompt(infraCtx, focus),
            trailing: ImobDocExportButton(compact: true, doc: imobModulesExport(mods, label: _cfg.label)),
          ),
        ),
        const SizedBox(height: 18),
        _LayerStrip(
          modules: mods,
          selected: _layer,
          onChanged: (v) => setState(() => _layer = v),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: TextField(
                onChanged: (v) => setState(() => _query = v),
                style: alnText(13.5),
                decoration: InputDecoration(
                  hintText: 'Buscar por módulo, entregável, ferramenta ou capacidade…',
                  hintStyle: alnText(13, color: kAlnTextSec),
                  prefixIcon: const Icon(Icons.search_rounded, size: 20, color: kAlnTextSec),
                  filled: true,
                  fillColor: kAlnSurface,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kAlnBorder)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kAlnBorder)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kAlnPrimary)),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Tooltip(
              message: _soAtivos ? 'Mostrar também os desativados' : 'Ocultar os desativados',
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => setState(() => _soAtivos = !_soAtivos),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    color: _soAtivos ? kAlnPrimary.withValues(alpha: 0.18) : kAlnSurface,
                    border: Border.all(color: _soAtivos ? kAlnPrimary : kAlnBorder, width: _soAtivos ? 1.4 : 1),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(_soAtivos ? Icons.visibility_off_rounded : Icons.power_settings_new_rounded,
                          size: 16, color: _soAtivos ? kAlnPrimary : kAlnTextSec),
                      const SizedBox(width: 8),
                      Text('Somente ativos',
                          style: alnText(12.5, weight: FontWeight.w700, color: _soAtivos ? Colors.white : kAlnTextSec)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        if (mods.isEmpty)
          _Empty(titulo: 'O banco ainda está vazio', texto: 'Crie o primeiro módulo desta infra e dê a ele uma capa e entregáveis.', onNovo: _novo)
        else if (filtered.isEmpty)
          _Empty(titulo: 'Nenhum módulo encontrado', texto: 'Ajuste a busca ou limpe os filtros de camada e de ativos.', onNovo: null)
        else
          LayoutBuilder(
            builder: (context, c) {
              final colunas = c.maxWidth >= 1800 ? 4 : (c.maxWidth >= 1250 ? 3 : (c.maxWidth >= 720 ? 2 : 1));
              final largura = (c.maxWidth - (colunas - 1) * 16) / colunas;
              return Wrap(
                spacing: 16,
                runSpacing: 16,
                children: [
                  for (var i = 0; i < filtered.length; i++)
                    SizedBox(
                      width: largura,
                      child: _Reveal(
                        key: ValueKey('${filtered[i].id}-${_layer ?? 'all'}'),
                        index: i,
                        child: _ModuleTile(module: filtered[i], infraLabel: _cfg.label),
                      ),
                    ),
                ],
              );
            },
          ),
      ],
    );
  }
}

// ───────────────────────── Hero ─────────────────────────

class _Hero extends StatefulWidget {
  final String infraLabel;
  final int modulos, entregaveis, ferramentas;
  final double custo;
  final VoidCallback onNovo;
  const _Hero({required this.infraLabel, required this.modulos, required this.entregaveis, required this.ferramentas, required this.custo, required this.onNovo});

  @override
  State<_Hero> createState() => _HeroState();
}

class _HeroState extends State<_Hero> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 14))..repeat();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: kAlnPrimary.withValues(alpha: 0.35)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1E1240), Color(0xFF0F1A33), Color(0xFF0B1F2A)],
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _ctrl,
                builder: (_, _) => CustomPaint(painter: _OrbsPainter(_ctrl.value)),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: kAlnPrimary.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: kAlnPrimary.withValues(alpha: 0.5)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.apartment_rounded, size: 15, color: Color(0xFFC4B5FD)),
                          const SizedBox(width: 6),
                          Text(widget.infraLabel.toUpperCase(), style: alnText(11, weight: FontWeight.w900, color: const Color(0xFFC4B5FD)).copyWith(letterSpacing: 1.6)),
                        ],
                      ),
                    ),
                    Text('Todos os módulos pertencem ao ${widget.infraLabel}', style: alnText(12, color: kAlnTextSec)),
                  ],
                ),
                const SizedBox(height: 14),
                ShaderMask(
                  shaderCallback: (r) => const LinearGradient(colors: [Colors.white, Color(0xFFC4B5FD), Color(0xFF67E8F9)]).createShader(r),
                  child: Text('Banco de Módulos', style: alnText(32, weight: FontWeight.w900, color: Colors.white).copyWith(height: 1.05)),
                ),
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 620),
                  child: Text(
                    'Peças reutilizáveis que o ${widget.infraLabel} entrega aos clientes. '
                    'Cada módulo mostra o que entrega, o que exige e quanto custa operar.',
                    style: alnText(13.5, color: const Color(0xFFB4B8C5)).copyWith(height: 1.45),
                  ),
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _StatTile(label: 'Módulos', value: widget.modulos.toDouble(), icon: Icons.extension_rounded, color: const Color(0xFFA78BFA)),
                    _StatTile(label: 'Entregáveis', value: widget.entregaveis.toDouble(), icon: Icons.task_alt_rounded, color: kBizGreen),
                    _StatTile(label: 'Ferramentas', value: widget.ferramentas.toDouble(), icon: Icons.handyman_rounded, color: kBizCyan),
                    _StatTile(label: 'Custo/mês', value: widget.custo, icon: Icons.payments_rounded, color: kBizAmber, money: true),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: kAlnPrimary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: widget.onNovo,
                      icon: const Icon(Icons.add_rounded, size: 20),
                      label: Text('Novo módulo', style: alnText(14, weight: FontWeight.w800, color: Colors.white)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _OrbsPainter extends CustomPainter {
  final double t;
  _OrbsPainter(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    void orb(double fx, double fy, double radius, Color color, double phase) {
      final a = (t + phase) * 2 * math.pi;
      final center = Offset(size.width * fx + math.cos(a) * 36, size.height * fy + math.sin(a) * 24);
      final paint = Paint()
        ..shader = RadialGradient(colors: [color.withValues(alpha: 0.38), color.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawCircle(center, radius, paint);
    }

    orb(0.92, 0.1, 230, const Color(0xFF8B5CF6), 0);
    orb(0.62, 1.0, 200, const Color(0xFF22D3EE), 0.33);
    orb(0.08, 0.95, 170, const Color(0xFFF472B6), 0.66);

    final grid = Paint()
      ..color = Colors.white.withValues(alpha: 0.035)
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 38) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (double y = 0; y < size.height; y += 38) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
  }

  @override
  bool shouldRepaint(_OrbsPainter old) => old.t != t;
}

class _StatTile extends StatelessWidget {
  final String label;
  final double value;
  final IconData icon;
  final Color color;
  final bool money;
  const _StatTile({required this.label, required this.value, required this.icon, required this.color, this.money = false});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.05),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: color.withValues(alpha: 0.3)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, size: 18, color: color),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: value),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (_, v, _) => Text(money ? brl(v) : v.round().toString(), style: alnText(19, weight: FontWeight.w900, color: Colors.white)),
            ),
            Text(label, style: alnText(11, color: kAlnTextSec)),
          ],
        ),
      ],
    ),
  );
}

// ───────────────────── Camadas (filtro) ─────────────────────

class _LayerStrip extends StatelessWidget {
  final List<BizModule> modules;
  final String? selected;
  final ValueChanged<String?> onChanged;
  const _LayerStrip({required this.modules, required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    Widget chip({required String label, required int count, required Color color, required IconData icon, required bool on, required VoidCallback onTap}) =>
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: on ? color.withValues(alpha: 0.18) : kAlnSurface,
              border: Border.all(color: on ? color : kAlnBorder, width: on ? 1.4 : 1),
              boxShadow: on ? [BoxShadow(color: color.withValues(alpha: 0.25), blurRadius: 16)] : const [],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 16, color: on ? color : kAlnTextSec),
                const SizedBox(width: 8),
                Text(label, style: alnText(12.5, weight: FontWeight.w700, color: on ? Colors.white : kAlnTextSec)),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(8)),
                  child: Text('$count', style: alnText(11, weight: FontWeight.w800, color: color)),
                ),
              ],
            ),
          ),
        );

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        chip(label: 'Todos', count: modules.length, color: kAlnPrimary, icon: Icons.grid_view_rounded, on: selected == null, onTap: () => onChanged(null)),
        for (final l in bizLayers)
          chip(
            label: l.name,
            count: modules.where((m) => m.layer == l.id).length,
            color: _layerColor(l.id),
            icon: _layerIcon(l.id),
            on: selected == l.id,
            onTap: () => onChanged(selected == l.id ? null : l.id),
          ),
      ],
    );
  }
}

// ───────────────────────── Card ─────────────────────────

class _Reveal extends StatelessWidget {
  final int index;
  final Widget child;
  const _Reveal({super.key, required this.index, required this.child});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: Duration(milliseconds: 380 + math.min(index, 8) * 70),
    curve: Curves.easeOutCubic,
    builder: (_, v, c) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 22 * (1 - v)), child: c)),
    child: child,
  );
}

class _ModuleTile extends ConsumerStatefulWidget {
  final BizModule module;
  final String infraLabel;
  const _ModuleTile({required this.module, required this.infraLabel});

  @override
  ConsumerState<_ModuleTile> createState() => _ModuleTileState();
}

class _ModuleTileState extends ConsumerState<_ModuleTile> {
  bool _hover = false;

  BizModule get m => widget.module;

  Future<void> _editar() => showDialog<void>(context: context, builder: (_) => BizModuleDialog(module: m));

  /// Ativa/desativa sem abrir o editor. Reenvia os campos do módulo: o salvamento
  /// substitui tudo, exceto camada, entregáveis, capa e status.
  Future<void> _alternarAtivo(bool ativo) async {
    try {
      await ref.read(businessRepositoryProvider).salvar('module', {
        'name': m.name,
        'kind': m.kind,
        'layer': m.layer,
        'description': m.description,
        'provider': m.provider,
        'version': m.version,
        'provides': m.provides,
        'needs': m.needs,
        'deliverables': m.deliverables,
        'cover_url': m.coverUrl,
        'product': m.product,
        'status': ativo ? 'ativo' : 'inativo',
      }, id: m.id);
      ref.invalidate(businessProvider);
    } catch (e) {
      if (mounted) avisoBiz(context, e);
    }
  }

  Future<void> _excluir() async {
    final data = ref.read(businessProvider).value;
    final stacks = <String>{
      if (data != null)
        for (final c in data.connections.where((c) => c.moduleId == m.id))
          data.infrastructures.where((i) => i.id == c.infrastructureId).map((i) => i.name).firstOrNull ?? 'Infraestrutura',
    };
    final emUso = stacks.isNotEmpty || m.usageCount > 0;
    final aviso = emUso
        ? 'O módulo "${m.name}" está conectado a ${stacks.isEmpty ? '${m.usageCount} infraestrutura(s)' : stacks.map((s) => '"$s"').join(', ')}.\n\n'
            'Ao excluir, ele será desconectado automaticamente e as configurações dessas conexões '
            '(alias, instância, credencial e custo) serão perdidas. Não dá para desfazer.\n\nExcluir mesmo assim?'
        : 'Excluir o módulo "${m.name}" do banco?';
    if (!await confirmarBiz(context, aviso, acao: emUso ? 'Desconectar e excluir' : 'Excluir')) return;
    try {
      await ref.read(businessRepositoryProvider).remover('module', m.id, force: emUso);
      ref.invalidate(businessProvider);
    } catch (e) {
      if (mounted) avisoBiz(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cor = _layerColor(m.layer);
    final spec = layerSpec(m.layer);
    final bank = ref.watch(businessProvider).value?.modules ?? const <BizModule>[];
    const maxEntregaveis = 4;
    final extras = m.deliverables.length - maxEntregaveis;

    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        transform: Matrix4.translationValues(0, _hover ? -5 : 0, 0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: cor.withValues(alpha: _hover ? 0.7 : 0.28)),
          boxShadow: [BoxShadow(color: cor.withValues(alpha: _hover ? 0.28 : 0.06), blurRadius: _hover ? 30 : 14, offset: const Offset(0, 8))],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(19),
          child: Material(
            color: kAlnSurface,
            child: InkWell(
              onTap: _editar,
              child: Opacity(
                opacity: m.isActive ? 1 : 0.55,
                child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 150,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        AnimatedScale(
                          scale: _hover ? 1.07 : 1,
                          duration: const Duration(milliseconds: 500),
                          curve: Curves.easeOut,
                          child: m.coverUrl.isEmpty
                              ? _CoverPlaceholder(color: cor, icon: _layerIcon(m.layer), seed: m.name.hashCode)
                              : Image.network(
                                  m.coverUrl,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => _CoverPlaceholder(color: cor, icon: _layerIcon(m.layer), seed: m.name.hashCode),
                                ),
                        ),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Colors.black.withValues(alpha: 0.25), Colors.transparent, kAlnSurface],
                              stops: const [0, 0.45, 1],
                            ),
                          ),
                        ),
                        Positioned(
                          left: 12,
                          top: 12,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: cor.withValues(alpha: 0.6)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(_layerIcon(m.layer), size: 13, color: cor),
                                const SizedBox(width: 6),
                                Text(spec.name, style: alnText(11, weight: FontWeight.w800, color: Colors.white)),
                              ],
                            ),
                          ),
                        ),
                        Positioned(
                          right: 8,
                          top: 8,
                          child: Container(
                            decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.5), shape: BoxShape.circle),
                            child: PopupMenuButton<String>(
                              color: kAlnSurfaceAlt,
                              tooltip: 'Ações',
                              icon: const Icon(Icons.more_vert_rounded, color: Colors.white, size: 20),
                              onSelected: (v) => v == 'editar' ? _editar() : _excluir(),
                              itemBuilder: (_) => const [
                                PopupMenuItem(value: 'editar', child: Text('Editar')),
                                PopupMenuItem(value: 'excluir', child: Text('Excluir', style: TextStyle(color: Color(0xFFF87171)))),
                              ],
                            ),
                          ),
                        ),
                        Positioned(
                          left: 14,
                          bottom: 4,
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: kAlnSurface,
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(color: cor.withValues(alpha: 0.6), width: 1.4),
                              boxShadow: [BoxShadow(color: cor.withValues(alpha: 0.35), blurRadius: 14)],
                            ),
                            child: Icon(kindIcon(m.kind), color: cor, size: 22),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(m.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: alnText(16, weight: FontWeight.w800)),
                        const SizedBox(height: 2),
                        Text(
                          [if (m.provider.isNotEmpty) m.provider, 'v${m.version}'].join(' · '),
                          style: alnText(11.5, color: kAlnTextSec),
                        ),
                        if (m.description.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(m.description, maxLines: 3, overflow: TextOverflow.ellipsis, style: alnText(12.5, color: kAlnTextSec).copyWith(height: 1.4)),
                        ],
                        const SizedBox(height: 14),
                        _SectionLabel(icon: Icons.inventory_2_rounded, text: 'ENTREGÁVEIS', color: cor, trailing: m.deliverables.isEmpty ? null : '${m.deliverables.length}'),
                        const SizedBox(height: 8),
                        if (m.deliverables.isEmpty)
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: kBizAmber.withValues(alpha: 0.07),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: kBizAmber.withValues(alpha: 0.25)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.edit_note_rounded, size: 16, color: kBizAmber),
                                const SizedBox(width: 8),
                                Expanded(child: Text('Defina o que este módulo entrega ao cliente.', style: alnText(11.5, color: kBizAmber))),
                              ],
                            ),
                          )
                        else ...[
                          for (final d in m.deliverables.take(maxEntregaveis))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(padding: const EdgeInsets.only(top: 1), child: Icon(Icons.check_circle_rounded, size: 15, color: cor)),
                                  const SizedBox(width: 8),
                                  Expanded(child: Text(d, maxLines: 2, overflow: TextOverflow.ellipsis, style: alnText(12.5).copyWith(height: 1.3))),
                                ],
                              ),
                            ),
                          if (extras > 0) Text('+ $extras ${extras == 1 ? 'entregável' : 'entregáveis'}', style: alnText(11.5, weight: FontWeight.w700, color: cor)),
                        ],
                        if (m.tools.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final t in m.tools)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF38BDF8).withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.3)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.handyman_rounded, size: 11, color: Color(0xFF38BDF8)),
                                      const SizedBox(width: 4),
                                      Text(
                                        t.costMonthly > 0 ? '${t.name} · ${brl(t.costMonthly)}' : t.name,
                                        style: alnText(11, weight: FontWeight.w600, color: const Color(0xFF38BDF8)),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ],
                        if (m.provides.isNotEmpty || m.needs.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (m.provides.isNotEmpty) Text('Entrega', style: alnText(11, weight: FontWeight.w700, color: kAlnTextSec)),
                              for (final p in m.provides)
                                BizPortChip(p, provided: true, dense: true, resolution: resolvePort(m, p, provided: true, bank: bank)),
                              if (m.needs.isNotEmpty) Text('Precisa de', style: alnText(11, weight: FontWeight.w700, color: kAlnTextSec)),
                              for (final n in m.needs)
                                BizPortChip(n, provided: false, dense: true, resolution: resolvePort(m, n, provided: false, bank: bank)),
                            ],
                          ),
                        ],
                        const SizedBox(height: 14),
                        Divider(height: 1, color: Colors.white.withValues(alpha: 0.07)),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Icon(Icons.apartment_rounded, size: 13, color: kAlnPrimary.withValues(alpha: 0.9)),
                            const SizedBox(width: 5),
                            Text(widget.infraLabel, style: alnText(11, weight: FontWeight.w800, color: const Color(0xFFC4B5FD))),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                m.usageCount == 0 ? 'Ainda não usado' : 'Em ${m.usageCount} ${m.usageCount == 1 ? 'stack' : 'stacks'}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: alnText(11.5, color: kAlnTextSec),
                              ),
                            ),
                            if (m.totalToolCost > 0)
                              Text('${brl(m.totalToolCost)}/mês', style: alnText(12, weight: FontWeight.w800, color: kBizGreen)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(m.isActive ? Icons.power_settings_new_rounded : Icons.power_off_rounded, size: 15, color: m.isActive ? kBizGreen : kAlnTextSec),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                m.isActive ? 'Ativo' : 'Desativado',
                                style: alnText(12, weight: FontWeight.w800, color: m.isActive ? kBizGreen : kAlnTextSec),
                              ),
                            ),
                            Switch(value: m.isActive, onChanged: _alternarAtivo),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  final String? trailing;
  const _SectionLabel({required this.icon, required this.text, required this.color, this.trailing});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 14, color: color),
      const SizedBox(width: 6),
      Text(text, style: alnText(10.5, weight: FontWeight.w900, color: color).copyWith(letterSpacing: 1.3)),
      const SizedBox(width: 10),
      Expanded(child: Container(height: 1, color: color.withValues(alpha: 0.2))),
      if (trailing != null) ...[
        const SizedBox(width: 10),
        Text(trailing!, style: alnText(11, weight: FontWeight.w800, color: color)),
      ],
    ],
  );
}

/// Capa gerada quando o módulo ainda não tem imagem: gradiente + arcos + ícone da camada.
class _CoverPlaceholder extends StatelessWidget {
  final Color color;
  final IconData icon;
  final int seed;
  const _CoverPlaceholder({required this.color, required this.icon, required this.seed});

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [color.withValues(alpha: 0.55), const Color(0xFF14141C), color.withValues(alpha: 0.2)],
          ),
        ),
      ),
      CustomPaint(painter: _ArcsPainter(color, seed)),
      Align(
        alignment: const Alignment(0.7, -0.2),
        child: Icon(icon, size: 84, color: Colors.white.withValues(alpha: 0.13)),
      ),
    ],
  );
}

class _ArcsPainter extends CustomPainter {
  final Color color;
  final int seed;
  _ArcsPainter(this.color, this.seed);

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(seed);
    final origin = Offset(size.width * (0.55 + rnd.nextDouble() * 0.4), size.height * (0.2 + rnd.nextDouble() * 0.5));
    for (var i = 1; i <= 6; i++) {
      canvas.drawCircle(
        origin,
        28.0 * i,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = Colors.white.withValues(alpha: 0.09 - i * 0.01),
      );
    }
    final dot = Paint()..color = color.withValues(alpha: 0.7);
    for (var i = 0; i < 14; i++) {
      canvas.drawCircle(Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height), 1 + rnd.nextDouble() * 1.8, dot);
    }
  }

  @override
  bool shouldRepaint(_ArcsPainter old) => old.seed != seed || old.color != color;
}

class _Empty extends StatelessWidget {
  final String titulo, texto;
  final VoidCallback? onNovo;
  const _Empty({required this.titulo, required this.texto, required this.onNovo});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 44, horizontal: 20),
    decoration: BoxDecoration(
      color: kAlnSurface,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: kAlnBorder),
    ),
    child: Column(
      children: [
        const Icon(Icons.extension_off_rounded, size: 44, color: kAlnTextSec),
        const SizedBox(height: 12),
        Text(titulo, style: alnText(16, weight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text(texto, textAlign: TextAlign.center, style: alnText(13, color: kAlnTextSec)),
        if (onNovo != null) ...[
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: kAlnPrimary, foregroundColor: Colors.white),
            onPressed: onNovo,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Novo módulo'),
          ),
        ],
      ],
    ),
  );
}
