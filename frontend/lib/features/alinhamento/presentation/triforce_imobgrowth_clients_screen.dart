import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flow_os/core/auth/auth_service.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';

const _kImobAccent = Color(0xFF0EA5E9);
const _kClientsRoute = '/alinhamento/operacao/infra-ia/imobgrowth/clientes';

String _slugify(String text) {
  const from = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const to = 'aaaaaeeeeiiiiooooouuuucn';
  var s = text.toLowerCase();
  for (var i = 0; i < from.length; i++) {
    s = s.replaceAll(from[i], to[i]);
  }
  s = s.replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');
  return s.length > 60 ? s.substring(0, 60) : s;
}

void _snack(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(msg),
    backgroundColor: error ? const Color(0xFFB91C1C) : const Color(0xFF065F46),
  ));
}

Future<void> _open(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

/// Triforce › Operação › Infraestruturas de IA › ImobGrowth › Clientes
class TriforceImobGrowthClientsScreen extends ConsumerStatefulWidget {
  const TriforceImobGrowthClientsScreen({super.key});

  @override
  ConsumerState<TriforceImobGrowthClientsScreen> createState() => _ClientsState();
}

class _ClientsState extends ConsumerState<TriforceImobGrowthClientsScreen> {
  final _search = TextEditingController();
  String _status = 'all';

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<ImobTenant> _filter(List<ImobTenant> all) {
    final q = _search.text.trim().toLowerCase();
    return all.where((t) {
      if (_status != 'all' && t.status != _status) return false;
      if (q.isEmpty) return true;
      return [t.name, t.slug, t.customDomain, t.loginEmail, t.city]
          .whereType<String>()
          .any((v) => v.toLowerCase().contains(q));
    }).toList();
  }

  Future<void> _create() async {
    final created = await showDialog<bool>(context: context, builder: (_) => const _NewClientDialog());
    if (created == true) ref.invalidate(imobAdminTenantsProvider);
  }

  Future<void> _toggleStatus(ImobTenant t) async {
    final next = t.isActive ? 'suspended' : 'active';
    try {
      await ref.read(imobGrowthRepositoryProvider).adminUpdateTenant(t.id, {'status': next});
      ref.invalidate(imobAdminTenantsProvider);
      if (mounted) _snack(context, next == 'active' ? '${t.name} reativado.' : '${t.name} suspenso (site e app bloqueados).');
    } catch (e) {
      if (mounted) _snack(context, 'Erro: $e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(imobAdminTenantsProvider);
    return AlnScaffold(
      navIndex: AlnBottomNav.infraIa,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Row(children: [
          const Icon(Icons.real_estate_agent_rounded, color: _kImobAccent),
          const SizedBox(width: 10),
          Flexible(child: Text('ImobGrowth · Clientes', style: alnText(18, weight: FontWeight.w800))),
        ]),
        actions: [
          IconButton(
            tooltip: 'Atualizar',
            onPressed: () => ref.invalidate(imobAdminTenantsProvider),
            icon: const Icon(Icons.refresh_rounded, color: kAlnTextSec),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: _kImobAccent),
              onPressed: _create,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Novo cliente'),
            ),
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Erro ao carregar clientes: $e', style: alnText(13, color: Colors.redAccent)),
          ),
        ),
        data: (all) {
          final list = _filter(all);
          final active = all.where((t) => t.isActive).length;
          final published = all.fold<int>(0, (s, t) => s + t.publishedCount);
          final domains = all.where((t) => (t.customDomain ?? '').isNotEmpty).length;
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(imobAdminTenantsProvider),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
              children: [
                Text(
                  'Infraestrutura de IA white-label para corretores: cada cliente ganha o app para cadastrar imóveis '
                  'e um site-catálogo próprio para enviar aos compradores.',
                  style: alnText(12.5, color: kAlnTextSec),
                ),
                const SizedBox(height: 14),
                Wrap(spacing: 10, runSpacing: 10, children: [
                  _Kpi(label: 'Clientes ativos', value: '$active', icon: Icons.verified_user_rounded),
                  _Kpi(label: 'Imóveis publicados', value: '$published', icon: Icons.home_work_rounded),
                  _Kpi(label: 'Domínios próprios', value: '$domains', icon: Icons.language_rounded),
                ]),
                const SizedBox(height: 16),
                Row(children: [
                  Expanded(
                    child: TextField(
                      controller: _search,
                      style: alnText(13),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'Buscar por nome, slug, domínio ou e-mail',
                        hintStyle: alnText(13, color: kAlnTextSec),
                        prefixIcon: const Icon(Icons.search_rounded, color: kAlnTextSec, size: 20),
                        filled: true,
                        fillColor: kAlnSurface,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  DropdownButton<String>(
                    value: _status,
                    dropdownColor: kAlnSurfaceAlt,
                    underline: const SizedBox.shrink(),
                    style: alnText(13),
                    items: const [
                      DropdownMenuItem(value: 'all', child: Text('Todos')),
                      DropdownMenuItem(value: 'active', child: Text('Ativos')),
                      DropdownMenuItem(value: 'suspended', child: Text('Suspensos')),
                    ],
                    onChanged: (v) => setState(() => _status = v ?? 'all'),
                  ),
                ]),
                const SizedBox(height: 14),
                if (list.isEmpty)
                  _EmptyState(onCreate: all.isEmpty ? _create : null)
                else
                  for (final t in list)
                    _ClientCard(
                      tenant: t,
                      onOpen: () => context.go('$_kClientsRoute/${t.id}'),
                      onToggle: () => _toggleStatus(t),
                    ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Kpi extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  const _Kpi({required this.label, required this.value, required this.icon});

  @override
  Widget build(BuildContext context) => Container(
        width: 190,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: kAlnSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: kAlnBorder),
        ),
        child: Row(children: [
          Icon(icon, color: _kImobAccent, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(value, style: alnText(20, weight: FontWeight.w800)),
              Text(label, style: alnText(11.5, color: kAlnTextSec)),
            ]),
          ),
        ]),
      );
}

class _EmptyState extends StatelessWidget {
  final VoidCallback? onCreate;
  const _EmptyState({this.onCreate});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: kAlnSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: kAlnBorder),
        ),
        child: Column(children: [
          const Icon(Icons.real_estate_agent_outlined, color: _kImobAccent, size: 40),
          const SizedBox(height: 10),
          Text(onCreate == null ? 'Nenhum cliente encontrado.' : 'Nenhum cliente ImobGrowth ainda.',
              style: alnText(14, weight: FontWeight.w700)),
          if (onCreate != null) ...[
            const SizedBox(height: 6),
            Text('Crie o primeiro: ele recebe login no app e um site-catálogo.',
                style: alnText(12.5, color: kAlnTextSec), textAlign: TextAlign.center),
            const SizedBox(height: 14),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: _kImobAccent),
              onPressed: onCreate,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Novo cliente'),
            ),
          ],
        ]),
      );
}

