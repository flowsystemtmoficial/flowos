import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/business.dart';
import '../data/business_market.dart';
import '../data/company_map.dart';
import '../data/imob_market_map.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'imob_ai_io_dialogs.dart';
import 'triforce_imobgrowth_niche_common.dart';

const _kStageColors = {
  'atrai': Color(0xFF38BDF8),
  'captura': Color(0xFF818CF8),
  'converte': Color(0xFF10B981),
  'entrega': Color(0xFFF59E0B),
  'fideliza': Color(0xFFF472B6),
};
const _kGood = Color(0xFF34D399);
const _kBad = Color(0xFFF87171);
const _kAi = Color(0xFFA78BFA);

/// Triforce › Operação › Infraestruturas de IA › ImobGrowth › Mercado
///
/// Mapa do mercado da infraestrutura ImobGrowth. O mercado "Imobiliário" é criado e vinculado
/// pelo próprio sistema (workspace do ImobGrowth): não se troca nem se desvincula.
/// O mapeamento pode ser gerado numa IA externa (prompt pronto) e importado de volta.
class TriforceImobGrowthMarketScreen extends ConsumerStatefulWidget {
  const TriforceImobGrowthMarketScreen({super.key});

  @override
  ConsumerState<TriforceImobGrowthMarketScreen> createState() => _MarketState();
}

