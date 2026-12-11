import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/bem_estar.dart';
import '../data/identidade.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'assistente_bot.dart' show abrirAssistente;
import 'carga_rotina_widget.dart';
import 'piramide_screen.dart' show corScore;

const _verde = Color(0xFF10B981);
const _rosa = Color(0xFFF472B6);
const _azul = Color(0xFF60A5FA);
const _laranja = Color(0xFFE8913A);
const _roxo = Color(0xFFA78BFA);

String _ddmm(DateTime? d) =>
    d == null ? '—' : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
String _api(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String _n(double? v) => v == null ? '—' : (v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1));

Widget _barra(double v, Color cor, {double altura = 6}) => ClipRRect(
  borderRadius: BorderRadius.circular(altura),
  child: LinearProgressIndicator(
    value: v.clamp(0, 1).toDouble(),
    minHeight: altura,
    backgroundColor: kAlnBorder,
    valueColor: AlwaysStoppedAnimation(cor),
  ),
);

Widget _card({required Widget child, Color? borda}) => Container(
  width: double.infinity,
  padding: const EdgeInsets.all(14),
  decoration: BoxDecoration(
    color: kAlnSurface,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: borda ?? kAlnBorder),
  ),
  child: child,
);

Widget _kpi(String label, String valor, {Color? cor}) => Container(
  width: 112,
  padding: const EdgeInsets.all(10),
  decoration: BoxDecoration(color: kAlnSurfaceAlt, borderRadius: BorderRadius.circular(12)),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        valor,
        style: alnText(15, weight: FontWeight.w900, color: cor ?? Colors.white),
      ),
      Text(label, style: alnText(10.5, color: kAlnTextSec)),
    ],
  ),
);

/// Cabeçalho de seção no estilo do Notion: título + frase-guia + divisor.
Widget _pad(Widget child) => Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: child);

/// Bem-estar: manutenção do bem-estar mental, físico e espiritual — Zona de Equilíbrio pela tríade da maestria humana.
class BemEstarScreen extends ConsumerStatefulWidget {
  const BemEstarScreen({super.key});

  @override
  ConsumerState<BemEstarScreen> createState() => _BemEstarScreenState();
}

