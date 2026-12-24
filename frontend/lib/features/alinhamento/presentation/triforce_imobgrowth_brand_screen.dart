import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/dynamic_config_service.dart';
import '../../../core/network/convex_client.dart';
import '../data/brand_visual_prompts.dart';
import '../data/business.dart';
import '../data/imob_niche_io.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'design_system_section.dart';
import 'business_brands.dart' show BrandDialog, BrandLogoWidget;
import 'imob_ai_io_dialogs.dart';
import '../data/imob_screen_export.dart';
import 'imob_export_button.dart';
import 'imob_epic_widgets.dart';
import 'imob_narrative_widgets.dart' show kImobAutoRefresh;
import 'infra_workspace_config.dart';
import 'triforce_brand_studio_screen.dart';
import 'triforce_imobgrowth_niche_common.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _kVoice = Color(0xFFA78BFA);
const _kUse = Color(0xFF34D399);
const _kAvoid = Color(0xFFF87171);
const _kMsg = Color(0xFFFBBF24);
const _kNotes = Color(0xFF60A5FA);

Map<String, String> _brandValues(BizBrand b) => {
      'name': b.name,
      'voice_tone': b.voiceTone,
      'personality': b.personality,
      'keywords': b.keywords,
      'service_terms': b.serviceTerms,
      'avoid_terms': b.avoidTerms,
      'master_message': b.masterMessage,
      'commercial_message': b.commercialMessage,
      'notes': b.notes,
    };

List<String> _lines(String s) => imobLines(s.replaceAll(RegExp(r'^\s*[-•*]\s*', multiLine: true), ''));

/// Triforce › Operação › Infraestruturas de IA › ImobGrowth › Marca
///
/// A marca única do ImobGrowth, como um manifesto: quem é, como fala, o vocabulário e as mensagens.
/// Pode ser gerada numa IA externa e importada.
class TriforceImobGrowthBrandScreen extends ConsumerStatefulWidget {
  const TriforceImobGrowthBrandScreen({super.key});

  @override
  ConsumerState<TriforceImobGrowthBrandScreen> createState() => _BrandState();
}

class _BrandState extends ConsumerState<TriforceImobGrowthBrandScreen> {
  /// Importação com os dados do último build: a janela do prompt pode ficar aberta enquanto a tela atualiza.
  VoidCallback _importNow = () {};

  bool _saving = false;
  Timer? _timer;

  /// Muda após gravar nome/cor, para o Brand Studio embutido reler a config.
  int _visualVersion = 0;

  @override
  void initState() {
    super.initState();
    // A tela se atualiza sozinha, sem botão.
    _timer = Timer.periodic(kImobAutoRefresh, (_) {
      if (!mounted || _saving) return;
      ref.invalidate(businessProvider);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? const Color(0xFFB91C1C) : const Color(0xFF065F46),
    ));
  }