class _MarketState extends ConsumerState<TriforceImobGrowthMarketScreen> {
  bool _saving = false;

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? const Color(0xFFB91C1C) : const Color(0xFF065F46),
    ));
  }

  static Map<String, dynamic> _details(CompanyRow market) {
    final raw = market['details'];
    if (raw is String) {
      try {
        return companyRow(jsonDecode(raw));
      } catch (_) {
        return {};
      }
    }
    return companyRow(raw);
  }

  static String _today() {
    final d = DateTime.now();
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  Future<void> _save(CompanyRow market, ImobMarketMap map, {String ok = 'Mapeamento salvo.'}) async {
    setState(() => _saving = true);
    try {
      final stamped = map.merge(const ImobMarketMap(), atualizadoEm: _today());
      await ref.read(marketRepositoryProvider).save({
        'id': market['id'],
        'revision': market['revision'] ?? 0,
        'name': market['name'],
        'status': market['status'] ?? 'ativo',
        'details': {..._details(market), ...stamped.toDetailsFields()},
      });
      ref.invalidate(businessMarketsProvider);
      _snack(ok);
    } catch (e) {
      _snack('$e'.replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _showPrompt(BizInfra? infra) async {
    final f = infra?.foundation.values ?? const <String, String>{};
    final prompt = buildImobMarketPrompt(
      infraName: infra?.name ?? 'ImobGrowth',
      mechanism: f['mechanism'] ?? '',
      offer: f['offer_definition'] ?? '',
      niche: f['niche'] ?? '',
    );
    await showImobPrompt(context, title: 'Prompt do mapeamento de mercado', prompt: prompt);
  }

  Future<void> _import(CompanyRow market, ImobMarketMap current) async {
    final result = await showImobImport<ImobMarketMap>(
      context,
      title: 'Importar mapeamento da IA',
      parse: ImobMarketMap.fromAiText,
      counts: (m) => m.counts,
    );
    if (result == null) return;
    final (incoming, replace) = result;
    await _save(market, current.merge(incoming, replace: replace),
        ok: replace ? 'Mapeamento substituído pela importação.' : 'Mapeamento mesclado com a importação.');
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(businessMarketsProvider);
    final market = watchImobGrowthMarket(ref);
    final business = ref.watch(businessProvider).valueOrNull;
    final infra = business == null ? null : watchImobGrowthInfra(ref, business);

    return AlnScaffold(
      navIndex: AlnBottomNav.infraIa,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Row(children: [
          const Icon(Icons.public_rounded, color: kImobAccent),
          const SizedBox(width: 10),
          Flexible(child: Text('ImobGrowth · Mercado', style: alnText(18, weight: FontWeight.w800))),
          if (_saving) ...[
            const SizedBox(width: 12),
            const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
          ],
        ]),
        actions: [
          IconButton(
            tooltip: 'Atualizar',
            onPressed: () {
              ref.invalidate(businessMarketsProvider);
              ref.invalidate(imobGrowthWorkspaceProvider);
            },
            icon: const Icon(Icons.refresh_rounded, color: kAlnTextSec),
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Erro ao carregar o mercado: $e', style: alnText(13, color: Colors.redAccent))),
        data: (_) {
          if (market == null) return const ImobWorkspaceGate();
          final map = ImobMarketMap.fromDetails(_details(market));
          void save(ImobMarketMap next) => _save(market, next);

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            children: [
              _Hero(
                name: '${market['name'] ?? 'Imobiliário'}',
                infraName: infra?.name ?? 'ImobGrowth',
                map: map,
                busy: _saving,
                onPrompt: () => _showPrompt(infra),
                onImport: () => _import(market, map),
                onEditSummary: () async {
                  final v = await _editFields(context, 'Resumo do mercado', [
                    ('Tese em uma linha', map.teseUmaLinha, false),
                    ('Resumo / panorama', map.resumo, true),
                  ]);
                  if (v != null) {
                    save(_replace(map, teseUmaLinha: v[0], resumo: v[1]));
                  }
                },
              ),
              const SizedBox(height: 18),
              _SectorSection(map: map, onSave: save),
              const SizedBox(height: 14),
              _SizeSection(map: map, onSave: save),
              const SizedBox(height: 14),
              _SegmentsSection(map: map, onSave: save),
              const SizedBox(height: 14),
              _JourneySection(map: map, onSave: save),
              const SizedBox(height: 14),
              _PlayersSection(map: map, onSave: save),
              const SizedBox(height: 14),
              _TrendsSection(map: map, onSave: save),
              const SizedBox(height: 14),
              _ThesesSection(map: map, onSave: save),
              const SizedBox(height: 14),
              _SourcesSection(map: map, onSave: save),
            ],
          );
        },
      ),
    );
  }
}

// ───────────────────────────── Hero ─────────────────────────────

class _Hero extends StatelessWidget {
  final String name, infraName;
  final ImobMarketMap map;
  final bool busy;
  final VoidCallback onPrompt, onImport, onEditSummary;
  const _Hero({
    required this.name,
    required this.infraName,
    required this.map,
    required this.busy,
    required this.onPrompt,
    required this.onImport,
    required this.onEditSummary,
  });

  @override
  Widget build(BuildContext context) {
    final pct = map.completeness;
    final sections = map.sections;
    final info = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Text(name, style: alnText(24, weight: FontWeight.w900)),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: kImobAccent.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: kImobAccent.withValues(alpha: 0.5)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.lock_rounded, size: 11, color: kImobAccent),
            const SizedBox(width: 4),
            Text('Mercado da infra $infraName', style: alnText(10.5, weight: FontWeight.w800, color: kImobAccent)),
          ]),
        ),
      ]),
      const SizedBox(height: 6),
      InkWell(
        onTap: onEditSummary,
        borderRadius: BorderRadius.circular(8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            map.teseUmaLinha.isNotEmpty ? map.teseUmaLinha : 'Toque para escrever a tese do mercado em uma linha.',
            style: alnText(14.5,
                weight: FontWeight.w700, color: map.teseUmaLinha.isNotEmpty ? Colors.white : kAlnTextSec),
          ),
          if (map.resumo.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(map.resumo, maxLines: 4, overflow: TextOverflow.ellipsis, style: alnText(12.5, color: kAlnTextSec)),
          ],
        ]),
      ),
      const SizedBox(height: 14),
      Wrap(spacing: 8, runSpacing: 8, children: [
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: _kAi, foregroundColor: Colors.black),
          onPressed: onPrompt,
          icon: const Icon(Icons.auto_awesome_rounded, size: 18),
          label: const Text('Gerar prompt de IA'),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: kImobAccent),
          onPressed: busy ? null : onImport,
          icon: const Icon(Icons.download_rounded, size: 18),
          label: const Text('Importar mapeamento'),
        ),
        OutlinedButton.icon(
          onPressed: onEditSummary,
          icon: const Icon(Icons.edit_outlined, size: 16),
          label: const Text('Editar resumo'),
        ),
      ]),
    ]);

    final meter = SizedBox(
      width: 200,
      child: Column(children: [
        SizedBox(
          width: 104,
          height: 104,
          child: Stack(alignment: Alignment.center, children: [
            SizedBox.expand(
              child: CircularProgressIndicator(
                value: pct,
                strokeWidth: 9,
                backgroundColor: kAlnBorder,
                color: pct >= 0.8 ? _kGood : (pct >= 0.4 ? kImobAccent : const Color(0xFFF59E0B)),
              ),
            ),
            Column(mainAxisSize: MainAxisSize.min, children: [
              Text('${(pct * 100).round()}%', style: alnText(22, weight: FontWeight.w900)),
              Text('mapeado', style: alnText(10.5, color: kAlnTextSec)),
            ]),
          ]),
        ),
        const SizedBox(height: 10),
        Wrap(spacing: 4, runSpacing: 4, alignment: WrapAlignment.center, children: [
          for (final e in sections.entries)
            Tooltip(
              message: e.key,
              child: Icon(e.value ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                  size: 14, color: e.value ? _kGood : kAlnTextSec),
            ),
        ]),
        const SizedBox(height: 6),
        Text(map.atualizadoEm.isEmpty ? 'Ainda não mapeado' : 'Atualizado em ${map.atualizadoEm}',
            style: alnText(11, color: kAlnTextSec)),
      ]),
    );

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [kImobAccent.withValues(alpha: 0.16), _kAi.withValues(alpha: 0.10), kAlnSurface],
        ),
        border: Border.all(color: kImobAccent.withValues(alpha: 0.35)),
      ),
      child: LayoutBuilder(builder: (context, c) {
        if (c.maxWidth < 640) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [info, const SizedBox(height: 16), meter]);
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: info),
          const SizedBox(width: 20),
          meter,
        ]);
      }),
    );
  }
}

