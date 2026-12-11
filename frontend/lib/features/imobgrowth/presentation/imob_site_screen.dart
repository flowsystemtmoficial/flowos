import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'imob_shell.dart';

/// "Meu site": link do catálogo digital, QR code e compartilhamento.
class ImobSiteScreen extends ConsumerWidget {
  const ImobSiteScreen({super.key});

  void _whats(String text) => launchUrl(
        Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}'),
        mode: LaunchMode.externalApplication,
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = imobAccent(ref);
    final tenantAsync = ref.watch(imobMyTenantProvider);
    final props = ref.watch(imobPropertiesProvider).valueOrNull ?? const <ImobProperty>[];

    return Scaffold(
      backgroundColor: kImobBg,
      appBar: imobAppBar('Meu site'),
      body: tenantAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e', style: imobText(13, color: Colors.redAccent))),
        data: (t) {
          final url = ImobUrls.site(t);
          final published = props.where((p) => p.status != 'hidden').toList();
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [accent.withValues(alpha: 0.35), kImobSurface]),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: kImobBorder),
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Seu catálogo digital', style: imobText(13, color: kImobTextSec)),
                      const SizedBox(height: 4),
                      SelectableText(url.replaceFirst('https://', ''),
                          style: imobText(18, weight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      Text('${published.length} imóveis publicados', style: imobText(12.5, color: kImobTextSec)),
                      const SizedBox(height: 14),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: const Color(0xFF16A34A)),
                          onPressed: () => _whats('Confira meus imóveis disponíveis: $url'),
                          icon: const Icon(Icons.chat_rounded, size: 18),
                          label: const Text('Enviar no WhatsApp'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: url));
                            imobSnack(context, 'Link copiado.');
                          },
                          icon: const Icon(Icons.copy_rounded, size: 18),
                          label: const Text('Copiar link'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
                          icon: const Icon(Icons.open_in_new_rounded, size: 18),
                          label: const Text('Abrir site'),
                        ),
                      ]),
                    ]),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                      child: QrImageView(data: url, size: 180),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Center(
                    child: Text('Use o QR code em placas, cartões e no stories.',
                        style: imobText(12, color: kImobTextSec)),
                  ),
                  const SizedBox(height: 20),
                  Text('Link de cada imóvel', style: imobText(14, weight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  if (published.isEmpty)
                    Text('Nenhum imóvel publicado ainda.', style: imobText(13, color: kImobTextSec)),
                  for (final p in published)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: kImobSurface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: kImobBorder),
                      ),
                      child: ListTile(
                        title: Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: imobText(13.5)),
                        subtitle: Text(imobBrl(p.price), style: imobText(12, color: accent)),
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          IconButton(
                            tooltip: 'Copiar link',
                            icon: const Icon(Icons.copy_rounded, size: 18, color: kImobTextSec),
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: ImobUrls.property(t, p)));
                              imobSnack(context, 'Link copiado.');
                            },
                          ),
                          IconButton(
                            tooltip: 'Enviar no WhatsApp',
                            icon: const Icon(Icons.chat_rounded, size: 18, color: Color(0xFF16A34A)),
                            onPressed: () => _whats('${p.title} — ${imobBrl(p.price)}\n${ImobUrls.property(t, p)}'),
                          ),
                        ]),
                      ),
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