  Future<void> _run(Future<void> Function() job, String ok) async {
    setState(() => _saving = true);
    try {
      await job();
      ref.invalidate(businessProvider);
      _snack(ok);
    } catch (e) {
      _snack('$e'.replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveBrand(BizInfra infra, BizBrand? brand, Map<String, String> values, {String? status}) =>
      ref.read(businessRepositoryProvider).salvar('brand', {
        'id': brand?.id,
        'infrastructure_id': infra.id,
        'status': status ?? brand?.status ?? 'ativa',
        'logo_url': brand?.logoUrl ?? '',
        for (final (k, _) in kImobBrandFields) k: values[k] ?? '',
      });

  Future<void> _edit(BizInfra infra, BizBrand? brand) async {
    await showDialog<void>(context: context, builder: (_) => BrandDialog(brand: brand, infrastructures: [infra]));
    ref.invalidate(businessProvider);
  }

  Future<void> _import(BizInfra infra, BizBrand? brand) async {
    final ecosystem = InfraWorkspaceScope.of(context).brandEcosystem;
    final result = await showImobImport<ImobBrandImport>(
      context,
      title: 'Importar marca da IA',
      parse: ImobBrandImport.parse,
      counts: (v) => v.counts,
      allowReplace: brand != null,
    );
    if (result == null) return;
    final values = result.$1.applyTo(brand == null ? <String, String>{} : _brandValues(brand), replace: result.$2);
    if ((values['name'] ?? '').isEmpty) values['name'] = infra.name;
    final name = result.$1.values['name'] ?? '';
    final color = result.$1.primaryColor;
    final applyIdentity = ecosystem != null && (name.isNotEmpty || color.isNotEmpty);
    await _run(() async {
      await _saveBrand(infra, brand, values);
      if (applyIdentity) await _saveIdentity(ecosystem, name: name, color: color);
    }, applyIdentity ? 'Marca importada. Nome e cor da infra atualizados.' : 'Marca importada.');
  }

  /// Grava nome e cor do app da infra. A mutation regrava a linha inteira, então devolve o resto como está.
  Future<void> _saveIdentity(String ecosystem, {required String name, required String color}) async {
    final client = ref.read(convexClientProvider);
    final res = await client.query('system:getConfigByEcosystem', {'ecosystem': ecosystem});
    if (res == null) throw Exception('Marca salva, mas não deu para ler o nome e a cor atuais da infra.');
    await client.mutation('system:updateEcosystemVisuals', {
      'ecosystem': ecosystem,
      'logoUrl': res['logoUrl'],
      'videoUrl': res['videoUrl'],
      'primaryColor': color.isNotEmpty ? color : res['primaryColor'],
      'monthlyPrice': res['monthlyPrice'],
      'setupFee': res['setupFee'],
      'marginPercent': res['marginPercent'],
      'agendaOsFeatures': res['agendaOsFeatures'],
      if (name.isNotEmpty) 'displayName': name.length > 60 ? name.substring(0, 60) : name,
    });
    if (!mounted) return;
    ref.invalidate(ecosystemBrandsProvider);
    setState(() => _visualVersion++);
  }

  /// Edita só os campos de um capítulo, mantendo o resto da marca.
  Future<void> _editFields(
    BizInfra infra,
    BizBrand brand,
    String title,
    List<(String key, String label)> fields,
  ) async {
    final current = _brandValues(brand);
    final v = await showImobFieldsDialog(context, title: title, fields: [
      for (final (k, label) in fields) (label, current[k] ?? '', true),
    ]);
    if (v == null) return;
    final next = {...current, for (var i = 0; i < fields.length; i++) fields[i].$1: v[i]};
    await _run(() => _saveBrand(infra, brand, next), 'Marca salva.');
  }

  Future<void> _archiveOthers(BizInfra infra, List<BizBrand> others) => _run(() async {
        for (final b in others) {
          await _saveBrand(infra, b, _brandValues(b), status: 'arquivada');
        }
      }, '${others.length} marca(s) arquivada(s).');

  Future<void> _prompt(BizInfra infra) async {
    final ecosystem = InfraWorkspaceScope.of(context).brandEcosystem;
    String? currentColor;
    if (ecosystem != null) {
      currentColor = '';
      try {
        final res = await ref.read(convexClientProvider).query('system:getConfigByEcosystem', {'ecosystem': ecosystem});
        currentColor = res?['primaryColor']?.toString() ?? '';
      } catch (_) {
        // Sem a cor atual o prompt ainda pede uma cor.
      }
      if (!mounted) return;
    }
    final infraCtx = watchImobInfraContext(ref, fallbackName: InfraWorkspaceScope.of(context).label);
    final market = watchImobGrowthMarket(ref);
    final focus = market == null ? null : imobFocusNiche(market);
    final persona = ref
        .read(businessProvider)
        .valueOrNull
        ?.personas
        .where((p) => p.infrastructureId == infra.id && p.status != 'arquivada')
        .firstOrNull;
    final cfg = InfraWorkspaceScope.of(context);
    showImobPrompt(
      context,
      title: 'Prompt da marca do ${cfg.label}',
      onImport: _saving ? null : () => _importNow(),
      prompt: buildImobBrandPrompt(
        sector: cfg.sector,
        infraName: cfg.label,
        currentColor: currentColor,
        mechanism: infraCtx.mechanism,
        offer: infraCtx.offer,
        focusNiche: focus == null ? '' : '${focus.name}${focus.description.isEmpty ? '' : ' (${focus.description})'}',
        personaSummary: persona == null ? '' : '${persona.name}${persona.profile.isEmpty ? '' : ': ${persona.profile}'}',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(businessProvider);
    final data = async.valueOrNull;
    final infra = data == null ? null : watchImobGrowthInfra(ref, data);
    final active = data == null || infra == null
        ? const <BizBrand>[]
        : (data.brands.where((b) => b.infrastructureId == infra.id && b.status != 'arquivada').toList()
          ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())));
    final brand = active.firstOrNull;

    final cfg = InfraWorkspaceScope.of(context);
    // Identidade visual (logo, cores e tela de login) do app da infra, mesclada com a marca textual.
    // Infra sem app (brandEcosystem nulo) não tem essa seção.
    final ecosystem = cfg.brandEcosystem;
    final ctxForAi = watchImobInfraContext(ref, fallbackName: InfraWorkspaceScope.of(context).label);
    final marketForAi = watchImobGrowthMarket(ref);
    final focusForAi = marketForAi == null ? null : imobFocusNiche(marketForAi);
    final personaForAi = data?.personas.where((p) => infra != null && p.infrastructureId == infra.id && p.status != 'arquivada').firstOrNull;
    final aiContext = buildBrandInfraContext(
      mechanism: ctxForAi.mechanism,
      offer: ctxForAi.offer,
      focusNiche: focusForAi == null ? '' : '${focusForAi.name}${focusForAi.description.isEmpty ? '' : ' (${focusForAi.description})'}',
      personaSummary: personaForAi == null ? '' : '${personaForAi.name}${personaForAi.profile.isEmpty ? '' : ': ${personaForAi.profile}'}',
    );
    final Widget visual = ecosystem == null
        ? const SizedBox.shrink()
        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SizedBox(height: 24),
            Row(children: [
              Icon(Icons.palette_outlined, color: cfg.accent, size: 20),
              const SizedBox(width: 8),
              Text('Identidade visual · ${cfg.brandAppLabel}', style: alnText(16, weight: FontWeight.w800)),
            ]),
            const SizedBox(height: 12),
            TriforceBrandStudioScreen(key: ValueKey(_visualVersion), initialEcosystem: ecosystem, lockEcosystem: true, embedded: true, aiContext: aiContext),
            DesignSystemSection(
              key: ValueKey('design-$ecosystem'),
              config: cfg,
              brandContext: brand == null
                  ? ''
                  : [
                      if (brand.voiceTone.trim().isNotEmpty) 'Tom de voz: ${brand.voiceTone.trim()}',
                      if (brand.personality.trim().isNotEmpty) 'Personalidade: ${_lines(brand.personality).join(', ')}',
                    ].join('\n'),
            ),
          ]);

    return AlnScaffold(
      navIndex: AlnBottomNav.infraIa,
      backgroundColor: kAlnBackground,
      // LayoutBuilder: durante transições o painel chega a ser medido com ~1px de largura;
      // nesse instante a AppBar estourava (RenderFlex overflow). Abaixo de 160px não desenha nada.
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(kToolbarHeight),
        child: LayoutBuilder(
          builder: (context, c) => c.maxWidth < 160
              ? const SizedBox.shrink()
              : AppBar(
                  backgroundColor: Colors.transparent,
                  elevation: 0,
                  surfaceTintColor: Colors.transparent,
                  title: Row(children: [
                    Icon(Icons.palette_outlined, color: cfg.accent),
                    const SizedBox(width: 10),
                    Flexible(child: Text('${cfg.label} · Marca', style: alnText(18, weight: FontWeight.w800))),
                    if (_saving) ...[
                      const SizedBox(width: 12),
                      const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                    ],
                  ]),
                ),
        ),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(businessProvider)),
        data: (_) {
          if (infra == null) return const ImobWorkspaceGate();
          if (brand == null) {
            _importNow = () => _import(infra, null);
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SizedBox(
                  height: 420,
                  child: _EmptyBrand(
                    busy: _saving,
                    onCreate: () => _edit(infra, null),
                    onPrompt: () => _prompt(infra),
                  ),
                ),
                visual,
              ]),
            );
          }
          _importNow = () => _import(infra, brand);
          final filled = [
            brand.voiceTone,
            brand.personality,
            brand.keywords,
            brand.avoidTerms,
            brand.masterMessage,
            brand.commercialMessage,
          ].where((v) => v.trim().isNotEmpty).length;

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (active.length > 1)
                    Container(
                      margin: const EdgeInsets.only(top: 4),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _kMsg.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _kMsg.withValues(alpha: 0.45)),
                      ),
                      child: Row(children: [
                        const Icon(Icons.info_outline_rounded, color: _kMsg),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Há ${active.length} marcas ativas nesta infra; o ${cfg.label} usa uma só ("${brand.name}"). '
                            'Arquive as outras para manter tudo alinhado.',
                            style: alnText(12.5),
                          ),
                        ),
                        TextButton(
                          onPressed: _saving ? null : () => _archiveOthers(infra, active.skip(1).toList()),
                          child: const Text('Arquivar as outras'),
                        ),
                      ]),
                    ),
                  _Hero(
                    brand: brand,
                    infraName: infra.name,
                    filled: filled,
                    doc: imobBrandExport(infra, brand, label: cfg.label),
                    busy: _saving,
                    onPrompt: () => _prompt(infra),
                    onEdit: () => _edit(infra, brand),
                  ),
                  _Voice(
                    brand: brand,
                    onEdit: () => _editFields(infra, brand, 'Tom de voz e personalidade', const [
                      ('voice_tone', 'Tom de voz'),
                      ('personality', 'Personalidade (uma por linha)'),
                    ]),
                  ),
                  _Vocabulary(
                    brand: brand,
                    onEdit: () => _editFields(infra, brand, 'Vocabulário', const [
                      ('keywords', 'Palavras que falam com o cliente (uma por linha)'),
                      ('service_terms', 'Palavras que descrevem o serviço (uma por linha)'),
                      ('avoid_terms', 'Palavras a evitar (uma por linha)'),
                    ]),
                  ),
                  _Messages(
                    brand: brand,
                    onEdit: () => _editFields(infra, brand, 'Mensagens', const [
                      ('master_message', 'Mensagem-mestra'),
                      ('commercial_message', 'Mensagem comercial'),
                    ]),
                  ),
                  _Backstage(
                    brand: brand,
                    onEdit: () => _editFields(infra, brand, 'Bastidores', const [('notes', 'Observações internas')]),
                  ),
                  visual,
                ]),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ───────────────────────────── Estado vazio ─────────────────────────────

