import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/autoflow_providers.dart';
import '../data/models.dart';
import '../widgets/common.dart';

class SaleFormScreen extends ConsumerStatefulWidget {
  const SaleFormScreen({super.key, this.preselectedVehicleId, this.preselectedClientId});
  final String? preselectedVehicleId;
  final String? preselectedClientId;

  @override
  ConsumerState<SaleFormScreen> createState() => _SaleFormScreenState();
}

class _SaleFormScreenState extends ConsumerState<SaleFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _clientName = TextEditingController();
  final _clientPhone = TextEditingController();
  final _clientEmail = TextEditingController();
  final _total = TextEditingController();
  final _down = TextEditingController();
  final _count = TextEditingController(text: '1');
  final _notes = TextEditingController();
  List<TextEditingController> _amounts = [];

  late String? _vehicleId = widget.preselectedVehicleId;
  late String? _clientId = widget.preselectedClientId;
  bool _newClient = false;
  String? _saleDate = isoDate(DateTime.now());
  String? _firstDueDate = addMonths(isoDate(DateTime.now()), 1);
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_clientName, _clientPhone, _clientEmail, _total, _down, _count, _notes, ..._amounts]) {
      c.dispose();
    }
    super.dispose();
  }

  num get _remaining => (((parseMoney(_total.text) ?? 0) - (parseMoney(_down.text) ?? 0)) * 100).round() / 100;
  int get _installmentCount => (int.tryParse(_count.text) ?? 0).clamp(0, 360);

  /// Recalcula os valores sugeridos (a última parcela fecha a soma).
  void _rebuildAmounts() {
    final count = _installmentCount;
    final cents = (_remaining * 100).round();
    for (final c in _amounts) {
      c.dispose();
    }
    setState(() {
      _amounts = [
        for (var i = 0; i < (cents > 0 ? count : 0); i++)
          TextEditingController(
            text: moneyInput((i == count - 1 ? cents - (cents ~/ count) * (count - 1) : cents ~/ count) / 100),
          ),
      ];
    });
  }

  num get _difference => _remaining - _amounts.fold<num>(0, (s, c) => s + (parseMoney(c.text) ?? 0));

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_amounts.isNotEmpty && _difference.abs() > 0.01) {
      return showMessage(context, 'A soma das parcelas deve ser igual ao saldo restante.');
    }
    setState(() => _saving = true);
    final ok = await guard(
      context,
      () => ref.read(autoflowApiProvider).run('vehicleSales:create', {
        'vehicleId': _vehicleId,
        if (_newClient)
          'newClient': {
            'name': _clientName.text.trim(),
            'phone': _clientPhone.text.trim(),
            'email': _clientEmail.text.trim(),
          }
        else
          'clientId': _clientId,
        'totalAmount': parseMoney(_total.text),
        'downPayment': parseMoney(_down.text) ?? 0,
        'installmentCount': _installmentCount,
        'firstDueDate': _firstDueDate,
        if (_amounts.isNotEmpty) 'installmentAmounts': [for (final c in _amounts) parseMoney(c.text)],
        'saleDate': _saleDate,
        'notes': _notes.text.trim(),
      }),
      success: 'Venda registrada.',
    );
    if (!mounted) return;
    if (ok) {
      context.pop();
    } else {
      setState(() => _saving = false);
    }
  }

  Widget _text(TextEditingController controller, String label, {bool required = false, int maxLines = 1}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: controller,
          maxLines: maxLines,
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
          validator: required ? (v) => (v?.trim().isEmpty ?? true) ? 'Obrigatório' : null : null,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final vehicles = ref.watch(vehiclesProvider);
    final clients = ref.watch(clientsProvider);
    const gap = SizedBox(height: 12);

    return Scaffold(
      appBar: AppBar(title: const Text('Registrar venda')),
      body: Form(
        key: _formKey,
        child: PageList(
          children: [
            AsyncView(
              vehicles,
              builder: (list) {
                // Veículo vindo do detalhe continua disponível mesmo se já marcado como vendido.
                final options = list.where((v) => v.status == 'stock' || v.id == widget.preselectedVehicleId).toList();
                return DropdownButtonFormField<String>(
                  initialValue: options.any((v) => v.id == _vehicleId) ? _vehicleId : null,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Veículo', border: OutlineInputBorder()),
                  items: [for (final v in options) DropdownMenuItem(value: v.id, child: Text(v.name))],
                  onChanged: (v) => _vehicleId = v,
                  validator: (v) => v == null ? 'Escolha o veículo' : null,
                );
              },
            ),
            gap,
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Cliente existente')),
                ButtonSegment(value: true, label: Text('Novo cliente')),
              ],
              selected: {_newClient},
              onSelectionChanged: (s) => setState(() => _newClient = s.first),
            ),
            gap,
            if (_newClient) ...[
              _text(_clientName, 'Nome do cliente', required: true),
              _text(_clientPhone, 'Telefone'),
              _text(_clientEmail, 'E-mail'),
            ] else ...[
              AsyncView(
                clients,
                builder: (list) => DropdownButtonFormField<String>(
                  initialValue: list.any((c) => c.id == _clientId) ? _clientId : null,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Cliente', border: OutlineInputBorder()),
                  items: [for (final c in list) DropdownMenuItem(value: c.id, child: Text(c.name))],
                  onChanged: (v) => _clientId = v,
                  validator: (v) => v == null ? 'Escolha o cliente' : null,
                ),
              ),
              gap,
            ],
            DateField(label: 'Data da venda', value: _saleDate, clearable: false, onChanged: (v) => setState(() => _saleDate = v)),
            gap,
            MoneyField(controller: _total, label: 'Valor total da venda', required: true, onChanged: (_) => _rebuildAmounts()),
            gap,
            MoneyField(controller: _down, label: 'Entrada', onChanged: (_) => _rebuildAmounts()),
            gap,
            TextFormField(
              controller: _count,
              keyboardType: TextInputType.number,
              onChanged: (_) => _rebuildAmounts(),
              decoration: const InputDecoration(labelText: 'Parcelas', border: OutlineInputBorder()),
              validator: (v) => int.tryParse(v ?? '') == null ? 'Informe um número' : null,
            ),
            gap,
            DateField(
              label: 'Vencimento da 1ª parcela',
              value: _firstDueDate,
              clearable: false,
              onChanged: (v) => setState(() => _firstDueDate = v),
            ),
            gap,
            for (var i = 0; i < _amounts.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: MoneyField(
                  key: ObjectKey(_amounts[i]),
                  controller: _amounts[i],
                  label: 'Parcela ${i + 1} · ${formatDate(addMonths(_firstDueDate!, i))}',
                  required: true,
                  onChanged: (_) => setState(() {}),
                ),
              ),
            if (_amounts.isNotEmpty && _difference.abs() > 0.01) ...[
              Text(
                'Diferença para o saldo: ${formatCurrency(_difference)}',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              gap,
            ],
            _text(_notes, 'Observações', maxLines: 3),
            FilledButton(onPressed: _saving ? null : _submit, child: const Text('Registrar venda')),
          ],
        ),
      ),
    );
  }
}