class _ClientCard extends StatelessWidget {
  final ImobTenant tenant;
  final VoidCallback onOpen;
  final VoidCallback onToggle;
  const _ClientCard({required this.tenant, required this.onOpen, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final t = tenant;
    final site = ImobUrls.site(t);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.isActive ? kAlnBorder : const Color(0xFF7F1D1D)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: t.color.withValues(alpha: 0.2),
                backgroundImage: t.logoUrl != null ? NetworkImage(t.logoUrl!) : null,
                child: t.logoUrl == null
                    ? Text(t.name.isEmpty ? '?' : t.name[0].toUpperCase(),
                        style: alnText(16, weight: FontWeight.w800, color: t.color))
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t.name, style: alnText(15, weight: FontWeight.w800)),
                  Text(
                    [t.loginEmail ?? 'sem login', if (t.city != null) t.city!].join(' · '),
                    style: alnText(12, color: kAlnTextSec),
                  ),
                ]),
              ),
              _StatusChip(active: t.isActive),
            ]),
            const SizedBox(height: 10),
            Wrap(spacing: 14, runSpacing: 6, children: [
              _Meta(icon: Icons.home_work_outlined, text: '${t.propertyCount} imóveis (${t.publishedCount} no site)'),
              _Meta(icon: Icons.link_rounded, text: site.replaceFirst('https://', '')),
            ]),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              _ActionBtn(
                icon: Icons.copy_rounded,
                label: 'Copiar link do site',
                onTap: () {
                  Clipboard.setData(ClipboardData(text: site));
                  _snack(context, 'Link copiado: $site');
                },
              ),
              _ActionBtn(icon: Icons.open_in_new_rounded, label: 'Abrir site', onTap: () => _open(site)),
              _ActionBtn(icon: Icons.phone_iphone_rounded, label: 'Abrir app', onTap: () => _open(ImobUrls.appUrl)),
              _ActionBtn(icon: Icons.edit_rounded, label: 'Gerenciar', onTap: onOpen),
              _ActionBtn(
                icon: t.isActive ? Icons.pause_circle_outline_rounded : Icons.play_circle_outline_rounded,
                label: t.isActive ? 'Suspender' : 'Reativar',
                onTap: onToggle,
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final bool active;
  const _StatusChip({required this.active});

  @override
  Widget build(BuildContext context) {
    final c = active ? const Color(0xFF10B981) : const Color(0xFFEF4444);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(20)),
      child: Text(active ? 'ATIVO' : 'SUSPENSO', style: alnText(10, weight: FontWeight.w800, color: c)),
    );
  }
}

