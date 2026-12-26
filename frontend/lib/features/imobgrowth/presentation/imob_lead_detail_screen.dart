import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_crm_widgets.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_chat_section.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_proposals_section.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_selection_section.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_suggestions_section.dart';

/// Ficha do lead: contato, etapa, agenda, observações e linha do tempo.
class ImobLeadDetailScreen extends ConsumerStatefulWidget {
  final String leadId;
  const ImobLeadDetailScreen({super.key, required this.leadId});

  @override
  ConsumerState<ImobLeadDetailScreen> createState() => _ImobLeadDetailScreenState();
}

class _ImobLeadDetailScreenState extends ConsumerState<ImobLeadDetailScreen> {
  final _notes = TextEditingController();
  final _entry = TextEditingController();
  bool _notesLoaded = false;

  @override
  void dispose() {
    _notes.dispose();
    _entry.dispose();
    super.dispose();
  }

  Future<bool> _run(Future<void> Function(ImobGrowthRepository repo, String? slug) action) =>
      imobCrmRun(context, ref, action, leadId: widget.leadId);

  Future<void> _addEntry() async {
    final text = _entry.text.trim();
    if (text.isEmpty) return;
    final ok = await _run((repo, slug) => repo.addLeadNote(widget.leadId, text, tenantSlug: slug));
    if (ok && mounted) _entry.clear();
  }

  void _whatsapp(ImobLead lead) {
    final digits = (lead.phone ?? '').replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return;
    final phone = digits.startsWith('55') || digits.length > 11 ? digits : '55$digits';
    launchUrl(Uri.parse('https://wa.me/$phone'), mode: LaunchMode.externalApplication);
    imobRegisterContact(ref, lead.id);
  }

