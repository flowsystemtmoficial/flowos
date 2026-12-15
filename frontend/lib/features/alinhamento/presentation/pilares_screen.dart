import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/identidade.dart' show duracaoMin;
import '../data/pilar.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'coerencia_widgets.dart';
import 'mapa_screen.dart' show ResumoPilaresMapa;

/// Pilares da Vida Significativa: o equilíbrio entre as áreas que sustentam a vida.
class PilaresScreen extends ConsumerWidget {
  const PilaresScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pilares = ref.watch(pilaresProvider);
    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.zona),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('Pilares da Vida', style: alnText(20, weight: FontWeight.w800, spacing: -0.4)),
        actions: [
          IconButton(
            tooltip: 'Mapa dos pilares',
            icon: const Icon(Icons.map_rounded, color: kAlnTextSec, size: 22),
            onPressed: () => context.push('/alinhamento/mapa'),
          ),
          IconButton(
            tooltip: 'Pirâmide da Vida Produtiva',
            icon: const Icon(Icons.change_history_rounded, color: kAlnGold, size: 22),
            onPressed: () => context.push('/alinhamento/piramide'),
          ),
        ],
      ),
      body: pilares.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  e.toString(),
                  textAlign: TextAlign.center,
                  style: alnText(13, color: kAlnTextSec),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
                  onPressed: () => ref.invalidate(pilaresProvider),
                  child: const Text('Tentar novamente'),
                ),
              ],
            ),
          ),
        ),
        data: (dados) => LayoutBuilder(
          builder: (context, c) {
            final lista = dados.pilares;
            final cols = c.maxWidth >= 1000 ? 3 : (c.maxWidth >= 640 ? 2 : 1);
            const gap = 14.0;
            final w = (c.maxWidth - 32 - gap * (cols - 1)) / cols;
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'As áreas que dão sentido à sua vida. Cada visão, meta, habilidade e hábito sustenta um pilar.',
                    style: alnText(13, color: kAlnTextSec),
                  ),
                  const SizedBox(height: 16),
                  ResumoPilaresMapa(vida: dados.vida),
                  for (final a in dados.alertas)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        a,
                        style: alnText(13, weight: FontWeight.w700, color: const Color(0xFFE8913A)),
                      ),
                    ),
                  if (dados.habitosSemPilar > 0) ...[
                    const SizedBox(height: 12),
                    Material(
                      color: kAlnGold.withValues(alpha: 0.08),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: kAlnGold.withValues(alpha: 0.3)),
                      ),
                      child: ListTile(
                        dense: true,
                        leading: const Text('⚠️'),
                        title: Text(
                          '${dados.habitosSemPilar} hábito(s) ativo(s) sem pilar não contam no equilíbrio.',
                          style: alnText(12.5, weight: FontWeight.w600),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded, color: kAlnTextSec),
                        onTap: () => context.go('/alinhamento/habitos'),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final r in lista)
                        SizedBox(
                          width: w,
                          child: _PilarCard(resumo: r),
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _PilarCard extends ConsumerWidget {
  final PilarResumo resumo;
  const _PilarCard({required this.resumo});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = resumo.pilar;
    final s = resumo.stats;
    final cor = coerenciaColor(s.equilibrioIndice);
    return Material(
      color: kAlnSurface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: cor.withValues(alpha: 0.3)),
      ),
      child: InkWell(
        onTap: () async {
          await context.push('/alinhamento/pilares/${p.id}');
          ref.invalidate(pilaresProvider);
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 200,
              child: p.capaUrl != null
                  ? Image.network(p.capaUrl!, fit: BoxFit.cover, errorBuilder: (_, _, _) => _gradiente(cor))
                  : _gradiente(cor),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: cor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(p.icone ?? '🏛️', style: const TextStyle(fontSize: 22)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          p.titulo,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: alnText(16, weight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                  if ((p.motivacao ?? '').isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      p.motivacao!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: alnText(12.5, color: const Color(0xFFD1D5DB)).copyWith(fontStyle: FontStyle.italic),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Text('${s.equilibrioIndice}%', style: alnText(18, weight: FontWeight.w900, color: cor, spacing: -0.4)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(
                            value: s.equilibrioIndice / 100,
                            minHeight: 6,
                            backgroundColor: kAlnBorder,
                            valueColor: AlwaysStoppedAnimation(cor),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      AlnPill(label: s.equilibrio, color: cor),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 14,
                    runSpacing: 6,
                    children: [
                      _mini(
                        Icons.repeat_rounded,
                        s.tempoQualidadePct == null
                            ? '${s.totalHabitos} hábitos'
                            : '${s.totalHabitos} hábitos · ${s.tempoQualidadePct}%',
                      ),
                      _mini(
                        Icons.rocket_launch_rounded,
                        s.mediaGrandesSonhos == null
                            ? '${s.totalGrandesSonhos} sonhos'
                            : '${s.totalGrandesSonhos} sonhos · ${s.mediaGrandesSonhos}%',
                      ),
                      _mini(Icons.psychology_rounded, '${s.habilidadesAtivas} habilidades'),
                      _mini(Icons.auto_awesome_rounded, '${s.totalVisoes} visões'),
                      _mini(
                        Icons.schedule_rounded,
                        s.metaSemanalMin == null
                            ? '${duracaoMin(s.minutosSemana)}/semana'
                            : '${duracaoMin(s.minutosSemana)} de ${duracaoMin(s.metaSemanalMin!)}',
                      ),
                    ],
                  ),
                  if (s.pendencias.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      '→ ${s.pendencias.first}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: alnText(11.5, color: kAlnTextSec),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _gradiente(Color cor) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [cor.withValues(alpha: 0.45), kAlnBackground],
      ),
    ),
  );

  Widget _mini(IconData icon, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 13, color: kAlnTextSec),
      const SizedBox(width: 4),
      Text(label, style: alnText(11.5, color: kAlnTextSec)),
    ],
  );
}
