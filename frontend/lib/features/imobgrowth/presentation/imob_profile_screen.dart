import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import 'package:flow_os/core/auth/auth_service.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'imob_shell.dart';

const _kPalette = [
  Color(0xFF0EA5E9), Color(0xFF2563EB), Color(0xFF7C3AED), Color(0xFFDB2777),
  Color(0xFFDC2626), Color(0xFFEA580C), Color(0xFFCA8A04), Color(0xFF16A34A),
  Color(0xFF0D9488), Color(0xFF334155), Color(0xFFB08D57), Color(0xFF111827),
];

/// Perfil do corretor: marca e dados exibidos no site-catálogo.
class ImobProfileScreen extends ConsumerStatefulWidget {
  const ImobProfileScreen({super.key});

  @override
  ConsumerState<ImobProfileScreen> createState() => _ProfileState();
}

class _ProfileState extends ConsumerState<ImobProfileScreen> {
  final _name = TextEditingController();
  final _owner = TextEditingController();
  final _whats = TextEditingController();
  final _creci = TextEditingController();
  final _creciUf = TextEditingController();
  final _city = TextEditingController();
  final _about = TextEditingController();
  String? _logoUrl;
  Color _color = _kPalette.first;
  String? _loadedId;
  bool _saving = false;
  bool _uploading = false;

  @override
  void dispose() {
    for (final c in [_name, _owner, _whats, _creci, _creciUf, _city, _about]) {
      c.dispose();
    }
    super.dispose();
  }

  void _fill(ImobTenant t) {
    if (_loadedId == t.id) return;
    _loadedId = t.id;
    _name.text = t.name;
    _owner.text = t.ownerName ?? '';
    _whats.text = t.whatsapp ?? '';
    _creci.text = t.creci ?? '';
    _creciUf.text = t.creciState ?? '';
    _city.text = t.city ?? '';
    _about.text = t.about ?? '';
    _logoUrl = t.logoUrl;
    _color = t.color;
  }

  Future<void> _pickLogo() async {
    final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 800, imageQuality: 90);
    if (f == null) return;
    setState(() => _uploading = true);
    try {
      final url = await ref.read(imobGrowthRepositoryProvider).uploadImage(await f.readAsBytes(), f.name);
      setState(() => _logoUrl = url);
    } catch (e) {
      if (mounted) imobSnack(context, 'Falha ao enviar a logo: $e', error: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      imobSnack(context, 'Informe o nome.', error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(imobGrowthRepositoryProvider).updateMyTenant(
        {
          'name': _name.text.trim(),
          'ownerName': _owner.text.trim(),
          'whatsapp': _whats.text.trim(),
          'creci': _creci.text.trim(),
          'creciState': _creciUf.text.trim(),
          'city': _city.text.trim(),
          'about': _about.text.trim(),
          'logoUrl': _logoUrl ?? '',
          'primaryColor': imobColorHex(_color),
        },
        tenantSlug: ref.read(imobActingTenantSlugProvider),
      );
      _loadedId = null;
      ref.invalidate(imobMyTenantProvider);
      if (mounted) imobSnack(context, 'Perfil salvo. O site já foi atualizado.');
    } catch (e) {
      if (mounted) imobSnack(context, '$e'.replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(TextEditingController c, String label, {int maxLines = 1, String? hint, TextInputType? type}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: c,
          maxLines: maxLines,
          keyboardType: type,
          style: imobText(14),
          decoration: imobInput(label, hint: hint),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(imobMyTenantProvider);
    final isActing = ref.watch(imobActingTenantSlugProvider) != null;
    return Scaffold(
      backgroundColor: kImobBg,
      appBar: imobAppBar('Perfil'),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e', style: imobText(13, color: Colors.redAccent))),
        data: (t) {
          _fill(t);
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                children: [
                  Center(
                    child: GestureDetector(
                      onTap: _uploading ? null : _pickLogo,
                      child: CircleAvatar(
                        radius: 46,
                        backgroundColor: _color.withValues(alpha: 0.25),
                        backgroundImage: _logoUrl != null && _logoUrl!.isNotEmpty ? NetworkImage(_logoUrl!) : null,
                        child: _uploading
                            ? const CircularProgressIndicator()
                            : (_logoUrl == null || _logoUrl!.isEmpty)
                                ? Icon(Icons.add_a_photo_rounded, color: _color)
                                : null,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Center(child: Text('Toque para trocar a logo', style: imobText(12, color: kImobTextSec))),
                  const SizedBox(height: 18),
                  _field(_name, 'Nome exibido no site *'),
                  _field(_owner, 'Nome do corretor'),
                  _field(_whats, 'WhatsApp (contato do site)', hint: '(85) 99999-9999', type: TextInputType.phone),
                  Row(children: [
                    Expanded(flex: 3, child: _field(_creci, 'CRECI')),
                    const SizedBox(width: 8),
                    Expanded(child: _field(_creciUf, 'UF')),
                  ]),
                  _field(_city, 'Cidade'),
                  _field(_about, 'Sobre você (aparece no site)', maxLines: 4),
                  const SizedBox(height: 4),
                  Text('Cor da marca', style: imobText(13, color: kImobTextSec)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 10, runSpacing: 10, children: [
                    for (final c in _kPalette)
                      GestureDetector(
                        onTap: () => setState(() => _color = c),
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: c,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: c.toARGB32() == _color.toARGB32() ? Colors.white : Colors.transparent,
                              width: 3,
                            ),
                          ),
                        ),
                      ),
                  ]),
                  const SizedBox(height: 22),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _color,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: _saving || _uploading ? null : _save,
                    icon: const Icon(Icons.save_rounded),
                    label: Text(_saving ? 'Salvando…' : 'Salvar perfil'),
                  ),
                  if (!isActing) ...[
                    const SizedBox(height: 12),
                    TextButton.icon(
                      onPressed: () => ref.read(authStateProvider.notifier).logout(),
                      icon: const Icon(Icons.logout_rounded, color: kImobTextSec),
                      label: Text('Sair', style: imobText(14, color: kImobTextSec)),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
