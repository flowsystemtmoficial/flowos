import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/identidade.dart' show duracaoMin;
import '../data/metas_planner.dart' show kRotuloCiclo;
import '../data/pilar.dart' show DistribuicaoTempo, VidaEquilibrio;
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

// Mapa de Decomposição de Metas 🎯 — Pilares da Vida Significativa (≥ 1 meta por pilar) e, por pilar, os 4 anéis
// de dentro para fora: ✅ Processos → 💪 Consistência → 🏆 Resultados → 🧭 Jornada (nível de transformação),
// e a decomposição em macro e microciclos: Ano → Trimestre → Mês → Semana → Dia.

const _verde = Color(0xFF10B981);
const _vermelho = Color(0xFFF87171);

const _corAnel = {
  'processos': Color(0xFF8B5CF6),
  'consistencia': Color(0xFF3B82F6),
  'resultados': Color(0xFFE11D48),
  'jornada': Color(0xFFEAB308),
};
const _corPilar = [
  Color(0xFFC026D3),
  Color(0xFF14B8A6),
  Color(0xFFEA580C),
  Color(0xFF3B82F6),
  Color(0xFF84CC16),
  Color(0xFFF43F5E),
];

List<Map<String, dynamic>> _maps(dynamic v) =>
    ((v as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

BoxDecoration _card({Color? borda}) => BoxDecoration(
  color: kAlnSurface,
  borderRadius: BorderRadius.circular(16),
  border: Border.all(color: borda ?? kAlnBorder),
);

Color _saude(num? s) => s == null ? kAlnTextSec : (s >= 80 ? _verde : (s >= 50 ? kAlnGold : _vermelho));

String _n(dynamic x) {
  if (x == null) return '—';
  final v = x as num;
  return v % 1 == 0 ? '${v.toInt()}' : v.toStringAsFixed(2).replaceAll('.', ',');
}

class MapaDecomposicaoScreen extends ConsumerStatefulWidget {
  const MapaDecomposicaoScreen({super.key});

  @override
  ConsumerState<MapaDecomposicaoScreen> createState() => _MapaDecomposicaoScreenState();
}

class _MapaDecomposicaoScreenState extends ConsumerState<MapaDecomposicaoScreen> {
  int _sel = 0;

  @override
  Widget build(BuildContext context) {
    final asyncMapa = ref.watch(mapaDecomposicaoProvider);
    final ano = asyncMapa.asData?.value['ano'];
    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.zona),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          '🎯 Mapa de Decomposição${ano != null ? ' · $ano' : ''}',
          style: alnText(18, weight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Planner de Metas',
            icon: const Icon(Icons.flag_circle_outlined, color: Colors.white),
            onPressed: () => context.push('/alinhamento/metas-planner'),
          ),
          IconButton(
            tooltip: 'Pilares',
            icon: const Icon(Icons.account_balance_outlined, color: Colors.white),
            onPressed: () => context.push('/alinhamento/pilares'),
          ),
        ],
      ),
      body: asyncMapa.when(
          loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
          error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(mapaDecomposicaoProvider)),
          data: (d) {
            final pilares = _maps(d['pilares']);
            if (pilares.isEmpty) {
              return Center(
                child: Text('Sem pilares.', style: alnText(13, color: kAlnTextSec)),
              );
            }
            final sel = _sel.clamp(0, pilares.length - 1);
            final p = pilares[sel];
            final regra = Map<String, dynamic>.from((d['regra'] as Map?) ?? const {});
            return RefreshIndicator(
              color: kAlnPrimary,
              onRefresh: () async => ref.invalidate(mapaDecomposicaoProvider),
              child: ListView(
                padding: const EdgeInsets.only(bottom: 48),
                children: [
                  AlnCentro(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('🏛 Pilares da Vida Significativa', style: alnText(15, weight: FontWeight.w800)),
                        Text(
                          '${regra['texto'] ?? ''}',
                          style: alnText(12.5, color: regra['ok'] == true ? _verde : kAlnGold),
                        ),
                        const SizedBox(height: 10),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final (i, x) in pilares.indexed)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(12),
                                    onTap: () => setState(() => _sel = i),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                      decoration: BoxDecoration(
                                        color: _corPilar[i % _corPilar.length].withValues(alpha: i == sel ? 1 : 0.35),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Column(
                                        children: [
                                          Text(
                                            '${x['nome']} ${x['emoji'] ?? ''}',
                                            style: alnText(13.5, weight: FontWeight.w800),
                                          ),
                                          Text(
                                            '${(x['totais'] as Map?)?['metas'] ?? 0} meta(s) · ${x['status'] ?? ''}',
                                            style: alnText(10.5, color: Colors.white70),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        _Alvo(p: p),
                        const SizedBox(height: 10),
                        for (final t in ((p['transformacao'] as List?) ?? const []))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text('$t', style: alnText(12.5)),
                          ),
                        if (((p['elos'] as List?) ?? const []).isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: _vermelho.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('🔗 Elos quebrados', style: alnText(13, weight: FontWeight.w800)),
                                for (final e in (p['elos'] as List)) Text('$e', style: alnText(12.5)),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        for (final a in _maps(p['aneis'])) _Anel(a: a),
                        if (_maps(p['piramides']).isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text('🔺 Pirâmide de cada resultado', style: alnText(16, weight: FontWeight.w800)),
                          Text(
                            'Processo ✅ → Consistência 💪 → Resultado 🏆 → Jornada 🧭',
                            style: alnText(11.5, color: kAlnTextSec),
                          ),
                          const SizedBox(height: 8),
                          for (final pm in _maps(p['piramides'])) _Piramide(pm: pm),
                        ],
                        const SizedBox(height: 8),
                        Text('🗄 Decomposição em macro e microciclos', style: alnText(16, weight: FontWeight.w800)),
                        Text(
                          'Ano → Trimestre → Mês → Semana → Dia. Toque num nível para abrir a revisão.',
                          style: alnText(11.5, color: kAlnTextSec),
                        ),
                        const SizedBox(height: 8),
                        if (_maps(p['decomposicao']).isEmpty)
                          Text(
                            'Nenhuma meta anual neste pilar. Crie no Planner de Metas.',
                            style: alnText(13, color: kAlnTextSec),
                          ),
                        for (final m in _maps(p['decomposicao'])) _Decomposicao(m: m),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
    );
  }
}

// Alvo de 4 anéis: Processos (centro) → Consistência → Resultados → Jornada (borda).
// Cada anel mostra a saúde como um arco de progresso na borda.
class _Alvo extends StatelessWidget {
  final Map<String, dynamic> p;
  const _Alvo({required this.p});

  @override
  Widget build(BuildContext context) {
    final aneis = {for (final a in _maps(p['aneis'])) a['chave'] as String: a};
    const ordem = [('jornada', 1.0), ('resultados', 0.8), ('consistencia', 0.6), ('processos', 0.4)];
    return LayoutBuilder(
      builder: (context, c) {
        final tam = c.maxWidth.clamp(280.0, 400.0);
        final faixa = tam * 0.1; // espessura de cada faixa
        Widget pct(String k, {double size = 12}) {
          final s = aneis[k]?['saude'] as num?;
          return Text(
            s == null ? '—' : '$s%',
            style: alnText(size, weight: FontWeight.w900, color: _saude(s)),
          );
        }

        return Center(
          child: SizedBox(
            width: tam,
            height: tam,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: Size(tam, tam),
                  painter: _AlvoPainter(
                    aneis: [
                      for (final (k, f) in ordem)
                        (_corAnel[k]!, f, ((aneis[k]?['saude'] as num?) ?? 0).toDouble() / 100),
                    ],
                  ),
                ),
                // Rótulos das faixas externas (Jornada, Resultados, Consistência).
                for (final (k, f) in ordem)
                  if (k != 'processos')
                    Positioned(
                      top: tam * (1 - f) / 2 + (faixa - 22) / 2 + 3,
                      child: IgnorePointer(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: kAlnBackground.withValues(alpha: 0.72),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: _corAnel[k]!.withValues(alpha: 0.6)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${aneis[k]?['emoji'] ?? ''} ${aneis[k]?['titulo'] ?? k}',
                                style: alnText(10.5, weight: FontWeight.w800),
                              ),
                              const SizedBox(width: 6),
                              pct(k, size: 10.5),
                            ],
                          ),
                        ),
                      ),
                    ),
                // Centro: Processos.
                IgnorePointer(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('${aneis['processos']?['emoji'] ?? '✅'}', style: const TextStyle(fontSize: 22)),
                      Text(
                        '${aneis['processos']?['titulo'] ?? 'Processos'}',
                        style: alnText(12, weight: FontWeight.w800),
                      ),
                      pct('processos', size: 18),
                    ],
                  ),
                ),
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: kAlnSurfaceAlt, borderRadius: BorderRadius.circular(10)),
                    child: Text('nível de transformação ↗', style: alnText(10, color: kAlnTextSec)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AlvoPainter extends CustomPainter {
  /// (cor, fração do raio, progresso 0..1) do anel externo para o interno.
  final List<(Color, double, double)> aneis;
  _AlvoPainter({required this.aneis});

  @override
  void paint(Canvas canvas, Size size) {
    final centro = size.center(Offset.zero);
    final raioMax = size.width / 2 - 6;
    for (final (cor, f, prog) in aneis) {
      final r = raioMax * f;
      final rect = Rect.fromCircle(center: centro, radius: r);
      // Preenchimento com gradiente radial.
      canvas.drawCircle(
        centro,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [cor.withValues(alpha: 0.30), cor.withValues(alpha: 0.10)],
            stops: const [0.55, 1.0],
          ).createShader(rect),
      );
      // Trilho do anel.
      canvas.drawCircle(
        centro,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = cor.withValues(alpha: 0.22),
      );
      // Arco de progresso (saúde) com brilho.
      if (prog > 0) {
        final sweep = (prog.clamp(0.0, 1.0)) * 2 * math.pi;
        canvas.drawArc(
          rect,
          -math.pi / 2,
          sweep,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 7
            ..strokeCap = StrokeCap.round
            ..color = cor.withValues(alpha: 0.35)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
        );
        canvas.drawArc(
          rect,
          -math.pi / 2,
          sweep,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.5
            ..strokeCap = StrokeCap.round
            ..color = cor,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _AlvoPainter old) => old.aneis != aneis;
}

class _Anel extends StatelessWidget {
  final Map<String, dynamic> a;
  const _Anel({required this.a});

  @override
  Widget build(BuildContext context) {
    final cor = _corAnel[a['chave']] ?? kAlnPrimary;
    final itens = _maps(a['itens']);
    final metas = _maps(a['metas']);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: _card(borda: cor.withValues(alpha: 0.55)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('${a['emoji']} ${a['titulo']}', style: alnText(14.5, weight: FontWeight.w800)),
              ),
              Text(
                a['saude'] == null ? '⚪' : '${a['status']} ${a['saude']}%',
                style: alnText(13, weight: FontWeight.w900, color: _saude(a['saude'] as num?)),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.open_in_new_rounded, size: 16, color: kAlnTextSec),
                onPressed: () => context.push('${a['rota']}'),
              ),
            ],
          ),
          Text('${a['detalhe']}', style: alnText(11.5, color: kAlnTextSec)),
          if (metas.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Metas de ${a['titulo']}',
              style: alnText(12, weight: FontWeight.w700, color: cor),
            ),
            for (final m in metas)
              Text(
                '${m['titulo']} · ${(m['ritmo'] as Map?)?['status'] ?? ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: alnText(12.5),
              ),
          ],
          if (itens.isNotEmpty) const SizedBox(height: 6),
          for (final it in itens.take(6))
            Text(
              '${it['feito'] == true ? '✓' : '○'} ${it['titulo']}${it['status'] != null ? ' · ${it['status']}' : ''}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: alnText(12.5, color: it['feito'] == true ? kAlnTextSec : Colors.white),
            ),
        ],
      ),
    );
  }
}

