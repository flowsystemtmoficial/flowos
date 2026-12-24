import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:flow_os/core/auth/auth_service.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_crm_widgets.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_notifications_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_top_bar.dart';

/// App do corretor › Início: saudação, resumo do dia e agenda de hoje.
class ImobHomeScreen extends ConsumerWidget {
  const ImobHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = imobAccent(ref);
    final tasksAsync = ref.watch(imobTasksProvider);
    final leadsAsync = ref.watch(imobLeadsProvider);
    final funnel = ref.watch(imobFunnelProvider);

    final error = (tasksAsync.hasValue ? null : tasksAsync.error) ?? (leadsAsync.hasValue ? null : leadsAsync.error);
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Erro ao carregar o início: $error', textAlign: TextAlign.center, style: imobText(13, color: Colors.redAccent)),
            TextButton(onPressed: () => _refresh(ref), child: const Text('Tentar de novo')),
          ]),
        ),
      );
    }
    if (!tasksAsync.hasValue || !leadsAsync.hasValue) return const ImobListSkeleton(itemHeight: 72);

    final tasks = tasksAsync.requireValue;
    final leads = leadsAsync.requireValue;
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day);
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    // A API só devolve tarefas em aberto, já em ordem de horário.
    final today = [
      for (final t in tasks)
        if (t.dueAt != null && !t.dueAt!.isBefore(startOfDay) && t.dueAt!.isBefore(tomorrow)) t,
    ];
    final lateCount = tasks.where((t) => t.isLate).length;
    final waiting = imobWaitingLeads(leads, funnel.entry).length;
    final opportunities = [
      for (final l in leads)
        if (!l.isClick && l.status != funnel.entry && funnel.isOpen(l)) l,
    ];
    final withTask = {for (final t in tasks) t.leadId};
    final idle = opportunities.where((l) => !withTask.contains(l.id)).length;

    final light = imobIsLight(ref);
    final danger = light ? context.imob.danger : const Color(0xFFF87171);
    final warning = light ? const Color(0xFFB45309) : const Color(0xFFF59E0B);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ImobCentered(
        child: RefreshIndicator(
          color: accent,
          onRefresh: () async => _refresh(ref),
          child: ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              _HomeHeader(accent: accent),
              // Os cartões ficam metade sobre o topo colorido.
              Stack(children: [
                Positioned(top: 0, left: 0, right: 0, height: 48, child: ColoredBox(color: accent)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: IntrinsicHeight(
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      _SummaryCard(
                        value: today.length,
                        title: 'Atividades hoje',
                        detail: '${today.length} pendente${today.length == 1 ? '' : 's'}',
                        onTap: () => context.go('/imobgrowth/agenda'),
                      ),
                      const SizedBox(width: 8),
                      _SummaryCard(
                        value: waiting,
                        title: 'Leads não',
                        detail: 'resolvidos',
                        onTap: () => context.go('/imobgrowth/leads'),
                      ),
                      const SizedBox(width: 8),
                      _SummaryCard(
                        value: opportunities.length,
                        title: 'Oportunidades',
                        detail: '$idle sem atividade',
                        detailColor: idle > 0 ? warning : null,
                        onTap: () => context.go('/imobgrowth/leads'),
                      ),
                    ]),
                  ),
                ),
              ]),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 8, 8),
                child: Row(children: [
                  Expanded(child: Text('Agenda de hoje', style: imobText(18, weight: FontWeight.w800))),
                  TextButton(
                    onPressed: () => context.go('/imobgrowth/agenda'),
                    child: Text('Ver agenda', style: imobText(13, weight: FontWeight.w700, color: accent)),
                  ),
                ]),
              ),
              if (lateCount > 0)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: Material(
                    color: danger.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(context.imob.card(14)),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      onTap: () => context.go('/imobgrowth/agenda'),
                      leading: Icon(Icons.error_outline_rounded, color: danger),
                      title: Text(
                        lateCount == 1 ? '1 atividade atrasada' : '$lateCount atividades atrasadas',
                        style: imobText(14, weight: FontWeight.w800, color: danger),
                      ),
                      trailing: Icon(Icons.chevron_right_rounded, color: danger),
                    ),
                  ),
                ),
              if (today.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(children: [
                    Text('Nada agendado para hoje.',
                        textAlign: TextAlign.center, style: imobText(13, color: context.imob.textSec)),
                    TextButton.icon(
                      onPressed: () => showImobTaskForm(context),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Agendar'),
                    ),
                  ]),
                )
              else
                for (final t in today) _HomeTaskTile(task: t),
            ],
          ),
        ),
      ),
    );
  }

  static void _refresh(WidgetRef ref) {
    ref.invalidate(imobTasksProvider);
    ref.invalidate(imobLeadsProvider);
  }
}

