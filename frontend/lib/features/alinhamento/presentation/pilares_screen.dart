import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/auth_service.dart';
import '../data/alinhamento_repository.dart';
import '../data/identidade.dart' show duracaoMin;
import '../data/pilar.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'coerencia_widgets.dart';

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
            tooltip: 'Dia, semana e vida ideal',
            icon: const Icon(Icons.calendar_view_week_rounded, color: Color(0xFF10B981), size: 22),
            onPressed: () => context.push('/alinhamento/semana-ideal'),
          ),
          IconButton(
            tooltip: 'Pirâmide da Vida Produtiva',
            icon: const Icon(Icons.change_history_rounded, color: kAlnGold, size: 22),
            onPressed: () => context.push('/alinhamento/piramide'),
          ),
          IconButton(
            tooltip: '8 Horizontes',
            icon: const Icon(Icons.layers_rounded, color: kAlnTextSec, size: 22),
            onPressed: () => context.push('/alinhamento/horizontes'),
          ),
          IconButton(
            tooltip: 'Sair',
            icon: const Icon(Icons.logout_rounded, color: kAlnTextSec, size: 20),
            onPressed: () => ref.read(authStateProvider.notifier).logout(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kAlnPrimary,
        foregroundColor: Colors.white,
        onPressed: () async {
          await context.push('/alinhamento/pilares/novo');
          ref.invalidate(pilaresProvider);
        },
        icon: const Icon(Icons.add_rounded),
        label: Text('Novo pilar', style: alnText(14, weight: FontWeight.w700)),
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
                  if (dados.vida != null) ...[const SizedBox(height: 16), _Equilibrio(dados: dados)],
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

/// Equilíbrio da vida: índice (média + pilar mais fraco), barras por pilar e distribuição do tempo.
class _Equilibrio extends StatelessWidget {
  final PilaresDados dados;
  const _Equilibrio({required this.dados});

  @override
  Widget build(BuildContext context) {
    final v = dados.vida!;
    final cor = coerenciaColor(v.indice);
    final temAlvo = v.distribuicao.any((d) => d.alvo != null);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cor.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'EQUILÍBRIO DA VIDA',
                          style: alnText(10.5, weight: FontWeight.w800, color: cor, spacing: 1.2),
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
                  ],
                ),
              ),
              Text(
                '${v.indice}%',
                style: alnText(26, weight: FontWeight.w900, color: cor),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (final r in dados.pilares)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 150,
                    child: Text(
                      '${r.pilar.icone ?? '🏛️'} ${r.pilar.titulo}',
                      overflow: TextOverflow.ellipsis,
                      style: alnText(12.5, weight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: r.stats.equilibrioIndice / 100,
                        minHeight: 8,
                        backgroundColor: kAlnBorder,
                        valueColor: AlwaysStoppedAnimation(coerenciaColor(r.stats.equilibrioIndice)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 36,
                    child: Text(
                      '${r.stats.equilibrioIndice}%',
                      textAlign: TextAlign.right,
                      style: alnText(11.5, weight: FontWeight.w800, color: coerenciaColor(r.stats.equilibrioIndice)),
                    ),
                  ),
                ],
              ),
            ),
          if (v.pilarMaisFraco != null) ...[
            const SizedBox(height: 4),
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => context.push('/alinhamento/pilares/${v.pilarMaisFraco!.id}'),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  '⚠️ ${v.pilarMaisFraco!.titulo} é o pilar que mais pede atenção'
                  '${v.acaoSugerida != null ? ' → ${v.acaoSugerida}' : '.'}',
                  style: alnText(12, color: coerenciaColor(v.menor)),
                ),
              ),
            ),
          ],
          const Divider(color: kAlnBorder, height: 28),
          Row(
            children: [
              Text('Distribuição do tempo (7 dias)', style: alnText(13.5, weight: FontWeight.w800)),
              const Spacer(),
              Text(
                v.totalAlvoSemana == null
                    ? duracaoMin(v.totalMinutosSemana)
                    : '${duracaoMin(v.totalMinutosSemana)} de ${duracaoMin(v.totalAlvoSemana!)}',
                style: alnText(12, weight: FontWeight.w700, color: kAlnTextSec),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            temAlvo
                ? 'Barra cheia = participação real no seu tempo · marcador = participação desejada (tempo-alvo).'
                : 'Defina o tempo-alvo semanal de cada pilar para comparar o real com o desejado.',
            style: alnText(11, color: kAlnTextSec),
          ),
          const SizedBox(height: 10),
          for (final d in v.distribuicao)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${d.icone ?? '🏛️'} ${d.titulo}',
                          overflow: TextOverflow.ellipsis,
                          style: alnText(12, weight: FontWeight.w600),
                        ),
                      ),
                      Text(
                        d.alvo == null
                            ? '${duracaoMin(d.minutos)} · ${d.pctReal}%'
                            : '${duracaoMin(d.minutos)}/${duracaoMin(d.alvo!)} · ${d.pctReal}% (alvo ${d.pctAlvo ?? 0}%)',
                        style: alnText(11, color: kAlnTextSec),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  LayoutBuilder(
                    builder: (context, c) => Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          height: 8,
                          decoration: BoxDecoration(color: kAlnBorder, borderRadius: BorderRadius.circular(99)),
                        ),
                        Container(
                          height: 8,
                          width: c.maxWidth * (d.pctReal / 100).clamp(0.0, 1.0),
                          decoration: BoxDecoration(
                            color: d.pctAlvo == null
                                ? kAlnPrimary
                                : ((d.pctReal - d.pctAlvo!).abs() <= 10 ? const Color(0xFF10B981) : kAlnGold),
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                        if (d.pctAlvo != null)
                          Positioned(
                            left: (c.maxWidth * (d.pctAlvo! / 100).clamp(0.0, 1.0)) - 1.5,
                            top: -3,
                            child: Container(
                              width: 3,
                              height: 14,
                              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(2)),
                            ),
                          ),
                      ],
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
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: kAlnBorder),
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
              height: 100,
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
                      Text(p.icone ?? '🏛️', style: const TextStyle(fontSize: 26)),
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
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [AlnPill(label: '${s.equilibrioIndice}% · ${s.equilibrio}', color: cor)],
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
