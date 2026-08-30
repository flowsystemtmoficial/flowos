import 'package:flutter/material.dart';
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

  const PaymentSelection({this.id, required this.name, required this.type});
}

class GrillPaymentDialog extends StatefulWidget {
  final String title;
  final String subtitle;
  final double subtotal;
  final double serviceFee;
  final List<dynamic> paymentMethods;

  const GrillPaymentDialog({
    super.key,
    required this.title,
    required this.subtitle,
    required this.subtotal,
    required this.serviceFee,
    required this.paymentMethods,
  });

  @override
  State<GrillPaymentDialog> createState() => _GrillPaymentDialogState();
}

class _GrillPaymentDialogState extends State<GrillPaymentDialog> {
  int _selected = 0;

  double get total => widget.subtotal + widget.serviceFee;

  @override
  Widget build(BuildContext context) {
    final methods = widget.paymentMethods;
    final currency = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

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
            Text('TOTAL: ${currency.format(total)}',
                style: TextStyle(color: grillPrimary(context), fontSize: 22, fontWeight: FontWeight.w900)),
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
                          Navigator.pop(context, PaymentSelection(
                            id: m.id as String? ?? m['_id'] as String?,
                            name: m.name as String? ?? m['name']?.toString() ?? '',
                            type: m.type as String? ?? m['type']?.toString() ?? 'other',
                          ));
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
  List<dynamic> _rows = [];
  bool _loading = true;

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

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.query(_queryName, {'days': 30});
      setState(() {
        _rows = result as List<dynamic>? ?? [];
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
    }
  }

  String _formatRow(dynamic row) {
    if (row is! Map) return row.toString();
    final m = row as Map<String, dynamic>;
    return m.entries.map((e) => '${e.key}: ${e.value}').join(' · ');
  }

  @override
  Widget build(BuildContext context) {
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
      body: _loading
          ? Center(child: CircularProgressIndicator(color: grillPrimary(context)))
          : RefreshIndicator(
              onRefresh: _load,
              child: _rows.isEmpty
                  ? ListView(children: const [SizedBox(height: 200), Center(child: Text('Sem dados', style: TextStyle(color: _kTextSec)))])
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: _rows.length,
                      itemBuilder: (_, i) => Card(
                        color: const Color(0xFF1F2833),
                        child: ListTile(
                          title: Text(_formatRow(_rows[i]), style: const TextStyle(color: Colors.white, fontSize: 13)),
                        ),
                      ),
                    ),
            ),
    );
  }
}
