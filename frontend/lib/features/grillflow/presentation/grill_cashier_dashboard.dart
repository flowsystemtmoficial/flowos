import 'dart:ui';
import 'package:flutter/material.dart';
import 'grill_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'providers/grill_pdv_provider.dart';
import 'providers/grill_pdv_config_provider.dart';
import 'providers/grill_caixa_provider.dart';
import 'grill_split_bill_screen.dart';
import '../../../core/auth/auth_service.dart';
import '../../../core/providers/settings_provider.dart';
import '../../../core/widgets/flow_error_view.dart';
import '../core/grill_access.dart';
import '../core/grill_print_service.dart';
import 'widgets/grill_payment_dialog.dart';
import '../data/models/mesa_model.dart';
import 'widgets/grill_mesa_card.dart';
import 'widgets/grill_comanda_panel.dart';
import 'widgets/grill_comandas_avulsas_view.dart';
import 'widgets/grill_mesas_historico_view.dart';
import 'widgets/grill_salao_header.dart';
import 'widgets/grill_caixa_closed_banner.dart';
import 'widgets/grill_offline_banner.dart';
import 'widgets/grill_owner_panel_notice.dart';
import 'widgets/grill_page_scaffold.dart';


// ─── Design Tokens GrillFlow ─────────────────────────────────────────────────
const _kTextSec = Color(0xFFC5C6C7);

enum GrillMesasSection { mapa, comandas, historico }

/// Tela principal do PDV GrillFlow — mapa de mesas + comandas avulsas.
class GrillCashierDashboard extends ConsumerStatefulWidget {
  const GrillCashierDashboard({super.key, this.initialSection = GrillMesasSection.mapa});

  final GrillMesasSection initialSection;

  @override
  ConsumerState<GrillCashierDashboard> createState() => _GrillCashierDashboardState();
}

class _GrillCashierDashboardState extends ConsumerState<GrillCashierDashboard> {
  late GrillMesasSection _section;
  StatusMesa? _statusFilter;

  @override
  void initState() {
    super.initState();
    _section = widget.initialSection;
  }

