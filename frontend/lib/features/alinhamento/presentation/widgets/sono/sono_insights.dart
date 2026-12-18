import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../data/sono_estrategico.dart';
import '../../alinhamento_theme.dart';
import 'sono_ui.dart';

/// Missão da noite: horário ideal de deitar calculado por ciclos de 90 min.
class SonoMissaoNoite extends StatelessWidget {
  final SonoEstrategico s;
  const SonoMissaoNoite({super.key, required this.s});

  @override
  Widget build(BuildContext context) {
    final ideal = s.deitarIdeal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(ideal ?? '--:--', style: alnText(46, weight: FontWeight.w900, spacing: -2, color: kSonoLua)),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  ideal == null
                      ? 'Registre a hora em que acorda para calcular seu horário ideal de deitar.'
                      : 'Deite às $ideal para acordar às ${s.horaAcordarMedia} com ${s.ciclosAlvo} ciclos completos.',
                  style: alnText(12.5, color: kAlnTextSec),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final t in const [
          '☕ Sem cafeína nas 8h antes de deitar.',
          '📵 Telas apagadas 30 min antes — luz azul atrasa a melatonina.',
          '🌡️ Quarto escuro, silencioso e fresco (18–21 °C).',
          '☀️ Luz natural nos primeiros 30 min depois de acordar.',
        ])
          Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(t, style: alnText(12))),
      ],
    );
  }
}

/// Sono × performance: compara noites na meta com as demais (score, produtividade, treino).
class SonoCorrelacao extends StatelessWidget {
  final GrupoSono bom;
  final GrupoSono ruim;
  final List<String> insights;
  const SonoCorrelacao({super.key, required this.bom, required this.ruim, required this.insights});

  @override
  Widget build(BuildContext context) {
    if (bom.n < 2 || ruim.n < 2) {
      return Text(
        'Precisa de pelo menos 2 noites na meta e 2 fora dela para comparar (hoje: ${bom.n} e ${ruim.n}).',
        style: alnText(12.5, color: kAlnTextSec),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const SonoLegenda(cor: kSonoVerde, texto: 'noites na meta'),
            const SizedBox(width: 14),
            const SonoLegenda(cor: kSonoLaranja, texto: 'demais noites'),
          ],
        ),
        const SizedBox(height: 10),
        _Par('🏆 Score do dia', bom.scoreDia, ruim.scoreDia, 100, (v) => '$v'),
        _Par('⏱️ Tempo produtivo', bom.produtivoMin, ruim.produtivoMin, 600, (v) => '${v ~/ 60}h${(v % 60).toString().padLeft(2, '0')}'),
        _Par('💪 Dias com treino', bom.pctTreino, ruim.pctTreino, 100, (v) => '$v%'),
        if (insights.isNotEmpty) ...[
          const SizedBox(height: 8),
          for (final i in insights)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(i, style: alnText(12.5, weight: FontWeight.w700, color: kSonoLua)),
            ),
        ],
      ],
    );
  }
}

class _Par extends StatelessWidget {
  final String rotulo;
  final int? a, b;
  final int max;
  final String Function(int) fmt;
  const _Par(this.rotulo, this.a, this.b, this.max, this.fmt);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(rotulo, style: alnText(11.5, color: kAlnTextSec)),
        const SizedBox(height: 4),
        _barra(a, kSonoVerde),
        const SizedBox(height: 3),
        _barra(b, kSonoLaranja),
      ],
    ),
  );

  Widget _barra(int? v, Color cor) => Row(
    children: [
      Expanded(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: Stack(
            children: [
              Container(height: 10, color: const Color(0x22FFFFFF)),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: ((v ?? 0) / max).clamp(0.0, 1.0)),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (_, f, __) => FractionallySizedBox(
                  widthFactor: f,
                  child: Container(height: 10, color: cor),
                ),
              ),
            ],
          ),
        ),
      ),
      SizedBox(
        width: 52,
        child: Text(v == null ? '—' : fmt(v), textAlign: TextAlign.right, style: alnText(11.5, weight: FontWeight.w800)),
      ),
    ],
  );
}

/// Linha do histórico de noites; toque abre o dia.
class SonoLinhaNoite extends StatelessWidget {
  final NoiteEstrategica n;
  final double meta;
  const SonoLinhaNoite({super.key, required this.n, required this.meta});

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: n.dia == null ? null : () => context.push('/alinhamento/dias/${sonoApi(n.dia!)}'),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 4,
            height: 30,
            margin: const EdgeInsets.only(right: 10),
            decoration: BoxDecoration(color: corNoite(n.horas, meta), borderRadius: BorderRadius.circular(2)),
          ),
          SizedBox(
            width: 82,
            child: Text(
              '${n.diaSemana.length < 3 ? n.diaSemana : n.diaSemana.substring(0, 3)} ${sonoDdmm(n.dia)}',
              style: alnText(12.5),
            ),
          ),
          SizedBox(width: 56, child: Text(sonoHm(n.horas), style: alnText(12.5, weight: FontWeight.w800))),
          Expanded(
            child: Text(
              '${n.status}${n.dormi != null ? ' · ${n.dormi}→${n.acordei ?? '?'}' : ''}'
              '${n.observacoes != null ? '\n📝 ${n.observacoes}' : ''}',
              style: alnText(11.5, color: kAlnTextSec),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Diário de sonhos em linha do tempo.
class SonoSonhos extends StatelessWidget {
  final List<({DateTime? dia, String sonho, String? observacoes})> sonhos;
  const SonoSonhos({super.key, required this.sonhos});

  @override
  Widget build(BuildContext context) {
    if (sonhos.isEmpty) {
      return Text('Nenhum sonho anotado. Registre ao acordar, enquanto a memória é fresca.', style: alnText(12.5, color: kAlnTextSec));
    }
    return Column(
      children: [
        for (final s in sonhos.take(8))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  children: [
                    Container(width: 9, height: 9, decoration: const BoxDecoration(color: kSonoVioleta, shape: BoxShape.circle)),
                    Container(width: 1.5, height: 34, color: kSonoBorda),
                  ],
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(sonoDdmm(s.dia), style: alnText(10.5, weight: FontWeight.w800, color: kSonoVioleta)),
                      Text(s.sonho, style: alnText(12.5), maxLines: 3, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
