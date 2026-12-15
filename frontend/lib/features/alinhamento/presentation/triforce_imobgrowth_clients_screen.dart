import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import 'package:flow_os/core/auth/auth_service.dart';
import 'package:flow_os/features/imobgrowth/data/imob_plan_catalog.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';

const _kImobAccent = Color(0xFF0EA5E9);
const _kClientsRoute = '/alinhamento/operacao/infra-ia/imobgrowth/clientes';
const _kClientsListRoute = '/alinhamento/operacao/clientes';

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

String _brl(double v) {
  final cents = (v * 100).round();
  final intPart = (cents ~/ 100).abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) buf.write('.');
    buf.write(intPart[i]);
  }
  final dec = (cents.abs() % 100).toString().padLeft(2, '0');
  return 'R\$ ${cents < 0 ? '-' : ''}$buf,$dec';
}

const _kPaymentColors = {
  'em_dia': Color(0xFF10B981),
  'atrasado': Color(0xFFEF4444),
  'cortesia': Color(0xFFA78BFA),
  'cancelado': Color(0xFF94A3B8),
};

/// Saúde e onboarding calculados a partir do uso do cliente.
extension _ImobHealth on ImobTenant {
  /// Passos do onboarding: (rótulo, concluído).
  List<(String, bool)> get onboarding => [
        ('Perfil completo', (whatsapp ?? '').isNotEmpty && (city ?? '').isNotEmpty && (about ?? '').isNotEmpty),
        ('Logo', (logoUrl ?? '').isNotEmpty),
        ('5+ imóveis no site', publishedCount >= 5),
        ('Domínio próprio', (customDomain ?? '').isNotEmpty),
        ('Primeiro lead', leadsTotal > 0),
      ];

  int get onboardingDone => onboarding.where((e) => e.$2).length;

  DateTime? get _lastSeen => DateTime.tryParse(lastSeenAt ?? '')?.toLocal();

  /// Sinais de saúde: (rótulo, ok).
  List<(String, bool)> get healthSignals {
    final seen = _lastSeen;
    return [
      ('Atualizou imóveis nos últimos 30 dias', recentPropertyCount > 0),
      ('Recebeu leads ou cliques no mês', leadsMonth + whatsappClicksMonth > 0),
      ('Usou o app nos últimos 14 dias', seen != null && DateTime.now().difference(seen).inDays <= 14),
    ];
  }

  /// verde | amarelo | vermelho | inativo
  String get health {
    if (!isActive || isCanceled) return 'inativo';
    final ok = healthSignals.where((e) => e.$2).length;
    return ok == 3 ? 'verde' : (ok == 2 ? 'amarelo' : 'vermelho');
  }

  String get lastSeenLabel {
    final seen = _lastSeen;
    if (seen == null) return 'nunca usou o app';
    final d = DateTime.now().difference(seen);
    if (d.inHours < 24) return 'usou o app hoje';
    return 'último uso há ${d.inDays} d';
  }
}

const _kHealth = {
  'verde': (Color(0xFF10B981), 'Saudável'),
  'amarelo': (Color(0xFFF59E0B), 'Atenção'),
  'vermelho': (Color(0xFFEF4444), 'Em risco'),
  'inativo': (Color(0xFF94A3B8), 'Inativo'),
};

/// Triforce › Operação › Infraestruturas de IA › ImobGrowth › Clientes
class TriforceImobGrowthClientsScreen extends ConsumerStatefulWidget {
  /// Quando true, vira só o corpo (sem AlnScaffold), para ficar dentro da aba
  /// "Clientes" da tela unificada Clientes & Leads.
  final bool embedded;
  const TriforceImobGrowthClientsScreen({super.key, this.embedded = false});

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
      if (_status == 'atrasado' && t.paymentStatus != 'atrasado') return false;
      if (_status == 'risco' && t.health != 'vermelho') return false;
      if ((_status == 'active' || _status == 'suspended') && t.status != _status) return false;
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
    if (widget.embedded) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: _kImobAccent,
          onPressed: _create,
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text('Novo cliente'),
        ),
        body: _buildBody(async),
      );
    }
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
            tooltip: 'Chamados de suporte',
            onPressed: () => context.push('/alinhamento/operacao/infra-ia/imobgrowth/suporte'),
            icon: const Icon(Icons.support_agent_rounded, color: kAlnTextSec),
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
      body: _buildBody(async),
    );
  }

  Widget _buildBody(AsyncValue<List<ImobTenant>> async) {
    return async.when(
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
          final paying = all.where((t) => t.isPaying).toList();
          final mrr = paying.fold<double>(0, (s, t) => s + t.monthlyFee);
          final late = all.where((t) => t.isActive && t.paymentStatus == 'atrasado').toList();
          final lateValue = late.fold<double>(0, (s, t) => s + t.monthlyFee);
          final now = DateTime.now();
          final canceledMonth = all.where((t) {
            final d = DateTime.tryParse(t.canceledAt ?? '');
            return d != null && d.year == now.year && d.month == now.month;
          }).length;
          final leadsMonth = all.fold<int>(0, (s, t) => s + t.leadsMonth);
          final clicksMonth = all.fold<int>(0, (s, t) => s + t.whatsappClicksMonth);
          final atRisk = all.where((t) => t.health == 'vermelho').length;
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
                  _Kpi(label: 'MRR (${paying.length} pagantes)', value: _brl(mrr), icon: Icons.payments_rounded),
                  _Kpi(
                    label: 'Ticket médio',
                    value: paying.isEmpty ? '—' : _brl(mrr / paying.length),
                    icon: Icons.sell_rounded,
                  ),
                  _Kpi(
                    label: 'Atrasados (${_brl(lateValue)})',
                    value: '${late.length}',
                    icon: Icons.warning_amber_rounded,
                    color: late.isEmpty ? null : const Color(0xFFEF4444),
                  ),
                  _Kpi(label: 'Cancelados no mês', value: '$canceledMonth', icon: Icons.person_off_rounded),
                  _Kpi(label: 'Clientes ativos', value: '$active', icon: Icons.verified_user_rounded),
                  _Kpi(
                    label: 'Em risco',
                    value: '$atRisk',
                    icon: Icons.monitor_heart_rounded,
                    color: atRisk == 0 ? null : const Color(0xFFF59E0B),
                  ),
                  _Kpi(label: 'Leads no mês ($clicksMonth cliques)', value: '$leadsMonth', icon: Icons.mark_chat_unread_rounded),
                  _Kpi(label: 'Imóveis publicados', value: '$published', icon: Icons.home_work_rounded),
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
                      DropdownMenuItem(value: 'atrasado', child: Text('Pagamento atrasado')),
                      DropdownMenuItem(value: 'risco', child: Text('Em risco')),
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
    );
  }
}