class _BemEstarScreenState extends ConsumerState<BemEstarScreen> {
  void _recarregar() {
    ref.invalidate(bemEstarProvider);
    ref.invalidate(habitosProvider);
    ref.invalidate(horizontesProvider);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(bemEstarProvider);
    final habitos = ref.watch(habitosProvider).valueOrNull;
    final horizontes = ref.watch(horizontesProvider).valueOrNull;
    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.bemEstar),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('🧘 Bem-estar', style: alnText(19, weight: FontWeight.w800, spacing: -0.4)),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        error: (e, _) => Center(
          child: Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
        ),
        data: (b) => RefreshIndicator(
          color: kAlnPrimary,
          onRefresh: () async => _recarregar(),
          child: ListView(
            padding: const EdgeInsets.only(top: 4, bottom: 96),
            children: [
              AlnCentro(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Ação principal: registrar o dia.
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: _verde,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: () async {
                        await context.push('/alinhamento/dias/${_api(DateTime.now())}');
                        _recarregar();
                      },
                      icon: const Icon(Icons.today_rounded),
                      label: Text('Registrar o dia', style: alnText(14.5, weight: FontWeight.w800)),
                    ),
                    const SizedBox(height: 14),
                    _Triade(b: b),
                    const SizedBox(height: 16),
                    // Seções recolhidas: o resumo mostra o essencial; a frase de cada uma fica no ℹ️.
                    AlnRecolhivel(
                      emoji: '🗓',
                      titulo: 'Rotina Vital',
                      info:
                          'Ative os hábitos essenciais, defina a frequência semanal e dias fixos, priorize os blocos de tempo e proteja-os.',
                      resumo: habitos == null
                          ? null
                          : '${habitos.resumo.ativos} ativos · qualidade ${habitos.resumo.qualidadePct ?? '—'}%',
                      children: [
                        _pad(
                          habitos == null
                              ? const Center(child: CircularProgressIndicator(color: kAlnPrimary))
                              : _RotinaVital(d: habitos),
                        ),
                      ],
                    ),
                    if (habitos != null)
                      AlnRecolhivel(
                        emoji: '🥰',
                        titulo: 'Hábitos Essenciais',
                        info: 'Review semanal de execução dos hábitos essenciais para meu bem-estar.',
                        children: [_pad(_HabitosEssenciais(d: habitos))],
                      ),
                    AlnRecolhivel(
                      emoji: '💤',
                      titulo: 'Qualidade do Sono',
                      info: 'Verifique os principais KPIs do sono e promova melhorias no teu descanso geral.',
                      resumo: 'Média ${_n(b.sono.media7)}h · ${b.sono.regularidade}',
                      children: [_pad(_Sono(s: b.sono))],
                    ),
                    AlnRecolhivel(
                      emoji: '✨',
                      titulo: 'Diário de Gratidão',
                      info: 'Por tudo que já aconteceu diga: "Obrigado".',
                      resumo: '${b.gratidaoGeral.total} dia(s) · ${b.gratidaoGeral.status}',
                      children: [_pad(_Gratidao(b: b))],
                    ),
                    AlnRecolhivel(
                      emoji: '🌙',
                      titulo: 'Diário de Sonhos',
                      info: 'O que a sua mente processa enquanto você descansa.',
                      resumo: '${b.sonhos.length} sonho(s) registrados',
                      children: [_pad(_Sonhos(b: b))],
                    ),
                    AlnRecolhivel(
                      emoji: '🏃',
                      titulo: 'Fitness Plan',
                      info: 'Movimento, hidratação e alimentação: energia física para sustentar a jornada.',
                      resumo: '${b.fitness.km} km · ${b.fitness.diasTreino} dia(s) de treino na semana',
                      children: [_pad(_Fitness(b: b))],
                    ),
                    if (horizontes != null)
                      AlnRecolhivel(
                        emoji: '🧭',
                        titulo: 'Alinhamento dos 8 horizontes',
                        children: [
                          _pad(
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final x in horizontes.lista)
                                  ActionChip(
                                    visualDensity: VisualDensity.compact,
                                    avatar: Text(x.status),
                                    label: Text('H${x.n} ${x.emoji} ${x.titulo}'),
                                    onPressed: () => context.push(x.rota),
                                  ),
                              ],
                            ),
                          ),
                        ],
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

/// Tríade da Maestria: triângulo com Mente no topo, Corpo e Espírito na base, e as conexões nas arestas.
class _Triade extends StatelessWidget {
  final BemEstar b;
  const _Triade({required this.b});

  PilarTriade? _v(String k) => b.triade.where((t) => t.chave == k).firstOrNull;
  ConexaoTriade? _c(String k) => b.conexoes.where((c) => c.chave == k).firstOrNull;

  void _detalhe(
    BuildContext context, {
    required String titulo,
    required int? score,
    required String dica,
    required List<ComponenteTriade> comps,
    String? extra,
  }) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: kAlnSurfaceAlt,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(titulo, style: alnText(17, weight: FontWeight.w800)),
                  ),
                  Text(
                    score?.toString() ?? '—',
                    style: alnText(22, weight: FontWeight.w900, color: corScore(score)),
                  ),
                ],
              ),
              if (extra != null) Text(extra, style: alnText(12, color: kAlnTextSec)),
              const SizedBox(height: 12),
              for (final c in comps)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text(c.label, style: alnText(13))),
                          Text(
                            c.valor == null ? 'sem dados' : '${c.valor}',
                            style: alnText(12.5, weight: FontWeight.w800, color: corScore(c.valor)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      _barra((c.valor ?? 0) / 100, corScore(c.valor), altura: 5),
                    ],
                  ),
                ),
              const SizedBox(height: 6),
              Text('💡 $dica', style: alnText(13, weight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mente = _v('mente');
    final corpo = _v('corpo');
    final espirito = _v('espirito');
    final cm = _c('corpo_mente');
    final me = _c('mente_espirito');
    final ce = _c('corpo_espirito');
    final fraca = b.conexoes
        .where((c) => c.score != null)
        .fold<ConexaoTriade?>(null, (a, c) => a == null || c.score! < a.score! ? c : a);

    Widget vertice(PilarTriade? v) => v == null
        ? const SizedBox.shrink()
        : InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => _detalhe(
              context,
              titulo: '${v.emoji} ${v.titulo}',
              score: v.score,
              dica: v.dica,
              comps: v.componentes,
              extra: v.subtitulo,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: kAlnSurfaceAlt,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: corScore(v.score), width: 2),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('${v.titulo} ${v.emoji}', style: alnText(13.5, weight: FontWeight.w900)),
                  Text(
                    v.score?.toString() ?? '—',
                    style: alnText(15, weight: FontWeight.w900, color: corScore(v.score)),
                  ),
                ],
              ),
            ),
          );

    Widget aresta(ConexaoTriade? c, String rotulo) => c == null
        ? const SizedBox.shrink()
        : InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => _detalhe(
              context,
              titulo: '${c.emoji} ${c.titulo}',
              score: c.score,
              dica: c.dica,
              comps: c.componentes,
              extra:
                  '$rotulo · prática ${c.pratica ?? '—'} · forte só quando os dois lados estão fortes e há prática que os une',
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: kAlnBackground.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: c == fraca && (c.score ?? 100) < 60 ? const Color(0xFFE8913A) : kAlnBorder),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('${c.emoji} ${c.titulo}', style: alnText(11, weight: FontWeight.w800)),
                  Text(
                    '$rotulo · ${c.score ?? '—'}',
                    style: alnText(10, weight: FontWeight.w700, color: corScore(c.score)),
                  ),
                ],
              ),
            ),
          );

    return _card(
      borda: corScore(b.equilibrio).withValues(alpha: 0.5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Manutenção do bem-estar mental, físico e espiritual', style: alnText(15.5, weight: FontWeight.w800)),
          Text(
            'Zona de equilíbrio pela Tríade da Maestria — toque num vértice ou numa conexão para ver o detalhe.',
            style: alnText(12, color: kAlnTextSec),
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, box) {
              final w = box.maxWidth;
              final h = (w * 0.78).clamp(260.0, 420.0);
              // Vértices do triângulo (Mente no topo, Corpo à esquerda, Espírito à direita).
              final topo = Offset(w / 2, 46);
              final esq = Offset(w * 0.13, h - 40);
              final dir = Offset(w * 0.87, h - 40);
              Offset meio(Offset a, Offset b) => Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
              const lw = 128.0;
              Widget at(Offset p, Widget child, {double largura = lw}) => Positioned(
                left: (p.dx - largura / 2).clamp(0, w - largura),
                top: p.dy - 24,
                width: largura,
                child: Center(child: child),
              );
              return SizedBox(
                height: h,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _TrianguloPainter(
                          topo: topo,
                          esq: esq,
                          dir: dir,
                          corCM: corScore(cm?.score),
                          corME: corScore(me?.score),
                          corCE: corScore(ce?.score),
                          fraca: fraca?.score != null && fraca!.score! < 60 ? fraca.chave : null,
                        ),
                      ),
                    ),
                    // Centro
                    Positioned(
                      left: 0,
                      right: 0,
                      top: h * 0.5,
                      child: Column(
                        children: [
                          Text('Tríade da Maestria', style: alnText(13, weight: FontWeight.w900)),
                          Text(
                            b.equilibrio?.toString() ?? '—',
                            style: alnText(26, weight: FontWeight.w900, color: corScore(b.equilibrio)),
                          ),
                          Text('equilíbrio', style: alnText(10.5, color: kAlnTextSec)),
                        ],
                      ),
                    ),
                    at(meio(esq, topo).translate(-w * 0.12, 0), aresta(cm, 'Corpo ↔ Mente')),
                    at(meio(topo, dir).translate(w * 0.12, 0), aresta(me, 'Mente ↔ Espírito')),
                    at(meio(esq, dir).translate(0, 30), aresta(ce, 'Corpo ↔ Espírito'), largura: 170),
                    at(topo.translate(0, -16), vertice(mente)),
                    at(esq.translate(0, 6), vertice(corpo), largura: 110),
                    at(dir.translate(0, 6), vertice(espirito), largura: 110),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 40),
          Row(
            children: [
              Text('Equilíbrio', style: alnText(12.5, color: kAlnTextSec)),
              const SizedBox(width: 8),
              Expanded(child: _barra((b.equilibrio ?? 0) / 100, corScore(b.equilibrio), altura: 8)),
              const SizedBox(width: 8),
              Text(
                b.equilibrio?.toString() ?? '—',
                style: alnText(14, weight: FontWeight.w900, color: corScore(b.equilibrio)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(b.zona, style: alnText(12.5, weight: FontWeight.w700)),
          if (fraca != null && (fraca.score ?? 100) < 60) ...[
            const SizedBox(height: 4),
            Text('💡 ${fraca.dica}', style: alnText(12, color: const Color(0xFFE8913A))),
          ],
          const SizedBox(height: 4),
          Text('${b.diasRegistrados7}/7 dias registrados nesta semana.', style: alnText(11, color: kAlnTextSec)),
        ],
      ),
    );
  }
}

