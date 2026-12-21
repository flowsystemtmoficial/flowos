import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/dias.dart';
import '../alinhamento_theme.dart';
import '../piramide_screen.dart' show corScore;

// Dias ☀️ — visual "épico" da lista de dias (irmão da lista de Semanas):
// herói do dia com anel de score animado, faixa da semana, sequência de dias e cards com status.

const _azul = Color(0xFF60A5FA);
const _ciano = Color(0xFF22D3EE);
const _agua = Color(0xFF38BDF8);
const _verde = Color(0xFF10B981);

String diaApi(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String _ddmm(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
String _hm(int min) => '${min ~/ 60}h${(min % 60).toString().padLeft(2, '0')}';
String _num(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
String _coracoes(int? vida) {
  if (vida == null) return '🤍🤍🤍🤍🤍';
  final cheios = (vida / 20).round().clamp(0, 5);
  return '${'❤️' * cheios}${'🤍' * (5 - cheios)}';
}

bool _mesmoDia(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Patente do dia a partir do score (0–100).
({String titulo, String emoji}) patenteDoDia(int? score) {
  if (score == null) return (titulo: 'SEM REGISTRO', emoji: '🌫️');
  if (score >= 90) return (titulo: 'LENDÁRIO', emoji: '👑');
  if (score >= 80) return (titulo: 'ÉPICO', emoji: '🔥');
  if (score >= 60) return (titulo: 'FORTE', emoji: '⚔️');
  if (score >= 40) return (titulo: 'EM CONSTRUÇÃO', emoji: '🧱');
  return (titulo: 'RECOMECE', emoji: '🌱');
}

/// Dias consecutivos registrados, contando do dia mais recente para trás (hoje sem registro não quebra a sequência).
int sequenciaDeDias(List<DiaCiclo> dias, DateTime hoje) {
  final reg = {for (final d in dias.where((x) => x.registrado)) diaApi(d.dia)};
  var cursor = DateTime(hoje.year, hoje.month, hoje.day);
  if (!reg.contains(diaApi(cursor))) {
    cursor = cursor.subtract(const Duration(days: 1));
  }
  var n = 0;
  while (reg.contains(diaApi(cursor))) {
    n++;
    cursor = cursor.subtract(const Duration(days: 1));
  }
  return n;
}

// ── Anel de score ──

class _AnelPainter extends CustomPainter {
  final double progresso; // 0..1
  final Color cor;
  _AnelPainter(this.progresso, this.cor);

  @override
  void paint(Canvas canvas, Size size) {
    const traco = 12.0;
    final rect = Offset.zero & size;
    final centro = rect.center;
    final raio = (size.shortestSide - traco) / 2;
    final fundo = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = traco
      ..color = Colors.white.withValues(alpha: 0.07);
    canvas.drawCircle(centro, raio, fundo);
    if (progresso <= 0) return;
    final arco = Rect.fromCircle(center: centro, radius: raio);
    final brilho = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = traco + 6
      ..strokeCap = StrokeCap.round
      ..color = cor.withValues(alpha: 0.22)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = traco
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: 3 * math.pi / 2,
        colors: [cor.withValues(alpha: 0.55), cor],
        transform: const GradientRotation(0),
      ).createShader(arco);
    final varredura = 2 * math.pi * progresso.clamp(0.0, 1.0);
    canvas.drawArc(arco, -math.pi / 2, varredura, false, brilho);
    canvas.drawArc(arco, -math.pi / 2, varredura, false, p);
  }

  @override
  bool shouldRepaint(_AnelPainter old) =>
      old.progresso != progresso || old.cor != cor;
}

class AnelScore extends StatelessWidget {
  final int? score;
  final String rotulo;
  final double tamanho = 138;
  const AnelScore({super.key, required this.score, this.rotulo = 'SCORE DO DIA'});

  @override
  Widget build(BuildContext context) {
    final cor = corScore(score);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: (score ?? 0) / 100),
      duration: const Duration(milliseconds: 1100),
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => SizedBox(
        width: tamanho,
        height: tamanho,
        child: CustomPaint(
          painter: _AnelPainter(v, cor),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  score == null ? '—' : '${(v * 100).round()}',
                  style: alnText(38, weight: FontWeight.w900, color: cor),
                ),
                Text(
                  rotulo,
                  style: alnText(
                    9.5,
                    weight: FontWeight.w800,
                    color: kAlnTextSec,
                    spacing: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BarraMeta extends StatelessWidget {
  final String rotulo;
  final String valor;
  final double fracao;
  final Color cor;
  const _BarraMeta({
    required this.rotulo,
    required this.valor,
    required this.fracao,
    required this.cor,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                rotulo,
                style: alnText(
                  11.5,
                  color: kAlnTextSec,
                  weight: FontWeight.w600,
                ),
              ),
            ),
            Text(valor, style: alnText(11.5, weight: FontWeight.w800)),
          ],
        ),
        const SizedBox(height: 4),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: fracao.clamp(0.0, 1.0)),
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeOutCubic,
          builder: (_, v, _) => ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: v,
              minHeight: 6,
              backgroundColor: Colors.white.withValues(alpha: 0.07),
              valueColor: AlwaysStoppedAnimation(fracao >= 1 ? _verde : cor),
            ),
          ),
        ),
      ],
    ),
  );
}

