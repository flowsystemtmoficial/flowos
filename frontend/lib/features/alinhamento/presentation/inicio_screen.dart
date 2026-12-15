import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/flow_app_bar_title.dart';
import '../data/alinhamento_repository.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'assistente_bot.dart' show abrirAssistente;
import 'inicio_hero.dart';
import 'inicio_missao.dart';
import 'inicio_semana_pilares.dart';
import 'inicio_widgets.dart';

/// Início do Triforce: centro de comando com patente, missão ativa,
/// mapa da jornada, campo de batalha da semana e atalhos dos pilares.
class InicioScreen extends ConsumerWidget {
  const InicioScreen({super.key});

  Future<void> _abrir(BuildContext context, WidgetRef ref, Map passo) async {
    final rota = passo['rota'] as String?;
    if (rota == null) return;
    if (rota.startsWith('bot:')) {
      await abrirAssistente(context, fluxo: rota.substring(4));
    } else {
      await context.push(rota);
    }
    ref.invalidate(comeceAquiProvider);
    ref.invalidate(planejamentoSemanalProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trilhaAsync = ref.watch(comeceAquiProvider);
    final semanaAsync = ref.watch(planejamentoSemanalProvider(''));

    final trilha = trilhaAsync.whenOrNull(
      data: (d) => InicioTrilhaData(((d['passos'] as List?) ?? const []).cast<Map>()),
    );
    final semanaItens = semanaAsync.whenOrNull(
      data: (s) => [for (final d in s.grade) ...d.itens],
    );

    void abrir(Map p) => _abrir(context, ref, p);

    final missao = trilha != null
        ? InicioMissao(trilha: trilha, onAbrir: abrir)
        : _EstadoTrilha(
            erro: trilhaAsync.hasError,
            onRetry: () => ref.invalidate(comeceAquiProvider),
          );
    final jornada = trilha != null
        ? InicioJornada(trilha: trilha, onAbrir: abrir)
        : const SizedBox.shrink();

    return AlnScaffold(
      navIndex: AlnBottomNav.inicio,
      appBar: AppBar(
        backgroundColor: kAlnBackground,
        title: const FlowAppBarTitle(icon: Icons.home_rounded, title: 'Início'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1280),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InicioReveal(
                  child: InicioHero(
                    trilha: trilha,
                    semanaFeitos: semanaItens?.where((i) => i.feito).length,
                    semanaTotal: semanaItens?.length,
                  ),
                ),
                const SizedBox(height: 24),
                InicioReveal(delayMs: 150, child: missao),
                if (trilha != null) ...[
                  const SizedBox(height: 24),
                  InicioReveal(delayMs: 280, child: jornada),
                ],
                const SizedBox(height: 24),
                InicioReveal(
                  delayMs: 400,
                  child: LayoutBuilder(
                    builder: (context, c) {
                      const semana = InicioSemana();
                      const pilares = InicioPilares();
                      if (c.maxWidth < 900) {
                        return const Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [semana, SizedBox(height: 24), pilares],
                        );
                      }
                      return const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 3, child: semana),
                          SizedBox(width: 24),
                          Expanded(flex: 2, child: pilares),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EstadoTrilha extends StatelessWidget {
  final bool erro;
  final VoidCallback onRetry;
  const _EstadoTrilha({required this.erro, required this.onRetry});

  @override
  Widget build(BuildContext context) => InicioGlass(
    child: erro
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Sua trilha', style: alnText(16, weight: FontWeight.w700)),
              const SizedBox(height: 12),
              const Text('Não foi possível carregar sua trilha e a próxima ação.'),
              TextButton(onPressed: onRetry, child: const Text('Tentar novamente')),
            ],
          )
        : const LinearProgressIndicator(),
  );
}
