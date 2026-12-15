import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/identidade.dart' show duracaoMin;
import '../data/pilar.dart';
import '../data/valores.dart' show RefValor;
import '../data/visao.dart' show TipoVisao;
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'semana_ideal_screen.dart' show PilarSignificadoSecao;
import 'coerencia_widgets.dart';
import 'registros_widgets.dart';

const _cTopicos = Color(0xFF22B8CF);

/// Página do pilar: motivação, equilíbrio e indicadores, o "porquê" e tudo que o sustenta.
class PilarDetailScreen extends ConsumerWidget {
  final String pilarId;
  const PilarDetailScreen({super.key, required this.pilarId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AlnScaffold(
      backgroundColor: kAlnBackground,
      navIndex: AlnBottomNav.zona,
      body: ref
          .watch(pilarProvider(pilarId))
          .when(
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
                    TextButton(onPressed: () => context.go('/alinhamento/pilares'), child: const Text('Voltar')),
                  ],
                ),
              ),
            ),
            data: (d) => _Pagina(d: d),
          ),
    );
  }
}

Future<void> _acao(BuildContext context, WidgetRef ref, String id, Future<void> Function() fn) async {
  try {
    await fn();
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
  }
  ref.invalidate(pilarProvider(id));
}

class _Pagina extends ConsumerWidget {
  final PilarDetalhe d;
  const _Pagina({required this.d});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = d.pilar;
    final escopo = EscopoRegistro(
      pillarId: p.id,
      // Registros do pilar podem servir a uma das visões conectadas a ele.
      visoes: [for (final v in d.visoesConectadas) (id: v.id, titulo: v.titulo, icone: v.icone)],
      onChanged: () => ref.invalidate(pilarProvider(p.id)),
    );

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: AlnCapaHeader(
            capaUrl: p.capaUrl,
            icone: p.icone,
            fallbackIcon: Icons.account_balance_rounded,
            cor: coerenciaColor(d.stats.equilibrioIndice),
            rotaVoltar: '/alinhamento/pilares',
            onTrocarCapa: () => alnEscolherCapa(context, ref, (sid) async {
              await ref.read(alinhamentoRepositoryProvider).updatePilar(p.id, {'capaStorageId': sid});
              ref.invalidate(pilarProvider(p.id));
            }),
            onEdit: () async {
              await context.push('/alinhamento/pilares/${p.id}/editar');
              ref.invalidate(pilarProvider(p.id));
            },
          ),
        ),
        SliverToBoxAdapter(
          child: AlnCentro(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 18),
                Text(p.titulo, style: alnText(32, weight: FontWeight.w900, spacing: -0.9)),
                if ((p.motivacao ?? '').isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: kAlnPrimary.withValues(alpha: 0.25)),
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [kAlnPrimary.withValues(alpha: 0.16), kAlnPrimary.withValues(alpha: 0.03)],
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.format_quote_rounded, color: kAlnPrimary, size: 26),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'MOTIVAÇÃO CENTRAL',
                                style: alnText(9.5, weight: FontWeight.w800, color: kAlnPrimary, spacing: 1.4),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                p.motivacao!,
                                style: alnText(
                                  16,
                                  color: const Color(0xFFE5E7EB),
                                ).copyWith(fontStyle: FontStyle.italic, height: 1.5),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                PilarSignificadoSecao(pillarId: p.id),
                const SizedBox(height: 16),
                _PainelPilar(stats: d.stats, totalTopicos: d.topicos.length),
                const SizedBox(height: 32),
                _PorQue(pilar: p),
                const SizedBox(height: 20),
                _ValoresDoPilar(d: d),
                const SizedBox(height: 36),
                LayoutBuilder(
                  builder: (context, c) {
                    final cols = c.maxWidth >= 960 ? 3 : (c.maxWidth >= 620 ? 2 : 1);
                    const gap = 28.0;
                    final w = (c.maxWidth - gap * (cols - 1)) / cols;
                    final blocos = <Widget>[
                      _VisoesDoPilar(d: d, grandesSonhos: false),
                      _VisoesDoPilar(d: d, grandesSonhos: true),
                      MetasSecao(
                        escopo: escopo,
                        metas: d.metas,
                        pergunta: 'Quais resultados mensuráveis mostram que este pilar está forte?',
                      ),
                      HabilidadesSecao(
                        escopo: escopo,
                        habilidades: d.habilidades,
                        titulo: 'Habilidades Valiosas',
                        pergunta: 'Que habilidades fortalecem este pilar quando você as domina?',
                      ),
                      TarefasSecao(
                        escopo: escopo,
                        tarefas: d.tarefas,
                        filtroVital: null,
                        novaVital: false,
                        apenasDiarias: true,
                        titulo: 'Hábitos e Rotina',
                        emoji: '🔁',
                        cor: kCorTarefas,
                        pergunta: 'Quais hábitos diários mantêm este pilar de pé? Marque os de hoje.',
                        hint: 'Novo hábito',
                      ),
                      _Topicos(d: d),
                    ];
                    return Wrap(
                      spacing: gap,
                      runSpacing: 36,
                      children: [for (final b in blocos) SizedBox(width: w, child: b)],
                    );
                  },
                ),
                const SizedBox(height: 60),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ── Indicadores e equilíbrio ──────────────────────────────────────────────────