class _Kpi extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color? color;
  const _Kpi({required this.label, required this.value, required this.icon, this.color});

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
          Icon(icon, color: color ?? _kImobAccent, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(value, style: alnText(20, weight: FontWeight.w800, color: color ?? Colors.white)),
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
              _HealthChip(tenant: t),
              const SizedBox(width: 6),
              _StatusChip(active: t.isActive),
            ]),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              _PaymentChip(status: t.paymentStatus),
              Text(
                [
                  t.planName ?? 'Sem plano',
                  if (t.monthlyFee > 0) '${_brl(t.monthlyFee)}/mês',
                  if (t.billingDay != null) 'vence dia ${t.billingDay}',
                ].join(' · '),
                style: alnText(12.5, weight: FontWeight.w700),
              ),
            ]),
            const SizedBox(height: 8),
            Wrap(spacing: 14, runSpacing: 6, children: [
              _Meta(icon: Icons.home_work_outlined, text: '${t.propertyCount} imóveis (${t.publishedCount} no site)'),
              _Meta(
                icon: Icons.mark_chat_unread_outlined,
                text: '${t.leadsMonth} leads · ${t.whatsappClicksMonth} cliques no mês',
              ),
              _Meta(icon: Icons.schedule_rounded, text: t.lastSeenLabel),
              _Meta(icon: Icons.checklist_rounded, text: 'Onboarding ${t.onboardingDone}/${t.onboarding.length}'),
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

class _PaymentChip extends StatelessWidget {
  final String status;
  const _PaymentChip({required this.status});

  @override
  Widget build(BuildContext context) {
    final c = _kPaymentColors[status] ?? kAlnTextSec;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(20)),
      child: Text((kImobPaymentStatuses[status] ?? status).toUpperCase(),
          style: alnText(10, weight: FontWeight.w800, color: c)),
    );
  }
}

class _HealthChip extends StatelessWidget {
  final ImobTenant tenant;
  const _HealthChip({required this.tenant});

  @override
  Widget build(BuildContext context) {
    final (c, label) = _kHealth[tenant.health]!;
    return Tooltip(
      message: [for (final (l, ok) in tenant.healthSignals) '${ok ? '✓' : '✗'} $l'].join('\n'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: c.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.circle, size: 8, color: c),
          const SizedBox(width: 5),
          Text(label.toUpperCase(), style: alnText(10, weight: FontWeight.w800, color: c)),
        ]),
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

const _kNoPlan = '';
const _kCustomPlan = '__custom';

String _moneyText(double v) => v == 0 ? '' : v.toStringAsFixed(2).replaceAll('.', ',');

/// Plano do cliente: um dos planos publicados em Precificação › Planos do site,
/// ou um nome livre (legado / negociação especial).
class _PlanPicker extends ConsumerWidget {
  final String value; // planId, [_kNoPlan] ou [_kCustomPlan]
  final TextEditingController customName;
  final void Function(String value, ImobSitePlan? plan) onChanged;
  const _PlanPicker({required this.value, required this.customName, required this.onChanged});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plans = ref.watch(imobPlanCatalogProvider).valueOrNull?.published?.plans ?? const <ImobSitePlan>[];
    final known = value == _kNoPlan || value == _kCustomPlan || plans.any((p) => p.id == value);
    final current = known ? value : _kCustomPlan;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: DropdownButtonFormField<String>(
          key: ValueKey('plan-$current-${plans.length}'),
          initialValue: current,
          isExpanded: true,
          isDense: true,
          dropdownColor: kAlnSurfaceAlt,
          style: alnText(13),
          decoration: InputDecoration(
            labelText: 'Plano',
            labelStyle: alnText(12.5, color: kAlnTextSec),
            isDense: true,
            filled: true,
            fillColor: kAlnSurfaceAlt,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
          ),
          items: [
            DropdownMenuItem(value: _kNoPlan, child: Text('Sem plano', style: alnText(13, color: kAlnTextSec))),
            for (final p in plans)
              DropdownMenuItem(value: p.id, child: Text('${p.name} · ${_moneyText(p.monthlyPrice)}/mês', overflow: TextOverflow.ellipsis)),
            const DropdownMenuItem(value: _kCustomPlan, child: Text('Personalizado (nome livre)')),
          ],
          onChanged: (v) {
            if (v == null) return;
            ImobSitePlan? plan;
            for (final p in plans) {
              if (p.id == v) plan = p;
            }
            onChanged(v, plan);
          },
        ),
      ),
      if (current == _kCustomPlan) _Field(customName, 'Nome do plano personalizado', hint: 'Ex.: Parceria Assis'),
      if (plans.isEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text('Nenhum plano publicado. Publique em Precificação › Planos do site.',
              style: alnText(11.5, color: kAlnTextSec)),
        ),
    ]);
  }
}

