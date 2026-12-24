import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/business_market.dart';
import '../data/company_map.dart';
import '../data/imob_niche_io.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'imob_ai_io_dialogs.dart';
import '../data/imob_screen_export.dart';
import 'imob_export_button.dart';
import 'infra_workspace_config.dart';
import 'triforce_imobgrowth_niche_common.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _kFocus = Color(0xFFF59E0B);

/// Triforce › … › ImobGrowth › Nichos › `nicho`
///
/// Tela dedicada de um nicho, focada em Market Data e Niche Score, com prompt/importação de IA.
/// As dores ficam na tela Dores (nicho em foco); custos e "A conta" em Precificação.
class TriforceImobGrowthNicheScreen extends ConsumerStatefulWidget {
  final String nicheId;
  const TriforceImobGrowthNicheScreen({super.key, required this.nicheId});

  @override
  ConsumerState<TriforceImobGrowthNicheScreen> createState() => _NicheState();
}

class _NicheState extends ConsumerState<TriforceImobGrowthNicheScreen> {
  /// Importação com os dados do último build: a janela do prompt pode ficar aberta enquanto a tela atualiza.
  VoidCallback _importNow = () {};

  MarketNiche? _draft; // edição local até salvar
  bool _saving = false;

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? const Color(0xFFB91C1C) : const Color(0xFF065F46),
    ));
  }

  List<MarketNiche> _all(CompanyRow market) => MarketStructuredData.fromDetails(companyRow(market['details'])).niches;

  Future<void> _save(CompanyRow market, MarketNiche niche, {bool focus = false, String ok = 'Nicho salvo.'}) async {
    setState(() => _saving = true);
    try {
      final stamped = niche.copyWith(lastMappedAt: DateTime.now().toIso8601String());
      var list = [for (final n in _all(market)) n.id == niche.id ? stamped : n];
      if (focus) list = setImobFocus(list, niche.id);
      await saveImobNiches(ref, market, list);
      if (mounted) setState(() => _draft = null);
      _snack(ok);
    } catch (e) {
      _snack('$e'.replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _edit(MarketNiche next) => setState(() => _draft = next);

  Future<void> _import(MarketNiche current) async {
    final result = await showImobImport<ImobNicheImport>(
      context,
      title: 'Importar Market Data e Niche Score',
      parse: (t) => ImobNicheImport.parse(t, kImobNicheDataSections),
      counts: (v) => v.counts,
    );
    if (result == null) return;
    _edit(result.$1.applyTo(current, replace: result.$2));
    _snack('Importado. Revise e clique em "Salvar".');
  }

  Future<bool> _confirmLeave() async {
    if (_draft == null) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('Descartar alterações?', style: alnText(15, weight: FontWeight.w800)),
        content: Text('Há alterações neste nicho que ainda não foram salvas.', style: alnText(13, color: kAlnTextSec)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Continuar editando')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Descartar')),
        ],
      ),
    );
    return ok == true;
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(businessMarketsProvider);
    final market = watchImobGrowthMarket(ref);
    final infraCtx = watchImobInfraContext(ref, fallbackName: InfraWorkspaceScope.of(context).label);
    final saved = market == null ? null : _all(market).where((n) => n.id == widget.nicheId).firstOrNull;
    final niche = _draft ?? saved;
    final dirty = _draft != null;

    return PopScope(
      canPop: !dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmLeave() && context.mounted) {
          setState(() => _draft = null);
          context.pop();
        }
      },
      child: AlnScaffold(
        navIndex: AlnBottomNav.infraIa,
        backgroundColor: kAlnBackground,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            tooltip: 'Voltar para Nichos',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () async {
              if (await _confirmLeave() && context.mounted) {
                setState(() => _draft = null);
                context.go(infraPath(context, 'nichos'));
              }
            },
          ),
          title: Row(children: [
            const Icon(Icons.hub_rounded, color: kImobAccent),
            const SizedBox(width: 10),
            Flexible(
              child: Text('Nicho · ${niche?.name ?? ''}',
                  overflow: TextOverflow.ellipsis, style: alnText(18, weight: FontWeight.w800)),
            ),
          ]),
          actions: [
            if (dirty)
              TextButton(onPressed: () => setState(() => _draft = null), child: const Text('Descartar')),
            if (niche != null && market != null)
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: dirty ? const Color(0xFF34D399) : kImobAccent,
                      foregroundColor: dirty ? Colors.black : Colors.white),
                  onPressed: _saving || !dirty ? null : () => _save(market, niche),
                  icon: _saving
                      ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.save_rounded, size: 18),
                  label: Text(dirty ? 'Salvar alterações' : 'Salvo'),
                ),
              ),
          ],
        ),
        body: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(businessMarketsProvider)),
          data: (_) {
            if (market == null) return const ImobWorkspaceGate();
            if (niche == null) {
              return Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('Nicho não encontrado.', style: alnText(14, weight: FontWeight.w700)),
                  TextButton(
                    onPressed: () => context.go(infraPath(context, 'nichos')),
                    child: const Text('Voltar para Nichos'),
                  ),
                ]),
              );
            }
            _importNow = () => _import(niche);
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
              children: [
                _Header(
                  niche: niche,
                  busy: _saving,
                  doc: imobNicheDoc(market, niche, label: InfraWorkspaceScope.of(context).label),
                  onEdit: _edit,
                  onFocus: () => _save(market, niche, focus: true, ok: '"${niche.name}" agora é o nicho em foco.'),
                  onPrompt: () => showImobPrompt(
                    context,
                    title: 'Prompt · Market Data e Niche Score',
                    prompt: buildImobNichePrompt(niche,
                        infraName: infraCtx.name,
                        mechanism: infraCtx.mechanism,
                        offer: infraCtx.offer,
                        sector: InfraWorkspaceScope.of(context).sector),
                    onImport: _saving ? null : () => _importNow(),
                  ),
                ),
                const SizedBox(height: 16),
                LayoutBuilder(builder: (context, c) {
                  final data = _MarketDataPanel(niche: niche, onEdit: _edit);
                  final score = _ScorePanel(niche: niche, onEdit: _edit);
                  if (c.maxWidth < 1100) {
                    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      data,
                      const SizedBox(height: 16),
                      score,
                    ]);
                  }
                  return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(flex: 6, child: data),
                    const SizedBox(width: 16),
                    Expanded(flex: 5, child: score),
                  ]);
                }),
                const SizedBox(height: 16),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  if (niche.isEmFoco)
                    OutlinedButton.icon(
                      onPressed: () => context.go(infraPath(context, 'dores')),
                      icon: const Icon(Icons.healing_rounded, size: 16),
                      label: const Text('Ver as dores deste nicho'),
                    ),
                  OutlinedButton.icon(
                    onPressed: () => context.go(infraPath(context, 'precificacao')),
                    icon: const Icon(Icons.price_change_outlined, size: 16),
                    label: const Text('Custos e A conta em Precificação'),
                  ),
                ]),
              ],
            );
          },
        ),
      ),
    );
  }
}

