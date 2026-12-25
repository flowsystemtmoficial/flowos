import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:flow_os/core/widgets/flow_error_view.dart';

import '../data/bu_odisseia_io.dart';
import '../data/meses.dart' show AnoRegistro;
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'infra_workspace_config.dart';
import 'odisseia_alvos_dialog.dart';

/// Ano e trimestre (0 = ano todo) escolhidos; valem para os quatro itens do grupo Estratégia.
final _anoEstrategiaProvider = StateProvider<int>(
  (ref) => DateTime.now().year.clamp(kOdisseiaBuAnoInicio, kOdisseiaBuAnoInicio + kOdisseiaBuAnos - 1),
);
final _trimestreEstrategiaProvider = StateProvider<int>((ref) => 0);

/// Cores dos produtos; a Odisseia Geral usa a cor da infra.
const _coresProduto = [Color(0xFFA78BFA), Color(0xFF2DD4BF), Color(0xFFFB923C)];

/// Visual de cada tipo de alvo (chaves de [kOdisseiaAlvos]).
const _visualAlvo = <String, (IconData, Color, String)>{
  'objetivos': (Icons.flag_rounded, Color(0xFFF472B6), 'Para onde vamos'),
  'metas': (Icons.track_changes_rounded, kAlnGold, 'Como medimos que chegamos'),
  'projetos': (Icons.rocket_launch_rounded, Color(0xFF34D399), 'O que construímos para chegar'),
};

/// Uma Odisseia (Geral ou de um produto) no ano escolhido.
class _Escopo {
  final String produto;
  final String nome;
  final Color cor;
  final OdisseiaChave chave;
  final AsyncValue<AnoRegistro> ano;
  const _Escopo(this.produto, this.nome, this.cor, this.chave, this.ano);

  /// Nulo enquanto não carregou (ou falhou): assim nada é editado em cima de dados desconhecidos.
  Map<String, dynamic>? get temas => ano.hasError ? null : ano.valueOrNull?.m('temasTrimestres');

  List<String> alvos(String tipo, int trimestre) => odisseiaAlvos(temas ?? const {}, tipo, trimestre);

  String tema(int trimestre) => '${temas?['$trimestre'] ?? ''}';

  int total(String tipo, List<int> trimestres) => trimestres.fold(0, (s, t) => s + alvos(tipo, t).length);
}

/// Sala de estratégia: Objetivos, Metas e Projetos Alvo das Odisseias da infra (Geral + produtos).
/// [tipo] nulo é a visão geral; senão é uma chave de [kOdisseiaAlvos].
class EstrategiaScreen extends ConsumerWidget {
  final String? tipo;
  const EstrategiaScreen({super.key, this.tipo});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cfg = InfraWorkspaceScope.of(context);
    final ano = ref.watch(_anoEstrategiaProvider);
    final trimestre = ref.watch(_trimestreEstrategiaProvider);
    final trimestres = trimestre == 0 ? const [1, 2, 3, 4] : [trimestre];

    final fontes = [('', 'Geral'), for (final (seg, nome) in cfg.odisseiaProducts) (seg, '${cfg.label} $nome')];
    final escopos = [
      for (final (i, (produto, nome)) in fontes.indexed)
        () {
          final chave = (ano: ano, bu: cfg.key, produto: produto);
          final cor = i == 0 ? cfg.accent : _coresProduto[(i - 1) % _coresProduto.length];
          return _Escopo(produto, nome, cor, chave, ref.watch(anoOdisseiaProvider(chave)));
        }(),
    ];

