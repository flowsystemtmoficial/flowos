import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'alinhamento_theme.dart';
import 'odisseia_trimestre_painter.dart';

const _meses = [
  'Janeiro',
  'Fevereiro',
  'Março',
  'Abril',
  'Maio',
  'Junho',
  'Julho',
  'Agosto',
  'Setembro',
  'Outubro',
  'Novembro',
  'Dezembro',
];
const _temas = [
  'Trabalho duro',
  'Proteção e Nutrição',
  'Garantia de suprimentos (Solidez)',
  'Bônus',
];
const _rosa = Color(0xFFE11D48);

class OdisseiaTrimestreMapa extends StatefulWidget {
  final int ano;
  final int trimestre;
  final String? tema;
  const OdisseiaTrimestreMapa({
    super.key,
    required this.ano,
    required this.trimestre,
    this.tema,
  });

  @override
  State<OdisseiaTrimestreMapa> createState() => _OdisseiaTrimestreMapaState();
}

class _OdisseiaTrimestreMapaState extends State<OdisseiaTrimestreMapa> {
  bool _estrategia = false;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: SizedBox(
      width: 900,
      height: 570,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: OdisseiaTrimestrePainter(estrategia: _estrategia),
            ),
          ),
          Positioned(
            left: 8,
            top: 238,
            width: 160,
            height: 70,
            child: Container(
              padding: const EdgeInsets.all(12),
              alignment: Alignment.centerLeft,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                '${widget.trimestre + 1}º Trimestre · ${widget.ano}\n${widget.tema ?? _temas[widget.trimestre]}',
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: alnText(13, weight: FontWeight.w800),
              ),
            ),
          ),
          _node(
            230,
            34,
            'Estratégia 🎯',
            () => setState(() => _estrategia = !_estrategia),
            badge: _estrategia ? '−' : '3',
          ),
          if (_estrategia)
            for (final (i, item) in [
              ('Objetivos 🎯', '/alinhamento/horizontes'),
              ('Metas 🎯', '/alinhamento/metas-planner'),
              ('Projetos Alvo 📝', '/alinhamento/projetos'),
            ].indexed)
              _node(430, 16 + i * 32, item.$1, () => context.push(item.$2)),
          _node(
            230,
            292,
            'Planejamento 📝',
            () => context.push('/alinhamento/trimestre'),
          ),
          for (var mes = 0; mes < 3; mes++) ...[
            _node(
              430,
              132 + mes * 160,
              _meses[widget.trimestre * 3 + mes],
              () => context.push('/alinhamento/meses'),
            ),
            for (var semana = 0; semana < (mes == 2 ? 5 : 4); semana++)
              _node(
                620,
                84 + mes * 160 + semana * 32,
                'Semana ${mes * 4 + semana + 1}:${semana == 3
                    ? ' Revisão Mensal'
                    : semana == 4
                    ? ' Realinhamento'
                    : ''}',
                () => context.push(
                  semana == 3
                      ? '/alinhamento/meses'
                      : semana == 4
                      ? '/alinhamento/trimestre/revisao'
                      : '/alinhamento/semanas',
                ),
              ),
          ],
        ],
      ),
    ),
  );

  Widget _node(
    double x,
    num y,
    String texto,
    VoidCallback onTap, {
    String? badge,
  }) => Positioned(
    left: x,
    top: y.toDouble() - 18,
    width: x == 620 ? 270 : 190,
    height: 36,
    child: Align(
      alignment: Alignment.centerLeft,
      child: TextButton(
        style: TextButton.styleFrom(
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 6),
        ),
        onPressed: onTap,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(texto, style: alnText(12, weight: FontWeight.w700)),
            ),
            if (badge != null) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: _rosa,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(badge, style: alnText(10, weight: FontWeight.w800)),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
