import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/autoflow_providers.dart';
import '../data/models.dart';
import '../widgets/common.dart';

/// Criação e edição de veículo.
class VehicleFormScreen extends ConsumerWidget {
  const VehicleFormScreen({super.key, this.vehicleId, this.initialType = 'car'});
  final String? vehicleId;
  final String initialType;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (vehicleId == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Novo veículo')),
        body: VehicleForm(initialType: initialType, onSaved: () => context.pop()),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Editar veículo')),
      body: AsyncView(
        ref.watch(vehicleDetailProvider(vehicleId!)),
        builder: (vehicle) => vehicle == null
            ? const EmptyState('Veículo não encontrado.')
            : VehicleForm(key: ValueKey(vehicle.id), vehicle: vehicle, onSaved: () => context.pop()),
      ),
    );
  }
}

/// Formulário reutilizado pelo onboarding.
class VehicleForm extends ConsumerStatefulWidget {
  const VehicleForm({super.key, this.vehicle, this.initialType = 'car', required this.onSaved});
  final AutoVehicle? vehicle;
  final String initialType;
  final VoidCallback onSaved;

  @override
  ConsumerState<VehicleForm> createState() => _VehicleFormState();
}

class _VehicleFormState extends ConsumerState<VehicleForm> {
  final _formKey = GlobalKey<FormState>();
  late final _vehicle = widget.vehicle;
  late final _name = TextEditingController(text: _vehicle?.name);
  late final _plate = TextEditingController(text: _vehicle?.plateOrChassis);
  late final _sourceName = TextEditingController(text: _vehicle?.sourceName);
  late final _fipe = TextEditingController(text: moneyInput(_vehicle?.fipeValue));
  late final _salePrice = TextEditingController(text: moneyInput(_vehicle?.salePrice));
  late final _notes = TextEditingController(text: _vehicle?.notes);