// ───────────────────────────── Cabeçalho ─────────────────────────────

class _Header extends StatelessWidget {
  final MarketNiche niche;
  final bool busy;
  final ValueChanged<MarketNiche> onEdit;
  final VoidCallback onFocus, onPrompt;
  final ImobExportDoc doc;
  const _Header({
    required this.niche,
    required this.busy,
    required this.onEdit,
    required this.onFocus,
    required this.onPrompt,
    required this.doc,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              (niche.isEmFoco ? _kFocus : kImobAccent).withValues(alpha: 0.14),
              kAlnSurface,
            ],
          ),
          border: Border.all(color: (niche.isEmFoco ? _kFocus : kImobAccent).withValues(alpha: 0.4)),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                if (niche.isEmFoco)
                  _Badge(Icons.star_rounded, 'EM FOCO', _kFocus)
                else if (!niche.isArquivado)
                  TextButton.icon(
                    onPressed: busy ? null : onFocus,
                    icon: const Icon(Icons.star_outline_rounded, size: 16, color: _kFocus),
                    label: const Text('Definir como foco'),
                  ),
                if (niche.isArquivado) _Badge(Icons.archive_outlined, 'ARQUIVADO', kAlnTextSec),
                Text('Mapeado: ${niche.lastMappedLabel}', style: alnText(11, color: kAlnTextSec)),
              ]),
              const SizedBox(height: 8),
              _InlineText(
                value: niche.name,
                hint: 'Nome do nicho',
                style: alnText(22, weight: FontWeight.w900),
                onChanged: (v) => onEdit(niche.copyWith(name: v)),
              ),
              _InlineText(
                value: niche.description,
                hint: 'Problema central do nicho em 1 a 2 frases',
                maxLines: 3,
                style: alnText(13, color: kAlnTextSec),
                onChanged: (v) => onEdit(niche.copyWith(description: v)),
              ),
              const SizedBox(height: 12),
              ImobAiButtons(onPrompt: onPrompt, trailing: ImobDocExportButton(compact: true, doc: doc)),
            ]),
          ),
          const SizedBox(width: 16),
          ImobScoreRing(total: niche.score.totalScore, size: 104),
        ]),
      );
}