// ── Herói do dia ──

class DiasHeroHoje extends StatelessWidget {
  final DiaCiclo? hoje;
  final MetasDia metas;
  final int? sequencia;
  final int? registradosCiclo;
  final int? totalCiclo;
  final VoidCallback? onAbrir;
  final VoidCallback onCheckin;
  const DiasHeroHoje({
    super.key,
    required this.hoje,
    required this.metas,
    this.sequencia,
    this.registradosCiclo,
    this.totalCiclo,
    this.onAbrir,
    required this.onCheckin,
  });

  @override
  Widget build(BuildContext context) {
    final h = hoje;
    final score = h?.scoreDia;
    final cor = corScore(score);
    final patente = patenteDoDia(score);
    final agora = DateTime.now();
    final data = h?.dia ?? agora;
    final ehHoje = _mesmoDia(data, agora);

    final anel = AnelScore(score: score);
    final barras = Column(
      children: [
        _BarraMeta(
          rotulo: '⚡ Ação',
          valor: '${h?.scoreAcao ?? 0}%',
          fracao: (h?.scoreAcao ?? 0) / 100,
          cor: const Color(0xFFA78BFA),
        ),
        _BarraMeta(
          rotulo: '🌙 Sono',
          valor: h?.horasSono == null
              ? '— / ${_num(metas.metaSonoH)}h'
              : '${_num(h!.horasSono!)}h / ${_num(metas.metaSonoH)}h',
          fracao: metas.metaSonoH > 0
              ? (h?.horasSono ?? 0) / metas.metaSonoH
              : 0,
          cor: _azul,
        ),
        _BarraMeta(
          rotulo: '💧 Água',
          valor: '${_num(h?.litros ?? 0)}L / ${_num(metas.metaAguaL)}L',
          fracao: metas.metaAguaL > 0 ? (h?.litros ?? 0) / metas.metaAguaL : 0,
          cor: _agua,
        ),
        _BarraMeta(
          rotulo: '⏱ Tempo produtivo',
          valor:
              '${_hm(h?.tempoProdutivo ?? 0)} / ${_hm(metas.metaProdutivoMin)}',
          fracao: metas.metaProdutivoMin > 0
              ? (h?.tempoProdutivo ?? 0) / metas.metaProdutivoMin
              : 0,
          cor: const Color(0xFFF59E0B),
        ),
      ],
    );

    final cabecalho = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (ehHoje) ...[
              AlnPill(label: 'hoje', color: _ciano),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                '${patente.emoji} ${patente.titulo}',
                style: alnText(
                  12,
                  weight: FontWeight.w900,
                  color: cor,
                  spacing: 1.4,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          '${h?.diaSemana ?? ''} · ${_ddmm(data)}',
          style: alnText(22, weight: FontWeight.w900),
        ),
        const SizedBox(height: 2),
        Text(
          h?.cicloTitulo != null
              ? '🗓️ ${h!.cicloTitulo}${h.semana != null ? ' · Semana ${h.semana}/12' : ''}'
              : 'Sem ciclo ativo',
          style: alnText(12, color: kAlnTextSec),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            if (sequencia != null)
              _chipHero(
                '🔥 $sequencia ${sequencia == 1 ? 'dia' : 'dias'} seguidos',
                const Color(0xFFF59E0B),
              ),
            if (registradosCiclo != null)
              _chipHero('📅 $registradosCiclo/$totalCiclo no ciclo', _azul),
            _chipHero(
              '${_coracoes(h?.vidaAvatar)}  ${h?.vidaAvatar == null ? '' : '${h!.vidaAvatar}/100'}',
              const Color(0xFFF87171),
            ),
          ],
        ),
      ],
    );

    final acoes = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (onAbrir != null)
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: _azul,
              foregroundColor: Colors.black,
            ),
            onPressed: onAbrir,
            icon: Icon(
              h?.registrado == true
                  ? Icons.edit_calendar_rounded
                  : Icons.rocket_launch_rounded,
              size: 18,
            ),
            label: Text(
              h?.registrado == true ? 'Abrir o dia' : 'Registrar hoje',
            ),
          ),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.amberAccent,
            side: BorderSide(color: Colors.amberAccent.withValues(alpha: 0.5)),
          ),
          onPressed: onCheckin,
          icon: const Icon(Icons.wb_sunny_rounded, size: 18),
          label: const Text('Check-in matinal'),
        ),
      ],
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            cor.withValues(alpha: 0.20),
            const Color(0xFF131A22),
            kAlnSurface,
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cor.withValues(alpha: 0.55), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: cor.withValues(alpha: 0.14),
            blurRadius: 28,
            spreadRadius: 1,
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          if (c.maxWidth >= 720) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                anel,
                const SizedBox(width: 22),
                Expanded(
                  flex: 5,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [cabecalho, const SizedBox(height: 14), acoes],
                  ),
                ),
                const SizedBox(width: 22),
                Expanded(flex: 4, child: barras),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  anel,
                  const SizedBox(width: 16),
                  Expanded(child: cabecalho),
                ],
              ),
              const SizedBox(height: 14),
              barras,
              const SizedBox(height: 10),
              acoes,
            ],
          );
        },
      ),
    );
  }

  Widget _chipHero(String t, Color cor) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: cor.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: cor.withValues(alpha: 0.4)),
    ),
    child: Text(t.trim(), style: alnText(11.5, weight: FontWeight.w800)),
  );
}

