import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/widgets/flow_header.dart';
import '../../../../core/network/convex_client.dart';
import '../grill_theme.dart';

const _kTextSec = Color(0xFFC5C6C7);

class PaymentSelection {
  final String? id;
  final String name;
  final String type;
  final double discount;

  const PaymentSelection({
    this.id,
    required this.name,
    required this.type,
    this.discount = 0,
  });
}

class GrillPaymentDialog extends StatefulWidget {
  final String title;
  final String subtitle;
  final double subtotal;
  final double serviceFee;
  final List<dynamic> paymentMethods;
  final bool allowDiscount;

  const GrillPaymentDialog({
    super.key,
    required this.title,
    required this.subtitle,
    required this.subtotal,
    required this.serviceFee,
    required this.paymentMethods,
    this.allowDiscount = true,
  });

  @override
  State<GrillPaymentDialog> createState() => _GrillPaymentDialogState();
}

class _GrillPaymentDialogState extends State<GrillPaymentDialog> {
  int _selected = 0;
  final _discountCtrl = TextEditingController();

  @override
  void dispose() {
    _discountCtrl.dispose();
    super.dispose();
  }

  double get _discount {
    final raw = _discountCtrl.text.trim().replaceAll(',', '.');
    return (double.tryParse(raw) ?? 0).clamp(0, double.infinity);
  }

  double get total {
    final t = widget.subtotal + widget.serviceFee - _discount;
    return t < 0 ? 0 : t;
  }