class _EmptyBrand extends StatelessWidget {
  final bool busy;
  final VoidCallback onCreate, onPrompt;
  const _EmptyBrand({required this.busy, required this.onCreate, required this.onPrompt});

  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(colors: [kImobAccent.withValues(alpha: 0.4), _kVoice.withValues(alpha: 0.4)]),
                ),
                child: const Icon(Icons.palette_outlined, size: 44, color: Colors.white),
              ),
              const SizedBox(height: 14),
              Text('Qual é a cara do ${InfraWorkspaceScope.of(context).label}?',
                  textAlign: TextAlign.center, style: alnText(17, weight: FontWeight.w900)),
              const SizedBox(height: 6),
              Text(
                'A marca é uma só: ela dá o tom do site, do comercial, do WhatsApp e do Playbook. '
                'Crie à mão ou gere com a IA e importe.',
                textAlign: TextAlign.center,
                style: alnText(12.5, color: kAlnTextSec),
              ),
              const SizedBox(height: 18),
              Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
                OutlinedButton.icon(
                  onPressed: busy ? null : onCreate,
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Definir marca'),
                ),
                ImobAiButtons(onPrompt: onPrompt),
              ]),
            ]),
          ),
        ),
      );
}

// ───────────────────────────── Hero ─────────────────────────────

