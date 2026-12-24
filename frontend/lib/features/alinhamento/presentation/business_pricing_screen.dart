import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/business.dart';
import 'triforce_imobgrowth_niche_common.dart' show ImobWorkspaceGate, watchImobGrowthInfra;
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'front_office_pricing_dialog.dart' show openFrontOfficePricing;
import 'triforce_imobgrowth_niche_economics.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _kGreen = Color(0xFF34D399);

String _brl(double v) {
  final digits = v.round().abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write('.');
    buf.write(digits[i]);
  }
  return 'R\$ ${v < 0 ? '-' : ''}$buf';
}

/// Negócio › INFRA IA › Precificação
///
/// Central de precificação das infraestruturas: cada uma mostra o modelo aplicado
/// (Projeto, Setup + recorrência, Recorrência pura, Fixo + performance) e abre o
/// configurador dos 4 modelos. Com [onlyImob], mostra só as infraestruturas "Imob…".
class BusinessPricingScreen extends ConsumerStatefulWidget {
  final bool onlyImob;
  const BusinessPricingScreen({super.key, this.onlyImob = false});

  @override
  ConsumerState<BusinessPricingScreen> createState() => _PricingState();
}

class _PricingState extends ConsumerState<BusinessPricingScreen> {
  String _query = '';
  String _filter = 'todas'; // todas | precificadas | pendentes

  Future<void> _price(BizInfra infra) =>
      openFrontOfficePricing(context, infra: infra, onApplied: () => ref.invalidate(businessProvider));

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(businessProvider);
    final title = widget.onlyImob ? 'ImobGrowth · Precificação' : 'Precificação';

    return AlnScaffold(
      navIndex: widget.onlyImob ? AlnBottomNav.infraIa : AlnBottomNav.business,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Row(children: [
          const Icon(Icons.price_change_outlined, color: _kGreen),
          const SizedBox(width: 10),
          Flexible(child: Text(title, style: alnText(18, weight: FontWeight.w800))),
        ]),
        actions: [
          IconButton(
            tooltip: 'Atualizar',
            onPressed: () => ref.invalidate(businessProvider),
            icon: const Icon(Icons.refresh_rounded, color: kAlnTextSec),
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(businessProvider)),
        data: (data) {
          var infras = data.infrastructures.toList();
          if (widget.onlyImob) {
            final imob = watchImobGrowthInfra(ref, data);
            if (imob == null) return const ImobWorkspaceGate();
            infras = [imob];
          }
          final priced = infras.where((i) => i.commercial.pricingModel.isNotEmpty).toList();
          final mrr = priced.fold<double>(0, (s, i) => s + i.commercial.monthly);

          final q = _query.trim().toLowerCase();
          final visible = infras.where((i) {
            final isPriced = i.commercial.pricingModel.isNotEmpty;
            if (_filter == 'precificadas' && !isPriced) return false;
            if (_filter == 'pendentes' && isPriced) return false;
            return q.isEmpty || i.name.toLowerCase().contains(q) || i.client.toLowerCase().contains(q);
          }).toList()
            ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            children: [
              Text(
                'Escolha entre os 4 modelos estratégicos de monetização (Projeto, Setup + recorrência, '
                'Recorrência pura, Fixo + performance) e configure os valores de cada infraestrutura.',
                style: alnText(12.5, color: kAlnTextSec),
              ),
              const SizedBox(height: 14),
              Wrap(spacing: 10, runSpacing: 10, children: [
                _Kpi(label: 'Infraestruturas', value: '${infras.length}'),
                _Kpi(label: 'Precificadas', value: '${priced.length}', color: _kGreen),
                _Kpi(
                  label: 'Pendentes',
                  value: '${infras.length - priced.length}',
                  color: const Color(0xFFF59E0B),
                ),
                _Kpi(label: 'Recorrência/mês (tabela)', value: _brl(mrr), color: const Color(0xFF38BDF8)),
              ]),
              const SizedBox(height: 14),
              Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                SizedBox(
                  width: 280,
                  child: TextField(
                    onChanged: (v) => setState(() => _query = v),
                    style: alnText(13),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: 'Buscar infraestrutura ou cliente',
                      prefixIcon: const Icon(Icons.search_rounded, size: 18),
                      filled: true,
                      fillColor: kAlnSurface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: kAlnBorder),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: kAlnBorder),
                      ),
                    ),
                  ),
                ),
                for (final f in const [('todas', 'Todas'), ('precificadas', 'Precificadas'), ('pendentes', 'Pendentes')])
                  ChoiceChip(
                    label: Text(f.$2),
                    selected: _filter == f.$1,
                    onSelected: (_) => setState(() => _filter = f.$1),
                    showCheckmark: false,
                    selectedColor: _kGreen.withValues(alpha: 0.18),
                    backgroundColor: kAlnSurface,
                    labelStyle: alnText(12, weight: FontWeight.w700),
                    side: BorderSide(color: _filter == f.$1 ? _kGreen : kAlnBorder),
                  ),
              ]),
              const SizedBox(height: 14),
              if (visible.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: kAlnSurface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: kAlnBorder),
                  ),
                  child: Text(
                    infras.isEmpty
                        ? (widget.onlyImob
                            ? 'Nenhuma infraestrutura com "Imob" no nome. Crie a infraestrutura ImobGrowth em Negócio › Infraestruturas.'
                            : 'Nenhuma infraestrutura cadastrada ainda.')
                        : 'Nenhuma infraestrutura neste filtro.',
                    textAlign: TextAlign.center,
                    style: alnText(12.5, color: kAlnTextSec),
                  ),
                )
              else
                LayoutBuilder(builder: (context, c) {
                  final columns = c.maxWidth >= 900 ? 2 : 1;
                  final width = (c.maxWidth - (columns - 1) * 12) / columns;
                  return Wrap(spacing: 12, runSpacing: 12, children: [
                    for (final infra in visible)
                      SizedBox(width: width, child: _InfraPricingCard(infra: infra, onPrice: () => _price(infra))),
                  ]);
                }),
              if (widget.onlyImob) const ImobNicheEconomicsSection(),
            ],
          );
        },
      ),
    );
  }
}

