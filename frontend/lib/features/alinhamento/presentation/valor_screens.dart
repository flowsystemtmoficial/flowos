import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/valores.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'governantes_screen.dart' show editarDharma, invalidarValores, kCorValores, kCoresCategoria;
import 'package:flow_os/core/widgets/flow_error_view.dart';

/// Página de um valor: "Eu valorizo X porque…", grupo, fim/meio, origem da história, dia da mudança
/// e o que no plano honra este valor (IDs, sonhos, metas, projetos, pilares).
class ValorDetailScreen extends ConsumerWidget {
  final String valorId;
  const ValorDetailScreen({super.key, required this.valorId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = ref.watch(governantesProvider);
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            tooltip: 'Excluir valor',
            icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFF87171)),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  backgroundColor: kAlnSurfaceAlt,
                  title: Text('Excluir este valor?', style: alnText(17, weight: FontWeight.w800)),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Excluir', style: TextStyle(color: Color(0xFFF87171))),
                    ),
                  ],
                ),
              );
              if (ok != true) return;
              await ref.read(alinhamentoRepositoryProvider).removeValor(valorId);
              invalidarValores(ref);
              if (context.mounted) context.pop();
            },
          ),
        ],
      ),
      body: g.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(governantesProvider)),
        data: (g) {
          final v = g.valor(valorId);
          if (v == null) {
            return Center(
              child: Text('Valor não encontrado.', style: alnText(14, color: kAlnTextSec)),
            );
          }
          return _ValorForm(key: ValueKey(v.id), v: v, g: g);
        },
      ),
    );
  }
}

class _ValorForm extends ConsumerStatefulWidget {
  final Valor v;
  final Governantes g;
  const _ValorForm({super.key, required this.v, required this.g});

  @override
  ConsumerState<_ValorForm> createState() => _ValorFormState();
}

class _ValorFormState extends ConsumerState<_ValorForm> {
  late final _nome = TextEditingController(text: widget.v.nome);
  late final _emoji = TextEditingController(text: widget.v.emoji);
  late final _porque = TextEditingController(text: widget.v.porque);
  late final _origem = TextEditingController(text: widget.v.origem);
  late final _dia = TextEditingController(text: widget.v.diaMudanca);
  late CategoriaValor? _categoria = widget.v.categoria;
  late TipoValor? _tipo = widget.v.tipo;
  bool _salvando = false;

