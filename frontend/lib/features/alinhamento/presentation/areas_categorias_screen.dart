import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../financeiro/data/financeiro_repository.dart';
import '../data/alinhamento_repository.dart';
import '../data/zona_hub.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'piramide_screen.dart' show brl;
import 'widgets/planner_categorias_card.dart';
import 'widgets/planner_mes_seletor_barra.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _kCatRoxo = Color(0xFF8B5CF6);
const _kCatMenta = Color(0xFF10B981);
const _kCatOuro = Color(0xFFF5C542);
const _kCatCiano = Color(0xFF06B6D4);

/// Tela dedicada de Áreas & Categorias dentro do Financeiro.
class AreasCategoriasScreen extends ConsumerWidget {
  const AreasCategoriasScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncPlanner = ref.watch(plannerFinanceiroProvider);
    final asyncMedia = ref.watch(mediaGastosProvider);

    return AlnScaffold(
      navIndex: AlnBottomNav.financeiro,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: _kCatRoxo.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _kCatRoxo.withValues(alpha: 0.35)),
              ),
              child: const Icon(Icons.folder_special_rounded, color: _kCatRoxo, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Áreas & Categorias',
                style: alnText(18, weight: FontWeight.w800),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
      body: asyncPlanner.when(
        loading: () => const Center(child: CircularProgressIndicator(color: _kCatRoxo)),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(plannerFinanceiroProvider)),
        data: (p) => RefreshIndicator(
          color: _kCatRoxo,
          onRefresh: () async {
            ref.invalidate(plannerFinanceiroProvider);
            ref.invalidate(mediaGastosProvider);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 96),
            children: [
              const PlannerMesSeletorBarra(),
              const SizedBox(height: 16),
              _buildHeroKpis(p, asyncMedia.valueOrNull),
              const SizedBox(height: 18),
              asyncMedia.when(
                loading: () => Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: kAlnSurface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: kAlnBorder),
                  ),
                  child: const Center(child: CircularProgressIndicator(color: _kCatCiano)),
                ),
                error: (_, _) => const SizedBox.shrink(),
                data: (media) => _MediaGastosCard(media: media),
              ),
              const SizedBox(height: 20),
              PlannerCategoriasCard(planner: p),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroKpis(PlannerFinanceiro p, MediaGastosPayload? media) {
    final cats = p.categorias;
    final totalOrcado = cats.fold<double>(0, (acc, c) => acc + c.orcamentoMensal);
    final totalGasto = cats.fold<double>(0, (acc, c) => acc + c.totalGasto);
    final mediaFelic = cats.isEmpty
        ? 0.0
        : cats.fold<int>(0, (acc, c) => acc + c.felicidade) / cats.length;
    final mediaSig = cats.isEmpty
        ? 0.0
        : cats.fold<int>(0, (acc, c) => acc + c.significado) / cats.length;

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        _kpiCard(
          'Média Mensal (Separar)',
          media != null ? brl(media.mediaMensalTotal) : '...',
          media != null
              ? 'Baseado em ${media.mesesAnalisados} ${media.mesesAnalisados == 1 ? 'mês' : 'meses'}'
              : 'Calculando histórico...',
          _kCatCiano,
          Icons.calculate_rounded,
        ),
        _kpiCard(
          'Orçamento Planejado',
          brl(totalOrcado),
          'Soma das metas de ${cats.length} áreas',
          _kCatRoxo,
          Icons.tune_rounded,
        ),
        _kpiCard(
          'Gasto no Mês Atual',
          brl(totalGasto),
          totalOrcado > 0
              ? '${((totalGasto / totalOrcado) * 100).clamp(0.0, 999.0).toStringAsFixed(0)}% do planejado'
              : 'Total executado no mês',
          _kCatMenta,
          Icons.payments_rounded,
        ),
        _kpiCard(
          'Alinhamento Emocional',
          '${mediaFelic.toStringAsFixed(1)} · ${mediaSig.toStringAsFixed(1)}',
          'Média Felicidade · Significado',
          _kCatOuro,
          Icons.auto_awesome_rounded,
        ),
      ],
    );
  }

  Widget _kpiCard(String label, String valor, String sub, Color cor, IconData icon) {
    return Container(
      width: 240,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: cor, size: 17),
              const SizedBox(width: 8),
              Expanded(child: Text(label, style: alnText(12, color: kAlnTextSec), overflow: TextOverflow.ellipsis)),
            ],
          ),
          const SizedBox(height: 8),
          Text(valor, style: alnText(20, weight: FontWeight.w900, color: cor)),
          const SizedBox(height: 3),
          Text(sub, style: alnText(11, color: kAlnTextSec.withValues(alpha: 0.8))),
        ],
      ),
    );
  }
}

class _MediaGastosCard extends StatefulWidget {
  final MediaGastosPayload media;
  const _MediaGastosCard({required this.media});

  @override
  State<_MediaGastosCard> createState() => _MediaGastosCardState();
}

class _MediaGastosCardState extends State<_MediaGastosCard> {
  bool _verSubcategorias = true;

  @override
  Widget build(BuildContext context) {
    final m = widget.media;
    final itens = _verSubcategorias && m.subcategorias.isNotEmpty ? m.subcategorias : m.categorias;
    final maxMedia = itens.isEmpty ? 1.0 : itens.first.mediaMensal;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _kCatCiano.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _kCatCiano.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.calculate_rounded, color: _kCatCiano, size: 19),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Média Mensal de Gastos · Quanto Separar', style: alnText(15, weight: FontWeight.w800)),
                    Text(
                      m.mesesAnalisados == 0
                          ? 'Registre pagamentos para calcular sua média mensal automática'
                          : 'Histórico de ${m.mesesAnalisados} ${m.mesesAnalisados == 1 ? 'mês' : 'meses'} · Total médio: ${brl(m.mediaMensalTotal)}/mês',
                      style: alnText(12, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
              if (m.subcategorias.isNotEmpty && m.categorias.isNotEmpty)
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Áreas')),
                    ButtonSegment(value: true, label: Text('Subcategorias')),
                  ],
                  selected: {_verSubcategorias},
                  onSelectionChanged: (s) => setState(() => _verSubcategorias = s.first),
                ),
            ],
          ),
          if (itens.isNotEmpty) ...[
            const SizedBox(height: 16),
            for (final item in itens.take(10)) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.03),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item.nome, style: alnText(13.5, weight: FontWeight.w700)),
                              Text(
                                '${_verSubcategorias ? '${item.categoria} · ' : ''}'
                                '${item.mesesComGasto}/${m.mesesAnalisados} meses · '
                                'Pico: ${brl(item.maiorMes)}',
                                style: alnText(11, color: kAlnTextSec),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              'Separar ${brl(item.mediaMensal)}/mês',
                              style: alnText(13, weight: FontWeight.w800, color: _kCatCiano),
                            ),
                            if (item.mediaQuandoGasta != item.mediaMensal)
                              Text(
                                'Nos meses com gasto: ${brl(item.mediaQuandoGasta)}',
                                style: alnText(10.5, color: kAlnTextSec),
                              ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: maxMedia <= 0 ? 0 : (item.mediaMensal / maxMedia).clamp(0.0, 1.0),
                        minHeight: 5,
                        backgroundColor: Colors.white.withValues(alpha: 0.06),
                        valueColor: const AlwaysStoppedAnimation(_kCatCiano),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
