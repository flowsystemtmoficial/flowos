import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../data/autoflow_providers.dart';

class VehicleFormScreen extends ConsumerStatefulWidget {
  const VehicleFormScreen({super.key});

  @override
  ConsumerState<VehicleFormScreen> createState() => _VehicleFormScreenState();
}

class _VehicleFormScreenState extends ConsumerState<VehicleFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _plateController = TextEditingController();
  final _notesController = TextEditingController();

  String _vehicleType = 'car';
  String? _brandCode;
  String? _brandName;
  String? _modelCode;
  String? _modelName;
  String? _yearCode;
  num? _fipeValue;
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _plateController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickFipeDetail() async {
    if (_brandCode == null || _modelCode == null || _yearCode == null) return;
    final detail = await ref.read(fipeDetailProvider((
      vehicleType: _vehicleType,
      brandCode: _brandCode!,
      modelCode: _modelCode!,
      yearCode: _yearCode!,
    )).future);
    if (detail == null) return;
    setState(() {
      final price = detail['price']?.toString() ?? '';
      final numeric = double.tryParse(
        price.replaceAll('R\$', '').replaceAll('.', '').replaceAll(',', '.').trim(),
      );
      _fipeValue = numeric;
      if (_nameController.text.isEmpty) {
        _nameController.text = '${detail['brand'] ?? _brandName ?? ''} ${detail['model'] ?? _modelName ?? ''}'.trim();
      }
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final api = ref.read(autoflowApiProvider);
      await api.createVehicle({
        'name': _nameController.text.trim(),
        'vehicleType': _vehicleType,
        'plateOrChassis': _plateController.text.trim().isEmpty ? null : _plateController.text.trim(),
        'fipeBrandCode': _brandCode,
        'fipeModelCode': _modelCode,
        'fipeYearCode': _yearCode,
        'fipeValue': _fipeValue,
        'notes': _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
      });
      ref.invalidate(vehiclesProvider);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao salvar: $e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final brandsAsync = ref.watch(fipeBrandsProvider(_vehicleType));

    return Scaffold(
      appBar: AppBar(title: const Text('Novo veículo')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'car', label: Text('Carro'), icon: Icon(Icons.directions_car)),
                ButtonSegment(value: 'motorcycle', label: Text('Moto'), icon: Icon(Icons.two_wheeler)),
                ButtonSegment(value: 'truck', label: Text('Caminhão'), icon: Icon(Icons.local_shipping)),
              ],
              selected: {_vehicleType},
              onSelectionChanged: (s) => setState(() {
                _vehicleType = s.first;
                _brandCode = null;
                _modelCode = null;
                _yearCode = null;
              }),
            ),
            const SizedBox(height: 16),
            Text('Consulta FIPE (opcional)', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            brandsAsync.when(
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text('Erro ao carregar marcas FIPE: $e'),
              data: (brands) => DropdownButtonFormField<String>(
                value: _brandCode,
                decoration: const InputDecoration(labelText: 'Marca', border: OutlineInputBorder()),
                items: brands
                    .map((b) => DropdownMenuItem(
                          value: b['code']?.toString(),
                          child: Text(b['name']?.toString() ?? ''),
                        ))
                    .toList(),
                onChanged: (value) => setState(() {
                  _brandCode = value;
                  _brandName = brands.firstWhere((b) => b['code'].toString() == value, orElse: () => {})['name']?.toString();
                  _modelCode = null;
                  _yearCode = null;
                }),
              ),
            ),
            const SizedBox(height: 12),
            if (_brandCode != null)
              Consumer(
                builder: (context, ref, _) {
                  final modelsAsync = ref.watch(fipeModelsProvider((vehicleType: _vehicleType, brandCode: _brandCode!)));
                  return modelsAsync.when(
                    loading: () => const LinearProgressIndicator(),
                    error: (e, _) => Text('Erro ao carregar modelos: $e'),
                    data: (models) => DropdownButtonFormField<String>(
                      value: _modelCode,
                      decoration: const InputDecoration(labelText: 'Modelo', border: OutlineInputBorder()),
                      items: models
                          .map((m) => DropdownMenuItem(
                                value: m['code']?.toString(),
                                child: Text(m['name']?.toString() ?? '', overflow: TextOverflow.ellipsis),
                              ))
                          .toList(),
                      onChanged: (value) => setState(() {
                        _modelCode = value;
                        _modelName = models.firstWhere((m) => m['code'].toString() == value, orElse: () => {})['name']?.toString();
                        _yearCode = null;
                      }),
                    ),
                  );
                },
              ),
            const SizedBox(height: 12),
            if (_brandCode != null && _modelCode != null)
              Consumer(
                builder: (context, ref, _) {
                  final yearsAsync = ref.watch(fipeYearsProvider((vehicleType: _vehicleType, brandCode: _brandCode!, modelCode: _modelCode!)));
                  return yearsAsync.when(
                    loading: () => const LinearProgressIndicator(),
                    error: (e, _) => Text('Erro ao carregar anos: $e'),
                    data: (years) => DropdownButtonFormField<String>(
                      value: _yearCode,
                      decoration: const InputDecoration(labelText: 'Ano/Combustível', border: OutlineInputBorder()),
                      items: years
                          .map((y) => DropdownMenuItem(
                                value: y['code']?.toString(),
                                child: Text(y['name']?.toString() ?? ''),
                              ))
                          .toList(),
                      onChanged: (value) {
                        setState(() => _yearCode = value);
                        _pickFipeDetail();
                      },
                    ),
                  );
                },
              ),
            if (_fipeValue != null) ...[
              const SizedBox(height: 8),
              Text('Valor FIPE: ${_fipeValue!.toStringAsFixed(2)}', style: Theme.of(context).textTheme.titleMedium),
            ],
            const Divider(height: 32),
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Nome/descrição do veículo *', border: OutlineInputBorder()),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Obrigatório' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _plateController,
              decoration: const InputDecoration(labelText: 'Placa ou chassi', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notesController,
              decoration: const InputDecoration(labelText: 'Observações', border: OutlineInputBorder()),
              maxLines: 3,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _submit,
              child: _saving ? const CircularProgressIndicator() : const Text('Salvar veículo'),
            ),
          ],
        ),
      ),
    );
  }
}
