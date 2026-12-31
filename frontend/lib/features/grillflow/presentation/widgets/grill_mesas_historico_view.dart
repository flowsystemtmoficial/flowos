import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/config/app_config.dart';
import '../grill_theme.dart';
import '../providers/grill_menu_provider.dart';
import '../providers/grill_pdv_config_provider.dart';
import '../providers/grill_sales_history_provider.dart';
import 'grill_product_image.dart';

const _kTextSec = Color(0xFFC5C6C7);
const _kSurface = Color(0xFF1F2833);

/// Histórico de mesas/vendas fechadas com edição.
class GrillMesasHistoricoView extends ConsumerStatefulWidget {
  const GrillMesasHistoricoView({super.key});

  @override
  ConsumerState<GrillMesasHistoricoView> createState() => _GrillMesasHistoricoViewState();
}

class _GrillMesasHistoricoViewState extends ConsumerState<GrillMesasHistoricoView> {
  final _currency = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
  final _date = DateFormat('dd/MM HH:mm');
  String? _selectedId;

  @override
  Widget build(BuildContext context) {
    final historyAsync = ref.watch(grillSalesHistoryProvider);
    final primary = ref.watch(appConfigProvider).primaryColor;
    final notifier = ref.read(grillSalesHistoryProvider.notifier);
    final isWide = MediaQuery.sizeOf(context).width >= 900;

    if (!isWide && _selectedId != null) {
      return _SaleEditorPanel(
        saleId: _selectedId!,
        onClose: () => setState(() => _selectedId = null),
      );
    }

    final listPane = Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Text(
                  'Histórico',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(width: 12),
                _FilterChip(
                  label: '7d',
                  selected: notifier.days == 7,
                  color: primary,
                  onTap: () => notifier.setFilter(days: 7),
                ),
                const SizedBox(width: 6),
                _FilterChip(
                  label: '30d',
                  selected: notifier.days == 30,
                  color: primary,
                  onTap: () => notifier.setFilter(days: 30),
                ),
                const SizedBox(width: 6),
                _FilterChip(
                  label: 'Mesas',
                  selected: notifier.modality == 'mesa',
                  color: primary,
                  onTap: () => notifier.setFilter(modality: 'mesa'),
                ),
                const SizedBox(width: 6),
                _FilterChip(
                  label: 'Tudo',
                  selected: notifier.modality == null,
                  color: primary,
                  onTap: () => notifier.setFilter(clearModality: true),
                ),
                IconButton(
                  tooltip: 'Atualizar',
                  onPressed: () => notifier.refreshQuiet(),
                  icon: const Icon(Icons.refresh, color: Colors.white54, size: 20),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: historyAsync.when(
            skipLoadingOnReload: true,
            loading: () => Center(child: CircularProgressIndicator(color: primary)),
            error: (e, _) => Center(
              child: Text('Erro: $e', style: const TextStyle(color: Colors.white70)),
            ),
            data: (sales) {
              if (sales.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.history, size: 64, color: Colors.white.withValues(alpha: 0.35)),
                      const SizedBox(height: 12),
                      Text(
                        'Nenhuma venda no período',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.7)),
                      ),
                    ],
                  ),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                itemCount: sales.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final sale = sales[index];
                  final selected = sale.id == _selectedId;
                  final cancelled = sale.status == 'cancelled';
                  return Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setState(() => _selectedId = sale.id),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: selected
                              ? primary.withValues(alpha: 0.16)
                              : Colors.white.withValues(alpha: 0.03),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: selected
                                ? primary.withValues(alpha: 0.55)
                                : Colors.white.withValues(alpha: 0.06),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: cancelled
                                    ? Colors.red.withValues(alpha: 0.15)
                                    : primary.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                cancelled ? Icons.cancel_outlined : Icons.table_restaurant,
                                color: cancelled ? Colors.redAccent : primary,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    sale.title,
                                    style: TextStyle(
                                      color: cancelled ? Colors.white54 : Colors.white,
                                      fontWeight: FontWeight.w700,
                                      decoration: cancelled ? TextDecoration.lineThrough : null,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    [
                                      if (sale.createdAt != null) _date.format(sale.createdAt!.toLocal()),
                                      sale.paymentMethodName ?? 'Sem pagamento',
                                      if (cancelled) 'Cancelada',
                                    ].join(' · '),
                                    style: const TextStyle(color: _kTextSec, fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              _currency.format(sale.total),
                              style: TextStyle(
                                color: cancelled ? Colors.white38 : Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );

    if (!isWide) return listPane;

    return Row(
      children: [
        Expanded(flex: 5, child: listPane),
        VerticalDivider(width: 1, color: Colors.white.withValues(alpha: 0.06)),
        Expanded(
          flex: 5,
          child: _selectedId == null
              ? const Center(
                  child: Text(
                    'Selecione uma venda para editar',
                    style: TextStyle(color: _kTextSec),
                  ),
                )
              : _SaleEditorPanel(
                  saleId: _selectedId!,
                  onClose: () => setState(() => _selectedId = null),
                ),
        ),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.2) : Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: selected ? color.withValues(alpha: 0.5) : Colors.white12),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : Colors.white60,
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _SaleEditorPanel extends ConsumerStatefulWidget {
  const _SaleEditorPanel({required this.saleId, required this.onClose});

  final String saleId;
  final VoidCallback onClose;

  @override
  ConsumerState<_SaleEditorPanel> createState() => _SaleEditorPanelState();
}

class _SaleEditorPanelState extends ConsumerState<_SaleEditorPanel> {
  final _currency = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
  GrillSaleRecord? _sale;
  List<GrillSaleItem> _items = [];
  final _discountCtrl = TextEditingController();
  final _feeCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  String? _paymentMethodId;
  String? _paymentMethodName;
  String? _paymentType;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _SaleEditorPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.saleId != widget.saleId) {
      _load();
    }
  }

  @override
  void dispose() {
    _discountCtrl.dispose();
    _feeCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final sale = await ref.read(grillSalesHistoryProvider.notifier).getSale(widget.saleId);
      _sale = sale;
      _items = List.of(sale.items);
      _discountCtrl.text = sale.discount.toStringAsFixed(2);
      _feeCtrl.text = sale.serviceFee.toStringAsFixed(2);
      _notesCtrl.text = sale.notes ?? '';
      _paymentMethodId = sale.paymentMethodId;
      _paymentMethodName = sale.paymentMethodName;
      _paymentType = sale.paymentType;
    } catch (e) {
      _error = e.toString();
    }
    if (mounted) setState(() => _loading = false);
  }

  double get _subtotal => _items.fold(0.0, (s, i) => s + i.subtotal);
  double get _discount => double.tryParse(_discountCtrl.text.replaceAll(',', '.')) ?? 0;
  double get _fee => double.tryParse(_feeCtrl.text.replaceAll(',', '.')) ?? 0;
  double get _total => (_subtotal + _fee - _discount).clamp(0, double.infinity);

  Future<void> _save() async {
    if (_sale == null || _sale!.status == 'cancelled') return;
    setState(() => _saving = true);
    try {
      await ref.read(grillSalesHistoryProvider.notifier).updateSale(
            saleId: widget.saleId,
            items: _items,
            serviceFee: _fee,
            discount: _discount,
            paymentMethodId: _paymentMethodId,
            paymentMethodName: _paymentMethodName,
            paymentType: _paymentType,
            isOnCredit: _paymentType == 'credit_account',
            notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Venda atualizada')),
        );
        await _load();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao salvar: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _cancel() async {
    final reasonCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _kSurface,
        title: const Text('Cancelar venda', style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: reasonCtrl,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            labelText: 'Motivo',
            labelStyle: TextStyle(color: _kTextSec),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Voltar')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancelar venda'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final reason = reasonCtrl.text.trim().isEmpty ? 'Cancelamento manual' : reasonCtrl.text.trim();
    try {
      await ref.read(grillSalesHistoryProvider.notifier).cancelSale(
            widget.saleId,
            reason: reason,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Venda cancelada')),
        );
        widget.onClose();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: $e')),
        );
      }
    }
  }

  Future<void> _addItems() async {
    final produtos = (ref.read(grillMenuProvider).valueOrNull ?? [])
        .where((p) => p.aVenda)
        .toList();
    if (produtos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cardápio vazio')),
      );
      return;
    }
    final selected = await showModalBottomSheet<Map<String, int>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _kSurface,
      builder: (ctx) => _HistoryProductPicker(produtos: produtos),
    );
    if (selected == null || selected.isEmpty) return;
    setState(() {
      for (final entry in selected.entries) {
        final p = produtos.firstWhere((x) => x.id == entry.key);
        final existing = _items.indexWhere((i) => i.menuItemId == p.id || i.productName == p.nome);
        if (existing >= 0) {
          _items[existing] = _items[existing].copyWith(
            quantity: _items[existing].quantity + entry.value,
          );
        } else {
          _items.add(GrillSaleItem(
            menuItemId: p.id,
            productName: p.nome,
            quantity: entry.value,
            unitPrice: p.preco,
            unitCost: p.custo,
          ));
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final primary = grillPrimary(context);
    final config = ref.watch(grillPdvConfigProvider).valueOrNull;
    final methods = config?.paymentMethods ?? const [];

    if (_loading) {
      return Center(child: CircularProgressIndicator(color: primary));
    }
    if (_error != null || _sale == null) {
      return Center(
        child: Text(_error ?? 'Venda não encontrada', style: const TextStyle(color: Colors.white70)),
      );
    }

    final cancelled = _sale!.status == 'cancelled';

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: Colors.white.withValues(alpha: 0.06))),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _sale!.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      cancelled ? 'Cancelada' : 'Editar venda fechada',
                      style: const TextStyle(color: _kTextSec, fontSize: 12),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: widget.onClose,
                icon: const Icon(Icons.close, color: Colors.white54),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ..._items.asMap().entries.map((entry) {
                final i = entry.key;
                final item = entry.value;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: SizedBox(
                          width: 40,
                          height: 40,
                          child: GrillProductImage(
                            imageUrl: () {
                              final menu = ref.watch(grillMenuProvider).valueOrNull ?? const <Produto>[];
                              for (final p in menu) {
                                if (p.nome == item.productName &&
                                    p.imageUrl != null &&
                                    p.imageUrl!.isNotEmpty) {
                                  return p.imageUrl;
                                }
                              }
                              return null;
                            }(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(item.productName, style: const TextStyle(color: Colors.white)),
                            Text(
                              _currency.format(item.unitPrice),
                              style: const TextStyle(color: _kTextSec, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      if (!cancelled) ...[
                        IconButton(
                          onPressed: () {
                            setState(() {
                              if (item.quantity <= 1) {
                                _items.removeAt(i);
                              } else {
                                _items[i] = item.copyWith(quantity: item.quantity - 1);
                              }
                            });
                          },
                          icon: const Icon(Icons.remove_circle_outline, color: Colors.white54, size: 20),
                        ),
                        Text('${item.quantity}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                        IconButton(
                          onPressed: () {
                            setState(() {
                              _items[i] = item.copyWith(quantity: item.quantity + 1);
                            });
                          },
                          icon: Icon(Icons.add_circle_outline, color: primary, size: 20),
                        ),
                      ] else
                        Text('${item.quantity}x', style: const TextStyle(color: Colors.white70)),
                      const SizedBox(width: 8),
                      Text(
                        _currency.format(item.subtotal),
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                );
              }),
              if (!cancelled)
                TextButton.icon(
                  onPressed: _addItems,
                  icon: Icon(Icons.add, color: primary),
                  label: Text('Adicionar item', style: TextStyle(color: primary)),
                ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _feeCtrl,
                      enabled: !cancelled,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'Serviço',
                        labelStyle: TextStyle(color: _kTextSec),
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _discountCtrl,
                      enabled: !cancelled,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'Desconto',
                        labelStyle: TextStyle(color: _kTextSec),
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (!cancelled && methods.isNotEmpty)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: methods.map((m) {
                    final selected = _paymentMethodId == m.id || _paymentMethodName == m.name;
                    return ChoiceChip(
                      label: Text(m.name),
                      selected: selected,
                      onSelected: (_) {
                        setState(() {
                          _paymentMethodId = m.id;
                          _paymentMethodName = m.name;
                          _paymentType = m.type;
                        });
                      },
                      selectedColor: primary.withValues(alpha: 0.3),
                      labelStyle: TextStyle(color: selected ? Colors.white : Colors.white70),
                      backgroundColor: Colors.white.withValues(alpha: 0.05),
                    );
                  }).toList(),
                ),
              const SizedBox(height: 12),
              TextField(
                controller: _notesCtrl,
                enabled: !cancelled,
                style: const TextStyle(color: Colors.white),
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Observações',
                  labelStyle: TextStyle(color: _kTextSec),
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.25),
            border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.06))),
          ),
          child: Column(
            children: [
              _totalRow('Subtotal', _subtotal),
              _totalRow('Serviço', _fee),
              _totalRow('Desconto', -_discount),
              const Divider(color: Colors.white12),
              _totalRow('Total', _total, bold: true),
              if (!cancelled) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _saving ? null : _cancel,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.redAccent,
                          side: const BorderSide(color: Colors.redAccent),
                        ),
                        child: const Text('Cancelar venda'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _saving ? null : _save,
                        style: ElevatedButton.styleFrom(backgroundColor: primary),
                        child: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Text('Salvar', style: TextStyle(color: Colors.white)),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _totalRow(String label, double value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Text(label, style: TextStyle(color: bold ? Colors.white : _kTextSec, fontWeight: bold ? FontWeight.w800 : FontWeight.w500)),
          const Spacer(),
          Text(
            _currency.format(value),
            style: TextStyle(color: Colors.white, fontWeight: bold ? FontWeight.w800 : FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _HistoryProductPicker extends StatefulWidget {
  const _HistoryProductPicker({required this.produtos});
  final List<Produto> produtos;

  @override
  State<_HistoryProductPicker> createState() => _HistoryProductPickerState();
}

class _HistoryProductPickerState extends State<_HistoryProductPicker> {
  final _qty = <String, int>{};

  @override
  Widget build(BuildContext context) {
    final primary = grillPrimary(context);
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.7,
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Adicionar itens', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: widget.produtos.length,
                itemBuilder: (context, index) {
                  final p = widget.produtos[index];
                  final q = _qty[p.id] ?? 0;
                  return ListTile(
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: SizedBox(
                        width: 40,
                        height: 40,
                        child: GrillProductImage(imageUrl: p.imageUrl),
                      ),
                    ),
                    title: Text(p.nome, style: const TextStyle(color: Colors.white)),
                    subtitle: Text(
                      NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$').format(p.preco),
                      style: const TextStyle(color: _kTextSec),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          onPressed: q <= 0
                              ? null
                              : () => setState(() => _qty[p.id] = q - 1),
                          icon: const Icon(Icons.remove, color: Colors.white54),
                        ),
                        Text('$q', style: const TextStyle(color: Colors.white)),
                        IconButton(
                          onPressed: () => setState(() => _qty[p.id] = q + 1),
                          icon: Icon(Icons.add, color: primary),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: primary),
                  onPressed: () {
                    final selected = Map<String, int>.fromEntries(
                      _qty.entries.where((e) => e.value > 0),
                    );
                    Navigator.pop(context, selected);
                  },
                  child: const Text('Confirmar', style: TextStyle(color: Colors.white)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