    final titulo = tipo == null ? 'Estratégia' : kOdisseiaAlvos.firstWhere((a) => a.$1 == tipo).$2;
    final falhas = [for (final e in escopos) if (e.ano.hasError) e];

    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.infraIa),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('$titulo · ${cfg.label}', style: alnText(20, weight: FontWeight.w800, spacing: -0.4)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Hero(titulo: titulo, tipo: tipo, escopos: escopos, ano: ano, trimestre: trimestre),
                  if (escopos.any((e) => e.ano.isLoading))
                    const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator()),
                  for (final e in falhas) ...[
                    const SizedBox(height: 12),
                    Text('Não foi possível carregar: ${e.nome}', style: alnText(13, color: kAlnTextSec)),
                    FlowErrorView(
                      error: e.ano.error!,
                      onRetry: () => ref.invalidate(anoOdisseiaProvider(e.chave)),
                      compact: true,
                    ),
                  ],
                  const SizedBox(height: 20),
                  if (tipo == null)
                    ..._visaoGeral(context, ref, escopos, trimestres)
                  else
                    ..._porTipo(context, ref, tipo!, escopos, ano, trimestres),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Visão geral ──

  List<Widget> _visaoGeral(BuildContext context, WidgetRef ref, List<_Escopo> escopos, List<int> trimestres) {
    final base = infraPath(context, 'estrategia');
    return [
      LayoutBuilder(
        builder: (context, c) {
          final largo = c.maxWidth >= 820;
          final pilares = [
            for (final (tipo, rotulo) in kOdisseiaAlvos)
              _Pilar(
                tipo: tipo,
                rotulo: rotulo,
                escopos: escopos,
                trimestres: trimestres,
                onTap: () => context.go('$base/$tipo'),
              ),
          ];
          if (!largo) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, p) in pilares.indexed) ...[
                  if (i > 0) const Icon(Icons.keyboard_arrow_down_rounded, color: kAlnTextSec),
                  p,
                ],
              ],
            );
          }
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, p) in pilares.indexed) ...[
                  if (i > 0)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6),
                      child: Icon(Icons.chevron_right_rounded, color: kAlnTextSec),
                    ),
                  Expanded(child: p),
                ],
              ],
            ),
          );
        },
      ),
      const SizedBox(height: 28),
      Text('Mapa dos trimestres', style: alnText(18, weight: FontWeight.w800, spacing: -0.3)),
      const SizedBox(height: 4),
      Text('Toque em um número para abrir a lista. Zero marca o que ainda falta definir.', style: alnText(13, color: kAlnTextSec)),
      for (final t in trimestres) ...[
        const SizedBox(height: 16),
        _CabecalhoTrimestre(trimestre: t, tema: escopos.first.tema(t)),
        const SizedBox(height: 10),
        _Colunas(
          children: [
            for (final e in escopos)
              _Cartao(
                escopo: e,
                trimestre: t,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (tipo, rotulo) in kOdisseiaAlvos)
                      _Contador(
                        rotulo: rotulo,
                        valor: e.temas == null ? null : e.alvos(tipo, t).length,
                        cor: _visualAlvo[tipo]!.$2,
                        onTap: () {
                          ref.read(_trimestreEstrategiaProvider.notifier).state = t;
                          context.go('$base/$tipo');
                        },
                      ),
                  ],
                ),
              ),
          ],
        ),
      ],
    ];
  }

  // ── Objetivos / Metas / Projetos Alvo ──

  List<Widget> _porTipo(
    BuildContext context,
    WidgetRef ref,
    String tipo,
    List<_Escopo> escopos,
    int ano,
    List<int> trimestres,
  ) {
    final rotulo = kOdisseiaAlvos.firstWhere((a) => a.$1 == tipo).$2;
    final (icone, cor, _) = _visualAlvo[tipo]!;
    return [
      for (final t in trimestres) ...[
        _CabecalhoTrimestre(trimestre: t, tema: escopos.first.tema(t)),
        const SizedBox(height: 10),
        _Colunas(
          children: [
            for (final e in escopos)
              _Cartao(
                escopo: e,
                trimestre: t,
                onEditar: e.temas == null ? null : () => _editar(context, ref, e, tipo, rotulo, ano, t),
                child: e.temas == null
                    ? Text(e.ano.hasError ? 'Indisponível' : 'Carregando…', style: alnText(13, color: kAlnTextSec))
                    : e.alvos(tipo, t).isEmpty
                        ? Column(
                            children: [
                              Icon(icone, color: cor.withValues(alpha: 0.45), size: 30),
                              const SizedBox(height: 6),
                              Text('Nada definido neste trimestre', style: alnText(13, color: kAlnTextSec)),
                              const SizedBox(height: 8),
                              FilledButton.tonalIcon(
                                onPressed: () => _editar(context, ref, e, tipo, rotulo, ano, t),
                                icon: const Icon(Icons.add_rounded, size: 16),
                                label: const Text('Definir'),
                              ),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final (i, texto) in e.alvos(tipo, t).indexed) _Item(numero: i + 1, texto: texto, cor: cor),
                            ],
                          ),
              ),
          ],
        ),
        const SizedBox(height: 24),
      ],
    ];
  }

  Future<void> _editar(
    BuildContext context,
    WidgetRef ref,
    _Escopo e,
    String tipo,
    String rotulo,
    int ano,
    int trimestre,
  ) async {
    final cfg = InfraWorkspaceScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final linhas = await editarAlvosOdisseia(
      context,
      titulo: '$rotulo · ${e.nome} · $trimestreº Trimestre ($ano)',
      atuais: e.alvos(tipo, trimestre),
    );
    if (linhas == null || !context.mounted) return;
    try {
      await salvarOdisseia(
        ref,
        OdisseiaEscopo(key: cfg.key, produto: e.produto, titulo: e.nome),
        'salvarEstrategiaTrimestre',
        {'ano': ano, 'trimestre': trimestre, tipo: linhas},
      );
      if (context.mounted) ref.invalidate(anoOdisseiaProvider(e.chave));
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('Não foi possível salvar. Tente novamente.')));
    }
  }
}

