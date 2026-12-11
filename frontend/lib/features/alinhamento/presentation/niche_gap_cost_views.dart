import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/business.dart';
import '../data/business_market.dart';
import 'alinhamento_theme.dart';
import 'business_forms.dart';
import 'business_personas.dart';

const _kViolet = Color(0xFFA78BFA);
const _kRose = Color(0xFFFDA4AF);
const _kCardBg = Color(0xFF0F0E17);
const _kCardBorder = Color(0xFF2A243D);

String _brl(double value) {
  final rounded = value.round();
  final digits = rounded.abs().toString();
  final buffer = StringBuffer();
  for (int i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
    buffer.write(digits[i]);
  }
  return '${rounded < 0 ? '-' : ''}R\$ $buffer';
}

double _parseMoney(String raw) {
  final cleaned = raw.trim().replaceAll('R\$', '').replaceAll(' ', '');
  if (cleaned.isEmpty) return 0;
  final normalized = cleaned.contains(',')
      ? cleaned.replaceAll('.', '').replaceAll(',', '.')
      : cleaned;
  return double.tryParse(normalized) ?? 0;
}

// ============================================================================
// PERSONAS CONECTADAS AO NICHO
// ============================================================================

class NichePersonasSection extends ConsumerWidget {
  final List<String> personaIds;
  final ValueChanged<List<String>> onChanged;

  const NichePersonasSection({
    super.key,
    required this.personaIds,
    required this.onChanged,
  });

  Future<void> _connect(BuildContext context, BusinessData data) async {
    final selected = {...personaIds};
    final result = await showDialog<List<String>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: kAlnSurface,
          title: Text(
            'Conectar personas ao nicho',
            style: alnText(16, weight: FontWeight.w800),
          ),
          content: SizedBox(
            width: 460,
            child: data.personas.isEmpty
                ? Text(
                    'Ainda não existem personas. Use "Criar persona" para cadastrar a primeira.',
                    style: alnText(13, color: kAlnTextSec),
                  )
                : ListView(
                    shrinkWrap: true,
                    children: [
                      for (final p in data.personas)
                        CheckboxListTile(
                          value: selected.contains(p.id),
                          onChanged: (v) => setLocal(() {
                            if (v == true) {
                              selected.add(p.id);
                            } else {
                              selected.remove(p.id);
                            }
                          }),
                          title: Text(p.name, style: alnText(13.5)),
                          subtitle: p.infrastructureName.isEmpty
                              ? null
                              : Text(
                                  p.infrastructureName,
                                  style: alnText(11.5, color: kAlnTextSec),
                                ),
                        ),
                    ],
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, selected.toList()),
              child: const Text('Conectar'),
            ),
          ],
        ),
      ),
    );
    if (result != null) onChanged(result);
  }

  Future<void> _create(
    BuildContext context,
    WidgetRef ref,
    BusinessData data,
  ) async {
    if (data.infrastructures.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Crie primeiro uma infraestrutura para vincular a persona ao negócio certo.',
          ),
        ),
      );
      return;
    }
    final before = data.personas.map((p) => p.id).toSet();
    await showDialog<void>(
      context: context,
      builder: (_) => PersonaDialog(infrastructures: data.infrastructures),
    );
    final fresh = await ref.read(businessProvider.future);
    final created = fresh.personas
        .map((p) => p.id)
        .where((id) => !before.contains(id));
    if (created.isNotEmpty) {
      onChanged([...personaIds, ...created]);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(businessProvider);
    final data = async.hasValue ? async.value : null;
    final connected = data == null
        ? <BizPersona>[]
        : data.personas.where((p) => personaIds.contains(p.id)).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (connected.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              data == null
                  ? 'Carregando personas…'
                  : 'Nenhuma persona conectada a este nicho ainda.',
              style: alnText(12.5, color: kAlnTextSec),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in connected)
                  InputChip(
                    avatar: const Icon(
                      Icons.person_search_rounded,
                      size: 16,
                      color: _kRose,
                    ),
                    label: Text(p.name, style: alnText(12.5)),
                    onDeleted: () => onChanged(
                      personaIds.where((id) => id != p.id).toList(),
                    ),
                    deleteIconColor: kAlnTextSec,
                  ),
              ],
            ),
          ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: data == null ? null : () => _connect(context, data),
              icon: const Icon(Icons.link_rounded, size: 16),
              label: const Text('Conectar persona'),
            ),
            FilledButton.icon(
              onPressed: data == null ? null : () => _create(context, ref, data),
              icon: const Icon(Icons.person_add_alt_1_rounded, size: 16),
              label: const Text('Criar persona'),
            ),
          ],
        ),
      ],
    );
  }
}

// ============================================================================
// INFRAESTRUTURAS CONECTADAS AO NICHO
// ============================================================================

class NicheInfrastructuresSection extends ConsumerWidget {
  final List<String> infrastructureIds;
  final ValueChanged<List<String>> onChanged;

