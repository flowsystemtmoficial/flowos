import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flow_os/features/imobgrowth/data/imob_ai.dart';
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
      backgroundColor: Colors.transparent,
      body: tenantAsync.when(
        loading: () => Center(child: CircularProgressIndicator(color: accent)),
        error: (e, _) => Center(child: Text('$e', style: imobText(13, color: Colors.redAccent))),
        data: (t) {
          final url = ImobUrls.site(t);
          final published = props.where((p) => p.status != 'hidden').toList();
          return ImobCentered(
            maxWidth: 680,
            child: ListView(
              padding: const EdgeInsets.only(bottom: 130),
              children: [
                const ImobHeader(eyebrow: 'Seu catálogo digital', title: 'Meu site'),
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [accent.withValues(alpha: 0.38), accent.withValues(alpha: 0.06), context.imob.surface],
                    ),
                    borderRadius: BorderRadius.circular(context.imob.card(24)),
                    border: Border.all(color: accent.withValues(alpha: 0.4)),
                    boxShadow: [BoxShadow(color: accent.withValues(alpha: 0.15), blurRadius: 30, offset: const Offset(0, 10))],
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.5)),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Container(width: 7, height: 7, decoration: const BoxDecoration(color: Color(0xFF10B981), shape: BoxShape.circle)),
                          const SizedBox(width: 6),
                          Text('No ar', style: imobText(11.5, weight: FontWeight.w800, color: context.imob.successText)),
                        ]),
                      ),
                      const SizedBox(width: 8),
                      Text('${published.length} imóveis publicados', style: imobText(12, color: context.imob.textSec)),
                    ]),
                    const SizedBox(height: 14),
                    SelectableText(url.replaceFirst('https://', ''),
                        style: imobText(20, weight: FontWeight.w900).copyWith(letterSpacing: -0.4)),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF22C55E),
                          foregroundColor: const Color(0xFF052E16),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(context.imob.button(14))),
                        ),
                        onPressed: () => _whats('Confira meus imóveis disponíveis: $url'),
                        icon: const Icon(Icons.chat_rounded, size: 18),
                        label: Text('Enviar no WhatsApp',
                            style: imobText(14, weight: FontWeight.w800, color: const Color(0xFF052E16))),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: context.imob.text,
                            side: BorderSide(color: context.imob.border),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(context.imob.button(14))),
                          ),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: url));
                            imobSnack(context, 'Link copiado.');
                          },
                          icon: const Icon(Icons.copy_rounded, size: 17),
                          label: const Text('Copiar link'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: context.imob.text,
                            side: BorderSide(color: context.imob.border),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(context.imob.button(14))),
                          ),
                          onPressed: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
                          icon: const Icon(Icons.open_in_new_rounded, size: 17),
                          label: const Text('Abrir site'),
                        ),
                      ),
                    ]),
                  ]),
                ),
                const SizedBox(height: 18),
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [BoxShadow(color: accent.withValues(alpha: 0.3), blurRadius: 30)],
                    ),
                    child: QrImageView(data: url, size: 180),
                  ),
                ),
                const SizedBox(height: 18),
                _FeedCard(accent: accent),
                const SizedBox(height: 10),
                _LeadIntakeCard(accent: accent),
                const SizedBox(height: 10),
                const _McpCard(),
                const SizedBox(height: 10),
                Center(
                  child: Text('Use o QR code em placas, cartões e no stories.', style: imobText(12, color: context.imob.textSec)),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(20, 26, 20, 10),
                  child: Text('Link de cada imóvel', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: context.imob.text)),
                ),
                if (published.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Text('Nenhum imóvel publicado ainda.', style: imobText(13, color: context.imob.textSec)),
                  ),
                for (final p in published)
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: context.imob.surface,
                      borderRadius: BorderRadius.circular(context.imob.card(16)),
                      border: Border.all(color: context.imob.border),
                    ),
                    child: Row(children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox(
                          width: 54,
                          height: 54,
                          child: p.cover != null
                              ? Image.network(p.cover!, fit: BoxFit.cover, cacheWidth: 160, gaplessPlayback: true,
                                  errorBuilder: (_, _, _) => ColoredBox(color: context.imob.surfaceAlt))
                              : ColoredBox(color: context.imob.surfaceAlt, child: Icon(Icons.photo_outlined, color: context.imob.textSec)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: imobText(13.5, weight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text(imobBrl(p.price), style: imobText(13, weight: FontWeight.w800, color: accent)),
                        ]),
                      ),
                      IconButton(
                        tooltip: 'Copiar link',
                        icon: Icon(Icons.copy_rounded, size: 18, color: context.imob.textSec),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: ImobUrls.property(t, p)));
                          imobSnack(context, 'Link copiado.');
                        },
                      ),
                      IconButton(
                        tooltip: 'Enviar no WhatsApp',
                        icon: const Icon(Icons.chat_rounded, size: 18, color: Color(0xFF22C55E)),
                        onPressed: () => _whats('${p.title} — ${imobBrl(p.price)}\n${ImobUrls.property(t, p)}'),
                      ),
                    ]),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}


