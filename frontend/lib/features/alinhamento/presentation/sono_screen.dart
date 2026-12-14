import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/bem_estar.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'piramide_screen.dart' show corScore;

const _azul = Color(0xFF60A5FA);
const _laranja = Color(0xFFE8913A);

String _ddmm(DateTime? d) =>
    d == null ? '—' : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
String _api(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String _n(double? v) => v == null ? '—' : (v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1));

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

Widget _card({required String titulo, String? sub, required Widget child}) => Container(
  width: double.infinity,
  margin: const EdgeInsets.only(bottom: 14),
  padding: const EdgeInsets.all(14),
  decoration: BoxDecoration(
    color: kAlnSurface,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: kAlnBorder),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(titulo, style: alnText(15, weight: FontWeight.w800)),
      if (sub != null) Text(sub, style: alnText(11.5, color: kAlnTextSec)),
      const SizedBox(height: 10),
      child,
    ],
  ),
);

/// Sono: mede o descanso (duração, ciclos, regularidade, meta) a partir dos registros do dia.
class SonoScreen extends ConsumerWidget {
  const SonoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(bemEstarProvider);
    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.bemEstar),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('💤 Sono', style: alnText(19, weight: FontWeight.w800, spacing: -0.4)),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        error: (e, _) => Center(
          child: Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
        ),
        data: (b) {
          final s = b.sono;
          return RefreshIndicator(
            color: kAlnPrimary,
            onRefresh: () async => ref.invalidate(bemEstarProvider),
            child: ListView(
              padding: const EdgeInsets.only(top: 4, bottom: 96),
              children: [
                AlnCentro(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: _azul,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: () async {
                          await context.push('/alinhamento/dias/${_api(DateTime.now())}');
                          ref.invalidate(bemEstarProvider);
                        },
                        icon: const Icon(Icons.bedtime_rounded),
                        label: Text('Registrar o sono de hoje', style: alnText(14.5, weight: FontWeight.w800)),
                      ),
                      const SizedBox(height: 14),
                      _card(
                        titulo: 'Resumo',
                        sub: 'Regularidade: ${s.regularidade} · ${s.noitesRegistradas} noite(s) registradas em 30 dias',
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _kpi('média 7 dias (meta ${_n(s.metaHoras)}h)', '${_n(s.media7)}h', cor: _azul),
                            _kpi('média 30 dias', '${_n(s.media30)}h'),
                            _kpi('ciclos de 90 min', _n(s.ciclosMedio)),
                            _kpi(
                              'noites na meta',
                              s.pctNaMeta == null ? '—' : '${s.pctNaMeta}%',
                              cor: corScore(s.pctNaMeta),
                            ),
                            _kpi('dorme em média', s.horaDormirMedia ?? '—'),
                            _kpi('acorda em média', s.horaAcordarMedia ?? '—'),
                            _kpi('regularidade', s.regularidadeMin == null ? '—' : '±${s.regularidadeMin} min'),
                          ],
                        ),
                      ),
                      if (s.alertas.isNotEmpty)
                        _card(
                          titulo: 'Alertas',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final a in s.alertas)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: Text(a, style: alnText(12.5, color: _laranja)),
                                ),
                            ],
                          ),
                        ),
                      _card(
                        titulo: 'Horas por noite',
                        sub: 'Últimas ${s.noites.length} noites · linha tracejada = meta de ${_n(s.metaHoras)}h',
                        child: s.noites.isEmpty
                            ? Text(
                                'Nenhuma noite registrada ainda. Registre o sono no dia.',
                                style: alnText(12.5, color: kAlnTextSec),
                              )
                            : _GraficoNoites(noites: s.noites, meta: s.metaHoras),
                      ),
                      _card(
                        titulo: 'Histórico',
                        child: s.noites.isEmpty
                            ? Text('Sem registros.', style: alnText(12.5, color: kAlnTextSec))
                            : Column(
                                children: [for (final n in s.noites) _LinhaNoite(n: n, meta: s.metaHoras)],
                              ),
                      ),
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

/// Barras de horas dormidas (mais antiga à esquerda) com a meta em linha tracejada.
class _GraficoNoites extends StatelessWidget {
  final List<NoiteSono> noites;
  final double meta;
  const _GraficoNoites({required this.noites, required this.meta});

  @override
  Widget build(BuildContext context) {
    final lista = noites.reversed.toList();
    final maxH = [meta, ...lista.map((n) => n.horas ?? 0)].reduce((a, b) => a > b ? a : b) + 1;
    const altura = 140.0;
    return SizedBox(
      height: altura + 18,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 18 + altura * (meta / maxH),
            child: CustomPaint(painter: _LinhaMeta(), size: const Size(double.infinity, 1)),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final n in lista)
                Expanded(
                  child: Tooltip(
                    message: '${_ddmm(n.dia)} · ${_n(n.horas)}h · ${n.status}',
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Container(
                          height: ((n.horas ?? 0) / maxH * altura).clamp(2.0, altura),
                          margin: const EdgeInsets.symmetric(horizontal: 1.5),
                          decoration: BoxDecoration(
                            color: (n.horas ?? 0) >= meta - 0.5
                                ? const Color(0xFF10B981)
                                : ((n.horas ?? 0) >= meta - 1.5 ? _azul : _laranja),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        const SizedBox(height: 4),
                        SizedBox(
                          height: 14,
                          child: lista.length <= 10 || lista.indexOf(n) % 5 == 0
                              ? FittedBox(
                                  child: Text(_ddmm(n.dia), style: alnText(9, color: kAlnTextSec)),
                                )
                              : null,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LinhaMeta extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white54
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 8) {
      canvas.drawLine(Offset(x, 0), Offset(x + 4, 0), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class _LinhaNoite extends StatelessWidget {
  final NoiteSono n;
  final double meta;
  const _LinhaNoite({required this.n, required this.meta});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: n.dia == null ? null : () => context.push('/alinhamento/dias/${_api(n.dia!)}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 84,
              child: Text(
                '${n.diaSemana.length < 3 ? n.diaSemana : n.diaSemana.substring(0, 3)} ${_ddmm(n.dia)}',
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
    );
  }
}
