import 'dart:ui';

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
import 'widgets/grill_counter_sale_panel.dart';
import 'widgets/grill_page_scaffold.dart';

enum GrillCaixaTab { vendas, turno }

GrillCaixaTab grillCaixaTabFromQuery(String? value) {
  if (value == 'turno') return GrillCaixaTab.turno;
  return GrillCaixaTab.vendas;
}

class GrillCaixaScreen extends ConsumerStatefulWidget {
  final GrillCaixaTab initialTab;

  const GrillCaixaScreen({super.key, this.initialTab = GrillCaixaTab.vendas});

  @override
  ConsumerState<GrillCaixaScreen> createState() => _GrillCaixaScreenState();
}

class _GrillCaixaScreenState extends ConsumerState<GrillCaixaScreen> with SingleTickerProviderStateMixin {
  final _currencyFormat = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
  bool _isLoading = false;
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTab == GrillCaixaTab.turno ? 1 : 0,
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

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
    final primary = grillPrimary(context);
    final secondary = grillSecondary(context);

    return GrillPageScaffold(
      appBar: FlowHeader(
        title: 'Caixa & Balcão',
        icon: Icons.point_of_sale,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => grillPopOrHome(context),
        ),
      ),
      body: SafeArea(
        child: caixaAsync.when(
          skipLoadingOnReload: true,
          skipLoadingOnRefresh: true,
          data: (caixa) {
            final isOpen = caixa != null && caixa.status == 'aberto';
            if (!isOpen) {
              return Padding(padding: const EdgeInsets.all(20), child: _buildCaixaFechado(primary, secondary));
            }

            return Column(
              children: [
                _LiveTurnoStrip(
                  caixa: caixa,
                  primary: primary,
                  secondary: secondary,
                  currency: _currencyFormat,
                  onTapTurno: () => _tabController.animateTo(1),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: _PillTabBar(
                    controller: _tabController,
                    primary: primary,
                    secondary: secondary,
                    tabs: const [
                      _PillTabData(icon: Icons.storefront_rounded, label: 'Vendas'),
                      _PillTabData(icon: Icons.account_balance_wallet_rounded, label: 'Turno'),
                    ],
                  ),
                ),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      const GrillCounterSalePanel(),
                      SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                        child: _buildTurnoPanel(caixa, primary, secondary),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
          loading: () => Center(child: CircularProgressIndicator(color: primary)),
          error: (err, _) => Center(child: Text('Erro: $err', style: const TextStyle(color: Colors.white70))),
        ),
      ),
    );
  }

  Widget _buildCaixaFechado(Color primary, Color secondary) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _GlassCard(
            padding: const EdgeInsets.all(28),
            child: Column(
              children: [
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(colors: [primary.withValues(alpha: 0.35), secondary.withValues(alpha: 0.15)]),
                    boxShadow: [BoxShadow(color: primary.withValues(alpha: 0.25), blurRadius: 32, spreadRadius: 4)],
                  ),
                  child: Icon(Icons.lock_rounded, size: 44, color: primary.withValues(alpha: 0.9)),
                ),
                const SizedBox(height: 24),
                ShaderMask(
                  shaderCallback: (bounds) => LinearGradient(colors: [primary, secondary]).createShader(bounds),
                  blendMode: BlendMode.srcIn,
                  child: const Text(
                    'Turno fechado',
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: Colors.white),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Abra o caixa para liberar vendas no balcão, mesas, comandas e delivery.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.55), fontSize: 15, height: 1.45),
                ),
                const SizedBox(height: 28),
                _FlowStepRow(primary: primary, secondary: secondary),
                const SizedBox(height: 28),
                _isLoading
                    ? CircularProgressIndicator(color: primary)
                    : DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: [primary, secondary]),
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: [BoxShadow(color: primary.withValues(alpha: 0.4), blurRadius: 20, offset: const Offset(0, 8))],
                        ),
                        child: ElevatedButton.icon(
                          onPressed: _abrirCaixa,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 32),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                          ),
                          icon: const Icon(Icons.lock_open_rounded, color: Colors.white),
                          label: const Text(
                            'Abrir turno de caixa',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                        ),
                      ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _buildHistoricoSection(primary),
        ],
      ),
    );
  }

  Widget _buildTurnoPanel(CaixaModel caixa, Color primary, Color secondary) {
    final vendas = caixa.vendasTurno;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [primary.withValues(alpha: 0.35), secondary.withValues(alpha: 0.12), const Color(0xFF09090B)],
            ),
            border: Border.all(color: primary.withValues(alpha: 0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _PulseDot(color: const Color(0xFF10B981)),
                  const SizedBox(width: 8),
                  Text(
                    'TURNO ATIVO',
                    style: TextStyle(color: primary, fontWeight: FontWeight.w800, letterSpacing: 1.6, fontSize: 11),
                  ),
                  const Spacer(),
                  Text(
                    formatGrillDateTime(caixa.openedAt),
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.45), fontSize: 11),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                _currencyFormat.format(vendas),
                style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w900, letterSpacing: -1),
              ),
              const Text('Vendas do turno', style: TextStyle(color: Colors.white54, fontSize: 13)),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(child: _MetricChip(label: 'Saldo', value: _currencyFormat.format(caixa.currentBalance), icon: Icons.savings_outlined, color: primary)),
                  const SizedBox(width: 10),
                  Expanded(child: _MetricChip(label: 'Fundo', value: _currencyFormat.format(caixa.initialBalance), icon: Icons.account_balance_wallet_outlined, color: secondary)),
                ],
              ),
              const SizedBox(height: 10),
              _MetricChip(
                label: 'Operador',
                value: caixa.openedBy ?? '—',
                icon: Icons.person_outline_rounded,
                color: Colors.white70,
                fullWidth: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: _ActionChip(icon: Icons.north_east_rounded, label: 'Sangria', color: Colors.orangeAccent, onTap: () => _movimentoDialog(isSangria: true))),
            const SizedBox(width: 10),
            Expanded(child: _ActionChip(icon: Icons.south_west_rounded, label: 'Suprimento', color: const Color(0xFF10B981), onTap: () => _movimentoDialog(isSangria: false))),
          ],
        ),
        const SizedBox(height: 20),
        _buildMovimentos(primary),
        const SizedBox(height: 24),
        _buildHistoricoSection(primary),
        const SizedBox(height: 16),
        _isLoading
            ? Center(child: CircularProgressIndicator(color: primary))
            : OutlinedButton.icon(
                onPressed: () => _fecharCaixa(caixa.id),
                icon: const Icon(Icons.lock_outline, color: Colors.redAccent),
                label: const Text('Encerrar turno', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  side: BorderSide(color: Colors.redAccent.withValues(alpha: 0.5)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
              ),
      ],
    );
  }

  Widget _buildMovimentos(Color primary) {
    return Consumer(
      builder: (context, ref, _) {
        final movAsync = ref.watch(grillCaixaMovementsProvider);
        return _GlassCard(
          padding: const EdgeInsets.all(16),
          child: movAsync.when(
            loading: () => const SizedBox(height: 80, child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
            error: (_, __) => const SizedBox.shrink(),
            data: (movs) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Movimentos', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                  const SizedBox(height: 12),
                  if (movs.isEmpty)
                    Text('Nenhum movimento registrado hoje.', style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 13))
                  else
                    ...movs.take(8).map((m) {
                      final type = (m['movementType'] ?? m['movement_type'] ?? '').toString();
                      final amt = double.tryParse((m['amount'] ?? '0').toString()) ?? 0;
                      final isOut = type.toLowerCase().contains('sangria');
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: (isOut ? Colors.orangeAccent : const Color(0xFF10B981)).withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                isOut ? Icons.north_east : Icons.south_west,
                                color: isOut ? Colors.orangeAccent : const Color(0xFF10B981),
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(type, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                                  if (m['description'] != null && m['description'].toString().isNotEmpty)
                                    Text('${m['description']}', style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 11)),
                                ],
                              ),
                            ),
                            Text(
                              _currencyFormat.format(amt),
                              style: TextStyle(color: primary, fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildHistoricoSection(Color primary) {
    return Consumer(
      builder: (context, ref, _) {
        final histAsync = ref.watch(grillCaixaHistoryProvider);
        return histAsync.when(
          loading: () => const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
          error: (_, __) => const SizedBox.shrink(),
          data: (items) {
            if (items.isEmpty) return const SizedBox.shrink();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.history_rounded, color: primary, size: 18),
                    const SizedBox(width: 8),
                    const Text('Histórico', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                  ],
                ),
                const SizedBox(height: 12),
                ...items.take(5).map((item) => _historyTile(item, primary)),
              ],
            );
          },
        );
      },
    );
  }

  Widget _historyTile(CaixaModel item, Color primary) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF0D0D12).withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.openedBy ?? 'Operador', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13)),
                const SizedBox(height: 4),
                Text(
                  '${formatGrillDateTime(item.openedAt, pattern: 'dd/MM HH:mm')} → ${formatGrillDateTime(item.closedAt, pattern: 'dd/MM HH:mm')}',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 11),
                ),
              ],
            ),
          ),
          Text(_currencyFormat.format(item.vendasTurno), style: TextStyle(color: primary, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

class _LiveTurnoStrip extends StatelessWidget {
  final CaixaModel caixa;
  final Color primary;
  final Color secondary;
  final NumberFormat currency;
  final VoidCallback onTapTurno;

  const _LiveTurnoStrip({
    required this.caixa,
    required this.primary,
    required this.secondary,
    required this.currency,
    required this.onTapTurno,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTapTurno,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [primary.withValues(alpha: 0.22), secondary.withValues(alpha: 0.08)]),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: primary.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            _PulseDot(color: const Color(0xFF10B981)),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    currency.format(caixa.vendasTurno),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18),
                  ),
                  Text(
                    'Vendas · ${caixa.openedBy ?? 'Turno aberto'}',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 11),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: primary.withValues(alpha: 0.8)),
          ],
        ),
      ),
    );
  }
}

