import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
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
          decoration: imobInput(context, label, hint: hint),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(imobMyTenantProvider);
    final isActing = ref.watch(imobActingTenantSlugProvider) != null;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: async.when(
        loading: () => Center(child: CircularProgressIndicator(color: _color)),
        error: (e, _) => Center(child: Text('$e', style: imobText(13, color: Colors.redAccent))),
        data: (t) {
          // Corretor da equipe não edita a marca nem vê o plano.
          if (!t.isManager) return _BrokerProfile(tenantName: t.name, color: _color, canLogout: !isActing);
          _fill(t);
          final hasLogo = _logoUrl != null && _logoUrl!.isNotEmpty;
          Widget section(String title, List<Widget> children) => Container(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
                decoration: BoxDecoration(
                  color: context.imob.surface,
                  borderRadius: BorderRadius.circular(context.imob.card(20)),
                  border: Border.all(color: context.imob.border),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: imobText(14, weight: FontWeight.w800)),
                  const SizedBox(height: 12),
                  ...children,
                ]),
              );
          return ImobCentered(
            maxWidth: 680,
            child: ListView(
              padding: const EdgeInsets.only(bottom: 130),
              children: [
                const ImobHeader(eyebrow: 'Marca e dados do site', title: 'Perfil'),
                // Hero com logo
                Container(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(context.imob.card(24)),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [_color.withValues(alpha: 0.32), context.imob.surface],
                    ),
                    border: Border.all(color: _color.withValues(alpha: 0.4)),
                  ),
                  child: Column(children: [
                    GestureDetector(
                      onTap: _uploading ? null : _pickLogo,
                      child: Stack(clipBehavior: Clip.none, children: [
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(colors: [_color, _color.withValues(alpha: 0.2)]),
                            boxShadow: [BoxShadow(color: _color.withValues(alpha: 0.5), blurRadius: 28)],
                          ),
                          child: CircleAvatar(
                            radius: 48,
                            backgroundColor: context.imob.surfaceAlt,
                            backgroundImage: hasLogo ? NetworkImage(_logoUrl!) : null,
                            child: _uploading
                                ? CircularProgressIndicator(color: _color)
                                : (hasLogo ? null : Icon(Icons.add_a_photo_rounded, color: _color, size: 28)),
                          ),
                        ),
                        Positioned(
                          right: -2,
                          bottom: -2,
                          child: Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(color: _color, shape: BoxShape.circle, border: Border.all(color: context.imob.surface, width: 3)),
                            child: Icon(Icons.edit_rounded, size: 14, color: imobOn(_color)),
                          ),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 14),
                    Text(_name.text.isEmpty ? 'Seu nome' : _name.text,
                        textAlign: TextAlign.center, style: imobText(20, weight: FontWeight.w900)),
                    const SizedBox(height: 2),
                    Text('Toque na logo para trocar', style: imobText(12, color: context.imob.textSec)),
                  ]),
                ),
                section('Identidade', [
                  _field(_name, 'Nome exibido no site *'),
                  _field(_owner, 'Nome do corretor'),
                  _field(_about, 'Sobre você (aparece no site)', maxLines: 4),
                ]),
                section('Contato e registro', [
                  _field(_whats, 'WhatsApp (contato do site)', hint: '(85) 99999-9999', type: TextInputType.phone),
                  Row(children: [
                    Expanded(flex: 3, child: _field(_creci, 'CRECI')),
                    const SizedBox(width: 8),
                    Expanded(child: _field(_creciUf, 'UF')),
                  ]),
                  _field(_city, 'Cidade'),
                ]),
                section('Cor da marca', [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Wrap(spacing: 12, runSpacing: 12, children: [
                      for (final c in _kPalette)
                        GestureDetector(
                          onTap: () => setState(() => _color = c),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: c,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: c.toARGB32() == _color.toARGB32() ? context.imob.text : Colors.transparent,
                                width: 3,
                              ),
                              boxShadow: c.toARGB32() == _color.toARGB32()
                                  ? [BoxShadow(color: c.withValues(alpha: 0.6), blurRadius: 14)]
                                  : null,
                            ),
                            child: c.toARGB32() == _color.toARGB32()
                                ? Icon(Icons.check_rounded, size: 18, color: imobOn(c))
                                : null,
                          ),
                        ),
                    ]),
                  ),
                ]),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: Material(
                    color: context.imob.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(color: context.imob.border),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(children: [
                      ListTile(
                        onTap: () => context.push('/imobgrowth/conteudo'),
                        leading: Icon(Icons.article_rounded, color: _color),
                        title: Text('Blog e medição', style: imobText(14, weight: FontWeight.w800)),
                        subtitle: Text('Artigos, lançamentos, Analytics e Pixel', style: imobText(12, color: context.imob.textSec)),
                        trailing: Icon(Icons.chevron_right_rounded, color: context.imob.textSec),
                      ),
                      ListTile(
                        onTap: () => context.push('/imobgrowth/whatsapp'),
                        leading: Icon(Icons.chat_rounded, color: _color),
                        title: Text('WhatsApp', style: imobText(14, weight: FontWeight.w800)),
                        subtitle: Text('Conecte o número e atenda dentro do lead', style: imobText(12, color: context.imob.textSec)),
                        trailing: Icon(Icons.chevron_right_rounded, color: context.imob.textSec),
                      ),
                      ListTile(
                        onTap: () => context.push('/imobgrowth/indicadores'),
                        leading: Icon(Icons.insights_rounded, color: _color),
                        title: Text('Indicadores', style: imobText(14, weight: FontWeight.w800)),
                        subtitle: Text('Conversão, origem dos leads, vendas e comissões', style: imobText(12, color: context.imob.textSec)),
                        trailing: Icon(Icons.chevron_right_rounded, color: context.imob.textSec),
                      ),
                      ListTile(
                      onTap: () => context.push('/imobgrowth/equipe'),
                      leading: Icon(Icons.groups_rounded, color: _color),
                      title: Text('Equipe', style: imobText(14, weight: FontWeight.w800)),
                      subtitle: Text('Corretores, distribuição de leads e desempenho', style: imobText(12, color: context.imob.textSec)),
                      trailing: Icon(Icons.chevron_right_rounded, color: context.imob.textSec),
                    ),
                    ]),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: Material(
                    color: context.imob.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(color: _color.withValues(alpha: 0.45)),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      onTap: () => context.push('/imobgrowth/plano'),
                      leading: Icon(Icons.workspace_premium_rounded, color: _color),
                      title: Text('Meu plano', style: imobText(14, weight: FontWeight.w800)),
                      subtitle: Text(
                        (t.planName ?? '').isNotEmpty
                            ? '${t.planName} · veja o que está incluso'
                            : 'Veja seu plano e o que está incluso',
                        style: imobText(12, color: context.imob.textSec),
                      ),
                      trailing: Icon(Icons.chevron_right_rounded, color: context.imob.textSec),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: Material(
                    color: context.imob.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(color: context.imob.border),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      onTap: () => context.push('/imobgrowth/suporte'),
                      leading: Icon(Icons.support_agent_rounded, color: _color),
                      title: Text('Suporte', style: imobText(14, weight: FontWeight.w800)),
                      subtitle: Text('Fale com a gente, veja dúvidas frequentes e seus chamados',
                          style: imobText(12, color: context.imob.textSec)),
                      trailing: Icon(Icons.chevron_right_rounded, color: context.imob.textSec),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _color,
                      foregroundColor: imobOn(_color),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(context.imob.button(16))),
                    ),
                    onPressed: _saving || _uploading ? null : _save,
                    icon: const Icon(Icons.save_rounded),
                    label: Text(_saving ? 'Salvando…' : 'Salvar perfil',
                        style: imobText(15, weight: FontWeight.w800, color: imobOn(_color))),
                  ),
                ),
                if (!isActing)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: TextButton.icon(
                      onPressed: () => ref.read(authStateProvider.notifier).logout(),
                      icon: Icon(Icons.logout_rounded, color: context.imob.textSec),
                      label: Text('Sair', style: imobText(14, color: context.imob.textSec)),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _BrokerProfile extends ConsumerWidget {
  final String tenantName;
  final Color color;
  final bool canLogout;
  const _BrokerProfile({required this.tenantName, required this.color, required this.canLogout});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ImobCentered(
        maxWidth: 680,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 130),
          children: [
            ImobHeader(eyebrow: tenantName, title: 'Perfil'),
            Material(
              type: MaterialType.transparency,
              child: ListTile(
                onTap: () => context.push('/imobgrowth/suporte'),
                leading: Icon(Icons.support_agent_rounded, color: color),
                title: Text('Suporte', style: imobText(14, weight: FontWeight.w800)),
                trailing: Icon(Icons.chevron_right_rounded, color: context.imob.textSec),
              ),
            ),
            if (canLogout)
              TextButton.icon(
                onPressed: () => ref.read(authStateProvider.notifier).logout(),
                icon: Icon(Icons.logout_rounded, color: context.imob.textSec),
                label: Text('Sair', style: imobText(14, color: context.imob.textSec)),
              ),
          ],
        ),
      );
}
