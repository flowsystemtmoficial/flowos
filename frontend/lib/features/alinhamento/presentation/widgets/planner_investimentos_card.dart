import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/alinhamento_repository.dart';
import '../../data/zona_hub.dart';
import '../alinhamento_theme.dart';
import '../piramide_screen.dart' show brl, invalidarVida;
import '../services/planner_financeiro_pdf_service.dart';
import 'planner_investimento_dialog.dart';

String _ddmm(DateTime? d) {
  if (d == null) return '';
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
}

/// Card premium de Investimentos e Aportes do Mês.
/// Consolida patrimônio, alocação em metas, reserva de emergência e status de execução na corretora.
class PlannerInvestimentosCard extends ConsumerStatefulWidget {
  final PlannerFinanceiro planner;

  const PlannerInvestimentosCard({
    super.key,
    required this.planner,
  });

  @override
  ConsumerState<PlannerInvestimentosCard> createState() => _PlannerInvestimentosCardState();
}

class _PlannerInvestimentosCardState extends ConsumerState<PlannerInvestimentosCard> {
  String _filtro = 'todos'; // 'todos', 'investidos', 'pendentes', 'reserva'

  @override
  Widget build(BuildContext context) {
    final p = widget.planner;
    final inv = p.investimentos;

    // Orçamento mensal planejado para a categoria Investimentos
    double metaOrcamentoInvest = 0.0;
    for (final c in p.categorias) {
      if (c.nome.toLowerCase().contains('invest')) {
        metaOrcamentoInvest += c.orcamentoMensal;
      }
    }

    final totalMes = inv.totalMes > 0 ? inv.totalMes : metaOrcamentoInvest;
    final investido = inv.totalInvestidoNaConta;
    final aInvestir = totalMes > investido ? totalMes - investido : 0.0;
    final pctAtingido = totalMes > 0 ? ((investido / totalMes) * 100).clamp(0, 100).toInt() : 0;

    final investidosList = inv.itens.where((e) => e.investidoNaConta).toList();
    final pendentesList = inv.itens.where((e) => !e.investidoNaConta).toList();
    final reservaList = inv.itens.where((e) => e.subcategoria.toLowerCase().contains('reserva')).toList();

    List<InvestimentoItem> itensExibidos;
    switch (_filtro) {
      case 'investidos':
        itensExibidos = investidosList;
        break;
      case 'pendentes':
        itensExibidos = pendentesList;
        break;
      case 'reserva':
        itensExibidos = reservaList;
        break;
      default:
        itensExibidos = inv.itens;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kAlnBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header Principal ─────────────────────────────────────────────
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF8B5CF6), Color(0xFF6366F1)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF8B5CF6).withValues(alpha: 0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: const Icon(Icons.diamond_outlined, size: 20, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('💎 Investimentos e aportes do mês', style: alnText(15.5, weight: FontWeight.w800)),
                    const SizedBox(height: 1),
                    Text(
                      'Patrimônio, reserva de emergência e metas financeiras',
                      style: alnText(11.5, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
              // Botão Relatório de Investimentos
              IconButton(
                tooltip: 'Relatório de Investimentos (PDF)',
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 18, color: Color(0xFFC4B5FD)),
                splashRadius: 18,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                onPressed: () => PlannerFinanceiroPdfService.gerarRelatorioInvestimentos(context, ref),
              ),
              const SizedBox(width: 4),
              // Botão + Novo Aporte
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF8B5CF6),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: Text('Novo Aporte', style: alnText(12, weight: FontWeight.w700, color: Colors.white)),
                onPressed: () => showDialogInvestimento(context, ref),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // ── Painel de KPIs ───────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.02),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: kAlnBorder),
            ),
            child: Column(
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isSmall = constraints.maxWidth < 450;
                    if (isSmall) {
                      return Column(
                        children: [
                          _kpiItem(
                            label: 'Total Aportado',
                            valor: brl(investido),
                            corValor: const Color(0xFF8B5CF6),
                            subtexto: '$pctAtingido% da meta executado',
                            icone: Icons.verified_rounded,
                            corIcone: const Color(0xFF8B5CF6),
                          ),
                          const SizedBox(height: 10),
                          _kpiItem(
                            label: 'Falta Aportar',
                            valor: brl(aInvestir),
                            corValor: const Color(0xFF06B6D4),
                            subtexto: '${inv.itens.length} aporte(s) registrados',
                            icone: Icons.trending_up_rounded,
                            corIcone: const Color(0xFF06B6D4),
                          ),
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(
                          child: _kpiItem(
                            label: 'Planejado para Investir',
                            valor: brl(totalMes),
                            corValor: Colors.white,
                            subtexto: metaOrcamentoInvest > 0 ? 'Meta do orçamento' : 'Previsão de aportes',
                            icone: Icons.flag_rounded,
                            corIcone: Colors.white70,
                          ),
                        ),
                        Container(width: 1, height: 44, color: kAlnBorder, margin: const EdgeInsets.symmetric(horizontal: 10)),
                        Expanded(
                          child: _kpiItem(
                            label: 'Total Já Aportado',
                            valor: brl(investido),
                            corValor: const Color(0xFF8B5CF6),
                            subtexto: '$pctAtingido% liquidado em conta',
                            icone: Icons.verified_rounded,
                            corIcone: const Color(0xFF8B5CF6),
                          ),
                        ),
                        Container(width: 1, height: 44, color: kAlnBorder, margin: const EdgeInsets.symmetric(horizontal: 10)),
                        Expanded(
                          child: _kpiItem(
                            label: 'Falta Aportar',
                            valor: brl(aInvestir),
                            corValor: const Color(0xFF06B6D4),
                            subtexto: '${pendentesList.length} pendente(s)',
                            icone: Icons.schedule_rounded,
                            corIcone: const Color(0xFF06B6D4),
                          ),
                        ),
                      ],
                    );
                  },
                ),

                if (totalMes > 0) ...[
                  const SizedBox(height: 14),
                  // Barra de Progresso de Execução de Investimentos
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Execução patrimonial do mês',
                            style: alnText(11.5, color: kAlnTextSec, weight: FontWeight.w600),
                          ),
                          Text(
                            '$pctAtingido%',
                            style: alnText(
                              12,
                              color: pctAtingido >= 100 ? const Color(0xFF10B981) : const Color(0xFF8B5CF6),
                              weight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: (totalMes > 0 ? (investido / totalMes) : 0.0).clamp(0.0, 1.0),
                          minHeight: 7,
                          backgroundColor: kAlnBorder,
                          valueColor: AlwaysStoppedAnimation(
                            pctAtingido >= 100 ? const Color(0xFF10B981) : const Color(0xFF8B5CF6),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 14),

          // ── Filtros Chips ────────────────────────────────────────────────
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _filtroChip('todos', 'Todos (${inv.itens.length})'),
                const SizedBox(width: 6),
                _filtroChip('investidos', 'Investidos na Conta (${investidosList.length})', corAtiva: const Color(0xFF8B5CF6)),
                const SizedBox(width: 6),
                _filtroChip('pendentes', 'Pendentes (${pendentesList.length})', corAtiva: const Color(0xFF06B6D4)),
                if (reservaList.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  _filtroChip('reserva', 'Reserva de Emergência (${reservaList.length})', corAtiva: const Color(0xFF10B981)),
                ],
              ],
            ),
          ),