  @override
  void didUpdateWidget(covariant GrillCashierDashboard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSection != widget.initialSection) {
      _section = widget.initialSection;
    }
  }

  void _selectSection(GrillMesasSection section) {
    if (_section == section) return;
    setState(() => _section = section);
    final path = switch (section) {
      GrillMesasSection.comandas => '/grillflow/mesas?tab=comandas',
      GrillMesasSection.historico => '/grillflow/mesas?tab=historico',
      GrillMesasSection.mapa => '/grillflow/mesas',
    };
    context.go(path);
  }

  @override
  Widget build(BuildContext context) {
    final pdvAsync = ref.watch(grillPdvProvider);
    final pdvNotifier = ref.read(grillPdvProvider.notifier);
    ref.watch(grillCaixaProvider);
    final garcomMode = ref.watch(grillGarcomModeProvider);
    final caixaAberto = ref.watch(grillCaixaIsOpenProvider);
    final section = garcomMode ? GrillMesasSection.mapa : _section;

    return GrillPageScaffold(
          // Avisos do topo (offline, painel) não podem ficar sob o relógio.
          body: SafeArea(
          bottom: false,
          child: pdvAsync.when(
          skipLoadingOnReload: true,
          loading: () => Center(
            child: CircularProgressIndicator(color: grillPrimary(context)),
          ),
          error: (err, stack) => FlowErrorView(
            error: err,
            onRetry: () => ref.invalidate(grillPdvProvider),
            acao: TextButton(
              onPressed: () async {
                await ref.read(authStateProvider.notifier).logout();
                if (context.mounted) context.go('/login');
              },
              child: const Text('Sair', style: TextStyle(color: Colors.white70)),
            ),
          ),
          data: (pdvState) {
            if (!garcomMode &&
                (section == GrillMesasSection.comandas ||
                    section == GrillMesasSection.historico ||
                    pdvState.mesas.isEmpty)) {
              return Column(
                children: [
                  const GrillOfflineBanner(compact: true),
                  if (pdvState.mesas.isNotEmpty)
                    GrillSalaoHeader(
                      faturamentoDia: pdvState.faturamentoDia,
                      mesasOcupadas: pdvState.mesasOcupadas,
                      mesasFechando: pdvState.mesasFechando,
                      totalMesas: pdvState.mesas.length,
                    )
                  else
                    const _MesasEmptyHeader(),
                  _GrillMesasTabBar(
                    section: section,
                    onSectionChanged: _selectSection,
                  ),
                  const GrillCaixaClosedBanner(compact: true),
                  Expanded(
                    child: switch (section) {
                      GrillMesasSection.comandas => const GrillComandasAvulsasView(),
                      GrillMesasSection.historico => const GrillMesasHistoricoView(),
                      GrillMesasSection.mapa => const Center(
                          child: Text(
                            'Nenhuma mesa encontrada.',
                            style: TextStyle(color: _kTextSec, fontSize: 18),
                          ),
                        ),
                    },
                  ),
                ],
              );
            }

            if (garcomMode && pdvState.mesas.isEmpty) {
              return Column(
                children: [
                  const GrillOfflineBanner(compact: true),
                  const GrillOwnerPanelNotice(),
                  if (!caixaAberto)
                    const GrillCaixaClosedBanner(prominent: true, showOpenAction: false),
                  // Cabeçalho do salão: mantém o menu de perfil e saída.
                  const GrillSalaoHeader(
                    faturamentoDia: 0,
                    mesasOcupadas: 0,
                    mesasFechando: 0,
                    totalMesas: 0,
                  ),
                  const Expanded(
                    child: Center(
                      child: Text(
                        'Nenhuma mesa configurada.',
                        style: TextStyle(color: _kTextSec, fontSize: 18),
                      ),
                    ),
                  ),
                ],
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const GrillOfflineBanner(compact: true),
                const GrillOwnerPanelNotice(),
                if (garcomMode && !caixaAberto)
                  const GrillCaixaClosedBanner(prominent: true, showOpenAction: false),
                GrillSalaoHeader(
                  faturamentoDia: pdvState.faturamentoDia,
                  mesasOcupadas: pdvState.mesasOcupadas,
                  mesasFechando: pdvState.mesasFechando,
                  totalMesas: pdvState.mesas.length,
                ),
                if (!garcomMode)
                  _GrillMesasTabBar(
                    section: section,
                    onSectionChanged: _selectSection,
                  ),
                if (!garcomMode && !caixaAberto)
                  const GrillCaixaClosedBanner(compact: true),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final isMobile = constraints.maxWidth < 800;
                      final mesasVisiveis = _statusFilter == null
                          ? pdvState.mesas
                          : pdvState.mesas
                              .where((m) => m.status == _statusFilter)
                              .toList();

                      final salaoArea = Expanded(
                        flex: isMobile ? 6 : 7,
                        child: Column(
                          children: [
                            // Filtros de status
                            _StatusFilterBar(
                              mesas: pdvState.mesas,
                              selected: _statusFilter,
                              onChanged: (status) => setState(() => _statusFilter = status),
                            ),
                            // Grid de mesas
                            Expanded(
                              child: _SalaoGrid(
                                mesas: mesasVisiveis,
                                mesaSelecionadaId: isMobile ? null : pdvState.mesaSelecionadaId,
                                onMesaTap: (id) {
                                  if (isMobile) {
                                    context.push('/grillflow/mesas/$id');
                                  } else {
                                    if (pdvState.mesaSelecionadaId == id) {
                                      pdvNotifier.deselecionarMesa();
                                    } else {
                                      pdvNotifier.selecionarMesa(id);
                                    }
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                      );

                      if (isMobile) {
                        return Column(
                          children: [
                            salaoArea,
                          ],
                        );
                      } else {
                        final comandaArea = Expanded(
                          flex: 3,
                          child: GrillComandaPanel(
                            mesa: pdvState.mesaSelecionada,
                            onFinalizar: garcomMode
                                ? null
                                : pdvState.mesaSelecionada != null &&
                                         pdvState.mesaSelecionada!.status != StatusMesa.livre
                                    ? () => showPaymentDialog(
                                          context,
                                          ref,
                                          pdvState.mesaSelecionada!,
                                        )
                                    : null,
                          ),
                        );
                        return Row(
                          children: [
                            salaoArea,
                            comandaArea,
                          ],
                        );
                      }
                    },
                  ),
                ),
              ],
            );
          },
        ),
        ),
      );
  }
}

class _GrillMesasTabBar extends StatelessWidget {
  const _GrillMesasTabBar({
    required this.section,
    required this.onSectionChanged,
  });

  final GrillMesasSection section;
  final ValueChanged<GrillMesasSection> onSectionChanged;

  @override
  Widget build(BuildContext context) {
    final primary = grillPrimary(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.15),
        border: const Border(bottom: BorderSide(color: Colors.white10)),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _tabChip(
            label: 'Mapa do Salão',
            icon: Icons.table_restaurant_outlined,
            selected: section == GrillMesasSection.mapa,
            color: primary,
            onTap: () => onSectionChanged(GrillMesasSection.mapa),
          ),
          _tabChip(
            label: 'Comandas Avulsas',
            icon: Icons.receipt_long_outlined,
            selected: section == GrillMesasSection.comandas,
            color: grillSecondary(context),
            onTap: () => onSectionChanged(GrillMesasSection.comandas),
          ),
          _tabChip(
            label: 'Histórico',
            icon: Icons.history,
            selected: section == GrillMesasSection.historico,
            color: Colors.tealAccent.shade400,
            onTap: () => onSectionChanged(GrillMesasSection.historico),
          ),
        ],
      ),
    );
  }

  Widget _tabChip({
    required String label,
    required IconData icon,
    required bool selected,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? color.withValues(alpha: 0.18) : const Color(0xFF09090B).withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? color.withValues(alpha: 0.55) : const Color(0xFF1F2937)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: selected ? color : Colors.white54),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : Colors.white70,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MesasEmptyHeader extends StatelessWidget {
  const _MesasEmptyHeader();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.2),
          border: const Border(bottom: BorderSide(color: Colors.white10, width: 1)),
        ),
        child: Row(
          children: [
            IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white70),
              onPressed: () => grillPopOrHome(context),
              tooltip: 'Voltar ao Command Center',
            ),
            const SizedBox(width: 4),
            const Text(
              'Mesas — PDV',
              style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showPaymentDialog(
  BuildContext context,
  WidgetRef ref,
  MesaModel mesa,
) async {
  var current = mesa;
  if (current.garcom == null || current.garcom!.trim().isEmpty) {
    final selected = await showDialog<String>(
      context: context,
      builder: (_) => const GrillSelectWaiterDialog(
        title: 'Garçom obrigatório para finalizar',
      ),
    );
    if (selected == null || selected.trim().isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Defina o garçom da mesa antes de finalizar.'),
          ),
        );
      }
      return;
    }
    try {
      await ref.read(grillPdvProvider.notifier).definirGarcom(
            current.numero,
            selected,
          );
      current = MesaModel(
        id: current.id,
        numero: current.numero,
        status: current.status,
        valorAtual: current.valorAtual,
        itens: current.itens,
        pedidos: current.pedidos,
        nomeCliente: current.nomeCliente,
        garcom: selected.trim(),
        horaAbertura: current.horaAbertura,
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao definir garçom: $e')),
        );
      }
      return;
    }
  }

  // Mesa já paga em parte: segue na divisão, para não mostrar o total cheio de novo.
  var temParcial = false;
  try {
    temParcial = (await grillListTablePayments(ref, current.numero)).isNotEmpty;
  } catch (_) {
    // Sem internet: segue o fechamento normal; o servidor desconta as parciais.
  }
  if (!context.mounted) return;
  if (temParcial) {
    await context.push('/grillflow/mesas/${current.numero}/dividir');
    return;
  }

  await showDialog(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.7),
    builder: (ctx) => PaymentConfirmDialog(mesa: current),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
