import 'package:flutter/material.dart';
import 'grill_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../core/grill_date_utils.dart';
import '../data/models/caixa_model.dart';
import '../../../core/widgets/flow_header.dart';
import 'providers/grill_caixa_provider.dart';
import 'widgets/grill_caixa_dialogs.dart';
import 'widgets/grill_page_scaffold.dart';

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

  Future<void> _abrirCaixa() async {
    setState(() => _isLoading = true);
    try {
      await handleGrillAbrirCaixa(
        context,
        ref,
        primary: grillPrimary(context),
        secondary: grillSecondary(context),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _fecharCaixa(String caixaId) async {
    setState(() => _isLoading = true);
    try {
      await handleGrillFecharCaixa(
        context,
        ref,
        caixaId,
        primary: grillPrimary(context),
        secondary: grillSecondary(context),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _movimentoDialog({required bool isSangria}) async {
    await handleGrillCaixaMovimento(
      context,
      ref,
      isSangria: isSangria,
      primary: grillPrimary(context),
      secondary: grillSecondary(context),
    );
  }

  @override
  Widget build(BuildContext context) {
    final caixaAsync = ref.watch(grillCaixaProvider);

    return GrillPageScaffold(
      appBar: FlowHeader(
        title: 'Controle de Caixa',
        icon: Icons.point_of_sale,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => grillPopOrHome(context),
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

  Widget _buildHistoricoSection() {
    final primary = grillPrimary(context);

    return Consumer(
      builder: (context, ref, _) {
        final histAsync = ref.watch(grillCaixaHistoryProvider);
        return histAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          ),
          error: (_, __) => const SizedBox.shrink(),
          data: (items) {
            if (items.isEmpty) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _kSurface.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white12),
                ),
                child: const Text(
                  'Nenhum caixa fechado registrado ainda.',
                  style: TextStyle(color: _kTextSec, fontSize: 13),
                ),
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.history_rounded, color: primary, size: 20),
                    const SizedBox(width: 8),
                    const Text(
                      'Últimos caixas',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ...items.map((item) => _historyTile(item, primary)),
              ],
            );
          },
        );
      },
    );
  }

  Widget _historyTile(CaixaModel item, Color primary) {
    final abertura = formatGrillDateTime(item.openedAt, pattern: 'dd/MM/yyyy HH:mm');
    final fechamento = formatGrillDateTime(item.closedAt, pattern: 'dd/MM/yyyy HH:mm');

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _kSurface.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  item.openedBy ?? 'Operador',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                _currencyFormat.format(item.vendasTurno),
                style: TextStyle(color: primary, fontWeight: FontWeight.bold, fontSize: 14),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text('Abertura: $abertura', style: const TextStyle(color: _kTextSec, fontSize: 12)),
          Text('Fechamento: $fechamento', style: const TextStyle(color: _kTextSec, fontSize: 12)),
          const SizedBox(height: 6),
          Row(
            children: [
              Text(
                'Fundo: ${_currencyFormat.format(item.initialBalance)}',
                style: const TextStyle(color: Colors.white54, fontSize: 11),
              ),
              const SizedBox(width: 12),
              Text(
                'Saldo final: ${_currencyFormat.format(item.currentBalance)}',
                style: const TextStyle(color: Colors.white54, fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCaixaFechado() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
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
                        label: const Text(
                          'ABRIR CAIXA',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green.shade600,
                          padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                      ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _buildHistoricoSection(),
        ],
      ),
    );
  }

  Widget _buildCaixaAberto(dynamic caixa) {
    return SingleChildScrollView(
      child: Column(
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.check_circle, color: Colors.white, size: 28),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'CAIXA ABERTO',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'ID: ${caixa.id.substring(0, 8).toUpperCase()}',
                          style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 32),
              LayoutBuilder(
                builder: (context, constraints) {
                  final stacked = constraints.maxWidth < 340;
                  final abertoPor = _buildInfoItem(
                    'Aberto por',
                    caixa.openedBy ?? 'Desconhecido',
                    Icons.person_outline,
                  );
                  final horario = _buildInfoItem(
                    'Horário',
                    formatGrillDateTime(caixa.openedAt),
                    Icons.access_time,
                  );
                  final fundo = _buildInfoItem(
                    'Fundo de Caixa',
                    _currencyFormat.format(caixa.initialBalance),
                    Icons.account_balance_wallet_outlined,
                  );
                  final faturamento = _buildInfoItem(
                    'Faturamento',
                    _currencyFormat.format(caixa.currentBalance - caixa.initialBalance),
                    Icons.trending_up,
                    highlight: true,
                  );

                  if (stacked) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        abertoPor,
                        const SizedBox(height: 16),
                        horario,
                        const SizedBox(height: 24),
                        fundo,
                        const SizedBox(height: 16),
                        faturamento,
                      ],
                    );
                  }

                  return Column(
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: abertoPor),
                          const SizedBox(width: 12),
                          Expanded(child: horario),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: fundo),
                          const SizedBox(width: 12),
                          Expanded(child: faturamento),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _movimentoDialog(isSangria: true),
                icon: const Icon(Icons.arrow_upward, color: Colors.orange),
                label: const Text('Sangria', style: TextStyle(color: Colors.white)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _movimentoDialog(isSangria: false),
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
        
        const SizedBox(height: 24),
        _buildHistoricoSection(),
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
    ),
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
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(color: highlight ? Colors.white : Colors.white70, fontSize: 13),
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: highlight ? 18 : 15,
                  fontWeight: highlight ? FontWeight.w800 : FontWeight.w600,
                ),
                overflow: TextOverflow.ellipsis,
                maxLines: 2,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
