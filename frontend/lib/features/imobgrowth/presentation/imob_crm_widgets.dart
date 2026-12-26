import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

String imobDateTime(DateTime? d) {
  if (d == null) return '';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)} às ${two(d.hour)}:${two(d.minute)}';
}

/// Executa uma ação do CRM, atualiza as listas e mostra o erro, se houver.
Future<bool> imobCrmRun(
  BuildContext context,
  WidgetRef ref,
  Future<void> Function(ImobGrowthRepository repo, String? tenantSlug) action, {
  String? leadId,
}) async {
  try {
    await action(ref.read(imobGrowthRepositoryProvider), ref.read(imobActingTenantSlugProvider));
    if (!context.mounted) return true;
    ref.invalidate(imobLeadsProvider);
    ref.invalidate(imobTasksProvider);
    ref.invalidate(imobWeekTasksProvider);
    if (leadId != null) ref.invalidate(imobLeadDetailProvider(leadId));
    return true;
  } catch (e) {
    if (context.mounted) imobSnack(context, imobErrorText(e), error: true);
    return false;
  }
}

/// Abre o discador com o número do cliente e conta como contato do atendimento.
void imobCall(WidgetRef ref, String phone, {String? leadId}) {
  final number = phone.replaceAll(RegExp(r'[^0-9+]'), '');
  if (number.isEmpty) return;
  launchUrl(Uri(scheme: 'tel', path: number));
  if (leadId != null) imobRegisterContact(ref, leadId);
}

/// Marca o atendimento como respondido ao abrir o WhatsApp ou ligar; falha não atrapalha a conversa.
void imobRegisterContact(WidgetRef ref, String leadId) {
  // O container continua válido se a tela fechar antes da resposta.
  final container = ProviderScope.containerOf(ref.context, listen: false);
  ref
      .read(imobGrowthRepositoryProvider)
      .registerContact(leadId, tenantSlug: ref.read(imobActingTenantSlugProvider))
      .then((_) {
        container.invalidate(imobLeadsProvider);
        container.invalidate(imobLeadDetailProvider(leadId));
      })
      .catchError((_) {});
}

Future<T?> _sheet<T>(BuildContext context, Widget child) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.imob.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
          child: SingleChildScrollView(child: child),
        ),
      ),
    );

/// Edição do contato. Atendimento novo tem página própria (`/imobgrowth/leads/novo`).
Future<void> showImobLeadForm(BuildContext context, {required ImobLead lead}) => _sheet(context, _LeadForm(lead: lead));

/// Agenda uma visita ou um retorno. [day] já vem preenchido (não pode ser passado); sem ele, amanhã.
Future<void> showImobTaskForm(BuildContext context, {String? leadId, DateTime? day}) =>
    _sheet(context, _TaskForm(leadId: leadId, day: day));

class _LeadForm extends ConsumerStatefulWidget {
  final ImobLead lead;
  const _LeadForm({required this.lead});

  @override
  ConsumerState<_LeadForm> createState() => _LeadFormState();
}

class _LeadFormState extends ConsumerState<_LeadForm> {
  late final _name = TextEditingController(text: widget.lead.name);
  late final _phone = TextEditingController(text: widget.lead.phone);
  late final _email = TextEditingController(text: widget.lead.email);
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final id = widget.lead.id;
    final data = <String, dynamic>{'name': _name.text, 'phone': _phone.text, 'email': _email.text};
    final ok = await imobCrmRun(
      context,
      ref,
      (repo, slug) => repo.updateLeadContact(id, data, tenantSlug: slug),
      leadId: id,
    );
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
    } else {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Editar contato', style: imobText(18, weight: FontWeight.w900)),
      const SizedBox(height: 14),
      TextField(controller: _name, style: imobText(14), decoration: imobInput(context, 'Nome'), textCapitalization: TextCapitalization.words),
      const SizedBox(height: 10),
      TextField(controller: _phone, style: imobText(14), decoration: imobInput(context, 'Telefone / WhatsApp'), keyboardType: TextInputType.phone),
      const SizedBox(height: 10),
      TextField(controller: _email, style: imobText(14), decoration: imobInput(context, 'E-mail'), keyboardType: TextInputType.emailAddress),
      const SizedBox(height: 16),
      FilledButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'Salvando…' : 'Salvar')),
    ]);
  }
}

