import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_crm_widgets.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

/// Atendimentos ainda sem resposta.
List<ImobLead> imobWaitingLeads(List<ImobLead> leads, String entry) => [
      for (final l in leads)
        if (!l.isClick && l.status == entry) l,
    ];

/// Contador do sino: atendimentos sem resposta e tarefas vencidas.
int imobNotificationCount(WidgetRef ref) {
  final leads = ref.watch(imobLeadsProvider).valueOrNull ?? const <ImobLead>[];
  final tasks = ref.watch(imobTasksProvider).valueOrNull ?? const <ImobTask>[];
  return imobWaitingLeads(leads, ref.watch(imobFunnelProvider).entry).length + tasks.where((t) => t.isLate).length;
}

typedef _Notice = ({IconData icon, Color color, String title, String detail, String path});

/// Avisos montados com o que o app já carrega; some daqui quando a pendência é resolvida.
class ImobNotificationsScreen extends ConsumerWidget {
  const ImobNotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = imobAccent(ref);
    final stages = ref.watch(imobFunnelProvider);
    final leadsAsync = ref.watch(imobLeadsProvider);
    final leads = leadsAsync.valueOrNull ?? const <ImobLead>[];
    final tasks = ref.watch(imobTasksProvider).valueOrNull ?? const <ImobTask>[];
    final tickets = ref.watch(imobTicketsProvider).valueOrNull ?? const <ImobTicket>[];
    final plan = ref.watch(imobMyPlanProvider).valueOrNull;
    final now = DateTime.now();
    final endOfToday = DateTime(now.year, now.month, now.day + 1);

    final notices = <_Notice>[
      if (plan?.paymentStatus == 'atrasado')
        (
          icon: Icons.warning_amber_rounded,
          color: context.imob.danger,
          title: 'Mensalidade atrasada',
          detail: 'Toque para ver o plano e pagar.',
          path: '/imobgrowth/plano',
        ),
      for (final t in tasks)
        if (!t.isDone && (t.dueAt?.isBefore(endOfToday) ?? false))
          (
            icon: t.isVisit ? Icons.place_outlined : Icons.phone_callback_outlined,
            color: t.isLate ? const Color(0xFFF59E0B) : accent,
            title: '${t.isLate ? 'Atrasado' : 'Hoje'}: ${t.title}',
            detail: [?t.leadName, imobDateTime(t.dueAt)].join(' · '),
            path: t.leadId == null ? '/imobgrowth/agenda' : '/imobgrowth/leads/${t.leadId}',
          ),
      for (final l in imobWaitingLeads(leads, stages.entry))
        (
          icon: Icons.person_add_alt_1_outlined,
          color: stages.color(stages.entry) ?? accent,
          title: '${l.name ?? l.phone ?? 'Novo contato'} aguarda resposta',
          detail: [?l.propertyTitle, imobDateTime(l.createdAt)].join(' · '),
          path: '/imobgrowth/leads/${l.id}',
        ),
      for (final t in tickets)
        if (t.status == 'answered')
          (
            icon: Icons.support_agent_rounded,
            color: const Color(0xFF10B981),
            title: 'Suporte respondeu: ${t.subject}',
            detail: t.adminReply ?? '',
            path: '/imobgrowth/suporte',
          ),
    ];

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ImobCentered(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 130),
          children: [
            ImobHeader(
              eyebrow: notices.isEmpty ? 'Tudo em dia ✅' : '${notices.length} para ver',
              title: 'Notificações',
            ),
            if (leadsAsync.isLoading && !leadsAsync.hasValue)
              const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
            else if (notices.isEmpty)
              Padding(
                padding: const EdgeInsets.all(40),
                child: Text('Nenhuma pendência agora.',
                    textAlign: TextAlign.center, style: imobText(13, color: context.imob.textSec)),
              ),
            for (final n in notices)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Material(
                  color: context.imob.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(context.imob.card(16)),
                    side: BorderSide(color: context.imob.border),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    leading: Icon(n.icon, color: n.color),
                    title: Text(n.title, style: imobText(13.5, weight: FontWeight.w800)),
                    subtitle: n.detail.isEmpty
                        ? null
                        : Text(n.detail,
                            maxLines: 2, overflow: TextOverflow.ellipsis, style: imobText(12, color: context.imob.textSec)),
                    trailing: Icon(Icons.chevron_right_rounded, color: context.imob.textSec),
                    onTap: () => context.go(n.path),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
