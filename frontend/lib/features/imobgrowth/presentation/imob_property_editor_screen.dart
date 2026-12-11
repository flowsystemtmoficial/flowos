import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'imob_shell.dart';

/// Cadastro/edição de imóvel. [propertyId] nulo = novo imóvel.
class ImobPropertyEditorScreen extends ConsumerStatefulWidget {
  final String? propertyId;
  final ImobProperty? initial;
  const ImobPropertyEditorScreen({super.key, this.propertyId, this.initial});

  @override
  ConsumerState<ImobPropertyEditorScreen> createState() => _EditorState();
}

class _EditorState extends ConsumerState<ImobPropertyEditorScreen> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _price = TextEditingController();
  final _condo = TextEditingController();
  final _iptu = TextEditingController();
  final _area = TextEditingController();
  final _bedrooms = TextEditingController();
  final _suites = TextEditingController();
  final _bathrooms = TextEditingController();
  final _parking = TextEditingController();
  final _neighborhood = TextEditingController();
  final _city = TextEditingController();
  final _state = TextEditingController();
  final _address = TextEditingController();
  final _description = TextEditingController();
  String _purpose = 'sale';
  String _type = 'apartment';
  String _status = 'available';
  bool _featured = false;
  List<String> _photos = [];
  bool _loading = false;
  bool _saving = false;
  int _uploading = 0;

  bool get _isNew => widget.propertyId == null;

  @override
  void initState() {
    super.initState();
    if (widget.initial != null) {
      _fill(widget.initial!);
    } else if (!_isNew) {
      _load();
    }
  }

  @override
  void dispose() {
    for (final c in [
      _title, _price, _condo, _iptu, _area, _bedrooms, _suites, _bathrooms,
      _parking, _neighborhood, _city, _state, _address, _description,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final list = await ref.read(imobPropertiesProvider.future);
      final p = list.where((e) => e.id == widget.propertyId).firstOrNull;
      if (p != null) _fill(p);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _n(num v) => v == 0 ? '' : (v % 1 == 0 ? v.toInt().toString() : v.toString().replaceAll('.', ','));

  void _fill(ImobProperty p) {
    _title.text = p.title;
    _price.text = _n(p.price);
    _condo.text = _n(p.condoFee);
    _iptu.text = _n(p.iptu);
    _area.text = _n(p.areaM2);
    _bedrooms.text = _n(p.bedrooms);
    _suites.text = _n(p.suites);
    _bathrooms.text = _n(p.bathrooms);
    _parking.text = _n(p.parkingSpots);
    _neighborhood.text = p.neighborhood ?? '';
    _city.text = p.city ?? '';
    _state.text = p.state ?? '';
    _address.text = p.address ?? '';
    _description.text = p.description ?? '';
    _purpose = p.purpose;
    _type = kImobTypes.containsKey(p.propertyType) ? p.propertyType : 'other';
    _status = p.status;
    _featured = p.featured;
    _photos = [...p.photoUrls];
    if (mounted) setState(() {});
  }

  /// Aceita "450.000", "450000", "72,5" e "72.5".
  double _num(TextEditingController c) {
    var s = c.text.trim();
    if (s.contains(',')) {
      s = s.replaceAll('.', '').replaceAll(',', '.');
    } else if (RegExp(r'^\d+\.\d{1,2}$').hasMatch(s)) {
      // ponto como decimal (ex.: 72.5)
    } else {
      s = s.replaceAll('.', '');
    }
    return double.tryParse(s) ?? 0;
  }

  Future<void> _pickPhotos() async {
    final files = await ImagePicker().pickMultiImage(maxWidth: 2000, imageQuality: 82);
    if (files.isEmpty) return;
    setState(() => _uploading += files.length);
    final repo = ref.read(imobGrowthRepositoryProvider);
    for (final f in files) {
      try {
        final url = await repo.uploadImage(await f.readAsBytes(), f.name);
        if (mounted) setState(() => _photos.add(url));
      } catch (e) {
        if (mounted) imobSnack(context, 'Falha ao enviar ${f.name}: $e', error: true);
      } finally {
        if (mounted) setState(() => _uploading--);
      }
    }
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    if (_uploading > 0) {
      imobSnack(context, 'Aguarde o envio das fotos terminar.');
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(imobGrowthRepositoryProvider).saveProperty(
        {
          'title': _title.text.trim(),
          'purpose': _purpose,
          'propertyType': _type,
          'status': _status,
          'featured': _featured,
          'price': _num(_price),
          'condoFee': _num(_condo),
          'iptu': _num(_iptu),
          'areaM2': _num(_area),
          'bedrooms': _num(_bedrooms).round(),
          'suites': _num(_suites).round(),
          'bathrooms': _num(_bathrooms).round(),
          'parkingSpots': _num(_parking).round(),
          'neighborhood': _neighborhood.text.trim(),
          'city': _city.text.trim(),
          'state': _state.text.trim(),
          'address': _address.text.trim(),
          'description': _description.text.trim(),
          'photoUrls': _photos,
        },
        id: widget.propertyId,
        tenantSlug: ref.read(imobActingTenantSlugProvider),
      );
      ref.invalidate(imobPropertiesProvider);
      if (!mounted) return;
      imobSnack(context, _isNew ? 'Imóvel cadastrado e publicado no site.' : 'Imóvel atualizado.');
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/imobgrowth/imoveis');
      }
    } catch (e) {
      if (mounted) imobSnack(context, '$e'.replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _section(String title, List<Widget> children) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: kImobSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: kImobBorder),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: imobText(14, weight: FontWeight.w800)),
          const SizedBox(height: 12),
          ...children,
        ]),
      );

  Widget _field(TextEditingController c, String label,
      {String? prefix, String? suffix, bool number = false, int maxLines = 1, String? Function(String?)? validator}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextFormField(
        controller: c,
        maxLines: maxLines,
        validator: validator,
        style: imobText(14),
        keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : null,
        inputFormatters: number ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))] : null,
        decoration: imobInput(label, prefix: prefix, suffix: suffix),
      ),
    );
  }

  Widget _row(List<Widget> children) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(child: children[i]),
          ],
        ],
      );

  Widget _dropdown(String label, String value, Map<String, String> options, ValueChanged<String> onChanged) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: DropdownButtonFormField<String>(
          initialValue: value,
          isExpanded: true,
          dropdownColor: kImobSurfaceAlt,
          style: imobText(14),
          decoration: imobInput(label),
          items: [for (final e in options.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
          onChanged: (v) => onChanged(v ?? value),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final accent = imobAccent(ref);
    return Scaffold(
      backgroundColor: kImobBg,
      appBar: imobAppBar(_isNew ? 'Novo imóvel' : 'Editar imóvel', actions: [
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: FilledButton(
            style: FilledButton.styleFrom(backgroundColor: accent),
            onPressed: _saving || _loading ? null : _save,
            child: _saving
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Salvar'),
          ),
        ),
      ]),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _form,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 48),
                    children: [
                      _section('Fotos', [
                        Text('A primeira foto é a capa. Segure e arraste para reordenar.',
                            style: imobText(12, color: kImobTextSec)),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 110,
                          child: ReorderableListView(
                            scrollDirection: Axis.horizontal,
                            buildDefaultDragHandles: true,
                            onReorderItem: (o, n) => setState(() {
                              _photos.insert(n, _photos.removeAt(o));
                            }),
                            footer: _AddPhotoTile(
                              accent: accent,
                              uploading: _uploading,
                              onTap: _uploading > 0 ? null : _pickPhotos,
                            ),
                            children: [
                              for (var i = 0; i < _photos.length; i++)
                                _PhotoTile(
                                  key: ValueKey('${_photos[i]}#$i'),
                                  url: _photos[i],
                                  isCover: i == 0,
                                  accent: accent,
                                  onRemove: () => setState(() => _photos.removeAt(i)),
                                ),
                            ],
                          ),
                        ),
                      ]),
                      _section('Anúncio', [
                        _field(_title, 'Título *',
                            validator: (v) => (v ?? '').trim().isEmpty ? 'Informe o título' : null),
                        _row([
                          _dropdown('Finalidade', _purpose, kImobPurposes, (v) => setState(() => _purpose = v)),
                          _dropdown('Tipo', _type, kImobTypes, (v) => setState(() => _type = v)),
                        ]),
                        _dropdown('Status', _status, kImobStatuses, (v) => setState(() => _status = v)),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          value: _featured,
                          activeThumbColor: accent,
                          onChanged: (v) => setState(() => _featured = v),
                          title: Text('Destaque no site', style: imobText(14)),
                          subtitle: Text('Aparece primeiro no catálogo', style: imobText(12, color: kImobTextSec)),
                        ),
                      ]),
                      _section('Valores', [
                        _field(_price, _purpose == 'rent' ? 'Aluguel mensal' : 'Preço de venda',
                            prefix: 'R\$ ', number: true),
                        _row([
                          _field(_condo, 'Condomínio', prefix: 'R\$ ', number: true),
                          _field(_iptu, 'IPTU (ano)', prefix: 'R\$ ', number: true),
                        ]),
                      ]),
                      _section('Características', [
                        _row([
                          _field(_area, 'Área', suffix: 'm²', number: true),
                          _field(_bedrooms, 'Quartos', number: true),
                        ]),
                        _row([
                          _field(_suites, 'Suítes', number: true),
                          _field(_bathrooms, 'Banheiros', number: true),
                          _field(_parking, 'Vagas', number: true),
                        ]),
                      ]),
                      _section('Localização', [
                        _field(_neighborhood, 'Bairro'),
                        _row([_field(_city, 'Cidade'), SizedBox(width: 80, child: _field(_state, 'UF'))]),
                        _field(_address, 'Endereço (opcional, aparece no site)'),
                      ]),
                      _section('Descrição', [
                        _field(_description, 'Conte os diferenciais do imóvel', maxLines: 6),
                      ]),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

class _PhotoTile extends StatelessWidget {
  final String url;
  final bool isCover;
  final Color accent;
  final VoidCallback onRemove;
  const _PhotoTile({super.key, required this.url, required this.isCover, required this.accent, required this.onRemove});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            width: 110,
            height: 110,
            child: Stack(fit: StackFit.expand, children: [
              Image.network(url, fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(color: kImobSurfaceAlt)),
              if (isCover)
                Positioned(
                  left: 6,
                  bottom: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(6)),
                    child: Text('CAPA', style: imobText(9.5, weight: FontWeight.w800)),
                  ),
                ),
              Positioned(
                right: 2,
                top: 2,
                child: IconButton.filled(
                  style: IconButton.styleFrom(backgroundColor: Colors.black54, minimumSize: const Size(28, 28)),
                  iconSize: 16,
                  tooltip: 'Remover',
                  onPressed: onRemove,
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                ),
              ),
            ]),
          ),
        ),
      );
}

class _AddPhotoTile extends StatelessWidget {
  final Color accent;
  final int uploading;
  final VoidCallback? onTap;
  const _AddPhotoTile({required this.accent, required this.uploading, required this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: 110,
          height: 110,
          decoration: BoxDecoration(
            color: kImobSurfaceAlt,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: accent.withValues(alpha: 0.5)),
          ),
          child: Center(
            child: uploading > 0
                ? Column(mainAxisSize: MainAxisSize.min, children: [
                    const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)),
                    const SizedBox(height: 6),
                    Text('Enviando $uploading…', style: imobText(11, color: kImobTextSec)),
                  ])
                : Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.add_a_photo_rounded, color: accent),
                    const SizedBox(height: 6),
                    Text('Adicionar', style: imobText(11.5, color: kImobTextSec)),
                  ]),
          ),
        ),
      );
}
