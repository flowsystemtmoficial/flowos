import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'imob_shell.dart';

const _kFaq = [
  (
    'Como cadastro um imóvel?',
    'Toque no "+" da barra inferior e em "Novo imóvel". Adicione as fotos (a primeira é a capa), '
        'preencha título, valores e localização e toque em "Publicar". Ele aparece no seu site na hora.'
  ),
  (
    'Como destaco um imóvel no site?',
    'Na lista de imóveis, toque na estrela do card. Imóveis em destaque aparecem primeiro no catálogo.'
  ),
  (
    'Como mudo a ordem dos imóveis?',
    'Na lista (sem filtros), segure o ícone de pontinhos do card e arraste. A ordem é a mesma do site.'
  ),
  (
    'Onde pego o link do meu site?',
    'Na aba "Meu site" você copia o link, gera o QR Code e envia o catálogo pelo WhatsApp.'
  ),
  (
    'Como vejo quem se interessou?',
    'A aba "Leads" mostra contatos do formulário e cliques no WhatsApp. Marque o andamento de cada um.'
  ),
  (
    'Como troco a logo, a cor ou o WhatsApp do site?',
    'Na aba "Perfil" você altera nome, logo, cor da marca, WhatsApp, CRECI e cidade. Toque em "Salvar perfil".'
  ),
];

/// App do corretor › Suporte: WhatsApp do suporte, dúvidas frequentes e chamados.
class ImobSupportScreen extends ConsumerStatefulWidget {
  const ImobSupportScreen({super.key});

  @override
  ConsumerState<ImobSupportScreen> createState() => _ImobSupportScreenState();
}

class _ImobSupportScreenState extends ConsumerState<ImobSupportScreen> {
  final _subject = TextEditingController();
  final _message = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _openWhatsapp(ImobSupportInfo info) async {
    final tenant = ref.read(imobMyTenantProvider).valueOrNull;
    final who = (tenant?.name ?? '').trim();
    final text = Uri.encodeComponent('Olá! Preciso de ajuda no app${who.isEmpty ? '' : ' ($who)'}.');
    await launchUrl(Uri.parse('https://wa.me/${info.whatsapp}?text=$text'), mode: LaunchMode.externalApplication);
  }