class _Decomposicao extends StatelessWidget {
  final Map<String, dynamic> m;
  const _Decomposicao({required this.m});

  @override
  Widget build(BuildContext context) {
    final niveis = _maps(m['niveis']);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: _card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('🏆 ${m['titulo']}', style: alnText(14, weight: FontWeight.w800)),
          const SizedBox(height: 6),
          for (final (i, n) in niveis.indexed)
            InkWell(
              onTap: n['rota'] == null ? null : () => context.push('${n['rota']}'),
              child: Padding(
                padding: EdgeInsets.only(left: i * 12.0, top: 3, bottom: 3),
                child: Row(
                  children: [
                    if (i > 0) const Text('↳ ', style: TextStyle(color: kAlnTextSec)),
                    SizedBox(
                      width: 100,
                      child: Text(
                        kRotuloCiclo[n['ciclo']] ?? '${n['ciclo']}',
                        style: alnText(12, weight: FontWeight.w700),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        n['ciclo'] == 'diario'
                            ? 'alvo de hoje ${_n(n['alvo'])} ${m['unidade'] ?? ''}'
                            : '${_n(n['valor'])}/${_n(n['alvo'])} ${m['unidade'] ?? ''}${n['status'] != null ? ' · ${n['status']}' : ''}',
                        style: alnText(12, color: kAlnTextSec),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (niveis.length <= 2)
            Text(
              'Desdobre a meta (÷) no Planner de Metas para ver os ciclos menores.',
              style: alnText(11, color: kAlnGold),
            ),
        ],
      ),
    );
  }
}

/// Resumo visual em gráfico dos pilares (Zona de Alinhamento).
///
/// Com [vida], vira o card único "Equilíbrio da vida": índice, radar, anéis por pilar,
/// distribuição do tempo (real × alvo) dentro de cada pilar e o alerta do pilar mais fraco.
class ResumoPilaresMapa extends ConsumerWidget {
  final VidaEquilibrio? vida;
  const ResumoPilaresMapa({super.key, this.vida});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(mapaDecomposicaoProvider)
      .maybeWhen(
        orElse: () => const SizedBox.shrink(),
        data: (d) {
          final pilares = _maps(d['pilares']).where((p) => p['_id'] != null).toList();
          if (pilares.isEmpty) return const SizedBox.shrink();
          final geral = (d['geral'] as num?)?.toInt() ?? 0;
          final regra = Map<String, dynamic>.from((d['regra'] as Map?) ?? const {});
          final regraOk = regra['ok'] == true;
          final ano = d['ano'];

          final v = vida;
          final corVida = v == null ? _saude(geral) : _saude(v.indice);
          final tempoPorPilar = {for (final t in v?.distribuicao ?? const <DistribuicaoTempo>[]) t.pillarId: t};

          return InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => context.push('/alinhamento/mapa'),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    corVida.withValues(alpha: v == null ? 0 : 0.10),
                    const Color(0xFF171326),
                    kAlnSurface,
                  ],
                  stops: const [0, 0.35, 1],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: (v == null ? kAlnPrimary : corVida).withValues(alpha: 0.45)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Cabeçalho do Gráfico
                  Row(
                    children: [
                      Expanded(
                        child: v != null
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        'EQUILÍBRIO DA VIDA${ano != null ? ' · $ano' : ''}',
                                        style: alnText(10.5, weight: FontWeight.w800, color: corVida, spacing: 1.2),
                                      ),
                                      const SizedBox(width: 6),
                                      const Tooltip(
                                        message:
                                            'Média dos pilares e pilar mais fraco pesam igual: uma área abandonada '
                                            'puxa a vida inteira para baixo, mesmo que as outras estejam ótimas.',
                                        child: Icon(Icons.info_outline_rounded, size: 14, color: kAlnTextSec),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(v.status, style: alnText(17, weight: FontWeight.w800)),
                                  Text(
                                    'Média ${v.media}% · mais fraco ${v.menor}% · distância entre pilares ${v.dispersao} pts',
                                    style: alnText(11.5, color: kAlnTextSec),
                                  ),
                                  if ('${regra['texto'] ?? ''}'.isNotEmpty)
                                    Text(
                                      '${regra['texto']}',
                                      style: alnText(11.5, color: regraOk ? _verde : kAlnGold, weight: FontWeight.w600),
                                    ),
                                ],
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          '🎯 Pilares · Mapa de Decomposição${ano != null ? ' ($ano)' : ''}',
                                          style: alnText(15, weight: FontWeight.w800),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: _saude(geral).withValues(alpha: 0.16),
                                          borderRadius: BorderRadius.circular(999),
                                          border: Border.all(color: _saude(geral).withValues(alpha: 0.5)),
                                        ),
                                        child: Text(
                                          'Execução geral $geral%',
                                          style: alnText(11, color: _saude(geral), weight: FontWeight.w900),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${regra['texto'] ?? ''}',
                                    style: alnText(11.5, color: regraOk ? _verde : kAlnGold, weight: FontWeight.w600),
                                  ),
                                ],
                              ),
                      ),
                      if (v != null) ...[
                        Text('${v.indice}%', style: alnText(30, weight: FontWeight.w900, color: corVida)),
                        const SizedBox(width: 10),
                      ],
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: kAlnBackground.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: kAlnBorder),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('Abrir mapa', style: alnText(11.5, color: kAlnTextSec, weight: FontWeight.w700)),
                            const SizedBox(width: 4),
                            const Icon(Icons.chevron_right_rounded, color: kAlnTextSec, size: 16),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Corpo: Gráfico Radar de Equilíbrio + Barras Analíticas por Pilar e 4 Anéis
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final isWide = constraints.maxWidth >= 620;
                      final radarWidget = SizedBox(
                        width: isWide ? 240 : double.infinity,
                        height: 225,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            CustomPaint(
                              size: const Size(220, 220),
                              painter: _RadarPilaresPainter(pilares: pilares),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: kAlnBackground.withValues(alpha: 0.82),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: corVida.withValues(alpha: 0.5)),
                              ),
                              child: Text(
                                '${v?.indice ?? geral}%',
                                style: alnText(13, color: corVida, weight: FontWeight.w900),
                              ),
                            ),
                          ],
                        ),
                      );

                      final barsWidget = Column(
                        children: [
                          for (final (i, p) in pilares.indexed)
                            _PilarGraficoCard(
                              p: p,
                              cor: _corPilar[i % _corPilar.length],
                              tempo: tempoPorPilar['${p['_id']}'],
                            ),
                        ],
                      );

                      if (isWide) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            radarWidget,
                            const SizedBox(width: 16),
                            Expanded(child: barsWidget),
                          ],
                        );
                      }
                      return Column(
                        children: [
                          radarWidget,
                          const SizedBox(height: 12),
                          barsWidget,
                        ],
                      );
                    },
                  ),

                  if (v != null) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.schedule_rounded, size: 13, color: kAlnTextSec),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            v.distribuicao.any((d) => d.alvo != null)
                                ? 'Tempo 7 dias: barra = real · marcador = alvo'
                                : 'Tempo 7 dias · defina o tempo-alvo de cada pilar para comparar com o real',
                            style: alnText(11, color: kAlnTextSec),
                          ),
                        ),
                        Text(
                          v.totalAlvoSemana == null
                              ? duracaoMin(v.totalMinutosSemana)
                              : '${duracaoMin(v.totalMinutosSemana)} de ${duracaoMin(v.totalAlvoSemana!)}',
                          style: alnText(11.5, weight: FontWeight.w800, color: kAlnTextSec),
                        ),
                      ],
                    ),
                    if (v.pilarMaisFraco != null) ...[
                      const SizedBox(height: 8),
                      InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => context.push('/alinhamento/pilares/${v.pilarMaisFraco!.id}'),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: _saude(v.menor).withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: _saude(v.menor).withValues(alpha: 0.35)),
                          ),
                          child: Text(
                            '⚠️ ${v.pilarMaisFraco!.titulo} é o pilar que mais pede atenção'
                            '${v.acaoSugerida != null ? ' → ${v.acaoSugerida}' : '.'}',
                            style: alnText(12, color: _saude(v.menor), weight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ],
                  ],
                  const SizedBox(height: 8),
                  // Legenda dos 4 Anéis
                  Wrap(
                    spacing: 14,
                    runSpacing: 6,
                    children: [
                      for (final (chave, emoji, label) in const [
                        ('processos', '✅', 'Processos (Semana)'),
                        ('consistencia', '💪', 'Consistência (Hábitos)'),
                        ('resultados', '🏆', 'Resultados (Metas)'),
                        ('jornada', '🧭', 'Jornada (Visões)'),
                      ])
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: _corAnel[chave],
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text('$emoji $label', style: alnText(11, color: kAlnTextSec, weight: FontWeight.w600)),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
}

class _PilarGraficoCard extends ConsumerWidget {
  final Map<String, dynamic> p;
  final Color cor;
  final DistribuicaoTempo? tempo;

  const _PilarGraficoCard({required this.p, required this.cor, this.tempo});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nota = (p['nota'] as num?)?.toInt() ?? 0;
    final corSaude = _saude(p['nota'] as num?);
    final aneis = _maps(p['aneis']);
    final totais = Map<String, dynamic>.from((p['totais'] as Map?) ?? const {});
    final qtdMetas = (totais['metas'] as num?)?.toInt() ?? 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kAlnBackground.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('${p['emoji'] ?? '📌'}', style: const TextStyle(fontSize: 15)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${p['nome']}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: alnText(13.5, weight: FontWeight.w800),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: kAlnSurface,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: kAlnBorder),
                ),
                child: Text(
                  '$qtdMetas meta${qtdMetas == 1 ? '' : 's'}',
                  style: alnText(10.5, color: kAlnTextSec, weight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 42,
                child: Text(
                  p['nota'] == null ? '—' : '$nota%',
                  textAlign: TextAlign.right,
                  style: alnText(13.5, color: corSaude, weight: FontWeight.w900),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          // Barra Principal de Saúde do Pilar
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: (nota / 100).clamp(0.0, 1.0),
              minHeight: 7,
              color: corSaude,
              backgroundColor: kAlnSurface,
            ),
          ),
          const SizedBox(height: 8),
          // Mini-Gráfico de Barras dos 4 Anéis (Processos · Consistência · Resultados · Jornada)
          Row(
            children: [
              for (final (idx, a) in aneis.indexed) ...[
                if (idx > 0) const SizedBox(width: 8),
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final chave = (a['chave'] as String?) ?? '';
                      final saude = (a['saude'] as num?)?.toInt();
                      final corAnel = _corAnel[chave] ?? kAlnPrimary;
                      return Tooltip(
                        message: '${a['titulo']}: ${saude != null ? '$saude%' : 'Sem dados'} (${a['detalhe'] ?? ''})',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text('${a['emoji'] ?? ''}', style: const TextStyle(fontSize: 10.5)),
                                const SizedBox(width: 3),
                                Expanded(
                                  child: Text(
                                    '${a['titulo'] ?? ''}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: alnText(9.5, color: kAlnTextSec, weight: FontWeight.w700),
                                  ),
                                ),
                                Text(
                                  saude == null ? '—' : '$saude%',
                                  style: alnText(
                                    9.5,
                                    color: saude == null ? kAlnTextSec : _saude(saude),
                                    weight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(3),
                              child: LinearProgressIndicator(
                                value: saude == null ? 0 : (saude / 100).clamp(0.0, 1.0),
                                minHeight: 4,
                                color: corAnel,
                                backgroundColor: kAlnSurface,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
          if (tempo != null) ...[
            const SizedBox(height: 9),
            _tempoRow(context, ref, tempo!),
          ],
        ],
      ),
    );
  }

  Future<void> _definirAlvo(BuildContext context, WidgetRef ref, DistribuicaoTempo d) =>
      _definirAlvoPilar(context, ref, d);

  /// Tempo real da semana × alvo: barra cheia = participação real, marcador = desejada.
  Widget _tempoRow(BuildContext context, WidgetRef ref, DistribuicaoTempo d) {
    final cor = d.pctAlvo == null ? kAlnPrimary : ((d.pctReal - d.pctAlvo!).abs() <= 10 ? _verde : kAlnGold);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: () => _definirAlvo(context, ref, d),
          child: Row(
            children: [
              const Text('⏱', style: TextStyle(fontSize: 10.5)),
              const SizedBox(width: 3),
              Expanded(
                child: Text(
                  'Tempo 7 dias',
                  style: alnText(9.5, color: kAlnTextSec, weight: FontWeight.w700),
                ),
              ),
              Text(
                d.alvo == null
                    ? '${duracaoMin(d.minutos)} · ${d.pctReal}%'
                    : '${duracaoMin(d.minutos)}/${duracaoMin(d.alvo!)} · ${d.pctReal}% (alvo ${d.pctAlvo ?? 0}%)',
                style: alnText(9.5, color: kAlnTextSec, weight: FontWeight.w700),
              ),
              const SizedBox(width: 6),
              d.alvo == null
                  ? Text('definir alvo', style: alnText(9.5, color: kAlnPrimary, weight: FontWeight.w800))
                  : const Icon(Icons.edit_rounded, size: 11, color: kAlnTextSec),
            ],
          ),
        ),
        const SizedBox(height: 4),
        LayoutBuilder(
          builder: (context, c) => Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                height: 5,
                decoration: BoxDecoration(color: kAlnSurface, borderRadius: BorderRadius.circular(99)),
              ),
              Container(
                height: 5,
                width: c.maxWidth * (d.pctReal / 100).clamp(0.0, 1.0),
                decoration: BoxDecoration(color: cor, borderRadius: BorderRadius.circular(99)),
              ),
              if (d.pctAlvo != null)
                Positioned(
                  left: (c.maxWidth * (d.pctAlvo! / 100).clamp(0.0, 1.0)) - 1.5,
                  top: -3,
                  child: Container(
                    width: 3,
                    height: 11,
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Tempo-alvo semanal do pilar (em horas, aceita decimais; vazio ou 0 remove o alvo).
Future<void> _definirAlvoPilar(BuildContext context, WidgetRef ref, DistribuicaoTempo d) async {
  final horas = d.alvo == null ? '' : (d.alvo! / 60).toStringAsFixed(d.alvo! % 60 == 0 ? 0 : 1);
  final ctrl = TextEditingController(text: horas);
  final texto = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: kAlnSurfaceAlt,
      title: Text('Tempo-alvo semanal · ${d.titulo}', style: alnText(16, weight: FontWeight.w800)),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Quantas horas por semana este pilar merece? Compara o tempo real dos últimos 7 dias com o desejado.',
              style: alnText(12.5, color: kAlnTextSec),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: alnText(14),
              decoration: alnInputDecoration(hint: 'Ex.: 10 (horas por semana)'),
              onSubmitted: (v) => Navigator.pop(ctx, v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
          onPressed: () => Navigator.pop(ctx, ctrl.text),
          child: const Text('Salvar'),
        ),
      ],
    ),
  );
  if (texto == null || !context.mounted) return;
  final h = double.tryParse(texto.trim().replaceAll(',', '.'));
  if (texto.trim().isNotEmpty && (h == null || h < 0)) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Informe as horas como número.')));
    return;
  }
  final minutos = h == null ? 0 : (h * 60).round();
  try {
    await ref.read(alinhamentoRepositoryProvider).updatePilar(d.pillarId, {'metaSemanalMin': minutos});
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    return;
  }
  ref.invalidate(pilaresProvider);
  ref.invalidate(mapaDecomposicaoProvider);
}

class _RadarPilaresPainter extends CustomPainter {
  final List<Map<String, dynamic>> pilares;

  _RadarPilaresPainter({required this.pilares});

  @override
  void paint(Canvas canvas, Size size) {
    final n = pilares.length;
    if (n == 0) return;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) * 0.34;

    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    final axisPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    // 4 Anéis concêntricos de referência (25%, 50%, 75%, 100%)
    for (final f in [0.25, 0.5, 0.75, 1.0]) {
      if (n >= 3) {
        final path = Path();
        for (int i = 0; i < n; i++) {
          final angle = -math.pi / 2 + (2 * math.pi * i / n);
          final pt = Offset(
            center.dx + radius * f * math.cos(angle),
            center.dy + radius * f * math.sin(angle),
          );
          if (i == 0) {
            path.moveTo(pt.dx, pt.dy);
          } else {
            path.lineTo(pt.dx, pt.dy);
          }
        }
        path.close();
        canvas.drawPath(path, gridPaint);
      } else {
        canvas.drawCircle(center, radius * f, gridPaint);
      }
    }

    // Eixos e polígono de dados
    final dataPath = Path();
    final points = <Offset>[];

    for (int i = 0; i < n; i++) {
      final angle = -math.pi / 2 + (2 * math.pi * i / n);
      final outer = Offset(
        center.dx + radius * math.cos(angle),
        center.dy + radius * math.sin(angle),
      );
      canvas.drawLine(center, outer, axisPaint);

      final nota = ((pilares[i]['nota'] as num?)?.toDouble() ?? 0).clamp(8.0, 100.0) / 100.0;
      final pt = Offset(
        center.dx + radius * nota * math.cos(angle),
        center.dy + radius * nota * math.sin(angle),
      );
      points.add(pt);
      if (i == 0) {
        dataPath.moveTo(pt.dx, pt.dy);
      } else {
        dataPath.lineTo(pt.dx, pt.dy);
      }

      // Rótulo do pilar na extremidade do eixo
      final labelOffset = Offset(
        center.dx + (radius + 26) * math.cos(angle),
        center.dy + (radius + 20) * math.sin(angle),
      );
      final emoji = (pilares[i]['emoji'] as String?) ?? '📌';
      final notaInt = (pilares[i]['nota'] as num?)?.toInt() ?? 0;
      final tp = TextPainter(
        text: TextSpan(
          text: '$emoji $notaInt%',
          style: TextStyle(
            color: _saude(pilares[i]['nota'] as num?),
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(labelOffset.dx - tp.width / 2, labelOffset.dy - tp.height / 2));
    }

    if (n >= 3) {
      dataPath.close();
      final fillPaint = Paint()
        ..color = kAlnPrimary.withValues(alpha: 0.28)
        ..style = PaintingStyle.fill;
      final strokePaint = Paint()
        ..color = const Color(0xFF00E5FF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2;
      canvas.drawPath(dataPath, fillPaint);
      canvas.drawPath(dataPath, strokePaint);
    } else if (points.length == 2) {
      final strokePaint = Paint()
        ..color = const Color(0xFF00E5FF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5;
      canvas.drawLine(points[0], points[1], strokePaint);
    }

    // Vértices brilhantes
    for (int i = 0; i < points.length; i++) {
      final corVertice = _corPilar[i % _corPilar.length];
      canvas.drawCircle(points[i], 6, Paint()..color = corVertice.withValues(alpha: 0.35));
      canvas.drawCircle(points[i], 3.8, Paint()..color = corVertice);
      canvas.drawCircle(points[i], 1.6, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(covariant _RadarPilaresPainter oldDelegate) => true;
}

class _Piramide extends StatelessWidget {
  final Map<String, dynamic> pm;
  const _Piramide({required this.pm});

  @override
  Widget build(BuildContext context) {
    final base = _maps(pm['base']);
    final faltam = ((pm['faltam'] as List?) ?? const []).map((e) => e.toString()).toList();
    const emoji = {'processo': '✅', 'consistencia': '💪', 'resultado': '🏆', 'jornada': '🧭'};
    const nome = {'processo': 'processo', 'consistencia': 'consistência', 'resultado': 'resultado'};
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: _card(borda: faltam.isEmpty ? _verde.withValues(alpha: 0.5) : kAlnGold.withValues(alpha: 0.5)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${emoji[pm['tipo']] ?? ''} ${pm['titulo']}', style: alnText(14, weight: FontWeight.w800)),
          if (pm['status'] != null) Text('${pm['status']}', style: alnText(11.5, color: kAlnTextSec)),
          const SizedBox(height: 6),
          for (final b in base)
            Padding(
              padding: const EdgeInsets.only(left: 12, bottom: 2),
              child: Text('↳ ${emoji[b['tipo']] ?? '•'} ${b['titulo']} · ${b['status'] ?? ''}', style: alnText(12)),
            ),
          if (faltam.isNotEmpty)
            Text(
              '🔗 Falta: ${faltam.map((t) => '${emoji[t]} meta de ${nome[t] ?? t}').join(' e ')} (em Tipo & medição, escolha "sustenta qual resultado").',
              style: alnText(11.5, color: kAlnGold),
            ),
        ],
      ),
    );
  }
}
