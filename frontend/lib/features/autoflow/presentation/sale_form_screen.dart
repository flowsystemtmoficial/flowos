import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../data/autoflow_providers.dart';

class SaleFormScreen extends ConsumerStatefulWidget {
  const SaleFormScreen({super.key, this.preselectedVehicleId});
  final String? preselectedVehicleId;

  @override
  ConsumerState<SaleFormScreen> createState() => _SaleFormScreenState();
}

class _SaleFormScreenState extends ConsumerState<SaleFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _totalController = TextEditingController();
  final _downPaymentController = TextEditingController(text: '0');
  final _installmentsController = TextEditingController(text: '1');

  String? _vehicleId;
  String? _clientId;
  DateTime _firstDueDate = DateTime.now().add(const Duration(days: 30));
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _vehicleId = widget.preselectedVehicleId;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_vehicleId == null || _clientId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Selecione veículo e cliente.')));
      return;
    }
    setState(() => _saving = true);
    try {
      final api = ref.read(autoflowApiProvider);
      final sale = await api.createSale({
        'vehicleId': _vehicleId,
        'clientId': _clientId,
        'totalAmount': double.parse(_totalController.text.replaceAll(',', '.')),
        'downPayment': double.tryParse(_downPaymentController.text.replaceAll(',', '.')) ?? 0,
        'installmentCount': int.parse(_installmentsController.text),
        'firstDueDate': _firstDueDate.toIso8601String().substring(0, 10),
      });
      ref.invalidate(vehiclesProvider);
      ref.invalidate(salesProvider);
      if (mounted) context.pushReplacement('/autoflow/vendas/${sale['_id']}');
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao registrar venda: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vehiclesAsync = ref.watch(vehiclesProvider('stock'));
    final clientsAsync = ref.watch(clientsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Registrar venda')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            vehiclesAsync.when(
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text('Erro: $e'),
              data: (vehicles) => DropdownButtonFormField<String>(
                value: _vehicleId,
                decoration: const InputDecoration(labelText: 'Veículo *', border: OutlineInputBorder()),
                items: vehicles.map((v) => DropdownMenuItem(value: v.id, child: Text(v.name))).toList(),
                onChanged: (v) => setState(() => _vehicleId = v),
                validator: (v) => v == null ? 'Obrigatório' : null,
              ),
            ),
            const SizedBox(height: 12),
            clientsAsync.when(
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text('Erro: $e'),
              data: (clients) => DropdownButtonFormField<String>(
                value: _clientId,
                decoration: const InputDecoration(labelText: 'Cliente *', border: OutlineInputBorder()),
                items: clients.map((c) => DropdownMenuItem(value: c.id, child: Text(c.name))).toList(),
                onChanged: (v) => setState(() => _clientId = v),
                validator: (v) => v == null ? 'Obrigatório' : null,
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _totalController,
              decoration: const InputDecoration(labelText: 'Valor total da venda (R\$) *', border: OutlineInputBorder()),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              validator: (v) => (v == null || double.tryParse(v.replaceAll(',', '.')) == null) ? 'Valor inválido' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _downPaymentController,
              decoration: const InputDecoration(labelText: 'Entrada (R\$)', border: OutlineInputBorder()),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _installmentsController,
              decoration: const InputDecoration(labelText: 'Número de parcelas *', border: OutlineInputBorder()),
              keyboardType: TextInputType.number,
              validator: (v) => (v == null || int.tryParse(v) == null || int.parse(v) < 1) ? 'Inválido' : null,
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Primeira parcela vence em'),
              subtitle: Text('${_firstDueDate.day}/${_firstDueDate.month}/${_firstDueDate.year}'),
              trailing: const Icon(Icons.calendar_today),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _firstDueDate,
                  firstDate: DateTime.now(),
                  lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
                );
                if (picked != null) setState(() => _firstDueDate = picked);
              },
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _submit,
              child: _saving ? const CircularProgressIndicator() : const Text('Confirmar venda'),
            ),
          ],
        ),
      ),
    );
  }
}