/// Triângulo com arestas tracejadas coloridas pela força de cada conexão.
class _TrianguloPainter extends CustomPainter {
  final Offset topo;
  final Offset esq;
  final Offset dir;
  final Color corCM;
  final Color corME;
  final Color corCE;
  final String? fraca;
  _TrianguloPainter({
    required this.topo,
    required this.esq,
    required this.dir,
    required this.corCM,
    required this.corME,
    required this.corCE,
    this.fraca,
  });

  void _tracejado(Canvas c, Offset a, Offset b, Paint p) {
    final total = (b - a).distance;
    final dir = (b - a) / total;
    const traco = 9.0;
    const espaco = 6.0;
    var d = 0.0;
    while (d < total) {
      final fim = (d + traco).clamp(0, total).toDouble();
      c.drawLine(a + dir * d, a + dir * fim, p);
      d += traco + espaco;
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(topo.dx, topo.dy)
      ..lineTo(dir.dx, dir.dy)
      ..lineTo(esq.dx, esq.dy)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0xFFFBBF24).withValues(alpha: 0.10));
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFFFBBF24).withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    Paint aresta(Color c, bool destaque) => Paint()
      ..color = c
      ..strokeWidth = destaque ? 4 : 2.5
      ..strokeCap = StrokeCap.round;
    // Arestas externas (as conexões), levemente afastadas do triângulo.
    Offset fora(Offset p, Offset centro, double k) => p + (p - centro) / (p - centro).distance * k;
    final centro = Offset((topo.dx + esq.dx + dir.dx) / 3, (topo.dy + esq.dy + dir.dy) / 3);
    _tracejado(canvas, fora(esq, centro, 12), fora(topo, centro, 12), aresta(corCM, fraca == 'corpo_mente'));
    _tracejado(canvas, fora(topo, centro, 12), fora(dir, centro, 12), aresta(corME, fraca == 'mente_espirito'));
    _tracejado(canvas, fora(esq, centro, 12), fora(dir, centro, 12), aresta(corCE, fraca == 'corpo_espirito'));
  }

  @override
  bool shouldRepaint(covariant _TrianguloPainter old) =>
      old.corCM != corCM || old.corME != corME || old.corCE != corCE || old.fraca != fraca || old.topo != topo;
}

