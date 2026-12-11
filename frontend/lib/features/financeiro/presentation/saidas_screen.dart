import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../alinhamento/presentation/aln_page_widgets.dart' show AlnScaffold, AlnBottomNav;
import '../../alinhamento/presentation/alinhamento_theme.dart' hide dataLonga, statusColor;
import '../../alinhamento/presentation/assistente_bot.dart' show abrirAssistente;
import '../../alinhamento/presentation/widgets/planner_saida_detalhes_dialog.dart' show showDialogDetalhesSaida;
import '../../alinhamento/presentation/widgets/planner_saida_dialog.dart' show showDialogEditarSaida;
import '../data/financeiro_repository.dart';
import '../data/saida.dart';
import 'financeiro_theme.dart';
import 'widgets/pagamento_sheet.dart';

enum _Filtro {
  todas('Todas'),
  aPagar('A pagar'),
  atrasadas('Atrasadas'),
  pagas('Pagas no mês'),
  parceladas('Parceladas'),
  cartao('No cartão'),
  quitadas('Quitadas');

  final String label;
  const _Filtro(this.label);
}

/// Home do Financeiro APP: resumo do mês + lista de saídas integrada ao Triforce.
class SaidasScreen extends ConsumerStatefulWidget {
  const SaidasScreen({super.key});

  @override
  ConsumerState<SaidasScreen> createState() => _SaidasScreenState();
}

class _SaidasScreenState extends ConsumerState<SaidasScreen> {
  _Filtro _filtro = _Filtro.todas;
  String _busca = '';
  String? _categoria;

  Future<void> _novaSaida() async {
    await abrirAssistente(context, fluxo: 'saida');
    ref.invalidate(saidasProvider);
  }

  Future<void> _abrir(Saida s) async {
    await showDialogDetalhesSaida(context, ref, saidaId: s.id);
    ref.invalidate(saidasProvider);
  }

  Future<void> _editar(Saida s) async {
    await showDialogEditarSaida(
      context,
      ref,
      saidaId: s.id,
      descricaoInicial: s.descricao,
      valorInicial: s.valorMensal,
      dataInicial: s.dataVencimento,
      categoriaInicial: s.categoria,
    );
  }

