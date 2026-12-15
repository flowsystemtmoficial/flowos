import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/semana.dart' show ItemGrade;
import 'alinhamento_theme.dart';
import 'inicio_widgets.dart';

/// "Campo de batalha da semana": foco, mapa de calor por dia e pendências.
class InicioSemana extends ConsumerWidget {
  const InicioSemana({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => InicioGlass(
    glow: kInicioVerde,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InicioSecaoTitulo(
          eyebrow: 'ESTA SEMANA',
          titulo: 'Campo de batalha',
          trailing: TextButton.icon(
            onPressed: () async {
              await context.push('/alinhamento/semana');
              ref.invalidate(planejamentoSemanalProvider);
            },
            icon: const Icon(Icons.arrow_forward_rounded, size: 15),
            label: const Text('Planejar'),
          ),
        ),
        const SizedBox(height: 18),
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
                    onPressed: () => ref.invalidate(planejamentoSemanalProvider('')),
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
                final pendentes = itens.where((e) => !e.item.feito).take(4).toList();
                final foco = semana.resultadoCentral?.isNotEmpty == true
                    ? semana.resultadoCentral!
                    : semana.central?.titulo ??
                          'Defina o resultado que quer construir nesta semana.';
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_data(semana.inicio)} — ${_data(semana.fim)}',
                      style: alnText(11, color: kAlnTextSec, spacing: 1),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        color: kAlnGold.withValues(alpha: .07),
                        border: Border.all(color: kAlnGold.withValues(alpha: .25)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.gps_fixed_rounded, size: 13, color: kAlnGold),
                              const SizedBox(width: 6),
                              Text(
                                'FOCO DA SEMANA',
                                style: alnText(9, weight: FontWeight.w800, color: kAlnGold, spacing: 1.6),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(foco, style: alnText(15, weight: FontWeight.w700).copyWith(height: 1.35)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    _Dias(grade: semana.grade),
                    const SizedBox(height: 20),
                    if (itens.isEmpty)
                      Text(
                        'Sua agenda está livre. Abra o planejamento e organize os próximos passos.',
                        style: alnText(13, color: kAlnTextSec),
                      )
                    else if (pendentes.isEmpty)
                      Text(
                        'Tudo concluído por aqui. Boa semana!',
                        style: alnText(13, color: kInicioVerde),
                      )
                    else
                      for (final e in pendentes)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Row(
                            children: [
                              const Icon(Icons.radio_button_unchecked, size: 16, color: kAlnPrimary),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  e.item.titulo,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: alnText(13),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                '${_data(e.dia)}${e.item.horario == null ? '' : ' · ${e.item.horario}'}',
                                style: alnText(11, color: kAlnTextSec),
                              ),
                            ],
                          ),
                        ),
                    const SizedBox(height: 16),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: itens.isEmpty ? 0 : feitos / itens.length),
                        duration: const Duration(milliseconds: 1200),
                        curve: Curves.easeOutCubic,
                        builder: (_, v, _) => LinearProgressIndicator(
                          value: v,
                          minHeight: 6,
                          color: kInicioVerde,
                          backgroundColor: Colors.white.withValues(alpha: .08),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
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
}

String _data(String iso) {
  final d = DateTime.tryParse(iso);
  return d == null
      ? iso
      : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
}

/// Sete colunas: carga de cada dia e quanto já foi cumprido.
class _Dias extends StatelessWidget {
  final List<({String dia, bool hoje, List<ItemGrade> itens})> grade;
  const _Dias({required this.grade});

  @override
  Widget build(BuildContext context) {
    final maximo = grade.fold<int>(1, (m, d) => d.itens.length > m ? d.itens.length : m);
    return SizedBox(
      height: 92,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final dia in grade)
            Expanded(
              child: Builder(
                builder: (context) {
                  final data = DateTime.tryParse(dia.dia);
                  final ehHoje = dia.hoje;
                  final total = dia.itens.length;
                  final feitos = dia.itens.where((i) => i.feito).length;
                  final altura = total == 0 ? 6.0 : 14 + 48 * total / maximo;
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text('$total', style: alnText(10, color: kAlnTextSec)),
                        const SizedBox(height: 4),
                        Container(
                          height: altura,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            color: Colors.white.withValues(alpha: .06),
                            border: Border.all(
                              color: ehHoje
                                  ? kInicioLilas
                                  : Colors.white.withValues(alpha: .08),
                            ),
                          ),
                          alignment: Alignment.bottomCenter,
                          child: FractionallySizedBox(
                            heightFactor: total == 0 ? 0 : feitos / total,
                            widthFactor: 1,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(7),
                                gradient: const LinearGradient(
                                  begin: Alignment.bottomCenter,
                                  end: Alignment.topCenter,
                                  colors: [Color(0xFF059669), kInicioVerde],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          data == null ? '' : 'DSTQQSS'[data.weekday % 7],
                          style: alnText(
                            10,
                            weight: ehHoje ? FontWeight.w800 : FontWeight.w500,
                            color: ehHoje ? kInicioLilas : kAlnTextSec,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _Pilar {
  final IconData icone;
  final String nome, rota;
  final Color cor;
  const _Pilar(this.icone, this.nome, this.rota, this.cor);
}

const _pilares = [
  _Pilar(Icons.wb_twilight_rounded, 'Check-in', '/alinhamento/checkin', Color(0xFFFBBF24)),
  _Pilar(Icons.explore_rounded, 'Alinhamento', '/alinhamento/mapa', Color(0xFF8B5CF6)),
  _Pilar(Icons.bolt_rounded, 'Ação', '/alinhamento/acao', Color(0xFFF87171)),
  _Pilar(Icons.edit_calendar_rounded, 'Planner', '/alinhamento/planner', Color(0xFF22D3EE)),
  _Pilar(Icons.payments_rounded, 'Financeiro', '/alinhamento/planner-financeiro', Color(0xFF34D399)),
  _Pilar(Icons.hourglass_top_rounded, 'Revisão', '/alinhamento/revisao', Color(0xFFFB923C)),
];

/// Atalhos para os pilares do método.
class InicioPilares extends StatelessWidget {
  const InicioPilares({super.key});

  @override
  Widget build(BuildContext context) => InicioGlass(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const InicioSecaoTitulo(eyebrow: 'ATALHOS', titulo: 'Seus pilares'),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, c) {
            final cols = c.maxWidth >= 520 ? 3 : 2;
            final w = (c.maxWidth - 12 * (cols - 1)) / cols;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final p in _pilares)
                  SizedBox(width: w, child: _PilarTile(pilar: p)),
              ],
            );
          },
        ),
      ],
    ),
  );
}

class _PilarTile extends StatefulWidget {
  final _Pilar pilar;
  const _PilarTile({required this.pilar});

  @override
  State<_PilarTile> createState() => _PilarTileState();
}

class _PilarTileState extends State<_PilarTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.pilar;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        transform: Matrix4.translationValues(0, _hover ? -3 : 0, 0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: p.cor.withValues(alpha: _hover ? .16 : .08),
          border: Border.all(color: p.cor.withValues(alpha: _hover ? .6 : .22)),
          boxShadow: _hover
              ? [BoxShadow(color: p.cor.withValues(alpha: .25), blurRadius: 18)]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => context.go(p.rota),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 14),
              child: Column(
                children: [
                  Icon(p.icone, color: p.cor, size: 26),
                  const SizedBox(height: 10),
                  Text(
                    p.nome,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: alnText(12, weight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
