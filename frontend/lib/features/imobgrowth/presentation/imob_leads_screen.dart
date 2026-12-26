import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_crm_widgets.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_image.dart';

String _ago(DateTime? d) {
  if (d == null) return '';
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return 'agora';
  if (diff.inMinutes < 60) return 'há ${diff.inMinutes} min';
  if (diff.inHours < 24) return 'há ${diff.inHours} h';
  if (diff.inDays < 30) return 'há ${diff.inDays} d';
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

/// Aviso de oportunidade parada; nada quando a etapa já foi encerrada.
Widget? _idleWarning(BuildContext context, ImobLead l, ImobStages stages) {
  final days = l.idleDays;
  if (days == null || !stages.isOpen(l)) return null;
  // Âmbar escuro no tema claro, para não sumir no fundo branco.
  final color = Theme.of(context).brightness == Brightness.light ? const Color(0xFFB45309) : const Color(0xFFF59E0B);
  return Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.flag_rounded, size: 14, color: color),
      const SizedBox(width: 4),
      Flexible(child: Text('Parado há $days dias', style: imobText(11.5, weight: FontWeight.w800, color: color))),
    ]),
  );
}

/// App do corretor › Atendimentos: funil em quadro (padrão no computador) ou lista. Cliques no
/// WhatsApp só são contados.
class ImobLeadsScreen extends ConsumerStatefulWidget {
  const ImobLeadsScreen({super.key});

  @override
  ConsumerState<ImobLeadsScreen> createState() => _ImobLeadsScreenState();
}

class _ImobLeadsScreenState extends ConsumerState<ImobLeadsScreen> {
  String _filter = 'abertos'; // abertos | todos | <status>
  /// Nulo = padrão pela largura (quadro no computador).
  bool? _boardChoice;
  final _search = TextEditingController();
  String _query = '';
  String _purpose = 'all'; // all | sale | rent
  String? _broker;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(ImobLead l) {
    if (_purpose != 'all' && l.dealPurpose != _purpose) return false;
    if (_broker != null && l.assignedTo != _broker) return false;
    final q = _query.trim().toLowerCase();
    return q.isEmpty || [l.name, l.phone, l.email, l.propertyTitle].any((v) => v?.toLowerCase().contains(q) ?? false);
  }