/// Topo colorido com a saudação. No celular leva também marca, sino e perfil, que no computador
/// já estão na barra superior.
class _HomeHeader extends ConsumerWidget {
  final Color accent;
  const _HomeHeader({required this.accent});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tenant = ref.watch(imobMyTenantProvider).valueOrNull;
    final user = ref.watch(currentUserProvider);
    final notifications = imobNotificationCount(ref);
    final brand = tenant?.appName?.isNotEmpty == true ? tenant!.appName! : (tenant?.name ?? '');
    final logo = tenant?.logoUrl ?? '';
    final photo = user?.photoUrl ?? '';
    final name = (user?.name?.isNotEmpty == true ? user!.name! : tenant?.ownerName ?? '').trim().split(' ').first;
    final hour = DateTime.now().hour;
    final hello = hour < 12 ? 'Bom dia' : (hour < 18 ? 'Boa tarde' : 'Boa noite');
    final on = imobOn(accent);
    final wide = MediaQuery.sizeOf(context).width >= kImobWideWidth;

    return ColoredBox(
      color: accent,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (!wide) ...[
              Row(children: [
                if (logo.isNotEmpty) ...[
                  CircleAvatar(radius: 16, backgroundColor: on, backgroundImage: NetworkImage(logo)),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Text(brand,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: imobText(20, weight: FontWeight.w900, color: on)),
                ),
                IconButton(
                  tooltip: 'Notificações',
                  style: IconButton.styleFrom(backgroundColor: on.withValues(alpha: 0.16)),
                  onPressed: () => context.go('/imobgrowth/notificacoes'),
                  icon: Badge(
                    isLabelVisible: notifications > 0,
                    label: Text(notifications > 99 ? '99+' : '$notifications'),
                    child: Icon(Icons.notifications_none_rounded, color: on),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => context.go('/imobgrowth/perfil'),
                  child: CircleAvatar(
                    radius: 20,
                    backgroundColor: on,
                    backgroundImage: photo.isNotEmpty ? NetworkImage(photo) : null,
                    child: photo.isNotEmpty
                        ? null
                        : Text(name.isEmpty ? '?' : name.characters.first.toUpperCase(),
                            style: imobText(15, weight: FontWeight.w800, color: accent)),
                  ),
                ),
              ]),
              const SizedBox(height: 18),
            ],
            Text(name.isEmpty ? hello : '$hello, $name', style: imobText(26, weight: FontWeight.w900, color: on)),
          ]),
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final int value;
  final String title;
  final String detail;
  final Color? detailColor;
  final VoidCallback onTap;
  const _SummaryCard({required this.value, required this.title, required this.detail, this.detailColor, required this.onTap});

  /// Encolhe em telas estreitas em vez de cortar o texto.
  Widget _fit(String text, TextStyle style) =>
      FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(text, style: style));

  @override
  Widget build(BuildContext context) => Expanded(
        child: Material(
          color: context.imob.surface,
          elevation: 2,
          shadowColor: Colors.black26,
          borderRadius: BorderRadius.circular(context.imob.card(14)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('$value', style: imobText(24, weight: FontWeight.w800)),
                const SizedBox(height: 6),
                _fit(title, imobText(12.5, weight: FontWeight.w800)),
                _fit(detail, imobText(12, color: detailColor ?? context.imob.textSec)),
              ]),
            ),
          ),
        ),
      );
}

/// Linha da agenda de hoje: concluir, quem é, o que fazer e o horário.
class _HomeTaskTile extends ConsumerWidget {
  final ImobTask task;
  const _HomeTaskTile({required this.task});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final due = task.dueAt!;
    final time = '${due.hour.toString().padLeft(2, '0')}:${due.minute.toString().padLeft(2, '0')}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Material(
        color: context.imob.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(context.imob.card(14)),
          side: BorderSide(color: context.imob.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding: const EdgeInsets.only(left: 4, right: 16),
          onTap: () => task.leadId == null
              ? context.go('/imobgrowth/agenda')
              : context.push('/imobgrowth/leads/${task.leadId}'),
          leading: IconButton(
            tooltip: 'Concluir',
            icon: Icon(Icons.radio_button_unchecked_rounded, color: context.imob.textSec),
            onPressed: () => imobCrmRun(
              context,
              ref,
              (repo, slug) => repo.setTaskDone(task.id, done: true, tenantSlug: slug),
              leadId: task.leadId,
            ),
          ),
          title: Text(task.leadName ?? task.title,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: imobText(14.5, weight: FontWeight.w800)),
          subtitle: Row(children: [
            Icon(task.isVisit ? Icons.home_work_outlined : Icons.phone_outlined, size: 14, color: context.imob.textSec),
            const SizedBox(width: 4),
            Text(task.isVisit ? 'Visita' : 'Ligar', style: imobText(12.5, color: context.imob.textSec)),
          ]),
          trailing: Text(time, style: imobText(13.5, weight: FontWeight.w800)),
        ),
      ),
    );
  }
}