/// Topo: título, tema e direção do ano (Odisseia Geral), filtros e legenda dos escopos.
class _Hero extends ConsumerWidget {
  final String titulo;
  final String? tipo;
  final List<_Escopo> escopos;
  final int ano;
  final int trimestre;
  const _Hero({required this.titulo, required this.tipo, required this.escopos, required this.ano, required this.trimestre});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final geral = escopos.first;
    final tema = geral.ano.valueOrNull?.s('palavra') ?? '';
    final direcao = '${geral.temas?['dir_ano'] ?? ''}';
    final cor = tipo == null ? geral.cor : _visualAlvo[tipo]!.$2;
    final icone = tipo == null ? Icons.flag_rounded : _visualAlvo[tipo]!.$1;
    final trimestres = trimestre == 0 ? const [1, 2, 3, 4] : [trimestre];

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: cor.withValues(alpha: 0.4)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [cor.withValues(alpha: 0.30), kAlnSurface, kAlnBackground],
        ),
        boxShadow: [BoxShadow(color: cor.withValues(alpha: 0.18), blurRadius: 40, offset: const Offset(0, 16))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: cor.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(14)),
                child: Icon(icone, color: cor, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tipo == null ? 'Sala de Estratégia' : titulo, style: alnText(28, weight: FontWeight.w900, spacing: -0.8)),
                    Text(
                      tipo == null ? 'Objetivos, metas e projetos de todas as Odisseias' : _visualAlvo[tipo]!.$3,
                      style: alnText(13.5, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (tema.isNotEmpty || direcao.isNotEmpty) ...[
            const SizedBox(height: 18),
            if (tema.isNotEmpty) Text('$ano · $tema', style: alnText(18, weight: FontWeight.w800, color: cor)),
            if (direcao.isNotEmpty) Text(direcao, style: alnText(14)),
          ],
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var a = kOdisseiaBuAnoInicio; a < kOdisseiaBuAnoInicio + kOdisseiaBuAnos; a++)
                ChoiceChip(
                  label: Text('$a'),
                  selected: a == ano,
                  onSelected: (_) => ref.read(_anoEstrategiaProvider.notifier).state = a,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var t = 0; t <= 4; t++)
                ChoiceChip(
                  label: Text(t == 0 ? 'Ano todo' : '$tº tri'),
                  selected: t == trimestre,
                  onSelected: (_) => ref.read(_trimestreEstrategiaProvider.notifier).state = t,
                ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final e in escopos)
                AlnPill(
                  label: tipo == null || e.temas == null ? e.nome : '${e.nome} · ${e.total(tipo!, trimestres)}',
                  color: e.cor,
                  icon: e.produto.isEmpty ? Icons.public_rounded : Icons.layers_rounded,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Um dos três pilares da visão geral, com o total e a divisão por escopo.
class _Pilar extends StatelessWidget {
  final String tipo;
  final String rotulo;
  final List<_Escopo> escopos;
  final List<int> trimestres;
  final VoidCallback onTap;
  const _Pilar({required this.tipo, required this.rotulo, required this.escopos, required this.trimestres, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final (icone, cor, frase) = _visualAlvo[tipo]!;
    final total = escopos.fold(0, (s, e) => s + e.total(tipo, trimestres));
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: cor.withValues(alpha: 0.45)),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [cor.withValues(alpha: 0.18), kAlnSurface],
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icone, color: cor, size: 22),
                  const SizedBox(width: 8),
                  Expanded(child: Text(rotulo, style: alnText(16, weight: FontWeight.w800))),
                  Icon(Icons.arrow_forward_rounded, color: cor, size: 18),
                ],
              ),
              const SizedBox(height: 8),
              Text('$total', style: alnText(46, weight: FontWeight.w900, color: cor, spacing: -2)),
              Text(frase, style: alnText(12.5, color: kAlnTextSec)),
              const SizedBox(height: 12),
              for (final e in escopos)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    children: [
                      Icon(Icons.circle, size: 8, color: e.cor),
                      const SizedBox(width: 8),
                      Expanded(child: Text(e.nome, style: alnText(12.5))),
                      Text(e.temas == null ? '—' : '${e.total(tipo, trimestres)}', style: alnText(13, weight: FontWeight.w800)),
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

class _CabecalhoTrimestre extends StatelessWidget {
  final int trimestre;
  final String tema;
  const _CabecalhoTrimestre({required this.trimestre, required this.tema});

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Text('$trimestreº Trimestre', style: alnText(16, weight: FontWeight.w800)),
          const SizedBox(width: 10),
          if (tema.isNotEmpty)
            Flexible(child: Text(tema, style: alnText(13.5, color: kAlnTextSec), overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 12),
          const Expanded(child: Divider(color: kAlnBorder)),
        ],
      );
}

/// Uma coluna por escopo no computador; empilhadas no celular.
class _Colunas extends StatelessWidget {
  final List<Widget> children;
  const _Colunas({required this.children});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) {
          final colunas = c.maxWidth >= 820 ? children.length : 1;
          final largura = (c.maxWidth - 12 * (colunas - 1)) / colunas;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [for (final child in children) SizedBox(width: largura, child: child)],
          );
        },
      );
}

