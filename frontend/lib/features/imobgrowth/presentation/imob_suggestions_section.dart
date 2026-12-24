import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flow_os/features/imobgrowth/data/imob_ai.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_crm_widgets.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

/// Imóveis que combinam com o lead, com envio pelo WhatsApp.
class ImobSuggestionsSection extends ConsumerWidget {
  final ImobLead lead;
  const ImobSuggestionsSection({super.key, required this.lead});

  void _send(ImobTenant tenant, ImobProperty p) {
    var phone = (lead.phone ?? '').replaceAll(RegExp(r'\D'), '');
    if (phone.length == 10 || phone.length == 11) phone = '55$phone';
    final text = Uri.encodeComponent('${p.title} — ${imobBrl(p.price)}\n${ImobUrls.property(tenant, p)}');
    launchUrl(Uri.parse('https://wa.me/$phone?text=$text'), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(imobSuggestionsProvider(lead.id)).valueOrNull ?? const <ImobSuggestion>[];
    final tenant = ref.watch(imobMyTenantProvider).valueOrNull;
    if (items.isEmpty || tenant == null) return const SizedBox.shrink();

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Text('Imóveis sugeridos', style: imobText(14, weight: FontWeight.w900)),
      ),
      for (final s in items)
        Material(
          type: MaterialType.transparency,
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(s.property.title, style: imobText(13.5, weight: FontWeight.w800)),
            subtitle: Text('${imobBrl(s.property.price)} · ${s.reasons.join(', ')}', style: imobText(12, color: context.imob.textSec)),
            trailing: IconButton(
              tooltip: 'Enviar pelo WhatsApp',
              icon: Icon(Icons.send_rounded, color: imobAccent(ref)),
              onPressed: () {
                _send(tenant, s.property);
                imobRegisterContact(ref, lead.id);
              },
            ),
          ),
        ),
    ]);
  }
}
