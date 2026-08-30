import 'package:flutter/material.dart';
import 'grill_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/widgets/flow_header.dart';
import 'providers/grill_caixa_provider.dart';

const _kBackground = Color(0xFF0B0C10);
const _kSurface = Color(0xFF1F2833);
const _kTextSec = Color(0xFFC5C6C7);

class GrillCaixaScreen extends ConsumerStatefulWidget {
  const GrillCaixaScreen({super.key});

  @override
  ConsumerState<GrillCaixaScreen> createState() => _GrillCaixaScreenState();
}

class _GrillCaixaScreenState extends ConsumerState<GrillCaixaScreen> {
  final _currencyFormat = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
  bool _isLoading = false;

  void _abrirCaixa() async {
    final nomeController = TextEditingController();
    final valorController = TextEditingController(text: '0.00');

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _kSurface,
        title: const Text('Abrir Caixa', style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nomeController,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                labelText: 'Quem está abrindo o caixa?',
                labelStyle: TextStyle(color: _kTextSec),
                enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: _kTextSec)),
                focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: grillPrimary(context))),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: valorController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                labelText: 'Fundo de Caixa (R\$)',
                labelStyle: TextStyle(color: _kTextSec),
                enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: _kTextSec)),
                focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: grillPrimary(context))),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar', style: TextStyle(color: _kTextSec)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: grillPrimary(context)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirmar', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (result == true && nomeController.text.isNotEmpty) {
      setState(() => _isLoading = true);
      try {
        final initialBalance = double.tryParse(valorController.text.replaceAll(',', '.')) ?? 0.0;
        await ref.read(grillCaixaProvider.notifier).abrirCaixa(nomeController.text, initialBalance);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Caixa aberto com sucesso!')));
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
        }
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    }
  }

  void _fecharCaixa(String caixaId) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _kSurface,
        title: const Text('Fechar Caixa', style: TextStyle(color: Colors.white)),
        content: const Text('Tem certeza que deseja fechar o caixa atual?', style: TextStyle(color: _kTextSec)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar', style: TextStyle(color: _kTextSec)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Fechar Caixa', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (result == true) {
      setState(() => _isLoading = true);
      try {
        await ref.read(grillCaixaProvider.notifier).fecharCaixa(caixaId);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Caixa fechado com sucesso!')));
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
        }
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _movimentoDialog({required bool isSangria, required String caixaId}) async {
    final valorCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _kSurface,
        title: Text(isSangria ? 'Sangria' : 'Suprimento', style: const TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: valorCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(labelText: 'Valor (R\$)', labelStyle: TextStyle(color: _kTextSec)),
            ),
            TextField(
              controller: descCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(labelText: 'Descrição', labelStyle: TextStyle(color: _kTextSec)),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirmar')),
        ],
      ),
    );
    if (ok != true) return;
    final amount = double.tryParse(valorCtrl.text.replaceAll(',', '.')) ?? 0;
    if (amount <= 0) return;
    try {
      if (isSangria) {
        await ref.read(grillCaixaProvider.notifier).sangria(amount, description: descCtrl.text);
      } else {
        await ref.read(grillCaixaProvider.notifier).suprimento(amount, description: descCtrl.text);
      }
      ref.invalidate(grillCaixaMovementsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${isSangria ? 'Sangria' : 'Suprimento'} registrado')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final caixaAsync = ref.watch(grillCaixaProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: FlowHeader(
        title: 'Controle de Caixa',
        icon: Icons.point_of_sale,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.go('/grillflow/gerenciar'),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: caixaAsync.when(
            data: (caixa) {
              if (caixa == null || caixa.status == 'fechado') {
                return _buildCaixaFechado();
              }
              return _buildCaixaAberto(caixa);
            },
            loading: () => Center(child: CircularProgressIndicator(color: grillPrimary(context))),
            error: (err, stack) => Center(child: Text('Erro: $err', style: const TextStyle(color: Colors.red))),
          ),
        ),
      ),
    );
  }

  Widget _buildCaixaFechado() {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: _kSurface.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock_outline, size: 80, color: _kTextSec),
            const SizedBox(height: 24),
            const Text(
              'O Caixa está Fechado',
              style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            const Text(
              'Abra o caixa para iniciar as operações de venda.',
              style: TextStyle(color: _kTextSec, fontSize: 16),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            _isLoading
                ? CircularProgressIndicator(color: grillPrimary(context))
                : ElevatedButton.icon(
                    onPressed: _abrirCaixa,
                    icon: const Icon(Icons.lock_open, color: Colors.white),
                    label: const Text('ABRIR CAIXA', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade600,
                      padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
          ],
        ),
      ),
    );
  }

  Widget _buildCaixaAberto(dynamic caixa) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Card Principal
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.green.shade800.withValues(alpha: 0.8), Colors.green.shade600.withValues(alpha: 0.5)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.green.shade400.withValues(alpha: 0.5)),
            boxShadow: [
              BoxShadow(
                color: Colors.green.withValues(alpha: 0.2),
                blurRadius: 20,
                spreadRadius: 2,
              )
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.check_circle, color: Colors.white, size: 28),
                      const SizedBox(width: 8),
                      const Text(
                        'CAIXA ABERTO',
                        style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold, letterSpacing: 1.2),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.black26,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'ID: ${caixa.id.substring(0, 8).toUpperCase()}',
                      style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 32),
              Row(
                children: [
                  Expanded(
                    child: _buildInfoItem(
                      'Aberto por',
                      caixa.openedBy ?? 'Desconhecido',
                      Icons.person_outline,
                    ),
                  ),
                  Expanded(
                    child: _buildInfoItem(
                      'Horário',
                      caixa.openedAt != null ? DateFormat('HH:mm - dd/MM/yyyy').format(caixa.openedAt) : '--',
                      Icons.access_time,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: _buildInfoItem(
                      'Fundo de Caixa',
                      _currencyFormat.format(caixa.initialBalance),
                      Icons.account_balance_wallet_outlined,
                    ),
                  ),
                  Expanded(
                    child: _buildInfoItem(
                      'Faturamento',
                      _currencyFormat.format(caixa.currentBalance - caixa.initialBalance),
                      Icons.trending_up,
                      highlight: true,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _movimentoDialog(isSangria: true, caixaId: caixa.id),
                icon: const Icon(Icons.arrow_upward, color: Colors.orange),
                label: const Text('Sangria', style: TextStyle(color: Colors.white)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _movimentoDialog(isSangria: false, caixaId: caixa.id),
                icon: const Icon(Icons.arrow_downward, color: Colors.green),
                label: const Text('Suprimento', style: TextStyle(color: Colors.white)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Consumer(
          builder: (context, ref, _) {
            final movAsync = ref.watch(grillCaixaMovementsProvider);
            return movAsync.when(
              data: (movs) => SizedBox(
                height: 180,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Movimentos do dia', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Expanded(
                      child: movs.isEmpty
                          ? const Center(child: Text('Nenhum movimento', style: TextStyle(color: _kTextSec)))
                          : ListView.builder(
                              itemCount: movs.length,
                              itemBuilder: (_, i) {
                                final m = movs[i];
                                final type = m['movementType'] ?? m['movement_type'] ?? '';
                                final amt = (m['amount'] as num?)?.toDouble() ?? 0;
                                return ListTile(
                                  dense: true,
                                  title: Text('$type', style: const TextStyle(color: Colors.white, fontSize: 13)),
                                  subtitle: Text(m['description']?.toString() ?? '', style: const TextStyle(color: _kTextSec, fontSize: 11)),
                                  trailing: Text(_currencyFormat.format(amt), style: TextStyle(color: grillPrimary(context))),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
              loading: () => const SizedBox.shrink(),
              error: (_, _) => const SizedBox.shrink(),
            );
          },
        ),
        
        const SizedBox(height: 12),
        
        // Botão de Fechar
        _isLoading
            ? Center(child: CircularProgressIndicator(color: grillPrimary(context)))
            : ElevatedButton.icon(
                onPressed: () => _fecharCaixa(caixa.id),
                icon: const Icon(Icons.lock, color: Colors.white),
                label: const Text('FECHAR CAIXA', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18, letterSpacing: 1.5)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.redAccent.shade700,
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 8,
                ),
              ),
      ],
    );
  }

  Widget _buildInfoItem(String label, String value, IconData icon, {bool highlight = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: highlight ? Colors.white24 : Colors.black12,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: highlight ? Colors.white : Colors.white70, size: 20),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(color: highlight ? Colors.white : Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                color: Colors.white,
                fontSize: highlight ? 18 : 15,
                fontWeight: highlight ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