          const SizedBox(height: 14),

          // ── Lista de Itens de Investimento ───────────────────────────────
          if (itensExibidos.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.02),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: kAlnBorder),
              ),
              child: Column(
                children: [
                  const Icon(Icons.diamond_outlined, size: 28, color: Colors.white30),
                  const SizedBox(height: 8),
                  Text('Nenhum aporte encontrado para este filtro.', style: alnText(13, color: kAlnTextSec)),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF8B5CF6),
                      side: const BorderSide(color: Color(0xFF8B5CF6)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: Text('Registrar Aporte', style: alnText(12, weight: FontWeight.w700)),
                    onPressed: () => showDialogInvestimento(context, ref),
                  ),
                ],
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: itensExibidos.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final item = itensExibidos[index];
                return _ItemInvestimentoCard(item: item);
              },
            ),
        ],
      ),
    );
  }

  Widget _filtroChip(String chave, String label, {Color corAtiva = const Color(0xFF8B5CF6)}) {
    final ativo = _filtro == chave;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => setState(() => _filtro = chave),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: ativo ? corAtiva.withValues(alpha: 0.15) : Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: ativo ? corAtiva.withValues(alpha: 0.4) : Colors.white.withValues(alpha: 0.08),
          ),
        ),
        child: Text(
          label,
          style: alnText(
            11,
            weight: ativo ? FontWeight.w700 : FontWeight.w500,
            color: ativo ? corAtiva : kAlnTextSec,
          ),
        ),
      ),
    );
  }

  Widget _kpiItem({
    required String label,
    required String valor,
    required Color corValor,
    required String subtexto,
    required IconData icone,
    required Color corIcone,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icone, size: 12.5, color: corIcone),
            const SizedBox(width: 4),
            Text(label, style: alnText(11, color: kAlnTextSec, weight: FontWeight.w600)),
          ],
        ),
        const SizedBox(height: 3),
        Text(valor, style: alnText(16, weight: FontWeight.w900, color: corValor)),
        const SizedBox(height: 1),
        Text(subtexto, style: alnText(10.5, color: kAlnTextSec)),
      ],
    );
  }
}

class _ItemInvestimentoCard extends ConsumerWidget {
  final InvestimentoItem item;

  const _ItemInvestimentoCard({required this.item});