  Future<void> _send() async {
    final subject = _subject.text.trim();
    final message = _message.text.trim();
    if (subject.length < 3 || message.length < 5) {
      imobSnack(context, 'Preencha o assunto e descreva o problema.', error: true);
      return;
    }
    setState(() => _sending = true);
    try {
      await ref.read(imobGrowthRepositoryProvider).createTicket(
            subject,
            message,
            tenantSlug: ref.read(imobActingTenantSlugProvider),
          );
      _subject.clear();
      _message.clear();
      ref.invalidate(imobTicketsProvider);
      if (mounted) imobSnack(context, 'Chamado enviado. Responderemos por aqui.');
    } catch (e) {
      if (mounted) imobSnack(context, '$e'.replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Widget _card({required Widget child, EdgeInsets padding = const EdgeInsets.all(16)}) => Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        padding: padding,
        decoration: BoxDecoration(
          color: context.imob.surface,
          borderRadius: BorderRadius.circular(context.imob.card(20)),
          border: Border.all(color: context.imob.border),
        ),
        child: child,
      );

  Widget _contactCard(Color accent, ImobSupportInfo? info) {
    final hasPhoto = info?.photoUrl != null && info!.photoUrl!.isNotEmpty;
    final available = info?.hasWhatsapp ?? false;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(context.imob.card(24)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [accent.withValues(alpha: 0.28), context.imob.surface],
        ),
        border: Border.all(color: accent.withValues(alpha: 0.4)),
      ),
      child: Column(children: [
        Row(children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: context.imob.surfaceAlt,
            backgroundImage: hasPhoto ? CachedNetworkImageProvider(info.photoUrl!) : null,
            child: hasPhoto ? null : Icon(Icons.support_agent_rounded, color: accent, size: 30),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(info?.name?.isNotEmpty == true ? info!.name! : 'Equipe de suporte',
                  style: imobText(16, weight: FontWeight.w900)),
              const SizedBox(height: 2),
              Text(available ? 'Atendimento pelo WhatsApp' : 'WhatsApp ainda não configurado',
                  style: imobText(12.5, color: context.imob.textSec)),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF22C55E),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(context.imob.button(16))),
            ),
            onPressed: available ? () => _openWhatsapp(info!) : null,
            icon: const Icon(Icons.chat_rounded),
            label: Text('Falar no WhatsApp', style: imobText(15, weight: FontWeight.w800)),
          ),
        ),
        if (!available)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Enquanto isso, abra um chamado abaixo.', style: imobText(12, color: context.imob.textSec)),
          ),
      ]),
    );
  }

  Widget _faq() => _card(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: context.imob.border),
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Dúvidas frequentes', style: imobText(14, weight: FontWeight.w800)),
              ),
            ),
            for (final (q, a) in _kFaq)
              ExpansionTile(
                shape: const Border(),
                collapsedShape: const Border(),
                iconColor: context.imob.textSec,
                collapsedIconColor: context.imob.textSec,
                title: Text(q, style: imobText(13.5, weight: FontWeight.w700)),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [Text(a, style: imobText(13, color: context.imob.textSec))],
              ),
          ]),
        ),
      );

  Widget _newTicket(Color accent) => _card(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Abrir chamado', style: imobText(14, weight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('Descreva o problema e responderemos aqui no app.', style: imobText(12, color: context.imob.textSec)),
          const SizedBox(height: 12),
          TextField(
            controller: _subject,
            maxLength: 140,
            style: imobText(14),
            decoration: imobInput(context, 'Assunto').copyWith(counterText: ''),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _message,
            maxLines: 5,
            maxLength: 4000,
            style: imobText(14),
            decoration: imobInput(context, 'Conte o que aconteceu'),
          ),
          const SizedBox(height: 6),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: imobOn(accent),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(context.imob.button(16))),
            ),
            onPressed: _sending ? null : _send,
            icon: _sending
                ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: imobOn(accent)))
                : const Icon(Icons.send_rounded),
            label: Text(_sending ? 'Enviando…' : 'Enviar chamado',
                style: imobText(15, weight: FontWeight.w800, color: imobOn(accent))),
          ),
        ]),
      );

  Widget _tickets(List<ImobTicket> list) {
    if (list.isEmpty) return const SizedBox.shrink();
    final colors = {
      'open': Color(0xFFF59E0B),
      'answered': Color(0xFF10B981),
      'closed': context.imob.textSec,
    };
    return _card(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Meus chamados', style: imobText(14, weight: FontWeight.w800)),
        const SizedBox(height: 10),
        for (final t in list)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: context.imob.surfaceAlt,
              borderRadius: BorderRadius.circular(context.imob.card(14)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(t.subject, style: imobText(13.5, weight: FontWeight.w800))),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: (colors[t.status] ?? context.imob.textSec).withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(kImobTicketStatuses[t.status] ?? t.status,
                      style: imobText(11, weight: FontWeight.w800, color: colors[t.status] ?? context.imob.textSec)),
                ),
              ]),
              const SizedBox(height: 6),
              Text(t.message, style: imobText(12.5, color: context.imob.textSec)),
              if (t.adminReply != null) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Resposta do suporte',
                        style: imobText(11, weight: FontWeight.w800, color: context.imob.successText)),
                    const SizedBox(height: 4),
                    Text(t.adminReply!, style: imobText(13)),
                  ]),
                ),
              ],
            ]),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = imobAccent(ref);
    final info = ref.watch(imobSupportInfoProvider).valueOrNull;
    final tickets = ref.watch(imobTicketsProvider).valueOrNull ?? const <ImobTicket>[];
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ImobCentered(
        maxWidth: 680,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 130),
          children: [
            ImobHeader(
              eyebrow: 'Estamos aqui para ajudar',
              title: 'Suporte',
              trailing: ImobHeaderButton(
                icon: Icons.arrow_back_rounded,
                tooltip: 'Voltar',
                onPressed: () => context.canPop() ? context.pop() : context.go('/imobgrowth/perfil'),
              ),
            ),
            _contactCard(accent, info),
            _faq(),
            _newTicket(accent),
            _tickets(tickets),
          ],
        ),
      ),
    );
  }
}
