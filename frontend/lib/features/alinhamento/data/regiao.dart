import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/core/network/convex_client.dart';

/// Região de onde o dono atende (`alinhamento:getRegiao` / `saveRegiao`).
/// Fica em cache para os prompts não esperarem a rede a cada vez.
final regiaoProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final r = await ref.watch(convexClientProvider).query('alinhamento:getRegiao', {});
  return Map<String, dynamic>.from(r as Map);
});

/// Bloco "MINHA REGIÃO" dos prompts de IA; vazio enquanto nada foi preenchido.
String blocoRegiao(Map<String, dynamic> d) {
  final lugar = ['${d['cidade'] ?? ''}', '${d['estado'] ?? ''}'].where((t) => t.isNotEmpty).join(', ');
  final horas = d['horasDeslocamento'] is num ? d['horasDeslocamento'] as num : 0;
  final obs = '${d['observacoes'] ?? ''}';
  if (lugar.isEmpty && horas == 0 && obs.isEmpty) return '';
  return [
    '=== MINHA REGIÃO (vale acima de qualquer região citada em personas, mercado ou textos do sistema) ===',
    if (lugar.isNotEmpty) 'Estou em: $lugar.',
    if (horas > 0) 'Atendo presencialmente a até ${'$horas'.replaceAll(RegExp(r'\.0$'), '').replaceAll('.', ',')} h de distância.',
    if (obs.isNotEmpty) obs,
    'Se uma persona ou outro dado apontar outra região, adapte para a minha e avise.',
  ].join('\n');
}

/// [prompt] com a região no começo. Sem região, ou se ela não carregar, devolve o prompt como está.
Future<String> comRegiao(BuildContext context, String prompt) async {
  try {
    final bloco = blocoRegiao(await ProviderScope.containerOf(context, listen: false).read(regiaoProvider.future));
    return bloco.isEmpty ? prompt : '$bloco\n\n$prompt';
  } catch (_) {
    return prompt;
  }
}

/// Copia um prompt de IA já com a região.
Future<void> copiarPrompt(BuildContext context, String prompt) async =>
    Clipboard.setData(ClipboardData(text: await comRegiao(context, prompt)));