  Future<void> _pagar(Saida s) async {
    final ok = await showPagamentoSheet(context, s);
    if (ok) {
      ref.invalidate(saidasProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Pagamento de "${s.descricao}" registrado.'), backgroundColor: kFinPrimary),
        );
      }
    }
  }

  Future<void> _excluir(Saida s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kFinSurfaceAlt,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: kFinAtrasado.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.delete_outline_rounded, color: kFinAtrasado, size: 20),
            ),
            const SizedBox(width: 10),
            Text('Excluir saída?', style: finText(18, weight: FontWeight.w800)),
          ],
        ),
        content: Text(
          '"${s.descricao}" e todo o histórico de pagamentos serão removidos. Essa ação não pode ser desfeita.',
          style: finText(13, color: kFinTextSec),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: kFinAtrasado,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Excluir', style: finText(14, weight: FontWeight.w800, color: Colors.white)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await ref.read(financeiroRepositoryProvider).removeSaida(s.id);
      ref.invalidate(saidasProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Saída "${s.descricao}" excluída com sucesso.'), backgroundColor: kFinAtrasado),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', '')), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  bool _match(Saida s) {
    if (_categoria != null && s.categoria != _categoria) return false;
    if (_busca.isNotEmpty) {
      final q = _busca.toLowerCase();
      if (!s.descricao.toLowerCase().contains(q) && !s.categoria.toLowerCase().contains(q)) return false;
    }
    return switch (_filtro) {
      _Filtro.todas => true,
      _Filtro.aPagar => !s.quitado && !s.pagoEsteMes,
      _Filtro.atrasadas => s.status == StatusPagamento.atrasado,
      _Filtro.pagas => s.pagoEsteMes,
      _Filtro.parceladas => s.parcelado && !s.quitado,
      _Filtro.cartao => s.inclusoCartao,
      _Filtro.quitadas => s.quitado,
    };
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(saidasProvider);
    final width = MediaQuery.of(context).size.width;
    final isWide = width >= 900;
    final hPad = isWide ? 40.0 : 20.0;

    return AlnScaffold(
      navIndex: AlnBottomNav.financeiro,
      backgroundColor: kAlnBackground,
      body: RefreshIndicator(
        color: kAlnPrimary,
        onRefresh: () => ref.refresh(saidasProvider.future),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(hPad, MediaQuery.paddingOf(context).top + 16, hPad, 8),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                      tooltip: 'Voltar ao Planner Financeiro',
                      onPressed: () {
                        if (context.canPop()) {
                          context.pop();
                        } else {
                          context.go('/alinhamento/planner-financeiro');
                        }
                      },
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Gerenciar Saídas e Parcelamentos', style: alnText(20, weight: FontWeight.w900)),
                          const SizedBox(height: 2),
                          Text(
                            'Controle completo de contas, vencimentos e parcelas · ${mesAno(DateTime.now())}',
                            style: alnText(12, color: kAlnTextSec),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            ...async.when(
              loading: () => [
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator(color: kAlnPrimary)),
                ),
              ],
              error: (e, _) => [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _ErrorState(
                    message: e.toString().replaceFirst('Exception: ', ''),
                    onRetry: () => ref.invalidate(saidasProvider),
                  ),
                ),
              ],
              data: (payload) => _buildContent(payload, hPad, isWide),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildContent(SaidasPayload payload, double hPad, bool isWide) {
    if (payload.saidas.isEmpty) {
      return [
        SliverFillRemaining(hasScrollBody: false, child: _EmptyState(onCreate: _novaSaida)),
      ];
    }

    final filtradas = payload.saidas.where(_match).toList();
    final atrasadas = filtradas.where((s) => s.status == StatusPagamento.atrasado).toList();
    final esteMes = filtradas
        .where((s) => !s.quitado && s.status != StatusPagamento.atrasado && (s.venceEsteMes || s.pagoEsteMes))
        .toList();
    final proximos = filtradas
        .where((s) => !s.quitado && s.status != StatusPagamento.atrasado && !s.venceEsteMes && !s.pagoEsteMes)
        .toList();
    final quitadas = filtradas.where((s) => s.quitado).toList();

    final categorias = payload.saidas.map((s) => s.categoria).toSet().toList()..sort();

    return [
      SliverPadding(
        padding: EdgeInsets.fromLTRB(hPad, 22, hPad, 0),
        sliver: SliverToBoxAdapter(child: _ResumoHero(resumo: payload.resumo)),
      ),
      SliverPadding(
        padding: EdgeInsets.fromLTRB(hPad, 14, hPad, 0),
        sliver: SliverToBoxAdapter(child: _KpiGrid(resumo: payload.resumo, isWide: isWide)),
      ),
      if (payload.resumo.porCategoria.isNotEmpty)
        SliverPadding(
          padding: EdgeInsets.fromLTRB(hPad, 14, hPad, 0),
          sliver: SliverToBoxAdapter(
            child: _CategoriasCard(
              itens: payload.resumo.porCategoria,
              selecionada: _categoria,
              onSelect: (c) => setState(() => _categoria = _categoria == c ? null : c),
            ),
          ),
        ),
      SliverPadding(
        padding: EdgeInsets.fromLTRB(hPad, 26, hPad, 0),
        sliver: SliverToBoxAdapter(
          child: _Toolbar(
            filtro: _filtro,
            categoria: _categoria,
            categorias: categorias,
            onFiltro: (f) => setState(() => _filtro = f),
            onBusca: (q) => setState(() => _busca = q.trim()),
            onCategoria: (c) => setState(() => _categoria = c),
          ),
        ),
      ),
      if (filtradas.isEmpty)
        SliverPadding(
          padding: EdgeInsets.fromLTRB(hPad, 40, hPad, 120),
          sliver: SliverToBoxAdapter(
            child: Center(
              child: Text('Nenhuma saída para este filtro.', style: finText(13, color: kFinTextSec)),
            ),
          ),
        ),
      ..._section('Atrasadas', atrasadas, hPad, kFinAtrasado),
      ..._section('Este mês', esteMes, hPad, kFinPrimary),
      ..._section('Próximos vencimentos', proximos, hPad, kFinPendente),
      ..._section('Quitadas', quitadas, hPad, kFinQuitado),
      const SliverToBoxAdapter(child: SizedBox(height: 120)),
    ];
  }

  List<Widget> _section(String title, List<Saida> items, double hPad, Color color) {
    if (items.isEmpty) return const [];
    final total = items.fold<double>(0, (a, s) => a + s.valorMensal);
    return [
      SliverPadding(
        padding: EdgeInsets.fromLTRB(hPad, 24, hPad, 10),
        sliver: SliverToBoxAdapter(
          child: Row(
            children: [
              Container(width: 4, height: 16, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4))),
              const SizedBox(width: 10),
              Text(title, style: finText(15, weight: FontWeight.w800)),
              const SizedBox(width: 8),
              Text('${items.length}', style: finText(13, color: kFinTextSec)),
              const Spacer(),
              Text(brl(total), style: finText(13, weight: FontWeight.w700, color: color)),
            ],
          ),
        ),
      ),
      SliverPadding(
        padding: EdgeInsets.symmetric(horizontal: hPad),
        sliver: SliverList.separated(
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, i) => _SaidaTile(
            saida: items[i],
            onTap: () => _abrir(items[i]),
            onPagar: () => _pagar(items[i]),
            onEditar: () => _editar(items[i]),
            onExcluir: () => _excluir(items[i]),
          ),
        ),
      ),
    ];
  }
}