// ───────────────────────────── Seções ─────────────────────────────

class _Empty extends StatelessWidget {
  final String text;
  const _Empty(this.text);

  @override
  Widget build(BuildContext context) => Row(children: [
        const Icon(Icons.auto_awesome_rounded, size: 15, color: _kAi),
        const SizedBox(width: 8),
        Expanded(child: ImobEmptyHint('$text Use "Gerar prompt de IA" e importe, ou edite aqui.')),
      ]);
}

class _SectorSection extends StatelessWidget {
  final ImobMarketMap map;
  final ValueChanged<ImobMarketMap> onSave;
  const _SectorSection({required this.map, required this.onSave});

  @override
  Widget build(BuildContext context) => ImobSection(
        title: 'Contexto do setor',
        subtitle: 'Os números que explicam o tamanho e o ritmo do mercado',
        icon: Icons.insights_rounded,
        color: kImobAccent,
        onEdit: () async {
          final rows = await _editLines(
            context,
            'Contexto do setor',
            'valor | rótulo | fonte | ano',
            [for (final s in map.contextoSetor) [s.valor, s.rotulo, s.fonte, s.ano]],
          );
          if (rows == null) return;
          onSave(_replace(map, contextoSetor: [
            for (final r in rows) ImobSectorStat(valor: r[0], rotulo: _at(r, 1), fonte: _at(r, 2), ano: _at(r, 3)),
          ]));
        },
        child: map.contextoSetor.isEmpty
            ? const _Empty('Sem números do setor ainda.')
            : Wrap(spacing: 10, runSpacing: 10, children: [
                for (final s in map.contextoSetor)
                  Container(
                    width: 220,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0B0D13),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: kAlnBorder),
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(s.valor.isEmpty ? '—' : s.valor, style: alnText(22, weight: FontWeight.w900, color: kImobAccent)),
                      const SizedBox(height: 2),
                      Text(s.rotulo, style: alnText(12, color: Colors.white70)),
                      if (s.fonte.isNotEmpty || s.ano.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text([s.fonte, s.ano].where((e) => e.isNotEmpty).join(' · '),
                            style: alnText(10.5, color: kAlnTextSec)),
                      ],
                    ]),
                  ),
              ]),
      );
}

class _SizeSection extends StatelessWidget {
  final ImobMarketMap map;
  final ValueChanged<ImobMarketMap> onSave;
  const _SizeSection({required this.map, required this.onSave});