class _InfraPricingCard extends StatelessWidget {
  final BizInfra infra;
  final VoidCallback onPrice;
  const _InfraPricingCard({required this.infra, required this.onPrice});

  @override
  Widget build(BuildContext context) {
    final c = infra.commercial;
    final priced = c.pricingModel.isNotEmpty;
    final accent = priced ? _kGreen : const Color(0xFFF59E0B);

    return Material(
      color: kAlnSurface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onPrice,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: accent.withValues(alpha: 0.35)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(infra.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: alnText(15.5, weight: FontWeight.w800)),
                  Text(infra.client.isEmpty ? 'Sem cliente' : infra.client,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: alnText(11.5, color: kAlnTextSec)),
                ]),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(priced ? c.pricingModelLabel : 'Sem modelo',
                    style: alnText(11, weight: FontWeight.w700, color: accent)),
              ),
            ]),
            const SizedBox(height: 12),
            Wrap(spacing: 16, runSpacing: 8, children: [
              _Value(label: 'Setup', value: c.setup > 0 ? _brl(c.setup) : '—'),
              _Value(label: 'Mensal', value: c.monthly > 0 ? _brl(c.monthly) : '—'),
              _Value(label: 'Performance', value: c.feePercent > 0 ? '${c.feePercent.toStringAsFixed(c.feePercent % 1 == 0 ? 0 : 1)}%' : '—'),
              _Value(label: '1º ano (fixo)', value: c.firstYearFixed > 0 ? _brl(c.firstYearFixed) : '—'),
            ]),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: _kGreen,
                  side: BorderSide(color: _kGreen.withValues(alpha: 0.45)),
                ),
                onPressed: onPrice,
                icon: const Icon(Icons.price_change_outlined, size: 16),
                label: Text(priced ? 'Ajustar precificação' : 'Precificar (4 modelos)'),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Value extends StatelessWidget {
  final String label;
  final String value;
  const _Value({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: alnText(11, color: kAlnTextSec)),
        Text(value, style: alnText(14, weight: FontWeight.w800)),
      ]);
}

class _Kpi extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _Kpi({required this.label, required this.value, this.color = Colors.white});

  @override
  Widget build(BuildContext context) => Container(
        width: 200,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: kAlnSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: kAlnBorder),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: alnText(19, weight: FontWeight.w800, color: color)),
          Text(label, style: alnText(11.5, color: kAlnTextSec)),
        ]),
      );
}
