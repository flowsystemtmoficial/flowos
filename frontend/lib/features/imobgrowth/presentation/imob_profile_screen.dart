import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import 'package:flow_os/core/auth/auth_service.dart';
import 'package:flow_os/core/config/app_config.dart';
import 'package:flow_os/core/screens/screen_access.dart';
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
    final allowed = ref.watch(screenGateProvider);
    // Pelo Triforce o tema é o do painel: a tela de Configurações não teria efeito.
    final hasSettings =
        ref.watch(appConfigProvider).flavor == Flavor.imobgrowth && allowed('/imobgrowth/configuracoes');
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: async.when(
        loading: () => Center(child: CircularProgressIndicator(color: _color)),
        error: (e, _) => ImobError(e, onRetry: () => ref.invalidate(imobMyTenantProvider)),
        data: (t) {
          // Corretor da equipe não edita a marca nem vê o plano.
          if (!t.isManager) {
            return _BrokerProfile(tenantName: t.name, color: _color, canLogout: !isActing, hasSettings: hasSettings);
          }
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
                            backgroundImage: hasLogo ? CachedNetworkImageProvider(_logoUrl!) : null,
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
                _links(context, _color, [
                  if (allowed('/imobgrowth/conteudo'))
                    (icon: Icons.article_rounded, title: 'Blog e medição', subtitle: 'Artigos, lançamentos, Analytics e Pixel', path: '/imobgrowth/conteudo'),
                  if (allowed('/imobgrowth/whatsapp'))
                    (icon: Icons.chat_rounded, title: 'WhatsApp', subtitle: 'Conecte o número e atenda dentro do lead', path: '/imobgrowth/whatsapp'),
                  if (allowed('/imobgrowth/indicadores'))
                    (icon: Icons.insights_rounded, title: 'Indicadores', subtitle: 'Conversão, origem dos leads, vendas e comissões', path: '/imobgrowth/indicadores'),
                  if (allowed('/imobgrowth/equipe'))
                    (icon: Icons.groups_rounded, title: 'Equipe', subtitle: 'Corretores, distribuição de leads e desempenho', path: '/imobgrowth/equipe'),
                ]),
                _links(context, _color, [
                  if (allowed('/imobgrowth/plano'))
                    (
                      icon: Icons.workspace_premium_rounded,
                      title: 'Meu plano',
                      subtitle: (t.planName ?? '').isNotEmpty
                          ? '${t.planName} · veja o que está incluso'
                          : 'Veja seu plano e o que está incluso',
                      path: '/imobgrowth/plano',
                    ),
                ], border: _color.withValues(alpha: 0.45)),
                _links(context, _color, [
                  if (hasSettings) _settingsLink,
                  if (allowed('/imobgrowth/suporte'))
                    (icon: Icons.support_agent_rounded, title: 'Suporte', subtitle: 'Fale com a gente, veja dúvidas frequentes e seus chamados', path: '/imobgrowth/suporte'),
                  (icon: Icons.assignment_turned_in_outlined, title: 'Termo de adesão', subtitle: 'Leia e veja sua confirmação', path: '/imobgrowth/termo'),
                ]),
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

typedef _Link = ({IconData icon, String title, String subtitle, String path});

const _Link _settingsLink = (
  icon: Icons.settings_rounded,
  title: 'Configurações',
  subtitle: 'Aparência e preferências do app',
  path: '/imobgrowth/configuracoes',
);

/// Cartão de atalhos do Perfil; sem nenhum atalho liberado, não aparece.
Widget _links(BuildContext context, Color color, List<_Link> links, {Color? border}) {
  if (links.isEmpty) return const SizedBox.shrink();
  return Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
    child: Material(
      color: context.imob.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: border ?? context.imob.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        for (final l in links)
          ListTile(
            onTap: () => context.push(l.path),
            leading: Icon(l.icon, color: color),
            title: Text(l.title, style: imobText(14, weight: FontWeight.w800)),
            subtitle: Text(l.subtitle, style: imobText(12, color: context.imob.textSec)),
            trailing: Icon(Icons.chevron_right_rounded, color: context.imob.textSec),
          ),
      ]),
    ),
  );
}

class _BrokerProfile extends ConsumerWidget {
  final String tenantName;
  final Color color;
  final bool canLogout;
  final bool hasSettings;
  const _BrokerProfile({required this.tenantName, required this.color, required this.canLogout, required this.hasSettings});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final allowed = ref.watch(screenGateProvider);
    return ImobCentered(
      maxWidth: 680,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 130),
        children: [
          ImobHeader(eyebrow: tenantName, title: 'Perfil'),
          _links(context, color, [
            if (hasSettings) _settingsLink,
            if (allowed('/imobgrowth/suporte'))
              (icon: Icons.support_agent_rounded, title: 'Suporte', subtitle: 'Fale com a gente', path: '/imobgrowth/suporte'),
          ]),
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
}
