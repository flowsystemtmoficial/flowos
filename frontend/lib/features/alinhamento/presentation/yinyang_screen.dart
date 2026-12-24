import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/yinyang.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'piramide_screen.dart' show corScore;
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _branco = Color(0xFFF3F4F6);
const _preto = Color(0xFF111827);

/// Símbolo ☯️: o lado claro (Yin) e o escuro (Yang), com as sementes; a borda acende com as notas.
class YinYangSimbolo extends StatelessWidget {
  final int yin;
  final int yang;
  final double tamanho;
  const YinYangSimbolo({super.key, required this.yin, required this.yang, this.tamanho = 120});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: tamanho,
    height: tamanho,
    child: CustomPaint(painter: _YinYangPainter(yin, yang)),
  );
}

class _YinYangPainter extends CustomPainter {
  final int yin;
  final int yang;
  _YinYangPainter(this.yin, this.yang);

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final c = Offset(r, r);
    final rect = Rect.fromCircle(center: c, radius: r - 4);
    final rr = r - 4;
    // Metade escura (direita) e clara (esquerda).
    canvas.drawArc(rect, -math.pi / 2, math.pi, true, Paint()..color = _preto);
    canvas.drawArc(rect, math.pi / 2, math.pi, true, Paint()..color = _branco);
    // Cabeças: círculo claro em cima, escuro embaixo.
    canvas.drawCircle(c.translate(0, -rr / 2), rr / 2, Paint()..color = _branco);
    canvas.drawCircle(c.translate(0, rr / 2), rr / 2, Paint()..color = _preto);
    // Sementes: um contém o outro.
    canvas.drawCircle(c.translate(0, -rr / 2), rr / 7, Paint()..color = _preto);
    canvas.drawCircle(c.translate(0, rr / 2), rr / 7, Paint()..color = _branco);
    // Arcos de progresso: Yin (esquerda) e Yang (direita).
    final arco = Rect.fromCircle(center: c, radius: r - 2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(c, r - 2, p..color = kAlnBorder);
    canvas.drawArc(arco, math.pi / 2, math.pi * (yin.clamp(0, 100) / 100), false, p..color = corScore(yin));
    canvas.drawArc(arco, -math.pi / 2, math.pi * (yang.clamp(0, 100) / 100), false, p..color = corScore(yang));
  }

  @override
  bool shouldRepaint(covariant _YinYangPainter old) => old.yin != yin || old.yang != yang;
}

/// Card do equilíbrio Yin × Yang (Planejar e Triforce).
class YinYangCard extends ConsumerWidget {
  const YinYangCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final y = ref.watch(yinYangProvider).value;
    if (y == null) return const SizedBox.shrink();
    return Material(
      color: kAlnSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: kAlnBorder),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.push('/alinhamento/yinyang'),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              YinYangSimbolo(yin: y.yin, yang: y.yang, tamanho: 84),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'YIN YANG DA VIDA SIGNIFICATIVA',
                      style: alnText(10.5, weight: FontWeight.w900, color: kAlnTextSec, spacing: 1.1),
                    ),
                    const SizedBox(height: 4),
                    Text(y.equilibrioTitulo, style: alnText(15, weight: FontWeight.w900)),
                    const SizedBox(height: 4),
                    Text(
                      '⚪ Preserve os princípios ${y.yin}% · ⚫ Estimule o progresso ${y.yang}%',
                      style: alnText(12, weight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      y.equilibrioTexto,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: alnText(11.5, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Card da Qualidade dos Processos (Executar), com o ponto mais fraco em destaque.
class ProcessosCard extends ConsumerWidget {
  const ProcessosCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(yinYangProvider).value?.processos;
    if (p == null) return const SizedBox.shrink();
    final cor = corScore(p.score);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cor.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '⚙️ QUALIDADE DOS PROCESSOS',
                  style: alnText(11, weight: FontWeight.w900, color: cor, spacing: 1.2),
                ),
              ),
              Text(
                '${p.score}%',
                style: alnText(20, weight: FontWeight.w900, color: cor),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final c in p.componentes)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text('${c.emoji} ${c.titulo}', style: alnText(12.5, weight: FontWeight.w700)),
                      ),
                      Text('${c.pontos}/${c.max}', style: alnText(11.5, color: kAlnTextSec)),
                    ],
                  ),
                  const SizedBox(height: 3),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: c.max == 0 ? 0 : c.pontos / c.max,
                      minHeight: 5,
                      backgroundColor: kAlnBorder,
                      valueColor: AlwaysStoppedAnimation(corScore(c.pct)),
                    ),
                  ),
                  Text(c.detalhe, style: alnText(11, color: kAlnTextSec)),
                ],
              ),
            ),
          if (p.pontoFraco != null) ...[
            const SizedBox(height: 4),
            Text(
              '👉 Ponto mais fraco: ${p.pontoFraco!.emoji} ${p.pontoFraco!.titulo}. ${p.pontoFraco!.dica}',
              style: alnText(12.5, weight: FontWeight.w700, color: const Color(0xFFE8913A)),
            ),
          ],
        ],
      ),
    );
  }
}