/// Cartão de um escopo em um trimestre, com atalho para a Odisseia de origem.
class _Cartao extends StatelessWidget {
  final _Escopo escopo;
  final int trimestre;
  final VoidCallback? onEditar;
  final Widget child;
  const _Cartao({required this.escopo, required this.trimestre, required this.child, this.onEditar});

  @override
  Widget build(BuildContext context) {
    final tema = escopo.tema(trimestre);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: escopo.cor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(height: 3, color: escopo.cor),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 4, 0),
            child: Row(
              children: [
                Expanded(child: Text(escopo.nome, style: alnText(13.5, weight: FontWeight.w800, color: escopo.cor))),
                if (onEditar != null)
                  IconButton(tooltip: 'Editar', icon: const Icon(Icons.edit_outlined, size: 16, color: kAlnTextSec), onPressed: onEditar),
                IconButton(
                  tooltip: 'Abrir na Odisseia',
                  icon: const Icon(Icons.explore_outlined, size: 16, color: kAlnTextSec),
                  onPressed: () => context.go(
                    infraPath(context, escopo.produto.isEmpty ? 'odisseia' : 'odisseia/${escopo.produto}'),
                  ),
                ),
              ],
            ),
          ),
          if (tema.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Text(tema, style: alnText(12.5, color: kAlnTextSec)),
            ),
          Padding(padding: const EdgeInsets.fromLTRB(14, 10, 14, 14), child: child),
        ],
      ),
    );
  }
}

class _Item extends StatelessWidget {
  final int numero;
  final String texto;
  final Color cor;
  const _Item({required this.numero, required this.texto, required this.cor});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: cor.withValues(alpha: 0.09), borderRadius: BorderRadius.circular(10)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$numero', style: alnText(13, weight: FontWeight.w900, color: cor)),
            const SizedBox(width: 10),
            Expanded(child: Text(texto, style: alnText(13.5))),
          ],
        ),
      );
}

/// Contagem de um tipo de alvo na matriz; [valor] nulo = ainda não carregou.
class _Contador extends StatelessWidget {
  final String rotulo;
  final int? valor;
  final Color cor;
  final VoidCallback onTap;
  const _Contador({required this.rotulo, required this.valor, required this.cor, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final vazio = valor == 0;
    final tom = vazio ? const Color(0xFFF87171) : cor;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: tom.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: tom.withValues(alpha: 0.3)),
        ),
        child: Text('${valor ?? '—'}  $rotulo', style: alnText(12.5, weight: FontWeight.w700, color: tom)),
      ),
    );
  }
}