  void _back() => context.canPop() ? context.pop() : context.go('/imobgrowth/leads');

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 22, 0, 10),
        child: Text(title, style: imobText(15, weight: FontWeight.w900)),
      );

  @override
  Widget build(BuildContext context) {
    final accent = imobAccent(ref);
    final stages = ref.watch(imobFunnelProvider);
    final async = ref.watch(imobLeadDetailProvider(widget.leadId));
    final lead = async.valueOrNull?.lead;

    return ImobThemeScope(
      accent: accent,
      child: Scaffold(
        backgroundColor: context.imob.bg,
        appBar: imobAppBar(
          lead?.name ?? 'Lead',
          leading: IconButton(icon: const Icon(Icons.arrow_back_rounded), onPressed: _back),
          actions: [
            if (lead != null)
              IconButton(
                tooltip: 'Editar contato',
                icon: const Icon(Icons.edit_rounded),
                onPressed: () => showImobLeadForm(context, lead: lead),
              ),
          ],
        ),
        body: async.when(
          loading: () => const ImobListSkeleton(itemHeight: 90),
          error: (e, _) => ImobError(e, onRetry: () => ref.invalidate(imobLeadDetailProvider(widget.leadId))),
          data: (detail) {
            final l = detail.lead;
            if (!_notesLoaded) {
              _notesLoaded = true;
              _notes.text = l.notes ?? '';
            }
            final contact = [l.phone, l.email].whereType<String>().join(' · ');
            return ImobCentered(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                children: [
                  if (contact.isNotEmpty) Text(contact, style: imobText(13, color: context.imob.textSec)),
                  if (l.propertyTitle != null) ...[
                    const SizedBox(height: 4),
                    Text('Interesse: ${l.propertyTitle}', style: imobText(13, weight: FontWeight.w700)),
                  ],
                  if ((l.message ?? '').isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text('“${l.message}”', style: imobText(13, color: context.imob.text.withValues(alpha: 0.7))),
                  ],
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    if ((l.phone ?? '').isNotEmpty)
                      FilledButton.icon(
                        onPressed: () => _whatsapp(l),
                        icon: const Icon(Icons.chat_rounded, size: 16),
                        label: const Text('WhatsApp'),
                      ),
                    if ((l.phone ?? '').isNotEmpty)
                      OutlinedButton.icon(
                        onPressed: () => imobCall(ref, l.phone!, leadId: l.id),
                        icon: const Icon(Icons.phone_rounded, size: 16),
                        label: const Text('Ligar'),
                      ),
                    OutlinedButton.icon(
                      onPressed: () => showImobTaskForm(context, leadId: l.id),
                      icon: const Icon(Icons.event_rounded, size: 16),
                      label: const Text('Agendar'),
                    ),
                  ]),
                  ..._assignee(l),
                  _section('Etapa'),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final s in stages.active)
                      ChoiceChip(
                        label: Text(s.name),
                        selected: l.status == s.key,
                        selectedColor: s.color.withValues(alpha: 0.35),
                        onSelected: (_) {
                          if (l.status != s.key) {
                            _run((repo, slug) => repo.updateLead(l.id, status: s.key, tenantSlug: slug));
                          }
                        },
                      ),
                  ]),
                  if (stages.find(l.status)?.kind == 'lost') ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      key: ValueKey(l.lostReason),
                      initialValue: kImobLostReasons.containsKey(l.lostReason) ? l.lostReason : null,
                      isExpanded: true,
                      dropdownColor: context.imob.surfaceAlt,
                      style: imobText(14),
                      decoration: imobInput(context, 'Motivo da perda'),
                      items: [
                        for (final e in kImobLostReasons.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
                      ],
                      onChanged: (v) => _run((repo, slug) => repo.updateLead(l.id, lostReason: v, tenantSlug: slug)),
                    ),
                  ],
                  ImobChatSection(leadId: l.id),
                  ImobSuggestionsSection(lead: l),
                  ImobSelectionSection(lead: l),
                  _section('Propostas'),
                  ImobProposalsSection(lead: l),
                  _section('Agenda'),
                  if (detail.tasks.isEmpty)
                    Text('Nada agendado.', style: imobText(12.5, color: context.imob.textSec))
                  else
                    for (final t in detail.tasks) ImobTaskTile(task: t),
                  _section('Observações'),
                  TextField(
                    controller: _notes,
                    style: imobText(14),
                    decoration: imobInput(context, 'Perfil, orçamento, preferências'),
                    minLines: 2,
                    maxLines: 6,
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () async {
                        final ok = await _run((repo, slug) => repo.updateLead(l.id, notes: _notes.text, tenantSlug: slug));
                        if (ok && context.mounted) imobSnack(context, 'Observações salvas.');
                      },
                      child: const Text('Salvar observações'),
                    ),
                  ),
                  _section('Histórico'),
                  Row(children: [
                    Expanded(
                      child: TextField(
                        controller: _entry,
                        style: imobText(14),
                        decoration: imobInput(context, 'Registrar um contato ou anotação'),
                        onSubmitted: (_) => _addEntry(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(tooltip: 'Registrar', onPressed: _addEntry, icon: const Icon(Icons.send_rounded, size: 18)),
                  ]),
                  const SizedBox(height: 10),
                  for (final ev in detail.events) _timeline(ev.label(stages), ev.createdAt, accent),
                  _timeline(
                    switch (l.source) {
                      'form' => 'Chegou pelo formulário do site',
                      'whatsapp_click' => 'Clique no WhatsApp do site',
                      'olx' => 'Chegou pelos portais (ZAP, VivaReal, OLX)',
                      'integracao' => 'Chegou por integração',
                      'whatsapp' => 'Chamou no WhatsApp',
                      'importado' => 'Importado de planilha',
                      _ => 'Lead criado',
                    },
                    l.createdAt,
                    accent,
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// Responsável pelo lead: só o gestor vê e troca, e só quando há equipe.
  List<Widget> _assignee(ImobLead l) {
    if (!(ref.watch(imobMyTenantProvider).valueOrNull?.isManager ?? false)) return const [];
    final members = (ref.watch(imobTeamProvider).valueOrNull?.members ?? const <ImobMember>[])
        .where((m) => m.active || m.userId == l.assignedTo)
        .toList();
    if (members.length < 2) return const [];
    return [
      _section('Responsável'),
      DropdownButtonFormField<String>(
        key: ValueKey(l.assignedTo),
        initialValue: members.any((m) => m.userId == l.assignedTo) ? l.assignedTo : '',
        isExpanded: true,
        dropdownColor: context.imob.surfaceAlt,
        style: imobText(14),
        decoration: imobInput(context, 'Quem atende'),
        items: [
          const DropdownMenuItem(value: '', child: Text('Sem responsável')),
          for (final m in members) DropdownMenuItem(value: m.userId, child: Text(m.name)),
        ],
        onChanged: (v) => _run((repo, slug) => repo.assignLead(l.id, v, tenantSlug: slug)),
      ),
    ];
  }

  Widget _timeline(String text, DateTime? at, Color accent) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(top: 5, right: 10),
            child: Icon(Icons.circle, size: 8, color: accent),
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(text, style: imobText(13)),
              Text(imobDateTime(at), style: imobText(11, color: context.imob.textSec)),
            ]),
          ),
        ]),
      );
}