  late String _type = _vehicle?.vehicleType ?? widget.initialType;
  late String _status = _vehicle?.status ?? 'stock';
  late String? _sourceType = _vehicle?.sourceType;
  late String? _purchaseDate = _vehicle?.purchaseDate ?? (_vehicle == null ? isoDate(DateTime.now()) : null);
  late String? _saleDate = _vehicle?.saleDate;
  late String? _brandCode = _vehicle?.json['fipeBrandCode'] as String?;
  late String? _modelCode = _vehicle?.json['fipeModelCode'] as String?;
  late String? _yearCode = _vehicle?.json['fipeYearCode'] as String?;
  late String? _photoId = _vehicle?.photoStorageId;
  late String? _photoUrl = _vehicle?.photoUrl;
  Json? _suggestion;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (_photoId == null) _loadSuggestion();
  }

  @override
  void dispose() {
    for (final controller in [_name, _plate, _sourceName, _fipe, _salePrice, _notes]) {
      controller.dispose();
    }
    super.dispose();
  }

  /// Foto que outra revenda já enviou para o mesmo modelo FIPE.
  Future<void> _loadSuggestion() async {
    final brand = _brandCode, model = _modelCode;
    if (brand == null || model == null) return;
    try {
      final res = await ref.read(autoflowApiProvider).query(
          'vehicleModelPhotos:get', {'vehicleType': _type, 'fipeBrandCode': brand, 'fipeModelCode': model});
      if (mounted) setState(() => _suggestion = res == null ? null : asJson(res));
    } catch (_) {
      // Sugestão é opcional.
    }
  }

  Future<void> _selectYear(String yearCode) async {
    setState(() => _yearCode = yearCode);
    await guard(context, () async {
      final detail = await ref.read(autoflowApiProvider).fipeDetail(
          (vehicleType: _type, brandCode: _brandCode, modelCode: _modelCode), yearCode);
      if (!mounted) return;
      setState(() {
        final price = parseMoney(detail['price']?.toString() ?? '');
        if (price != null) _fipe.text = moneyInput(price);
        if (_name.text.isEmpty) _name.text = '${detail['brand'] ?? ''} ${detail['model'] ?? ''}'.trim();
      });
    });
  }

  Future<void> _pickPhoto() async {
    final id = await pickAndUpload(context, ref);
    if (id == null || !mounted) return;
    setState(() {
      _photoId = id;
      _photoUrl = null;
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final sold = _status == 'sold';
    final args = <String, dynamic>{
      'name': _name.text.trim(),
      'vehicleType': _type,
      'status': _status,
      'plateOrChassis': _plate.text.trim(),
      'sourceType': _sourceType ?? '',
      'sourceName': _sourceName.text.trim(),
      'purchaseDate': _purchaseDate ?? '',
      'saleDate': sold ? _saleDate ?? '' : '',
      'salePrice': sold ? parseMoney(_salePrice.text) ?? '' : '',
      'fipeValue': parseMoney(_fipe.text) ?? '',
      'fipeBrandCode': _brandCode ?? '',
      'fipeModelCode': _modelCode ?? '',
      'fipeYearCode': _yearCode ?? '',
      'notes': _notes.text.trim(),
      'photoStorageId': _photoId ?? '',
    };
    final api = ref.read(autoflowApiProvider);
    final current = widget.vehicle;
    final ok = await guard(
      context,
      () async => current == null
          ? await api.run('vehicles:create', args)
          : await api.run('vehicles:update', {'id': current.id, ...args}),
      success: 'Veículo salvo.',
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) widget.onSaved();
  }

  Widget _fipeDropdown(String label, FipeQuery query, String? value, ValueChanged<String> onChanged) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ref.watch(fipeOptionsProvider(query)).when(
            loading: () => const LinearProgressIndicator(),
            error: (e, _) => Text('Erro ao consultar a FIPE: ${errorMessage(e)}'),
            data: (options) {
              final codes = [for (final o in options) o['code'].toString()];
              return DropdownButtonFormField<String>(
                key: ValueKey('$label-${query.vehicleType}-${query.brandCode}-${query.modelCode}'),
                initialValue: codes.contains(value) ? value : null,
                isExpanded: true,
                decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
                items: [
                  for (final o in options)
                    DropdownMenuItem(
                      value: o['code'].toString(),
                      child: Text(o['name']?.toString() ?? '', overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => v == null ? null : onChanged(v),
              );
            },
          ),
    );
  }

  Widget _field(TextEditingController controller, String label, {int maxLines = 1, String? Function(String?)? validator}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        validator: validator,
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final suggestionUrl = _suggestion?['photoUrl'] as String?;
    const gap = SizedBox(height: 12);

    return Form(
      key: _formKey,
      child: PageList(
        children: [
          SegmentedButton<String>(
            segments: [
              for (final e in vehicleTypeLabels.entries) ButtonSegment(value: e.key, label: Text(e.value)),
            ],
            selected: {_type},
            onSelectionChanged: (s) => setState(() {
              _type = s.first;
              _brandCode = _modelCode = _yearCode = null;
              _suggestion = null;
            }),
          ),
          gap,
          Text('Consulta FIPE (opcional)', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          _fipeDropdown('Marca', (vehicleType: _type, brandCode: null, modelCode: null), _brandCode, (v) {
            setState(() {
              _brandCode = v;
              _modelCode = _yearCode = null;
              _suggestion = null;
            });
          }),
          if (_brandCode != null)
            _fipeDropdown('Modelo', (vehicleType: _type, brandCode: _brandCode, modelCode: null), _modelCode, (v) {
              setState(() {
                _modelCode = v;
                _yearCode = null;
                _suggestion = null;
              });
              _loadSuggestion();
            }),
          if (_brandCode != null && _modelCode != null)
            _fipeDropdown(
                'Ano/combustível', (vehicleType: _type, brandCode: _brandCode, modelCode: _modelCode), _yearCode, _selectYear),
          MoneyField(controller: _fipe, label: 'Valor FIPE'),
          const Divider(height: 32),
          _field(_name, 'Nome do veículo *', validator: (v) => (v?.trim().isEmpty ?? true) ? 'Obrigatório' : null),
          _field(_plate, 'Placa ou chassi'),
          DropdownButtonFormField<String>(
            initialValue: _sourceType,
            decoration: const InputDecoration(labelText: 'Origem', border: OutlineInputBorder()),
            items: [for (final e in sourceTypeLabels.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
            onChanged: (v) => setState(() => _sourceType = v),
          ),
          gap,
          _field(_sourceName, _sourceType == 'leilao' ? 'Leilão' : 'Fornecedor'),
          DateField(label: 'Data da compra', value: _purchaseDate, onChanged: (v) => setState(() => _purchaseDate = v)),
          gap,
          DropdownButtonFormField<String>(
            initialValue: _status,
            decoration: const InputDecoration(labelText: 'Status', border: OutlineInputBorder()),
            items: const [
              DropdownMenuItem(value: 'stock', child: Text('Em estoque')),
              DropdownMenuItem(value: 'sold', child: Text('Vendido')),
            ],
            onChanged: (v) => setState(() {
              _status = v ?? 'stock';
              if (_status == 'sold') _saleDate ??= isoDate(DateTime.now());
            }),
          ),
          gap,
          if (_status == 'sold') ...[
            DateField(label: 'Data da venda', value: _saleDate, onChanged: (v) => setState(() => _saleDate = v)),
            gap,
            MoneyField(controller: _salePrice, label: 'Valor da venda'),
            gap,
          ],
          _field(_notes, 'Observações', maxLines: 3),
          Row(
            children: [
              RemotePhoto(
                _photoUrl,
                width: 96,
                height: 72,
                icon: _photoId == null ? Icons.photo_camera_outlined : Icons.check,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton(onPressed: _pickPhoto, child: Text(_photoId == null ? 'Enviar foto' : 'Trocar foto')),
                    if (_photoId != null)
                      TextButton(
                        onPressed: () => setState(() => _photoId = _photoUrl = null),
                        child: const Text('Remover'),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (_photoId == null && suggestionUrl != null) ...[
            gap,
            Row(
              children: [
                RemotePhoto(suggestionUrl, width: 96, height: 72, icon: Icons.photo),
                const SizedBox(width: 12),
                const Expanded(child: Text('Foto sugerida para este modelo')),
                TextButton(
                  onPressed: () => setState(() {
                    _photoId = _suggestion!['photoStorageId'] as String;
                    _photoUrl = suggestionUrl;
                  }),
                  child: const Text('Usar'),
                ),
              ],
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saving ? null : _submit,
            child: _saving
                ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Salvar veículo'),
          ),
        ],
      ),
    );
  }
}
