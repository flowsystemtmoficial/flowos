import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/cerebro_repository.dart';
import '../data/conhecimento.dart';
import 'cer_widgets.dart';
import 'aprendizado_screen.dart' show ColoqueEmPratica;
import 'cerebro_theme.dart';
import 'pclr_screen.dart' show MetaAnualSelector;
import 'cursos_screen.dart' show CerBottomNav;
import 'materiais_epicos_widget.dart';

const _verde = Color(0xFF10B981);

void invalidarConhecimento(WidgetRef ref) {
  ref.invalidate(pesquisasProvider);
  ref.invalidate(topicosProvider);
  ref.invalidate(topicoProvider);
  ref.invalidate(fontesProvider);
  ref.invalidate(todasAnotacoesFontesProvider);
}

/// Pesquisas do Segundo Cérebro.
class PesquisasScreen extends ConsumerStatefulWidget {
  const PesquisasScreen({super.key});

  @override
  ConsumerState<PesquisasScreen> createState() => _PesquisasScreenState();
}

class _PesquisasScreenState extends ConsumerState<PesquisasScreen> {
  final _busca = TextEditingController();
  String? _status;

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  List<Pesquisa> _filtrar(List<Pesquisa> pesquisas) {
    final q = _busca.text.trim().toLowerCase();
    return pesquisas.where((p) {
      if (_status != null && p.status != _status) return false;
      if (q.isEmpty) return true;
      return p.titulo.toLowerCase().contains(q) ||
          (p.fonte?.nome ?? '').toLowerCase().contains(q) ||
          (p.notas ?? '').toLowerCase().contains(q) ||
          p.topicos.any((t) => t.toLowerCase().contains(q));
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(pesquisasProvider);
    return Scaffold(
      backgroundColor: kCerBg,
      bottomNavigationBar: const CerBottomNav(index: 3),
      appBar: AppBar(
        backgroundColor: kCerBg,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 20,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'SEGUNDO CÉREBRO',
              style: TextStyle(color: kCerPrimary, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.4),
            ),
            Text(
              'Pesquisas',
              style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Garimpo de Materiais Épicos 💎',
            icon: const Text('💎', style: TextStyle(fontSize: 20)),
            onPressed: () => abrirMateriaisEpicosModal(context),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kCerPrimary)),
        error: (e, _) => Center(
          child: Text(erroAmigavel(e), style: const TextStyle(color: kCerTextSec)),
        ),
        data: (d) {
          final aplicadas = d.pesquisas.where((p) => p.status == 'aplicada').length;
          final lista = _filtrar(d.pesquisas);
          return RefreshIndicator(
            color: kCerPrimary,
            onRefresh: () async => invalidarConhecimento(ref),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 96),
              children: [
                _HeroPesquisasBanner(
                  total: d.total,
                  consumidas: d.consumidas,
                  naFila: d.aPesquisar,
                  aplicadas: aplicadas,
                  valorMedio: d.valorMedio,
                  statusAtivo: _status,
                  onSelectStatus: (s) => setState(() => _status = _status == s ? null : s),
                  onNovaPesquisa: () async {
                    await context.push('/cerebro/pesquisas/nova');
                    invalidarConhecimento(ref);
                  },
                ),
                const SizedBox(height: 12),
                const MateriaisEpicosCard(),
                const SizedBox(height: 14),
                TextField(
                  controller: _busca,
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(color: Colors.white, fontSize: 13.5),
                  decoration: InputDecoration(
                    hintText: 'Buscar pesquisa, fonte, tópico ou anotação...',
                    hintStyle: const TextStyle(color: kCerTextSec, fontSize: 13.5),
                    prefixIcon: const Icon(Icons.search_rounded, color: kCerTextSec, size: 19),
                    suffixIcon: _busca.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close_rounded, color: kCerTextSec, size: 18),
                            onPressed: () => setState(() => _busca.clear()),
                          ),
                    filled: true,
                    fillColor: const Color(0xFF12141C),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: kCerPrimary),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _PesqFilterPill(
                        label: 'Todas (${d.total})',
                        selected: _status == null,
                        onTap: () => setState(() => _status = null),
                      ),
                      for (final (api, label, emoji) in kStatusPesquisa)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: _PesqFilterPill(
                            label: '$emoji $label',
                            selected: _status == api,
                            onTap: () => setState(() => _status = _status == api ? null : api),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                if (lista.isEmpty)
                  CerCard(
                    child: Column(
                      children: [
                        const Icon(Icons.travel_explore_rounded, color: kCerPrimary, size: 32),
                        const SizedBox(height: 8),
                        const Text(
                          'Nenhuma pesquisa encontrada. Qual pergunta você quer responder hoje?',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: kCerTextSec, fontSize: 13.5),
                        ),
                      ],
                    ),
                  )
                else
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final w = constraints.maxWidth;
                      final cols = w >= 1080 ? 3 : (w >= 660 ? 2 : 1);
                      const spacing = 12.0;
                      final cardW = (w - spacing * (cols - 1)) / cols;
                      return Wrap(
                        spacing: spacing,
                        runSpacing: spacing,
                        children: [
                          for (final p in lista)
                            SizedBox(
                              width: cardW,
                              child: _EpicPesquisaCard(
                                p: p,
                                onTap: () async {
                                  await context.push('/cerebro/pesquisas/${p.id}');
                                  invalidarConhecimento(ref);
                                },
                              ),
                            ),
                        ],
                      );
                    },
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _HeroPesquisasBanner extends StatelessWidget {
  final int total;
  final int consumidas;
  final int naFila;
  final int aplicadas;
  final double? valorMedio;
  final String? statusAtivo;
  final ValueChanged<String?> onSelectStatus;
  final VoidCallback onNovaPesquisa;

  const _HeroPesquisasBanner({
    required this.total,
    required this.consumidas,
    required this.naFila,
    required this.aplicadas,
    required this.valorMedio,
    required this.statusAtivo,
    required this.onSelectStatus,
    required this.onNovaPesquisa,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            kCerPrimary.withValues(alpha: 0.18),
            const Color(0xFF151823),
            const Color(0xFF38BDF8).withValues(alpha: 0.10),
          ],
        ),
        border: Border.all(color: kCerPrimary.withValues(alpha: 0.32)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Radar de Conhecimento',
                      style: TextStyle(color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.w800),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Artigos, vídeos assistidos, estudos e referências conectadas ao seu Segundo Cérebro.',
                      style: TextStyle(color: kCerTextSec, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: kCerPrimary, foregroundColor: Colors.white),
                onPressed: onNovaPesquisa,
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('Nova pesquisa'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _PesqStatPill(
                icon: Icons.library_books_rounded,
                label: 'Total',
                value: '$total',
                color: kCerPrimary,
                active: statusAtivo == null,
                onTap: () => onSelectStatus(null),
              ),
              _PesqStatPill(
                icon: Icons.hourglass_top_rounded,
                label: 'Na fila',
                value: '$naFila',
                color: const Color(0xFFF59E0B),
                active: statusAtivo == 'a_pesquisar',
                onTap: () => onSelectStatus('a_pesquisar'),
              ),
              _PesqStatPill(
                icon: Icons.check_circle_rounded,
                label: 'Consumidas',
                value: '$consumidas',
                color: _verde,
                active: statusAtivo == 'consumida',
                onTap: () => onSelectStatus('consumida'),
              ),
              _PesqStatPill(
                icon: Icons.rocket_launch_rounded,
                label: 'Aplicadas',
                value: '$aplicadas',
                color: const Color(0xFF38BDF8),
                active: statusAtivo == 'aplicada',
                onTap: () => onSelectStatus('aplicada'),
              ),
              if (valorMedio != null)
                _PesqStatPill(
                  icon: Icons.star_rounded,
                  label: 'Valor médio',
                  value: '$valorMedio/5',
                  color: const Color(0xFFFBBF24),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PesqStatPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final bool active;
  final VoidCallback? onTap;

  const _PesqStatPill({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    this.active = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final child = Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: active ? color.withValues(alpha: 0.22) : Colors.black.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: active ? color : Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Text(value, style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w800)),
          const SizedBox(width: 5),
          Text(label, style: const TextStyle(color: kCerTextSec, fontSize: 12)),
        ],
      ),
    );
    if (onTap == null) return child;
    return InkWell(onTap: onTap, borderRadius: BorderRadius.circular(12), child: child);
  }
}

class _PesqFilterPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _PesqFilterPill({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(99),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? kCerPrimary.withValues(alpha: 0.22) : const Color(0xFF12141C),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: selected ? kCerPrimary : Colors.white.withValues(alpha: 0.08)),
        ),
        child: Text(
          label,
          style: TextStyle(color: selected ? Colors.white : kCerTextSec, fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

class _EpicPesquisaCard extends StatelessWidget {
  final Pesquisa p;
  final VoidCallback onTap;
  const _EpicPesquisaCard({required this.p, required this.onTap});

  Color _corStatus(String s) => switch (s) {
    'consumida' => _verde,
    'aplicada' => const Color(0xFF38BDF8),
    'pesquisando' => kCerPrimary,
    'a_pesquisar' => const Color(0xFFF59E0B),
    _ => kCerTextSec,
  };

  @override
  Widget build(BuildContext context) {
    final cor = _corStatus(p.status);
    final preview = p.frases.isNotEmpty ? '“${p.frases.first}”' : (p.notas ?? '').trim();

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF151822), Color(0xFF0E1017)],
            ),
            border: Border.all(color: cor.withValues(alpha: 0.28)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: cor.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: cor.withValues(alpha: 0.4)),
                    ),
                    child: Text(
                      rotulo(kStatusPesquisa, p.status),
                      style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (p.tipo != null) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        rotulo(kTiposPesquisa, p.tipo),
                        style: const TextStyle(color: kCerTextSec, fontSize: 10.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                  const Spacer(),
                  if ((p.link ?? '').trim().isNotEmpty)
                    InkWell(
                      onTap: () => launchUrl(Uri.parse(p.link!), mode: LaunchMode.externalApplication),
                      borderRadius: BorderRadius.circular(8),
                      child: const Padding(
                        padding: EdgeInsets.all(4),
                        child: Icon(Icons.open_in_new_rounded, size: 15, color: kCerTextSec),
                      ),
                    ),
                  if (p.consumido)
                    const Padding(
                      padding: EdgeInsets.only(left: 4),
                      child: Icon(Icons.check_circle_rounded, color: _verde, size: 18),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                p.titulo,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800, height: 1.3),
              ),
              if (p.fonte != null || p.valor != null) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (p.fonte != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: kCerPrimary.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '✨ ${p.fonte!.nome}',
                          style: const TextStyle(color: Color(0xFFC4B5FD), fontSize: 11, fontWeight: FontWeight.w600),
                        ),
                      ),
                    if (p.valor != null) NotaEstrelas(nota: p.valor, size: 13),
                  ],
                ),
              ],
              if (preview.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.only(left: 10),
                  decoration: BoxDecoration(
                    border: Border(left: BorderSide(color: cor.withValues(alpha: 0.7), width: 2.5)),
                  ),
                  child: Text(
                    preview,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.35),
                  ),
                ),
              ],
              if (p.habilidades.isNotEmpty) ...[
                const SizedBox(height: 8),
                TagWrap(
                  tags: [for (final h in p.habilidades) h.nome],
                  color: const Color(0xFFFBBF24),
                  icon: Icons.psychology_rounded,
                ),
              ],
              if (p.topicos.isNotEmpty) ...[
                const SizedBox(height: 8),
                TopicosTocaveis(topicos: p.topicos),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Nova pesquisa / edição.
class PesquisaFormScreen extends ConsumerWidget {
  final String id;
  const PesquisaFormScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(pesquisasProvider)
        .when(
          loading: () => const Scaffold(
            backgroundColor: kCerBg,
            body: Center(child: CircularProgressIndicator(color: kCerPrimary)),
          ),
          error: (e, _) => Scaffold(
            backgroundColor: kCerBg,
            appBar: AppBar(backgroundColor: kCerBg),
            body: Center(
              child: Text(erroAmigavel(e), style: const TextStyle(color: kCerTextSec)),
            ),
          ),
          data: (d) => _PesquisaForm(p: d.pesquisas.where((x) => x.id == id).firstOrNull, d: d),
        );
  }
}