/// Campos de plano enviados ao servidor: com planId, o nome vem do catálogo publicado.
/// Um planId que saiu do catálogo publicado vira plano personalizado (mantém o nome).
Map<String, dynamic> _planPayload(WidgetRef ref, String value, TextEditingController customName) {
  final published = ref.read(imobPlanCatalogProvider).valueOrNull?.published;
  final stale = value != _kNoPlan && value != _kCustomPlan && published != null && published.plan(value) == null;
  if (value == _kNoPlan) return {'planId': null, 'planName': null};
  if (value == _kCustomPlan || stale) return {'planId': null, 'planName': customName.text.trim()};
  return {'planId': value};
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
  final _plan = TextEditingController();
  final _fee = TextEditingController();
  String _planValue = _kNoPlan;
  bool _slugTouched = false;
  bool _saving = false;
  String? _error;
  ImobTenant? _created; // tenant criado, mas login ainda não

  @override
  void dispose() {
    for (final c in [_name, _slug, _email, _pass, _whats, _creci, _creciUf, _city, _domain, _plan, _fee]) {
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
        if (_planValue != _kNoPlan) ..._planPayload(ref, _planValue, _plan),
        if (_fee.text.trim().isNotEmpty) 'monthlyFee': _fee.text.trim().replaceAll('.', '').replaceAll(',', '.'),
        'startedAt': DateTime.now().toIso8601String().substring(0, 10),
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
            _PlanPicker(
              value: _planValue,
              customName: _plan,
              onChanged: (v, plan) => setState(() {
                _planValue = v;
                if (plan != null && _fee.text.trim().isEmpty) _fee.text = _moneyText(plan.monthlyPrice);
              }),
            ),
            _Field(_fee, 'Mensalidade (R\$)', hint: '199,90', keyboard: TextInputType.number),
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
  final _appName = TextEditingController();
  final _logo = TextEditingController();
  final _video = TextEditingController();
  final _color2 = TextEditingController();
  String _theme = 'dark';
  bool _uploadingLogo = false;
  bool _uploadingVideo = false;
  final _plan = TextEditingController();
  final _fee = TextEditingController();
  final _setup = TextEditingController();
  final _billingDay = TextEditingController();
  final _startedAt = TextEditingController();
  final _trialEndsAt = TextEditingController();
  final _billingNotes = TextEditingController();
  String _payment = 'em_dia';
  String _planValue = _kNoPlan;
  String? _snapshot; // payload logo após carregar/salvar, para "alterações não salvas"

  List<TextEditingController> get _controllers => [
        _name, _whats, _creci, _creciUf, _city, _domain, _color, _about,
        _appName, _logo, _video, _color2,
        _plan, _fee, _setup, _billingDay, _startedAt, _trialEndsAt, _billingNotes,
      ];

  bool get _dirty => _snapshot != null && jsonEncode(_payload()) != _snapshot;

  @override
  void initState() {
    super.initState();
    for (final c in _controllers) {
      c.addListener(_onEdit);
    }
    _load();
  }

  void _onEdit() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    for (final c in _controllers) {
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
    _appName.text = t.appName ?? '';
    _logo.text = t.logoUrl ?? '';
    _video.text = t.loginVideoUrl ?? '';
    _color2.text = t.secondaryColor ?? '#0B0C10';
    _theme = t.themeMode;
    String money(double v) => v == 0 ? '' : v.toStringAsFixed(2).replaceAll('.', ',');
    _plan.text = t.planName ?? '';
    _planValue = (t.planId ?? '').isNotEmpty
        ? t.planId!
        : (t.planName ?? '').isNotEmpty
            ? _kCustomPlan
            : _kNoPlan;
    _fee.text = money(t.monthlyFee);
    _setup.text = money(t.setupFee);
    _billingDay.text = t.billingDay?.toString() ?? '';
    _startedAt.text = (t.startedAt ?? '').length >= 10 ? t.startedAt!.substring(0, 10) : '';
    _trialEndsAt.text = (t.trialEndsAt ?? '').length >= 10 ? t.trialEndsAt!.substring(0, 10) : '';
    _billingNotes.text = t.billingNotes ?? '';
    _payment = kImobPaymentStatuses.containsKey(t.paymentStatus) ? t.paymentStatus : 'em_dia';
    _snapshot = jsonEncode(_payload());
    if (mounted) setState(() => _t = t);
  }

  Map<String, dynamic> _payload() => {
        'name': _name.text.trim(),
        'whatsapp': _whats.text.trim(),
        'creci': _creci.text.trim(),
        'creciState': _creciUf.text.trim(),
        'city': _city.text.trim(),
        'customDomain': _domain.text.trim(),
        'primaryColor': _color.text.trim(),
        'about': _about.text.trim(),
        'appName': _appName.text.trim(),
        'logoUrl': _logo.text.trim(),
        'loginVideoUrl': _video.text.trim(),
        'secondaryColor': _color2.text.trim(),
        'themeMode': _theme,
        ..._planPayload(ref, _planValue, _plan),
        'monthlyFee': _num(_fee.text),
        'setupFee': _num(_setup.text),
        'billingDay': _billingDay.text.trim().isEmpty ? null : int.tryParse(_billingDay.text.trim()),
        'startedAt': _startedAt.text.trim().isEmpty ? null : _startedAt.text.trim(),
        'trialEndsAt': _trialEndsAt.text.trim().isEmpty ? null : _trialEndsAt.text.trim(),
        'paymentStatus': _payment,
        'billingNotes': _billingNotes.text.trim(),
      };

  Future<void> _toggleStatus() async {
    final t = _t;
    if (t == null) return;
    try {
      await ref.read(imobGrowthRepositoryProvider).adminUpdateTenant(t.id, {'status': t.isActive ? 'suspended' : 'active'});
      ref.invalidate(imobAdminTenantsProvider);
      await _load();
      if (mounted) _snack(context, t.isActive ? '${t.name} suspenso (site e app bloqueados).' : '${t.name} reativado.');
    } catch (e) {
      if (mounted) _snack(context, '$e'.replaceFirst('Exception: ', ''), error: true);
    }
  }

  /// Troca o plano. Atualiza mensalidade/setup quando o valor atual ainda é o
  /// preço de tabela (vazio ou igual ao do plano anterior); valor negociado fica.
  void _selectPlan(String value, ImobSitePlan? plan, ImobSitePlan? previous) {
    setState(() {
      _planValue = value;
      if (plan == null) return;
      bool isTable(TextEditingController c, double? prev) {
        final v = double.tryParse(_num(c.text)) ?? 0;
        return c.text.trim().isEmpty || (prev != null && (v - prev).abs() < 0.005);
      }

      if (isTable(_fee, previous?.monthlyPrice)) _fee.text = _moneyText(plan.monthlyPrice);
      if (isTable(_setup, previous?.setupPrice)) _setup.text = _moneyText(plan.setupPrice);
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final t = await ref.read(imobGrowthRepositoryProvider).adminUpdateTenant(widget.tenantId, _payload());
      ref.invalidate(imobAdminTenantsProvider);
      _fill(t);
      await _load(); // recarrega com as métricas (o update não devolve agregados)
      if (mounted) _snack(context, 'Cliente atualizado.');
    } catch (e) {
      if (mounted) _snack(context, '$e'.replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _upload({required bool video}) async {
    final picker = ImagePicker();
    final XFile? file = video
        ? await picker.pickVideo(source: ImageSource.gallery)
        : await picker.pickImage(source: ImageSource.gallery, maxWidth: 1200, maxHeight: 1200, imageQuality: 88);
    if (file == null) return;
    setState(() => video ? _uploadingVideo = true : _uploadingLogo = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final url = await ref.read(authServiceProvider).uploadFile(
            token: prefs.getString('auth_jwt_token') ?? '',
            fileBytes: await file.readAsBytes(),
            filename: file.name,
          );
      if (!mounted) return;
      setState(() => (video ? _video : _logo).text = url);
    } catch (e) {
      if (mounted) _snack(context, 'Erro no upload: $e', error: true);
    } finally {
      if (mounted) setState(() => video ? _uploadingVideo = false : _uploadingLogo = false);
    }
  }

  /// Prompt para gerar logo/vídeo numa IA, anexando a imagem de referência do cliente.
  Future<void> _copyPrompt({required bool video}) async {
    final name = _appName.text.trim().isNotEmpty ? _appName.text.trim() : (_t?.name ?? 'o cliente');
    final primary = _color.text.trim().isNotEmpty ? _color.text.trim() : '#0EA5E9';
    final secondary = _color2.text.trim().isNotEmpty ? _color2.text.trim() : '#0B0C10';
    final dark = _theme != 'light';
    final prompt = video
        ? 'Use a imagem anexada (logo/identidade visual de "$name") como referência principal e crie um vídeo '
            'curto de abertura para a tela de login do app de um corretor de imóveis.\n\n'
            '- Formato: horizontal 16:9, 1920x1080, 6 a 8 segundos, loop perfeito (o último quadro se conecta ao primeiro).\n'
            '- Estilo: elegante, premium, minimalista e cinematográfico, com movimento lento e suave '
            '(partículas de luz, reflexos, névoa sutil ou câmera em dolly leve).\n'
            '- Cores: base ${dark ? 'escura' : 'clara'} em $secondary com detalhes e brilhos em $primary; '
            'mantenha as cores da imagem de referência.\n'
            '- A logo/símbolo da imagem pode surgir de forma discreta, sem distorcer.\n'
            '- Sem texto, sem legendas, sem pessoas, sem áudio.\n'
            '- Deixe a área central/direita com pouco contraste, pois o formulário de login aparece sobre o vídeo.\n'
            '- Entrega em MP4 (H.264), leve (idealmente abaixo de 8 MB).'
        : 'Use a imagem anexada como referência e recrie a logo de "$name" para um app de corretor de imóveis.\n\n'
            '- Mantenha fielmente o símbolo, o nome e a identidade da imagem de referência, '
            'apenas limpando, nivelando e melhorando a qualidade.\n'
            '- Fundo transparente (PNG), sem sombras no fundo, sem mockup.\n'
            '- Formato quadrado ou levemente horizontal, 1024x1024 px, com margem interna de cerca de 8%.\n'
            '- Cores principais: $primary e $secondary; funcione bem em fundo ${dark ? 'escuro' : 'claro'}.\n'
            '- Traço nítido e vetorial, boa legibilidade mesmo em tamanho pequeno (ícone de 32 px).\n'
            '- Sem texto extra além do nome da marca.';
    await Clipboard.setData(ClipboardData(text: prompt));
    if (mounted) _snack(context, video ? 'Prompt do vídeo copiado!' : 'Prompt da logo copiado!');
  }

  Widget _uploadField(TextEditingController c, String label, bool busy, bool video) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _Field(c, label, hint: 'https://...')),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: OutlinedButton.icon(
                  onPressed: busy ? null : () => _upload(video: video),
                  icon: busy
                      ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                      : Icon(video ? Icons.video_file_rounded : Icons.image_rounded, size: 16),
                  label: const Text('Enviar'),
                ),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              onPressed: () => _copyPrompt(video: video),
              icon: const Icon(Icons.copy_rounded, size: 14),
              label: Text(video ? 'Copiar prompt do vídeo' : 'Copiar prompt da logo'),
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: c,
            builder: (_, v, __) {
              final url = v.text.trim();
              if (!url.startsWith('http')) return const SizedBox(height: 10);
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _MediaPreview(url: url, video: video),
              );
            },
          ),
        ],
      );

  Widget _colorField(TextEditingController c, String label) => Row(children: [
        Expanded(child: _Field(c, label, hint: '#0EA5E9', onChanged: (_) => setState(() {}))),
        const SizedBox(width: 8),
        Container(
          width: 32,
          height: 32,
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: imobParseColor(c.text),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: kAlnBorder),
          ),
        ),
      ]);

  /// "1.234,56" → "1234.56" (0 quando vazio).
  String _num(String raw) {
    final s = raw.trim().replaceAll('R\$', '').replaceAll(' ', '');
    if (s.isEmpty) return '0';
    return s.contains(',') ? s.replaceAll('.', '').replaceAll(',', '.') : s;
  }

  void _manageProperties() {
    final t = _t;
    if (t == null) return;
    ref.read(imobActingTenantSlugProvider.notifier).state = t.slug;
    context.push('/imobgrowth/imoveis');
  }

  Widget _overviewTab(ImobTenant t) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          _Section(
            title: 'Acessos',
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _LinkRow(label: 'Site-catálogo', url: ImobUrls.site(t)),
              if ((t.customDomain ?? '').isNotEmpty)
                _LinkRow(label: 'Link alternativo', url: '${ImobUrls.catalogBase}/${t.slug}'),
              _LinkRow(label: 'App do corretor', url: ImobUrls.appUrl),
              const SizedBox(height: 6),
              Text('Login: ${t.loginEmail ?? '— nenhum usuário vinculado'}', style: alnText(12.5, color: kAlnTextSec)),
            ]),
          ),
          _Section(title: 'Saúde e onboarding', child: _HealthPanel(tenant: t)),
        ],
      );

  Widget _planTab(ImobTenant t) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          _Section(
            title: 'Plano do cliente',
            trailing: TextButton.icon(
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              onPressed: () => context.push('/alinhamento/operacao/infra-ia/imobgrowth/precificacao'),
              icon: const Icon(Icons.tune_rounded, size: 16),
              label: const Text('Editar planos'),
            ),
            child: _PlanSelector(
              value: _planValue,
              customName: _plan,
              fee: _fee,
              onSelect: _selectPlan,
              onUsePlanPrice: (plan) => setState(() {
                _fee.text = _moneyText(plan.monthlyPrice);
                _setup.text = _moneyText(plan.setupPrice);
              }),
            ),
          ),
          _Section(
            title: 'Cobrança',
            child: Column(children: [
              Row(children: [
                Expanded(child: _Field(_fee, 'Mensalidade (R\$)', keyboard: TextInputType.number)),
                const SizedBox(width: 8),
                Expanded(child: _Field(_setup, 'Setup (R\$)', keyboard: TextInputType.number)),
              ]),
              Row(children: [
                Expanded(child: _Field(_billingDay, 'Dia do vencimento', keyboard: TextInputType.number)),
                const SizedBox(width: 8),
                Expanded(child: _Field(_startedAt, 'Cliente desde', hint: 'AAAA-MM-DD')),
              ]),
              _Field(_trialEndsAt, 'Teste grátis até', hint: 'AAAA-MM-DD (vazio = sem teste)'),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final e in kImobPaymentStatuses.entries)
                    ChoiceChip(
                      label: Text(e.value),
                      selected: _payment == e.key,
                      selectedColor: (_kPaymentColors[e.key] ?? _kImobAccent).withValues(alpha: 0.25),
                      side: BorderSide(color: _payment == e.key ? (_kPaymentColors[e.key] ?? _kImobAccent) : kAlnBorder),
                      labelStyle: alnText(12.5,
                          weight: FontWeight.w700,
                          color: _payment == e.key ? (_kPaymentColors[e.key] ?? Colors.white) : kAlnTextSec),
                      onSelected: (_) => setState(() => _payment = e.key),
                    ),
                ]),
              ),
              _Field(_billingNotes, 'Anotações internas (o cliente não vê)', maxLines: 2),
              if (t.canceledAt != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Cancelado em ${t.canceledAt!.substring(0, 10)}', style: alnText(12, color: kAlnTextSec)),
                ),
            ]),
          ),
        ],
      );

  Widget _brandTab(ImobTenant t) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          _Section(
            title: 'App do cliente (white-label)',
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _Field(_appName, 'Nome do app', hint: t.name),
              _uploadField(_logo, 'Logo (URL)', _uploadingLogo, false),
              _uploadField(_video, 'Vídeo da tela de login (URL)', _uploadingVideo, true),
              Row(children: [
                Expanded(child: _colorField(_color, 'Cor primária')),
                const SizedBox(width: 12),
                Expanded(child: _colorField(_color2, 'Cor secundária')),
              ]),
              Text('Tema', style: alnText(12.5, color: kAlnTextSec)),
              const SizedBox(height: 6),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'dark', label: Text('Escuro'), icon: Icon(Icons.dark_mode_rounded, size: 16)),
                  ButtonSegment(value: 'light', label: Text('Claro'), icon: Icon(Icons.light_mode_rounded, size: 16)),
                ],
                selected: {_theme},
                onSelectionChanged: (s) => setState(() => _theme = s.first),
              ),
              const SizedBox(height: 6),
              Text('Salve para aplicar. O dashboard puxa esta configuração ao rodar o app deste cliente.',
                  style: alnText(11.5, color: kAlnTextSec)),
            ]),
          ),
        ],
      );

  Widget _dataTab(ImobTenant t) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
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
        ],
      );

  Widget _saveBar() => Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        decoration: const BoxDecoration(
          color: kAlnSurface,
          border: Border(top: BorderSide(color: kAlnBorder)),
        ),
        child: SafeArea(
          top: false,
          child: Row(children: [
            Icon(_dirty ? Icons.edit_note_rounded : Icons.cloud_done_rounded,
                size: 18, color: _dirty ? const Color(0xFFF59E0B) : kAlnTextSec),
            const SizedBox(width: 8),
            Expanded(
              child: Text(_dirty ? 'Alterações não salvas' : 'Tudo salvo',
                  style: alnText(12.5, weight: FontWeight.w600, color: _dirty ? const Color(0xFFF59E0B) : kAlnTextSec)),
            ),
            if (_dirty)
              TextButton(
                onPressed: _saving || _t == null ? null : () => _fill(_t!),
                child: const Text('Descartar'),
              ),
            const SizedBox(width: 6),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: _kImobAccent),
              onPressed: _saving || !_dirty ? null : _save,
              icon: _saving
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.save_rounded, size: 18),
              label: const Text('Salvar'),
            ),
          ]),
        ),
      );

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
          onPressed: () => context.go(_kClientsListRoute),
        ),
        title: Text(t?.name ?? 'Cliente', style: alnText(17, weight: FontWeight.w800)),
      ),
      body: _error != null
          ? Center(child: Text(_error!, style: alnText(13, color: Colors.redAccent)))
          : t == null
              ? const Center(child: CircularProgressIndicator())
              : DefaultTabController(
                  length: 4,
                  child: Column(children: [
                    Expanded(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 820),
                          child: NestedScrollView(
                            headerSliverBuilder: (context, _) => [
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                                  child: _ClientHero(
                                    tenant: t,
                                    planLabel: _planLabel(),
                                    feeLabel: _fee.text.trim().isEmpty ? null : 'R\$ ${_fee.text.trim()}/mês',
                                    onManageProperties: _manageProperties,
                                    onToggleStatus: _saving ? null : _toggleStatus,
                                  ),
                                ),
                              ),
                              SliverPersistentHeader(pinned: true, delegate: _TabsHeader()),
                            ],
                            body: TabBarView(children: [
                              _overviewTab(t),
                              _planTab(t),
                              _brandTab(t),
                              _dataTab(t),
                            ]),
                          ),
                        ),
                      ),
                    ),
                    _saveBar(),
                  ]),
                ),
    );
  }

  /// Nome do plano selecionado no formulário (reflete a escolha antes de salvar).
  String _planLabel() {
    if (_planValue == _kNoPlan) return 'Sem plano';
    if (_planValue == _kCustomPlan) return _plan.text.trim().isEmpty ? 'Plano personalizado' : _plan.text.trim();
    return ref.read(imobPlanCatalogProvider).valueOrNull?.published?.plan(_planValue)?.name ?? _t?.planName ?? _planValue;
  }
}