class _PillTabData {
  final IconData icon;
  final String label;
  const _PillTabData({required this.icon, required this.label});
}

class _PillTabBar extends StatelessWidget {
  final TabController controller;
  final Color primary;
  final Color secondary;
  final List<_PillTabData> tabs;

  const _PillTabBar({
    required this.controller,
    required this.primary,
    required this.secondary,
    required this.tabs,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        return Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: const Color(0xFF0D0D12).withValues(alpha: 0.8),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
          ),
          child: Row(
            children: List.generate(tabs.length, (index) {
              final selected = controller.index == index;
              final tab = tabs[index];
              return Expanded(
                child: GestureDetector(
                  onTap: () => controller.animateTo(index),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      gradient: selected ? LinearGradient(colors: [primary.withValues(alpha: 0.85), secondary.withValues(alpha: 0.65)]) : null,
                      boxShadow: selected ? [BoxShadow(color: primary.withValues(alpha: 0.25), blurRadius: 12, offset: const Offset(0, 4))] : null,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(tab.icon, size: 18, color: selected ? Colors.white : Colors.white38),
                        const SizedBox(width: 6),
                        Text(
                          tab.label,
                          style: TextStyle(
                            color: selected ? Colors.white : Colors.white38,
                            fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        );
      },
    );
  }
}

class _FlowStepRow extends StatelessWidget {
  final Color primary;
  final Color secondary;

  const _FlowStepRow({required this.primary, required this.secondary});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: _step('1', 'Abrir', Icons.lock_open_rounded, primary)),
        _connector(secondary),
        Expanded(child: _step('2', 'Vender', Icons.storefront_rounded, secondary)),
        _connector(secondary),
        Expanded(child: _step('3', 'Fechar', Icons.lock_rounded, Colors.white54)),
      ],
    );
  }

  Widget _connector(Color color) => Container(width: 16, height: 2, color: color.withValues(alpha: 0.25));

  Widget _step(String n, String label, IconData icon, Color color) {
    return Column(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.25)),
          ),
          child: Icon(icon, color: color, size: 18),
        ),
        const SizedBox(height: 6),
        Text(label, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w700)),
      ],
    );
  }
}

class _GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const _GlassCard({required this.child, this.padding = const EdgeInsets.all(16)});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: const Color(0xFF0D0D12).withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _PulseDot extends StatefulWidget {
  final Color color;
  const _PulseDot({required this.color});

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) {
        return Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: widget.color,
            boxShadow: [
              BoxShadow(
                color: widget.color.withValues(alpha: 0.4 + _ctrl.value * 0.4),
                blurRadius: 6 + _ctrl.value * 8,
                spreadRadius: _ctrl.value * 2,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MetricChip extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final bool fullWidth;

  const _MetricChip({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.fullWidth = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: fullWidth ? double.infinity : null,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.45), fontSize: 10)),
                Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13), overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ActionChip({required this.icon, required this.label, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: color.withValues(alpha: 0.1),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 8),
              Text(label, style: TextStyle(color: color, fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      ),
    );
  }
}