  const NicheInfrastructuresSection({
    super.key,
    required this.infrastructureIds,
    required this.onChanged,
  });

  Future<void> _connect(BuildContext context, BusinessData data) async {
    final selected = {...infrastructureIds};
    final result = await showDialog<List<String>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: kAlnSurface,
          title: Text(
            'Conectar infraestruturas ao nicho',
            style: alnText(16, weight: FontWeight.w800),
          ),
          content: SizedBox(
            width: 480,
            child: data.infrastructures.isEmpty
                ? Text(
                    'Ainda não existem infraestruturas. Use "Criar infraestrutura" para cadastrar a primeira.',
                    style: alnText(13, color: kAlnTextSec),
                  )
                : ListView(
                    shrinkWrap: true,
                    children: [
                      for (final infra in data.infrastructures)
                        CheckboxListTile(
                          value: selected.contains(infra.id),
                          onChanged: (v) => setLocal(() {
                            if (v == true) {
                              selected.add(infra.id);
                            } else {
                              selected.remove(infra.id);
                            }
                          }),
                          title: Text(
                            infra.name,
                            style: alnText(13.5, weight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            [
                              if (infra.client.isNotEmpty)
                                'Cliente: ${infra.client}',
                              if (infra.environment.isNotEmpty)
                                infra.environment,
                              infra.status,
                            ].join(' · '),
                            style: alnText(11.5, color: kAlnTextSec),
                          ),
                        ),
                    ],
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, selected.toList()),
              child: const Text('Conectar'),
            ),
          ],
        ),
      ),
    );
    if (result != null) onChanged(result);
  }

  Future<void> _create(
    BuildContext context,
    WidgetRef ref,
    BusinessData data,
  ) async {
    final before = data.infrastructures.map((i) => i.id).toSet();
    final newId = await showDialog<String>(
      context: context,
      builder: (_) => BizInfraDialog(modules: data.modules),
    );
    if (newId != null && newId.isNotEmpty) {
      if (!infrastructureIds.contains(newId)) {
        onChanged([...infrastructureIds, newId]);
      }
    } else {
      final fresh = await ref.read(businessProvider.future);
      final created = fresh.infrastructures
          .map((i) => i.id)
          .where((id) => !before.contains(id));
      if (created.isNotEmpty) {
        onChanged([...infrastructureIds, ...created]);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(businessProvider);
    final data = async.hasValue ? async.value : null;
    final connected = data == null
        ? <BizInfra>[]
        : data.infrastructures
            .where((i) => infrastructureIds.contains(i.id))
            .toList();

    const cyanAccent = Color(0xFF38BDF8);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (connected.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              data == null
                  ? 'Carregando infraestruturas…'
                  : 'Nenhuma infraestrutura conectada a este nicho ainda.',
              style: alnText(12.5, color: kAlnTextSec),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final infra in connected)
                  InputChip(
                    avatar: const Icon(
                      Icons.hub_rounded,
                      size: 16,
                      color: cyanAccent,
                    ),
                    label: Text(infra.name, style: alnText(12.5)),
                    onDeleted: () => onChanged(
                      infrastructureIds
                          .where((id) => id != infra.id)
                          .toList(),
                    ),
                    deleteIconColor: kAlnTextSec,
                  ),
              ],
            ),
          ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: data == null ? null : () => _connect(context, data),
              icon: const Icon(Icons.link_rounded, size: 16),
              label: const Text('Conectar infraestrutura'),
            ),
            FilledButton.icon(
              onPressed: data == null
                  ? null
                  : () => _create(context, ref, data),
              icon: const Icon(Icons.add_circle_outline_rounded, size: 16),
              label: const Text('Criar infraestrutura'),
            ),
          ],
        ),
      ],
    );
  }
}

// ============================================================================
// GAP ANALYSIS
// ============================================================================

class _GapFieldMeta {
  final String key;
  final String label;
  const _GapFieldMeta(this.key, this.label);
}

