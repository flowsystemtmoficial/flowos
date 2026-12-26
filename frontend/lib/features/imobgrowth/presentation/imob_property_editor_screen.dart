import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'imob_shell.dart';
import 'imob_top_bar.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_owner_sheet.dart';
import 'package:flow_os/features/imobgrowth/data/imob_ai.dart';
import 'package:flow_os/features/imobgrowth/data/imob_photo.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_ai_sheets.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_image.dart';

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
  final _zipCode = TextEditingController();
  final _description = TextEditingController();
  String _purpose = 'sale';
  String _seasonUnit = 'day';
  String _type = 'apartment';
  String _status = 'available';
  bool _featured = false;
  bool _exclusive = false;
  final Set<String> _amenities = {};
  bool _describing = false;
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
    } else {
      _saved = _snapshot();
      if (!_isNew) _load();
    }
  }

  /// Estado do formulário como carregado, para saber se há algo não salvo.
  String _saved = '';

  String _snapshot() => jsonEncode([
        for (final c in [
          _title, _price, _condo, _iptu, _area, _bedrooms, _suites, _bathrooms,
          _parking, _neighborhood, _city, _state, _address, _zipCode, _description,
        ])
          c.text,
        _purpose, _seasonUnit, _type, _status, _featured, _exclusive, _amenities.toList()..sort(), _photos,
      ]);

  bool _leaving = false;

  Future<void> _leave() async {
    if (_leaving) return;
    _leaving = true;
    final dirty = _uploading > 0 || (!_loading && _snapshot() != _saved);
    final ok = !dirty || await imobConfirmDiscard(context);
    _leaving = false;
    if (!ok || !mounted) return;
    context.canPop() ? context.pop() : context.go('/imobgrowth/imoveis');
  }

  @override
  void dispose() {
    for (final c in [
      _title, _price, _condo, _iptu, _area, _bedrooms, _suites, _bathrooms,
      _parking, _neighborhood, _city, _state, _address, _zipCode, _description,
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
    _zipCode.text = p.zipCode ?? '';
    _description.text = p.description ?? '';
    _purpose = p.purpose;
    _seasonUnit = p.seasonUnit ?? 'day';
    _type = kImobTypes.containsKey(p.propertyType) ? p.propertyType : 'other';
    _status = p.status;
    _featured = p.featured;
    _exclusive = p.exclusive;
    _amenities
      ..clear()
      ..addAll(p.amenities);
    _photos = [...p.photoUrls];
    _saved = _snapshot();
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

  static const _maxPhotoBytes = 25 * 1024 * 1024; // mesmo limite do servidor
  bool _selecting = false;
  final Set<String> _selected = {}; // chaves '<url>#<índice>' das fotos marcadas

  String _key(int i) => '${_photos[i]}#$i';

  /// Escolhe de onde vir as fotos: galeria (rápido) ou arquivos/pastas (para quem organiza por imóvel).
  Future<void> _addPhotos() async {
    final source = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: context.imob.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 40, height: 4, decoration: BoxDecoration(color: context.imob.border, borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 12),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: Text('Galeria', style: imobText(15, weight: FontWeight.w700)),
              subtitle: Text('Fotos do aparelho', style: imobText(12, color: context.imob.textSec)),
              onTap: () => Navigator.pop(ctx, 'gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.folder_open_rounded),
              title: Text('Arquivos e pastas', style: imobText(15, weight: FontWeight.w700)),
              subtitle: Text('Abra a pasta do imóvel e marque várias fotos', style: imobText(12, color: context.imob.textSec)),
              onTap: () => Navigator.pop(ctx, 'files'),
            ),
          ]),
        ),
      ),
    );
    if (source == null || !mounted) return;
    try {
      final picked = <({String name, Future<Uint8List> Function() read})>[];
      if (source == 'gallery') {
        final files = await ImagePicker().pickMultiImage(maxWidth: 2000, imageQuality: 82);
        for (final f in files) {
          picked.add((name: f.name, read: f.readAsBytes));
        }
      } else {
        // FileType.custom abre o seletor de documentos (com pastas), não só a galeria.
        final files = await FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp', 'heic', 'heif'],
        );
        for (final f in files) {
          picked.add((name: f.name, read: f.readAsBytes));
        }
      }
      if (picked.isEmpty) return;
      await _uploadAll(picked);
    } catch (e) {
      if (mounted) imobSnack(context, 'Não foi possível abrir as fotos: $e', error: true);
    }
  }

  /// Envia em paralelo (3 por vez), com 3 tentativas por foto e mensagem clara de erro.
  Future<void> _uploadAll(List<({String name, Future<Uint8List> Function() read})> files) async {
    setState(() => _uploading += files.length);
    final repo = ref.read(imobGrowthRepositoryProvider);
    final results = List<String?>.filled(files.length, null);
    final failed = <String>[];
    var next = 0;

    Future<void> worker() async {
      while (true) {
        final i = next++;
        if (i >= files.length) return;
        final f = files[i];
        try {
          final bytes = await f.read();
          if (bytes.length > _maxPhotoBytes) {
            final mb = (bytes.length / 1024 / 1024).toStringAsFixed(1);
            throw Exception('tem $mb MB (o máximo é ${_maxPhotoBytes ~/ 1024 ~/ 1024} MB)');
          }
          final photo = await imobPreparePhoto(bytes, f.name);
          results[i] = await _uploadWithRetry(repo, photo.bytes, photo.name);
        } catch (e) {
          failed.add('${f.name}: ${'$e'.replaceFirst('Exception: ', '')}');
        } finally {
          if (mounted) setState(() => _uploading--);
        }
      }
    }

    await Future.wait([for (var w = 0; w < 3; w++) worker()]);
    if (!mounted) return;
    // Mantém a ordem em que o corretor selecionou, mesmo com envio paralelo.
    setState(() => _photos.addAll(results.whereType<String>()));
    if (failed.isNotEmpty) {
      imobSnack(context, 'Não enviou ${failed.length} foto(s): ${failed.first}', error: true);
    }
  }

  Future<String> _uploadWithRetry(ImobGrowthRepository repo, Uint8List bytes, String name) async {
    Object? last;
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        return await repo.uploadImage(bytes, name);
      } catch (e) {
        last = e;
        if (attempt < 2) await Future<void>.delayed(Duration(milliseconds: 600 * (attempt + 1)));
      }
    }
    throw Exception('falha de conexão ao enviar (${last ?? 'erro'})');
  }

  void _removeSelected() {
    final keep = <String>[];
    for (var i = 0; i < _photos.length; i++) {
      if (!_selected.contains(_key(i))) keep.add(_photos[i]);
    }
    setState(() {
      _photos = keep;
      _selected.clear();
      _selecting = false;
    });
  }

  /// Ações por toque (sem arrastar): capa, mover e remover.
  Future<void> _photoActions(int i) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: context.imob.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (i > 0)
              ListTile(
                leading: const Icon(Icons.star_rounded),
                title: Text('Definir como capa', style: imobText(15, weight: FontWeight.w700)),
                onTap: () => Navigator.pop(ctx, 'cover'),
              ),
            if (i > 0)
              ListTile(
                leading: const Icon(Icons.arrow_back_rounded),
                title: Text('Mover para antes', style: imobText(15, weight: FontWeight.w700)),
                onTap: () => Navigator.pop(ctx, 'left'),
              ),
            if (i < _photos.length - 1)
              ListTile(
                leading: const Icon(Icons.arrow_forward_rounded),
                title: Text('Mover para depois', style: imobText(15, weight: FontWeight.w700)),
                onTap: () => Navigator.pop(ctx, 'right'),
              ),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444)),
              title: Text('Remover foto', style: imobText(15, weight: FontWeight.w700, color: const Color(0xFFEF4444))),
              onTap: () => Navigator.pop(ctx, 'remove'),
            ),
          ]),
        ),
      ),
    );
    if (action == null || !mounted) return;
    setState(() {
      switch (action) {
        case 'cover':
          _photos.insert(0, _photos.removeAt(i));
        case 'left':
          _photos.insert(i - 1, _photos.removeAt(i));
        case 'right':
          _photos.insert(i + 1, _photos.removeAt(i));
        case 'remove':
          _photos.removeAt(i);
      }
    });
  }

  String get _priceTitle => switch (_purpose) {
        'rent' => 'Aluguel mensal',
        'season' => 'Temporada ${kImobSeasonUnits[_seasonUnit]!.toLowerCase()}',
        _ => 'Preço de venda',
      };

  Future<void> _describe() async {
    setState(() => _describing = true);
    try {
      final text = await ref.read(imobAiRepositoryProvider).describe({
        'title': _title.text.trim(),
        'purpose': _purpose,
        'propertyType': _type,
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
        'description': _description.text.trim(),
      });
      if (mounted) _description.text = text;
    } catch (e) {
      if (mounted) imobSnack(context, '$e'.replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _describing = false);
    }
  }

  /// Aplica o que a IA leu, sem sobrescrever o que o corretor já preencheu.
  Future<void> _fillWithAi() async {
    final fields = await showImobFillSheet(context);
    if (fields == null || !mounted) return;
    setState(() {
      void text(TextEditingController c, String key) {
        final v = fields[key];
        if (v == null || c.text.trim().isNotEmpty) return;
        c.text = v is num ? _n(v) : '$v';
      }

      text(_title, 'title');
      text(_price, 'price');
      text(_condo, 'condoFee');
      text(_iptu, 'iptu');
      text(_area, 'areaM2');
      text(_bedrooms, 'bedrooms');
      text(_suites, 'suites');
      text(_bathrooms, 'bathrooms');
      text(_parking, 'parkingSpots');
      text(_neighborhood, 'neighborhood');
      text(_city, 'city');
      text(_state, 'state');
      text(_address, 'address');
      text(_zipCode, 'zipCode');
      text(_description, 'description');
      // Finalidade e tipo têm valor padrão: só mudam em cadastro novo.
      if (_isNew) {
        _purpose = fields['purpose'] as String? ?? _purpose;
        _seasonUnit = fields['seasonUnit'] as String? ?? _seasonUnit;
        final type = fields['propertyType'] as String?;
        if (type != null && kImobTypes.containsKey(type)) _type = type;
      }
    });
    imobSnack(context, 'Campos preenchidos. Confira antes de salvar.');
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
          if (_purpose == 'season') 'seasonUnit': _seasonUnit,
          'propertyType': _type,
          'status': _status,
          'featured': _featured,
          'exclusive': _exclusive,
          'price': _num(_price),
          'condoFee': _num(_condo),
          'iptu': _num(_iptu),
          'areaM2': _num(_area),
          'bedrooms': _num(_bedrooms).round(),
          'suites': _num(_suites).round(),
          'bathrooms': _num(_bathrooms).round(),
          'parkingSpots': _num(_parking).round(),
          'amenities': _amenities.toList(),
          'neighborhood': _neighborhood.text.trim(),
          'city': _city.text.trim(),
          'state': _state.text.trim(),
          'address': _address.text.trim(),
          'zipCode': _zipCode.text.trim(),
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

  Widget _section(String title, List<Widget> children, {IconData icon = Icons.tune_rounded, Color? accent}) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.imob.surface,
          borderRadius: BorderRadius.circular(context.imob.card(20)),
          border: Border.all(color: context.imob.border),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: (accent ?? context.imob.textSec).withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 16, color: accent ?? context.imob.textSec),
            ),
            const SizedBox(width: 10),
            Text(title, style: imobText(15, weight: FontWeight.w800)),
          ]),
          const SizedBox(height: 14),
          ...children,
        ]),
      );

  Widget _field(TextEditingController c, String label,
      {String? prefix, String? suffix, bool number = false, int maxLines = 1, String? Function(String?)? validator, VoidCallback? onChanged}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextFormField(
        controller: c,
        maxLines: maxLines,
        validator: validator,
        onChanged: onChanged == null ? null : (_) => onChanged(),
        style: imobText(14),
        keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : null,
        inputFormatters: number ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))] : null,
        decoration: imobInput(context, label, prefix: prefix, suffix: suffix),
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
          dropdownColor: context.imob.surfaceAlt,
          style: imobText(14),
          decoration: imobInput(context, label),
          items: [for (final e in options.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
          onChanged: (v) => onChanged(v ?? value),
        ),
      );

  Widget _statusChips(Color accent) {
    final colors = {
      'available': Color(0xFF10B981),
      'reserved': Color(0xFFF59E0B),
      'sold': Color(0xFFA78BFA),
      'rented': Color(0xFFA78BFA),
      'hidden': context.imob.textSec,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Wrap(spacing: 8, runSpacing: 8, children: [
        for (final e in kImobStatuses.entries)
          GestureDetector(
            onTap: () => setState(() => _status = e.key),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(context.imob.card(20)),
                color: _status == e.key ? colors[e.key]!.withValues(alpha: 0.18) : Colors.transparent,
                border: Border.all(color: _status == e.key ? colors[e.key]! : context.imob.border),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 7, height: 7, decoration: BoxDecoration(color: colors[e.key], shape: BoxShape.circle)),
                const SizedBox(width: 7),
                Text(e.value,
                    style: imobText(12.5, weight: FontWeight.w700, color: _status == e.key ? context.imob.text : context.imob.textSec)),
              ]),
            ),
          ),
      ]),
    );
  }

  Widget _purposeToggle(Color accent) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: context.imob.bg,
          borderRadius: BorderRadius.circular(context.imob.card(14)),
          border: Border.all(color: context.imob.border),
        ),
        child: Row(children: [
          for (final e in kImobPurposes.entries)
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _purpose = e.key),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: _purpose == e.key ? accent : Colors.transparent,
                    boxShadow: _purpose == e.key ? [BoxShadow(color: accent.withValues(alpha: 0.35), blurRadius: 12)] : null,
                  ),
                  child: Text(e.value,
                      style: imobText(14, weight: FontWeight.w800, color: _purpose == e.key ? imobOn(accent) : context.imob.textSec)),
                ),
              ),
            ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final accent = imobAccent(ref);
    final price = _num(_price);
    // Voltar (botão do Android ou o X) confirma antes de jogar fora o que não foi salvo.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: ImobThemeScope(
      accent: accent,
      child: ImobWithTopBar(
        accent: accent,
        location: '/imobgrowth/imoveis',
        child: Scaffold(
        backgroundColor: context.imob.bg,
        bottomNavigationBar: _loading
            ? null
            : Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                decoration: BoxDecoration(
                  color: context.imob.surface,
                  border: Border(top: BorderSide(color: context.imob.border)),
                ),
                child: SafeArea(
                  top: false,
                  // heightFactor: 1 — sem isso o Align ocupa a altura toda e espreme o formulário a 0.
                  child: Align(
                    heightFactor: 1,
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: Row(children: [
                      Expanded(
                        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(_priceTitle,
                              style: imobText(11, color: context.imob.textSec)),
                          Text(price > 0 ? imobBrl(price) : '—',
                              style: imobText(20, weight: FontWeight.w900, color: accent)),
                        ]),
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [BoxShadow(color: accent.withValues(alpha: 0.4), blurRadius: 20, offset: const Offset(0, 6))],
                        ),
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: imobOn(accent),
                            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 15),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(context.imob.button(16))),
                          ),
                          onPressed: _saving ? null : _save,
                          icon: _saving
                              ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: imobOn(accent)))
                              : const Icon(Icons.check_rounded),
                          label: Text(_isNew ? 'Publicar' : 'Salvar',
                              style: imobText(15, weight: FontWeight.w800, color: imobOn(accent))),
                        ),
                      ),
                    ]),
                    ),
                  ),
                ),
              ),
        body: ImobBackdrop(
          accent: accent,
          child: _loading
              ? Center(child: CircularProgressIndicator(color: accent))
              : Form(
                  key: _form,
                  child: ImobCentered(
                    maxWidth: 760,
                    child: ListView(
                      padding: const EdgeInsets.only(bottom: 32),
                      children: [
                        ImobHeader(
                          eyebrow: _isNew ? 'Cadastro rápido' : 'Atualize os dados',
                          title: _isNew ? 'Novo imóvel' : 'Editar imóvel',
                          trailing: ImobHeaderButton(
                            icon: Icons.close_rounded,
                            tooltip: 'Fechar',
                            onPressed: _leave,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Column(children: [
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Wrap(spacing: 8, runSpacing: 8, children: [
                                OutlinedButton.icon(
                                  onPressed: _fillWithAi,
                                  icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                                  label: const Text('Preencher com IA'),
                                ),
                                if (!_isNew)
                                  OutlinedButton.icon(
                                    onPressed: () => showImobPostSheet(context,
                                        propertyId: widget.propertyId!, coverUrl: _photos.firstOrNull),
                                    icon: const Icon(Icons.campaign_rounded, size: 18),
                                    label: const Text('Gerar post'),
                                  ),
                              ]),
                            ),
                            _section('Fotos', accent: accent, icon: Icons.photo_library_rounded, [
                              Text(
                                  _selecting
                                      ? 'Toque nas fotos para marcar e remova várias de uma vez.'
                                      : 'A primeira foto é a capa. Toque numa foto para capa, mover ou remover; ou segure e arraste.',
                                  style: imobText(12, color: context.imob.textSec)),
                              const SizedBox(height: 8),
                              if (_photos.isNotEmpty)
                                Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                                  if (!_selecting)
                                    TextButton.icon(
                                      onPressed: () => setState(() => _selecting = true),
                                      icon: const Icon(Icons.checklist_rounded, size: 18),
                                      label: const Text('Selecionar'),
                                    )
                                  else ...[
                                    TextButton(
                                      onPressed: () => setState(() {
                                        if (_selected.length == _photos.length) {
                                          _selected.clear();
                                        } else {
                                          _selected
                                            ..clear()
                                            ..addAll([for (var i = 0; i < _photos.length; i++) _key(i)]);
                                        }
                                      }),
                                      child: Text(_selected.length == _photos.length ? 'Limpar' : 'Selecionar todas'),
                                    ),
                                    FilledButton.icon(
                                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626), foregroundColor: Colors.white),
                                      onPressed: _selected.isEmpty ? null : _removeSelected,
                                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                                      label: Text('Remover (${_selected.length})'),
                                    ),
                                    TextButton(
                                      onPressed: () => setState(() {
                                        _selecting = false;
                                        _selected.clear();
                                      }),
                                      child: const Text('Cancelar'),
                                    ),
                                  ],
                                ]),
                              const SizedBox(height: 4),
                              SizedBox(
                                height: 124,
                                child: ReorderableListView(
                                  scrollDirection: Axis.horizontal,
                                  buildDefaultDragHandles: !_selecting,
                                  proxyDecorator: (child, _, _) => Material(color: Colors.transparent, child: child),
                                  onReorderItem: (o, n) => setState(() {
                                    _photos.insert(n, _photos.removeAt(o));
                                  }),
                                  footer: _AddPhotoTile(
                                    accent: accent,
                                    uploading: _uploading,
                                    onTap: _uploading > 0 ? null : _addPhotos,
                                  ),
                                  children: [
                                    for (var i = 0; i < _photos.length; i++)
                                      _PhotoTile(
                                        key: ValueKey(_key(i)),
                                        url: _photos[i],
                                        isCover: i == 0,
                                        accent: accent,
                                        selecting: _selecting,
                                        selected: _selected.contains(_key(i)),
                                        onTap: () {
                                          if (_selecting) {
                                            setState(() {
                                              final k = _key(i);
                                              if (!_selected.remove(k)) _selected.add(k);
                                            });
                                          } else {
                                            _photoActions(i);
                                          }
                                        },
                                        onRemove: () => setState(() => _photos.removeAt(i)),
                                      ),
                                  ],
                                ),
                              ),
                            ]),
                            _section('Anúncio', accent: accent, icon: Icons.campaign_rounded, [
                              _field(_title, 'Título *',
                                  validator: (v) => (v ?? '').trim().isEmpty ? 'Informe o título' : null),
                              _purposeToggle(accent),
                              _dropdown('Tipo', _type, kImobTypes, (v) => setState(() => _type = v)),
                              Text('Status', style: imobText(12.5, color: context.imob.textSec, weight: FontWeight.w600)),
                              const SizedBox(height: 8),
                              _statusChips(accent),
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                // Material (não Container colorido) para o ListTile pintar o fundo/ripple corretamente.
                                child: Material(
                                color: _featured ? const Color(0xFFFBBF24).withValues(alpha: 0.1) : context.imob.surfaceAlt,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  side: BorderSide(color: _featured ? const Color(0xFFFBBF24).withValues(alpha: 0.5) : Colors.transparent),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Padding(
                                padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
                                child: SwitchListTile(
                                  contentPadding: EdgeInsets.zero,
                                  value: _featured,
                                  activeThumbColor: const Color(0xFFFBBF24),
                                  onChanged: (v) => setState(() => _featured = v),
                                  secondary: Icon(Icons.star_rounded, color: _featured ? const Color(0xFFFBBF24) : context.imob.textSec),
                                  title: Text('Destaque no site', style: imobText(14, weight: FontWeight.w700)),
                                  subtitle: Text('Aparece primeiro no catálogo', style: imobText(12, color: context.imob.textSec)),
                                ),
                                ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              SwitchListTile(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                                value: _exclusive,
                                onChanged: (v) => setState(() => _exclusive = v),
                                secondary: Icon(Icons.verified_outlined, color: context.imob.textSec),
                                title: Text('Exclusivo', style: imobText(14, weight: FontWeight.w700)),
                                subtitle: Text('Captado com exclusividade', style: imobText(12, color: context.imob.textSec)),
                              ),
                            ]),
                            _section('Valores', accent: accent, icon: Icons.payments_rounded, [
                              _field(_price, _priceTitle, prefix: 'R\$ ', number: true, onChanged: () => setState(() {})),
                              if (_purpose == 'season')
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: SegmentedButton<String>(
                                    segments: [for (final e in kImobSeasonUnits.entries) ButtonSegment(value: e.key, label: Text(e.value))],
                                    selected: {_seasonUnit},
                                    onSelectionChanged: (s) => setState(() => _seasonUnit = s.first),
                                  ),
                                ),
                              _row([
                                _field(_condo, 'Condomínio', prefix: 'R\$ ', number: true),
                                _field(_iptu, 'IPTU (ano)', prefix: 'R\$ ', number: true),
                              ]),
                            ]),
                            _section('Características', accent: accent, icon: Icons.bed_rounded, [
                              _row([
                                _field(_area, 'Área', suffix: 'm²', number: true),
                                _field(_bedrooms, 'Quartos', number: true),
                              ]),
                              _row([
                                _field(_suites, 'Suítes', number: true),
                                _field(_bathrooms, 'Banheiros', number: true),
                                _field(_parking, 'Vagas', number: true),
                              ]),
                              Wrap(spacing: 8, runSpacing: 8, children: [
                                for (final e in kImobAmenities.entries)
                                  FilterChip(
                                    label: Text(e.value),
                                    selected: _amenities.contains(e.key),
                                    onSelected: (v) => setState(() => v ? _amenities.add(e.key) : _amenities.remove(e.key)),
                                  ),
                              ]),
                            ]),
                            _section('Localização', accent: accent, icon: Icons.place_rounded, [
                              _field(_neighborhood, 'Bairro'),
                              _row([_field(_city, 'Cidade'), SizedBox(width: 80, child: _field(_state, 'UF'))]),
                              _field(_address, 'Endereço (opcional, aparece no site)'),
                              _field(_zipCode, 'CEP (os portais exigem)', number: true),
                            ]),
                            if (!_isNew)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: OutlinedButton.icon(
                                  onPressed: () => showImobOwnerSheet(context, ref, widget.propertyId!),
                                  icon: const Icon(Icons.badge_rounded, size: 18),
                                  label: const Text('Proprietário e captação'),
                                ),
                              ),
                            _section('Descrição', accent: accent, icon: Icons.notes_rounded, [
                              _field(_description, 'Conte os diferenciais do imóvel', maxLines: 6),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton.icon(
                                  onPressed: _describing ? null : _describe,
                                  icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                                  label: Text(_describing ? 'Escrevendo…' : 'Escrever com IA'),
                                ),
                              ),
                            ]),
                          ]),
                        ),
                      ],
                    ),
                  ),
                ),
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
  final bool selecting;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onRemove;
  const _PhotoTile({
    super.key,
    required this.url,
    required this.isCover,
    required this.accent,
    required this.selecting,
    required this.selected,
    required this.onTap,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 10),
        child: GestureDetector(
          onTap: onTap,
          child: Container(
          width: 124,
          height: 124,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(context.imob.card(16)),
            border: Border.all(color: isCover ? accent : context.imob.border, width: isCover ? 2 : 1),
            boxShadow: isCover ? [BoxShadow(color: accent.withValues(alpha: 0.35), blurRadius: 16)] : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(fit: StackFit.expand, children: [
            ImobImage(url, cacheWidth: 300, fallback: Container(color: context.imob.surfaceAlt)),
            if (isCover)
              Positioned(
                left: 6,
                bottom: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(8)),
                  child: Text('CAPA', style: imobText(10, weight: FontWeight.w900, color: imobOn(accent))),
                ),
              ),
            if (selecting) ...[
              if (selected) Container(color: accent.withValues(alpha: 0.35)),
              Positioned(
                right: 6,
                top: 6,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? accent : Colors.black54,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: selected ? Icon(Icons.check_rounded, size: 16, color: imobOn(accent)) : null,
                ),
              ),
            ] else
              Positioned(
                right: 4,
                top: 4,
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
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: 124,
          height: 124,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(context.imob.card(16)),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [accent.withValues(alpha: 0.18), context.imob.surfaceAlt],
            ),
            border: Border.all(color: accent.withValues(alpha: 0.6)),
          ),
          child: Center(
            child: uploading > 0
                ? Column(mainAxisSize: MainAxisSize.min, children: [
                    SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: accent)),
                    const SizedBox(height: 8),
                    Text('Enviando $uploading…', style: imobText(11, color: context.imob.textSec)),
                  ])
                : Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.add_photo_alternate_rounded, color: accent, size: 30),
                    const SizedBox(height: 6),
                    Text('Adicionar', style: imobText(12, weight: FontWeight.w700)),
                  ]),
          ),
        ),
      );
}
