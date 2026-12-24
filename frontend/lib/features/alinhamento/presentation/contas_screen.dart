import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/alinhamento_repository.dart';
import '../data/zona_hub.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'piramide_screen.dart' show brl;
import 'widgets/planner_conta_dialog.dart';
import 'widgets/planner_contas_card.dart';
import 'widgets/planner_mes_seletor_barra.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _kCntRoxo = Color(0xFF8B5CF6);
const _kCntMenta = Color(0xFF10B981);

/// Tela dedicada de Contas Bancárias e Carteira (Dinheiro Físico) dentro do Financeiro.
class ContasScreen extends ConsumerWidget {
  const ContasScreen({super.key});

  ContaBancariaItem? _encontrarCarteira(PlannerFinanceiro p) {
    for (final c in p.contas.itens) {
      if ((c.tipoConta ?? '').toLowerCase() == 'carteira' ||
          c.nome.toLowerCase().contains('carteira') ||
          c.nome.toLowerCase().contains('dinheiro')) {
        return c;
      }
    }
    return null;
  }

  Future<void> _abrirCarteiraFisica(BuildContext context, WidgetRef ref, ContaBancariaItem? carteira) async {
    final saldoAtual = carteira?.saldoDaConta ?? 0.0;
    final ctrl = TextEditingController(
      text: saldoAtual > 0 ? saldoAtual.toStringAsFixed(2).replaceAll('.', ',') : '',
    );
    bool salvando = false;

    final salvo = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          void ajustarDelta(double delta) {
            final cur = double.tryParse(ctrl.text.trim().replaceAll(',', '.')) ?? saldoAtual;
            final novo = (cur + delta).clamp(0.0, 99999999.0);
            setModalState(() {
              ctrl.text = novo.toStringAsFixed(2).replaceAll('.', ',');
            });
          }

          return AlertDialog(
            backgroundColor: kAlnSurfaceAlt,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: _kCntMenta.withValues(alpha: 0.4)),
            ),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _kCntMenta.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _kCntMenta.withValues(alpha: 0.35)),
                  ),
                  child: const Icon(Icons.payments_rounded, color: _kCntMenta, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Carteira · Dinheiro Físico', style: alnText(16, weight: FontWeight.w800)),
                      Text('Informe quanto você tem em espécie', style: alnText(11.5, color: kAlnTextSec)),
                    ],
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 380,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Ajuste rápido de cédulas/moedas', style: alnText(11.5, color: kAlnTextSec)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final d in [-50.0, -20.0, -10.0, 10.0, 20.0, 50.0, 100.0])
                        ActionChip(
                          label: Text('${d > 0 ? '+' : ''}R\$ ${d.toStringAsFixed(0)}'),
                          backgroundColor: kAlnSurface,
                          side: BorderSide(
                            color: (d > 0 ? _kCntMenta : Colors.redAccent).withValues(alpha: 0.4),
                          ),
                          labelStyle: alnText(
                            11.5,
                            weight: FontWeight.w700,
                            color: d > 0 ? _kCntMenta : Colors.redAccent,
                          ),
                          onPressed: salvando ? null : () => ajustarDelta(d),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: ctrl,
                    autofocus: true,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: alnText(20, weight: FontWeight.w900, color: _kCntMenta),
                    decoration: InputDecoration(
                      labelText: 'Valor na Carteira (R\$)',
                      hintText: '0,00',
                      prefixIcon: const Icon(Icons.account_balance_wallet_rounded, color: _kCntMenta),
                      filled: true,
                      fillColor: kAlnSurface,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: salvando ? null : () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _kCntMenta,
                  foregroundColor: const Color(0xFF041812),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                ),
                onPressed: salvando
                    ? null
                    : () async {
                        final valor = double.tryParse(ctrl.text.trim().replaceAll(',', '.')) ?? 0.0;
                        setModalState(() => salvando = true);
                        try {
                          await ref.read(alinhamentoRepositoryProvider).saveConta({
                            if (carteira != null) 'id': carteira.id,
                            'nome': carteira?.nome ?? 'Carteira (Dinheiro Físico)',
                            'ativa': true,
                            'saldoAtual': valor,
                            'creditoDisponivel': carteira?.creditoDisponivel ?? 0.0,
                            'investidoNaConta': carteira?.investidoNaConta ?? 0.0,
                            'tipoConta': 'carteira',
                            'cor': '#10B981',
                            'icone': 'account_balance_wallet',
                            'instituicao': 'Dinheiro Físico',
                          });
                          ref.invalidate(plannerFinanceiroProvider);
                          if (ctx.mounted) Navigator.pop(ctx, true);
                        } catch (e) {
                          setModalState(() => salvando = false);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Erro ao salvar carteira: $e'), backgroundColor: Colors.redAccent),
                            );
                          }
                        }
                      },
                icon: salvando
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.check_rounded, size: 18),
                label: Text(salvando ? 'Salvando...' : 'Atualizar Carteira', style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
            ],
          );
        },
      ),
    );

    ctrl.dispose();

    if (salvo == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('💵 Saldo da carteira física atualizado!'),
          backgroundColor: _kCntMenta,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncPlanner = ref.watch(plannerFinanceiroProvider);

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
                color: _kCntRoxo.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _kCntRoxo.withValues(alpha: 0.35)),
              ),
              child: const Icon(Icons.credit_card_rounded, color: _kCntRoxo, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Contas & Carteira',
                style: alnText(18, weight: FontWeight.w800),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _kCntRoxo,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                await PlannerContaDialog.show(context);
                ref.invalidate(plannerFinanceiroProvider);
              },
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Nova Conta', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ),
      body: asyncPlanner.when(
        loading: () => const Center(child: CircularProgressIndicator(color: _kCntRoxo)),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(plannerFinanceiroProvider)),
        data: (p) {
          final carteira = _encontrarCarteira(p);
          return RefreshIndicator(
            color: _kCntRoxo,
            onRefresh: () async => ref.invalidate(plannerFinanceiroProvider),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 96),
              children: [
                const PlannerMesSeletorBarra(),
                const SizedBox(height: 16),
                _CarteiraFisicaCard(
                  carteira: carteira,
                  onAtualizar: () => _abrirCarteiraFisica(context, ref, carteira),
                ),
                const SizedBox(height: 16),
                PlannerContasCard(planner: p),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _CarteiraFisicaCard extends StatelessWidget {
  final ContaBancariaItem? carteira;
  final VoidCallback onAtualizar;

  const _CarteiraFisicaCard({
    required this.carteira,
    required this.onAtualizar,
  });

  @override
  Widget build(BuildContext context) {
    final saldo = carteira?.saldoDaConta ?? 0.0;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            _kCntMenta.withValues(alpha: 0.16),
            kAlnSurface,
          ],
        ),
        border: Border.all(color: _kCntMenta.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _kCntMenta.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.payments_rounded, color: _kCntMenta, size: 26),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Carteira (Dinheiro Físico)', style: alnText(13, weight: FontWeight.w700, color: _kCntMenta)),
                const SizedBox(height: 2),
                Text(brl(saldo), style: alnText(24, weight: FontWeight.w900)),
                Text(
                  carteira == null
                      ? 'Toque para informar quanto você tem em dinheiro vivo'
                      : 'Saldo físico somado ao total de suas contas',
                  style: alnText(11.5, color: kAlnTextSec),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: _kCntMenta,
              foregroundColor: const Color(0xFF041812),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            ),
            onPressed: onAtualizar,
            icon: const Icon(Icons.edit_rounded, size: 17),
            label: Text(carteira == null ? 'Informar Valor' : 'Atualizar', style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }
}
