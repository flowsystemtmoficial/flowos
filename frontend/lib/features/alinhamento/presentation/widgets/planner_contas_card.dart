import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/alinhamento_repository.dart';
import '../../data/zona_hub.dart';
import '../piramide_screen.dart' show brl, invalidarVida;
import 'planner_conta_dialog.dart';

/// Card executivo de Contas Bancárias (Notion DB).
/// Exibe as 9 propriedades Notion:
/// 1. Nome
/// 2. Ativa?
/// 3. Crédito Disponível
/// 4. Entrada
/// 5. Info Conta
/// 6. Investido na Conta
/// 7. Investimento
/// 8. Saldo da Conta
/// 9. Saídas
class PlannerContasCard extends ConsumerStatefulWidget {
  final PlannerFinanceiro planner;

  const PlannerContasCard({
    super.key,
    required this.planner,
  });

  @override
  ConsumerState<PlannerContasCard> createState() => _PlannerContasCardState();
}

class _PlannerContasCardState extends ConsumerState<PlannerContasCard> {
  String _filtroStatus = 'ativas'; // 'todas', 'ativas', 'inativas'

  Color _corDeHex(String hex) {
    try {
      final h = hex.replaceAll('#', '');
      return Color(int.parse('FF$h', radix: 16));
    } catch (_) {
      return const Color(0xFF8B5CF6);
    }
  }

  IconData _iconeParaData(String icone) {
    switch (icone) {
      case 'credit_card':
        return Icons.credit_card;
      case 'savings':
        return Icons.savings;
      case 'trending_up':
        return Icons.trending_up;
      case 'account_balance_wallet':
        return Icons.account_balance_wallet;
      case 'payments':
        return Icons.payments;
      case 'currency_exchange':
        return Icons.currency_exchange;
      case 'account_balance':
      default:
        return Icons.account_balance;
    }
  }

