import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_crm_widgets.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

const _kMonths = [
  'janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', //
  'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro',
];
const _kWeekdays = ['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb'];
const _kWeekdayNames = ['Domingo', 'Segunda', 'Terça', 'Quarta', 'Quinta', 'Sexta', 'Sábado'];

DateTime _dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

// Soma pelo calendário, não por horas: não escorrega em mudança de horário de verão.
DateTime _addDays(DateTime d, int days) => DateTime(d.year, d.month, d.day + days);

/// App do corretor › Agenda: um dia por vez, escolhido na faixa da semana.
class ImobTodayScreen extends ConsumerStatefulWidget {
  const ImobTodayScreen({super.key});

  @override
  ConsumerState<ImobTodayScreen> createState() => _ImobTodayScreenState();
}

class _ImobTodayScreenState extends ConsumerState<ImobTodayScreen> {
  DateTime _day = _dayOf(DateTime.now());

  /// Domingo da semana do dia escolhido.
  DateTime get _weekStart => _addDays(_day, -(_day.weekday % 7));

  void _select(DateTime d) => setState(() => _day = _dayOf(d));

  Future<void> _pickDay() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (d != null && mounted) _select(d);
  }

  @override
  Widget build(BuildContext context) {
    final accent = imobAccent(ref);
    final week = ref.watch(imobWeekTasksProvider(_weekStart));
    final open = ref.watch(imobTasksProvider).valueOrNull ?? const <ImobTask>[];

    final today = _dayOf(DateTime.now());
    final weekTasks = week.valueOrNull ?? const <ImobTask>[];
    final busyDays = {for (final t in weekTasks) if (t.dueAt != null) _dayOf(t.dueAt!)};
    final tasks = [
      for (final t in weekTasks)
        if (t.dueAt != null && _dayOf(t.dueAt!) == _day) t,
    ];
    final done = tasks.where((t) => t.isDone).length;
    // Atrasadas de dias anteriores não aparecem no dia escolhido: avisa para não sumirem.
    final overdue = open.where((t) => t.dueAt != null && t.dueAt!.isBefore(today) && _dayOf(t.dueAt!) != _day).toList();

    final label = _day == today
        ? 'Hoje'
        : _day == _addDays(today, 1)
            ? 'Amanhã'
            : _day == _addDays(today, -1)
                ? 'Ontem'
                : _kWeekdayNames[_day.weekday % 7];
    final month = _kMonths[_day.month - 1];
    final danger = imobIsLight(ref) ? context.imob.danger : const Color(0xFFF87171);

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton(
        tooltip: 'Agendar',
        backgroundColor: accent,
        foregroundColor: imobOn(accent),
        onPressed: () => showImobTaskForm(context, day: _day.isBefore(today) ? null : _day),
        child: const Icon(Icons.add_rounded),
      ),
      body: SafeArea(
        bottom: false,
        child: ImobCentered(
          child: RefreshIndicator(
            color: accent,
            onRefresh: () async {
              ref.invalidate(imobTasksProvider);
              ref.invalidate(imobWeekTasksProvider);
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(top: 8, bottom: 100),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(children: [
                    IconButton(
                      tooltip: 'Semana anterior',
                      onPressed: () => _select(_addDays(_day, -7)),
                      icon: Icon(Icons.chevron_left_rounded, size: 28, color: accent),
                    ),
                    Expanded(
                      child: TextButton(
                        onPressed: _pickDay,
                        child: Text('${month[0].toUpperCase()}${month.substring(1)} ${_day.year}',
                            style: imobText(16, weight: FontWeight.w800, color: context.imob.text)),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Próxima semana',
                      onPressed: () => _select(_addDays(_day, 7)),
                      icon: Icon(Icons.chevron_right_rounded, size: 28, color: accent),
                    ),
                  ]),
                ),
                Container(
                  margin: const EdgeInsets.fromLTRB(12, 4, 12, 0),
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: context.imob.surface,
                    borderRadius: BorderRadius.circular(context.imob.card(16)),
                  ),
                  child: Row(children: [
                    for (var i = 0; i < 7; i++)
                      Expanded(
                        child: _DayCell(
                          date: _addDays(_weekStart, i),
                          selected: _addDays(_weekStart, i) == _day,
                          isToday: _addDays(_weekStart, i) == today,
                          busy: busyDays.contains(_addDays(_weekStart, i)),
                          accent: accent,
                          onTap: () => _select(_addDays(_weekStart, i)),
                        ),
                      ),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(label, style: imobText(20, weight: FontWeight.w800)),
                        Text('${_day.day} de $month', style: imobText(13, color: context.imob.textSec)),
                      ]),
                    ),
                    if (tasks.isNotEmpty)
                      Text('$done/${tasks.length} concluídas', style: imobText(13, color: context.imob.textSec)),
                  ]),
                ),
                if (overdue.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                    child: Material(
                      color: danger.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(context.imob.card(14)),
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        // Leva ao dia da mais antiga.
                        onTap: () => _select(overdue.first.dueAt!),
                        leading: Icon(Icons.error_outline_rounded, color: danger),
                        title: Text(
                          overdue.length == 1
                              ? '1 atrasada de outro dia'
                              : '${overdue.length} atrasadas de outros dias',
                          style: imobText(14, weight: FontWeight.w800, color: danger),
                        ),
                        trailing: Icon(Icons.chevron_right_rounded, color: danger),
                      ),
                    ),
                  ),
                if (week.hasError && !week.hasValue)
                  ImobError(week.error, onRetry: () => ref.invalidate(imobWeekTasksProvider))
                else if (!week.hasValue)
                  const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
                else if (tasks.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text('Nada agendado neste dia.',
                        textAlign: TextAlign.center, style: imobText(13, color: context.imob.textSec)),
                  )
                else
                  for (final t in tasks) _AgendaTile(task: t, accent: accent),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  final DateTime date;
  final bool selected;
  final bool isToday;
  final bool busy;
  final Color accent;
  final VoidCallback onTap;
  const _DayCell({
    required this.date,
    required this.selected,
    required this.isToday,
    required this.busy,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final on = imobOn(accent);
    final strong = selected ? on : (isToday ? accent : context.imob.text);
    return Material(
      color: selected ? accent : Colors.transparent,
      borderRadius: BorderRadius.circular(context.imob.card(12)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(_kWeekdays[date.weekday % 7],
                maxLines: 1, style: imobText(12, color: selected ? on : context.imob.textSec)),
            const SizedBox(height: 4),
            Text('${date.day}', style: imobText(17, weight: FontWeight.w800, color: strong)),
            const SizedBox(height: 4),
            // O ponto marca os dias com algo agendado.
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: busy ? (selected ? on : accent) : Colors.transparent,
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Horário ao lado do cartão com o que fazer, com quem e o botão de concluir.
class _AgendaTile extends ConsumerWidget {
  final ImobTask task;
  final Color accent;
  const _AgendaTile({required this.task, required this.accent});

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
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
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final due = task.dueAt!;
    final time = '${due.hour.toString().padLeft(2, '0')}:${due.minute.toString().padLeft(2, '0')}';
    final kind = task.isVisit ? 'Visita' : 'Ligar';
    // A descrição só aparece quando diz algo além do tipo.
    final note = const ['', 'Visita', 'Retorno', 'Ligar'].contains(task.title) ? null : task.title;
    final detail = [kind, if (task.leadName != null) ?note].join(' · ');
    final late = task.isLate;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: 52,
          child: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(time,
                style: imobText(14,
                    weight: FontWeight.w800,
                    color: late
                        ? (imobIsLight(ref) ? context.imob.danger : const Color(0xFFF87171))
                        : context.imob.text)),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Material(
            color: context.imob.surface,
            borderRadius: BorderRadius.circular(context.imob.card(14)),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              contentPadding: const EdgeInsets.only(left: 12, right: 4),
              horizontalTitleGap: 12,
              onTap: task.leadId == null ? null : () => context.push('/imobgrowth/leads/${task.leadId}'),
              onLongPress: () => _delete(context, ref),
              leading: CircleAvatar(
                radius: 18,
                backgroundColor: accent.withValues(alpha: 0.12),
                child: Icon(task.isVisit ? Icons.home_work_rounded : Icons.phone_rounded, size: 18, color: accent),
              ),
              title: Text(task.leadName ?? task.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: imobText(15, weight: FontWeight.w800, color: task.isDone ? context.imob.textSec : null)
                      .copyWith(decoration: task.isDone ? TextDecoration.lineThrough : null)),
              subtitle: Text(detail,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: imobText(13, color: context.imob.textSec)),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                if ((task.leadPhone ?? '').isNotEmpty)
                  IconButton(
                    tooltip: 'Ligar',
                    icon: Icon(Icons.phone_rounded, color: accent),
                    onPressed: () => imobCall(ref, task.leadPhone!, leadId: task.leadId),
                  ),
                IconButton(
                tooltip: task.isDone ? 'Reabrir' : 'Concluir',
                iconSize: 28,
                icon: Icon(
                  task.isDone ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                  color: task.isDone ? context.imob.successText : context.imob.textSec,
                ),
                onPressed: () => imobCrmRun(
                  context,
                  ref,
                  (repo, slug) => repo.setTaskDone(task.id, done: !task.isDone, tenantSlug: slug),
                  leadId: task.leadId,
                ),
                ),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}
