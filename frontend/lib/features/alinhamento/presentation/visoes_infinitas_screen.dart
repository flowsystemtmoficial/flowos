import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/visoes_infinitas.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'piramide_screen.dart' show corScore;

const kCorVi = Color(0xFF38BDF8);

void invalidarVi(WidgetRef ref) {
  ref.invalidate(visoesInfinitasProvider);
  ref.invalidate(yinYangProvider);
  ref.invalidate(horizontesProvider);
  ref.invalidate(zonaProvider);
  ref.invalidate(governantesProvider);
  ref.invalidate(visionBoardProvider);
}

Future<void> _run(BuildContext context, WidgetRef ref, Future<void> Function() fn) async {
  try {
    await fn();
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
  }
  invalidarVi(ref);
}

/// Horizonte 7 · As 3 Visões Infinitas.
class VisoesInfinitasScreen extends ConsumerWidget {
  const VisoesInfinitasScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('👁️ As 3 Visões Infinitas', style: alnText(18, weight: FontWeight.w800)),
      ),
      body: ref
          .watch(visoesInfinitasProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
            error: (e, _) => Center(
              child: Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
            ),
            data: (d) => RefreshIndicator(
              color: kAlnPrimary,
              onRefresh: () async => invalidarVi(ref),
              child: ListView(
                padding: const EdgeInsets.only(bottom: 60),
                children: [
                  AlnCentro(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Horizonte 7 · Legado, experiências de vida e transformação pessoal',
                          style: alnText(13, color: kAlnTextSec),
                        ),
                        const SizedBox(height: 10),
                        const AlnCitacao(
                          'Uma visão infinita é infinita por uma razão: se você não puder continuar sua jornada, alguém vai continuar por você. '
                          'Ela é intrínseca, não relativa — desejada pelo seu valor, não pela posição em relação aos outros.',
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${d.definidas}/3 definidas${d.sonhosSemVisao > 0 ? ' · ${d.sonhosSemVisao} sonho(s) sem visão infinita' : ''}',
                                style: alnText(13, weight: FontWeight.w700),
                              ),
                            ),
                            Text(
                              '${d.score}%',
                              style: alnText(22, weight: FontWeight.w900, color: corScore(d.score)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        for (final v in d.visoes) ...[_VisaoCard(v: v, d: d), const SizedBox(height: 12)],
                        const SizedBox(height: 10),
                        const AlnSecaoTitulo(
                          titulo: 'Os 5 Pilares da Visão Infinita',
                          emoji: '🏛️',
                          cor: kCorVi,
                          fontSize: 17,
                        ),
                        const SizedBox(height: 8),
                        for (final p in d.pilaresInfo)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text('${p.emoji} ${p.titulo}: ${p.dica}', style: alnText(12.5, color: kAlnTextSec)),
                          ),
                        const SizedBox(height: 10),
                        const AlnCitacao(
                          'A preocupação do mestre é com o alinhamento da sua visão com os seus valores pessoais. '
                          'Quando algo é o certo a se fazer, você simplesmente sabe — você sente.',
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

class _VisaoCard extends ConsumerWidget {
  final VisaoInfinita v;
  final VisoesInfinitasDados d;
  const _VisaoCard({required this.v, required this.d});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cor = corScore(v.score);
    final m = v.movimento;
    return Material(
      color: kAlnSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: cor.withValues(alpha: 0.45)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () async {
          await context.push('/alinhamento/visoes-infinitas/${v.id}');
          invalidarVi(ref);
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(v.emoji, style: const TextStyle(fontSize: 24)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(v.titulo, style: alnText(16, weight: FontWeight.w900)),
                  ),
                  Text(
                    '${v.score}%',
                    style: alnText(16, weight: FontWeight.w900, color: cor),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                (v.declaracao ?? '').isEmpty ? v.pergunta : v.declaracao!,
                style: alnText(
                  13.5,
                  color: (v.declaracao ?? '').isEmpty ? kAlnTextSec : Colors.white,
                ).copyWith(height: 1.4),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final p in d.pilaresInfo)
                    Text('${p.emoji}${v.pilares[p.chave]?.emoji ?? '⚪'}', style: const TextStyle(fontSize: 13)),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '🚀 ${v.sonhos.length} sonho(s) · movimento 90 dias: ${m['metasAtingidas90'] ?? 0} meta(s), '
                '${(m['conquistas90'] ?? 0) + (m['vitorias90'] ?? 0)} conquista(s)/vitória(s)',
                style: alnText(11.5, color: kAlnTextSec),
              ),
              if (v.alertas.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(v.alertas.first, style: alnText(11.5, color: const Color(0xFFE8913A))),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Página de uma visão infinita: declaração, 5 pilares, testes, contribuintes × beneficiários,
/// valores/IDs (alinhamento do mestre), bastão, sentimento e os sonhos que são seus passos.
class VisaoInfinitaDetailScreen extends ConsumerWidget {
  final String viId;
  const VisaoInfinitaDetailScreen({super.key, required this.viId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dados = ref.watch(visoesInfinitasProvider);
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: dados.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        error: (e, _) => Center(
          child: Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
        ),
        data: (d) {
          final v = d.visao(viId);
          if (v == null) {
            return Center(
              child: Text('Visão não encontrada.', style: alnText(14, color: kAlnTextSec)),
            );
          }
          return _Pagina(v: v, d: d);
        },
      ),
    );
  }
}

class _Pagina extends ConsumerWidget {
  final VisaoInfinita v;
  final VisoesInfinitasDados d;
  const _Pagina({required this.v, required this.d});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(alinhamentoRepositoryProvider);
    Future<void> salvar(Map<String, dynamic> dados) => _run(context, ref, () => repo.salvarVisaoInfinita(v.id, dados));

    Widget campo(String titulo, String? valor, String vazio, String chave) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            final t = await alnEditarTexto(context, titulo: titulo, texto: valor ?? '');
            if (t != null) await salvar({chave: t});
          },
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo.toUpperCase(),
                  style: alnText(10.5, weight: FontWeight.w900, color: kCorVi, spacing: 1.1),
                ),
                const SizedBox(height: 4),
                Text(
                  (valor ?? '').isEmpty ? vazio : valor!,
                  style: alnText(
                    13.5,
                    color: (valor ?? '').isEmpty ? kAlnTextSec : Colors.white,
                  ).copyWith(height: 1.45),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    Widget pergunta(InfoPilarVi p) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${p.emoji} ${p.titulo}', style: alnText(14, weight: FontWeight.w800)),
          Text(p.dica, style: alnText(12, color: kAlnTextSec)),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            children: [
              for (final r in RespostaPilar.values)
                ChoiceChip(
                  selected: v.pilares[p.chave] == r,
                  onSelected: (s) => salvar({
                    'pilares': {p.chave: s ? r.api : null},
                  }),
                  label: Text('${r.emoji} ${r.label}'),
                  visualDensity: VisualDensity.compact,
                  showCheckmark: false,
                ),
            ],
          ),
        ],
      ),
    );

    Widget chips(List<OpcaoVi> opcoes, List<String> ligados, String refTipo, String vazio) => opcoes.isEmpty
        ? Text(vazio, style: alnText(12, color: kAlnTextSec))
        : Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final o in opcoes)
                FilterChip(
                  selected: ligados.contains(o.id),
                  label: Text('${o.destaque ? '⭐ ' : ''}${o.emoji ?? ''} ${o.titulo}'.trim()),
                  labelStyle: alnText(
                    12,
                    weight: FontWeight.w600,
                    color: ligados.contains(o.id) ? Colors.white : kAlnTextSec,
                  ),
                  selectedColor: kAlnPrimary.withValues(alpha: 0.35),
                  backgroundColor: kAlnSurface,
                  showCheckmark: false,
                  onSelected: (s) => _run(context, ref, () => repo.linkVisaoInfinita(v.id, refTipo, o.id, ligado: s)),
                ),
            ],
          );

    final m = v.movimento;
    final semVisao = d.sonhos.where((s) => s.visaoInfinitaId == null).toList();
    return ListView(
      padding: const EdgeInsets.only(bottom: 60),
      children: [
        AlnCentro(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(v.emoji, style: const TextStyle(fontSize: 34)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(v.titulo, style: alnText(26, weight: FontWeight.w900, spacing: -0.5)),
                  ),
                  Text(
                    '${v.score}%',
                    style: alnText(22, weight: FontWeight.w900, color: corScore(v.score)),
                  ),
                ],
              ),
              Text(v.pergunta, style: alnText(13, color: kAlnTextSec)),
              const SizedBox(height: 14),
              campo('Declaração', v.declaracao, 'Afirmativa e otimista: a causa que nunca termina.', 'declaracao'),
              campo(
                'Por que é intrínseca',
                v.intrinseca,
                'Se ninguém soubesse, você ainda buscaria? Por quê?',
                'intrinseca',
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: campo(
                      'Contribuintes',
                      v.contribuintes,
                      'Quem dá ideias, trabalho ou recursos?',
                      'contribuintes',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: campo('Beneficiários', v.beneficiarios, 'Quem recebe o benefício?', 'beneficiarios')),
                ],
              ),
              const SizedBox(height: 14),
              const AlnSecaoTitulo(titulo: 'Os 5 Pilares', emoji: '🏛️', cor: kCorVi, fontSize: 18),
              const SizedBox(height: 10),
              for (final p in d.pilaresInfo) pergunta(p),
              const SizedBox(height: 6),
              const AlnSecaoTitulo(titulo: 'Testes', emoji: '🧪', cor: kCorVi, fontSize: 18),
              const SizedBox(height: 10),
              for (final p in d.testesInfo) pergunta(p),
              const SizedBox(height: 14),
              const AlnSecaoTitulo(titulo: 'Alinhamento do mestre', emoji: '🧭', cor: kCorVi, fontSize: 18),
              const SizedBox(height: 6),
              Text(
                'Valores que esta visão honra (⭐ = topo da hierarquia)',
                style: alnText(13, weight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              chips(d.valores, v.valores, 'valor', 'Cadastre seus valores em Valores & ID.'),
              const SizedBox(height: 12),
              Text('IDs que encarnam esta visão', style: alnText(13, weight: FontWeight.w700)),
              const SizedBox(height: 6),
              chips(d.identidades, v.identidades, 'identidade', 'Crie um ID Pessoal.'),
              const SizedBox(height: 12),
              Text('❤️ Sinto profundamente que é a coisa certa?', style: alnText(13, weight: FontWeight.w700)),
              const SizedBox(height: 6),
              SentimentoChips(v: v),
              const SizedBox(height: 18),
              const AlnSecaoTitulo(titulo: 'Passar o bastão', emoji: '🏃', cor: kCorVi, fontSize: 18),
              const SizedBox(height: 6),
              Text(
                'Se você não puder continuar, quem continuaria por você? (⭐ = True Fan)',
                style: alnText(12.5, color: kAlnTextSec),
              ),
              const SizedBox(height: 6),
              chips(d.pessoas, v.pessoas, 'pessoa', 'Cadastre suas pessoas importantes em Pessoas.'),
              const SizedBox(height: 18),
              const AlnSecaoTitulo(titulo: 'Grandes sonhos (passos finitos)', emoji: '🚀', cor: kCorVi, fontSize: 18),
              const SizedBox(height: 6),
              Text(
                'Movimento em 90 dias: ${m['sonhosAtivos'] ?? 0} sonho(s) ativo(s) · ${m['sonhosConquistados'] ?? 0} conquistado(s) · '
                '${m['metasAtingidas90'] ?? 0} meta(s) atingida(s) · ${(m['conquistas90'] ?? 0) + (m['vitorias90'] ?? 0)} conquista(s)/vitória(s)',
                style: alnText(12.5, weight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              for (final s in v.sonhos)
                AlnLinha(
                  lead: Text(s.icone ?? '🚀', style: const TextStyle(fontSize: 15)),
                  texto: '${s.titulo}${s.conquistado ? ' 🏆' : ''}',
                  onTap: () => context.push('/alinhamento/visoes/${s.id}'),
                  trailing: IconButton(
                    tooltip: 'Desligar',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.link_off_rounded, size: 16, color: kAlnTextSec),
                    onPressed: () => _run(context, ref, () => repo.ligarSonhoVisaoInfinita(s.id, null)),
                  ),
                ),
              if (semVisao.isNotEmpty)
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final s in semVisao)
                      ActionChip(
                        avatar: const Icon(Icons.add_rounded, size: 14),
                        label: Text('${s.emoji ?? '🚀'} ${s.titulo}'),
                        labelStyle: alnText(12, color: kAlnTextSec),
                        backgroundColor: kAlnSurface,
                        onPressed: () => _run(context, ref, () => repo.ligarSonhoVisaoInfinita(s.id, v.id)),
                      ),
                  ],
                ),
              if (v.alertas.isNotEmpty) ...[
                const SizedBox(height: 18),
                for (final a in v.alertas)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(a, style: alnText(12.5, color: const Color(0xFFE8913A))),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// "Sinto profundamente que é a coisa certa?" (1–5) para uma visão infinita.
class SentimentoChips extends ConsumerWidget {
  final VisaoInfinita v;
  const SentimentoChips({super.key, required this.v});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Wrap(
    spacing: 4,
    children: [
      for (var n = 1; n <= 5; n++)
        ChoiceChip(
          selected: v.sentimento == n,
          onSelected: (s) => _run(
            context,
            ref,
            () => ref.read(alinhamentoRepositoryProvider).salvarVisaoInfinita(v.id, {'sentimento': s ? n : null}),
          ),
          label: Text('$n'),
          visualDensity: VisualDensity.compact,
          showCheckmark: false,
        ),
    ],
  );
}

/// Bloco para as revisões de ciclo e de ano: o sentimento de cada visão infinita.
class SentimentoVisoesSecao extends ConsumerWidget {
  const SentimentoVisoesSecao({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(visoesInfinitasProvider).value;
    if (d == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('👁️ As 3 Visões Infinitas', style: alnText(17, weight: FontWeight.w800)),
        Text(
          'Sinto profundamente que estou focando minha energia na coisa certa? (1–5)',
          style: alnText(12.5, color: kAlnTextSec),
        ),
        const SizedBox(height: 8),
        for (final v in d.visoes)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${v.emoji} ${v.titulo}${(v.declaracao ?? '').isNotEmpty ? ' — ${v.declaracao}' : ''}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: alnText(13, weight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                SentimentoChips(v: v),
              ],
            ),
          ),
      ],
    );
  }
}

/// Resumo das 3 visões (para Valores & ID, no lugar do antigo campo único).
class VisoesInfinitasResumoCard extends ConsumerWidget {
  const VisoesInfinitasResumoCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(visoesInfinitasProvider).value;
    return Material(
      color: kAlnSurface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          await context.push('/alinhamento/visoes-infinitas');
          invalidarVi(ref);
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '👁️ AS 3 VISÕES INFINITAS',
                      style: alnText(11, weight: FontWeight.w900, color: kCorVi, spacing: 1.1),
                    ),
                  ),
                  if (d != null)
                    Text(
                      '${d.score}%',
                      style: alnText(13, weight: FontWeight.w900, color: corScore(d.score)),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              if (d == null)
                Text('Legado · Experiências de vida · Transformação pessoal', style: alnText(13.5, color: kAlnTextSec))
              else
                for (final v in d.visoes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text(
                      '${v.emoji} ${v.titulo}: ${(v.declaracao ?? '').isEmpty ? 'a definir' : v.declaracao}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: alnText(13, color: (v.declaracao ?? '').isEmpty ? kAlnTextSec : Colors.white),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