//  Status Filter Bar
// ─────────────────────────────────────────────────────────────────────────────

class _StatusFilterBar extends StatelessWidget {
  final List<MesaModel> mesas;
  final StatusMesa? selected;
  final ValueChanged<StatusMesa?> onChanged;

  const _StatusFilterBar({
    required this.mesas,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final phone = MediaQuery.sizeOf(context).width < 600;
    int total(StatusMesa status) => mesas.where((m) => m.status == status).length;

    Widget chip(StatusMesa? status, String label, Color color) => _FilterChip(
          label: '$label (${status == null ? mesas.length : total(status)})',
          isActive: selected == status,
          color: color,
          tall: phone,
          // Tocar de novo no filtro ativo volta para todas.
          onTap: () => onChanged(selected == status ? null : status),
        );

    final todas = chip(null, 'Todas', Colors.white);
    final livres = chip(StatusMesa.livre, 'Livres', Colors.green.shade400);
    final ocupadas = chip(StatusMesa.ocupada, 'Ocupadas', const Color(0xFFFFB300));
    final conta = chip(StatusMesa.fechando, 'Pediu Conta', grillPrimary(context));
    // No celular, o mais urgente vem antes para não ficar cortado.
    final chips = phone ? [todas, conta, ocupadas, livres] : [todas, livres, ocupadas, conta];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.symmetric(horizontal: phone ? 16 : 24, vertical: 10),
      child: Row(
        children: [
          if (!phone) ...[
            const Text(
              'Filtrar:',
              style: TextStyle(
                color: _kTextSec,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(width: 12),
          ],
          for (final (i, c) in chips.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            c,
          ],
          if (!phone) ...[
            const SizedBox(width: 24),
            // Legenda
            Row(
              children: [
                _LegendaDot(cor: Colors.green.shade400, label: 'Livre'),
                const SizedBox(width: 12),
                const _LegendaDot(cor: Color(0xFFFFB300), label: 'Ocupada'),
                const SizedBox(width: 12),
                _LegendaDot(cor: grillPrimary(context), label: 'Pediu Conta'),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _FilterChip extends StatefulWidget {
  final String label;
  final bool isActive;
  final Color color;
  final VoidCallback onTap;
  final bool tall;

  const _FilterChip({
    required this.label,
    required this.isActive,
    required this.color,
    required this.onTap,
    this.tall = false,
  });

  @override
  State<_FilterChip> createState() => _FilterChipState();
}

class _FilterChipState extends State<_FilterChip> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          constraints: widget.tall ? const BoxConstraints(minHeight: 40) : null,
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: widget.tall ? 11 : 6),
          decoration: BoxDecoration(
            color: widget.isActive
                ? widget.color.withValues(alpha: 0.2)
                : (_hover ? Colors.white.withValues(alpha: 0.05) : Colors.transparent),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: widget.isActive
                  ? widget.color.withValues(alpha: 0.6)
                  : Colors.white.withValues(alpha: 0.1),
              width: 1,
            ),
          ),
          child: Text(
            widget.label,
            style: TextStyle(
              color: widget.isActive ? widget.color : _kTextSec,
              fontSize: widget.tall ? 13 : 11,
              fontWeight: widget.isActive ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _LegendaDot extends StatelessWidget {
  final Color cor;
  final String label;
  const _LegendaDot({required this.cor, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: cor,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(color: _kTextSec, fontSize: 11),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Grid de Mesas
// ─────────────────────────────────────────────────────────────────────────────

class _SalaoGrid extends StatelessWidget {
  final List<MesaModel> mesas;
  final int? mesaSelecionadaId;
  final void Function(int) onMesaTap;

  const _SalaoGrid({
    required this.mesas,
    required this.mesaSelecionadaId,
    required this.onMesaTap,
  });

  @override
  Widget build(BuildContext context) {
    if (mesas.isEmpty) {
      return const Center(
        child: Text(
          'Nenhuma mesa neste filtro.',
          style: TextStyle(color: _kTextSec, fontSize: 16),
        ),
      );
    }
    final phone = MediaQuery.sizeOf(context).width < 600;
    return LayoutBuilder(
      builder: (context, constraints) {
        int columns = 6;
        if (phone) {
          columns = 3;
        } else if (constraints.maxWidth < 450) {
          columns = 2;
        } else if (constraints.maxWidth < 700) {
          columns = 3;
        } else if (constraints.maxWidth < 900) {
          columns = 4;
        } else if (constraints.maxWidth < 1200) {
          columns = 5;
        }

        return GridView.builder(
          padding: EdgeInsets.fromLTRB(phone ? 16 : 24, 4, phone ? 16 : 24, 24),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: phone ? 0.9 : 1.35,
          ),
          itemCount: mesas.length,
          itemBuilder: (context, index) {
            final mesa = mesas[index];
            return GrillMesaCard(
              mesa: mesa,
              isSelected: mesaSelecionadaId == mesa.id,
              onTap: () => onMesaTap(mesa.id),
            );
          },
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Dialog de Confirmação de Pagamento
// ─────────────────────────────────────────────────────────────────────────────

class PaymentConfirmDialog extends ConsumerStatefulWidget {
  final MesaModel mesa;
  const PaymentConfirmDialog({required this.mesa, super.key});

  @override
  ConsumerState<PaymentConfirmDialog> createState() => _PaymentConfirmDialogState();
}

class _PaymentConfirmDialogState extends ConsumerState<PaymentConfirmDialog>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _scale;
  late Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _scale = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutBack);
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeIn);
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final configAsync = ref.watch(grillPdvConfigProvider);
    final settings = ref.watch(settingsProvider).valueOrNull;
    final subtotal = widget.mesa.valorAtual;
    final feeEnabled = settings?.enableServiceFee ?? true;
    final feePct = configAsync.valueOrNull?.serviceFeePercent ?? 10.0;
    final serviceFee = feeEnabled ? subtotal * (feePct / 100) : 0.0;
    final total = subtotal + serviceFee;
    final methods = configAsync.valueOrNull?.paymentMethods ?? [];

    return FadeTransition(
      opacity: _fade,
      child: ScaleTransition(
        scale: _scale,
        child: Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxWidth: 480),
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  color: const Color(0xCC09090B),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.1), width: 1),
                  borderRadius: BorderRadius.circular(24),
                ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                // Ícone + Título
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: grillPrimary(context).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(Icons.payment_outlined,
                          color: grillPrimary(context), size: 24),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Finalizar Pagamento',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'Mesa ${widget.mesa.numero.toString().padLeft(2, '0')} — ${widget.mesa.nomeCliente ?? 'Cliente'}',
                            style: const TextStyle(
                              color: _kTextSec,
                              fontSize: 13,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 28),

                // Total em destaque
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: grillPrimary(context).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color: grillPrimary(context).withValues(alpha: 0.2), width: 1),
                  ),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'TOTAL A PAGAR',
                          style: TextStyle(
                            color: _kTextSec,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.5,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'R\$ ${total.toStringAsFixed(2).replaceAll('.', ',')}',
                        style: TextStyle(
                          color: grillPrimary(context),
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                if (serviceFee > 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Inclui taxa de serviço (${feePct.toStringAsFixed(0)}%): R\$ ${serviceFee.toStringAsFixed(2)}',
                      style: const TextStyle(color: _kTextSec, fontSize: 12),
                    ),
                  ),

                // Forma de Pagamento
                const Text(
                  'FORMA DE PAGAMENTO',
                  style: TextStyle(
                    color: _kTextSec,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 12),
                if (methods.isEmpty)
                  const Text('Carregando formas de pagamento...', style: TextStyle(color: _kTextSec))
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: methods.map((m) => Chip(
                      label: Text(m.name, style: const TextStyle(fontSize: 11)),
                      backgroundColor: Colors.white.withValues(alpha: 0.08),
                    )).toList(),
                  ),

                const SizedBox(height: 28),

                // Botões
                Row(
                  children: [
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(color: Colors.white.withValues(alpha: 0.15), width: 1),
                        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () async {
                        try {
                          await ref.read(grillPdvProvider.notifier).imprimirContaNaImpressora(
                            mesa: widget.mesa,
                            serviceFee: serviceFee,
                          );
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Enviado para a impressora do computador')),
                            );
                          }
                        } catch (e) {
                          final bill = BillData(
                            title: 'Conferência de Conta',
                            subtitle: 'Mesa ${widget.mesa.numero.toString().padLeft(2, '0')}',
                            items: widget.mesa.itens
                                .map((i) => BillItem(name: i.descricao, qty: i.quantidade, unitPrice: i.valorUnitario))
                                .toList(),
                            subtotal: subtotal,
                            serviceFee: serviceFee,
                            total: total,
                          );
                          await GrillPrintService.shareBillPdf(bill);
                        }
                      },
                      child: const Icon(Icons.print_outlined, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _kTextSec,
                          side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.15), width: 1),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Cancelar'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: grillPrimary(context),
                          foregroundColor: Colors.white,
                          elevation: 8,
                          shadowColor: grillPrimary(context).withValues(alpha: 0.5),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: methods.isEmpty
                            ? null
                            : () async {
                                final payment = await showDialog<PaymentSelection>(
                                  context: context,
                                  builder: (_) => GrillPaymentDialog(
                                    title: 'Forma de Pagamento',
                                    subtitle: 'Mesa ${widget.mesa.numero}',
                                    subtotal: subtotal,
                                    serviceFee: serviceFee,
                                    paymentMethods: methods,
                                  ),
                                );
                                if (payment == null) return;
                                try {
                                  await ref.read(grillPdvProvider.notifier).fecharMesa(
                                        widget.mesa.numero,
                                        paymentMethodId: payment.id,
                                        paymentMethodName: payment.name,
                                        paymentType: payment.type,
                                        serviceFee: serviceFee,
                                        discount: payment.discount,
                                        isOnCredit: payment.type == 'credit_account',
                                      );
                                  if (context.mounted) {
                                    Navigator.of(context).pop();
                                    _showSuccessSnackbar(context);
                                  }
                                } catch (e) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('Erro ao fechar mesa: $e')),
                                    );
                                  }
                                }
                              },
                        child: const Text(
                          'Confirmar Pagamento',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  ),
),
);
  }

  void _showSuccessSnackbar(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Colors.green.shade800,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Row(
          children: [
            const Icon(Icons.check_circle_outline,
                color: Colors.white, size: 20),
            const SizedBox(width: 12),
            Text(
              'Pagamento da Mesa ${widget.mesa.numero} confirmado! ✓',
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        duration: const Duration(seconds: 3),
      ),
    );
  }
}