  @override
  Widget build(BuildContext context) {
    final levels = [
      ('TAM', 'Mercado total', map.tam, 1.0, const Color(0xFF38BDF8)),
      ('SAM', 'Mercado alcançável', map.sam, 0.78, const Color(0xFF818CF8)),
      ('SOM', 'Meta realista', map.som, 0.56, _kGood),
    ];
    return ImobSection(
      title: 'Tamanho do mercado',
      subtitle: 'Do mercado total até a fatia que o ImobGrowth consegue capturar',
      icon: Icons.filter_alt_rounded,
      color: const Color(0xFF818CF8),
      onEdit: () async {
        final v = await _editFields(context, 'Tamanho do mercado', [
          ('TAM · valor', map.tam.valor, false),
          ('TAM · como chegou no número', map.tam.conta, true),
          ('SAM · valor', map.sam.valor, false),
          ('SAM · como chegou no número', map.sam.conta, true),
          ('SOM · valor', map.som.valor, false),
          ('SOM · como chegou no número', map.som.conta, true),
        ]);
        if (v == null) return;
        onSave(_replace(map,
            tam: ImobSize(valor: v[0], conta: v[1]),
            sam: ImobSize(valor: v[2], conta: v[3]),
            som: ImobSize(valor: v[4], conta: v[5])));
      },
      child: levels.every((l) => l.$3.isEmpty)
          ? const _Empty('Sem TAM, SAM e SOM ainda.')
          : LayoutBuilder(builder: (context, c) {
              return Column(children: [
                for (final (code, label, size, factor, color) in levels)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Center(
                      child: Container(
                        width: c.maxWidth * factor,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: color.withValues(alpha: 0.5)),
                        ),
                        child: Column(children: [
                          Text('$code · $label', style: alnText(10.5, weight: FontWeight.w800, color: color, spacing: 0.8)),
                          const SizedBox(height: 2),
                          Text(size.valor.isEmpty ? '—' : size.valor, style: alnText(18, weight: FontWeight.w900)),
                          if (size.conta.isNotEmpty)
                            Text(size.conta, textAlign: TextAlign.center, style: alnText(11, color: kAlnTextSec)),
                        ]),
                      ),
                    ),
                  ),
              ]);
            }),
    );
  }
}

class _SegmentsSection extends StatelessWidget {
  final ImobMarketMap map;
  final ValueChanged<ImobMarketMap> onSave;
  const _SegmentsSection({required this.map, required this.onSave});

  @override
  Widget build(BuildContext context) => ImobSection(
        title: 'Quem compra',
        subtitle: 'Segmentos do mercado: quantos são, quanto pagam e o que dói',
        icon: Icons.groups_rounded,
        color: const Color(0xFF10B981),
        onEdit: () async {
          final rows = await _editLines(
            context,
            'Segmentos',
            'nome | quantidade | ticket | dor principal | canal',
            [for (final s in map.segmentos) [s.nome, s.quantidade, s.ticket, s.dorPrincipal, s.canal]],
          );
          if (rows == null) return;
          onSave(_replace(map, segmentos: [
            for (final r in rows)
              ImobSegment(nome: r[0], quantidade: _at(r, 1), ticket: _at(r, 2), dorPrincipal: _at(r, 3), canal: _at(r, 4)),
          ]));
        },
        child: map.segmentos.isEmpty
            ? const _Empty('Sem segmentos mapeados.')
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Wrap(spacing: 10, runSpacing: 10, children: [
                  for (final s in map.segmentos)
                    Container(
                      width: 300,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0B0D13),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: kAlnBorder),
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(s.nome, style: alnText(14, weight: FontWeight.w800)),
                        const SizedBox(height: 6),
                        Wrap(spacing: 6, runSpacing: 6, children: [
                          if (s.quantidade.isNotEmpty) _Chip(Icons.people_outline_rounded, s.quantidade, kImobAccent),
                          if (s.ticket.isNotEmpty) _Chip(Icons.payments_outlined, s.ticket, _kGood),
                        ]),
                        if (s.dorPrincipal.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          _Line(Icons.local_fire_department_rounded, s.dorPrincipal, _kBad),
                        ],
                        if (s.canal.isNotEmpty) _Line(Icons.campaign_outlined, s.canal, kAlnTextSec),
                      ]),
                    ),
                ]),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => context.go('/alinhamento/operacao/infra-ia/imobgrowth/nichos'),
                    icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                    label: const Text('Ver nichos'),
                  ),
                ),
              ]),
      );
}

class _JourneySection extends StatelessWidget {
  final ImobMarketMap map;
  final ValueChanged<ImobMarketMap> onSave;
  const _JourneySection({required this.map, required this.onSave});

  Future<void> _edit(BuildContext context, ImobJourneyStage s) async {
    final result = await showDialog<ImobJourneyStage>(context: context, builder: (_) => _StageDialog(stage: s));
    if (result == null) return;
    onSave(_replace(map, jornada: [for (final x in map.jornada) x.etapa == s.etapa ? result : x]));
  }

  @override
  Widget build(BuildContext context) => ImobSection(
        title: 'Onde a IA entra na jornada',
        subtitle: 'Atrai → Captura → Converte → Entrega → Fideliza. Toque numa etapa para editar.',
        icon: Icons.route_rounded,
        color: _kAi,
        onEdit: null,
        child: LayoutBuilder(builder: (context, c) {
          final cards = [
            for (var i = 0; i < map.jornada.length; i++)
              _StageCard(index: i, stage: map.jornada[i], onTap: () => _edit(context, map.jornada[i])),
          ];
          if (c.maxWidth >= 1000) {
            return IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (var i = 0; i < cards.length; i++) ...[
                  if (i > 0)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 2),
                      child: Center(child: Icon(Icons.chevron_right_rounded, color: kAlnTextSec, size: 18)),
                    ),
                  Expanded(child: cards[i]),
                ],
              ]),
            );
          }
          return Column(children: [
            for (final card in cards) Padding(padding: const EdgeInsets.only(bottom: 10), child: card),
          ]);
        }),
      );
}