  Future<void> _dialogAjustarSaldo(ContaBancariaItem conta) async {
    final ctrl = TextEditingController(text: conta.saldoDaConta.toStringAsFixed(2));
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1B1E2B),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF8B5CF6).withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.account_balance_wallet, color: Color(0xFF8B5CF6), size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Ajustar Saldo: ${conta.nome}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Informe o saldo atual disponível nesta conta bancária:',
              style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.7)),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: ctrl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
              style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
              decoration: InputDecoration(
                prefixText: 'R\$ ',
                prefixStyle: const TextStyle(color: Color(0xFF8B5CF6), fontWeight: FontWeight.bold),
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.05),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFF8B5CF6)),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Cancelar', style: TextStyle(color: Colors.white.withValues(alpha: 0.6))),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF8B5CF6),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              var limpo = ctrl.text.replaceAll('R\$', '').replaceAll(' ', '').trim();
              if (limpo.contains(',')) {
                limpo = limpo.replaceAll('.', '').replaceAll(',', '.');
              }
              final val = double.tryParse(limpo) ?? 0.0;
              Navigator.of(ctx).pop();
              await ref.read(alinhamentoRepositoryProvider).ajustarSaldoConta(conta.id, val);
              ref.invalidate(plannerFinanceiroProvider);
              invalidarVida(ref);
            },
            child: const Text('Confirmar Saldo', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _excluirConta(ContaBancariaItem conta) async {
    final conf = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1F1F23),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Excluir Conta Bancária?', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        content: Text(
          'Deseja realmente remover a conta "${conta.nome}"? Os lançamentos associados permanecerão no histórico.',
          style: TextStyle(color: Colors.white.withValues(alpha: 0.7)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );

    if (conf == true) {
      try {
        await ref.read(alinhamentoRepositoryProvider).deleteConta(conta.id);
      } catch (_) {
        // Ignora caso a conta já tenha sido removida em outra requisição
      }
      ref.invalidate(plannerFinanceiroProvider);
      invalidarVida(ref);
    }
  }

  @override
  Widget build(BuildContext context) {
    final contasResumo = widget.planner.contas;
    final isDesktop = MediaQuery.of(context).size.width >= 900;

    var listaFiltrada = contasResumo.itens;
    if (_filtroStatus == 'ativas') {
      listaFiltrada = listaFiltrada.where((x) => x.ativa).toList();
    } else if (_filtroStatus == 'inativas') {
      listaFiltrada = listaFiltrada.where((x) => !x.ativa).toList();
    }

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF14161F),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.25)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header do Card ──
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF8B5CF6).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.3)),
                ),
                child: const Icon(Icons.account_balance_rounded, color: Color(0xFF8B5CF6), size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Contas Bancárias',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFF8B5CF6).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'NOTION DB',
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFFC084FC)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Saldos, limite de crédito disponível, entradas, saídas e investimentos por conta',
                      style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.6)),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF8B5CF6),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => PlannerContaDialog.show(context),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Nova Conta', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // ── Métricas Executivas (KPIs) ──
          LayoutBuilder(
            builder: (ctx, constraints) {
              final w = constraints.maxWidth;
              final colunas = w > 800 ? 4 : (w > 480 ? 2 : 1);
              final larguraItem = (w - (colunas - 1) * 12) / colunas;

              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  _kpiCard(
                    largura: larguraItem,
                    titulo: 'Saldo Total em Contas',
                    valor: brl(contasResumo.totalSaldo),
                    subtitulo: '${contasResumo.totalAtivas} contas ativas',
                    icone: Icons.account_balance,
                    cor: const Color(0xFF10B981),
                  ),
                  _kpiCard(
                    largura: larguraItem,
                    titulo: 'Crédito Disponível Total',
                    valor: brl(contasResumo.totalCreditoDisponivel),
                    subtitulo: 'Limite total liberado',
                    icone: Icons.credit_card,
                    cor: const Color(0xFF38BDF8),
                  ),
                  _kpiCard(
                    largura: larguraItem,
                    titulo: 'Total Investido em Contas',
                    valor: brl(contasResumo.totalInvestido),
                    subtitulo: 'Reserva e aplicações',
                    icone: Icons.trending_up,
                    cor: const Color(0xFFFACC15),
                  ),
                  _kpiCard(
                    largura: larguraItem,
                    titulo: 'Patrimônio Líquido Total',
                    valor: brl(contasResumo.totalPatrimonioLiquido),
                    subtitulo: 'Saldo + Investimentos',
                    icone: Icons.shield,
                    cor: const Color(0xFFA855F7),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 20),

          // ── Filtros de Contas ──
          Row(
            children: [
              _filtroBotao('ativas', 'Ativas (${contasResumo.totalAtivas})'),
              const SizedBox(width: 8),
              _filtroBotao('todas', 'Todas (${contasResumo.totalContas})'),
              const SizedBox(width: 8),
              _filtroBotao('inativas', 'Inativas (${contasResumo.totalContas - contasResumo.totalAtivas})'),
              const Spacer(),
              if (contasResumo.totalEntradas > 0 || contasResumo.totalSaidas > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.arrow_upward, size: 14, color: Color(0xFF10B981)),
                      Text(' Entradas: ${brl(contasResumo.totalEntradas)}', style: const TextStyle(fontSize: 11, color: Colors.white70)),
                      const SizedBox(width: 10),
                      const Icon(Icons.arrow_downward, size: 14, color: Color(0xFFEF4444)),
                      Text(' Saídas: ${brl(contasResumo.totalSaidas)}', style: const TextStyle(fontSize: 11, color: Colors.white70)),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),

          // ── Lista de Contas Bancárias ──
          if (listaFiltrada.isEmpty)
            Container(
              padding: const EdgeInsets.all(32),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.02),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
              ),
              child: Column(
                children: [
                  Icon(Icons.account_balance_outlined, size: 48, color: Colors.white.withValues(alpha: 0.2)),
                  const SizedBox(height: 12),
                  Text(
                    'Nenhuma conta bancária encontrada',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white.withValues(alpha: 0.7)),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Cadastre seus bancos (Nubank, Inter, Itaú, XP) para controlar saldos e limites de forma unificada.',
                    style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.4)),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF8B5CF6),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => PlannerContaDialog.show(context),
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Cadastrar Primeira Conta'),
                  ),
                ],
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: listaFiltrada.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (ctx, i) {
                final conta = listaFiltrada[i];
                return _itemContaCard(conta, isDesktop);
              },
            ),
        ],
      ),
    );
  }

  Widget _kpiCard({
    required double largura,
    required String titulo,
    required String valor,
    required String subtitulo,
    required IconData icone,
    required Color cor,
  }) {
    return Container(
      width: largura,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1E2B),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cor.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: cor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icone, color: cor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: TextStyle(fontSize: 11, color: Colors.white.withValues(alpha: 0.6), fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 2),
                Text(
                  valor,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                ),
                Text(
                  subtitulo,
                  style: TextStyle(fontSize: 10, color: cor.withValues(alpha: 0.8)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _filtroBotao(String chave, String label) {
    final sel = _filtroStatus == chave;
    return InkWell(
      onTap: () => setState(() => _filtroStatus = chave),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: sel ? const Color(0xFF8B5CF6) : Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: sel ? const Color(0xFF8B5CF6) : Colors.white.withValues(alpha: 0.1),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: sel ? FontWeight.bold : FontWeight.normal,
            color: sel ? Colors.white : Colors.white70,
          ),
        ),
      ),
    );
  }

  Widget _itemContaCard(ContaBancariaItem conta, bool isDesktop) {
    final cor = _corDeHex(conta.cor);
    final icone = _iconeParaData(conta.icone);

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1B1E2B),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: conta.ativa ? cor.withValues(alpha: 0.3) : Colors.white.withValues(alpha: 0.06)),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Linha Superior: Nome, Checkbox Ativa, Ações ──
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: cor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: cor.withValues(alpha: 0.4)),
                ),
                child: Icon(icone, color: cor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            conta.nome,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (conta.tipoConta != null && conta.tipoConta!.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              conta.tipoConta!.toUpperCase(),
                              style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.white.withValues(alpha: 0.6)),
                            ),
                          ),
                      ],
                    ),
                    if (conta.instituicao != null && conta.instituicao!.isNotEmpty)
                      Text(
                        conta.instituicao!,
                        style: TextStyle(fontSize: 11, color: Colors.white.withValues(alpha: 0.5)),
                      ),
                  ],
                ),
              ),

              // Checkbox / Tag "Ativa?"
              InkWell(
                onTap: () async {
                  await ref.read(alinhamentoRepositoryProvider).toggleContaAtiva(conta.id);
                  invalidarVida(ref);
                },
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: conta.ativa
                        ? const Color(0xFF10B981).withValues(alpha: 0.15)
                        : Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: conta.ativa
                          ? const Color(0xFF10B981).withValues(alpha: 0.35)
                          : Colors.white.withValues(alpha: 0.1),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        conta.ativa ? Icons.check_box : Icons.check_box_outline_blank,
                        size: 16,
                        color: conta.ativa ? const Color(0xFF10B981) : Colors.white54,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        conta.ativa ? 'Ativa' : 'Inativa',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: conta.ativa ? const Color(0xFF10B981) : Colors.white54,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // Ações rápidas (Ajustar Saldo, Editar, Excluir)
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, color: Colors.white54, size: 20),
                color: const Color(0xFF242838),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                onSelected: (val) {
                  if (val == 'ajustar') {
                    _dialogAjustarSaldo(conta);
                  } else if (val == 'editar') {
                    PlannerContaDialog.show(context, item: conta);
                  } else if (val == 'excluir') {
                    _excluirConta(conta);
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'ajustar',
                    child: Row(
                      children: [
                        Icon(Icons.tune, size: 16, color: Color(0xFF8B5CF6)),
                        SizedBox(width: 10),
                        Text('Ajustar Saldo', style: TextStyle(color: Colors.white)),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'editar',
                    child: Row(
                      children: [
                        Icon(Icons.edit_outlined, size: 16, color: Colors.white70),
                        SizedBox(width: 10),
                        Text('Editar Dados', style: TextStyle(color: Colors.white)),
                      ],
                    ),
                  ),
                  const PopupMenuDivider(),
                  const PopupMenuItem(
                    value: 'excluir',
                    child: Row(
                      children: [
                        Icon(Icons.delete_outline, size: 16, color: Color(0xFFEF4444)),
                        SizedBox(width: 10),
                        Text('Excluir Conta', style: TextStyle(color: Color(0xFFEF4444))),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),

          // ── Pílula "Info Conta" (Notion DB Formula) ──
          if (conta.infoConta.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.03),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, size: 15, color: cor),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      conta.infoConta,
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.white.withValues(alpha: 0.8),
                        fontWeight: FontWeight.w500,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),

          // ── Grade com as 6 Propriedades Numéricas Notion ──
          LayoutBuilder(
            builder: (ctx, constraints) {
              final w = constraints.maxWidth;
              final colunas = w > 650 ? 6 : (w > 380 ? 3 : 2);
              final larguraCol = (w - (colunas - 1) * 8) / colunas;

              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  // Saldo da Conta
                  _propriedadeBloco(
                    largura: larguraCol,
                    rotulo: '💵 Saldo da Conta',
                    valor: brl(conta.saldoDaConta),
                    corValor: conta.saldoDaConta >= 0 ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                    onTap: () => _dialogAjustarSaldo(conta),
                    destaque: true,
                  ),

                  // Crédito Disponível
                  _propriedadeBloco(
                    largura: larguraCol,
                    rotulo: '💳 Crédito Disp.',
                    valor: brl(conta.creditoDisponivel),
                    corValor: const Color(0xFF38BDF8),
                  ),

                  // Entrada do Mês
                  _propriedadeBloco(
                    largura: larguraCol,
                    rotulo: '➕ Entrada (Mês)',
                    valor: brl(conta.entrada),
                    corValor: const Color(0xFF34D399),
                  ),

                  // Saídas do Mês
                  _propriedadeBloco(
                    largura: larguraCol,
                    rotulo: '⛔ Saídas (Mês)',
                    valor: brl(conta.saidas),
                    corValor: const Color(0xFFF87171),
                  ),

                  // Investimento do Mês
                  _propriedadeBloco(
                    largura: larguraCol,
                    rotulo: '🔒 Investimento',
                    valor: brl(conta.investimento),
                    corValor: const Color(0xFFFACC15),
                  ),

                  // Investido na Conta
                  _propriedadeBloco(
                    largura: larguraCol,
                    rotulo: '💵 Investido Conta',
                    valor: brl(conta.investidoNaConta),
                    corValor: const Color(0xFFA78BFA),
                  ),
                ],
              );
            },
          ),

          // Observações (se houver)
          if (conta.observacoes != null && conta.observacoes!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Obs: ${conta.observacoes}',
              style: TextStyle(fontSize: 11, color: Colors.white.withValues(alpha: 0.45), fontStyle: FontStyle.italic),
            ),
          ],
        ],
      ),
    );
  }

  Widget _propriedadeBloco({
    required double largura,
    required String rotulo,
    required String valor,
    required Color corValor,
    VoidCallback? onTap,
    bool destaque = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: largura,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: destaque ? corValor.withValues(alpha: 0.08) : Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: destaque ? corValor.withValues(alpha: 0.25) : Colors.white.withValues(alpha: 0.06),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    rotulo,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withValues(alpha: 0.6),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (onTap != null)
                  Icon(Icons.edit, size: 10, color: corValor.withValues(alpha: 0.7)),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              valor,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: corValor,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
