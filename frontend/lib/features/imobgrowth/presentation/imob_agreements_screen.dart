import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:flow_os/features/imobgrowth/data/imob_agreements.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

Color agreementColor(BuildContext context, String status) => switch (status) {
      'accepted' => context.imob.success,
      'canceled' => context.imob.danger,
      'sent' => const Color(0xFFF59E0B),
      _ => context.imob.textSec,
    };

/// Lista de contratos digitais enviados para confirmação.
class ImobAgreementsScreen extends ConsumerWidget {
  const ImobAgreementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(imobAgreementsProvider);
    final isManager = ref.watch(imobMyTenantProvider).valueOrNull?.isManager ?? false;
    final accent = imobAccent(ref);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ImobCentered(
        child: RefreshIndicator(
          color: accent,
          onRefresh: () async => ref.invalidate(imobAgreementsProvider),
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
            const ImobHeader(eyebrow: 'Confirmação pelo cliente', title: 'Contratos digitais'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton.icon(
                onPressed: () => context.go(agreementNewPath('custom')),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Novo contrato'),
              ),
              if (isManager)
                OutlinedButton.icon(
                  onPressed: () => context.go('/imobgrowth/contratos-digitais/modelos'),
                  icon: const Icon(Icons.edit_note_rounded, size: 18),
                  label: const Text('Modelos'),
                ),
            ]),
            const SizedBox(height: 12),
            ...async.when(
              loading: () => [const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))],
              error: (e, _) => [ImobError(e, onRetry: () => ref.invalidate(imobAgreementsProvider))],
              data: (items) => [
                if (items.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text('Nenhum contrato ainda.',
                        textAlign: TextAlign.center, style: imobText(14, color: context.imob.textSec)),
                  ),
                for (final a in items)
                  Card(
                    child: ListTile(
                      onTap: () => context.go('/imobgrowth/contratos-digitais/${a.id}'),
                      title: Text(a.title, style: imobText(14, weight: FontWeight.w800)),
                      subtitle: Text(
                        '${kAgreementKinds[a.kind] ?? a.kind} · ${imobWhen(a.createdAt)} · ${a.acceptedCount}/${a.signerCount} confirmaram',
                        style: imobText(12, color: context.imob.textSec),
                      ),
                      trailing: Text(kAgreementStatuses[a.status] ?? a.status,
                          style: imobText(12, weight: FontWeight.w800, color: agreementColor(context, a.status))),
                    ),
                  ),
              ],
            ),
          ]),
        ),
      ),
    );
  }
}