class _Meta extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Meta({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 15, color: kAlnTextSec),
        const SizedBox(width: 5),
        Text(text, style: alnText(12, color: kAlnTextSec)),
      ]);
}

class _ActionBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _ActionBtn({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          side: const BorderSide(color: kAlnBorder),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          visualDensity: VisualDensity.compact,
        ),
        onPressed: onTap,
        icon: Icon(icon, size: 16, color: _kImobAccent),
        label: Text(label, style: alnText(12, weight: FontWeight.w600)),
      );
}

// ── Formulário compartilhado (novo/editar) ───────────────────────────────────

class _Field extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? hint;
  final bool obscure;
  final TextInputType? keyboard;
  final int maxLines;
  final ValueChanged<String>? onChanged;
  const _Field(this.controller, this.label,
      {this.hint, this.obscure = false, this.keyboard, this.maxLines = 1, this.onChanged});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: controller,
          obscureText: obscure,
          keyboardType: keyboard,
          maxLines: maxLines,
          onChanged: onChanged,
          style: alnText(13),
          decoration: InputDecoration(
            labelText: label,
            hintText: hint,
            labelStyle: alnText(12.5, color: kAlnTextSec),
            hintStyle: alnText(12.5, color: Colors.white24),
            isDense: true,
            filled: true,
            fillColor: kAlnSurfaceAlt,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
          ),
        ),
      );
}

class _NewClientDialog extends ConsumerStatefulWidget {
  const _NewClientDialog();

  @override
  ConsumerState<_NewClientDialog> createState() => _NewClientDialogState();
}

class _NewClientDialogState extends ConsumerState<_NewClientDialog> {
  final _name = TextEditingController();
  final _slug = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _whats = TextEditingController();
  final _creci = TextEditingController();
  final _creciUf = TextEditingController();
  final _city = TextEditingController();
  final _domain = TextEditingController();
  bool _slugTouched = false;
  bool _saving = false;
  String? _error;
  ImobTenant? _created; // tenant criado, mas login ainda não

  @override
  void dispose() {
    for (final c in [_name, _slug, _email, _pass, _whats, _creci, _creciUf, _city, _domain]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    if (_name.text.trim().isEmpty || _slug.text.trim().length < 3) {
      setState(() => _error = 'Informe o nome e um slug com ao menos 3 caracteres.');
      return;
    }
    if (!email.contains('@') || _pass.text.length < 6) {
      setState(() => _error = 'Informe um e-mail válido e uma senha com no mínimo 6 caracteres.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final repo = ref.read(imobGrowthRepositoryProvider);
    try {
      _created ??= await repo.adminCreateTenant({
        'name': _name.text.trim(),
        'slug': _slug.text.trim(),
        'ownerName': _name.text.trim(),
        'email': email,
        'whatsapp': _whats.text.trim(),
        'creci': _creci.text.trim(),
        'creciState': _creciUf.text.trim(),
        'city': _city.text.trim(),
        if (_domain.text.trim().isNotEmpty) 'customDomain': _domain.text.trim(),
      });
      final token = (await SharedPreferences.getInstance()).getString('auth_jwt_token') ?? '';
      await ref.read(authServiceProvider).createUser(
            token: token,
            email: email,
            password: _pass.text,
            role: 'imobgrowth_admin',
            username: 'imob-${_created!.slug}',
            organizationSlug: _created!.slug,
          );
      if (!mounted) return;
      _snack(context, 'Cliente ${_created!.name} criado. Login: $email');
      Navigator.of(context).pop(true);
    } catch (e) {
      final msg = '$e'.replaceFirst('Exception: ', '');
      setState(() {
        _saving = false;
        _error = _created == null
            ? msg
            : 'Cliente criado, mas o login falhou: $msg. Ajuste o e-mail/senha e tente de novo.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final locked = _created != null;
    return AlertDialog(
      backgroundColor: kAlnSurface,
      title: Text('Novo cliente · ImobGrowth', style: alnText(16, weight: FontWeight.w800)),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            _Field(_name, 'Nome do corretor / imobiliária *', onChanged: locked
                ? null
                : (v) {
                    if (!_slugTouched) _slug.text = _slugify(v);
                  }),
            _Field(_slug, 'Slug (endereço do site) *',
                hint: 'assis-almeida', onChanged: (_) => _slugTouched = true),
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('${ImobUrls.catalogBase}/${_slug.text.isEmpty ? '<slug>' : _slug.text}',
                    style: alnText(11.5, color: kAlnTextSec)),
              ),
            ),
            _Field(_email, 'E-mail de login *', keyboard: TextInputType.emailAddress),
            _Field(_pass, 'Senha inicial (mín. 6) *', obscure: true),
            _Field(_whats, 'WhatsApp', hint: '(85) 99999-9999', keyboard: TextInputType.phone),
            Row(children: [
              Expanded(flex: 3, child: _Field(_creci, 'CRECI')),
              const SizedBox(width: 8),
              Expanded(flex: 1, child: _Field(_creciUf, 'UF')),
            ]),
            _Field(_city, 'Cidade'),
            _Field(_domain, 'Domínio próprio (opcional)', hint: 'assisalmeida.com.br'),
            if (_error != null)
              Text(_error!, style: alnText(12.5, color: Colors.redAccent)),
          ]),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(_created != null),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: _kImobAccent),
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(locked ? 'Tentar criar login' : 'Criar cliente'),
        ),
      ],
    );
  }
}