/// Tela completa: Yin (princípios), Yang (progresso), sementes, alertas e qualidade dos processos.
class YinYangScreen extends ConsumerWidget {
  const YinYangScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('☯️ Yin Yang da Vida Significativa', style: alnText(17, weight: FontWeight.w800)),
      ),
      body: ref
          .watch(yinYangProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
            error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(yinYangProvider)),
            data: (y) => RefreshIndicator(
              color: kAlnPrimary,
              onRefresh: () async => ref.invalidate(yinYangProvider),
              child: ListView(
                padding: const EdgeInsets.only(bottom: 60),
                children: [
                  AlnCentro(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: YinYangSimbolo(yin: y.yin, yang: y.yang, tamanho: 180),
                        ),
                        const SizedBox(height: 12),
                        Center(
                          child: Text(y.equilibrioTitulo, style: alnText(22, weight: FontWeight.w900)),
                        ),
                        const SizedBox(height: 4),
                        Center(
                          child: Text(
                            y.equilibrioTexto,
                            textAlign: TextAlign.center,
                            style: alnText(13, color: kAlnTextSec),
                          ),
                        ),
                        const SizedBox(height: 18),
                        LayoutBuilder(
                          builder: (context, c) {
                            final lado = c.maxWidth >= 640;
                            final yin = _Lado(
                              titulo: '⚪ Preserve os Princípios Guia ✨',
                              subtitulo:
                                  'Valores, traços de caráter, motivações, propósito, visão infinita, grandes sonhos',
                              score: y.yin,
                              itens: y.yinItens,
                              claro: true,
                            );
                            final yang = _Lado(
                              titulo: '⚫ Estimule o Progresso 📈',
                              subtitulo: 'Metas audaciosas, rotina & skills, planos de ação, qualidade dos processos',
                              score: y.yang,
                              itens: y.yangItens,
                              claro: false,
                            );
                            return lado
                                ? Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Expanded(child: yin),
                                      const SizedBox(width: 12),
                                      Expanded(child: yang),
                                    ],
                                  )
                                : Column(children: [yin, const SizedBox(height: 12), yang]);
                          },
                        ),
                        const SizedBox(height: 18),
                        const AlnSecaoTitulo(titulo: 'Sementes', emoji: '⚫⚪', cor: kAlnTextSec, fontSize: 17),
                        const SizedBox(height: 6),
                        Text(
                          'Um lado contém o outro: o progresso precisa de raiz e os princípios precisam virar ação.',
                          style: alnText(12.5, color: kAlnTextSec),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '⚪ no ⚫ — Metas e projetos ligados a algum valor: ${y.progressoComRaiz == null ? '—' : '${y.progressoComRaiz}%'}',
                          style: alnText(13.5, weight: FontWeight.w700),
                        ),
                        Text(
                          '⚫ no ⚪ — Valores vividos nos últimos 28 dias: ${y.valoresVividos == null ? '—' : '${y.valoresVividos}%'}',
                          style: alnText(13.5, weight: FontWeight.w700),
                        ),
                        if (y.metasAudaciosas.isNotEmpty) ...[
                          const SizedBox(height: 18),
                          const AlnSecaoTitulo(
                            titulo: 'Metas audaciosas',
                            emoji: '🚀',
                            cor: Color(0xFFF472B6),
                            fontSize: 17,
                          ),
                          const SizedBox(height: 6),
                          for (final m in y.metasAudaciosas)
                            AlnLinha(
                              lead: const Text('🚀', style: TextStyle(fontSize: 15)),
                              texto: m.titulo,
                              subtitulo:
                                  '${m.progresso}%${m.comValor ? ' · 💗 ligada a um valor' : ' · ⚠️ sem valor ligado'}',
                              onTap: () => context.push('/alinhamento/metas/${m.id}'),
                            ),
                        ],
                        if (y.alertas.isNotEmpty) ...[
                          const SizedBox(height: 18),
                          for (final a in y.alertas)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text(a, style: alnText(12.5, color: const Color(0xFFE8913A))),
                            ),
                        ],
                        const SizedBox(height: 18),
                        const ProcessosCard(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
    );
  }
}

class _Lado extends StatelessWidget {
  final String titulo;
  final String subtitulo;
  final int score;
  final List<ItemLado> itens;
  final bool claro;
  const _Lado({
    required this.titulo,
    required this.subtitulo,
    required this.score,
    required this.itens,
    required this.claro,
  });

  @override
  Widget build(BuildContext context) {
    final fundo = claro ? _branco : _preto;
    final texto = claro ? _preto : _branco;
    final sec = claro ? const Color(0xFF4B5563) : const Color(0xFF9CA3AF);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: fundo,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  titulo,
                  style: alnText(14, weight: FontWeight.w900, color: texto),
                ),
              ),
              Text(
                '$score%',
                style: alnText(18, weight: FontWeight.w900, color: corScore(score)),
              ),
            ],
          ),
          Text(subtitulo, style: alnText(11.5, color: sec)),
          const SizedBox(height: 10),
          for (final i in itens)
            InkWell(
              onTap: () => context.push(i.rota),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Text(i.emoji, style: const TextStyle(fontSize: 14)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        i.titulo,
                        style: alnText(12.5, weight: FontWeight.w600, color: texto),
                      ),
                    ),
                    Text(
                      '${i.pontos}/${i.max}',
                      style: alnText(
                        12,
                        weight: FontWeight.w800,
                        color: corScore(i.max == 0 ? 0 : (i.pontos * 100 ~/ i.max)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
