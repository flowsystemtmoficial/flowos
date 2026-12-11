import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import 'alinhamento_theme.dart';
import 'assistente_bot.dart' show abrirAssistente;
import 'inicio_card.dart';
import 'inicio_trilha_etapa.dart';

class InicioJornadaCards extends ConsumerWidget {
  const InicioJornadaCards({super.key});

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
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(comeceAquiProvider)
      .when(
        loading: () => const InicioCard(child: LinearProgressIndicator()),
        error: (_, _) => InicioCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Sua trilha', style: alnText(16, weight: FontWeight.w700)),
              const SizedBox(height: 12),
              const Text(
                'Não foi possível carregar sua trilha e a próxima ação.',
              ),
              TextButton(
                onPressed: () => ref.invalidate(comeceAquiProvider),
                child: const Text('Tentar novamente'),
              ),
            ],
          ),
        ),
        data: (dados) {
          final passos = ((dados['passos'] as List?) ?? const []).cast<Map>();
          final feitos = passos.where((p) => p['ok'] == true).length;
          final proximo = passos.where((p) => p['ok'] != true).firstOrNull;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InicioCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 20,
                      runSpacing: 8,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        Text(
                          'Sua trilha',
                          style: alnText(16, weight: FontWeight.w700),
                        ),
                        Text(
                          '$feitos de ${passos.length} concluídos',
                          style: alnText(11, color: kAlnTextSec, spacing: 1),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    if (passos.isEmpty)
                      const Text('Sua trilha está sendo preparada.'),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (var i = 0; i < passos.length; i++)
                            InicioTrilhaEtapa(
                              passo: passos[i],
                              primeira: i == 0,
                              ultima: i == passos.length - 1,
                              atual: passos[i] == proximo,
                              onTap: () => _abrir(context, ref, passos[i]),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              InicioCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Sua melhor próxima ação',
                      style: alnText(18, weight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'O passo que abre o próximo nível do seu plano.',
                      style: alnText(13, color: kAlnTextSec),
                    ),
                    const SizedBox(height: 22),
                    if (proximo != null) ...[
                      Text(
                        'ETAPA ${passos.indexOf(proximo) + 1} DE ${passos.length}',
                        style: alnText(
                          10,
                          color: const Color(0xFFC4B5FD),
                          spacing: 1.5,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '${proximo['titulo'] ?? ''}',
                        style: alnText(19, weight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${proximo['como'] ?? proximo['porque'] ?? ''}',
                        style: alnText(13, color: kAlnTextSec),
                      ),
                      const SizedBox(height: 18),
                      FilledButton.icon(
                        onPressed: () => _abrir(context, ref, proximo),
                        icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                        label: const Text('Fazer agora'),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        '${proximo['progresso'] ?? 'Próximo passo da sua trilha'}',
                        style: alnText(12, color: kAlnTextSec),
                      ),
                    ] else ...[
                      Text(
                        passos.isEmpty
                            ? 'Comece pelo seu plano'
                            : 'Trilha concluída. Continue construindo!',
                        style: alnText(18),
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: () => context.push('/alinhamento/acao'),
                        child: const Text('Abrir meu plano'),
                      ),
                    ],
                    const SizedBox(height: 14),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: passos.isEmpty ? 0 : feitos / passos.length,
                        minHeight: 5,
                        color: kAlnPrimary,
                        backgroundColor: Colors.white.withValues(alpha: .08),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '$feitos de ${passos.length} etapas concluídas',
                      style: alnText(11, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      );
}