class _Hero extends StatelessWidget {
  final BizBrand brand;
  final String infraName;
  final int filled;
  final bool busy;
  final VoidCallback onPrompt, onEdit;
  final ImobExportDoc? doc;
  const _Hero({
    required this.brand,
    required this.infraName,
    required this.filled,
    required this.busy,
    required this.onPrompt,
    required this.onEdit,
    required this.doc,
  });

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 860;
    final ring = ImobProgressRing(
      filled: filled,
      total: 6,
      caption: 'diretrizes',
      colors: const [kImobAccent, _kVoice, _kUse],
    );

    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(mainAxisSize: MainAxisSize.min, children: [
        BrandLogoWidget(logoUrl: brand.logoUrl, name: brand.name, size: 46, radius: 12),
        const SizedBox(width: 12),
        Text('A MARCA · ${infraName.toUpperCase()}',
            style: alnText(11, weight: FontWeight.w800, color: kImobAccent, spacing: 1.6)),
      ]),
      const SizedBox(height: 18),
      ImobGradientText(
        brand.name,
        colors: const [Colors.white, Color(0xFFBAE6FD), _kVoice],
        style: alnText(wide ? 48 : 34, weight: FontWeight.w900, spacing: -0.8).copyWith(height: 1.1),
      ),
      if (brand.masterMessage.isNotEmpty) ...[
        const SizedBox(height: 14),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Text(brand.masterMessage, style: alnText(16, color: Colors.white70).copyWith(height: 1.5)),
        ),
      ],
      const SizedBox(height: 24),
      Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: kImobAiColor,
            foregroundColor: Colors.black,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          ),
          onPressed: onPrompt,
          icon: const Icon(Icons.auto_awesome_rounded, size: 18),
          label: const Text('Gerar prompt de IA'),
        ),
        ImobDocExportButton(doc: doc),
        TextButton.icon(
          onPressed: onEdit,
          icon: const Icon(Icons.edit_outlined, size: 16),
          label: const Text('Editar tudo e logo'),
        ),
      ]),
    ]);

    return ImobReveal(
      child: Stack(children: [
        Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: ImobGlowPainter(kImobAccent, _kVoice)))),
        Padding(
          padding: EdgeInsets.fromLTRB(0, wide ? 48 : 30, 0, wide ? 40 : 28),
          child: wide
              ? Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                  Expanded(child: text),
                  const SizedBox(width: 40),
                  ring,
                ])
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [text, const SizedBox(height: 26), ring]),
        ),
      ]),
    );
  }
}