  Widget _filters(List<ImobLead> leads) {
    final isManager = ref.watch(imobMyTenantProvider).valueOrNull?.isManager ?? false;
    final brokers = <String, String>{
      for (final l in leads)
        if (l.assignedTo != null && l.assignedName != null) l.assignedTo!: l.assignedName!,
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
        SizedBox(
          width: 300,
          child: TextField(
            controller: _search,
            style: imobText(14),
            decoration: imobInput(context, 'Buscar por cliente, telefone ou imóvel'),
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'all', label: Text('Todos')),
            ButtonSegment(value: 'sale', label: Text('Venda')),
            ButtonSegment(value: 'rent', label: Text('Locação')),
            ButtonSegment(value: 'season', label: Text('Temporada')),
          ],
          selected: {_purpose},
          onSelectionChanged: (s) => setState(() => _purpose = s.first),
        ),
        if (isManager && brokers.isNotEmpty)
          SizedBox(
            width: 220,
            child: DropdownButtonFormField<String>(
              initialValue: brokers.containsKey(_broker) ? _broker : null,
              isExpanded: true,
              dropdownColor: context.imob.surfaceAlt,
              style: imobText(14, color: context.imob.text),
              decoration: imobInput(context, 'Corretor'),
              items: [
                const DropdownMenuItem(value: '', child: Text('Todos')),
                for (final e in brokers.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: (v) => setState(() => _broker = (v ?? '').isEmpty ? null : v),
            ),
          ),
        FilledButton.icon(
          onPressed: () => context.push('/imobgrowth/leads/novo'),
          icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
          label: const Text('Novo atendimento'),
        ),
      ]),
    );
  }

  Future<void> _setStatus(ImobLead lead, String status) async {
    if (lead.status == status) return;
    await imobCrmRun(context, ref, (repo, slug) => repo.updateLead(lead.id, status: status, tenantSlug: slug), leadId: lead.id);
  }

  void _open(ImobLead lead) => context.push('/imobgrowth/leads/${lead.id}');

  void _reply(ImobLead lead) {
    final digits = (lead.phone ?? '').replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return;
    final phone = digits.startsWith('55') || digits.length > 11 ? digits : '55$digits';
    final first = (lead.name ?? '').split(' ').first;
    final text = Uri.encodeComponent(
      'Olá${first.isEmpty ? '' : ', $first'}! Tudo bem?'
      '${lead.propertyTitle == null ? '' : ' É sobre o imóvel "${lead.propertyTitle}".'} Como posso te ajudar?',
    );
    launchUrl(Uri.parse('https://wa.me/$phone?text=$text'), mode: LaunchMode.externalApplication);
    imobRegisterContact(ref, lead.id);
    final stages = ref.read(imobFunnelProvider);
    final next = stages.next;
    if (next != null && lead.status == stages.entry) _setStatus(lead, next);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(imobLeadsProvider);
    final accent = imobAccent(ref);
    final stages = ref.watch(imobFunnelProvider);
    final board = _boardChoice ?? MediaQuery.sizeOf(context).width >= 900;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: async.when(
        loading: () => const ImobListSkeleton(itemHeight: 170),
        error: (e, _) => ImobError(e, onRetry: () => ref.invalidate(imobLeadsProvider)),
        data: (all) {
          final leads = all.where((l) => !l.isClick).toList();
          final now = DateTime.now();
          final monthStart = DateTime(now.year, now.month);
          final clicksMonth = all.where((l) => l.isClick && (l.createdAt?.isAfter(monthStart) ?? false)).length;
          final leadsMonth = leads.where((l) => l.createdAt?.isAfter(monthStart) ?? false).length;
          final novos = leads.where((l) => l.status == stages.entry).length;
          final filtered = leads.where(_matches).toList();
          final visible = filtered.where((l) {
            if (_filter == 'abertos') return stages.isOpen(l);
            if (_filter == 'todos') return true;
            return l.status == _filter;
          }).toList();

          return ImobCentered(
            maxWidth: board ? 1600 : 760,
            child: RefreshIndicator(
              color: accent,
              onRefresh: () async => ref.invalidate(imobLeadsProvider),
              child: ListView(
                padding: const EdgeInsets.only(bottom: 130),
                children: [
                  ImobHeader(
                    eyebrow: novos > 0 ? '$novos aguardando resposta 🔥' : 'Tudo respondido ✅',
                    title: 'Atendimentos',
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      ImobHeaderButton(
                        icon: board ? Icons.view_agenda_rounded : Icons.view_kanban_rounded,
                        tooltip: board ? 'Ver em lista' : 'Ver em quadro',
                        onPressed: () => setState(() => _boardChoice = !board),
                      ),
                      const SizedBox(width: 8),
                      ImobHeaderButton(
                        icon: Icons.person_add_alt_1_rounded,
                        tooltip: 'Novo atendimento',
                        onPressed: () => context.push('/imobgrowth/leads/novo'),
                      ),
                    ]),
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
                  _filters(leads),
                  if (board)
                    _Board(stages: stages, leads: filtered, onOpen: _open, onMove: _setStatus)
                  else ...[
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(children: [
                      for (final f in [
                        ('abertos', 'Abertos'),
                        ...stages.active.map((s) => (s.key, s.name)),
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
                                borderRadius: BorderRadius.circular(context.imob.card(20)),
                                color: _filter == f.$1 ? accent : Colors.transparent,
                                border: Border.all(color: _filter == f.$1 ? accent : context.imob.border),
                                boxShadow: _filter == f.$1 ? [BoxShadow(color: accent.withValues(alpha: 0.35), blurRadius: 12)] : null,
                              ),
                              child: Text(f.$2,
                                  style: imobText(12.5,
                                      weight: FontWeight.w800, color: _filter == f.$1 ? imobOn(accent) : context.imob.textSec)),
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
                              ? 'Nenhum lead ainda. Cadastre um contato ou compartilhe o link do seu site: '
                                  'quem preencher "Tenho interesse" aparece aqui.'
                              : 'Nenhum lead neste filtro.',
                          textAlign: TextAlign.center,
                          style: imobText(13, color: context.imob.textSec),
                        ),
                      ]),
                    )
                  else
                    for (final l in visible)
                      _LeadCard(
                        lead: l,
                        stages: stages,
                        accent: accent,
                        onOpen: () => _open(l),
                        onReply: () => _reply(l),
                        onCall: () => imobCall(ref, l.phone!, leadId: l.id),
                        onStatus: (s) => _setStatus(l, s),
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
            borderRadius: BorderRadius.circular(context.imob.card(18)),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [color.withValues(alpha: 0.16), context.imob.surface],
            ),
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(height: 8),
            Text(value, style: imobText(24, weight: FontWeight.w900).copyWith(height: 1)),
            const SizedBox(height: 3),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: imobText(11, color: context.imob.textSec)),
          ]),
        ),
      );
}

class _LeadCard extends StatelessWidget {
  final ImobLead lead;
  final ImobStages stages;
  final Color accent;
  final VoidCallback onOpen;
  final VoidCallback onReply;
  final VoidCallback onCall;
  final ValueChanged<String> onStatus;
  const _LeadCard({required this.lead, required this.stages, required this.accent, required this.onOpen, required this.onReply, required this.onCall, required this.onStatus});