class _PesquisaForm extends ConsumerStatefulWidget {
  final Pesquisa? p;
  final PesquisasPayload d;
  const _PesquisaForm({required this.p, required this.d});

  @override
  ConsumerState<_PesquisaForm> createState() => _PesquisaFormState();
}

class _PesquisaFormState extends ConsumerState<_PesquisaForm> {
  Pesquisa? get p => widget.p;
  late final _titulo = TextEditingController(text: p?.titulo);
  late final _link = TextEditingController(text: p?.link);
  late final _notas = TextEditingController(text: p?.notas);
  late final List<TextEditingController> _frases = [
    for (final f in p?.frases ?? const <String>[]) TextEditingController(text: f),
  ];
  late String _status = p?.status ?? 'a_pesquisar';
  late String? _tipo = p?.tipo;
  late bool _consumido = p?.consumido ?? false;
  late int? _valor = p?.valor;
  late String? _fonteId = p?.fonte?.id;
  late final Set<String> _habs = {for (final h in p?.habilidades ?? const <HabRef>[]) h.id};
  late final List<String> _topicos = [...?p?.topicos];
  bool _salvando = false;

  @override
  void dispose() {
    for (final c in [_titulo, _link, _notas, ..._frases]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _salvar() async {
    if (p == null) return;
    if (_titulo.text.trim().isEmpty) {
      showCerSnack(context, 'Dê um nome à pesquisa.', erro: true);
      return;
    }
    setState(() => _salvando = true);
    try {
      await ref.read(cerebroRepositoryProvider).salvarPesquisa({
        'id': ?p?.id,
        'titulo': _titulo.text.trim(),
        'status': _status,
        'tipo': _tipo,
        'link': _link.text.trim(),
        'consumido': _consumido,
        'valor': _valor,
        'frases': [for (final f in _frases) f.text.trim()],
        'fonteId': _fonteId,
        'habilidades': _habs.toList(),
        'topicos': _topicos,
        'notas': _notas.text.trim(),
      });
      invalidarConhecimento(ref);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        showCerSnack(context, erroAmigavel(e), erro: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kCerBg,
      appBar: AppBar(
        backgroundColor: kCerBg,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('Pesquisa', style: const TextStyle(color: Colors.white)),
        actions: [
          if (p?.link != null)
            IconButton(
              tooltip: 'Abrir link',
              icon: const Icon(Icons.open_in_new_rounded, color: Colors.white),
              onPressed: () => launchUrl(Uri.parse(p!.link!), mode: LaunchMode.externalApplication),
            ),
          if (p != null)
            IconButton(
              tooltip: 'Excluir',
              icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFF87171)),
              onPressed: () async {
                await ref.read(cerebroRepositoryProvider).excluirPesquisa(p!.id);
                invalidarConhecimento(ref);
                if (context.mounted) context.pop();
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          TextField(
            controller: _titulo,
            style: cerTxt,
            decoration: cerDec('Pesquisa', hint: 'Ex: Como o sono afeta o foco?'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _link,
            keyboardType: TextInputType.url,
            style: cerTxt,
            decoration: cerDec('Link', hint: 'https://…'),
          ),
          if (p?.ultimaEdicao != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '✏️ Última edição ${dataHora(p!.ultimaEdicao!)}',
                style: const TextStyle(color: kCerTextSec, fontSize: 12),
              ),
            ),
          cerSecao('Status'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (api, label, emoji) in kStatusPesquisa)
                ChoiceChip(
                  selected: _status == api,
                  onSelected: (_) => setState(() {
                    _status = api;
                    _consumido = api == 'consumida' || api == 'aplicada';
                  }),
                  label: Text('$emoji $label'),
                  showCheckmark: false,
                ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeThumbColor: _verde,
            value: _consumido,
            onChanged: (v) => setState(() {
              _consumido = v;
              if (v && (_status == 'a_pesquisar' || _status == 'pesquisando')) _status = 'consumida';
              if (!v && (_status == 'consumida' || _status == 'aplicada')) _status = 'pesquisando';
            }),
            title: const Text(
              '✅ Consumido',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ),
          cerSecao('Tipo'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (api, label, emoji) in kTiposPesquisa)
                ChoiceChip(
                  selected: _tipo == api,
                  onSelected: (s) => setState(() => _tipo = s ? api : null),
                  label: Text('$emoji $label'),
                  showCheckmark: false,
                ),
            ],
          ),
          cerSecao('Valor do conhecimento'),
          NotaEstrelas(nota: _valor, size: 30, onChanged: (v) => setState(() => _valor = v)),
          cerSecao('Fonte de inspiração'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final f in widget.d.fontes)
                ChoiceChip(
                  selected: _fonteId == f.id,
                  onSelected: (s) => setState(() => _fonteId = s ? f.id : null),
                  label: Text('${rotulo(kRedes, f.redeSocial).split(' ').first} ${f.nome}'),
                  showCheckmark: false,
                ),
              ActionChip(
                avatar: const Icon(Icons.add_rounded, size: 14),
                label: const Text('Nova fonte'),
                onPressed: () async {
                  await context.push('/cerebro/fontes/nova');
                  ref.invalidate(pesquisasProvider);
                },
              ),
            ],
          ),
          if (widget.p != null) MetaAnualSelector(tipo: 'pesquisa', id: widget.p!.id),
          cerSecao('Habilidades valiosas (conexão)'),
          HabilidadesSelector(opcoes: widget.d.habilidades, selecionadas: _habs, onChanged: () => setState(() {})),
          cerSecao('Tópicos'),
          TopicosEditor(topicos: _topicos, sugestoes: widget.d.topicos),
          cerSecao('Frases'),
          FrasesEditor(controllers: _frases),
          if (p != null && p!.consumido)
            ColoqueEmPratica(
              topicos: p!.topicos,
              habilidades: [for (final h in p!.habilidades) (id: h.id, nome: h.nome)],
            ),
          cerSecao('Notas'),
          TextField(
            controller: _notas,
            minLines: 3,
            maxLines: 12,
            style: cerTxt,
            decoration: cerDec('O que você descobriu?'),
          ),
          const SizedBox(height: 16),
          if (p != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: kCerPrimary.withValues(alpha: 0.5)),
                  minimumSize: const Size.fromHeight(46),
                ),
                onPressed: () => abrirVirarTarefaDialog(
                  context,
                  ref,
                  tituloInicial: 'Aplicar: ${_titulo.text.trim().isNotEmpty ? _titulo.text.trim() : p!.titulo}',
                  primeiroPassoInicial: _notas.text.trim(),
                ),
                icon: const Icon(Icons.add_task_rounded, size: 18, color: kCerPrimary),
                label: const Text('Virar Tarefa na Zona de Ação'),
              ),
            ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kCerPrimary, minimumSize: const Size.fromHeight(50)),
            onPressed: _salvando ? null : _salvar,
            child: Text(_salvando ? 'Salvando…' : 'Salvar pesquisa'),
          ),
        ],
      ),
    );
  }
}