// ───────────────────────────── 1 · Voz ─────────────────────────────

class _Voice extends StatelessWidget {
  final BizBrand brand;
  final VoidCallback onEdit;
  const _Voice({required this.brand, required this.onEdit});

  static const _icons = [
    Icons.diamond_outlined,
    Icons.favorite_border_rounded,
    Icons.bolt_rounded,
    Icons.shield_outlined,
    Icons.explore_outlined,
  ];

  @override
  Widget build(BuildContext context) {
    final traits = _lines(brand.personality);
    final wide = MediaQuery.sizeOf(context).width >= 700;
    return ImobChapter(
      number: 1,
      title: 'A voz',
      subtitle: 'Como a marca fala e quem ela é quando fala',
      color: _kVoice,
      onEdit: onEdit,
      collapsible: true,
      child: brand.voiceTone.trim().isEmpty && traits.isEmpty
          ? const ImobChapterHint('Tom de voz ainda não definido.')
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (brand.voiceTone.trim().isNotEmpty)
                ImobReveal(
                  child: Stack(children: [
                    Positioned(
                      top: -14,
                      left: -4,
                      child: Icon(Icons.record_voice_over_rounded, size: 96, color: _kVoice.withValues(alpha: 0.14)),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 24, 8, 8),
                      child: ImobGradientText(
                        brand.voiceTone,
                        colors: const [Colors.white, Color(0xFFDDD6FE), _kVoice],
                        style: alnText(wide ? 25 : 19, weight: FontWeight.w800, spacing: -0.3).copyWith(height: 1.35),
                      ),
                    ),
                  ]),
                ),
              if (traits.isNotEmpty) ...[
                const SizedBox(height: 24),
                imobLabel('Personalidade', kAlnTextSec),
                const SizedBox(height: 12),
                imobGrid(min: 240, [
                  for (var i = 0; i < traits.length; i++)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [_kVoice.withValues(alpha: 0.16), kAlnSurface],
                        ),
                        border: Border.all(color: _kVoice.withValues(alpha: 0.4)),
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(shape: BoxShape.circle, color: _kVoice.withValues(alpha: 0.18)),
                          child: Icon(_icons[i % _icons.length], size: 18, color: _kVoice),
                        ),
                        const SizedBox(height: 10),
                        Text(traits[i], style: alnText(13.5, weight: FontWeight.w700).copyWith(height: 1.4)),
                      ]),
                    ),
                ]),
              ],
            ]),
    );
  }
}