  @override
  void dispose() {
    for (final c in [_nome, _emoji, _porque, _origem, _dia]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _salvar() async {
    setState(() => _salvando = true);
    try {
      await ref.read(alinhamentoRepositoryProvider).salvarValor({
        'id': widget.v.id,
        'nome': _nome.text.trim(),
        'emoji': _emoji.text.trim(),
        'porque': _porque.text.trim(),
        // A frase original é refeita a partir do nome/porquê editados.
        'declaracao': 'Eu valorizo ${_nome.text.trim()} ${_emoji.text.trim()} porque ${_porque.text.trim()}'.replaceAll(
          RegExp(r'\s+'),
          ' ',
        ),
        'categoria': _categoria?.api,
        'tipo': _tipo?.api,
        'origem': _origem.text.trim(),
        'diaMudanca': _dia.text.trim(),
      });
      invalidarValores(ref);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('💗 Valor salvo.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
    if (mounted) setState(() => _salvando = false);
  }

  Future<void> _ligar(RefValor tipo) async {
    final ligados = {for (final l in widget.v.links.where((l) => l.tipo == tipo)) l.refId};
    final opcoes = widget.g.opcoes[tipo]!.where((o) => !ligados.contains(o.id)).toList();
    if (opcoes.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Nenhum(a) ${tipo.label.toLowerCase()} disponível para ligar.')));
      return;
    }
    final id = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: kAlnSurfaceAlt,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                '${tipo.emoji} Qual ${tipo.label.toLowerCase()} honra ${widget.v.nome}?',
                style: alnText(15, weight: FontWeight.w800),
              ),
            ),
            for (final o in opcoes)
              ListTile(
                leading: Text(o.icone ?? tipo.emoji, style: const TextStyle(fontSize: 18)),
                title: Text(o.titulo, style: alnText(14)),
                onTap: () => Navigator.pop(ctx, o.id),
              ),
          ],
        ),
      ),
    );
    if (id == null) return;
    try {
      await ref.read(alinhamentoRepositoryProvider).linkValor(widget.v.id, tipo, id);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
    invalidarValores(ref);
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.v;
    final cor = v.categoria == null ? kCorValores : kCoresCategoria[v.categoria]!;
    Widget secao(String t) => Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 8),
      child: Text(
        t.toUpperCase(),
        style: alnText(10.5, weight: FontWeight.w900, color: cor, spacing: 1.2),
      ),
    );
    return ListView(
      padding: const EdgeInsets.only(bottom: 60),
      children: [
        AlnCentro(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('${v.emoji ?? '💗'} ${v.nome}', style: alnText(26, weight: FontWeight.w900, spacing: -0.5)),
              const SizedBox(height: 8),
              AlnCitacao(v.frase),
              const SizedBox(height: 10),
              Text(
                v.execucoes28d == 0
                    ? '👇 Nenhuma ação nos últimos 28 dias honrou este valor.'
                    : '👉 ${v.execucoes28d} ação(ões) nos últimos 28 dias · ${v.pctTempo ?? 0}% do seu tempo executado',
                style: alnText(
                  13,
                  weight: FontWeight.w700,
                  color: v.execucoes28d == 0 ? const Color(0xFFE8913A) : const Color(0xFF10B981),
                ),
              ),
              secao('O que honra este valor'),
              Text(
                'Ligue IDs, sonhos, metas, projetos e pilares. As ações ligadas a eles contam como "valor vivido".',
                style: alnText(12.5, color: kAlnTextSec),
              ),
              const SizedBox(height: 8),
              for (final tipo in RefValor.values) ...[
                for (final l in v.links.where((l) => l.tipo == tipo))
                  AlnLinha(
                    lead: Text(l.icone ?? tipo.emoji, style: const TextStyle(fontSize: 15)),
                    texto: l.titulo,
                    subtitulo: tipo.label,
                    trailing: IconButton(
                      tooltip: 'Desligar',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.link_off_rounded, size: 16, color: kAlnTextSec),
                      onPressed: () async {
                        await ref.read(alinhamentoRepositoryProvider).linkValor(v.id, tipo, l.refId, ligado: false);
                        invalidarValores(ref);
                      },
                    ),
                  ),
              ],
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final tipo in RefValor.values)
                    ActionChip(
                      avatar: Text(tipo.emoji),
                      label: Text('+ ${tipo.label}'),
                      labelStyle: alnText(12, color: kAlnTextSec),
                      backgroundColor: kAlnSurface,
                      onPressed: () => _ligar(tipo),
                    ),
                ],
              ),
              secao('Valor'),
              Row(
                children: [
                  SizedBox(
                    width: 70,
                    child: TextField(
                      controller: _emoji,
                      textAlign: TextAlign.center,
                      style: alnText(18),
                      decoration: alnInputDecoration(label: 'Emoji'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _nome,
                      style: alnText(14),
                      decoration: alnInputDecoration(label: 'Nome'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _porque,
                minLines: 2,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                style: alnText(14),
                decoration: alnInputDecoration(label: 'Eu valorizo isso porque…'),
              ),
              secao('Grupo (força interna)'),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final c in CategoriaValor.values)
                    ChoiceChip(
                      selected: _categoria == c,
                      onSelected: (_) => setState(() => _categoria = c),
                      label: Text('${c.emoji} ${c.label} · ${c.forca}'),
                      showCheckmark: false,
                    ),
                ],
              ),
              secao('Fim ou meio?'),
              Wrap(
                spacing: 6,
                children: [
                  for (final t in TipoValor.values)
                    ChoiceChip(
                      selected: _tipo == t,
                      onSelected: (s) => setState(() => _tipo = s ? t : null),
                      label: Text(t.label),
                      showCheckmark: false,
                    ),
                ],
              ),
              const SizedBox(height: 4),
              for (final t in TipoValor.values) Text('${t.label}: ${t.dica}', style: alnText(12, color: kAlnTextSec)),
              secao('Origem da história'),
              TextField(
                controller: _origem,
                minLines: 3,
                maxLines: 10,
                textCapitalization: TextCapitalization.sentences,
                style: alnText(14),
                decoration: alnInputDecoration(hint: 'O que aconteceu para este valor se tornar seu?'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _dia,
                minLines: 1,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                style: alnText(14),
                decoration: alnInputDecoration(label: '📅 Dia da mudança'),
              ),
              const SizedBox(height: 22),
              SizedBox(
                height: 50,
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
                  onPressed: _salvando ? null : _salvar,
                  child: Text('Salvar valor', style: alnText(15, weight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Bússola de Decisão: confronte uma decisão com a sua hierarquia de valores.
class BussolaScreen extends ConsumerStatefulWidget {
  const BussolaScreen({super.key});

  @override
  ConsumerState<BussolaScreen> createState() => _BussolaScreenState();
}

class _BussolaScreenState extends ConsumerState<BussolaScreen> {
  final _decisao = TextEditingController();
  final Map<String, int> _efeito = {}; // 1 honra · 0 neutro · -1 fere

  @override
  void dispose() {
    _decisao.dispose();
    super.dispose();
  }

  // Peso: valores do topo da hierarquia contam mais.
  double _peso(Valor v) => v.topo ? 3 : (v.ordem < 4 ? 2 : 1);

  ({double score, String veredito, Color cor, List<Valor> fere, List<Valor> honra}) _resultado(List<Valor> valores) {
    var soma = 0.0;
    var pesos = 0.0;
    final fere = <Valor>[];
    final honra = <Valor>[];
    for (final v in valores) {
      final e = _efeito[v.id] ?? 0;
      final p = _peso(v);
      pesos += p;
      if (e > 0) {
        soma += p;
        honra.add(v);
      } else if (e < 0) {
        soma -= 2 * p; // ferir pesa o dobro de honrar
        fere.add(v);
      }
    }
    final score = pesos == 0 ? 0.0 : soma / pesos;
    if (fere.any((v) => v.topo)) {
      return (
        score: score,
        veredito: '⛔ Fere um valor do topo da sua hierarquia. Reconsidere ou mude a forma de fazer.',
        cor: const Color(0xFFF87171),
        fere: fere,
        honra: honra,
      );
    }
    if (score >= 0.25) {
      return (
        score: score,
        veredito: '✅ Alinhada aos seus valores. Vá em frente.',
        cor: const Color(0xFF10B981),
        fere: fere,
        honra: honra,
      );
    }
    if (score < 0) {
      return (
        score: score,
        veredito: '⚠️ Mais fere do que honra seus valores.',
        cor: const Color(0xFFE8913A),
        fere: fere,
        honra: honra,
      );
    }
    return (
      score: score,
      veredito: '🟡 Neutra: não move seus valores. É mesmo prioridade?',
      cor: const Color(0xFFF5C542),
      fere: fere,
      honra: honra,
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = ref.watch(governantesProvider);
    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.zona),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('🧭 Bússola de Decisão', style: alnText(18, weight: FontWeight.w800)),
      ),
      body: g.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(governantesProvider)),
        data: (g) {
          final r = _resultado(g.valores);
          final avaliou = _efeito.values.any((e) => e != 0);
          return ListView(
            padding: const EdgeInsets.only(bottom: 60),
            children: [
              AlnCentro(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const AlnCitacao(
                      'Se tivermos o mapa correto (valores corretos), chegaremos ao destino. Confronte a decisão com cada valor, do topo para a base.',
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _decisao,
                      minLines: 2,
                      maxLines: 4,
                      textCapitalization: TextCapitalization.sentences,
                      style: alnText(14),
                      decoration: alnInputDecoration(label: 'Qual decisão você está avaliando?'),
                    ),
                    const SizedBox(height: 14),
                    if (g.valores.isEmpty)
                      Text('Cadastre (ou importe) seus valores primeiro.', style: alnText(13, color: kAlnTextSec)),
                    for (final v in g.valores)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${v.topo ? '⭐ ' : ''}${v.emoji ?? ''} ${v.nome}',
                                style: alnText(13.5, weight: v.topo ? FontWeight.w800 : FontWeight.w500),
                              ),
                            ),
                            SegmentedButton<int>(
                              segments: const [
                                ButtonSegment(value: -1, label: Text('Fere')),
                                ButtonSegment(value: 0, label: Text('—')),
                                ButtonSegment(value: 1, label: Text('Honra')),
                              ],
                              selected: {_efeito[v.id] ?? 0},
                              showSelectedIcon: false,
                              style: const ButtonStyle(visualDensity: VisualDensity.compact),
                              onSelectionChanged: (s) => setState(() => _efeito[v.id] = s.first),
                            ),
                          ],
                        ),
                      ),
                    if (avaliou) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: r.cor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: r.cor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              r.veredito,
                              style: alnText(14.5, weight: FontWeight.w800, color: r.cor),
                            ),
                            if (r.honra.isNotEmpty)
                              Text('Honra: ${r.honra.map((v) => v.nome).join(', ')}', style: alnText(12.5)),
                            if (r.fere.isNotEmpty)
                              Text('Fere: ${r.fere.map((v) => v.nome).join(', ')}', style: alnText(12.5)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
                            onPressed: _decisao.text.trim().isEmpty
                                ? null
                                : () => editarDharma(
                                    context,
                                    ref,
                                    g,
                                    null,
                                    decisaoInicial: _decisao.text.trim(),
                                    valoresIniciais: {for (final v in r.honra) v.id},
                                    avaliacao: {
                                      'score': r.score,
                                      'veredito': r.veredito,
                                      'efeitos': {for (final e in _efeito.entries) e.key: e.value},
                                    },
                                  ),
                            icon: const Text('☯️'),
                            label: const Text('Decidi: registrar no Dharma Code'),
                          ),
                          OutlinedButton.icon(
                            onPressed: _decisao.text.trim().isEmpty
                                ? null
                                : () async {
                                    try {
                                      await ref.read(alinhamentoRepositoryProvider).salvarNao({
                                        'texto': _decisao.text.trim(),
                                        'motivo': r.fere.isEmpty
                                            ? 'Não honra meus valores (Bússola de Decisão)'
                                            : 'Fere: ${r.fere.map((v) => v.nome).join(', ')} (Bússola de Decisão)',
                                      });
                                      ref.invalidate(listaNaoProvider);
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(content: Text('🚫 Enviado para a Lista do Não.')),
                                        );
                                      }
                                    } catch (e) {
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(SnackBar(content: Text(e.toString())));
                                      }
                                    }
                                  },
                            icon: const Text('🚫'),
                            label: const Text('Mandar para a Lista do Não'),
                          ),
                        ],
                      ),
                    ],
                    if (g.dharma.isNotEmpty) ...[
                      const SizedBox(height: 26),
                      Text('☯️ Suas melhores decisões (Dharma Code)', style: alnText(14, weight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      for (final d in g.dharma.take(5))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            '• ${d.decisao}${d.resultado != null ? ' → ${d.resultado}' : ''}',
                            style: alnText(12.5, color: kAlnTextSec),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
