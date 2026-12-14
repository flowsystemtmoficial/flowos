import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

const _kStatusColors = {
  'novo': Color(0xFF38BDF8),
  'em_contato': Color(0xFFF59E0B),
  'visita': Color(0xFFA78BFA),
  'fechado': Color(0xFF34D399),
  'perdido': Color(0xFF94A3B8),
};

String _ago(DateTime? d) {
  if (d == null) return '';
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return 'agora';
  if (diff.inMinutes < 60) return 'há ${diff.inMinutes} min';
  if (diff.inHours < 24) return 'há ${diff.inHours} h';
  if (diff.inDays < 30) return 'há ${diff.inDays} d';
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

/// App do corretor › Leads: contatos que chegaram pelo site (formulário) e cliques no WhatsApp.
class ImobLeadsScreen extends ConsumerStatefulWidget {
  const ImobLeadsScreen({super.key});

  @override
  ConsumerState<ImobLeadsScreen> createState() => _ImobLeadsScreenState();
}

class _ImobLeadsScreenState extends ConsumerState<ImobLeadsScreen> {
  String _filter = 'abertos'; // abertos | todos | <status>

  Future<void> _setStatus(ImobLead lead, String status) async {
    try {
      await ref
          .read(imobGrowthRepositoryProvider)
          .updateLead(lead.id, status: status, tenantSlug: ref.read(imobActingTenantSlugProvider));
      ref.invalidate(imobLeadsProvider);
    } catch (e) {
      if (mounted) imobSnack(context, '$e'.replaceFirst('Exception: ', ''), error: true);
    }
  }

  void _reply(ImobLead lead) {
    final digits = (lead.phone ?? '').replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return;
    final phone = digits.startsWith('55') || digits.length > 11 ? digits : '55$digits';
    final first = (lead.name ?? '').split(' ').first;
    final text = Uri.encodeComponent(
      'Olá${first.isEmpty ? '' : ', $first'}! Aqui é do site de imóveis'
      '${lead.propertyTitle == null ? '' : ', sobre o imóvel "${lead.propertyTitle}"'}. Como posso te ajudar?',
    );
    launchUrl(Uri.parse('https://wa.me/$phone?text=$text'), mode: LaunchMode.externalApplication);
    if (lead.status == 'novo') _setStatus(lead, 'em_contato');
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(imobLeadsProvider);
    final accent = imobAccent(ref);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: async.when(
        loading: () => const ImobListSkeleton(itemHeight: 170),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Erro ao carregar leads: $e', textAlign: TextAlign.center, style: imobText(13, color: Colors.redAccent)),
          ),
        ),
        data: (all) {
          final leads = all.where((l) => !l.isClick).toList();
          final now = DateTime.now();
          final monthStart = DateTime(now.year, now.month);
          final clicksMonth = all.where((l) => l.isClick && (l.createdAt?.isAfter(monthStart) ?? false)).length;
          final leadsMonth = leads.where((l) => l.createdAt?.isAfter(monthStart) ?? false).length;
          final novos = leads.where((l) => l.status == 'novo').length;
          final visible = leads.where((l) {
            if (_filter == 'abertos') return l.status != 'fechado' && l.status != 'perdido';
            if (_filter == 'todos') return true;
            return l.status == _filter;
          }).toList();

          return ImobCentered(
            child: RefreshIndicator(
              color: accent,
              onRefresh: () async => ref.invalidate(imobLeadsProvider),
              child: ListView(
                padding: const EdgeInsets.only(bottom: 130),
                children: [
                  ImobHeader(
                    eyebrow: novos > 0 ? '$novos aguardando resposta 🔥' : 'Tudo respondido ✅',
                    title: 'Leads',
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(children: [
                      _Stat(label: 'Leads no mês', value: '$leadsMonth', color: accent, icon: Icons.groups_rounded),
                      const SizedBox(width: 10),
                      _Stat(label: 'Aguardando', value: '$novos', color: const Color(0xFF38BDF8), icon: Icons.hourglass_top_rounded),
                      const SizedBox(width: 10),
                      _Stat(label: 'Cliques WhatsApp', value: '$clicksMonth', color: const Color(0xFF22C55E), icon: Icons.touch_app_rounded),
                    ]),
                  ),
                  const SizedBox(height: 16),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(children: [
                      for (final f in [
                        ('abertos', 'Abertos'),
                        ...kImobLeadStatuses.entries.map((e) => (e.key, e.value)),
                        ('todos', 'Todos'),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: GestureDetector(
                            onTap: () => setState(() => _filter = f.$1),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(20),
                                color: _filter == f.$1 ? accent : Colors.transparent,
                                border: Border.all(color: _filter == f.$1 ? accent : kImobBorder),
                                boxShadow: _filter == f.$1 ? [BoxShadow(color: accent.withValues(alpha: 0.35), blurRadius: 12)] : null,
                              ),
                              child: Text(f.$2,
                                  style: imobText(12.5,
                                      weight: FontWeight.w800, color: _filter == f.$1 ? imobOn(accent) : kImobTextSec)),
                            ),
                          ),
                        ),
                    ]),
                  ),
                  const SizedBox(height: 14),
                  if (visible.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 32),
                      child: Column(children: [
                        Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(shape: BoxShape.circle, color: accent.withValues(alpha: 0.14)),
                          child: Icon(Icons.inbox_rounded, size: 34, color: accent),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          leads.isEmpty
                              ? 'Nenhum lead ainda. Compartilhe o link do seu site e dos imóveis: '
                                  'quem preencher "Tenho interesse" aparece aqui.'
                              : 'Nenhum lead neste filtro.',
                          textAlign: TextAlign.center,
                          style: imobText(13, color: kImobTextSec),
                        ),
                      ]),
                    )
                  else
                    for (final l in visible)
                      _LeadCard(lead: l, accent: accent, onReply: () => _reply(l), onStatus: (s) => _setStatus(l, s)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final IconData icon;
  const _Stat({required this.label, required this.value, required this.color, required this.icon});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [color.withValues(alpha: 0.16), kImobSurface],
            ),
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(height: 8),
            Text(value, style: imobText(24, weight: FontWeight.w900).copyWith(height: 1)),
            const SizedBox(height: 3),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: imobText(11, color: kImobTextSec)),
          ]),
        ),
      );
}