  @override
  Widget build(BuildContext context) {
    final methods = widget.paymentMethods;
    final currency = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
    final maxDiscount = widget.subtotal + widget.serviceFee;

    return Dialog(
      backgroundColor: const Color(0xFF1F2833),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
            Text(widget.subtitle, style: const TextStyle(color: _kTextSec)),
            const SizedBox(height: 16),
            Text('Subtotal: ${currency.format(widget.subtotal)}', style: const TextStyle(color: _kTextSec)),
            if (widget.serviceFee > 0)
              Text('Taxa: ${currency.format(widget.serviceFee)}', style: const TextStyle(color: _kTextSec)),
            if (widget.allowDiscount) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _discountCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                ],
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: 'Desconto (R\$)',
                  labelStyle: const TextStyle(color: _kTextSec),
                  hintText: '0,00',
                  hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.25)),
                  filled: true,
                  fillColor: Colors.black.withValues(alpha: 0.25),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: grillPrimary(context)),
                  ),
                ),
                onChanged: (_) => setState(() {}),
              ),
              if (_discount > maxDiscount + 0.001)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Desconto maior que o total — será limitado.',
                    style: TextStyle(color: Colors.orangeAccent.withValues(alpha: 0.9), fontSize: 12),
                  ),
                ),
            ],
            if (_discount > 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Desconto: -${currency.format(_discount.clamp(0, maxDiscount))}',
                  style: const TextStyle(color: Colors.lightGreenAccent),
                ),
              ),
            const SizedBox(height: 8),
            Text(
              'TOTAL: ${currency.format(total)}',
              style: TextStyle(color: grillPrimary(context), fontSize: 22, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 16),
            if (methods.isEmpty)
              const Text('Nenhuma forma cadastrada', style: TextStyle(color: Colors.orange))
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: List.generate(methods.length, (i) {
                  final m = methods[i];
                  final name = m.name as String? ?? m['name']?.toString() ?? '';
                  final selected = _selected == i;
                  return ChoiceChip(
                    label: Text(name),
                    selected: selected,
                    onSelected: (_) => setState(() => _selected = i),
                    selectedColor: grillPrimary(context).withValues(alpha: 0.3),
                  );
                }),
              ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
                ElevatedButton(
                  onPressed: methods.isEmpty
                      ? null
                      : () {
                          final m = methods[_selected];
                          final disc = _discount.clamp(0, maxDiscount).toDouble();
                          Navigator.pop(
                            context,
                            PaymentSelection(
                              id: m.id as String? ?? m['_id'] as String?,
                              name: m.name as String? ?? m['name']?.toString() ?? '',
                              type: m.type as String? ?? m['type']?.toString() ?? 'other',
                              discount: disc,
                            ),
                          );
                        },
                  style: ElevatedButton.styleFrom(backgroundColor: grillPrimary(context)),
                  child: const Text('Confirmar'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Tela genérica de relatório PDV
class GrillReportDetailScreen extends ConsumerStatefulWidget {
  final String reportType;
  final String title;

  const GrillReportDetailScreen({super.key, required this.reportType, required this.title});

  @override
  ConsumerState<GrillReportDetailScreen> createState() => _GrillReportDetailScreenState();
}

class _GrillReportDetailScreenState extends ConsumerState<GrillReportDetailScreen> {
  static final _currency = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
  static final _date = DateFormat('dd/MM/yyyy HH:mm');

  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;
  String? _error;
  int _days = 30;

  String get _queryName {
    const map = {
      'sales': 'grill:reports:sales',
      'byProduct': 'grill:reports:byProduct',
      'cancellations': 'grill:reports:cancellations',
      'abc': 'grill:reports:abc',
      'salesMap': 'grill:reports:salesMap',
      'employeeFees': 'grill:reports:employeeFees',
      'cashRegister': 'grill:reports:cashRegister',
      'payments': 'grill:reports:payments',
      'products': 'grill:reports:products',
      'delivery': 'grill:reports:delivery',
    };
    return map[widget.reportType] ?? 'grill:reports:sales';
  }

  bool get _usesDays =>
      widget.reportType != 'products' &&
      widget.reportType != 'cashRegister' &&
      widget.reportType != 'cancellations';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final convex = ref.read(convexClientProvider);
      final args = <String, dynamic>{};
      if (_usesDays) args['days'] = _days;
      final result = await convex.query(_queryName, args);
      final list = (result as List<dynamic>? ?? [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      if (!mounted) return;
      setState(() {
        _rows = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  dynamic _val(Map<String, dynamic> m, List<String> keys) {
    for (final k in keys) {
      if (m.containsKey(k) && m[k] != null) return m[k];
    }
    return null;
  }

  String _money(dynamic v) {
    if (v == null) return '—';
    final n = v is num ? v.toDouble() : double.tryParse('$v');
    if (n == null) return '$v';
    return _currency.format(n);
  }

  String _fmtDate(dynamic v) {
    if (v == null) return '—';
    if (v is num) return _date.format(DateTime.fromMillisecondsSinceEpoch(v.toInt()).toLocal());
    final parsed = DateTime.tryParse('$v');
    if (parsed != null) return _date.format(parsed.toLocal());
    return '$v';
  }

  String _dowLabel(dynamic v) {
    const names = ['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb'];
    final i = (v is num) ? v.toInt() : int.tryParse('$v');
    if (i == null || i < 0 || i > 6) return '$v';
    return names[i];
  }

  String _titleFor(Map<String, dynamic> m) {
    switch (widget.reportType) {
      case 'sales':
        final dayRaw = _val(m, ['day', 'Day']);
        String dayLabel = '$dayRaw';
        if (dayRaw != null) {
          final parsed = DateTime.tryParse('$dayRaw');
          if (parsed != null) {
            dayLabel = DateFormat('dd/MM/yyyy').format(parsed.toLocal());
          } else if ('$dayRaw'.length >= 10) {
            dayLabel = '$dayRaw'.substring(0, 10);
          }
        }
        final modality = _val(m, ['modality']) ?? 'venda';
        return '$dayLabel · $modality';
      case 'byProduct':
      case 'abc':
        return '${_val(m, ['product_name', 'productName', 'nome']) ?? 'Produto'}';
      case 'cancellations':
        return '${_val(m, ['reason']) ?? 'Cancelamento'}';
      case 'salesMap':
        return '${_dowLabel(_val(m, ['dow']))} · ${_val(m, ['hour'])}h';
      case 'employeeFees':
        return '${_val(m, ['closed_by', 'closedBy']) ?? 'Funcionário'}';
      case 'cashRegister':
        return 'Caixa · ${_fmtDate(_val(m, ['closedAt', 'closed_at', 'openedAt', 'opened_at']))}';
      case 'payments':
        return '${_val(m, ['payment_method_name', 'paymentMethodName']) ?? 'Pagamento'}';
      case 'products':
        return '${_val(m, ['nome', 'name']) ?? 'Produto'}';
      case 'delivery':
        return '${_val(m, ['status']) ?? 'Status'}';
      default:
        return m.values.take(2).join(' · ');
    }
  }

  String _subtitleFor(Map<String, dynamic> m) {
    switch (widget.reportType) {
      case 'sales':
        return '${_val(m, ['count']) ?? 0} vendas · ${_money(_val(m, ['total']))}';
      case 'byProduct':
        return '${_val(m, ['qty', 'quantity']) ?? 0} un. · ${_money(_val(m, ['revenue', 'total']))}';
      case 'abc':
        return '${_money(_val(m, ['revenue']))} · ${_val(m, ['cumulativePct']) ?? 0}% acumulado';
      case 'cancellations':
        return '${_money(_val(m, ['amount', 'total']))} · ${_val(m, ['cancelled_by', 'cancelledBy']) ?? ''} · ${_fmtDate(_val(m, ['createdAt', 'created_at']))}';
      case 'salesMap':
        return '${_val(m, ['count']) ?? 0} vendas · ${_money(_val(m, ['total']))}';
      case 'employeeFees':
        return '${_val(m, ['sales_count', 'salesCount']) ?? 0} vendas · ${_money(_val(m, ['total']))}';
      case 'cashRegister':
        return 'Inicial ${_money(_val(m, ['initialBalance', 'initial_balance']))} · Final ${_money(_val(m, ['currentBalance', 'current_balance']))}';
      case 'payments':
        return '${_val(m, ['payment_type', 'paymentType']) ?? ''} · ${_val(m, ['count']) ?? 0}x · ${_money(_val(m, ['total']))}';
      case 'products':
        return '${_val(m, ['categoria', 'category']) ?? ''} · ${_money(_val(m, ['preco', 'price']))} · Est. ${_val(m, ['estoqueAtual', 'estoque_atual']) ?? 0}';
      case 'delivery':
        return '${_val(m, ['count']) ?? 0} pedidos · ${_money(_val(m, ['total']))}';
      default:
        return m.entries.skip(1).take(3).map((e) => '${e.key}: ${e.value}').join(' · ');
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = grillPrimary(context);
    return Scaffold(
      backgroundColor: const Color(0xFF0B0C10),
      appBar: FlowHeader(
        title: widget.title,
        icon: Icons.analytics_outlined,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white70),
          onPressed: () => context.pop(),
        ),
      ),
      body: Column(
        children: [
          if (_usesDays)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  for (final d in [7, 30, 90]) ...[
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text('${d}d'),
                        selected: _days == d,
                        onSelected: (_) {
                          setState(() => _days = d);
                          _load();
                        },
                        selectedColor: primary.withValues(alpha: 0.3),
                        labelStyle: TextStyle(
                          color: _days == d ? Colors.white : Colors.white70,
                          fontSize: 12,
                        ),
                        backgroundColor: Colors.white.withValues(alpha: 0.05),
                      ),
                    ),
                  ],
                  const Spacer(),
                  IconButton(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh, color: Colors.white54, size: 20),
                  ),
                ],
              ),
            ),
          Expanded(
            child: _loading
                ? Center(child: CircularProgressIndicator(color: primary))
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.error_outline, color: Colors.redAccent, size: 40),
                              const SizedBox(height: 12),
                              Text(
                                'Falha ao carregar relatório',
                                style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 8),
                              Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: _kTextSec, fontSize: 12)),
                              const SizedBox(height: 16),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(backgroundColor: primary),
                                onPressed: _load,
                                child: const Text('Tentar novamente', style: TextStyle(color: Colors.white)),
                              ),
                            ],
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _load,
                        color: primary,
                        child: _rows.isEmpty
                            ? ListView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                children: const [
                                  SizedBox(height: 160),
                                  Center(
                                    child: Text(
                                      'Sem dados no período',
                                      style: TextStyle(color: _kTextSec),
                                    ),
                                  ),
                                ],
                              )
                            : ListView.separated(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                                itemCount: _rows.length,
                                separatorBuilder: (_, __) => const SizedBox(height: 8),
                                itemBuilder: (_, i) {
                                  final row = _rows[i];
                                  return Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF1F2833),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _titleFor(row),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          _subtitleFor(row),
                                          style: const TextStyle(color: _kTextSec, fontSize: 12),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                      ),
          ),
        ],
      ),
    );
  }
}
