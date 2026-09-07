import 'dart:ui';
import 'package:flutter/material.dart';
import '../grill_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../data/models/mesa_model.dart';
import '../providers/grill_pdv_provider.dart';
import '../providers/grill_pdv_config_provider.dart';
import '../providers/grill_menu_provider.dart';
import '../../../../core/providers/settings_provider.dart';
import 'grill_comanda_pedidos.dart';
import '../providers/grill_employee_provider.dart';
import '../../core/grill_access.dart';
import 'grill_product_image.dart';
import 'juntar_mesas_dialog.dart';
import 'grill_caixa_closed_banner.dart';

const _kBackground = Color(0xFF0B0C10);
const _kSurface = Color(0xFF1F2833);
const _kTextSec = Color(0xFFC5C6C7);
const _kSurfaceHigh = Color(0xFF2A3644);

final _currencyFormat = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

/// Painel lateral da Comanda — mostra itens e botão de pagamento
class GrillComandaPanel extends ConsumerWidget {
  final MesaModel? mesa;
  final VoidCallback? onFinalizar;
  final bool fullWidth;

  const GrillComandaPanel({
    super.key,
    required this.mesa,
    this.onFinalizar,
    this.fullWidth = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final caixaAberto = ref.watch(grillCaixaIsOpenProvider);
    final garcomMode = ref.watch(grillGarcomModeProvider);

    return ClipRRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xCC09090B),
            border: fullWidth
                ? null
                : Border(
                    left: BorderSide(color: Colors.white.withValues(alpha: 0.1), width: 1),
                  ),
          ),
          child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header do Painel ──────────────────────────────────────────
          _PanelHeader(mesa: mesa),
          if (!caixaAberto && !garcomMode)
            GrillCaixaClosedBanner(compact: true, showOpenAction: !garcomMode),

          // ── Lista de Itens ────────────────────────────────────────────
          Expanded(
            child: mesa == null
                ? _EmptyComandaState()
                : mesa!.status == StatusMesa.livre
                    ? _MesaLivreState(
                        numero: mesa!.numero,
                        caixaAberto: caixaAberto,
                        garcomMode: garcomMode,
                      )
                    : GrillComandaPedidosList(mesa: mesa!),
          ),

          // ── Footer: Totais + Botão ────────────────────────────────────
          if (mesa != null && mesa!.status != StatusMesa.livre)
            _ComandaFooter(
              mesa: mesa!,
              onFinalizar: garcomMode ? null : onFinalizar,
              caixaAberto: caixaAberto,
              garcomMode: garcomMode,
            ),
        ],
      ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Sub-widgets internos
// ─────────────────────────────────────────────────────────────────────────────

class _PanelHeader extends StatelessWidget {
  final MesaModel? mesa;
  const _PanelHeader({required this.mesa});

