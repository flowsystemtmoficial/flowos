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
      backgroundColor: kImobBg,
      appBar: imobAppBar('Leads', actions: [
        IconButton(
          tooltip: 'Atualizar',
          onPressed: () => ref.invalidate(imobLeadsProvider),
          icon: const Icon(Icons.refresh_rounded, color: kImobTextSec),
        ),
      ]),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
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

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(imobLeadsProvider),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              children: [
                Row(children: [
                  _Stat(label: 'Leads no mês', value: '$leadsMonth', color: accent),
                  const SizedBox(width: 8),
                  _Stat(label: 'Aguardando', value: '$novos', color: const Color(0xFF38BDF8)),
                  const SizedBox(width: 8),
                  _Stat(label: 'Cliques no WhatsApp', value: '$clicksMonth', color: const Color(0xFF16A34A)),
                ]),
                const SizedBox(height: 14),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    for (final f in [
                      ('abertos', 'Abertos'),
                      ...kImobLeadStatuses.entries.map((e) => (e.key, e.value)),
                      ('todos', 'Todos'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(f.$2),
                          selected: _filter == f.$1,
                          onSelected: (_) => setState(() => _filter = f.$1),
                        ),
                      ),
                  ]),
                ),
                const SizedBox(height: 12),
                if (visible.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    child: Column(children: [
                      Icon(Icons.inbox_rounded, size: 44, color: accent.withValues(alpha: 0.6)),
                      const SizedBox(height: 10),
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
                    _LeadCard(lead: l, onReply: () => _reply(l), onStatus: (s) => _setStatus(l, s)),
              ],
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
  const _Stat({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: kImobSurface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: kImobBorder),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value, style: imobText(22, weight: FontWeight.w900, color: color)),
            Text(label, style: imobText(11, color: kImobTextSec)),
          ]),
        ),
      );
}

class _LeadCard extends StatelessWidget {
  final ImobLead lead;
  final VoidCallback onReply;
  final ValueChanged<String> onStatus;
  const _LeadCard({required this.lead, required this.onReply, required this.onStatus});

  @override
  Widget build(BuildContext context) {
    final color = _kStatusColors[lead.status] ?? kImobTextSec;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kImobSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: lead.status == 'novo' ? color.withValues(alpha: 0.6) : kImobBorder),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(lead.name ?? 'Sem nome', style: imobText(15, weight: FontWeight.w800))),
          Text(_ago(lead.createdAt), style: imobText(11.5, color: kImobTextSec)),
        ]),
        if (lead.propertyTitle != null) ...[
          const SizedBox(height: 4),
          Row(children: [
            const Icon(Icons.home_work_outlined, size: 14, color: kImobTextSec),
            const SizedBox(width: 6),
            Expanded(
              child: Text(lead.propertyTitle!, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: imobText(12.5, color: kImobTextSec)),
            ),
          ]),
        ],
        if ((lead.message ?? '').isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(lead.message!, style: imobText(13, color: Colors.white70)),
        ],
        const SizedBox(height: 4),
        Text([lead.phone, lead.email].whereType<String>().join(' · '), style: imobText(12, color: kImobTextSec)),
        const SizedBox(height: 10),
        Row(children: [
          PopupMenuButton<String>(
            onSelected: onStatus,
            itemBuilder: (_) => [
              for (final e in kImobLeadStatuses.entries) PopupMenuItem(value: e.key, child: Text(e.value)),
            ],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(kImobLeadStatuses[lead.status] ?? lead.status,
                    style: imobText(12, weight: FontWeight.w800, color: color)),
                Icon(Icons.arrow_drop_down_rounded, color: color, size: 18),
              ]),
            ),
          ),
          const Spacer(),
          if ((lead.phone ?? '').isNotEmpty)
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF16A34A)),
              onPressed: onReply,
              icon: const Icon(Icons.chat_rounded, size: 16),
              label: const Text('Responder'),
            ),
        ]),
      ]),
    );
  }
}
