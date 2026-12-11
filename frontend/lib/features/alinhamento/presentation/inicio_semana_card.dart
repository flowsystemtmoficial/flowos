import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import 'alinhamento_theme.dart';
import 'inicio_card.dart';

class InicioSemanaCard extends ConsumerWidget {
  const InicioSemanaCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => InicioCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 24,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('Esta semana', style: alnText(18, weight: FontWeight.w700)),
            TextButton.icon(
              onPressed: () async {
                await context.push('/alinhamento/semana');
                ref.invalidate(planejamentoSemanalProvider);
              },
              icon: const Icon(Icons.arrow_forward_rounded, size: 16),
              label: const Text('Ver planejamento'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ref
            .watch(planejamentoSemanalProvider(''))
            .when(
              loading: () => const LinearProgressIndicator(),
              error: (_, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Não foi possível carregar sua semana.',
                    style: alnText(13, color: kAlnTextSec),
                  ),
                  TextButton(
                    onPressed: () =>
                        ref.invalidate(planejamentoSemanalProvider('')),
                    child: const Text('Tentar novamente'),
                  ),
                ],
              ),
              data: (semana) {
                final itens = [
                  for (final dia in semana.grade)
                    for (final item in dia.itens) (dia: dia.dia, item: item),
                ];
                final feitos = itens.where((e) => e.item.feito).length;
                final pendentes = itens
                    .where((e) => !e.item.feito)
                    .take(4)
                    .toList();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_data(semana.inicio)} — ${_data(semana.fim)}',
                      style: alnText(11, color: kAlnTextSec, spacing: 1),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'FOCO DA SEMANA',
                      style: alnText(
                        10,
                        color: const Color(0xFFC4B5FD),
                        spacing: 1.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      semana.resultadoCentral?.isNotEmpty == true
                          ? semana.resultadoCentral!
                          : semana.central?.titulo ??
                                'Defina o resultado que quer construir nesta semana.',
                      style: alnText(17, weight: FontWeight.w600),
                    ),
                    const SizedBox(height: 20),
                    if (itens.isEmpty)
                      Text(
                        'Sua agenda ainda está livre. Abra o planejamento para organizar os próximos passos.',
                        style: alnText(13, color: kAlnTextSec),
                      )
                    else if (pendentes.isEmpty)
                      Text(
                        'Tudo concluído por aqui. Boa semana!',
                        style: alnText(13, color: const Color(0xFF34D399)),
                      )
                    else
                      for (final entrada in pendentes)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.radio_button_unchecked,
                                size: 17,
                                color: kAlnPrimary,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  entrada.item.titulo,
                                  style: alnText(13),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                '${_data(entrada.dia)}${entrada.item.horario == null ? '' : ' · ${entrada.item.horario}'}',
                                style: alnText(11, color: kAlnTextSec),
                              ),
                            ],
                          ),
                        ),
                    const SizedBox(height: 18),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: itens.isEmpty ? 0 : feitos / itens.length,
                        minHeight: 5,
                        color: const Color(0xFF34D399),
                        backgroundColor: Colors.white.withValues(alpha: .08),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '$feitos de ${itens.length} itens da agenda concluídos',
                      style: alnText(11, color: kAlnTextSec),
                    ),
                  ],
                );
              },
            ),
      ],
    ),
  );

  String _data(String iso) {
    final data = DateTime.tryParse(iso);
    return data == null
        ? iso
        : '${data.day.toString().padLeft(2, '0')}/${data.month.toString().padLeft(2, '0')}';
  }
}