const _gapSections = <({String letter, String title, String subtitle, Color color, List<_GapFieldMeta> fields})>[
  (
    letter: 'A',
    title: 'Problema Nº 1',
    subtitle: 'O problema central que este nicho precisa resolver.',
    color: Color(0xFFF43F5E),
    fields: [
      _GapFieldMeta('problem_attack', 'Qual problema vamos atacar?'),
      _GapFieldMeta('problem_moment', 'Em que momento da jornada ele acontece?'),
      _GapFieldMeta('problem_loss', 'O que a empresa perde quando isso acontece?'),
      _GapFieldMeta('problem_market_today', 'Como o mercado tenta resolver isso hoje?'),
      _GapFieldMeta('problem_insufficient', 'Por que o processo atual é insuficiente?'),
    ],
  ),
  (
    letter: 'B',
    title: 'The Old Way',
    subtitle: 'Como o mercado faz hoje e por que isso custa caro.',
    color: Color(0xFFF59E0B),
    fields: [
      _GapFieldMeta('old_method', 'Método atual — o que fazem hoje?'),
      _GapFieldMeta('old_inefficiency', 'Ineficiência — por que isso não funciona bem?'),
      _GapFieldMeta('old_financial_impact', 'Impacto financeiro — onde aparece a perda?'),
    ],
  ),
  (
    letter: 'C',
    title: 'Consequence Chain',
    subtitle: 'Da causa imediata até o efeito final no negócio.',
    color: Color(0xFFA855F7),
    fields: [
      _GapFieldMeta('chain_first', '1ª ordem — O que acontece imediatamente?'),
      _GapFieldMeta('chain_second', '2ª ordem — O que esse problema passa a causar?'),
      _GapFieldMeta('chain_third', '3ª ordem — Qual é a consequência final para o negócio?'),
    ],
  ),
  (
    letter: 'D',
    title: 'Prova',
    subtitle: 'Evidências de que o problema é real e relevante.',
    color: Color(0xFF22D3EE),
    fields: [
      _GapFieldMeta('proof_data', 'Dado / benchmark'),
      _GapFieldMeta('proof_case', 'Caso / exemplo'),
      _GapFieldMeta('proof_evidence', 'Evidência encontrada no mercado'),
    ],
  ),
];

class NicheGapAnalysisTab extends StatefulWidget {
  final MarketNicheGapAnalysis initial;
  final ValueChanged<MarketNicheGapAnalysis> onChanged;

  const NicheGapAnalysisTab({
    super.key,
    required this.initial,
    required this.onChanged,
  });

  @override
  State<NicheGapAnalysisTab> createState() => _NicheGapAnalysisTabState();
}

class _NicheGapAnalysisTabState extends State<NicheGapAnalysisTab> {
  late final Map<String, TextEditingController> _ctrls = {
    for (final s in _gapSections)
      for (final f in s.fields)
        f.key: TextEditingController(text: widget.initial[f.key]),
  };