// ───────────────────────────── 2 · Vocabulário ─────────────────────────────

class _Vocabulary extends StatelessWidget {
  final BizBrand brand;
  final VoidCallback onEdit;
  const _Vocabulary({required this.brand, required this.onEdit});

  Widget _side(String title, String subtitle, IconData icon, Color color, List<String> words, {required bool avoid}) =>
      Container(
        padding: const EdgeInsets.all(18),
        decoration: imobPanel(color, fill: 0.07, border: 0.4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 8),
            imobLabel(title, color),
          ]),
          const SizedBox(height: 4),
          Text(subtitle, style: alnText(11.5, color: kAlnTextSec)),
          const SizedBox(height: 14),
          if (words.isEmpty)
            const ImobEmptyHint('Nada por aqui ainda.')
          else
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final w in words)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0B0D13),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: color.withValues(alpha: 0.5)),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(avoid ? Icons.close_rounded : Icons.check_rounded, size: 14, color: color),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        w,
                        style: alnText(12.5, weight: FontWeight.w700, color: avoid ? Colors.white60 : Colors.white).copyWith(
                          decoration: avoid ? TextDecoration.lineThrough : null,
                          decorationColor: color,
                        ),
                      ),
                    ),
                  ]),
                ),
            ]),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final use = _lines(brand.keywords);
    final service = _lines(brand.serviceTerms);
    final avoid = _lines(brand.avoidTerms);
    return ImobChapter(
      number: 2,
      title: 'O vocabulário',
      subtitle: 'As palavras que a marca abraça e as que ela nunca diz',
      color: _kUse,
      onEdit: onEdit,
      collapsible: true,
      child: use.isEmpty && service.isEmpty && avoid.isEmpty
          ? const ImobChapterHint('Vocabulário ainda não definido.')
          : ImobReveal(
              child: imobGrid(min: 320, [
                _side('Falam com o ${InfraWorkspaceScope.of(context).sector.customer}', 'O que só a marca diz',
                    Icons.thumb_up_alt_rounded, _kUse, use, avoid: false),
                _side('Descrevem o serviço', 'O que é entregue, sem ser assinatura da marca', Icons.sell_outlined, _kNotes,
                    service, avoid: false),
                _side('Nunca dizemos', 'Termos que barateiam a marca ou geram desconfiança', Icons.block_rounded, _kAvoid,
                    avoid, avoid: true),
              ]),
            ),
    );
  }
}

// ───────────────────────────── 3 · Mensagens ─────────────────────────────