class _StageCard extends StatelessWidget {
  final int index;
  final ImobJourneyStage stage;
  final VoidCallback onTap;
  const _StageCard({required this.index, required this.stage, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = _kStageColors[stage.etapa] ?? kImobAccent;
    final level = {'baixa': 1, 'media': 2, 'alta': 3}[stage.intensidadeIa] ?? 0;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(color: color.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(6)),
              child: Text('${index + 1}'.padLeft(2, '0'), style: alnText(11, weight: FontWeight.w800, color: color)),
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(stage.titulo, style: alnText(14, weight: FontWeight.w800))),
            const Icon(Icons.edit_outlined, size: 14, color: kAlnTextSec),
          ]),
          const SizedBox(height: 8),
          // Intensidade de IA como barra de calor.
          Row(children: [
            Text('IA', style: alnText(10, weight: FontWeight.w800, color: _kAi)),
            const SizedBox(width: 6),
            for (var i = 1; i <= 3; i++)
              Expanded(
                child: Container(
                  height: 5,
                  margin: const EdgeInsets.only(right: 3),
                  decoration: BoxDecoration(
                    color: i <= level ? _kAi.withValues(alpha: 0.35 + i * 0.2) : kAlnBorder,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            const SizedBox(width: 4),
            Text(kImobAiIntensities[stage.intensidadeIa] ?? '—', style: alnText(10, color: kAlnTextSec)),
          ]),
          if (stage.isEmpty) ...[
            const SizedBox(height: 10),
            Text('Toque para mapear esta etapa.', style: alnText(11.5, color: kAlnTextSec)),
          ],
          if (stage.hoje.isNotEmpty) ...[
            const SizedBox(height: 10),
            _Label('HOJE'),
            Text(stage.hoje, style: alnText(11.5, color: Colors.white70)),
          ],
          if (stage.perda.isNotEmpty) ...[
            const SizedBox(height: 8),
            _Line(Icons.trending_down_rounded, stage.perda, _kBad),
          ],
          if (stage.iaEntra.isNotEmpty) ...[
            const SizedBox(height: 8),
            _Label('ONDE A IA ENTRA'),
            for (final a in stage.iaEntra) _Line(Icons.auto_awesome_rounded, a, _kAi),
          ],
          if (stage.kpi.isNotEmpty) ...[
            const SizedBox(height: 6),
            _Chip(Icons.speed_rounded, stage.kpi, _kGood),
          ],
          if (stage.pontosDeContato.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 5, runSpacing: 5, children: [
              for (final p in stage.pontosDeContato)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: color.withValues(alpha: 0.45)),
                  ),
                  child: Text(p, style: alnText(10.5, weight: FontWeight.w600)),
                ),
            ]),
          ],
        ]),
      ),
    );
  }
}

class _PlayersSection extends StatelessWidget {
  final ImobMarketMap map;
  final ValueChanged<ImobMarketMap> onSave;
  const _PlayersSection({required this.map, required this.onSave});

  @override
  Widget build(BuildContext context) => ImobSection(
        title: 'Players e concorrência',
        subtitle: 'Quem já disputa o corretor e onde está a brecha',
        icon: Icons.sports_kabaddi_rounded,
        color: const Color(0xFFF59E0B),
        onEdit: () async {
          final rows = await _editLines(
            context,
            'Players',
            'nome | tipo | preço | força | fraqueza | brecha',
            [for (final p in map.players) [p.nome, p.tipo, p.preco, p.forca, p.fraqueza, p.brecha]],
          );
          if (rows == null) return;
          onSave(_replace(map, players: [
            for (final r in rows)
              ImobPlayer(
                nome: r[0],
                tipo: _at(r, 1),
                preco: _at(r, 2),
                forca: _at(r, 3),
                fraqueza: _at(r, 4),
                brecha: _at(r, 5),
              ),
          ]));
        },
        child: map.players.isEmpty
            ? const _Empty('Sem concorrentes mapeados.')
            : Wrap(spacing: 10, runSpacing: 10, children: [
                for (final p in map.players)
                  Container(
                    width: 300,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0B0D13),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: kAlnBorder),
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text(p.nome, style: alnText(14, weight: FontWeight.w800))),
                        if (p.tipo.isNotEmpty) _Chip(Icons.category_outlined, p.tipo, kImobAccent),
                      ]),
                      if (p.preco.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(p.preco, style: alnText(11.5, color: kAlnTextSec)),
                        ),
                      const SizedBox(height: 6),
                      if (p.forca.isNotEmpty) _Line(Icons.add_circle_outline_rounded, p.forca, _kGood),
                      if (p.fraqueza.isNotEmpty) _Line(Icons.remove_circle_outline_rounded, p.fraqueza, _kBad),
                      if (p.brecha.isNotEmpty) _Line(Icons.lightbulb_outline_rounded, p.brecha, kImobAccent),
                    ]),
                  ),
              ]),
      );
}