class _TabsHeader extends SliverPersistentHeaderDelegate {
  @override
  double get minExtent => 48;
  @override
  double get maxExtent => 48;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => Container(
        color: kAlnBackground,
        child: TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          labelColor: Colors.white,
          unselectedLabelColor: kAlnTextSec,
          indicatorColor: _kImobAccent,
          dividerColor: kAlnBorder,
          labelStyle: alnText(13, weight: FontWeight.w700),
          unselectedLabelStyle: alnText(13, weight: FontWeight.w600),
          tabs: const [
            Tab(height: 46, child: Text('Visão geral')),
            Tab(height: 46, child: Text('Plano e cobrança')),
            Tab(height: 46, child: Text('Marca do app')),
            Tab(height: 46, child: Text('Dados e domínio')),
          ],
        ),
      );

  @override
  bool shouldRebuild(covariant _TabsHeader oldDelegate) => false;
}

/// Topo do detalhe: identidade do cliente, situação, plano e ações rápidas.
class _ClientHero extends StatelessWidget {
  final ImobTenant tenant;
  final String planLabel;
  final String? feeLabel;
  final VoidCallback onManageProperties;
  final VoidCallback? onToggleStatus;
  const _ClientHero({
    required this.tenant,
    required this.planLabel,
    required this.feeLabel,
    required this.onManageProperties,
    required this.onToggleStatus,
  });