// ── Faixa dos últimos 7 dias ──

class DiasFaixaSemana extends StatelessWidget {
  final List<DiaCiclo> diasDesc; // mais recente primeiro
  final void Function(DiaCiclo) onTap;
  const DiasFaixaSemana({
    super.key,
    required this.diasDesc,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ultimos = diasDesc.take(7).toList().reversed.toList();
    if (ultimos.isEmpty) return const SizedBox.shrink();
    final hoje = DateTime.now();
    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '⚡ Pulso dos últimos 7 dias',
            style: alnText(12.5, weight: FontWeight.w800, color: kAlnTextSec),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 92,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final d in ultimos)
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => onTap(d),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                              d.scoreDia?.toString() ?? '·',
                              style: alnText(
                                10.5,
                                weight: FontWeight.w800,
                                color: corScore(d.scoreDia),
                              ),
                            ),
                            const SizedBox(height: 3),
                            TweenAnimationBuilder<double>(
                              tween: Tween(
                                begin: 0,
                                end: ((d.scoreDia ?? 0) / 100).clamp(0.06, 1.0),
                              ),
                              duration: const Duration(milliseconds: 800),
                              curve: Curves.easeOutBack,
                              builder: (_, v, _) => Container(
                                height: 44 * v,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(6),
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: d.scoreDia == null
                                        ? [Colors.white12, Colors.white10]
                                        : [
                                            corScore(d.scoreDia),
                                            corScore(
                                              d.scoreDia,
                                            ).withValues(alpha: 0.35),
                                          ],
                                  ),
                                  border: _mesmoDia(d.dia, hoje)
                                      ? Border.all(color: _ciano, width: 1.5)
                                      : null,
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              d.diaSemana.length > 3
                                  ? d.diaSemana.substring(0, 3)
                                  : d.diaSemana,
                              style: alnText(
                                10,
                                color: _mesmoDia(d.dia, hoje)
                                    ? _ciano
                                    : kAlnTextSec,
                                weight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              _ddmm(d.dia),
                              style: alnText(9.5, color: kAlnTextSec),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Cabeçalho de semana ──

class DiasCabecalhoSemana extends StatelessWidget {
  final String texto;
  const DiasCabecalhoSemana({super.key, required this.texto});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 10),
    child: Row(
      children: [
        Container(width: 22, height: 2, color: _azul),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            texto,
            style: alnText(
              12,
              weight: FontWeight.w900,
              color: _azul,
              spacing: 0.8,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(child: Container(height: 1, color: kAlnBorder)),
      ],
    ),
  );
}

// ── Card de dia ──

class DiaCardEpico extends StatelessWidget {
  final DiaCiclo d;
  final VoidCallback onTap;
  const DiaCardEpico({super.key, required this.d, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final ehHoje = _mesmoDia(d.dia, DateTime.now());
    final cor = corScore(d.scoreDia);
    final patente = patenteDoDia(d.scoreDia);
    final humor = d.intDe('comoMeSinto');
    final kcal = d.intDe('totalKcal');
    final foco = d.textoDe('focoSemana') ?? d.focoSemanaSugerido;
    final bordaCor = ehHoje
        ? _ciano
        : (d.registrado ? cor.withValues(alpha: 0.35) : kAlnBorder);

    final chips = <Widget>[
      if (d.habitosProgramados > 0)
        _chip(
          d.statusDisciplinaHabitos,
          '${d.habitosFeitos}/${d.habitosProgramados} hábitos',
        )
      else
        _chip('⚪', 'Nenhum hábito programado'),
      _chip(
        d.statusSono,
        d.horasSono != null ? '💤 ${_num(d.horasSono!)}h' : '💤 Sem registro',
      ),
      _chip(
        d.statusAgua,
        '💧 ${d.litros != null ? '${_num(d.litros!)}L' : 'Sem registro'}',
      ),
      _chip(d.statusKcal, '🔥 ${kcal ?? '—'} kcal'),
      _chip(d.statusSaude, '❤️ Saúde'),
      _chip(d.statusTempoProdutivo, '⏱ ${_hm(d.tempoProdutivo)}'),
      Text(
        '⚡ ${d.scoreAcao}%',
        style: alnText(12, color: kAlnTextSec, weight: FontWeight.w700),
      ),
      if (d.tarefasFeitas + d.vitaisFeitas > 0)
        Text(
          '✅ ${d.tarefasFeitas} tarefas · ⚔ ${d.vitaisFeitas} vitais',
          style: alnText(12, color: kAlnTextSec),
        ),
      if (d.meditar)
        Text(
          '🧘 meditou',
          style: alnText(
            12,
            color: const Color(0xFF34D399),
            weight: FontWeight.w700,
          ),
        ),
      if (d.mausHabitosDia.isNotEmpty)
        Text(
          '⛓️ ${d.mausHabitosDia.where((m) => m.resistido).length}/${d.mausHabitosDia.length} dias limpos',
          style: alnText(
            12,
            color: const Color(0xFF34D399),
            weight: FontWeight.w700,
          ),
        ),
    ];

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: kAlnSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: bordaCor, width: ehHoje ? 1.4 : 1),
            boxShadow: ehHoje
                ? [
                    BoxShadow(
                      color: _ciano.withValues(alpha: 0.10),
                      blurRadius: 18,
                    ),
                  ]
                : null,
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: 4, color: d.registrado ? cor : kAlnBorder),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                '${d.diaSemana} · ${_ddmm(d.dia)}',
                                style: alnText(15, weight: FontWeight.w800),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (humor != null &&
                                humor >= 1 &&
                                humor <= kComoMeSinto.length) ...[
                              const SizedBox(width: 8),
                              Text(
                                kComoMeSinto[humor - 1].$2,
                                style: const TextStyle(fontSize: 16),
                              ),
                            ],
                            const Spacer(),
                            if (ehHoje) ...[
                              AlnPill(label: 'hoje', color: _ciano),
                              const SizedBox(width: 8),
                            ],
                            if (d.registrado && d.scoreDia != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: cor.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: cor.withValues(alpha: 0.5),
                                  ),
                                ),
                                child: Text(
                                  '${patente.emoji} ${d.scoreDia}',
                                  style: alnText(
                                    14,
                                    weight: FontWeight.w900,
                                    color: cor,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        Text(
                          [
                            if (d.semana != null) 'Semana ${d.semana}',
                            if (d.cicloTitulo != null) d.cicloTitulo!,
                            if (d.registrado) patente.titulo.toLowerCase(),
                          ].join(' · '),
                          style: alnText(11.5, color: kAlnTextSec),
                        ),
                        if (foco != null && foco.trim().isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            '👁 $foco',
                            style: alnText(13, weight: FontWeight.w600),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                        const SizedBox(height: 8),
                        if (d.registrado)
                          Wrap(
                            spacing: 12,
                            runSpacing: 5,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: chips,
                          )
                        else
                          Text(
                            ehHoje
                                ? '🚀 Dia em aberto — toque para começar'
                                : '⚪ Sem registro — toque para registrar',
                            style: alnText(12.5, color: kAlnTextSec),
                          ),
                        if (d.registrado) ...[
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: ((d.scoreDia ?? 0) / 100).clamp(0.0, 1.0),
                              minHeight: 4,
                              backgroundColor: Colors.white.withValues(
                                alpha: 0.06,
                              ),
                              valueColor: AlwaysStoppedAnimation(cor),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _chip(String status, String texto) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(status, style: const TextStyle(fontSize: 11)),
      const SizedBox(width: 4),
      Text(texto, style: alnText(12)),
    ],
  );
}