// ── Detalhe / edição de um cliente ───────────────────────────────────────────

class TriforceImobGrowthClientDetailScreen extends ConsumerStatefulWidget {
  final String tenantId;
  const TriforceImobGrowthClientDetailScreen({super.key, required this.tenantId});

  @override
  ConsumerState<TriforceImobGrowthClientDetailScreen> createState() => _DetailState();
}

class _DetailState extends ConsumerState<TriforceImobGrowthClientDetailScreen> {
  ImobTenant? _t;
  String? _error;
  bool _saving = false;
  final _name = TextEditingController();
  final _whats = TextEditingController();
  final _creci = TextEditingController();
  final _creciUf = TextEditingController();
  final _city = TextEditingController();
  final _domain = TextEditingController();
  final _color = TextEditingController();
  final _about = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [_name, _whats, _creci, _creciUf, _city, _domain, _color, _about]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final t = await ref.read(imobGrowthRepositoryProvider).adminGetTenant(widget.tenantId);
      _fill(t);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  void _fill(ImobTenant t) {
    _name.text = t.name;
    _whats.text = t.whatsapp ?? '';
    _creci.text = t.creci ?? '';
    _creciUf.text = t.creciState ?? '';
    _city.text = t.city ?? '';
    _domain.text = t.customDomain ?? '';
    _color.text = t.primaryColor ?? '#0EA5E9';
    _about.text = t.about ?? '';
    if (mounted) setState(() => _t = t);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final t = await ref.read(imobGrowthRepositoryProvider).adminUpdateTenant(widget.tenantId, {
        'name': _name.text.trim(),
        'whatsapp': _whats.text.trim(),
        'creci': _creci.text.trim(),
        'creciState': _creciUf.text.trim(),
        'city': _city.text.trim(),
        'customDomain': _domain.text.trim(),
        'primaryColor': _color.text.trim(),
        'about': _about.text.trim(),
      });
      ref.invalidate(imobAdminTenantsProvider);
      _fill(t.copyWithCounts(_t));
      if (mounted) _snack(context, 'Cliente atualizado.');
    } catch (e) {
      if (mounted) _snack(context, '$e'.replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _manageProperties() {
    final t = _t;
    if (t == null) return;
    ref.read(imobActingTenantSlugProvider.notifier).state = t.slug;
    context.push('/imobgrowth/imoveis');
  }

  @override
  Widget build(BuildContext context) {
    final t = _t;
    return AlnScaffold(
      navIndex: AlnBottomNav.infraIa,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go(_kClientsRoute),
        ),
        title: Text(t?.name ?? 'Cliente', style: alnText(17, weight: FontWeight.w800)),
      ),
      body: _error != null
          ? Center(child: Text(_error!, style: alnText(13, color: Colors.redAccent)))
          : t == null
              ? const Center(child: CircularProgressIndicator())
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                      children: [
                        _Section(
                          title: 'Acessos',
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            _LinkRow(label: 'Site-catálogo', url: ImobUrls.site(t)),
                            if ((t.customDomain ?? '').isNotEmpty)
                              _LinkRow(label: 'Link alternativo', url: '${ImobUrls.catalogBase}/${t.slug}'),
                            _LinkRow(label: 'App do corretor', url: ImobUrls.appUrl),
                            const SizedBox(height: 6),
                            Text('Login: ${t.loginEmail ?? '— nenhum usuário vinculado'}',
                                style: alnText(12.5, color: kAlnTextSec)),
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(backgroundColor: _kImobAccent),
                              onPressed: _manageProperties,
                              icon: const Icon(Icons.home_work_rounded, size: 18),
                              label: Text('Gerenciar imóveis (${t.propertyCount})'),
                            ),
                          ]),
                        ),
                        _Section(
                          title: 'Dados do cliente',
                          child: Column(children: [
                            _Field(_name, 'Nome'),
                            _Field(_whats, 'WhatsApp (botão do site)'),
                            Row(children: [
                              Expanded(flex: 3, child: _Field(_creci, 'CRECI')),
                              const SizedBox(width: 8),
                              Expanded(child: _Field(_creciUf, 'UF')),
                            ]),
                            _Field(_city, 'Cidade'),
                            _Field(_color, 'Cor da marca', hint: '#0EA5E9'),
                            _Field(_about, 'Sobre (aparece no site)', maxLines: 3),
                          ]),
                        ),
                        _Section(
                          title: 'Domínio próprio',
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            _Field(_domain, 'Domínio', hint: 'assisalmeida.com.br'),
                            Text('Para ativar o domínio:', style: alnText(12.5, weight: FontWeight.w700)),
                            const SizedBox(height: 6),
                            for (final step in const [
                              '1. Salve o domínio aqui.',
                              '2. No registro.br (ou onde o domínio está), aponte: registro A @ → 76.76.21.21 '
                                  'e CNAME www → cname.vercel-dns.com.',
                              '3. Adicione o domínio (com e sem www) no projeto da pagina na Vercel (sites.fgaos.com.br).',
                              '4. Aguarde a propagação do DNS e o certificado SSL (até algumas horas).',
                            ])
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text(step, style: alnText(12, color: kAlnTextSec)),
                              ),
                          ]),
                        ),
                        const SizedBox(height: 6),
                        Row(children: [
                          OutlinedButton(
                            onPressed: _saving
                                ? null
                                : () async {
                                    await ref.read(imobGrowthRepositoryProvider).adminUpdateTenant(
                                        t.id, {'status': t.isActive ? 'suspended' : 'active'});
                                    ref.invalidate(imobAdminTenantsProvider);
                                    await _load();
                                  },
                            child: Text(t.isActive ? 'Suspender cliente' : 'Reativar cliente'),
                          ),
                          const Spacer(),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(backgroundColor: _kImobAccent),
                            onPressed: _saving ? null : _save,
                            icon: const Icon(Icons.save_rounded, size: 18),
                            label: const Text('Salvar'),
                          ),
                        ]),
                      ],
                    ),
                  ),
                ),
    );
  }
}

