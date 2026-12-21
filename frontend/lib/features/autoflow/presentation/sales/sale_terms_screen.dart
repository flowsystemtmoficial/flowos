import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/autoflow_providers.dart';
import '../../data/models.dart';
import '../../widgets/common.dart';

/// Renegocia total, entrada e parcelas em aberto. Parcelas pagas não mudam.
class SaleTermsScreen extends ConsumerWidget {
  const SaleTermsScreen(this.sale, {super.key});
  final AutoSale sale;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: const Text('Editar condições')),
        body: AsyncView(
          ref.watch(saleInstallmentsProvider(sale.id)),
          builder: (installments) => _TermsForm(sale: sale, installments: installments),
        ),
      );
}

class _Row {
  _Row(this.number, this.dueDate, num amount) : amount = TextEditingController(text: moneyInput(amount));
  final int number;
  String dueDate;
  final TextEditingController amount;
}

class _TermsForm extends ConsumerStatefulWidget {
  const _TermsForm({required this.sale, required this.installments});
  final AutoSale sale;
  final List<AutoInstallment> installments;

  @override
  ConsumerState<_TermsForm> createState() => _TermsFormState();
}

class _TermsFormState extends ConsumerState<_TermsForm> {
  final _formKey = GlobalKey<FormState>();
  late final List<AutoInstallment> _paid = widget.installments.where((i) => i.status == 'paid').toList();
  late final bool _entryPaid = _paid.any((i) => i.number == 0);
  late final _total = TextEditingController(text: moneyInput(widget.sale.totalAmount));
  late final _down = TextEditingController(
    text: moneyInput(_entryPaid ? _paid.firstWhere((i) => i.number == 0).expectedAmount : widget.sale.downPayment),
  );
  late final List<_Row> _rows = [
    for (final i in widget.installments)
      if (i.isOpen && i.number > 0) _Row(i.number, i.dueDate, i.expectedAmount),
  ];
  bool _saving = false;

  @override
  void dispose() {
    _total.dispose();
    _down.dispose();
    for (final row in _rows) {
      row.amount.dispose();
    }
    super.dispose();
  }

  num get _sum =>
      _paid.fold<num>(0, (s, i) => s + i.expectedAmount) +
      (_entryPaid ? 0 : parseMoney(_down.text) ?? 0) +
      _rows.fold<num>(0, (s, r) => s + (parseMoney(r.amount.text) ?? 0));

  void _addRow() {
    final numbers = [..._paid.map((i) => i.number), ..._rows.map((r) => r.number)];
    final next = numbers.fold<int>(0, (max, n) => n > max ? n : max) + 1;
    final base = _rows.isEmpty ? isoDate(DateTime.now()) : _rows.last.dueDate;
    setState(() => _rows.add(_Row(next, addMonths(base, 1), 0)));
  }

  /// Divide o saldo igualmente entre as parcelas em aberto.
  void _distribute() {
    if (_rows.isEmpty) return;
    final fixed = _paid.fold<num>(0, (s, i) => s + i.expectedAmount) + (_entryPaid ? 0 : parseMoney(_down.text) ?? 0);
    final cents = (((parseMoney(_total.text) ?? 0) - fixed) * 100).round();
    if (cents <= 0) return showMessage(context, 'Não há saldo para distribuir.');
    final base = cents ~/ _rows.length;
    setState(() {
      for (var i = 0; i < _rows.length; i++) {
        _rows[i].amount.text = moneyInput((i == _rows.length - 1 ? cents - base * (_rows.length - 1) : base) / 100);
      }
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final ok = await guard(
      context,
      () => ref.read(autoflowApiProvider).run('autoflow:saleTerms', {
        'saleId': widget.sale.id,
        'totalAmount': parseMoney(_total.text),
        'downPayment': parseMoney(_down.text) ?? 0,
        'installments': [
          for (final row in _rows)
            {'installmentNumber': row.number, 'dueDate': row.dueDate, 'expectedAmount': parseMoney(row.amount.text)},
        ],
      }),
      success: 'Condições atualizadas.',
    );
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
    } else {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final difference = (parseMoney(_total.text) ?? 0) - _sum;
    final matches = difference.abs() <= 0.01;
    const gap = SizedBox(height: 12);

    return Form(
      key: _formKey,
      child: PageList(
        children: [
          MoneyField(controller: _total, label: 'Valor total da venda', required: true, onChanged: (_) => setState(() {})),
          gap,
          _entryPaid
              ? InfoRow('Entrada (já paga)', formatCurrency(parseMoney(_down.text) ?? 0))
              : MoneyField(controller: _down, label: 'Entrada', onChanged: (_) => setState(() {})),
          gap,
          if (_paid.isNotEmpty)
            InfoRow('Já pago (${_paid.length})', formatCurrency(_paid.fold<num>(0, (s, i) => s + i.expectedAmount))),
          for (final row in _rows)
            Padding(
              key: ObjectKey(row),
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  SizedBox(width: 28, child: Text('${row.number}')),
                  Expanded(
                    child: DateField(
                      label: 'Vencimento',
                      value: row.dueDate,
                      clearable: false,
                      onChanged: (v) => setState(() => row.dueDate = v ?? row.dueDate),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: MoneyField(controller: row.amount, label: 'Valor', required: true, onChanged: (_) => setState(() {})),
                  ),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() => _rows.remove(row))),
                ],
              ),
            ),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton.icon(onPressed: _addRow, icon: const Icon(Icons.add), label: const Text('Parcela')),
              OutlinedButton(onPressed: _distribute, child: const Text('Dividir o saldo')),
            ],
          ),
          gap,
          Text(
            matches ? 'A soma confere com o total.' : 'Diferença para o total: ${formatCurrency(difference)}',
            style: TextStyle(color: matches ? null : Theme.of(context).colorScheme.error),
          ),
          gap,
          FilledButton(onPressed: _saving || !matches ? null : _save, child: const Text('Salvar condições')),
        ],
      ),
    );
  }
}