class _TrendsSection extends StatelessWidget {
  final ImobMarketMap map;
  final ValueChanged<ImobMarketMap> onSave;
  const _TrendsSection({required this.map, required this.onSave});

  @override
  Widget build(BuildContext context) {
    Widget column(String title, IconData icon, Color color, List<String> items) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Label(title),
            if (items.isEmpty) Text('—', style: alnText(12, color: kAlnTextSec)),
            for (final t in items) _Line(icon, t, color),
          ],
        );
    return ImobSection(
      title: 'Tendências e regulação',
      subtitle: 'O que está mudando no setor e as regras do jogo',
      icon: Icons.trending_up_rounded,
      color: const Color(0xFF38BDF8),
      onEdit: () async {
        final v = await _editFields(context, 'Tendências e regulação', [
          ('Tendências (uma por linha)', map.tendencias.join('\n'), true),
          ('Regulação (uma por linha)', map.regulacao.join('\n'), true),
        ]);
        if (v == null) return;
        List<String> lines(String s) => s.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
        onSave(_replace(map, tendencias: lines(v[0]), regulacao: lines(v[1])));
      },
      child: map.tendencias.isEmpty && map.regulacao.isEmpty
          ? const _Empty('Sem tendências nem regulação mapeadas.')
          : LayoutBuilder(builder: (context, c) {
              final a = column('TENDÊNCIAS', Icons.north_east_rounded, kImobAccent, map.tendencias);
              final b = column('REGULAÇÃO', Icons.gavel_rounded, const Color(0xFFF59E0B), map.regulacao);
              if (c.maxWidth < 640) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, const SizedBox(height: 12), b]);
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: a),
                const SizedBox(width: 20),
                Expanded(child: b),
              ]);
            }),
    );
  }
}

class _ThesesSection extends StatelessWidget {
  final ImobMarketMap map;
  final ValueChanged<ImobMarketMap> onSave;
  const _ThesesSection({required this.map, required this.onSave});

  @override
  Widget build(BuildContext context) {
    final hasTheses = map.teses.values.any((v) => v.isNotEmpty);
    final hasQuestions = map.perguntas.values.any((v) => v.isNotEmpty);
    return ImobSection(
      title: 'Teses e perguntas-chave',
      subtitle: 'A lógica da oportunidade em 5 passos e as 4 perguntas que validam o mercado',
      icon: Icons.psychology_alt_rounded,
      color: const Color(0xFFF472B6),
      onEdit: () async {
        final v = await _editFields(context, 'Teses e perguntas-chave', [
          for (final (k, label) in kImobThesisKeys) ('Tese · $label', map.teses[k] ?? '', true),
          for (final (k, label) in kImobQuestionKeys) (label, map.perguntas[k] ?? '', true),
        ]);
        if (v == null) return;
        final n = kImobThesisKeys.length;
        onSave(_replace(
          map,
          teses: {for (var i = 0; i < n; i++) kImobThesisKeys[i].$1: v[i]},
          perguntas: {for (var i = 0; i < kImobQuestionKeys.length; i++) kImobQuestionKeys[i].$1: v[n + i]},
        ));
      },
      child: !hasTheses && !hasQuestions
          ? const _Empty('Sem teses nem respostas às perguntas-chave.')
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (hasTheses)
                Wrap(spacing: 10, runSpacing: 10, children: [
                  for (var i = 0; i < kImobThesisKeys.length; i++)
                    if ((map.teses[kImobThesisKeys[i].$1] ?? '').isNotEmpty)
                      Container(
                        width: 230,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF472B6).withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFF472B6).withValues(alpha: 0.35)),
                        ),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${i + 1}. ${kImobThesisKeys[i].$2}'.toUpperCase(),
                              style: alnText(10, weight: FontWeight.w800, color: const Color(0xFFF472B6), spacing: 0.6)),
                          const SizedBox(height: 6),
                          Text(map.teses[kImobThesisKeys[i].$1]!, style: alnText(12, color: Colors.white70)),
                        ]),
                      ),
                ]),
              if (hasQuestions) ...[
                const SizedBox(height: 12),
                for (final (k, label) in kImobQuestionKeys)
                  if ((map.perguntas[k] ?? '').isNotEmpty) ImobQa(label, map.perguntas[k]!),
              ],
            ]),
    );
  }
}

