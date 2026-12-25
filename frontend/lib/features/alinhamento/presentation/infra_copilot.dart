import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_service.dart' show currentUserProvider;
import '../../../core/config/dynamic_config_service.dart' show ecosystemNamesProvider;
import '../data/business.dart' show businessProvider;
import '../data/business_market.dart' show businessMarketsProvider;
import '../data/mentor_controller.dart';
import '../data/mentor_repository.dart';
import 'alinhamento_theme.dart';
import 'infra_jarvis_screen.dart' show infraJarvisSpecialist;
import 'infra_workspace_config.dart';
import 'mentor_chat.dart';

/// Conversa da IA de cada infra (`system_key`). O painel flutuante e a tela cheia usam o mesmo
/// controller, então a conversa sobrevive à troca de telas e nunca diverge entre os dois.
final infraCopilotControllerProvider = ChangeNotifierProvider.family<MentorController, String>((ref, key) {
  // Trocou de conta, a conversa em memória não vale mais.
  ref.watch(currentUserProvider.select((u) => u?.email));
  var cfg = InfraWorkspaceConfig.byKey(key)!;
  final nome = ref.read(ecosystemNamesProvider).asData?.value[cfg.brandEcosystem];
  if (nome != null && nome.isNotEmpty) cfg = cfg.withLabel(nome);
  final controller = MentorController(
    ref.watch(mentorRepositoryProvider),
    specialist: infraJarvisSpecialist(cfg),
  )..infraKey = key;
  // A IA pode ter gravado nicho, dor, persona etc.: a tela atrás do painel precisa recarregar.
  controller.onRespondido = () {
    ref.invalidate(businessProvider);
    ref.invalidate(businessMarketsProvider);
  };
  controller.initialise();
  return controller;
});

final infraCopilotAbertoProvider = StateProvider<bool>((ref) => false);

const _kInfraPrefixo = '/alinhamento/operacao/infra-ia/';

/// Infra dona da rota (`.../infra-ia/<key>/...`), ou nulo fora das infras.
InfraWorkspaceConfig? infraDaRota(String path) {
  if (!path.startsWith(_kInfraPrefixo)) return null;
  return InfraWorkspaceConfig.byKey(path.substring(_kInfraPrefixo.length).split('/').first);
}

/// Nome da tela aberta, para a IA saber do que o usuário está falando.
String infraTelaDaRota(String path) {
  final partes = path.substring(_kInfraPrefixo.length).split('/').skip(1).toList();
  if (partes.isEmpty) return '';
  final seg = partes.first;
  final tela = InfraScreen.values.where((s) => s.seg == seg).firstOrNull?.label ?? seg.replaceAll('-', ' ');
  final sub = partes.length < 2
      ? null
      : kInfraLayers.where((l) => l.$1 == partes[1]).firstOrNull?.$2;
  return sub == null ? tela : '$tela › $sub';
}

Future<void> confirmarLimparConversaInfra(BuildContext context, MentorController controller) async {
  if (controller.busy || controller.messages.isEmpty) return;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: kAlnSurface,
      title: Text('Limpar conversa?', style: alnText(16, weight: FontWeight.w800)),
      content: Text(
        'O histórico visual deste chat será limpo. Os dados da infraestrutura continuam intactos.',
        style: alnText(13, color: kAlnTextSec),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Limpar conversa'),
        ),
      ],
    ),
  );
  if (ok == true && context.mounted) await controller.clearChat();
}

/// Corpo do chat com os estados de carregamento e de falha.
class InfraCopilotChat extends StatelessWidget {
  final MentorController controller;
  const InfraCopilotChat({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    if (controller.loading) return const Center(child: CircularProgressIndicator());
    if (controller.status.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Não foi possível abrir a ${controller.specialist!.name}.'),
            const SizedBox(height: 8),
            TextButton(onPressed: controller.initialise, child: const Text('Tentar novamente')),
          ],
        ),
      );
    }
    return MentorChat(controller: controller);
  }
}

/// Botão flutuante e painel do copilot da infra. Ocupa o corpo inteiro da tela, mas só o botão e
/// o painel recebem toques: o resto continua utilizável.
class InfraCopilot extends ConsumerWidget {
  final InfraWorkspaceConfig config;

  /// Caminho da tela aberta.
  final String rota;

  /// Distância do botão até o rodapé (maior quando a tela tem um botão flutuante próprio).
  final double bottom;

  const InfraCopilot({super.key, required this.config, required this.rota, this.bottom = 16});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final aberto = ref.watch(infraCopilotAbertoProvider);
    if (!aberto) {
      return Stack(
        children: [
          Positioned(
            right: 16,
            bottom: bottom,
            child: FloatingActionButton(
              heroTag: null,
              tooltip: config.iaName,
              backgroundColor: config.accent,
              foregroundColor: Colors.white,
              shape: const CircleBorder(),
              onPressed: () => ref.read(infraCopilotAbertoProvider.notifier).state = true,
              child: const Icon(Icons.auto_awesome_rounded),
            ),
          ),
        ],
      );
    }

    final controller = ref.watch(infraCopilotControllerProvider(config.key));
    controller.telaAtual = infraTelaDaRota(rota);
    final celular = MediaQuery.sizeOf(context).width < 800;

    final painel = Material(
      color: kAlnBackground,
      elevation: 12,
      clipBehavior: Clip.antiAlias,
      shape: celular
          ? null
          : RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: kAlnBorder),
            ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
            child: Row(
              children: [
                Icon(Icons.auto_awesome_rounded, size: 18, color: config.accent),
                const SizedBox(width: 8),
                Expanded(child: Text(config.iaName, style: alnText(14, weight: FontWeight.w800))),
                if (controller.messages.isNotEmpty)
                  IconButton(
                    tooltip: 'Limpar conversa',
                    visualDensity: VisualDensity.compact,
                    onPressed: controller.busy ? null : () => confirmarLimparConversaInfra(context, controller),
                    icon: const Icon(Icons.delete_sweep_outlined, color: Color(0xFFF87171), size: 19),
                  ),
                IconButton(
                  tooltip: 'Fechar',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => ref.read(infraCopilotAbertoProvider.notifier).state = false,
                  icon: Icon(Icons.close_rounded, color: kAlnTextSec, size: 20),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: kAlnBorder),
          Expanded(child: InfraCopilotChat(controller: controller)),
        ],
      ),
    );

    return LayoutBuilder(
      builder: (context, box) => Stack(
        children: [
          if (celular)
            Positioned.fill(child: painel)
          else
            Positioned(
              right: 16,
              bottom: 16,
              width: math.min(420, box.maxWidth - 32),
              height: math.min(680, box.maxHeight - 32),
              child: painel,
            ),
        ],
      ),
    );
  }
}