  @override
  Widget build(BuildContext context) {
    final primary = grillPrimary(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            primary.withValues(alpha: 0.14),
            Colors.black.withValues(alpha: 0.2),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: const Border(
          bottom: BorderSide(color: Colors.white10, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Chip no topo
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: grillPrimary(context),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'COMANDA ATIVA',
                style: TextStyle(
                  color: grillPrimary(context),
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            mesa == null
                ? 'Nenhuma Mesa'
                : 'Mesa ${mesa!.numero.toString().padLeft(2, '0')}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (mesa?.garcom != null && mesa!.garcom!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  const Icon(Icons.person_outline, size: 14, color: _kTextSec),
                  const SizedBox(width: 4),
                  Text(
                    'Atendido por: ${mesa!.garcom}',
                    style: const TextStyle(
                      color: _kTextSec,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            )
          else if (mesa?.nomeCliente != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                mesa!.nomeCliente!,
                style: const TextStyle(
                  color: _kTextSec,
                  fontSize: 13,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _EmptyComandaState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.touch_app_outlined,
            size: 56,
            color: Colors.white.withValues(alpha: 0.1),
          ),
          const SizedBox(height: 16),
          Text(
            'Selecione uma mesa\npara ver a comanda',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _kTextSec.withValues(alpha: 0.6),
              fontSize: 14,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }
}

class _MesaLivreState extends ConsumerWidget {
  final int numero;
  final bool caixaAberto;
  final bool garcomMode;

  const _MesaLivreState({
    required this.numero,
    required this.caixaAberto,
    this.garcomMode = false,
  });

  Future<void> _abrirMesa(BuildContext context, WidgetRef ref) async {
    if (!garcomMode) {
      final selected = await showDialog<String>(
        context: context,
        builder: (context) => const GrillSelectWaiterDialog(),
      );
      if (selected == null) return;
      await _executarAbertura(context, ref, selected);
      return;
    }

    await _executarAbertura(context, ref, grillWaiterDisplayName(ref));
  }

  Future<void> _executarAbertura(
    BuildContext context,
    WidgetRef ref,
    String garcomName,
  ) async {
    final name = garcomName.trim();
    if (name.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Selecione o garçom antes de abrir a mesa.')),
        );
      }
      return;
    }
    try {
      await ref.read(grillPdvProvider.notifier).abrirMesa(numero, nomeGarcom: name);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Mesa $numero aberta em seu nome.')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao abrir mesa: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final waiterName = garcomMode ? grillWaiterDisplayName(ref) : null;

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: Colors.green.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(36),
              border: Border.all(
                color: Colors.green.withValues(alpha: 0.3),
                width: 2,
              ),
            ),
            child: Icon(
              Icons.check_circle_outline,
              size: 36,
              color: Colors.green.shade400,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Mesa $numero está livre',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            garcomMode
                ? 'Você será registrado como $waiterName'
                : 'Disponível para novos clientes',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _kTextSec.withValues(alpha: 0.6),
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green.shade700,
              foregroundColor: Colors.white,
              padding:
                  const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Abrir Mesa',
                style: TextStyle(fontWeight: FontWeight.w700)),
            onPressed: caixaAberto
                ? () => _abrirMesa(context, ref)
                : () => showGrillCaixaFechadoSnackBar(context, showOpenAction: !garcomMode),
          ),
        ],
      ),
    );
  }
}

class _ComandaItens extends StatelessWidget {
  final MesaModel mesa;
  const _ComandaItens({required this.mesa});

  @override
  Widget build(BuildContext context) {
    final itens = mesa.itens;

    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: itens.length,
      separatorBuilder: (_, _) => Divider(
        color: Colors.white.withValues(alpha: 0.06),
        height: 1,
      ),
      itemBuilder: (context, index) {
        final item = itens[index];
        return _ComandaItemRow(item: item, mesaNumero: mesa.numero);
      },
    );
  }
}

class _ComandaItemRow extends ConsumerStatefulWidget {
  final ItemComanda item;
  final int mesaNumero;
  const _ComandaItemRow({required this.item, required this.mesaNumero});

  @override
  ConsumerState<_ComandaItemRow> createState() => _ComandaItemRowState();
}

class _ComandaItemRowState extends ConsumerState<_ComandaItemRow> {
  bool _isRemoving = false;

