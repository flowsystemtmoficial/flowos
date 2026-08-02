import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../data/models/mesa_model.dart';
import '../providers/grill_pdv_provider.dart';
import 'grill_add_order_sheet.dart';
import '../../../members/data/member_service.dart';

const _kBackground = Color(0xFF0B0C10);
const _kSurface = Color(0xFF1F2833);
const _kBrasa = Color(0xFFFF4500);
const _kAmbar = Color(0xFFFFB300);
const _kTextSec = Color(0xFFC5C6C7);
const _kSurfaceHigh = Color(0xFF2A3644);

final _currencyFormat = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

/// Painel lateral da Comanda — mostra itens e botão de pagamento
class GrillComandaPanel extends StatelessWidget {
  final MesaModel? mesa;
  final VoidCallback? onFinalizar;

  const GrillComandaPanel({
    super.key,
    required this.mesa,
    this.onFinalizar,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xCC09090B),
            border: Border(
              left: BorderSide(color: Colors.white.withOpacity(0.1), width: 1),
            ),
          ),
          child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header do Painel ──────────────────────────────────────────
          _PanelHeader(mesa: mesa),

          // ── Lista de Itens ────────────────────────────────────────────
          Expanded(
            child: mesa == null
                ? _EmptyComandaState()
                : mesa!.status == StatusMesa.livre
                    ? _MesaLivreState(numero: mesa!.numero)
                    : _ComandaItens(mesa: mesa!),
          ),

          // ── Footer: Totais + Botão ────────────────────────────────────
          if (mesa != null && mesa!.status != StatusMesa.livre)
            _ComandaFooter(mesa: mesa!, onFinalizar: onFinalizar),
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
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.2),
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
                  color: _kBrasa,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'COMANDA ATIVA',
                style: TextStyle(
                  color: _kBrasa,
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
            color: Colors.white.withOpacity(0.1),
          ),
          const SizedBox(height: 16),
          Text(
            'Selecione uma mesa\npara ver a comanda',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _kTextSec.withOpacity(0.6),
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
  const _MesaLivreState({required this.numero});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: Colors.green.withOpacity(0.1),
              borderRadius: BorderRadius.circular(36),
              border: Border.all(
                color: Colors.green.withOpacity(0.3),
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
            'Disponível para novos clientes',
            style: TextStyle(
              color: _kTextSec.withOpacity(0.6),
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
            onPressed: () async {
              final garcomName = await showDialog<String>(
                context: context,
                builder: (context) => const _AbrirMesaDialog(),
              );

              if (garcomName == null) return; // Cancelado

              try {
                await ref.read(grillPdvProvider.notifier).abrirMesa(numero, nomeGarcom: garcomName);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Mesa aberta com sucesso!')),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Erro ao abrir mesa: $e')),
                  );
                }
              }
            },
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
      separatorBuilder: (_, __) => Divider(
        color: Colors.white.withOpacity(0.06),
        height: 1,
      ),
      itemBuilder: (context, index) {
        final item = itens[index];
        return _ComandaItemRow(item: item);
      },
    );
  }
}