/// Rotina Vital: hábitos por bloco de tempo, ativação, frequência/dias fixos e carga da rotina.
class _RotinaVital extends ConsumerWidget {
  final HabitosDados d;
  const _RotinaVital({required this.d});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final porBloco = <BlocoTempo?, List<Tarefa>>{};
    for (final h in d.habitos) {
      porBloco.putIfAbsent(h.bloco, () => []).add(h);
    }
    final ordem = [BlocoTempo.manha, BlocoTempo.tarde, BlocoTempo.noite, BlocoTempo.qualquer, null];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (d.habitos.isEmpty) Text('Nenhum hábito ainda.', style: alnText(13, color: kAlnTextSec)),
        for (final bloco in ordem)
          if (porBloco[bloco]?.isNotEmpty == true) ...[
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 6),
              child: Text(
                bloco == null ? '🕐 Sem bloco definido' : '${bloco.emoji} ${bloco.label}',
                style: alnText(13.5, weight: FontWeight.w800, color: _verde),
              ),
            ),
            for (final h in porBloco[bloco]!)
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
                decoration: BoxDecoration(
                  color: kAlnSurface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: h.ativo ? kAlnBorder : kAlnBorder.withValues(alpha: 0.4)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () async {
                          await context.push('/alinhamento/habitos/${h.id}');
                          ref.invalidate(habitosProvider);
                        },
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${h.vital ? '⚔️ ' : ''}${h.titulo}',
                              style: alnText(
                                13.5,
                                weight: FontWeight.w700,
                                color: h.ativo ? Colors.white : kAlnTextSec,
                              ),
                            ),
                            Text(
                              '${h.agendaLabel}${h.horario != null ? ' · ${h.horario}' : ''}'
                              '${h.minutos > 0 ? ' · ${duracaoMin(h.minutos)}' : ''}'
                              '${(h.versaoMini ?? 0) > 0 ? ' · mini ${duracaoMin(h.versaoMini!)}' : ''}',
                              style: alnText(11.5, color: kAlnTextSec),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Switch(
                      value: h.ativo,
                      activeThumbColor: _verde,
                      onChanged: (v) async {
                        try {
                          await ref.read(alinhamentoRepositoryProvider).updateRegistro('tarefa', h.id, {'ativo': v});
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                          }
                        }
                        ref.invalidate(habitosProvider);
                      },
                    ),
                  ],
                ),
              ),
          ],
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          children: [
            TextButton.icon(
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Novo hábito'),
              onPressed: () => abrirAssistente(context, fluxo: 'habito'),
            ),
            TextButton.icon(
              icon: const Icon(Icons.calendar_view_week_rounded, size: 18),
              label: const Text('Semana ideal'),
              onPressed: () => context.push('/alinhamento/semana-ideal'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text('🛡️ Proteja os blocos: carga da rotina', style: alnText(13.5, weight: FontWeight.w800)),
        const SizedBox(height: 8),
        CargaRotinaPainel(carga: d.carga),
      ],
    );
  }
}