class _PainelPilar extends StatelessWidget {
  final StatsPilar stats;
  final int totalTopicos;
  const _PainelPilar({required this.stats, required this.totalTopicos});

  @override
  Widget build(BuildContext context) {
    final s = stats;
    final cor = coerenciaColor(s.equilibrioIndice);
    final h = s.minutosSemana ~/ 60;
    final m = s.minutosSemana % 60;
    final tempo = s.minutosSemana == 0
        ? '0'
        : (h > 0 ? '${h}h${m > 0 ? m.toString().padLeft(2, '0') : ''}' : '${m}min');
    final kpis = <_Kpi>[
      _Kpi(Icons.repeat_rounded, 'Total de hábitos', '${s.totalHabitos}', kCorTarefas),
      _Kpi(
        Icons.hourglass_bottom_rounded,
        '% tempo de qualidade',
        s.tempoQualidadePct == null ? '—' : '${s.tempoQualidadePct}%',
        kAlnPrimary,
      ),
      _Kpi(
        Icons.rocket_launch_rounded,
        'Média dos grandes sonhos',
        s.mediaGrandesSonhos == null ? '—' : '${s.mediaGrandesSonhos}%',
        const Color(0xFFF472B6),
      ),
      _Kpi(
        Icons.psychology_rounded,
        'Habilidades ativas',
        '${s.habilidadesAtivas}/${s.totalHabilidades}',
        kCorHabilidades,
      ),
      _Kpi(Icons.bolt_rounded, 'Total XP conhecimento', '${s.xpConhecimento}', kAlnGold),
      _Kpi(Icons.flag_rounded, 'Metas ativas · atingidas', '${s.metasAtivas} · ${s.metasAtingidas}', const Color(0xFF34D399)),
      _Kpi(Icons.auto_awesome_rounded, 'Visões · grandes sonhos', '${s.totalVisoes} · ${s.totalGrandesSonhos}', kAlnPrimary),
      _Kpi(
        Icons.schedule_rounded,
        'Tempo na semana',
        s.metaSemanalMin == null ? tempo : '$tempo de ${duracaoMin(s.metaSemanalMin!)} (${s.tempoAlvoPct}%)',
        const Color(0xFFE8913A),
      ),
      _Kpi(Icons.folder_open_rounded, 'Tópicos', '$totalTopicos', _cTopicos),
    ];
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cor.withValues(alpha: 0.35)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [cor.withValues(alpha: 0.14), kAlnSurface, kAlnSurface],
          stops: const [0, 0.45, 1],
        ),
        boxShadow: [BoxShadow(color: cor.withValues(alpha: 0.08), blurRadius: 30, offset: const Offset(0, 10))],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 96,
                height: 96,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [BoxShadow(color: cor.withValues(alpha: 0.22), blurRadius: 24)],
                      ),
                    ),
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: s.equilibrioIndice / 100,
                        strokeWidth: 9,
                        backgroundColor: kAlnBorder,
                        valueColor: AlwaysStoppedAnimation(cor),
                        strokeCap: StrokeCap.round,
                      ),
                    ),
                    Text(
                      '${s.equilibrioIndice}%',
                      style: alnText(22, weight: FontWeight.w900, color: cor, spacing: -0.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'EQUILÍBRIO DO PILAR',
                          style: alnText(10, weight: FontWeight.w800, color: kAlnTextSec, spacing: 1.4),
                        ),
                        const SizedBox(width: 6),
                        const Tooltip(
                          message:
                              'PRÁTICA (70): hábitos cumpridos (40) · tempo da semana x tempo-alvo (30).\n'
                              'ESTRUTURA (30): visão ativa (10) · porquê respondido (10) · meta (5) · habilidade ativa (5).',
                          child: Icon(Icons.info_outline_rounded, size: 14, color: kAlnTextSec),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(s.equilibrio, style: alnText(24, weight: FontWeight.w900, spacing: -0.5)),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        AlnPill(label: 'Hábitos: ${s.statusHabitos}', color: kCorTarefas),
                        AlnPill(label: 'Habilidades: ${s.statusHabilidades}', color: kCorHabilidades),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, c) {
              final lado = c.maxWidth >= 520;
              final barras = [
                Expanded(
                  flex: lado ? 1 : 0,
                  child: _BarraComposicao(
                    label: 'Prática',
                    valor: s.pPratica,
                    max: 70,
                    cor: coerenciaColor((s.pPratica * 100 / 70).round()),
                  ),
                ),
                SizedBox(width: lado ? 16 : 0, height: lado ? 0 : 12),
                Expanded(
                  flex: lado ? 1 : 0,
                  child: _BarraComposicao(
                    label: 'Estrutura',
                    valor: s.pEstrutura,
                    max: 30,
                    cor: coerenciaColor((s.pEstrutura * 100 / 30).round()),
                  ),
                ),
              ];
              return lado
                  ? Row(children: barras)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _BarraComposicao(
                          label: 'Prática',
                          valor: s.pPratica,
                          max: 70,
                          cor: coerenciaColor((s.pPratica * 100 / 70).round()),
                        ),
                        const SizedBox(height: 12),
                        _BarraComposicao(
                          label: 'Estrutura',
                          valor: s.pEstrutura,
                          max: 30,
                          cor: coerenciaColor((s.pEstrutura * 100 / 30).round()),
                        ),
                      ],
                    );
            },
          ),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, c) {
              final cols = c.maxWidth >= 700 ? 3 : 2;
              const gap = 10.0;
              final w = (c.maxWidth - gap * (cols - 1)) / cols;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [for (final k in kpis) SizedBox(width: w, child: _KpiTile(k: k))],
              );
            },
          ),
          if (s.pendencias.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: kAlnGold.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: kAlnGold.withValues(alpha: 0.25)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.tips_and_updates_rounded, size: 16, color: kAlnGold),
                      const SizedBox(width: 8),
                      Text('Para equilibrar este pilar', style: alnText(13, weight: FontWeight.w800, color: kAlnGold)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (final pend in s.pendencias)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 6, right: 10),
                            child: Container(
                              width: 5,
                              height: 5,
                              decoration: const BoxDecoration(color: kAlnGold, shape: BoxShape.circle),
                            ),
                          ),
                          Expanded(
                            child: Text(pend, style: alnText(12.5, color: const Color(0xFFD1D5DB)).copyWith(height: 1.4)),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Kpi {
  final IconData icone;
  final String label;
  final String valor;
  final Color cor;
  const _Kpi(this.icone, this.label, this.valor, this.cor);
}

class _KpiTile extends StatelessWidget {
  final _Kpi k;
  const _KpiTile({required this.k});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: kAlnSurfaceAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kAlnBorder.withValues(alpha: 0.6)),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(color: k.cor.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
            child: Icon(k.icone, size: 17, color: k.cor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  k.valor,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: alnText(16, weight: FontWeight.w900, spacing: -0.2),
                ),
                const SizedBox(height: 1),
                Text(k.label, maxLines: 2, overflow: TextOverflow.ellipsis, style: alnText(10.5, color: kAlnTextSec)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BarraComposicao extends StatelessWidget {
  final String label;
  final int valor;
  final int max;
  final Color cor;
  const _BarraComposicao({required this.label, required this.valor, required this.max, required this.cor});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(label, style: alnText(12, weight: FontWeight.w700, color: const Color(0xFFD1D5DB))),
            const Spacer(),
            Text('$valor', style: alnText(12, weight: FontWeight.w900, color: cor)),
            Text(' / $max', style: alnText(12, color: kAlnTextSec)),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: (valor / max).clamp(0.0, 1.0),
            minHeight: 7,
            backgroundColor: kAlnBorder,
            valueColor: AlwaysStoppedAnimation(cor),
          ),
        ),
      ],
    );
  }
}