class _ComandaItemRow extends StatelessWidget {
  final ItemComanda item;
  const _ComandaItemRow({required this.item});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Quantidade badge
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: _kBrasa.withOpacity(0.15),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _kBrasa.withOpacity(0.3), width: 1),
            ),
            child: Center(
              child: Text(
                '${item.quantidade}x',
                style: const TextStyle(
                  color: _kBrasa,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          
          // Foto do Item
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.05),
              borderRadius: BorderRadius.circular(8),
              image: item.imageUrl != null && item.imageUrl!.isNotEmpty
                  ? DecorationImage(
                      image: NetworkImage(item.imageUrl!),
                      fit: BoxFit.cover,
                    )
                  : null,
            ),
            child: item.imageUrl == null || item.imageUrl!.isEmpty
                ? const Icon(Icons.fastfood_outlined, size: 20, color: _kTextSec)
                : null,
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
          // Subtotal
          Text(
            _currencyFormat.format(item.subtotal),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _ComandaFooter extends StatelessWidget {
  final MesaModel mesa;
  final VoidCallback? onFinalizar;

  const _ComandaFooter({required this.mesa, this.onFinalizar});

  @override
  Widget build(BuildContext context) {
    final total = mesa.valorAtual;
    final isFechando = mesa.status == StatusMesa.fechando;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.25),
        border: const Border(
          top: BorderSide(color: Colors.white10, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Subtotais
          _TotalRow(
            label: 'Subtotal',
            valor: total,
            isMain: false,
          ),
          const SizedBox(height: 4),
          _TotalRow(
            label: 'Serviço (10%)',
            valor: total * 0.10,
            isMain: false,
          ),
          Container(
            margin: const EdgeInsets.symmetric(vertical: 10),
            height: 1,
            color: Colors.white.withOpacity(0.1),
          ),
          _TotalRow(
            label: 'TOTAL',
            valor: total * 1.10,
            isMain: true,
          ),
          const SizedBox(height: 16),

          // Botões Adicionar Item e Finalizar Pagamento
          Row(
            children: [
              Expanded(
                flex: 1,
                child: SizedBox(
                  height: 56,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white.withOpacity(0.1),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () {
                      showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (context) => GrillAddOrderSheet(mesaNumero: mesa.numero),
                      );
                    },
                    child: const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add_shopping_cart, size: 20, color: _kBrasa),
                        SizedBox(height: 2),
                        Text(
                          'Adicionar',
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
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 56,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          isFechando ? _kBrasa : _kBrasa.withOpacity(0.7),
                      foregroundColor: Colors.white,
                      elevation: isFechando ? 8 : 2,
                      shadowColor: _kBrasa.withOpacity(0.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: onFinalizar,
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
                              _currencyFormat.format(total * 1.10),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.white.withOpacity(0.85),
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

          // Formas de pagamento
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
            color: isMain ? _kBrasa : _kTextSec,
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
                ? _kBrasa.withOpacity(0.2)
                : (_hover ? Colors.white.withOpacity(0.08) : Colors.white.withOpacity(0.05)),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: _selected ? _kBrasa.withOpacity(0.6) : Colors.white.withOpacity(0.1),
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                widget.icon,
                size: 13,
                color: _selected ? _kBrasa : _kTextSec,
              ),
              const SizedBox(width: 4),
              Text(
                widget.label,
                style: TextStyle(
                  color: _selected ? _kBrasa : _kTextSec,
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

class _AbrirMesaDialog extends ConsumerStatefulWidget {
  const _AbrirMesaDialog();

  @override
  ConsumerState<_AbrirMesaDialog> createState() => _AbrirMesaDialogState();
}

class _AbrirMesaDialogState extends ConsumerState<_AbrirMesaDialog> {
  String? _selectedWaiter;

  @override
  Widget build(BuildContext context) {
    final membersAsync = ref.watch(membersProvider);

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
              border: Border.all(color: Colors.white.withOpacity(0.1), width: 1),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Abrir Mesa', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),
                
                membersAsync.when(
                  data: (members) {
                    final waiters = members.where((m) => m.role.toLowerCase() != 'client' && m.role.toLowerCase() != 'admin').toList();
                    return Theme(
                      data: Theme.of(context).copyWith(
                        canvasColor: const Color(0xFF1F2833),
                      ),
                      child: DropdownButtonFormField<String>(
                        value: _selectedWaiter,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          labelText: 'Selecione o Garçom',
                          labelStyle: TextStyle(color: _kTextSec.withOpacity(0.8)),
                          enabledBorder: const UnderlineInputBorder(
                            borderSide: BorderSide(color: _kTextSec),
                          ),
                          focusedBorder: const UnderlineInputBorder(
                            borderSide: BorderSide(color: _kBrasa),
                          ),
                        ),
                        items: [
                          const DropdownMenuItem<String>(
                            value: null,
                            child: Text('Nenhum', style: TextStyle(color: Colors.white)),
                          ),
                          ...waiters.map((w) => DropdownMenuItem<String>(
                            value: w.name,
                            child: Text(w.name, style: const TextStyle(color: Colors.white)),
                          )),
                        ],
                        onChanged: (val) {
                          setState(() {
                            _selectedWaiter = val;
                          });
                        },
                      ),
                    );
                  },
                  loading: () => const Padding(
                    padding: EdgeInsets.all(16.0),
                    child: Center(child: CircularProgressIndicator(color: _kBrasa)),
                  ),
                  error: (err, stack) => Text('Erro ao carregar garçons', style: const TextStyle(color: Colors.red)),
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
                      onPressed: () => Navigator.pop(context, _selectedWaiter ?? ''),
                      child: const Text('Abrir', style: TextStyle(color: _kBrasa, fontWeight: FontWeight.bold)),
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