  @override
  Widget build(BuildContext context) {
    final color = stages.color(lead.status) ?? context.imob.textSec;
    final name = lead.name ?? 'Sem nome';
    final isNew = lead.status == stages.entry;
    return GestureDetector(
      onTap: onOpen,
      child: Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.imob.surface,
        borderRadius: BorderRadius.circular(context.imob.card(20)),
        border: Border.all(color: isNew ? color.withValues(alpha: 0.7) : context.imob.border),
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
              Text([_ago(lead.createdAt), ?lead.assignedName].join(' · '), style: imobText(11.5, color: context.imob.textSec)),
            ]),
          ),
          if (isNew)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
              child: Text('NOVO', style: imobText(10, weight: FontWeight.w900, color: imobOn(color))),
            ),
        ]),
        ?_idleWarning(context, lead, stages),
        if (lead.propertyTitle != null) ...[
          const SizedBox(height: 12),
          // Foto do imóvel: identifica de relance qual anúncio gerou o interesse.
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: context.imob.surfaceAlt, borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              SizedBox(
                width: 64,
                height: 64,
                child: lead.propertyCover != null
                    ? ImobImage(lead.propertyCover!,
                        cacheWidth: 160,
                        fallback: Icon(Icons.home_work_rounded, size: 22, color: accent))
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
          Text('“${lead.message!}”', style: imobText(13, color: context.imob.text.withValues(alpha: 0.7)).copyWith(fontStyle: FontStyle.italic)),
        ],
        if ([lead.phone, lead.email].whereType<String>().isNotEmpty) ...[
          const SizedBox(height: 8),
          Text([lead.phone, lead.email].whereType<String>().join(' · '), style: imobText(12, color: context.imob.textSec)),
        ],
        const SizedBox(height: 12),
        Row(children: [
          PopupMenuButton<String>(
            color: context.imob.surfaceAlt,
            onSelected: onStatus,
            itemBuilder: (_) => [
              for (final s in stages.active) PopupMenuItem(value: s.key, child: Text(s.name)),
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
                Text(stages.label(lead.status),
                    style: imobText(12, weight: FontWeight.w800, color: color)),
                Icon(Icons.arrow_drop_down_rounded, color: color, size: 18),
              ]),
            ),
          ),
          const Spacer(),
          if ((lead.phone ?? '').isNotEmpty) ...[
            IconButton.outlined(
              tooltip: 'Ligar',
              onPressed: onCall,
              icon: const Icon(Icons.phone_rounded, size: 18),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF22C55E),
                foregroundColor: const Color(0xFF052E16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(context.imob.button(14))),
              ),
              onPressed: onReply,
              icon: const Icon(Icons.chat_rounded, size: 16),
              label: Text('Responder', style: imobText(13, weight: FontWeight.w800, color: const Color(0xFF052E16))),
            ),
          ],
        ]),
      ]),
    ),
    );
  }
}

/// Funil em quadro: segure um cartão e arraste para outra etapa.
class _Board extends StatelessWidget {
  final ImobStages stages;
  final List<ImobLead> leads;
  final ValueChanged<ImobLead> onOpen;
  final void Function(ImobLead lead, String status) onMove;
  const _Board({required this.stages, required this.leads, required this.onOpen, required this.onMove});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: (MediaQuery.sizeOf(context).height - 400).clamp(320.0, 900.0),
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          children: [for (final s in stages.active) _column(context, s.key, s.name)],
        ),
      );

  Widget _column(BuildContext context, String status, String title) {
    final color = stages.color(status) ?? context.imob.textSec;
    final items = leads.where((l) => stages.columnOf(l) == status).toList();
    return DragTarget<ImobLead>(
      onWillAcceptWithDetails: (d) => d.data.status != status,
      onAcceptWithDetails: (d) => onMove(d.data, status),
      builder: (context, candidates, _) => Container(
        width: 240,
        margin: const EdgeInsets.only(right: 10),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: context.imob.surface.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(context.imob.card(18)),
          border: Border.all(color: candidates.isEmpty ? context.imob.border : color),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.all(6),
            child: Text('$title · ${items.length}', style: imobText(13, weight: FontWeight.w900, color: color)),
          ),
          Expanded(
            child: ListView(
              children: [
                for (final l in items)
                  LongPressDraggable<ImobLead>(
                    data: l,
                    feedback: Material(type: MaterialType.transparency, child: SizedBox(width: 224, child: _tile(context, l, color))),
                    childWhenDragging: Opacity(opacity: 0.35, child: _tile(context, l, color)),
                    child: GestureDetector(onTap: () => onOpen(l), child: _tile(context, l, color)),
                  ),
              ],
            ),
          ),
        ]),
      ),
    );
  }

  Widget _tile(BuildContext context, ImobLead l, Color color) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: context.imob.surfaceAlt,
          borderRadius: BorderRadius.circular(context.imob.card(14)),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l.name ?? 'Sem nome', maxLines: 1, overflow: TextOverflow.ellipsis, style: imobText(13.5, weight: FontWeight.w800)),
          Text(l.assignedName == null ? 'Sem corretor' : 'Com ${l.assignedName}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: imobText(11.5, color: l.assignedName == null ? context.imob.danger : context.imob.textSec)),
          Text(l.propertyTitle ?? 'Sem imóvel',
              maxLines: 2, overflow: TextOverflow.ellipsis, style: imobText(11.5, color: context.imob.textSec)),
          Text(_ago(l.createdAt), style: imobText(11, color: context.imob.textSec)),
          ?_idleWarning(context, l, stages),
        ]),
      );
}