class _SourcesSection extends StatelessWidget {
  final ImobMarketMap map;
  final ValueChanged<ImobMarketMap> onSave;
  const _SourcesSection({required this.map, required this.onSave});

  @override
  Widget build(BuildContext context) => ImobSection(
        title: 'Fontes',
        subtitle: 'De onde vieram os números',
        icon: Icons.menu_book_rounded,
        color: kAlnTextSec,
        onEdit: () async {
          final rows = await _editLines(
            context,
            'Fontes',
            'título | url | ano',
            [for (final f in map.fontes) [f.titulo, f.url, f.ano]],
          );
          if (rows == null) return;
          onSave(_replace(map, fontes: [for (final r in rows) ImobSource(titulo: r[0], url: _at(r, 1), ano: _at(r, 2))]));
        },
        child: map.fontes.isEmpty
            ? const _Empty('Sem fontes registradas.')
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final f in map.fontes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(children: [
                      const Icon(Icons.link_rounded, size: 14, color: kAlnTextSec),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SelectableText(
                          [f.titulo, f.ano, f.url].where((e) => e.isNotEmpty).join(' · '),
                          style: alnText(12, color: Colors.white70),
                        ),
                      ),
                    ]),
                  ),
              ]),
      );
}

// ───────────────────────────── Peças ─────────────────────────────

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 3),
        child: Text(text, style: alnText(9.5, weight: FontWeight.w800, color: kAlnTextSec, spacing: 1)),
      );
}

class _Line extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  const _Line(this.icon, this.text, this.color);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 2), child: Icon(icon, size: 13, color: color)),
          const SizedBox(width: 6),
          Expanded(child: Text(text, style: alnText(11.5, color: Colors.white70))),
        ]),
      );
}

class _Chip extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  const _Chip(this.icon, this.text, this.color);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(999)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Flexible(child: Text(text, overflow: TextOverflow.ellipsis, style: alnText(10.5, weight: FontWeight.w700, color: color))),
        ]),
      );
}

String _at(List<String> r, int i) => i < r.length ? r[i] : '';

/// Cópia do mapa com as seções informadas substituídas (vazias continuam vazias).
ImobMarketMap _replace(
  ImobMarketMap m, {
  String? resumo,
  String? teseUmaLinha,
  List<ImobSectorStat>? contextoSetor,
  ImobSize? tam,
  ImobSize? sam,
  ImobSize? som,
  List<ImobSegment>? segmentos,
  List<ImobJourneyStage>? jornada,
  List<ImobPlayer>? players,
  List<String>? tendencias,
  List<String>? regulacao,
  Map<String, String>? teses,
  Map<String, String>? perguntas,
  List<ImobSource>? fontes,
}) =>
    ImobMarketMap(
      resumo: resumo ?? m.resumo,
      teseUmaLinha: teseUmaLinha ?? m.teseUmaLinha,
      atualizadoEm: m.atualizadoEm,
      contextoSetor: contextoSetor ?? m.contextoSetor,
      tam: tam ?? m.tam,
      sam: sam ?? m.sam,
      som: som ?? m.som,
      segmentos: segmentos ?? m.segmentos,
      jornada: jornada ?? m.jornada,
      players: players ?? m.players,
      tendencias: tendencias ?? m.tendencias,
      regulacao: regulacao ?? m.regulacao,
      teses: teses ?? m.teses,
      perguntas: perguntas ?? m.perguntas,
      fontes: fontes ?? m.fontes,
    );

// ───────────────────────────── Diálogos ─────────────────────────────

Future<List<String>?> _editFields(BuildContext context, String title, List<(String, String, bool)> fields) =>
    showDialog<List<String>>(context: context, builder: (_) => _FieldsDialog(title: title, fields: fields));