extension on ImobTenant {
  /// Mantém contagens/login do registro anterior (o update não devolve agregados).
  ImobTenant copyWithCounts(ImobTenant? prev) => ImobTenant(
        id: id,
        slug: slug,
        name: name,
        ownerName: ownerName,
        email: email,
        whatsapp: whatsapp,
        creci: creci,
        creciState: creciState,
        city: city,
        logoUrl: logoUrl,
        primaryColor: primaryColor,
        about: about,
        customDomain: customDomain,
        status: status,
        propertyCount: prev?.propertyCount ?? propertyCount,
        publishedCount: prev?.publishedCount ?? publishedCount,
        loginEmail: prev?.loginEmail ?? loginEmail,
      );
}

class _Section extends StatelessWidget {
  final String title;
  final Widget child;
  const _Section({required this.title, required this.child});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: kAlnSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: kAlnBorder),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: alnText(14, weight: FontWeight.w800)),
          const SizedBox(height: 10),
          child,
        ]),
      );
}

class _LinkRow extends StatelessWidget {
  final String label;
  final String url;
  const _LinkRow({required this.label, required this.url});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(children: [
          SizedBox(width: 120, child: Text(label, style: alnText(12.5, color: kAlnTextSec))),
          Expanded(child: SelectableText(url, style: alnText(12.5, color: _kImobAccent))),
          IconButton(
            tooltip: 'Copiar',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.copy_rounded, size: 16, color: kAlnTextSec),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: url));
              _snack(context, 'Link copiado.');
            },
          ),
          IconButton(
            tooltip: 'Abrir',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.open_in_new_rounded, size: 16, color: kAlnTextSec),
            onPressed: () => _open(url),
          ),
        ]),
      );
}