class _Badge extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  const _Badge(this.icon, this.text, this.color);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color.withValues(alpha: 0.5)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(text, style: alnText(10.5, weight: FontWeight.w900, color: color, spacing: 0.8)),
        ]),
      );
}

/// Campo de texto "invisível" que parece texto até receber foco.
class _InlineText extends StatefulWidget {
  final String value;
  final String hint;
  final TextStyle style;
  final int maxLines;
  final ValueChanged<String> onChanged;
  const _InlineText({
    required this.value,
    required this.hint,
    required this.style,
    required this.onChanged,
    this.maxLines = 1,
  });

  @override
  State<_InlineText> createState() => _InlineTextState();
}

class _InlineTextState extends State<_InlineText> {
  late final _ctrl = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(covariant _InlineText old) {
    super.didUpdateWidget(old);
    if (widget.value != _ctrl.text) _ctrl.text = widget.value;
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
        controller: _ctrl,
        style: widget.style,
        minLines: 1,
        maxLines: widget.maxLines,
        decoration: InputDecoration(
          isDense: true,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          filled: false,
          contentPadding: const EdgeInsets.symmetric(vertical: 4),
          hintText: widget.hint,
          hintStyle: widget.style.copyWith(color: kAlnTextSec.withValues(alpha: 0.6)),
        ),
        onChanged: widget.onChanged,
      );
}

/// Campo compacto (De/Até, valores) com borda.
class _Field extends StatefulWidget {
  final String value;
  final String label;
  final ValueChanged<String> onChanged;
  final int maxLines;
  const _Field({required this.value, required this.label, required this.onChanged, this.maxLines = 1});

  @override
  State<_Field> createState() => _FieldState();
}

class _FieldState extends State<_Field> {
  late final _ctrl = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(covariant _Field old) {
    super.didUpdateWidget(old);
    if (widget.value != _ctrl.text) _ctrl.text = widget.value;
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
        controller: _ctrl,
        minLines: 1,
        maxLines: widget.maxLines,
        style: alnText(13, weight: FontWeight.w700),
        decoration: InputDecoration(isDense: true, labelText: widget.label),
        onChanged: widget.onChanged,
      );
}

// ───────────────────────────── Market Data ─────────────────────────────