// ── Resumo ───────────────────────────────────────────────────────────────────

class _ResumoHero extends StatelessWidget {
  final ResumoSaidas resumo;
  const _ResumoHero({required this.resumo});

  @override
  Widget build(BuildContext context) {
    final totalMes = resumo.pagoNoMes + resumo.aPagarNoMes;
    final progresso = totalMes <= 0 ? 0.0 : (resumo.pagoNoMes / totalMes).clamp(0.0, 1.0);

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            kFinPrimary.withValues(alpha: 0.22),
            kFinSurface.withValues(alpha: 0.92),
            kFinSurface.withValues(alpha: 0.92),
          ],
        ),
        border: Border.all(color: kFinPrimary.withValues(alpha: 0.3)),
        boxShadow: [BoxShadow(color: kFinPrimary.withValues(alpha: 0.10), blurRadius: 30, offset: const Offset(0, 10))],
      ),
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FinEyebrow('Compromisso mensal'),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(brl(resumo.compromissoMensal), style: finText(34, weight: FontWeight.w900, spacing: -1)),
          ),
          const SizedBox(height: 4),
          Text('Soma das saídas recorrentes e parcelas ativas', style: finText(12, color: kFinTextSec)),
          const SizedBox(height: 20),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progresso,
              minHeight: 10,
              backgroundColor: Colors.white.withValues(alpha: 0.08),
              valueColor: const AlwaysStoppedAnimation(kFinPrimary),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _HeroStat(label: 'Pago no mês', value: brl(resumo.pagoNoMes), color: kFinPago)),
              Expanded(
                child: _HeroStat(
                  label: 'Falta pagar',
                  value: brl(resumo.aPagarNoMes),
                  color: resumo.aPagarNoMes > 0 ? Colors.white : kFinTextSec,
                  alignEnd: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final bool alignEnd;
  const _HeroStat({required this.label, required this.value, required this.color, this.alignEnd = false});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Text(label, style: finText(11, color: kFinTextSec)),
        const SizedBox(height: 2),
        Text(value, style: finText(15, weight: FontWeight.w800, color: color)),
      ],
    );
  }
}

class _KpiGrid extends StatelessWidget {
  final ResumoSaidas resumo;
  final bool isWide;
  const _KpiGrid({required this.resumo, required this.isWide});

  @override
  Widget build(BuildContext context) {
    final cards = [
      _Kpi(
        icon: Icons.event_note_rounded,
        label: 'A pagar no mês',
        value: brl(resumo.aPagarNoMes),
        hint: '${resumo.contasAPagarNoMes} ${resumo.contasAPagarNoMes == 1 ? 'conta' : 'contas'}',
        color: kFinPendente,
      ),
      _Kpi(
        icon: Icons.error_outline_rounded,
        label: 'Em atraso',
        value: brl(resumo.atrasadoTotal),
        hint: resumo.atrasadas == 0 ? 'Tudo em dia' : '${resumo.atrasadas} vencida(s)',
        color: resumo.atrasadas == 0 ? kFinPago : kFinAtrasado,
      ),
      _Kpi(
        icon: Icons.stacked_line_chart_rounded,
        label: 'Saldo parcelado',
        value: brl(resumo.dividaParcelada),
        hint: '${resumo.parcelamentosAtivos} parcelamento(s)',
        color: kFinQuitado,
      ),
      _Kpi(
        icon: Icons.credit_card_rounded,
        label: 'No cartão (mês)',
        value: brl(resumo.noCartaoMes),
        hint: 'Saídas na fatura',
        color: kFinVenceHoje,
      ),
    ];

    return LayoutBuilder(
      builder: (context, c) {
        final cols = isWide ? 4 : 2;
        final w = (c.maxWidth - (cols - 1) * 12) / cols;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [for (final k in cards) SizedBox(width: w, child: k)],
        );
      },
    );
  }
}

class _Kpi extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String hint;
  final Color color;
  const _Kpi({required this.icon, required this.label, required this.value, required this.hint, required this.color});

  @override
  Widget build(BuildContext context) {
    return FinGlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(height: 12),
          Text(label, style: finText(11.5, color: kFinTextSec)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: finText(18, weight: FontWeight.w800)),
          ),
          const SizedBox(height: 2),
          Text(hint, maxLines: 1, overflow: TextOverflow.ellipsis, style: finText(11, color: color)),
        ],
      ),
    );
  }
}

