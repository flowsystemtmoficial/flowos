import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flow_os/features/imobgrowth/data/imob_ai.dart';
import 'package:flow_os/features/imobgrowth/data/imob_selection.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_crm_widgets.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

/// Página do cliente dentro da ficha: imóveis escolhidos, link e respostas.
class ImobSelectionSection extends ConsumerWidget {
  final ImobLead lead;
  const ImobSelectionSection({super.key, required this.lead});

  Future<void> _run(BuildContext context, WidgetRef ref, Future<void> Function(ImobSelectionRepository repo) action) async {
    final ok = await imobCrmRun(context, ref, (_, _) => action(ref.read(imobSelectionRepositoryProvider)), leadId: lead.id);
    if (ok && context.mounted) ref.invalidate(imobSelectionProvider(lead.id));
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, ImobSelection? current) async {
    final List<ImobProperty> properties;
    var suggested = <String, String>{};
    try {
      properties = await ref.read(imobPropertiesProvider.future);
    } catch (_) {
      if (context.mounted) imobSnack(context, 'Não foi possível carregar os imóveis.', error: true);
      return;
    }
    try {
      final list = await ref.read(imobSuggestionsProvider(lead.id).future);
      suggested = {for (final s in list) s.property.id: s.reasons.join(', ')};
    } catch (_) {
      // sem sugestões, o corretor escolhe na lista
    }
    if (!context.mounted) return;

    final options = properties.where((p) => p.status != 'hidden' && !p.pendingApproval).toList()
      ..sort((a, b) => (suggested.containsKey(b.id) ? 1 : 0) - (suggested.containsKey(a.id) ? 1 : 0));
    final available = {for (final p in options) p.id};
    final picked = <String>{
      ...(current?.items.map((i) => i.propertyId) ?? suggested.keys).where(available.contains),
    };
    final message = TextEditingController(text: current?.message ?? '');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          backgroundColor: context.imob.surface,
          title: Text('Página do cliente', style: imobText(16, weight: FontWeight.w800)),
          content: SizedBox(
            width: 420,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                controller: message,
                style: imobText(14),
                decoration: imobInput(context, 'Recado para o cliente (opcional)'),
                maxLength: 600,
                minLines: 2,
                maxLines: 4,
              ),
              Flexible(
                child: ListView(shrinkWrap: true, children: [
                  for (final p in options)
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: picked.contains(p.id),
                      title: Text(p.title, style: imobText(13.5, weight: FontWeight.w800)),
                      subtitle: Text(
                        [imobBrl(p.price), if (suggested[p.id] != null) 'sugerido: ${suggested[p.id]}'].join(' · '),
                        style: imobText(12, color: context.imob.textSec),
                      ),
                      onChanged: (v) => setState(() => v == true ? picked.add(p.id) : picked.remove(p.id)),
                    ),
                ]),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(
              onPressed: picked.isEmpty ? null : () => Navigator.pop(ctx, true),
              child: Text('Salvar (${picked.length})'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    await _run(context, ref, (repo) => repo.save(lead.id, picked.toList(), message.text));
  }

  void _send(WidgetRef ref, String url) {
    var phone = (lead.phone ?? '').replaceAll(RegExp(r'\D'), '');
    if (phone.length == 10 || phone.length == 11) phone = '55$phone';
    final text = Uri.encodeComponent('Separei alguns imóveis para você. Veja e me diga o que achou: $url');
    launchUrl(Uri.parse('https://wa.me/$phone?text=$text'), mode: LaunchMode.externalApplication);
    imobRegisterContact(ref, lead.id);
  }

  Future<void> _revoke(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.imob.surface,
        title: Text('Desativar o link?', style: imobText(16, weight: FontWeight.w800)),
        content: Text('O cliente deixa de acessar a página. Se você criar outra, o link será novo.',
            style: imobText(13, color: context.imob.textSec)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Desativar')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await _run(context, ref, (repo) => repo.revoke(lead.id));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(imobSelectionProvider(lead.id));
    final tenant = ref.watch(imobMyTenantProvider).valueOrNull;
    if (!async.hasValue || tenant == null) return const SizedBox.shrink();
    final selection = async.value;
    final url = selection == null ? '' : ImobUrls.selection(tenant, selection.token);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Text('Página do cliente', style: imobText(14, weight: FontWeight.w900)),
      ),
      if (selection == null)
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () => _edit(context, ref, null),
            icon: const Icon(Icons.web_rounded, size: 16),
            label: const Text('Montar página com imóveis'),
          ),
        )
      else ...[
        Text(selection.viewed ? 'O cliente já abriu a página.' : 'Ainda não foi aberta.',
            style: imobText(12, color: context.imob.textSec)),
        for (final item in selection.items)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(children: [
              Expanded(child: Text(item.title, style: imobText(13, weight: FontWeight.w700))),
              const SizedBox(width: 8),
              Text(
                item.visible ? (kImobReactions[item.reaction] ?? 'Sem resposta') : 'Fora da página',
                style: imobText(12, color: item.reaction == null ? context.imob.textSec : imobAccent(ref)),
              ),
            ]),
          ),
        const SizedBox(height: 6),
        Wrap(children: [
          TextButton.icon(
            onPressed: () => _send(ref, url),
            icon: const Icon(Icons.send_rounded, size: 16),
            label: const Text('Enviar'),
          ),
          TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: url));
              if (context.mounted) imobSnack(context, 'Link copiado.');
            },
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text('Copiar link'),
          ),
          TextButton(
            // ?previa=1: a conferência do corretor não conta como abertura do cliente.
            onPressed: () => launchUrl(Uri.parse('$url?previa=1'), mode: LaunchMode.externalApplication),
            child: const Text('Ver'),
          ),
          TextButton(onPressed: () => _edit(context, ref, selection), child: const Text('Editar')),
          TextButton(onPressed: () => _revoke(context, ref), child: const Text('Desativar')),
        ]),
      ],
    ]);
  }
}