class _MarketDataPanel extends StatelessWidget {
  final MarketNiche niche;
  final ValueChanged<MarketNiche> onEdit;
  const _MarketDataPanel({required this.niche, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final d = niche.marketData;
    void set(MarketNicheMarketData next) => onEdit(niche.copyWith(marketData: next));

    Widget range(IconData icon, String title, String hint, String min, String max,
            MarketNicheMarketData Function(String) setMin, MarketNicheMarketData Function(String) setMax) =>
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF0B0D13),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: kAlnBorder),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(icon, size: 16, color: kImobAccent),
              const SizedBox(width: 6),
              Expanded(child: Text(title, style: alnText(13, weight: FontWeight.w800))),
            ]),
            Text(hint, style: alnText(11, color: kAlnTextSec)),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: _Field(value: min, label: 'De', onChanged: (v) => set(setMin(v)))),
              const SizedBox(width: 8),
              Expanded(child: _Field(value: max, label: 'Até', onChanged: (v) => set(setMax(v)))),
            ]),
          ]),
        );

    final cards = [
      range(Icons.storefront_rounded, 'Nº de negócios', 'Quantos existem no Brasil/região', d.numEmpresasMin,
          d.numEmpresasMax, (v) => d.copyWith(numEmpresasMin: v), (v) => d.copyWith(numEmpresasMax: v)),
      range(Icons.trending_up_rounded, 'Crescimento anual', '% ao ano', d.crescimentoMin, d.crescimentoMax,
          (v) => d.copyWith(crescimentoMin: v), (v) => d.copyWith(crescimentoMax: v)),
      range(Icons.groups_2_outlined, 'Capacidade', 'Clientes/atendimentos por mês', d.capacidadeMin, d.capacidadeMax,
          (v) => d.copyWith(capacidadeMin: v), (v) => d.copyWith(capacidadeMax: v)),
      range(Icons.payments_outlined, 'Receita anual', 'Faturamento típico (R\$)', d.receitaMin, d.receitaMax,
          (v) => d.copyWith(receitaMin: v), (v) => d.copyWith(receitaMax: v)),
      range(Icons.all_inclusive_rounded, 'LTV', 'Valor de um cliente na retenção (R\$)', d.ltvMin, d.ltvMax,
          (v) => d.copyWith(ltvMin: v), (v) => d.copyWith(ltvMax: v)),
    ];

    return ImobSection(
      title: 'Market Data',
      subtitle: 'Tamanho e economia do nicho',
      icon: Icons.table_chart_outlined,
      color: kImobAccent,
      onEdit: null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Field(
          value: d.cidadeFoco,
          label: 'Cidade / região de foco',
          onChanged: (v) => set(d.copyWith(cidadeFoco: v)),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(builder: (context, c) {
          final cols = c.maxWidth >= 620 ? 2 : 1;
          final w = (c.maxWidth - (cols - 1) * 10) / cols;
          return Wrap(spacing: 10, runSpacing: 10, children: [for (final card in cards) SizedBox(width: w, child: card)]);
        }),
        const SizedBox(height: 14),
        Row(children: [
          const Icon(Icons.sell_outlined, size: 16, color: kImobAccent),
          const SizedBox(width: 6),
          Expanded(child: Text('Tickets', style: alnText(13, weight: FontWeight.w800))),
          TextButton.icon(
            onPressed: () => set(d.copyWith(tickets: [...d.tickets, const MarketTicketItem(label: 'Novo ticket')])),
            icon: const Icon(Icons.add_rounded, size: 16),
            label: const Text('Adicionar'),
          ),
        ]),
        if (d.tickets.isEmpty) const ImobEmptyHint('Quanto esse nicho pagaria (setup, mensalidade, anual).'),
        for (var i = 0; i < d.tickets.length; i++)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: _TicketRow(
              key: ValueKey('ticket_$i'),
              ticket: d.tickets[i],
              onChanged: (t) => set(d.copyWith(tickets: [...d.tickets]..[i] = t)),
              onRemove: () => set(d.copyWith(tickets: [...d.tickets]..removeAt(i))),
            ),
          ),
        const SizedBox(height: 14),
        _Field(
          value: d.facilidadeEncontrar,
          label: 'Facilidade de encontrar (onde e como achar)',
          maxLines: 3,
          onChanged: (v) => set(d.copyWith(facilidadeEncontrar: v)),
        ),
        const SizedBox(height: 10),
        _Field(
          value: d.facilidadeReunioes,
          label: 'Facilidade de reuniões (como chegar no decisor)',
          maxLines: 3,
          onChanged: (v) => set(d.copyWith(facilidadeReunioes: v)),
        ),
        const SizedBox(height: 10),
        _Field(
          value: d.potencialEconomico,
          label: 'Potencial econômico',
          maxLines: 3,
          onChanged: (v) => set(d.copyWith(potencialEconomico: v)),
        ),
      ]),
    );
  }
}

class _TicketRow extends StatelessWidget {
  final MarketTicketItem ticket;
  final ValueChanged<MarketTicketItem> onChanged;
  final VoidCallback onRemove;
  const _TicketRow({super.key, required this.ticket, required this.onChanged, required this.onRemove});