/// Hábitos Essenciais: review semanal de execução.
class _HabitosEssenciais extends StatelessWidget {
  final HabitosDados d;
  const _HabitosEssenciais({required this.d});

  @override
  Widget build(BuildContext context) {
    final ativos = d.habitos.where((h) => h.ativo && h.habito != null).toList()
      ..sort((a, b) => (a.habito!.qualidadePct ?? 0).compareTo(b.habito!.qualidadePct ?? 0));
    final r = d.resumo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _kpi('qualidade da semana', '${r.qualidadePct ?? '—'}%', cor: corScore(r.qualidadePct)),
            _kpi('feitos hoje', '${r.feitosHoje}/${r.programadosHoje}'),
            _kpi('hábitos ativos', '${r.ativos}'),
            _kpi('tempo médio', r.tempoMedioMin == null ? '—' : duracaoMin(r.tempoMedioMin!)),
          ],
        ),
        const SizedBox(height: 12),
        if (ativos.isEmpty)
          Text('Ative hábitos na Rotina Vital para ver o review.', style: alnText(13, color: kAlnTextSec)),
        for (final h in ativos)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              onTap: () => context.push('/alinhamento/habitos/${h.id}'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(h.titulo, style: alnText(13.5, weight: FontWeight.w700)),
                      ),
                      if (h.sequencia > 0) Text('🔥 ${h.sequencia}d  ', style: alnText(12)),
                      Text(
                        '${h.habito!.feitosSemana}/${h.habito!.esperadosSemana}',
                        style: alnText(12.5, weight: FontWeight.w800, color: corScore(h.habito!.qualidadePct)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  _barra((h.habito!.qualidadePct ?? 0) / 100, corScore(h.habito!.qualidadePct)),
                  const SizedBox(height: 2),
                  Text(h.habito!.statusTempo, style: alnText(11, color: kAlnTextSec)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Sono extends StatelessWidget {
  final KpisSono s;
  const _Sono({required this.s});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _kpi('média 7 dias (meta ${_n(s.metaHoras)}h)', '${_n(s.media7)}h', cor: _azul),
            _kpi('média 30 dias', '${_n(s.media30)}h'),
            _kpi('ciclos de 90 min', _n(s.ciclosMedio)),
            _kpi('noites na meta', s.pctNaMeta == null ? '—' : '${s.pctNaMeta}%', cor: corScore(s.pctNaMeta)),
            _kpi('dorme em média', s.horaDormirMedia ?? '—'),
            _kpi('acorda em média', s.horaAcordarMedia ?? '—'),
            _kpi('regularidade', s.regularidadeMin == null ? '—' : '±${s.regularidadeMin} min'),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Regularidade: ${s.regularidade} · ${s.noitesRegistradas} noite(s) registradas em 30 dias',
          style: alnText(12.5),
        ),
        for (final a in s.alertas)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(a, style: alnText(12.5, color: _laranja)),
          ),
        const SizedBox(height: 12),
        Text('Últimas noites', style: alnText(13.5, weight: FontWeight.w800)),
        const SizedBox(height: 6),
        for (final n in s.noites)
          InkWell(
            onTap: n.dia == null ? null : () => context.push('/alinhamento/dias/${_api(n.dia!)}'),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 84,
                    child: Text(
                      '${n.diaSemana.isEmpty ? '' : n.diaSemana.substring(0, 3)} ${_ddmm(n.dia)}',
                      style: alnText(12.5),
                    ),
                  ),
                  SizedBox(
                    width: 50,
                    child: Text('${_n(n.horas)}h', style: alnText(12.5, weight: FontWeight.w800)),
                  ),
                  Expanded(
                    child: Text(
                      '${n.status}${n.dormi != null ? ' · ${n.dormi}→${n.acordei ?? '?'}' : ''}'
                      '${n.observacoes != null ? '\n📝 ${n.observacoes}' : ''}',
                      style: alnText(12, color: kAlnTextSec),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Gratidao extends StatelessWidget {
  final BemEstar b;
  const _Gratidao({required this.b});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('🥰  Maiores Alegrias  🥰', style: alnText(15, weight: FontWeight.w800)),
        const SizedBox(height: 8),
        if (b.maioresAlegrias.isEmpty)
          Text(
            'Marque suas gratidões no Diário para ver as maiores alegrias.',
            style: alnText(12.5, color: kAlnTextSec),
          ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final g in b.maioresAlegrias)
              InkWell(
                onTap: () => context.push('/alinhamento/gratidao/${g.id}'),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 150,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _rosa.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _rosa.withValues(alpha: 0.35)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${g.icone ?? '🙏'} ${g.titulo}', maxLines: 2, style: alnText(13, weight: FontWeight.w800)),
                      Text('${g.stats.total}× · ${g.stats.status}', style: alnText(11, color: kAlnTextSec)),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 18),
        Text('🥰 Mais Recentes 🗓', style: alnText(15, weight: FontWeight.w800)),
        const SizedBox(height: 8),
        if (b.gratidaoRecentes.isEmpty && b.gratidaoTextos.isEmpty)
          Text('Nenhuma gratidão registrada ainda.', style: alnText(12.5, color: kAlnTextSec)),
        for (final r in b.gratidaoRecentes)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              '${_ddmm(r.dia)} · ${r.icone ?? '🙏'} ${r.titulo}${r.nota != null ? ' — ${r.nota}' : ''}',
              style: alnText(13),
            ),
          ),
        for (final t in b.gratidaoTextos)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text('${_ddmm(t.dia)} · “${t.texto}”', style: alnText(12.5, color: const Color(0xFFD1D5DB))),
          ),
        const SizedBox(height: 6),
        FilledButton.tonalIcon(
          icon: const Icon(Icons.favorite_rounded, size: 18),
          label: const Text('Abrir o Diário de Gratidão'),
          onPressed: () => context.push('/alinhamento/gratidao'),
        ),
      ],
    );
  }
}