// ── Por que este pilar importa ────────────────────────────────────────────────

class _PorQue extends ConsumerWidget {
  final Pilar pilar;
  const _PorQue({required this.pilar});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vazio = (pilar.porque ?? '').trim().isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 1),
              child: Icon(Icons.favorite_rounded, size: 18, color: kAlnGold),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Por que esse pilar é tão importante de ser preservado em minha vida?',
                style: alnText(15, weight: FontWeight.w800, color: kAlnGold, spacing: -0.1),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Material(
          color: kAlnGold.withValues(alpha: 0.07),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: kAlnGold.withValues(alpha: 0.3)),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => _editar(context, ref),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      vazio ? 'Coloque sua resposta aqui...' : pilar.porque!,
                      style: alnText(
                        15,
                        color: vazio ? const Color(0xFF6B7280) : Colors.white,
                      ).copyWith(height: 1.55, fontStyle: vazio ? FontStyle.italic : null),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.edit_rounded, size: 16, color: kAlnTextSec),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _editar(BuildContext context, WidgetRef ref) async {
    final ctrl = TextEditingController(text: pilar.porque);
    final texto = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurfaceAlt,
        title: Text('Por que este pilar importa?', style: alnText(17, weight: FontWeight.w800)),
        content: SizedBox(
          width: 520,
          child: TextField(
            controller: ctrl,
            autofocus: true,
            minLines: 6,
            maxLines: 14,
            textCapitalization: TextCapitalization.sentences,
            style: alnText(14),
            decoration: alnInputDecoration(hint: 'Coloque sua resposta aqui...'),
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
    await _acao(
      context,
      ref,
      pilar.id,
      () => ref.read(alinhamentoRepositoryProvider).updatePilar(pilar.id, {'porque': texto.trim()}),
    );
  }
}

// ── Valores que este pilar honra (Valores & ID) ───────────────────────────────

class _ValoresDoPilar extends ConsumerWidget {
  final PilarDetalhe d;
  const _ValoresDoPilar({required this.d});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ligados = d.valores.where((v) => v.ligado).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('VALORES QUE ESTE PILAR HONRA', style: alnText(11, weight: FontWeight.w800, color: kAlnTextSec, spacing: 1.2)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final v in ligados)
              ActionChip(
                backgroundColor: kAlnSurface,
                side: const BorderSide(color: kAlnBorder),
                label: Text('${v.emoji ?? '💎'} ${v.nome}', style: alnText(12.5, weight: FontWeight.w600)),
                onPressed: () => context.push('/alinhamento/valores/${v.id}'),
              ),
            if (ligados.isEmpty)
              Text(
                d.valores.isEmpty
                    ? 'Cadastre seus valores em Valores & ID para ligá-los a este pilar.'
                    : 'Nenhum valor ligado a este pilar ainda.',
                style: alnText(12.5, color: kAlnTextSec),
              ),
            if (d.valores.isNotEmpty)
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: kAlnTextSec, padding: EdgeInsets.zero),
                icon: const Icon(Icons.add_link_rounded, size: 18),
                label: Text('Ligar valores', style: alnText(13, color: kAlnTextSec)),
                onPressed: () => _escolher(context, ref),
              ),
          ],
        ),
      ],
    );
  }

  Future<void> _escolher(BuildContext context, WidgetRef ref) async {
    final pid = d.pilar.id;
    final marcados = {for (final v in d.valores) if (v.ligado) v.id};
    final inicial = {...marcados};
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          backgroundColor: kAlnSurfaceAlt,
          title: Text('Valores que este pilar honra', style: alnText(17, weight: FontWeight.w800)),
          content: SizedBox(
            width: 420,
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final v in d.valores)
                  CheckboxListTile(
                    dense: true,
                    value: marcados.contains(v.id),
                    activeColor: kAlnPrimary,
                    title: Text('${v.emoji ?? '💎'} ${v.nome}', style: alnText(14)),
                    onChanged: (x) => setSt(() => x == true ? marcados.add(v.id) : marcados.remove(v.id)),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    final repo = ref.read(alinhamentoRepositoryProvider);
    await _acao(context, ref, pid, () async {
      for (final id in marcados.difference(inicial)) {
        await repo.linkValor(id, RefValor.pilar, pid);
      }
      for (final id in inicial.difference(marcados)) {
        await repo.linkValor(id, RefValor.pilar, pid, ligado: false);
      }
    });
  }
}