class _Messages extends StatelessWidget {
  final BizBrand brand;
  final VoidCallback onEdit;
  const _Messages({required this.brand, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 700;
    return ImobChapter(
      number: 3,
      title: 'As mensagens',
      subtitle: 'A frase que resume a marca e o pitch que o ${InfraWorkspaceScope.of(context).sector.customer} leva',
      color: _kMsg,
      onEdit: onEdit,
      collapsible: true,
      child: brand.masterMessage.trim().isEmpty && brand.commercialMessage.trim().isEmpty
          ? const ImobChapterHint('Mensagens ainda não definidas.')
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (brand.masterMessage.trim().isNotEmpty)
                ImobReveal(
                  child: ImobPulse(
                    builder: (context, t) => Container(
                      padding: EdgeInsets.all(wide ? 32 : 22),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [_kMsg.withValues(alpha: 0.20), const Color(0xFF17120A)],
                        ),
                        border: Border.all(color: _kMsg.withValues(alpha: 0.45 + 0.3 * t)),
                        boxShadow: [BoxShadow(color: _kMsg.withValues(alpha: 0.08 + 0.18 * t), blurRadius: 26 + 14 * t)],
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Icon(Icons.format_quote_rounded, size: 34, color: _kMsg.withValues(alpha: 0.7)),
                          const SizedBox(width: 6),
                          imobLabel('Mensagem-mestra', _kMsg),
                        ]),
                        const SizedBox(height: 8),
                        ImobGradientText(
                          brand.masterMessage,
                          colors: const [Colors.white, Color(0xFFFDE68A), _kMsg],
                          style: alnText(wide ? 30 : 22, weight: FontWeight.w900, spacing: -0.4).copyWith(height: 1.25),
                        ),
                      ]),
                    ),
                  ),
                ),
              if (brand.commercialMessage.trim().isNotEmpty) ...[
                const SizedBox(height: 24),
                Row(children: [
                  const Icon(Icons.campaign_rounded, size: 16, color: _kMsg),
                  const SizedBox(width: 6),
                  imobLabel('O pitch do ${InfraWorkspaceScope.of(context).sector.customer}', _kMsg),
                ]),
                const SizedBox(height: 12),
                ImobReveal(
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                    decoration: const BoxDecoration(
                      color: Color(0xFF0B0D13),
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(18),
                        topRight: Radius.circular(18),
                        bottomRight: Radius.circular(18),
                        bottomLeft: Radius.circular(4),
                      ),
                      border: Border.fromBorderSide(BorderSide(color: kAlnBorder)),
                    ),
                    child: Text('“${brand.commercialMessage}”',
                        style: alnText(wide ? 15 : 13.5, color: Colors.white70).copyWith(height: 1.55)),
                  ),
                ),
              ],
            ]),
    );
  }
}

// ───────────────────────────── 4 · Bastidores ─────────────────────────────

class _Backstage extends StatelessWidget {
  final BizBrand brand;
  final VoidCallback onEdit;
  const _Backstage({required this.brand, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final notes = _lines(brand.notes);
    return ImobChapter(
      number: 4,
      title: 'Bastidores',
      subtitle: 'Princípios que a marca não quebra',
      color: _kNotes,
      onEdit: onEdit,
      collapsible: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        notes.isEmpty
            ? const ImobChapterHint('Sem princípios registrados.')
            : imobGrid(min: 340, [
                for (final n in notes)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: imobPanel(_kNotes, fill: 0.07),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Icon(Icons.push_pin_outlined, size: 16, color: _kNotes),
                      const SizedBox(width: 10),
                      Expanded(child: Text(n, style: alnText(13, color: Colors.white70).copyWith(height: 1.45))),
                    ]),
                  ),
              ]),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => context.go(infraPath(context, 'manuais')),
            icon: const Icon(Icons.library_books_outlined, size: 16),
            label: const Text('Vendas, onboarding, suporte e jurídico ficam nos Manuais'),
          ),
        ),
      ]),
    );
  }
}