class _Sonhos extends StatelessWidget {
  final BemEstar b;
  const _Sonhos({required this.b});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (b.sonhos.isEmpty)
          Text('Ao acordar, registre o que sonhou na seção Sono do dia.', style: alnText(12.5, color: kAlnTextSec)),
        for (final s in b.sonhos)
          InkWell(
            onTap: s.dia == null ? null : () => context.push('/alinhamento/dias/${_api(s.dia!)}'),
            child: Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _roxo.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _roxo.withValues(alpha: 0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '🌙 ${_ddmm(s.dia)}',
                    style: alnText(12, weight: FontWeight.w800, color: _roxo),
                  ),
                  const SizedBox(height: 4),
                  Text(s.sonho, style: alnText(13.5)),
                  if (s.observacoes != null) Text('📝 ${s.observacoes}', style: alnText(11.5, color: kAlnTextSec)),
                ],
              ),
            ),
          ),
        TextButton.icon(
          icon: const Icon(Icons.bedtime_rounded, size: 18),
          label: const Text('Registrar o sonho de hoje'),
          onPressed: () => context.push('/alinhamento/dias/${_api(DateTime.now())}'),
        ),
      ],
    );
  }
}

class _Fitness extends StatelessWidget {
  final BemEstar b;
  const _Fitness({required this.b});