/// Feed XML para ZAP, VivaReal e OLX: o corretor cola o link no painel do portal.
class _FeedCard extends ConsumerWidget {
  final Color accent;
  const _FeedCard({required this.accent});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final info = ref.watch(imobFeedInfoProvider).valueOrNull;
    if (info == null) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.imob.surface,
        borderRadius: BorderRadius.circular(context.imob.card(20)),
        border: Border.all(color: context.imob.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Anunciar em portais', style: imobText(15, weight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(
          '${info.ready} ${info.ready == 1 ? 'imóvel pronto' : 'imóveis prontos'} no feed (ZAP, VivaReal, OLX). '
          'Cole este link no painel do portal; ele atualiza sozinho.',
          style: imobText(12.5, color: context.imob.textSec),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: context.imob.text, side: BorderSide(color: context.imob.border)),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: info.url));
            imobSnack(context, 'Link do feed copiado.');
          },
          icon: const Icon(Icons.copy_rounded, size: 18),
          label: const Text('Copiar link do feed'),
        ),
        if (info.pending.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('Faltam dados em ${info.pending.length}:', style: imobText(12.5, weight: FontWeight.w700, color: accent)),
          const SizedBox(height: 4),
          for (final p in info.pending.take(5))
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text('• ${p.title}: ${p.reasons.join(', ')}', style: imobText(12, color: context.imob.textSec)),
            ),
        ],
        if (info.warnings.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('O portal pode recusar ${info.warnings.length}:',
              style: imobText(12.5, weight: FontWeight.w700, color: const Color(0xFFF59E0B))),
          const SizedBox(height: 4),
          for (final p in info.warnings.take(5))
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text('• ${p.title}: ${p.reasons.join(', ')}', style: imobText(12, color: context.imob.textSec)),
            ),
        ],
      ]),
    );
  }
}

/// Endereços que recebem leads dos portais e de automações direto no funil.
/// Endereço para o Claude ou o ChatGPT consultarem os dados (só leitura). Só o gestor vê.
class _McpCard extends ConsumerStatefulWidget {
  const _McpCard();

  @override
  ConsumerState<_McpCard> createState() => _McpCardState();
}

class _McpCardState extends ConsumerState<_McpCard> {
  String? _url;
  bool _busy = false;

