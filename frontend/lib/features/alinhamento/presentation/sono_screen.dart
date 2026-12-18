import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/sono_estrategico.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'widgets/sono/sono_graficos.dart';
import 'widgets/sono/sono_heatmap.dart';
import 'widgets/sono/sono_hero_lua.dart';
import 'widgets/sono/sono_insights.dart';
import 'widgets/sono/sono_relogio.dart';
import 'widgets/sono/sono_ui.dart';

/// Santuário do Sono: painel estratégico do descanso — Sleep Score, dívida de sono, relógio de 24h,
/// heatmap, padrão semanal, correlação com a performance e a missão da noite.
class SonoScreen extends ConsumerStatefulWidget {
  const SonoScreen({super.key});

  @override
  ConsumerState<SonoScreen> createState() => _SonoScreenState();
}

class _SonoScreenState extends ConsumerState<SonoScreen> {
  int _periodo = 90;

  Future<void> _registrar() async {
    await context.push('/alinhamento/dias/${sonoApi(DateTime.now())}');
    ref.invalidate(sonoEstrategicoProvider(_periodo));
    ref.invalidate(bemEstarProvider);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(sonoEstrategicoProvider(_periodo));
    final sonhos = ref.watch(bemEstarProvider).valueOrNull?.sonhos ?? const [];
    return AlnScaffold(
      backgroundColor: kSonoFundo,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.bemEstar),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('💤 Santuário do Sono', style: alnText(19, weight: FontWeight.w800, spacing: -0.4)),
      ),
      body: Stack(
        children: [
          const Positioned.fill(child: SonoCeu()),
          async.when(
            loading: () => const Center(child: CircularProgressIndicator(color: kSonoIndigo)),
            error: (e, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(e.toString(), style: alnText(13, color: kAlnTextSec), textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () => ref.invalidate(sonoEstrategicoProvider(_periodo)),
                      child: const Text('Tentar de novo'),
                    ),
                  ],
                ),
              ),
            ),
            data: (s) => RefreshIndicator(
              color: kSonoIndigo,
              onRefresh: () async {
                ref.invalidate(bemEstarProvider);
                ref.invalidate(sonoEstrategicoProvider(_periodo));
              },
              child: ListView(
                padding: const EdgeInsets.only(top: 4, bottom: 96),
                children: [AlnCentro(child: _conteudo(s, sonhos))],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _conteudo(SonoEstrategico s, List<({DateTime? dia, String sonho, String? observacoes})> sonhos) {
    final vazio = s.serie.isEmpty;
    final recentes = s.serie.reversed.take(30).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SonoHeroLua(s: s),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: kSonoIndigo,
            foregroundColor: const Color(0xFF0B0B2A),
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          onPressed: _registrar,
          icon: const Icon(Icons.bedtime_rounded),
          label: Text('Registrar o sono de hoje', style: alnText(14.5, weight: FontWeight.w800, color: const Color(0xFF0B0B2A))),
        ),
        const SizedBox(height: 14),
        _seletorPeriodo(),
        const SizedBox(height: 14),
        if (s.alertas.isNotEmpty)
          SonoCard(
            titulo: '⚠️ Alertas',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final a in s.alertas)
                  Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(a, style: alnText(12.5, color: kSonoLaranja))),
              ],
            ),
          ),
        SonoCard(
          titulo: '🛏️ Missão da noite',
          sub: 'Horário ideal de deitar por ciclos de 90 min',
          child: SonoMissaoNoite(s: s),
        ),
        if (vazio)
          SonoCard(
            titulo: '🌌 Nenhuma noite registrada neste período',
            child: Text(
              'Registre hora de dormir e acordar nos Dias. Os gráficos acendem a partir da primeira noite.',
              style: alnText(12.5, color: kAlnTextSec),
            ),
          )
        else ...[
          SonoCard(
            titulo: '💸 Dívida de sono',
            sub: s.dividaTotal > 0
                ? 'Você acumula ${sonoHm(s.dividaTotal)} de dívida no período'
                : 'Você acumula ${sonoHm(-s.dividaTotal)} de crédito no período',
            child: SonoDividaChart(serie: s.serie),
          ),
          SonoCard(
            titulo: '🕰️ Relógio do sono',
            sub: 'Cada arco é uma noite (últimas 30) · 00h no topo',
            child: SonoRelogio(serie: s.serie, dormirMedio: s.horaDormirMedia, acordarMedio: s.horaAcordarMedia),
          ),
          SonoCard(
            titulo: '📈 Tendência',
            sub: 'Linha clara = média móvel de 7 noites · tracejado = meta de ${sonoN(s.metaHoras)}h',
            child: SonoTendenciaChart(serie: s.serie, meta: s.metaHoras),
          ),
          SonoCard(
            titulo: '🌙 Horas por noite',
            sub: 'Toque numa barra para ver o detalhe',
            child: SonoBarrasChart(serie: s.serie.length > 60 ? s.serie.sublist(s.serie.length - 60) : s.serie, meta: s.metaHoras),
          ),
          SonoCard(
            titulo: '🔥 Mapa de calor',
            sub: '${s.heatmap.length} dias · toque numa célula para abrir o dia',
            child: SonoHeatmap(dias: s.heatmap, meta: s.metaHoras),
          ),
          SonoCard(
            titulo: '🎯 Horários: dormir × acordar',
            sub: 'Quanto mais agrupados os pontos, mais regular é a rotina · ✛ = média',
            child: SonoDispersao(
              serie: s.serie,
              meta: s.metaHoras,
              dormirMedio: s.horaDormirMedia,
              acordarMedio: s.horaAcordarMedia,
            ),
          ),
          SonoCard(
            titulo: '📅 Padrão semanal',
            sub: 'Média por dia da semana · vermelho = pior noite',
            child: SonoSemanalChart(semanal: s.semanal, meta: s.metaHoras),
          ),
          SonoCard(
            titulo: '🔁 Ciclos de 90 min',
            sub: 'Verde = ciclos suficientes para a meta (${s.ciclosAlvo})',
            child: SonoCiclosChart(faixas: s.ciclosHist, ciclosAlvo: s.ciclosAlvo),
          ),
          SonoCard(
            titulo: '⚡ Sono × Performance',
            sub: 'O que muda no seu dia depois de uma boa noite',
            child: SonoCorrelacao(bom: s.noitesBoas, ruim: s.noitesRuins, insights: s.insights),
          ),
        ],
        SonoCard(
          titulo: '🌠 Diário de sonhos',
          child: SonoSonhos(sonhos: sonhos),
        ),
        if (!vazio)
          SonoCard(
            titulo: '📜 Histórico',
            sub: 'Últimas ${recentes.length} noites',
            child: Column(children: [for (final n in recentes) SonoLinhaNoite(n: n, meta: s.metaHoras)]),
          ),
      ],
    );
  }

  Widget _seletorPeriodo() => Row(
    children: [
      Text('Período', style: alnText(12, color: kAlnTextSec)),
      const SizedBox(width: 10),
      for (final d in const [30, 90, 180])
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ChoiceChip(
            label: Text('$d dias', style: alnText(12, weight: FontWeight.w700, color: _periodo == d ? const Color(0xFF0B0B2A) : Colors.white)),
            selected: _periodo == d,
            selectedColor: kSonoIndigo,
            backgroundColor: kSonoCard,
            side: const BorderSide(color: kSonoBorda),
            showCheckmark: false,
            onSelected: (_) => setState(() => _periodo = d),
          ),
        ),
    ],
  );
}