  @override
  Widget build(BuildContext context) {
    final f = b.fitness;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Últimos 7 dias', style: alnText(12, color: kAlnTextSec)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _kpi('corridas', '${f.corridas} · ${_n(f.km)} km', cor: _laranja),
            _kpi('dias de treino', '${f.diasTreino}/7'),
            _kpi('min de treino', '${f.minutosTreino}'),
            _kpi('água média', f.aguaMedia == null ? '—' : '${_n(f.aguaMedia)}/${_n(f.metaAgua)} L'),
            _kpi('kcal média', f.kcalMedia == null ? '—' : '${f.kcalMedia}/${f.metaKcal ?? '—'}'),
            _kpi(
              'refeições saudáveis',
              f.pctRefeicoesSaudaveis == null ? '—' : '${f.pctRefeicoesSaudaveis}%',
              cor: corScore(f.pctRefeicoesSaudaveis),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ActionChip(
              avatar: const Text('🏃'),
              label: const Text('Corridas'),
              onPressed: () => context.push('/alinhamento/corridas'),
            ),
            ActionChip(
              avatar: const Text('🍽️'),
              label: const Text('Itens & Cardápio'),
              onPressed: () => context.push('/alinhamento/cardapio'),
            ),
            ActionChip(
              avatar: const Text('🏋️'),
              label: const Text('Registrar treino do dia'),
              onPressed: () => context.push('/alinhamento/dias/${_api(DateTime.now())}'),
            ),
            ActionChip(
              avatar: const Text('📅'),
              label: const Text('Dias do ciclo'),
              onPressed: () => context.push('/alinhamento/dias'),
            ),
          ],
        ),
      ],
    );
  }
}