/// Edita uma lista: uma linha por item, colunas separadas por " | ".
Future<List<List<String>>?> _editLines(
  BuildContext context,
  String title,
  String format,
  List<List<String>> rows,
) async {
  final text = rows.map((r) {
    final cells = [...r];
    while (cells.isNotEmpty && cells.last.isEmpty) {
      cells.removeLast();
    }
    return cells.join(' | ');
  }).join('\n');
  final v = await _editFields(context, title, [('Um item por linha · $format', text, true)]);
  if (v == null) return null;
  return [
    for (final line in v.first.split('\n'))
      if (line.trim().isNotEmpty) line.split('|').map((c) => c.trim()).toList(),
  ].where((r) => r.first.isNotEmpty).toList();
}

class _FieldsDialog extends StatefulWidget {
  final String title;
  final List<(String, String, bool)> fields;
  const _FieldsDialog({required this.title, required this.fields});

  @override
  State<_FieldsDialog> createState() => _FieldsDialogState();
}

class _FieldsDialogState extends State<_FieldsDialog> {
  late final _ctrls = [for (final f in widget.fields) TextEditingController(text: f.$2)];

  @override
  void dispose() {
    for (final c in _ctrls) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text(widget.title, style: alnText(16, weight: FontWeight.w800)),
        content: SizedBox(
          width: 640,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < widget.fields.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TextField(
                    controller: _ctrls[i],
                    minLines: widget.fields[i].$3 ? (widget.fields.length == 1 ? 10 : 2) : 1,
                    maxLines: widget.fields[i].$3 ? (widget.fields.length == 1 ? 18 : 6) : 1,
                    decoration: InputDecoration(labelText: widget.fields[i].$1, alignLabelWithHint: true),
                  ),
                ),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kImobAccent),
            onPressed: () => Navigator.pop(context, [for (final c in _ctrls) c.text.trim()]),
            child: const Text('Salvar'),
          ),
        ],
      );
}

class _StageDialog extends StatefulWidget {
  final ImobJourneyStage stage;
  const _StageDialog({required this.stage});

  @override
  State<_StageDialog> createState() => _StageDialogState();
}

class _StageDialogState extends State<_StageDialog> {
  late final _hoje = TextEditingController(text: widget.stage.hoje);
  late final _perda = TextEditingController(text: widget.stage.perda);
  late final _ia = TextEditingController(text: widget.stage.iaEntra.join('\n'));
  late final _kpi = TextEditingController(text: widget.stage.kpi);
  late final _pontos = TextEditingController(text: widget.stage.pontosDeContato.join('\n'));
  late String _intensity = widget.stage.intensidadeIa;

  @override
  void dispose() {
    for (final c in [_hoje, _perda, _ia, _kpi, _pontos]) {
      c.dispose();
    }
    super.dispose();
  }

  List<String> _lines(TextEditingController c) =>
      c.text.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

  @override
  Widget build(BuildContext context) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('Jornada · ${widget.stage.titulo}', style: alnText(16, weight: FontWeight.w800)),
        content: SizedBox(
          width: 600,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                controller: _hoje,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Como funciona hoje', alignLabelWithHint: true),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _perda,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Onde se perde dinheiro/tempo', alignLabelWithHint: true),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _ia,
                minLines: 3,
                maxLines: 6,
                decoration: const InputDecoration(labelText: 'Onde a IA entra (uma ação por linha)', alignLabelWithHint: true),
              ),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: TextField(controller: _kpi, decoration: const InputDecoration(labelText: 'KPI impactado'))),
                const SizedBox(width: 12),
                SizedBox(
                  width: 180,
                  child: DropdownButtonFormField<String>(
                    initialValue: _intensity.isEmpty ? null : _intensity,
                    decoration: const InputDecoration(labelText: 'Intensidade de IA'),
                    items: [
                      for (final e in kImobAiIntensities.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
                    ],
                    onChanged: (v) => setState(() => _intensity = v ?? ''),
                  ),
                ),
              ]),
              const SizedBox(height: 10),
              TextField(
                controller: _pontos,
                minLines: 2,
                maxLines: 5,
                decoration: const InputDecoration(labelText: 'Pontos de contato (um por linha)', alignLabelWithHint: true),
              ),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kImobAccent),
            onPressed: () => Navigator.pop(
              context,
              ImobJourneyStage(
                etapa: widget.stage.etapa,
                hoje: _hoje.text.trim(),
                perda: _perda.text.trim(),
                iaEntra: _lines(_ia),
                kpi: _kpi.text.trim(),
                intensidadeIa: _intensity,
                pontosDeContato: _lines(_pontos),
              ),
            ),
            child: const Text('Salvar'),
          ),
        ],
      );
}