  @override
  Widget build(BuildContext context) {
    final t = tenant;
    final site = ImobUrls.site(t);
    final hasLogo = (t.logoUrl ?? '').isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [t.color.withValues(alpha: 0.22), kAlnSurface],
        ),
        border: Border.all(color: t.isActive ? kAlnBorder : const Color(0xFF7F1D1D)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: Colors.black26,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: kAlnBorder),
            ),
            clipBehavior: Clip.antiAlias,
            child: hasLogo
                ? Image.network(t.logoUrl!, fit: BoxFit.contain, errorBuilder: (_, _, _) => _initial(t))
                : _initial(t),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.appName?.isNotEmpty == true ? t.appName! : t.name, style: alnText(19, weight: FontWeight.w900)),
              const SizedBox(height: 2),
              Text(
                [t.loginEmail ?? 'sem login', if ((t.city ?? '').isNotEmpty) t.city!, '/${t.slug}'].join(' · '),
                style: alnText(12, color: kAlnTextSec),
              ),
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: [
                _StatusChip(active: t.isActive),
                _HealthChip(tenant: t),
                _PaymentChip(status: t.paymentStatus),
              ]),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: kAlnBorder),
          ),
          child: Row(children: [
            const Icon(Icons.workspace_premium_rounded, color: _kImobAccent, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('PLANO', style: alnText(10, weight: FontWeight.w800, color: kAlnTextSec)),
                Text(planLabel, style: alnText(14, weight: FontWeight.w800)),
              ]),
            ),
            if (feeLabel != null) Text(feeLabel!, style: alnText(13.5, weight: FontWeight.w800, color: _kImobAccent)),
            const SizedBox(width: 12),
            _HeroStat(value: '${t.publishedCount}/${t.propertyCount}', label: 'no site'),
            const SizedBox(width: 12),
            _HeroStat(value: '${t.leadsMonth}', label: 'leads/mês'),
          ]),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: _kImobAccent, visualDensity: VisualDensity.compact),
            onPressed: onManageProperties,
            icon: const Icon(Icons.home_work_rounded, size: 16),
            label: Text('Gerenciar imóveis (${t.propertyCount})'),
          ),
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
          if (onToggleStatus != null)
            _ActionBtn(
              icon: t.isActive ? Icons.pause_circle_outline_rounded : Icons.play_circle_outline_rounded,
              label: t.isActive ? 'Suspender' : 'Reativar',
              onTap: onToggleStatus!,
            ),
        ]),
      ]),
    );
  }

  Widget _initial(ImobTenant t) => Center(
        child: Text(t.name.isEmpty ? '?' : t.name[0].toUpperCase(),
            style: alnText(26, weight: FontWeight.w900, color: t.color)),
      );
}