// ── Vision Board / Grandes Sonhos do pilar ────────────────────────────────────

class _VisoesDoPilar extends ConsumerWidget {
  final PilarDetalhe d;
  final bool grandesSonhos;
  const _VisoesDoPilar({required this.d, required this.grandesSonhos});

  bool _doGrupo(VisaoDoPilar v) => (v.tipo == TipoVisao.grandeSonho) == grandesSonhos;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pid = d.pilar.id;
    final conectadas = d.visoesConectadas.where(_doGrupo).toList();
    return AlnSubSecao(
      titulo: grandesSonhos ? 'Grandes Sonhos' : 'Vision Board',
      emoji: grandesSonhos ? '🚀' : '🌌',
      cor: grandesSonhos ? const Color(0xFFF472B6) : kAlnPrimary,
      pergunta: grandesSonhos
          ? 'Quais grandes sonhos nascem deste pilar?'
          : 'Quais visões mostram este pilar vivido em plenitude?',
      children: [
        for (final v in conectadas)
          InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: () async {
              await context.push('/alinhamento/visoes/${v.id}');
              ref.invalidate(pilarProvider(pid));
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(v.icone ?? (v.conquistada ? '🏆' : '✨'), style: const TextStyle(fontSize: 15)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(v.titulo, style: alnText(14.5, color: v.conquistada ? kAlnTextSec : Colors.white)),
                      ),
                      if (grandesSonhos && v.progressoPct != null)
                        Text(
                          '${v.progressoPct}%',
                          style: alnText(12, weight: FontWeight.w800, color: const Color(0xFFF472B6)),
                        ),
                      IconButton(
                        tooltip: 'Desconectar do pilar',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.link_off_rounded, size: 16, color: kAlnTextSec),
                        onPressed: () => _acao(
                          context,
                          ref,
                          pid,
                          () => ref.read(alinhamentoRepositoryProvider).conectarPilar(v.id, null),
                        ),
                      ),
                    ],
                  ),
                  if (grandesSonhos && v.progressoPct != null)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: v.progressoPct! / 100,
                        minHeight: 4,
                        backgroundColor: kAlnBorder,
                        valueColor: const AlwaysStoppedAnimation(Color(0xFFF472B6)),
                      ),
                    ),
                ],
              ),
            ),
          ),
        Wrap(
          spacing: 4,
          children: [
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: kAlnTextSec, padding: EdgeInsets.zero),
              icon: const Icon(Icons.add_link_rounded, size: 18),
              label: Text(
                grandesSonhos ? 'Conectar grande sonho' : 'Conectar visão',
                style: alnText(13.5, color: kAlnTextSec),
              ),
              onPressed: () => _conectar(context, ref),
            ),
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: kAlnTextSec, padding: const EdgeInsets.only(left: 8)),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text('Criar', style: alnText(13.5, color: kAlnTextSec)),
              onPressed: () async {
                final tipo = grandesSonhos ? TipoVisao.grandeSonho : TipoVisao.idPessoal;
                await context.push('/alinhamento/visoes/nova?tipo=${tipo.api}&pilar=$pid');
                ref.invalidate(pilarProvider(pid));
              },
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _conectar(BuildContext context, WidgetRef ref) async {
    final pid = d.pilar.id;
    final disponiveis = d.todasVisoes.where((v) => _doGrupo(v) && v.pillarId != pid).toList();
    final escolhida = await showModalBottomSheet<VisaoDoPilar>(
      context: context,
      backgroundColor: kAlnSurfaceAlt,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                grandesSonhos ? 'Conectar grande sonho' : 'Conectar visão',
                style: alnText(16, weight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              if (disponiveis.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'Nenhuma disponível. Use "Criar" para adicionar uma nova direto neste pilar.',
                    style: alnText(13, color: kAlnTextSec),
                  ),
                )
              else
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final v in disponiveis)
                        ListTile(
                          leading: Text(v.icone ?? '✨', style: const TextStyle(fontSize: 20)),
                          title: Text(v.titulo, style: alnText(14, weight: FontWeight.w600)),
                          subtitle: Text(
                            v.pillarId != null ? '${v.tipo.label} · está em outro pilar (será movida)' : v.tipo.label,
                            style: alnText(11.5, color: kAlnTextSec),
                          ),
                          onTap: () => Navigator.pop(ctx, v),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (escolhida == null || !context.mounted) return;
    await _acao(context, ref, pid, () => ref.read(alinhamentoRepositoryProvider).conectarPilar(escolhida.id, pid));
  }
}

// ── Tópicos ───────────────────────────────────────────────────────────────────

class _Topicos extends ConsumerWidget {
  final PilarDetalhe d;
  const _Topicos({required this.d});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(alinhamentoRepositoryProvider);
    final pid = d.pilar.id;
    return AlnSubSecao(
      titulo: 'Tópicos',
      emoji: '🗂️',
      cor: _cTopicos,
      pergunta: 'Assuntos e áreas que compõem este pilar (ex.: sono, alimentação, treino).',
      children: [
        for (final t in d.topicos)
          AlnLinha(
            lead: AlnLinha.bullet,
            texto: t.texto,
            onTap: () async {
              final r = await alnEditarTexto(context, titulo: 'Tópico', texto: t.texto);
              if (r == null || !context.mounted) return;
              await _acao(
                context,
                ref,
                pid,
                () => r.isEmpty ? repo.removePilarItem(t.id) : repo.updatePilarItem(t.id, r),
              );
            },
          ),
        AlnAddField(hint: 'Novo tópico', onAdd: (txt) => _acao(context, ref, pid, () => repo.addPilarItem(pid, txt))),
      ],
    );
  }
}