class _LeadCard extends StatelessWidget {
  final ImobLead lead;
  final Color accent;
  final VoidCallback onReply;
  final ValueChanged<String> onStatus;
  const _LeadCard({required this.lead, required this.accent, required this.onReply, required this.onStatus});

  @override
  Widget build(BuildContext context) {
    final color = _kStatusColors[lead.status] ?? kImobTextSec;
    final name = lead.name ?? 'Sem nome';
    final isNew = lead.status == 'novo';
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kImobSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isNew ? color.withValues(alpha: 0.7) : kImobBorder),
        boxShadow: [
          BoxShadow(
            color: (isNew ? color : Colors.black).withValues(alpha: isNew ? 0.14 : 0.3),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(colors: [color, color.withValues(alpha: 0.4)]),
            ),
            child: Text(name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase(),
                style: imobText(18, weight: FontWeight.w900, color: imobOn(color))),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: imobText(15.5, weight: FontWeight.w800)),
              Text(_ago(lead.createdAt), style: imobText(11.5, color: kImobTextSec)),
            ]),
          ),
          if (isNew)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
              child: Text('NOVO', style: imobText(10, weight: FontWeight.w900, color: imobOn(color))),
            ),
        ]),
        if (lead.propertyTitle != null) ...[
          const SizedBox(height: 12),
          // Foto do imóvel: identifica de relance qual anúncio gerou o interesse.
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: kImobSurfaceAlt, borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              SizedBox(
                width: 64,
                height: 64,
                child: lead.propertyCover != null
                    ? Image.network(lead.propertyCover!,
                        fit: BoxFit.cover,
                        cacheWidth: 160,
                        gaplessPlayback: true,
                        errorBuilder: (_, _, _) => Icon(Icons.home_work_rounded, size: 22, color: accent))
                    : Icon(Icons.home_work_rounded, size: 22, color: accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(lead.propertyTitle!, maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: imobText(12.5, weight: FontWeight.w700)),
                ),
              ),
              const SizedBox(width: 10),
            ]),
          ),
        ],
        if ((lead.message ?? '').isNotEmpty) ...[
          const SizedBox(height: 10),
          Text('“${lead.message!}”', style: imobText(13, color: Colors.white70).copyWith(fontStyle: FontStyle.italic)),
        ],
        if ([lead.phone, lead.email].whereType<String>().isNotEmpty) ...[
          const SizedBox(height: 8),
          Text([lead.phone, lead.email].whereType<String>().join(' · '), style: imobText(12, color: kImobTextSec)),
        ],
        const SizedBox(height: 12),
        Row(children: [
          PopupMenuButton<String>(
            color: kImobSurfaceAlt,
            onSelected: onStatus,
            itemBuilder: (_) => [
              for (final e in kImobLeadStatuses.entries) PopupMenuItem(value: e.key, child: Text(e.value)),
            ],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: color.withValues(alpha: 0.4)),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                const SizedBox(width: 7),
                Text(kImobLeadStatuses[lead.status] ?? lead.status,
                    style: imobText(12, weight: FontWeight.w800, color: color)),
                Icon(Icons.arrow_drop_down_rounded, color: color, size: 18),
              ]),
            ),
          ),
          const Spacer(),
          if ((lead.phone ?? '').isNotEmpty)
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF22C55E),
                foregroundColor: const Color(0xFF052E16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: onReply,
              icon: const Icon(Icons.chat_rounded, size: 16),
              label: Text('Responder', style: imobText(13, weight: FontWeight.w800, color: const Color(0xFF052E16))),
            ),
        ]),
      ]),
    );
  }
}