  MarketTicketItem _copy({String? label, String? type, String? min, String? max}) => MarketTicketItem(
        label: label ?? ticket.label,
        type: type ?? ticket.type,
        min: min ?? ticket.min,
        max: max ?? ticket.max,
      );

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(flex: 4, child: _Field(value: ticket.label, label: 'Serviço', onChanged: (v) => onChanged(_copy(label: v)))),
        const SizedBox(width: 8),
        SizedBox(
          width: 110,
          child: DropdownButtonFormField<String>(
            initialValue: const ['Único', 'Mensal', 'Anual'].contains(ticket.type) ? ticket.type : 'Único',
            isDense: true,
            decoration: const InputDecoration(isDense: true, labelText: 'Tipo'),
            items: [for (final t in const ['Único', 'Mensal', 'Anual']) DropdownMenuItem(value: t, child: Text(t))],
            onChanged: (v) => onChanged(_copy(type: v)),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(flex: 2, child: _Field(value: ticket.min, label: 'De (R\$)', onChanged: (v) => onChanged(_copy(min: v)))),
        const SizedBox(width: 8),
        Expanded(flex: 2, child: _Field(value: ticket.max, label: 'Até (R\$)', onChanged: (v) => onChanged(_copy(max: v)))),
        IconButton(
          tooltip: 'Remover',
          onPressed: onRemove,
          icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
        ),
      ]);
}

// ───────────────────────────── Niche Score ─────────────────────────────

class _ScorePanel extends StatelessWidget {
  final MarketNiche niche;
  final ValueChanged<MarketNiche> onEdit;
  const _ScorePanel({required this.niche, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final s = niche.score;
    final values = [for (final (k, _, _) in kImobScoreCriteria) imobScoreOf(s, k)];
    final total = s.totalScore;
    final color = imobScoreColor(total);

    void setScore(String key, int v) {
      final json = s.toJson()..[key] = v;
      onEdit(niche.copyWith(score: MarketNicheScore.fromJson(json)));
    }

    return ImobSection(
      title: 'Niche Score',
      subtitle: '${s.evaluatedCount} de 10 critérios avaliados · $total/50 · ${imobScoreLabel(total)}',
      icon: Icons.radar_rounded,
      color: color,
      onEdit: null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(
          child: SizedBox(
            width: 260,
            height: 260,
            child: CustomPaint(
              painter: _RadarPainter(values: values, color: color),
              child: Center(child: ImobScoreRing(total: total, size: 78)),
            ),
          ),
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < kImobScoreCriteria.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(kImobScoreCriteria[i].$2, style: alnText(12.5, weight: FontWeight.w700)),
                  Text(kImobScoreCriteria[i].$3, style: alnText(10.5, color: kAlnTextSec)),
                ]),
              ),
              for (var v = 0; v <= 5; v++)
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => setScore(kImobScoreCriteria[i].$1, v),
                    child: Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: values[i] == v ? imobScoreColor(v * 10).withValues(alpha: 0.85) : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: values[i] == v ? Colors.transparent : kAlnBorder),
                      ),
                      child: Text('$v',
                          style: alnText(12,
                              weight: FontWeight.w800, color: values[i] == v ? Colors.black : kAlnTextSec)),
                    ),
                  ),
                ),
            ]),
          ),
      ]),
    );
  }
}

class _RadarPainter extends CustomPainter {
  final List<int> values;
  final Color color;
  _RadarPainter({required this.values, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = math.min(size.width, size.height) / 2 - 8;
    final n = values.length;
    Offset point(int i, double r) {
      final a = -math.pi / 2 + 2 * math.pi * i / n;
      return center + Offset(math.cos(a) * r, math.sin(a) * r);
    }

    final grid = Paint()
      ..color = kAlnBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var level = 1; level <= 5; level++) {
      final path = Path();
      for (var i = 0; i < n; i++) {
        final p = point(i, radius * level / 5);
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path..close(), grid);
    }
    for (var i = 0; i < n; i++) {
      canvas.drawLine(center, point(i, radius), grid);
    }

    final shape = Path();
    for (var i = 0; i < n; i++) {
      final p = point(i, radius * values[i].clamp(0, 5) / 5);
      i == 0 ? shape.moveTo(p.dx, p.dy) : shape.lineTo(p.dx, p.dy);
    }
    shape.close();
    canvas.drawPath(shape, Paint()..color = color.withValues(alpha: 0.22));
    canvas.drawPath(
      shape,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant _RadarPainter old) => old.values.toString() != values.toString() || old.color != color;
}