  String? _resolveImageUrl(ItemComanda item) {
    if (item.imageUrl != null && item.imageUrl!.trim().isNotEmpty) {
      return item.imageUrl;
    }
    final menu = ref.read(grillMenuProvider).valueOrNull ?? const <Produto>[];
    for (final p in menu) {
      if (p.nome == item.descricao &&
          p.imageUrl != null &&
          p.imageUrl!.trim().isNotEmpty) {
        return p.imageUrl;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    // Rebuild when menu arrives so pedidos antigos (sem imageUrl) ganham foto.
    ref.watch(grillMenuProvider);
    final imageUrl = _resolveImageUrl(item);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Foto do produto com quantidade
          SizedBox(
            width: 48,
            height: 48,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: GrillProductImage(
                      imageUrl: imageUrl,
                      fit: BoxFit.cover,
                      placeholder: Container(
                        color: Colors.white.withValues(alpha: 0.05),
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.fastfood_outlined,
                          size: 20,
                          color: _kTextSec,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: -4,
                  bottom: -4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    decoration: BoxDecoration(
                      color: grillPrimary(context),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _kBackground, width: 1.5),
                    ),
                    child: Text(
                      '${item.quantidade}x',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),

          // Nome e valor unitário
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.descricao,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  _currencyFormat.format(item.valorUnitario),
                  style: const TextStyle(
                    color: _kTextSec,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          // Subtotal e botão remover
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _currencyFormat.format(item.subtotal),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              if (_isRemoving)
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: grillPrimary(context)),
                )
              else
                InkWell(
                  onTap: () async {
                    if (!ref.read(grillCaixaIsOpenProvider)) {
                      showGrillCaixaFechadoSnackBar(context);
                      return;
                    }
                    setState(() {
                      _isRemoving = true;
                    });
                    try {
                      await ref.read(grillPdvProvider.notifier).removerItemMesa(
                        widget.mesaNumero,
                        item.descricao,
                        item.valorUnitario,
                      );
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Erro ao remover: $e')),
                        );
                      }
                    } finally {
                      if (mounted) {
                        setState(() {
                          _isRemoving = false;
                        });
                      }
                    }
                  },
                  child: const Icon(
                    Icons.remove_circle_outline,
                    color: Colors.redAccent,
                    size: 20,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ComandaFooter extends ConsumerWidget {
  final MesaModel mesa;
  final VoidCallback? onFinalizar;
  final bool caixaAberto;
  final bool garcomMode;

  const _ComandaFooter({
    required this.mesa,
    this.onFinalizar,
    required this.caixaAberto,
    this.garcomMode = false,
  });

  VoidCallback? _guarded(VoidCallback? action, BuildContext context) {
    if (action == null) return null;
    if (!caixaAberto) return () => showGrillCaixaFechadoSnackBar(context);
    return action;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final total = mesa.valorAtual;
    final isFechando = mesa.status == StatusMesa.fechando;
    final configAsync = ref.watch(grillPdvConfigProvider);
    final settingsAsync = ref.watch(settingsProvider);
    final feeEnabled = settingsAsync.valueOrNull?.enableServiceFee ?? true;
    final feePct = configAsync.valueOrNull?.serviceFeePercent ?? 10.0;
    final serviceFee = feeEnabled ? total * (feePct / 100) : 0.0;
    final grandTotal = total + serviceFee;

    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
      decoration: const BoxDecoration(
        color: Color(0xFF09090B),
        border: Border(
          top: BorderSide(color: Colors.white10, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (garcomMode) ...[
            _TotalRow(
              label: 'Total da mesa',
              valor: grandTotal,
              isMain: true,
            ),
          ] else ...[
            _TotalRow(
              label: 'Subtotal',
              valor: total,
              isMain: false,
            ),
            const SizedBox(height: 4),
            _TotalRow(
              label: 'Serviço (${feePct.toStringAsFixed(0)}%)',
              valor: serviceFee,
              isMain: false,
            ),
            Container(
              margin: const EdgeInsets.symmetric(vertical: 10),
              height: 1,
              color: Colors.white.withValues(alpha: 0.1),
            ),
            _TotalRow(
              label: 'TOTAL',
              valor: grandTotal,
              isMain: true,
            ),
          ],
          if (!isFechando) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 44,
              child: OutlinedButton.icon(
                onPressed: caixaAberto
                    ? () async {
                  try {
                    await ref.read(grillPdvProvider.notifier).pedirConta(mesa.numero);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Conta solicitada — mesa em fechamento')),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
                    }
                  }
                }
                    : () => showGrillCaixaFechadoSnackBar(context, showOpenAction: !garcomMode),
                icon: const Icon(Icons.receipt_outlined, size: 18),
                label: const Text('Pediu Conta'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 44,
              child: OutlinedButton.icon(
                onPressed: caixaAberto
                    ? () async {
                  try {
                    await ref.read(grillPdvProvider.notifier).imprimirContaNaImpressora(
                      mesa: mesa,
                      serviceFee: garcomMode ? 0 : serviceFee,
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Conta enviada para a impressora do computador')),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
                    }
                  }
                }
                    : () => showGrillCaixaFechadoSnackBar(context, showOpenAction: !garcomMode),
                icon: const Icon(Icons.print_outlined, size: 18),
                label: const Text('Imprimir no computador'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                ),
              ),
            ),
          ],
          if (isFechando && garcomMode) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: grillPrimary(context).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: grillPrimary(context).withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.hourglass_top, color: grillPrimary(context), size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Conta solicitada — aguardando o caixa.',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 44,
              child: OutlinedButton.icon(
                onPressed: caixaAberto
                    ? () async {
                  try {
                    await ref.read(grillPdvProvider.notifier).imprimirContaNaImpressora(
                      mesa: mesa,
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Conta enviada para a impressora do computador')),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
                    }
                  }
                }
                    : () => showGrillCaixaFechadoSnackBar(context, showOpenAction: !garcomMode),
                icon: const Icon(Icons.print_outlined, size: 18),
                label: const Text('Imprimir no computador'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),

          // Botões de ação
          if (garcomMode) ...[
            if (!isFechando)
            SizedBox(
              height: 52,
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.1),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: caixaAberto
                    ? () => openGrillAddOrderScreen(context, mesa.numero)
                    : () => showGrillCaixaFechadoSnackBar(context, showOpenAction: !garcomMode),
                icon: Icon(Icons.add_shopping_cart, color: grillPrimary(context)),
                label: const Text(
                  'Adicionar Item',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ] else
          Row(
            children: [
              Expanded(
                flex: 1,
                child: SizedBox(
                  height: 56,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white.withValues(alpha: 0.1),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: caixaAberto
                        ? () => openGrillAddOrderScreen(context, mesa.numero)
                        : () => showGrillCaixaFechadoSnackBar(context, showOpenAction: !garcomMode),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add_shopping_cart, size: 20, color: grillPrimary(context)),
                        SizedBox(height: 2),
                        Text(
                          'Add',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 1,
                child: SizedBox(
                  height: 56,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white.withValues(alpha: 0.1),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: caixaAberto
                        ? () {
                      final pdvState = ref.read(grillPdvProvider).value;
                      if (pdvState == null) return;
                      showDialog(
                        context: context,
                        barrierColor: Colors.black.withValues(alpha: 0.7),
                        builder: (ctx) => JuntarMesasDialog(
                          mesaOrigem: mesa,
                          todasMesas: pdvState.mesas,
                        ),
                      );
                    }
                        : () => showGrillCaixaFechadoSnackBar(context, showOpenAction: !garcomMode),
                    child: const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.merge_type, size: 20, color: _kTextSec),
                        SizedBox(height: 2),
                        Text(
                          'Juntar',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 56,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          isFechando ? grillPrimary(context) : grillPrimary(context).withValues(alpha: 0.7),
                      foregroundColor: Colors.white,
                      elevation: isFechando ? 8 : 2,
                      shadowColor: grillPrimary(context).withValues(alpha: 0.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _guarded(onFinalizar, context),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          isFechando
                              ? Icons.payment_outlined
                              : Icons.receipt_long_outlined,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isFechando
                                  ? 'Pagar'
                                  : 'Registrar',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.3,
                              ),
                            ),
                            Text(
                              _currencyFormat.format(grandTotal),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.white.withValues(alpha: 0.85),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),

          // Formas de pagamento (somente admin/caixa)
          if (!garcomMode) ...[
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _PaymentChip(icon: Icons.credit_card, label: 'Débito'),
              const SizedBox(width: 8),
              _PaymentChip(icon: Icons.credit_card_outlined, label: 'Crédito'),
              const SizedBox(width: 8),
              _PaymentChip(icon: Icons.pix, label: 'PIX'),
              const SizedBox(width: 8),
              _PaymentChip(icon: Icons.money, label: 'Dinheiro'),
            ],
          ),
          ],
        ],
      ),
    );
  }
}

class _TotalRow extends StatelessWidget {
  final String label;
  final double valor;
  final bool isMain;

  const _TotalRow({
    required this.label,
    required this.valor,
    required this.isMain,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            color: isMain ? Colors.white : _kTextSec,
            fontSize: isMain ? 16 : 13,
            fontWeight: isMain ? FontWeight.w800 : FontWeight.w400,
            letterSpacing: isMain ? 1.0 : 0,
          ),
        ),
        Text(
          _currencyFormat.format(valor),
          style: TextStyle(
            color: isMain ? grillPrimary(context) : _kTextSec,
            fontSize: isMain ? 20 : 13,
            fontWeight: isMain ? FontWeight.w800 : FontWeight.w400,
          ),
        ),
      ],
    );
  }
}

class _PaymentChip extends StatefulWidget {
  final IconData icon;
  final String label;
  const _PaymentChip({required this.icon, required this.label});

  @override
  State<_PaymentChip> createState() => _PaymentChipState();
}

class _PaymentChipState extends State<_PaymentChip> {
  bool _hover = false;
  bool _selected = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => setState(() => _selected = !_selected),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: _selected
                ? grillPrimary(context).withValues(alpha: 0.2)
                : (_hover ? Colors.white.withValues(alpha: 0.08) : Colors.white.withValues(alpha: 0.05)),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: _selected ? grillPrimary(context).withValues(alpha: 0.6) : Colors.white.withValues(alpha: 0.1),
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                widget.icon,
                size: 13,
                color: _selected ? grillPrimary(context) : _kTextSec,
              ),
              const SizedBox(width: 4),
              Text(
                widget.label,
                style: TextStyle(
                  color: _selected ? grillPrimary(context) : _kTextSec,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class GrillSelectWaiterDialog extends ConsumerStatefulWidget {
  const GrillSelectWaiterDialog({super.key, this.title = 'Selecionar garçom'});

  final String title;

  @override
  ConsumerState<GrillSelectWaiterDialog> createState() =>
      _GrillSelectWaiterDialogState();
}

class _GrillSelectWaiterDialogState extends ConsumerState<GrillSelectWaiterDialog> {
  String? _selectedWaiter;

  @override
  Widget build(BuildContext context) {
    final employeeAsync = ref.watch(grillEmployeeProvider);

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xCC09090B),
              border: Border.all(color: Colors.white.withValues(alpha: 0.1), width: 1),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.title, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),
                
                employeeAsync.when(
                  data: (employees) {
                    final waiters = employees.where((f) => f.ativo).toList();
                    if (waiters.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Text(
                          'Nenhum funcionário ativo. Cadastre a equipe antes.',
                          style: TextStyle(color: Colors.white70),
                        ),
                      );
                    }
                    return SizedBox(
                      width: 400,
                      height: 300,
                      child: GridView.builder(
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: 0.8,
                        ),
                        itemCount: waiters.length,
                        itemBuilder: (context, index) {
                          final w = waiters[index];
                          final isSelected = _selectedWaiter == w.nome;
                          
                          return GestureDetector(
                            onTap: () {
                              setState(() {
                                _selectedWaiter = w.nome;
                              });
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              decoration: BoxDecoration(
                                color: isSelected ? grillPrimary(context).withValues(alpha: 0.2) : Colors.white.withValues(alpha: 0.05),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: isSelected ? grillPrimary(context) : Colors.transparent,
                                  width: 2,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  ClipOval(
                                    child: Image.network(
                                      w.avatarUrl,
                                      width: 60,
                                      height: 60,
                                      fit: BoxFit.cover,
                                      errorBuilder: (context, error, stackTrace) => Container(
                                        width: 60,
                                        height: 60,
                                        color: Colors.white12,
                                        child: const Icon(Icons.person, color: Colors.white54),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    w.nome,
                                    style: TextStyle(
                                      color: isSelected ? Colors.white : _kTextSec,
                                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                      fontSize: 13,
                                    ),
                                    textAlign: TextAlign.center,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                  loading: () => Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Center(child: CircularProgressIndicator(color: grillPrimary(context))),
                  ),
                  error: (err, stack) => const Text('Erro ao carregar garçons', style: TextStyle(color: Colors.red)),
                ),
                
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancelar', style: TextStyle(color: _kTextSec)),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: _selectedWaiter == null
                          ? null
                          : () => Navigator.pop(context, _selectedWaiter),
                      child: Text('Confirmar', style: TextStyle(color: grillPrimary(context), fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