class _TaskForm extends ConsumerStatefulWidget {
  final String? leadId;
  final DateTime? day;
  const _TaskForm({this.leadId, this.day});

  @override
  ConsumerState<_TaskForm> createState() => _TaskFormState();
}

class _TaskFormState extends ConsumerState<_TaskForm> {
  String _kind = 'visit';
  final _title = TextEditingController();
  late DateTime _due = () {
    final t = widget.day ?? DateTime.now().add(const Duration(days: 1));
    return DateTime(t.year, t.month, t.day, 9);
  }();
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final day = await showDatePicker(
      context: context,
      initialDate: _due,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_due));
    if (time == null || !mounted) return;
    setState(() => _due = DateTime(day.year, day.month, day.day, time.hour, time.minute));
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final ok = await imobCrmRun(
      context,
      ref,
      (repo, slug) => repo.createTask(leadId: widget.leadId, kind: _kind, title: _title.text, dueAt: _due, tenantSlug: slug),
      leadId: widget.leadId,
    );
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
    } else {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Agendar', style: imobText(18, weight: FontWeight.w900)),
        const SizedBox(height: 14),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'visit', label: Text('Visita'), icon: Icon(Icons.home_work_rounded)),
            ButtonSegment(value: 'followup', label: Text('Retorno'), icon: Icon(Icons.phone_callback_rounded)),
          ],
          selected: {_kind},
          onSelectionChanged: (s) => setState(() => _kind = s.first),
        ),
        const SizedBox(height: 10),
        TextField(controller: _title, style: imobText(14), decoration: imobInput(context, 'Descrição (opcional)')),
        const SizedBox(height: 10),
        OutlinedButton.icon(onPressed: _pick, icon: const Icon(Icons.event_rounded), label: Text(imobDateTime(_due))),
        const SizedBox(height: 16),
        FilledButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'Salvando…' : 'Agendar')),
      ]);
}

/// Linha de visita/retorno com botão de concluir.
class ImobTaskTile extends ConsumerWidget {
  final ImobTask task;
  final VoidCallback? onTap;
  const ImobTaskTile({super.key, required this.task, this.onTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = task.isDone
        ? context.imob.successText
        : task.isLate
            ? const Color(0xFFF87171)
            : context.imob.textSec;
    final detail = [task.leadName, task.propertyTitle].whereType<String>().join(' · ');
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: context.imob.surface,
        borderRadius: BorderRadius.circular(context.imob.card(16)),
        border: Border.all(color: task.isLate ? color.withValues(alpha: 0.5) : context.imob.border),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          onTap: onTap,
          leading: Icon(task.isVisit ? Icons.home_work_rounded : Icons.phone_callback_rounded, color: color),
          title: Text(task.title, style: imobText(14, weight: FontWeight.w800)),
          subtitle: Text(
            [imobDateTime(task.dueAt), if (detail.isNotEmpty) detail].join(' · '),
            style: imobText(12, color: color),
          ),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(
              tooltip: task.isDone ? 'Reabrir' : 'Concluir',
              icon: Icon(task.isDone ? Icons.check_circle_rounded : Icons.check_circle_outline_rounded, color: color),
              onPressed: () => imobCrmRun(
                context,
                ref,
                (repo, slug) => repo.setTaskDone(task.id, done: !task.isDone, tenantSlug: slug),
                leadId: task.leadId,
              ),
            ),
            IconButton(
              tooltip: 'Excluir',
              icon: Icon(Icons.close_rounded, size: 18, color: context.imob.textSec),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    backgroundColor: context.imob.surface,
                    title: Text('Excluir agendamento?', style: imobText(16, weight: FontWeight.w800)),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
                      TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Excluir')),
                    ],
                  ),
                );
                if (ok != true || !context.mounted) return;
                await imobCrmRun(context, ref, (repo, slug) => repo.deleteTask(task.id, tenantSlug: slug), leadId: task.leadId);
              },
            ),
          ]),
        ),
      ),
    );
  }
}