class _CategoriasCard extends StatelessWidget {
  final List<CategoriaTotal> itens;
  final String? selecionada;
  final ValueChanged<String> onSelect;
  const _CategoriasCard({required this.itens, required this.selecionada, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final top = itens.take(5).toList();
    final max = top.isEmpty ? 1.0 : top.first.total;
    return FinGlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const FinEyebrow('Por categoria'),
              const Spacer(),
              Text('valor mensal', style: finText(11, color: kFinTextSec)),
            ],
          ),
          const SizedBox(height: 14),
          for (final c in top) ...[
            InkWell(
              onTap: () => onSelect(c.categoria),
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Icon(categoriaIcon(c.categoria), size: 16, color: categoriaColor(c.categoria)),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 118,
                      child: Text(
                        c.categoria,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: finText(12.5,
                            weight: selecionada == c.categoria ? FontWeight.w800 : FontWeight.w500,
                            color: selecionada == null || selecionada == c.categoria ? Colors.white : kFinTextSec),
                      ),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: max <= 0 ? 0 : (c.total / max).clamp(0.0, 1.0),
                          minHeight: 7,
                          backgroundColor: Colors.white.withValues(alpha: 0.06),
                          valueColor: AlwaysStoppedAnimation(categoriaColor(c.categoria)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(brl(c.total), style: finText(12, weight: FontWeight.w700)),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ── Filtros e busca ──────────────────────────────────────────────────────────

class _Toolbar extends StatelessWidget {
  final _Filtro filtro;
  final String? categoria;
  final List<String> categorias;
  final ValueChanged<_Filtro> onFiltro;
  final ValueChanged<String> onBusca;
  final ValueChanged<String?> onCategoria;

  const _Toolbar({
    required this.filtro,
    required this.categoria,
    required this.categorias,
    required this.onFiltro,
    required this.onBusca,
    required this.onCategoria,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                onChanged: onBusca,
                style: finText(14),
                decoration: InputDecoration(
                  hintText: 'Buscar saída ou categoria',
                  prefixIcon: const Icon(Icons.search_rounded),
                  filled: true,
                  fillColor: kFinSurface.withValues(alpha: 0.85),
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            const SizedBox(width: 10),
            PopupMenuButton<String?>(
              tooltip: 'Filtrar por categoria',
              color: kFinSurfaceAlt,
              onSelected: onCategoria,
              itemBuilder: (_) => [
                const PopupMenuItem<String?>(value: null, child: Text('Todas as categorias')),
                for (final c in categorias) PopupMenuItem<String?>(value: c, child: Text(c)),
              ],
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: kFinSurface.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: categoria != null ? kFinPrimary : const Color(0xFF1F2833)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.filter_list_rounded, size: 18, color: categoria != null ? kFinPrimary : Colors.white70),
                    if (categoria != null) ...[
                      const SizedBox(width: 6),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 110),
                        child: Text(categoria!,
                            overflow: TextOverflow.ellipsis, style: finText(12, weight: FontWeight.w700, color: kFinPrimary)),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final f in _Filtro.values) ...[
                ChoiceChip(
                  label: Text(f.label),
                  selected: filtro == f,
                  onSelected: (_) => onFiltro(f),
                  showCheckmark: false,
                  labelStyle: finText(12.5,
                      weight: FontWeight.w700, color: filtro == f ? Colors.black : Colors.white70),
                  selectedColor: kFinPrimary,
                  backgroundColor: kFinSurface.withValues(alpha: 0.85),
                  side: BorderSide(color: filtro == f ? kFinPrimary : Colors.white12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

// ── Item da lista ────────────────────────────────────────────────────────────

class _SaidaTile extends StatelessWidget {
  final Saida saida;
  final VoidCallback onTap;
  final VoidCallback onPagar;
  final VoidCallback onEditar;
  final VoidCallback onExcluir;
  const _SaidaTile({
    required this.saida,
    required this.onTap,
    required this.onPagar,
    required this.onEditar,
    required this.onExcluir,
  });

  @override
  Widget build(BuildContext context) {
    final s = saida;
    final sc = statusColor(s.status);
    final catColor = categoriaColor(s.categoria);
    final podePagar = !s.quitado && !s.pagoEsteMes;

    return FinGlassCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
      borderColor: s.status == StatusPagamento.atrasado ? kFinAtrasado.withValues(alpha: 0.4) : null,
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: catColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(categoriaIcon(s.categoria), color: catColor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.descricao,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: finText(15, weight: FontWeight.w700)),
                    const SizedBox(height: 3),
                    Text(
                      '${s.categoria} · ${s.parcelado ? 'Parcelado' : s.recorrencia.descrever(s.frequencia)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: finText(11.5, color: kFinTextSec),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        FinStatusPill(label: s.status.label, color: sc, icon: statusIcon(s.status)),
                        if (s.inclusoCartao)
                          const FinStatusPill(label: 'Cartão', color: kFinVenceHoje, icon: Icons.credit_card_rounded),
                        if (s.valorVariavel)
                          FinStatusPill(
                            label: s.valorEstimado ? 'Estimado' : 'Variável',
                            color: Colors.white70,
                            icon: Icons.tune_rounded,
                          ),
                        if (s.temBoleto)
                          const FinStatusPill(label: 'Boleto', color: kFinPendente, icon: Icons.attach_file_rounded),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(brl(s.valorMensal), style: finText(16, weight: FontWeight.w800)),
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: 'Editar saída',
                        icon: const Icon(Icons.edit_outlined, size: 17, color: Colors.white54),
                        hoverColor: Colors.white12,
                        splashRadius: 16,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                        onPressed: onEditar,
                      ),
                      IconButton(
                        tooltip: 'Excluir saída',
                        icon: const Icon(Icons.delete_outline_rounded, size: 17, color: Colors.white38),
                        hoverColor: kFinAtrasado.withValues(alpha: 0.1),
                        splashRadius: 16,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                        onPressed: onExcluir,
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(vencimentoLabel(s).split(' · ').first,
                      style: finText(11, weight: FontWeight.w600, color: s.quitado ? kFinQuitado : sc)),
                  const SizedBox(height: 6),
                  if (podePagar)
                    SizedBox(
                      height: 30,
                      child: TextButton.icon(
                        onPressed: onPagar,
                        style: TextButton.styleFrom(
                          foregroundColor: kFinPrimary,
                          backgroundColor: kFinPrimary.withValues(alpha: 0.12),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: const Icon(Icons.check_rounded, size: 16),
                        label: Text('Pagar', style: finText(12, weight: FontWeight.w800, color: kFinPrimary)),
                      ),
                    ),
                ],
              ),
            ],
          ),
          if (s.parcelado && s.totalParcelas != null) ...[
            const SizedBox(height: 14),
            _ParcelasBar(saida: s),
          ],
        ],
      ),
    );
  }
}

class _ParcelasBar extends StatelessWidget {
  final Saida saida;
  const _ParcelasBar({required this.saida});

  @override
  Widget build(BuildContext context) {
    final s = saida;
    final pct = (s.parcelasPagasPct ?? 0) / 100;
    final cor = progressoColor(s.progresso ?? ProgressoParcelamento.emAndamento);
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: pct.clamp(0.0, 1.0),
            minHeight: 6,
            backgroundColor: Colors.white.withValues(alpha: 0.07),
            valueColor: AlwaysStoppedAnimation(cor),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Text('${s.parcelasPagas}/${s.totalParcelas} parcelas · ${(s.parcelasPagasPct ?? 0).toStringAsFixed(0)}%',
                style: finText(11, color: kFinTextSec)),
            const Spacer(),
            Text(s.quitado ? 'Quitado' : 'Restam ${brl(s.totalAPagar)}',
                style: finText(11, weight: FontWeight.w700, color: cor)),
          ],
        ),
      ],
    );
  }
}

// ── Estados vazios ───────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  final VoidCallback? onCreate;
  const _EmptyState({this.onCreate});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: kFinPrimary.withValues(alpha: 0.1),
              border: Border.all(color: kFinPrimary.withValues(alpha: 0.3)),
            ),
            child: const Icon(Icons.account_balance_wallet_rounded, size: 44, color: kFinPrimary),
          ),
          const SizedBox(height: 22),
          Text('Organize suas saídas', style: finText(20, weight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(
            'Lance suas contas e despesas enviando uma mensagem no Telegram ou conversando com o Tri ⚡.',
            textAlign: TextAlign.center,
            style: finText(13, color: kFinTextSec),
          ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.cloud_off_rounded, size: 48, color: kFinAtrasado),
          const SizedBox(height: 14),
          Text('Não foi possível carregar suas saídas', style: finText(16, weight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(message, textAlign: TextAlign.center, style: finText(12, color: kFinTextSec)),
          const SizedBox(height: 18),
          OutlinedButton(onPressed: onRetry, child: const Text('Tentar novamente')),
        ],
      ),
    );
  }
}