  Future<void> _alternarInvestido(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(alinhamentoRepositoryProvider).toggleInvestidoNaConta(item.id);
      ref.invalidate(plannerFinanceiroProvider);
      invalidarVida(ref);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
      }
    }
  }

  Future<void> _alternarSaiuDaConta(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(alinhamentoRepositoryProvider).toggleSaiuDaContaInvestimento(item.id);
      ref.invalidate(plannerFinanceiroProvider);
      invalidarVida(ref);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
      }
    }
  }

  Future<void> _excluir(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurfaceAlt,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Excluir aporte?', style: alnText(16, weight: FontWeight.w800)),
        content: Text('Deseja excluir o aporte "${item.descricao}"?', style: alnText(13, color: kAlnTextSec)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );

    if (ok != true || !context.mounted) return;

    try {
      await ref.read(alinhamentoRepositoryProvider).removerInvestimento(item.id);
      ref.invalidate(plannerFinanceiroProvider);
      invalidarVida(ref);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao excluir: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dtStr = _ddmm(item.data);
    final isReserva = item.subcategoria.toLowerCase().contains('reserva');
    final emoji = isReserva ? '🛡️' : (item.subcategoria.toLowerCase().contains('independ') ? '🚀' : '💎');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: item.investidoNaConta
            ? const Color(0xFF8B5CF6).withValues(alpha: 0.05)
            : Colors.white.withValues(alpha: 0.02),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: item.investidoNaConta
              ? const Color(0xFF8B5CF6).withValues(alpha: 0.25)
              : kAlnBorder,
        ),
      ),
      child: Row(
        children: [
          // Ícone / Emoji
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFF8B5CF6).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(emoji, style: const TextStyle(fontSize: 16)),
          ),
          const SizedBox(width: 10),

          // Descrição, Subcategoria, Instituição e Data
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  item.descricao,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: alnText(13, weight: FontWeight.w700),
                ),
                const SizedBox(height: 3),
                Wrap(
                  spacing: 6,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (dtStr.isNotEmpty)
                      Text(dtStr, style: alnText(11, color: kAlnTextSec, weight: FontWeight.w600)),
                    if (item.instituicao != null && item.instituicao!.isNotEmpty) ...[
                      Text('·', style: alnText(11, color: kAlnTextSec)),
                      Text(item.instituicao!, style: alnText(11, color: const Color(0xFFC4B5FD))),
                    ],
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(
                        color: const Color(0xFF8B5CF6).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        item.subcategoria,
                        style: alnText(9.5, color: const Color(0xFFC4B5FD), weight: FontWeight.w700),
                      ),
                    ),
                    if (item.formaPagamento.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          item.formaPagamento.toUpperCase(),
                          style: alnText(9, color: Colors.white70, weight: FontWeight.w600),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),

          // Valor e Toggles Rápidos (Investido & Saiu da Conta)
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                brl(item.valor),
                style: alnText(13, weight: FontWeight.w900, color: const Color(0xFF8B5CF6)),
              ),
              const SizedBox(height: 3),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Toggle Saiu da Conta
                  InkWell(
                    onTap: () => _alternarSaiuDaConta(context, ref),
                    borderRadius: BorderRadius.circular(4),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                      decoration: BoxDecoration(
                        color: item.saiuDaConta
                            ? const Color(0xFF06B6D4).withValues(alpha: 0.15)
                            : Colors.white.withValues(alpha: 0.04),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: item.saiuDaConta
                              ? const Color(0xFF06B6D4).withValues(alpha: 0.4)
                              : Colors.white12,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            item.saiuDaConta ? Icons.check_rounded : Icons.radio_button_unchecked_rounded,
                            size: 9,
                            color: item.saiuDaConta ? const Color(0xFF06B6D4) : Colors.white38,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            'Saiu',
                            style: alnText(9, color: item.saiuDaConta ? const Color(0xFF06B6D4) : Colors.white60, weight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),

                  // Toggle Investido na Conta
                  InkWell(
                    onTap: () => _alternarInvestido(context, ref),
                    borderRadius: BorderRadius.circular(4),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                      decoration: BoxDecoration(
                        color: item.investidoNaConta
                            ? const Color(0xFF8B5CF6).withValues(alpha: 0.15)
                            : Colors.white.withValues(alpha: 0.04),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: item.investidoNaConta
                              ? const Color(0xFF8B5CF6).withValues(alpha: 0.4)
                              : Colors.white12,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            item.investidoNaConta ? Icons.verified_rounded : Icons.schedule_rounded,
                            size: 9,
                            color: item.investidoNaConta ? const Color(0xFF8B5CF6) : Colors.white38,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            item.investidoNaConta ? 'Investido' : 'Pendente',
                            style: alnText(9, color: item.investidoNaConta ? const Color(0xFFC4B5FD) : Colors.white60, weight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(width: 6),

          // Botões de Ação
          IconButton(
            tooltip: 'Editar aporte',
            icon: const Icon(Icons.edit_outlined, size: 16, color: Colors.white70),
            splashRadius: 16,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
            onPressed: () => showDialogInvestimento(context, ref, investimento: item),
          ),
          IconButton(
            tooltip: 'Excluir aporte',
            icon: const Icon(Icons.delete_outline_rounded, size: 16, color: Color(0xFFEF4444)),
            splashRadius: 16,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
            onPressed: () => _excluir(context, ref),
          ),
        ],
      ),
    );
  }
}