class _HeroStat extends StatelessWidget {
  final String value;
  final String label;
  const _HeroStat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text(value, style: alnText(14, weight: FontWeight.w800)),
        Text(label, style: alnText(10.5, color: kAlnTextSec)),
      ]);
}

/// Seleção do plano em cartões: planos publicados + "Sem plano" + "Personalizado",
/// com a lista do que está incluso no plano escolhido.
class _PlanSelector extends ConsumerWidget {
  final String value; // planId, [_kNoPlan] ou [_kCustomPlan]
  final TextEditingController customName;
  final TextEditingController fee;
  final void Function(String value, ImobSitePlan? plan, ImobSitePlan? previous) onSelect;
  final ValueChanged<ImobSitePlan> onUsePlanPrice;
  const _PlanSelector({
    required this.value,
    required this.customName,
    required this.fee,
    required this.onSelect,
    required this.onUsePlanPrice,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(imobPlanCatalogProvider);
    final catalog = async.valueOrNull?.published;
    final plans = catalog?.plans ?? const <ImobSitePlan>[];
    final rows = catalog?.rows ?? const <ImobPlanRow>[];
    final known = value == _kNoPlan || value == _kCustomPlan || plans.any((p) => p.id == value);
    final current = known ? value : _kCustomPlan;
    final selected = catalog?.plan(current);
    final feeValue = double.tryParse(fee.text.trim().replaceAll('.', '').replaceAll(',', '.')) ?? 0;

    Widget card({
      required String id,
      required String title,
      required String subtitle,
      String? price,
      bool popular = false,
      IconData? icon,
    }) {
      final on = current == id;
      return SizedBox(
        width: 200,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => onSelect(id, catalog?.plan(id), selected),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: on ? _kImobAccent.withValues(alpha: 0.12) : kAlnSurfaceAlt,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: on ? _kImobAccent : kAlnBorder, width: on ? 1.6 : 1),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                if (icon != null) ...[Icon(icon, size: 16, color: kAlnTextSec), const SizedBox(width: 6)],
                Expanded(
                  child: Text(title,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: alnText(13.5, weight: FontWeight.w800)),
                ),
                Icon(on ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                    size: 18, color: on ? _kImobAccent : kAlnTextSec),
              ]),
              if (popular)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('★ MAIS POPULAR', style: alnText(9.5, weight: FontWeight.w800, color: const Color(0xFFF59E0B))),
                ),
              if (price != null) ...[
                const SizedBox(height: 6),
                Text(price, style: alnText(15, weight: FontWeight.w900, color: _kImobAccent)),
              ],
              const SizedBox(height: 4),
              Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: alnText(11.5, color: kAlnTextSec)),
            ]),
          ),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (async.isLoading && catalog == null)
        const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator(minHeight: 2)),
      Wrap(spacing: 10, runSpacing: 10, children: [
        for (final p in plans)
          card(
            id: p.id,
            title: p.name,
            subtitle: p.audience.isEmpty
                ? '${rows.where((r) => p.value(r.id) is! ImobPlanExcluded).length} recursos'
                : p.audience,
            price: '${_brl(p.monthlyPrice)}/mês',
            popular: p.popular,
          ),
        card(id: _kCustomPlan, title: 'Personalizado', subtitle: 'Nome e valor negociados', icon: Icons.handshake_rounded),
        card(id: _kNoPlan, title: 'Sem plano', subtitle: 'Cliente sem plano definido', icon: Icons.block_rounded),
      ]),
      const SizedBox(height: 12),
      if (current == _kCustomPlan) _Field(customName, 'Nome do plano personalizado', hint: 'Ex.: Parceria Assis'),
      if (!known && value.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text('O plano "$value" saiu do catálogo publicado; ao salvar ele vira personalizado.',
              style: alnText(11.5, color: const Color(0xFFF59E0B))),
        ),
      if (plans.isEmpty && !async.isLoading)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text('Nenhum plano publicado. Publique em Precificação › Planos do site.',
              style: alnText(11.5, color: kAlnTextSec)),
        ),
      if (selected != null) ...[
        if ((feeValue - selected.monthlyPrice).abs() >= 0.005)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFF59E0B).withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(children: [
              const Icon(Icons.info_outline_rounded, size: 16, color: Color(0xFFF59E0B)),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Mensalidade diferente da tabela (${_brl(selected.monthlyPrice)}).',
                    style: alnText(12, color: kAlnTextSec)),
              ),
              TextButton(onPressed: () => onUsePlanPrice(selected), child: const Text('Usar preço do plano')),
            ]),
          ),
        if (rows.isNotEmpty) ...[
          Text('O QUE ESTÁ INCLUSO NO ${selected.name.toUpperCase()}',
              style: alnText(11, weight: FontWeight.w800, color: kAlnTextSec)),
          const SizedBox(height: 8),
          Wrap(spacing: 16, runSpacing: 6, children: [
            for (final r in rows)
              SizedBox(
                width: 340,
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(
                    switch (selected.value(r.id)) {
                      ImobPlanIncluded() => Icons.check_circle_rounded,
                      ImobPlanNote() => Icons.info_rounded,
                      ImobPlanExcluded() => Icons.remove_circle_outline_rounded,
                    },
                    size: 16,
                    color: switch (selected.value(r.id)) {
                      ImobPlanIncluded() => const Color(0xFF10B981),
                      ImobPlanNote() => _kImobAccent,
                      ImobPlanExcluded() => kAlnTextSec,
                    },
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      switch (selected.value(r.id)) {
                        ImobPlanNote(:final note) => '${r.label} — $note',
                        _ => r.label,
                      },
                      style: alnText(12.5,
                          color: selected.value(r.id) is ImobPlanExcluded ? kAlnTextSec : Colors.white),
                    ),
                  ),
                ]),
              ),
          ]),
        ],
      ],
    ]);
  }
}

