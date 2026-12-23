import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_crm_widgets.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

/// App do corretor › Agenda: visitas e retornos atrasados, de hoje e próximos.
class ImobTodayScreen extends ConsumerWidget {
  const ImobTodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(imobTasksProvider);
    final accent = imobAccent(ref);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: async.when(
        loading: () => const ImobListSkeleton(itemHeight: 72),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Erro ao carregar a agenda: $e', textAlign: TextAlign.center, style: imobText(13, color: Colors.redAccent)),
          ),
        ),
        data: (tasks) {
          final now = DateTime.now();
          final tomorrow = DateTime(now.year, now.month, now.day + 1);
          final late = tasks.where((t) => t.isLate).toList();
          final today = tasks.where((t) => !t.isLate && (t.dueAt?.isBefore(tomorrow) ?? false)).toList();
          final next = tasks.where((t) => !(t.dueAt?.isBefore(tomorrow) ?? false)).toList();
          final pending = late.length + today.length;

          return ImobCentered(
            child: RefreshIndicator(
              color: accent,
              onRefresh: () async => ref.invalidate(imobTasksProvider),
              child: ListView(
                padding: const EdgeInsets.only(bottom: 130),
                children: [
                  ImobHeader(
                    eyebrow: pending == 0 ? 'Nada pendente para hoje ✅' : '$pending para hoje',
                    title: 'Agenda',
                    trailing: ImobHeaderButton(
                      icon: Icons.add_rounded,
                      tooltip: 'Agendar',
                      onPressed: () => showImobTaskForm(context),
                    ),
                  ),
                  if (tasks.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text('Abra um lead e toque em "Agendar" para marcar uma visita ou um retorno.',
                          textAlign: TextAlign.center, style: imobText(13, color: context.imob.textSec)),
                    ),
                  for (final group in [('Atrasados', late), ('Hoje', today), ('Próximos', next)])
                    if (group.$2.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(group.$1, style: imobText(14, weight: FontWeight.w900)),
                          ),
                          for (final t in group.$2)
                            ImobTaskTile(
                              task: t,
                              onTap: t.leadId == null ? null : () => context.push('/imobgrowth/leads/${t.leadId}'),
                            ),
                        ]),
                      ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
