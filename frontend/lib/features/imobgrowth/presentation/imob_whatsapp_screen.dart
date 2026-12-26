import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/features/imobgrowth/data/imob_ai.dart';
import 'package:flow_os/features/imobgrowth/data/imob_whatsapp.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

/// Gestor › WhatsApp: conecta o número da imobiliária pelo QR Code.
class ImobWhatsappScreen extends ConsumerStatefulWidget {
  const ImobWhatsappScreen({super.key});

  @override
  ConsumerState<ImobWhatsappScreen> createState() => _ImobWhatsappState();
}

class _ImobWhatsappState extends ConsumerState<ImobWhatsappScreen> {
  String? _qr;
  bool _busy = false;

  Future<void> _run(Future<void> Function(ImobWhatsappRepository repo) action) async {
    setState(() => _busy = true);
    try {
      await action(ref.read(imobWhatsappRepositoryProvider));
      if (mounted) ref.invalidate(imobWaStatusProvider);
    } catch (e) {
      if (mounted) imobSnack(context, '$e'.replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _connect() => _run((repo) async {
        final qr = await repo.connect();
        if (mounted) setState(() => _qr = qr);
      });

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(imobWaStatusProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ImobCentered(
        maxWidth: 680,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 130),
          children: [
            const ImobHeader(eyebrow: 'Atendimento dentro da ficha do lead', title: 'WhatsApp'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: async.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => ImobError(e, onRetry: () => ref.invalidate(imobWaStatusProvider)),
                data: (s) {
                  if (!s.available) return Text('O WhatsApp ainda não está disponível neste servidor.', style: imobText(13));
                  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(s.connected ? '✅ Número conectado' : 'Nenhum número conectado', style: imobText(16, weight: FontWeight.w900)),
                    const SizedBox(height: 8),
                    Text(
                      'Use o número comercial da imobiliária, não um pessoal: toda conversa nova pode virar lead. '
                      'Pelo app você responde em até 24 horas após a última mensagem do cliente.',
                      style: imobText(12.5, color: context.imob.textSec),
                    ),
                    const SizedBox(height: 14),
                    if (!s.connected && _qr != null) ...[
                      Center(
                        child: Container(
                          color: Colors.white,
                          padding: const EdgeInsets.all(8),
                          child: Image.memory(base64Decode(_qr!.split(',').last), width: 260, height: 260, gaplessPlayback: true),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text('No celular: WhatsApp › Aparelhos conectados › Conectar aparelho.', textAlign: TextAlign.center, style: imobText(12.5)),
                      TextButton(onPressed: () => ref.invalidate(imobWaStatusProvider), child: const Text('Já escaneei')),
                    ],
                    if (!s.connected)
                      FilledButton.icon(
                        onPressed: _busy ? null : _connect,
                        icon: const Icon(Icons.qr_code_rounded),
                        label: Text(_qr == null ? 'Conectar número' : 'Gerar outro QR Code'),
                      )
                    else
                      OutlinedButton(
                        onPressed: _busy
                            ? null
                            : () => _run((repo) async {
                                  await repo.disconnect();
                                  if (mounted) setState(() => _qr = null);
                                }),
                        child: const Text('Desconectar'),
                      ),
                    const SizedBox(height: 10),
                    Material(
                      type: MaterialType.transparency,
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('Número novo vira lead', style: imobText(14, weight: FontWeight.w800)),
                        value: s.autoLead,
                        activeThumbColor: imobAccent(ref),
                        onChanged: _busy ? null : (v) => _run((repo) => repo.setAutoLead(v)),
                      ),
                    ),
                    const _AssistantSwitch(),
                  ]);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AssistantSwitch extends ConsumerWidget {
  const _AssistantSwitch();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ai = ref.watch(imobAiStatusProvider).valueOrNull;
    if (ai == null || (!ai.assistantAvailable && !ai.assistantEnabled)) return const SizedBox.shrink();
    if (!ai.inPlan) {
      return Text('O assistente no WhatsApp não está no seu plano. Fale com o suporte para contratar.',
          style: imobText(12.5, color: context.imob.textSec));
    }
    Future<void> apply(Future<void> Function() change) async {
      try {
        await change();
        if (context.mounted) ref.invalidate(imobAiStatusProvider);
      } catch (e) {
        if (context.mounted) imobSnack(context, '$e'.replaceFirst('Exception: ', ''), error: true);
      }
    }

    return Material(
      type: MaterialType.transparency,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text('Assistente virtual no primeiro contato', style: imobText(14, weight: FontWeight.w800)),
        subtitle: Text(
          'Responde número novo (texto ou áudio), mostra imóveis, anota pedido de visita e passa para a equipe. Sai da conversa assim que alguém responder. '
          'Usos de IA no mês: ${ai.used} de ${ai.limit}.',
          style: imobText(12, color: context.imob.textSec),
        ),
        value: ai.assistantEnabled,
        activeThumbColor: imobAccent(ref),
        onChanged: (v) => apply(() => ref.read(imobAiRepositoryProvider).setAssistant(v)),
      ),
        if (ai.assistantEnabled)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Chamar leads do site e dos portais', style: imobText(14, weight: FontWeight.w800)),
            subtitle: Text(
              'Manda a primeira mensagem para quem deixou o telefone, até 20 por dia. Atenção: mensagem ativa por WhatsApp pode levar ao bloqueio do número.',
              style: imobText(12, color: context.imob.textSec),
            ),
            value: ai.outreachEnabled,
            activeThumbColor: imobAccent(ref),
            onChanged: (v) => apply(() => ref.read(imobAiRepositoryProvider).setOutreach(v)),
          ),
      ]),
    );
  }
}