  @override
  void dispose() {
    for (final c in _ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _changed() {
    widget.onChanged(
      MarketNicheGapAnalysis({
        for (final e in _ctrls.entries) e.key: e.value.text.trim(),
      }),
    );
    setState(() {});
  }

  String _text(String key) => _ctrls[key]!.text.trim();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildChainSummary(),
          const SizedBox(height: 16),
          for (final s in _gapSections) ...[
            _buildSection(s),
            const SizedBox(height: 14),
          ],
        ],
      ),
    );
  }

  Widget _buildChainSummary() {
    final cards = [
      _ChainCard(
        icon: Icons.adjust_rounded,
        label: 'O PROBLEMA',
        text: _text('problem_attack'),
        placeholder: 'Descreva o problema na seção A.',
      ),
      _ChainCard(
        icon: Icons.bolt_rounded,
        label: 'EFEITO IMEDIATO',
        text: _text('chain_first'),
        placeholder: 'Preencha a 1ª ordem na seção C.',
      ),
      _ChainCard(
        icon: Icons.south_east_rounded,
        label: 'CONSEQUÊNCIA FINAL',
        text: _text('chain_third'),
        placeholder: 'Preencha a 3ª ordem na seção C.',
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: _kCardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _kCardBorder, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF7C3AED).withValues(alpha: 0.08),
            blurRadius: 32,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'ENCONTRE A ORIGEM DA PERDA.',
            style: alnText(
              10.5,
              weight: FontWeight.w800,
              color: _kViolet.withValues(alpha: 0.9),
            ).copyWith(letterSpacing: 1.6),
          ),
          const SizedBox(height: 6),
          Text(
            'Do problema à consequência',
            style: alnText(22, weight: FontWeight.w800, color: Colors.white),
          ),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= 640) {
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: cards[0]),
                      const _ChainArrow(icon: Icons.arrow_forward_rounded),
                      Expanded(child: cards[1]),
                      const _ChainArrow(icon: Icons.arrow_forward_rounded),
                      Expanded(child: cards[2]),
                    ],
                  ),
                );
              }
              return Column(
                children: [
                  cards[0],
                  const _ChainArrow(icon: Icons.arrow_downward_rounded),
                  cards[1],
                  const _ChainArrow(icon: Icons.arrow_downward_rounded),
                  cards[2],
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          const Divider(color: Color(0xFF231E33), height: 1),
          const SizedBox(height: 12),
          Text(
            'Conecte o que acontece hoje ao impacto que vale resolver.',
            style: alnText(12, color: const Color(0xFF9E8FB2)),
          ),
        ],
      ),
    );
  }

  Widget _buildSection(
    ({String letter, String title, String subtitle, Color color, List<_GapFieldMeta> fields}) s,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: s.color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 4,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: s.color.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  s.letter,
                  style: alnText(12, weight: FontWeight.w900, color: s.color),
                ),
              ),
              Text(
                '${s.letter} · ${s.title}',
                style: alnText(14.5, weight: FontWeight.w800, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(s.subtitle, style: alnText(11.5, color: kAlnTextSec)),
          const SizedBox(height: 12),
          for (final f in s.fields)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TextField(
                controller: _ctrls[f.key],
                onChanged: (_) => _changed(),
                minLines: 2,
                maxLines: 6,
                style: alnText(13),
                decoration: InputDecoration(
                  labelText: f.label,
                  alignLabelWithHint: true,
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ChainArrow extends StatelessWidget {
  final IconData icon;
  const _ChainArrow({required this.icon});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    child: Center(child: Icon(icon, size: 16, color: kAlnTextSec)),
  );
}

class _ChainCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String text;
  final String placeholder;

  const _ChainCard({
    required this.icon,
    required this.label,
    required this.text,
    required this.placeholder,
  });

  @override
  Widget build(BuildContext context) {
    final empty = text.isEmpty;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF7C3AED).withValues(alpha: 0.16),
            const Color(0xFF1A1128),
          ],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF7C3AED).withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: const Color(0xFF7C3AED).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: const Color(0xFFA855F7).withValues(alpha: 0.5),
                  ),
                ),
                child: Icon(icon, size: 16, color: const Color(0xFFE9D5FF)),
              ),
              const Icon(Icons.north_east_rounded, size: 12, color: _kViolet),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            label,
            style: alnText(
              9.5,
              weight: FontWeight.w700,
              color: _kViolet,
            ).copyWith(letterSpacing: 1.2),
          ),
          const SizedBox(height: 6),
          Text(
            empty ? placeholder : text,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: alnText(
              12.5,
              weight: empty ? FontWeight.w500 : FontWeight.w700,
              color: empty ? kAlnTextSec : Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// CUSTOS DO NICHO
// ============================================================================

class NicheCostsTab extends StatelessWidget {
  final MarketNicheCosts costs;
  final ValueChanged<MarketNicheCosts> onChanged;

  const NicheCostsTab({super.key, required this.costs, required this.onChanged});

  IconData _iconOf(String category) {
    switch (category) {
      case 'Equipe':
        return Icons.groups_2_outlined;
      case 'Aluguel / estrutura':
        return Icons.apartment_rounded;
      case 'Equipamentos':
        return Icons.devices_other_rounded;
      case 'Marketing':
        return Icons.campaign_outlined;
      default:
        return Icons.sell_outlined;
    }
  }

  Future<void> _edit(
    BuildContext context, {
    MarketCostItem? existing,
    String? category,
  }) async {
    final saved = await showDialog<MarketCostItem>(
      context: context,
      builder: (ctx) => _CostDialog(existing: existing, category: category),
    );
    if (saved == null) return;
    final list = [...costs.items];
    final idx = list.indexWhere((e) => e.id == saved.id);
    if (idx >= 0) {
      list[idx] = saved;
    } else {
      list.add(saved);
    }
    onChanged(MarketNicheCosts(list));
  }

  void _remove(MarketCostItem item) => onChanged(
    MarketNicheCosts(costs.items.where((e) => e.id != item.id).toList()),
  );

  @override
  Widget build(BuildContext context) {
    final categories = [
      ...kCostCategories,
      ...{
        for (final e in costs.items)
          if (!kCostCategories.contains(e.category)) e.category,
      },
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: kAlnSurface.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.35)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'CUSTOS DO NICHO',
                  style: alnText(
                    11,
                    weight: FontWeight.w800,
                    color: const Color(0xFF34D399),
                  ).copyWith(letterSpacing: 1.2),
                ),
                const SizedBox(height: 4),
                Text(
                  'Adicione os custos para operar neste nicho: equipe, estrutura, equipamentos, marketing…',
                  style: alnText(12, color: kAlnTextSec),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in kCostCategories)
                      ActionChip(
                        avatar: Icon(_iconOf(c), size: 15),
                        label: Text('+ $c', style: alnText(12)),
                        onPressed: () => _edit(context, category: c),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (costs.items.isEmpty)
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF222634)),
              ),
              child: Text(
                'Nenhum custo adicionado ainda.',
                textAlign: TextAlign.center,
                style: alnText(13, color: kAlnTextSec),
              ),
            ),
          for (final c in categories)
            if (costs.items.any((e) => e.category == c)) ...[
              _buildCategoryBlock(context, c),
              const SizedBox(height: 12),
            ],
          _buildTotal(),
        ],
      ),
    );
  }

  Widget _buildCategoryBlock(BuildContext context, String category) {
    final items = costs.items.where((e) => e.category == category).toList();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF111218),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF222634)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(_iconOf(category), size: 17, color: const Color(0xFF34D399)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  category,
                  overflow: TextOverflow.ellipsis,
                  style: alnText(13.5, weight: FontWeight.w800, color: Colors.white),
                ),
              ),
              Text(
                _brl(costs.totalOf(category)),
                style: alnText(13.5, weight: FontWeight.w800, color: const Color(0xFF34D399)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final item in items)
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => _edit(context, existing: item),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.name.isEmpty ? '(sem descrição)' : item.name,
                            overflow: TextOverflow.ellipsis,
                            style: alnText(13),
                          ),
                          Text(
                            item.isMonthly ? 'Mensal' : 'Pontual',
                            style: alnText(11, color: kAlnTextSec),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _brl(item.amount),
                      style: alnText(13, weight: FontWeight.w700),
                    ),
                    IconButton(
                      tooltip: 'Remover custo',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _remove(item),
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTotal() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF10B981).withValues(alpha: 0.18),
            const Color(0xFF06B6D4).withValues(alpha: 0.12),
          ],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'CUSTO TOTAL',
            style: alnText(11, weight: FontWeight.w800, color: const Color(0xFF34D399)),
          ),
          const SizedBox(height: 6),
          Text(
            _brl(costs.total),
            style: alnText(28, weight: FontWeight.w900, color: Colors.white),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 18,
            runSpacing: 4,
            children: [
              Text(
                'Mensal: ${_brl(costs.totalMonthly)}',
                style: alnText(12, color: Colors.white70),
              ),
              Text(
                'Pontual: ${_brl(costs.totalOneTime)}',
                style: alnText(12, color: Colors.white70),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CostDialog extends StatefulWidget {
  final MarketCostItem? existing;
  final String? category;
  const _CostDialog({this.existing, this.category});

  @override
  State<_CostDialog> createState() => _CostDialogState();
}

class _CostDialogState extends State<_CostDialog> {
  late String _category =
      widget.existing?.category ?? widget.category ?? kCostCategories.first;
  late String _recurrence = widget.existing?.recurrence ?? 'mensal';
  late final TextEditingController _name = TextEditingController(
    text: widget.existing?.name ?? '',
  );
  late final TextEditingController _amount = TextEditingController(
    text: widget.existing == null || widget.existing!.amount == 0
        ? ''
        : widget.existing!.amount.toStringAsFixed(
            widget.existing!.amount % 1 == 0 ? 0 : 2,
          ),
  );
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  void _submit() {
    final amount = _parseMoney(_amount.text);
    if (amount <= 0) {
      setState(() => _error = 'Informe um valor maior que zero.');
      return;
    }
    Navigator.pop(
      context,
      MarketCostItem(
        id: widget.existing?.id ?? 'cost_${DateTime.now().microsecondsSinceEpoch}',
        category: _category,
        name: _name.text.trim(),
        amount: amount,
        recurrence: _recurrence,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final categories = {
      ...kCostCategories,
      if (!kCostCategories.contains(_category)) _category,
    }.toList();
    return AlertDialog(
      backgroundColor: kAlnSurface,
      title: Text(
        widget.existing == null ? 'Adicionar custo' : 'Editar custo',
        style: alnText(16, weight: FontWeight.w800),
      ),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: const InputDecoration(
                  labelText: 'Categoria',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: [
                  for (final c in categories)
                    DropdownMenuItem(value: c, child: Text(c)),
                ],
                onChanged: (v) => setState(() => _category = v ?? _category),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _name,
                decoration: const InputDecoration(
                  labelText: 'Descrição',
                  hintText: 'Ex.: SDR, aluguel da sala, notebook, tráfego pago',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Valor (R\$)',
                  border: const OutlineInputBorder(),
                  isDense: true,
                  errorText: _error,
                ),
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('Mensal'),
                    selected: _recurrence == 'mensal',
                    onSelected: (_) => setState(() => _recurrence = 'mensal'),
                  ),
                  ChoiceChip(
                    label: const Text('Pontual'),
                    selected: _recurrence == 'unico',
                    onSelected: (_) => setState(() => _recurrence = 'unico'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Salvar')),
      ],
    );
  }
}

// ============================================================================
// CONEXÕES COM INFRAESTRUTURAS DE IA DO NICHO
// ============================================================================

class NicheConnectionsTab extends ConsumerWidget {
  final String? nicheId;
  final String? nicheName;
  final List<String> infrastructureIds;
  final ValueChanged<List<String>> onChanged;
  final List<String>? personaIds;
  final ValueChanged<List<String>>? onPersonasChanged;

  const NicheConnectionsTab({
    super.key,
    this.nicheId,
    this.nicheName,
    required this.infrastructureIds,
    required this.onChanged,
    this.personaIds,
    this.onPersonasChanged,
  });

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'ativo':
      case 'producao':
      case 'ativa':
        return const Color(0xFF10B981);
      case 'em implantação':
      case 'configurando':
      case 'desenvolvimento':
        return const Color(0xFFF59E0B);
      case 'pausado':
      case 'inativo':
        return const Color(0xFFEF4444);
      default:
        return const Color(0xFF38BDF8);
    }
  }

  Future<void> _connect(BuildContext context, BusinessData data) async {
    final selected = {...infrastructureIds};
    String filter = '';

    final result = await showDialog<List<String>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final infras = data.infrastructures.where((i) {
            if (filter.isEmpty) return true;
            final q = filter.toLowerCase();
            return i.name.toLowerCase().contains(q) ||
                i.client.toLowerCase().contains(q) ||
                i.environment.toLowerCase().contains(q) ||
                i.status.toLowerCase().contains(q);
          }).toList();

          return AlertDialog(
            backgroundColor: const Color(0xFF0F1420),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: Color(0xFF222634)),
            ),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: const Color(0xFF38BDF8).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.hub_rounded,
                    color: Color(0xFF38BDF8),
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Conectar infraestruturas de IA',
                    style: alnText(16, weight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 520,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    onChanged: (v) => setLocal(() => filter = v.trim()),
                    style: alnText(13),
                    decoration: InputDecoration(
                      hintText: 'Filtrar por nome, cliente ou ambiente...',
                      hintStyle: alnText(12.5, color: kAlnTextSec),
                      prefixIcon: const Icon(Icons.search, size: 18, color: kAlnTextSec),
                      isDense: true,
                      filled: true,
                      fillColor: const Color(0xFF0B0D13),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Color(0xFF222634)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Color(0xFF222634)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 380),
                    child: data.infrastructures.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.symmetric(vertical: 24),
                            child: Text(
                              'Ainda não existem infraestruturas cadastradas.\nCrie uma nova diretamente no nicho.',
                              textAlign: TextAlign.center,
                              style: alnText(13, color: kAlnTextSec),
                            ),
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            itemCount: infras.length,
                            separatorBuilder: (_, _) => const Divider(
                              height: 1,
                              color: Color(0xFF1E2433),
                            ),
                            itemBuilder: (ctx, idx) {
                              final infra = infras[idx];
                              final isSelected = selected.contains(infra.id);
                              final stCol = _statusColor(infra.status);

                              return CheckboxListTile(
                                value: isSelected,
                                activeColor: const Color(0xFF38BDF8),
                                tileColor: isSelected
                                    ? const Color(0xFF38BDF8).withValues(alpha: 0.08)
                                    : null,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                onChanged: (v) => setLocal(() {
                                  if (v == true) {
                                    selected.add(infra.id);
                                  } else {
                                    selected.remove(infra.id);
                                  }
                                }),
                                title: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        infra.name,
                                        style: alnText(
                                          13.5,
                                          weight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: stCol.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(5),
                                        border: Border.all(
                                          color: stCol.withValues(alpha: 0.35),
                                        ),
                                      ),
                                      child: Text(
                                        infra.status.isNotEmpty ? infra.status : 'Ativo',
                                        style: alnText(
                                          10.5,
                                          weight: FontWeight.w700,
                                          color: stCol,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Row(
                                    children: [
                                      if (infra.client.isNotEmpty) ...[
                                        const Icon(Icons.business_rounded, size: 12, color: kAlnTextSec),
                                        const SizedBox(width: 4),
                                        Text(infra.client, style: alnText(11.5, color: kAlnTextSec)),
                                        const SizedBox(width: 10),
                                      ],
                                      if (infra.environment.isNotEmpty) ...[
                                        const Icon(Icons.layers_outlined, size: 12, color: kAlnTextSec),
                                        const SizedBox(width: 4),
                                        Text(infra.environment, style: alnText(11.5, color: kAlnTextSec)),
                                      ],
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0284C7),
                ),
                onPressed: () => Navigator.pop(ctx, selected.toList()),
                child: Text('Conectar (${selected.length})'),
              ),
            ],
          );
        },
      ),
    );
    if (result != null) onChanged(result);
  }

  Future<void> _create(
    BuildContext context,
    WidgetRef ref,
    BusinessData data,
  ) async {
    final before = data.infrastructures.map((i) => i.id).toSet();
    final newId = await showDialog<String>(
      context: context,
      builder: (_) => BizInfraDialog(modules: data.modules),
    );
    if (newId != null && newId.isNotEmpty) {
      if (!infrastructureIds.contains(newId)) {
        onChanged([...infrastructureIds, newId]);
      }
    } else {
      final fresh = await ref.read(businessProvider.future);
      final created = fresh.infrastructures
          .map((i) => i.id)
          .where((id) => !before.contains(id));
      if (created.isNotEmpty) {
        onChanged([...infrastructureIds, ...created]);
      }
    }
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    BizInfra infra,
    BusinessData data,
  ) async {
    await showDialog<String>(
      context: context,
      builder: (_) => BizInfraDialog(infra: infra, modules: data.modules),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(businessProvider);
    final data = async.hasValue ? async.value : null;
    final connected = data == null
        ? <BizInfra>[]
        : data.infrastructures
            .where((i) => infrastructureIds.contains(i.id))
            .toList();

    const cyanAccent = Color(0xFF38BDF8);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (nicheId != null && nicheId!.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1E1B4B), Color(0xFF0F1420)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF6366F1).withValues(alpha: 0.45)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF6366F1).withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.auto_stories_rounded, color: Color(0xFF818CF8), size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Playbook AI-First do Nicho',
                        style: alnText(13.5, weight: FontWeight.w800, color: Colors.white),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Cruza Mercado, Gap Analysis, Infraestrutura de IA e Ofertas em 19 seções.',
                        style: alnText(11.5, color: kAlnTextSec),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF6366F1),
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: const Icon(Icons.arrow_forward_rounded, size: 14),
                  label: const Text('Abrir Playbook', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  onPressed: () => context.go('/alinhamento/business?aba=14&nicheId=$nicheId'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],

        // ── Header Neon Dark da Aba ──
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF0F1420),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: cyanAccent.withValues(alpha: 0.35),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: cyanAccent.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.hub_rounded,
                      color: cyanAccent,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'CONEXÕES DE IA DO NICHO',
                    style: alnText(
                      11,
                      weight: FontWeight.w800,
                      color: cyanAccent,
                    ).copyWith(letterSpacing: 1.2),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: cyanAccent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: cyanAccent.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Text(
                      '${connected.length} conectada(s)',
                      style: alnText(11, weight: FontWeight.w700, color: cyanAccent),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Vincule ou crie as infraestruturas de IA e stacks operacionais responsáveis por automatizar a entrega para este nicho.',
                style: alnText(12.5, color: kAlnTextSec),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  OutlinedButton.icon(
                    onPressed: data == null ? null : () => _connect(context, data),
                    icon: const Icon(Icons.link_rounded, size: 16),
                    label: const Text('Conectar infraestrutura existente'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: cyanAccent,
                      side: BorderSide(color: cyanAccent.withValues(alpha: 0.45)),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: data == null
                        ? null
                        : () => _create(context, ref, data),
                    icon: const Icon(Icons.add_circle_outline_rounded, size: 16),
                    label: const Text('Criar nova infraestrutura de IA'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF0284C7),
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // ── Lista de Infraestruturas ou Empty State ──
        if (connected.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
            decoration: BoxDecoration(
              color: const Color(0xFF0B0D13),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF222634)),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: cyanAccent.withValues(alpha: 0.08),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.hub_rounded,
                    size: 38,
                    color: cyanAccent.withValues(alpha: 0.7),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Nenhuma infraestrutura de IA conectada a este nicho ainda',
                  textAlign: TextAlign.center,
                  style: alnText(14.5, weight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Text(
                    'Conecte stacks de agentes, automações ou crie uma infraestrutura de IA personalizada para solucionar as lacunas deste mercado.',
                    textAlign: TextAlign.center,
                    style: alnText(12.5, color: kAlnTextSec),
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: data == null ? null : () => _connect(context, data),
                      icon: const Icon(Icons.link_rounded, size: 15),
                      label: const Text('Conectar existente'),
                    ),
                    FilledButton.icon(
                      onPressed: data == null ? null : () => _create(context, ref, data),
                      icon: const Icon(Icons.add_rounded, size: 16),
                      label: const Text('Criar nova infraestrutura'),
                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0284C7)),
                    ),
                  ],
                ),
              ],
            ),
          )
        else
          Column(
            children: [
              for (final infra in connected) ...[
                _buildInfraCard(context, ref, infra, data),
                const SizedBox(height: 12),
              ],
            ],
          ),

        // ── Seção Opcional: Personas do Nicho ──
        if (personaIds != null && onPersonasChanged != null) ...[
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF0F1420),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _kRose.withValues(alpha: 0.35),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: _kRose.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.person_search_rounded,
                        color: _kRose,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'PERSONAS & ICPS CONECTADOS',
                      style: alnText(
                        11,
                        weight: FontWeight.w800,
                        color: _kRose,
                      ).copyWith(letterSpacing: 1.2),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Perfis ideais de cliente deste nicho para os quais a IA deve operar.',
                  style: alnText(12.5, color: kAlnTextSec),
                ),
                const SizedBox(height: 12),
                NichePersonasSection(
                  personaIds: personaIds!,
                  onChanged: onPersonasChanged!,
                ),
              ],
            ),
          ),
        ],

        // ── Seção: Ofertas Comerciais Conectadas ──
        const SizedBox(height: 20),
        _buildOffersSection(context, ref, data),
      ],
    );
  }

  Widget _buildInfraCard(
    BuildContext context,
    WidgetRef ref,
    BizInfra infra,
    BusinessData? data,
  ) {
    const cyanAccent = Color(0xFF38BDF8);
    final stCol = _statusColor(infra.status);
    final infraConns = data?.connections
        .where((c) => c.infrastructureId == infra.id)
        .toList() ?? [];

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0F1420),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFF222634),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Linha de Cabeçalho do Card
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 10),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: cyanAccent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.memory_rounded,
                    color: cyanAccent,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        infra.name,
                        style: alnText(15, weight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: stCol.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: stCol.withValues(alpha: 0.35)),
                            ),
                            child: Text(
                              infra.status.isNotEmpty ? infra.status : 'Ativo',
                              style: alnText(10.5, weight: FontWeight.w700, color: stCol),
                            ),
                          ),
                          if (infra.environment.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF8B5CF6).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(
                                  color: const Color(0xFF8B5CF6).withValues(alpha: 0.35),
                                ),
                              ),
                              child: Text(
                                infra.environment,
                                style: alnText(
                                  10.5,
                                  weight: FontWeight.w700,
                                  color: const Color(0xFFA78BFA),
                                ),
                              ),
                            ),
                          if (infra.client.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF222634),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.business_rounded, size: 10, color: kAlnTextSec),
                                  const SizedBox(width: 3),
                                  Text(
                                    infra.client,
                                    style: alnText(10.5, color: kAlnTextSec),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                // Botão Editar Infra
                IconButton(
                  tooltip: 'Configurar / Editar infraestrutura',
                  icon: const Icon(Icons.tune_rounded, size: 18, color: Colors.white70),
                  onPressed: data == null ? null : () => _edit(context, ref, infra, data),
                ),
                // Botão Desvincular
                IconButton(
                  tooltip: 'Desvincular do nicho',
                  icon: const Icon(Icons.link_off_rounded, size: 18, color: Color(0xFFF43F5E)),
                  onPressed: () => onChanged(
                    infrastructureIds.where((id) => id != infra.id).toList(),
                  ),
                ),
              ],
            ),
          ),

          // Descrição (se houver)
          if (infra.description.isNotEmpty) ...[
            const Divider(height: 1, color: Color(0xFF1E2433)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Text(
                infra.description,
                style: alnText(12.5, color: kAlnTextSec),
              ),
            ),
          ],

          // Módulos / Ferramentas conectadas
          if (infraConns.isNotEmpty) ...[
            const Divider(height: 1, color: Color(0xFF1E2433)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  const Icon(Icons.extension_outlined, size: 13, color: kAlnTextSec),
                  const SizedBox(width: 6),
                  Text(
                    'Módulos / Conexões:',
                    style: alnText(11.5, weight: FontWeight.w600, color: kAlnTextSec),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        for (final c in infraConns)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1E2433),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              c.alias.isNotEmpty ? c.alias : (c.provider.isNotEmpty ? c.provider : 'Módulo'),
                              style: alnText(11, color: Colors.white),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildOffersSection(
    BuildContext context,
    WidgetRef ref,
    BusinessData? data,
  ) {
    const emeraldAccent = Color(0xFF10B981);
    final offers = data == null
        ? <BizOffer>[]
        : data.offers.where((o) {
            if (infrastructureIds.contains(o.infrastructureId)) return true;
            if (nicheName != null &&
                nicheName!.isNotEmpty &&
                o.offerTarget.toLowerCase().contains(nicheName!.toLowerCase())) {
              return true;
            }
            return false;
          }).toList();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF0F1420),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: emeraldAccent.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: emeraldAccent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.diamond_rounded,
                  color: emeraldAccent,
                  size: 18,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'OFERTAS COMERCIAIS CONECTADAS',
                style: alnText(
                  11,
                  weight: FontWeight.w800,
                  color: emeraldAccent,
                ).copyWith(letterSpacing: 1.2),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: emeraldAccent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: emeraldAccent.withValues(alpha: 0.3),
                  ),
                ),
                child: Text(
                  '${offers.length} oferta(s)',
                  style: alnText(11, weight: FontWeight.w700, color: emeraldAccent),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Propostas de valor e modelos de monetização vinculados a este nicho.',
            style: alnText(12.5, color: kAlnTextSec),
          ),
          const SizedBox(height: 14),
          if (offers.isEmpty) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF0B0D13),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF1E2433)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline_rounded, size: 18, color: kAlnTextSec),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Nenhuma oferta vinculada a este nicho ainda. Crie uma oferta estruturada.',
                      style: alnText(12, color: kAlnTextSec),
                    ),
                  ),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF059669),
                      foregroundColor: Colors.white,
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.add_rounded, size: 14),
                    label: const Text('Nova Oferta', style: TextStyle(fontSize: 11.5)),
                    onPressed: () => context.push('/alinhamento/business/oferta/nova'),
                  ),
                ],
              ),
            ),
          ] else ...[
            for (final offer in offers)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFF0B0D13),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF222634)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.verified_rounded, size: 16, color: emeraldAccent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            offer.name,
                            style: alnText(13.5, weight: FontWeight.w700),
                          ),
                          if (offer.offerResult.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              offer.offerResult,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: alnText(11.5, color: kAlnTextSec),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: emeraldAccent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        offer.status.isNotEmpty ? offer.status : 'Ativa',
                        style: alnText(10.5, weight: FontWeight.w700, color: emeraldAccent),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Editar Oferta',
                      icon: const Icon(Icons.edit_rounded, size: 16, color: Colors.white70),
                      onPressed: () => context.push(
                        '/alinhamento/business/oferta/editar?id=${offer.id}',
                        extra: offer,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