  Future<bool> _confirm(String title, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(action)),
          ],
        ),
      ) ==
      true;

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      ref.invalidate(imobMcpProvider);
    } catch (e) {
      if (mounted) imobSnack(context, '$e'.replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _create(bool active) async {
    if (active && !await _confirm('O endereço atual para de funcionar. Gerar outro?', 'Gerar')) return;
    await _run(() async {
      final path = await ref.read(imobAiRepositoryProvider).createMcp();
      if (mounted) setState(() => _url = '${ImobUrls.apiBase}$path');
    });
  }

  Future<void> _revoke() async {
    if (!await _confirm('Desligar o conector?', 'Desligar')) return;
    await _run(() async {
      await ref.read(imobAiRepositoryProvider).revokeMcp();
      if (mounted) setState(() => _url = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final active = ref.watch(imobMcpProvider).valueOrNull;
    if (active == null) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.imob.surface,
        borderRadius: BorderRadius.circular(context.imob.card(20)),
        border: Border.all(color: context.imob.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Perguntar pelo Claude ou ChatGPT', style: imobText(15, weight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(
          'Adicione o endereço como conector personalizado, sem login. Ele consulta funil, leads parados, imóveis (inclusive sem '
          'visita), agenda, propostas, desempenho dos corretores e origem das vendas. De cliente, só o primeiro nome. '
          'Quem tiver o endereço vê esses dados.',
          style: imobText(12.5, color: context.imob.textSec),
        ),
        if (_url != null) ...[
          const SizedBox(height: 8),
          Text('Copie agora: ele não aparece de novo.', style: imobText(12.5, weight: FontWeight.w700)),
          OutlinedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: _url!));
              imobSnack(context, 'Endereço copiado.');
            },
            icon: const Icon(Icons.copy_rounded, size: 18),
            label: const Text('Copiar endereço do conector'),
          ),
        ],
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton(onPressed: _busy ? null : () => _create(active), child: Text(active ? 'Gerar novo endereço' : 'Gerar endereço')),
          if (active) TextButton(onPressed: _busy ? null : _revoke, child: const Text('Desligar')),
        ]),
      ]),
    );
  }
}

class _LeadIntakeCard extends ConsumerWidget {
  final Color accent;
  const _LeadIntakeCard({required this.accent});

  Future<void> _create(BuildContext context, WidgetRef ref, {bool rotate = false}) async {
    if (rotate) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: context.imob.surface,
          title: Text('Trocar os endereços?', style: imobText(16, weight: FontWeight.w800)),
          content: Text('Os atuais param de funcionar. Você terá de cadastrar os novos no portal.',
              style: imobText(13, color: context.imob.textSec)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Trocar')),
          ],
        ),
      );
      if (ok != true || !context.mounted) return;
    }
    try {
      await ref
          .read(imobGrowthRepositoryProvider)
          .createLeadToken(rotate: rotate, tenantSlug: ref.read(imobActingTenantSlugProvider));
      ref.invalidate(imobIntegrationsProvider);
      ref.invalidate(imobFeedInfoProvider);
    } catch (e) {
      if (context.mounted) imobSnack(context, '$e'.replaceFirst('Exception: ', ''), error: true);
    }
  }

  Widget _copy(BuildContext context, String label, String url) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: context.imob.text, side: BorderSide(color: context.imob.border)),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: url));
            imobSnack(context, 'Endereço copiado.');
          },
          icon: const Icon(Icons.copy_rounded, size: 18),
          label: Text(label),
        ),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final info = ref.watch(imobIntegrationsProvider).valueOrNull;
    if (info == null) return const SizedBox.shrink();
    final olx = info.olxUrl;
    final inbound = info.inboundUrl;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.imob.surface,
        borderRadius: BorderRadius.circular(context.imob.card(20)),
        border: Border.all(color: context.imob.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Receber leads automaticamente', style: imobText(15, weight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(
          olx == null
              ? 'Gere um endereço para os contatos dos portais e anúncios caírem direto no seu funil. '
                  'Ao ativar, seu e-mail passa a constar no link do feed, porque os portais exigem.'
              : 'Cadastre o endereço dos portais no Grupo OLX. O outro serve para Make ou Zapier '
                  '(anúncios do Facebook e Instagram). Não compartilhe com mais ninguém.',
          style: imobText(12.5, color: context.imob.textSec),
        ),
        if (olx == null) ...[
          const SizedBox(height: 10),
          FilledButton(onPressed: () => _create(context, ref), child: const Text('Ativar')),
        ] else ...[
          _copy(context, 'Copiar endereço dos portais', olx),
          if (inbound != null) _copy(context, 'Copiar endereço para automações', inbound),
          TextButton(onPressed: () => _create(context, ref, rotate: true), child: const Text('Trocar endereços')),
        ],
      ]),
    );
  }
}
