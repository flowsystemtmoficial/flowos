import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/core/screens/screen_access_sheet.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_crm_widgets.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

/// Gestor › Equipe: corretores, roleta de leads e desempenho do mês.
class ImobTeamScreen extends ConsumerWidget {
  const ImobTeamScreen({super.key});

  Future<bool> _run(BuildContext context, WidgetRef ref, Future<void> Function(ImobGrowthRepository, String?) action) async {
    final ok = await imobCrmRun(context, ref, action);
    if (ok && context.mounted) ref.invalidate(imobTeamProvider);
    return ok;
  }

  /// A senha temporária aparece só aqui: o gestor copia e envia ao corretor.
  Future<void> _showAccess(BuildContext context, ImobAccess access) => showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          backgroundColor: context.imob.surface,
          title: Text('Acesso criado', style: imobText(16, weight: FontWeight.w800)),
          content: SelectableText(
            'E-mail: ${access.email}\nSenha temporária: ${access.tempPassword}\n\n'
            'Ela não será mostrada de novo. A troca é pedida no primeiro acesso.',
            style: imobText(13),
          ),
          actions: [
            TextButton(
              onPressed: () => Clipboard.setData(
                ClipboardData(text: 'Acesso ao app: ${ImobUrls.appUrl}\nE-mail: ${access.email}\nSenha: ${access.tempPassword}'),
              ),
              child: const Text('Copiar'),
            ),
            FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Pronto')),
          ],
        ),
      );

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final name = TextEditingController();
    final email = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.imob.surface,
        title: Text('Novo corretor', style: imobText(16, weight: FontWeight.w800)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, style: imobText(14), decoration: imobInput(context, 'Nome'), textCapitalization: TextCapitalization.words),
          const SizedBox(height: 10),
          TextField(controller: email, style: imobText(14), decoration: imobInput(context, 'E-mail'), keyboardType: TextInputType.emailAddress),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Criar acesso')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    ImobAccess? access;
    await _run(context, ref, (repo, slug) async {
      access = await repo.addMember(name: name.text, email: email.text, tenantSlug: slug);
    });
    if (access != null && context.mounted) await _showAccess(context, access!);
  }

  /// Sem [member]: padrão de todos os corretores da imobiliária.
  void _screens(BuildContext context, WidgetRef ref, [ImobMember? member]) => showScreenAccessSheet(
        context,
        app: 'imobgrowth',
        title: member == null ? 'Telas dos corretores' : 'Telas de ${member.name}',
        orgSlug: ref.read(imobMyTenantProvider).valueOrNull?.slug ?? '',
        userEmail: member?.email ?? '',
      );

  Future<void> _reset(BuildContext context, WidgetRef ref, ImobMember m) async {
    ImobAccess? access;
    await _run(context, ref, (repo, slug) async {
      access = await repo.resetMemberPassword(m.userId, tenantSlug: slug);
    });
    if (access != null && context.mounted) await _showAccess(context, access!);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(imobTeamProvider);
    final accent = imobAccent(ref);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: async.when(
        loading: () => const ImobListSkeleton(itemHeight: 110),
        error: (e, _) => Center(child: Text('Erro ao carregar a equipe: $e', style: imobText(13, color: Colors.redAccent))),
        data: (team) {
          final active = team.members.where((m) => m.active).length;
          return ImobCentered(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(0, 0, 0, 130),
              children: [
                ImobHeader(
                  eyebrow: team.maxUsers == null ? '$active usuário(s)' : '$active de ${team.maxUsers} usuário(s) do plano',
                  title: 'Equipe',
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    ImobHeaderButton(
                      icon: Icons.tune_rounded,
                      tooltip: 'Telas dos corretores',
                      onPressed: () => _screens(context, ref),
                    ),
                    const SizedBox(width: 8),
                    ImobHeaderButton(
                      icon: Icons.person_add_alt_1_rounded,
                      tooltip: 'Novo corretor',
                      onPressed: () => _add(context, ref),
                    ),
                  ]),
                ),
                Material(
                  type: MaterialType.transparency,
                  child: SwitchListTile(
                    title: Text('Distribuir leads automaticamente', style: imobText(14, weight: FontWeight.w800)),
                    subtitle: Text('Cada lead do site ou dos portais vai para quem está há mais tempo sem receber.',
                        style: imobText(12, color: context.imob.textSec)),
                    value: team.rotation,
                    activeThumbColor: accent,
                    onChanged: (v) => _run(context, ref, (repo, slug) => repo.setRotation(v, tenantSlug: slug)),
                  ),
                ),
                if (team.rotation)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: DropdownButtonFormField<int>(
                      key: ValueKey(team.slaMinutes),
                      initialValue: team.slaMinutes ?? 0,
                      isExpanded: true,
                      dropdownColor: context.imob.surfaceAlt,
                      style: imobText(14),
                      decoration: imobInput(context, 'Repassar lead sem resposta').copyWith(
                        helperText: 'Das 8h às 20h, até 2 vezes. Resposta mandada direto do celular não é vista.',
                        helperMaxLines: 3,
                      ),
                      items: [
                        for (final minutes in {0, 15, 30, 60, 120, 240, ?team.slaMinutes})
                          DropdownMenuItem(value: minutes, child: Text(minutes == 0 ? 'Desligado' : 'Após $minutes minutos')),
                      ],
                      onChanged: (v) => _run(context, ref, (repo, slug) => repo.setRotationSla(v ?? 0, tenantSlug: slug)),
                    ),
                  ),
                const SizedBox(height: 8),
                for (final m in team.members) _card(context, ref, m, accent),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _card(BuildContext context, WidgetRef ref, ImobMember m, Color accent) => Opacity(
        opacity: m.active ? 1 : 0.55,
        child: Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          decoration: BoxDecoration(
            color: context.imob.surface,
            borderRadius: BorderRadius.circular(context.imob.card(18)),
            border: Border.all(color: context.imob.border),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(m.name, style: imobText(15, weight: FontWeight.w800)),
                  Text(
                    '${m.isBroker ? 'Corretor' : 'Gestor'} · ${m.email}${m.active ? '' : ' · desativado'}',
                    style: imobText(11.5, color: context.imob.textSec),
                  ),
                ]),
              ),
              PopupMenuButton<String>(
                color: context.imob.surfaceAlt,
                onSelected: (v) {
                  if (v == 'screens') {
                    _screens(context, ref, m);
                  } else if (v == 'erp') {
                    _run(context, ref, (repo, slug) => repo.updateMember(m.userId, canErp: !m.canErp, tenantSlug: slug));
                  } else if (v == 'rotation') {
                    _run(context, ref, (repo, slug) => repo.updateMember(m.userId, inRotation: !m.inRotation, tenantSlug: slug));
                  } else if (v == 'active') {
                    _run(context, ref, (repo, slug) => repo.updateMember(m.userId, active: !m.active, tenantSlug: slug));
                  } else {
                    _reset(context, ref, m);
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'rotation', child: Text(m.inRotation ? 'Tirar da distribuição' : 'Incluir na distribuição')),
                  if (m.isBroker) ...[
                    const PopupMenuItem(value: 'screens', child: Text('Telas')),
                    if (ref.read(imobMyTenantProvider).valueOrNull?.erpEnabled ?? false)
                      PopupMenuItem(value: 'erp', child: Text(m.canErp ? 'Tirar acesso ao ERP' : 'Liberar ERP')),
                    PopupMenuItem(value: 'active', child: Text(m.active ? 'Desativar acesso' : 'Reativar acesso')),
                    const PopupMenuItem(value: 'reset', child: Text('Nova senha')),
                  ],
                ],
              ),
            ]),
            const SizedBox(height: 10),
            Wrap(spacing: 14, runSpacing: 6, children: [
              _stat(context, 'Leads no mês', m.leadsMonth, accent),
              _stat(context, 'Aguardando', m.waiting, const Color(0xFF38BDF8)),
              _stat(context, 'Fechados', m.wonMonth, context.imob.successText),
              _stat(context, 'Atrasados', m.lateTasks, const Color(0xFFF87171)),
              if (m.canErp) Text('Acessa o ERP', style: imobText(11.5, color: context.imob.textSec)),
              if (!m.inRotation) Text('Fora da distribuição', style: imobText(11.5, color: context.imob.textSec)),
            ]),
          ]),
        ),
      );

  Widget _stat(BuildContext context, String label, int value, Color color) => Row(mainAxisSize: MainAxisSize.min, children: [
        Text('$value', style: imobText(15, weight: FontWeight.w900, color: color)),
        const SizedBox(width: 4),
        Text(label, style: imobText(11.5, color: context.imob.textSec)),
      ]);
}