class _HealthPanel extends StatelessWidget {
  final ImobTenant tenant;
  const _HealthPanel({required this.tenant});

  @override
  Widget build(BuildContext context) {
    final t = tenant;
    final (color, label) = _kHealth[t.health]!;
    Widget item(String text, bool ok) => Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: Row(children: [
            Icon(ok ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                size: 16, color: ok ? const Color(0xFF10B981) : kAlnTextSec),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: alnText(12.5, color: ok ? Colors.white : kAlnTextSec))),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(Icons.monitor_heart_rounded, color: color),
        const SizedBox(width: 8),
        Text(label, style: alnText(15, weight: FontWeight.w900, color: color)),
        const SizedBox(width: 10),
        Expanded(child: Text(t.lastSeenLabel, style: alnText(12, color: kAlnTextSec))),
      ]),
      const SizedBox(height: 8),
      for (final (l, ok) in t.healthSignals) item(l, ok),
      const SizedBox(height: 10),
      Wrap(spacing: 14, runSpacing: 6, children: [
        _Meta(icon: Icons.mark_chat_unread_outlined, text: '${t.leadsMonth} leads no mês (${t.leadsTotal} no total)'),
        _Meta(icon: Icons.chat_rounded, text: '${t.whatsappClicksMonth} cliques no WhatsApp no mês'),
      ]),
      const SizedBox(height: 12),
      Text('ONBOARDING ${t.onboardingDone}/${t.onboarding.length}',
          style: alnText(11, weight: FontWeight.w800, color: kAlnTextSec)),
      const SizedBox(height: 6),
      ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: LinearProgressIndicator(
          value: t.onboardingDone / t.onboarding.length,
          minHeight: 6,
          backgroundColor: kAlnBorder,
          color: _kImobAccent,
        ),
      ),
      const SizedBox(height: 8),
      for (final (l, ok) in t.onboarding) item(l, ok),
    ]);
  }
}

class _Section extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;
  const _Section({required this.title, required this.child, this.trailing});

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
          Row(children: [
            Expanded(child: Text(title, style: alnText(14, weight: FontWeight.w800))),
            ?trailing,
          ]),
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

/// Pré-visualização do que foi enviado (logo ou vídeo da tela de login).
class _MediaPreview extends StatefulWidget {
  const _MediaPreview({required this.url, required this.video});
  final String url;
  final bool video;

  @override
  State<_MediaPreview> createState() => _MediaPreviewState();
}

class _MediaPreviewState extends State<_MediaPreview> {
  VideoPlayerController? _ctrl;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    if (widget.video) _initVideo();
  }

  @override
  void didUpdateWidget(covariant _MediaPreview old) {
    super.didUpdateWidget(old);
    if (widget.video && old.url != widget.url) {
      _ctrl?.dispose();
      _ctrl = null;
      _failed = false;
      _initVideo();
    }
  }

  Future<void> _initVideo() async {
    final c = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _ctrl = c;
    try {
      await c.initialize();
      await c.setLooping(true);
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _ctrl?.dispose();
    super.dispose();
  }

  Widget _box(Widget child, {double? height}) => Container(
        height: height,
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.black26,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: kAlnBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: child,
      );

  Widget _error() => Center(
        child: Text('Não foi possível carregar a pré-visualização',
            style: alnText(12, color: kAlnTextSec)),
      );

  @override
  Widget build(BuildContext context) {
    if (!widget.video) {
      return Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 240, maxHeight: 140),
          child: _box(
            Image.network(
              widget.url,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => _error(),
              loadingBuilder: (_, child, p) =>
                  p == null ? child : const Center(child: CircularProgressIndicator(strokeWidth: 2)),
            ),
            height: 140,
          ),
        ),
      );
    }
    final c = _ctrl;
    if (_failed) return _box(_error(), height: 80);
    if (c == null || !c.value.isInitialized) {
      return _box(const Center(child: CircularProgressIndicator(strokeWidth: 2)), height: 80);
    }
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: _box(
          Stack(alignment: Alignment.center, children: [
            AspectRatio(aspectRatio: c.value.aspectRatio, child: VideoPlayer(c)),
            ValueListenableBuilder<VideoPlayerValue>(
              valueListenable: c,
              builder: (_, v, __) => IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: Colors.black54),
                icon: Icon(v.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded),
                onPressed: () => v.isPlaying ? c.pause() : c.play(),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
