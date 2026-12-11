import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/acervo.dart';
import '../data/cerebro_repository.dart';
import '../data/conhecimento.dart' show rotulo;
import 'cer_widgets.dart';
import 'cerebro_theme.dart';
import 'cursos_screen.dart' show CerBottomNav;
import 'frases_screen.dart' show invalidarAcervo;

String _api(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Banco de insights (notas com a tag "insight") com conexões ao Triforce.
class CerInsightsScreen extends ConsumerStatefulWidget {
  const CerInsightsScreen({super.key});

  @override
  ConsumerState<CerInsightsScreen> createState() => _CerInsightsScreenState();
}

class _CerInsightsScreenState extends ConsumerState<CerInsightsScreen> {
  String? _status;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(insightsProvider);
    return Scaffold(
      backgroundColor: kCerBg,
      bottomNavigationBar: const CerBottomNav(index: 4),
      appBar: AppBar(
        backgroundColor: kCerBg,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text('💡 Insights', style: TextStyle(color: Colors.white)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kCerPrimary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.lightbulb_rounded),
        label: const Text('Novo insight'),
        onPressed: () async {
          await context.push('/cerebro/insights/novo');
          invalidarAcervo(ref);
        },
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kCerPrimary)),
        error: (e, _) => Center(
          child: Text(erroAmigavel(e), style: const TextStyle(color: kCerTextSec)),
        ),
        data: (d) {
          final lista = d.insights.where((i) => _status == null || i.status == _status).toList();
          return RefreshIndicator(
            color: kCerPrimary,
            onRefresh: () async => invalidarAcervo(ref),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ChoiceChip(
                      selected: _status == null,
                      onSelected: (_) => setState(() => _status = null),
                      label: Text('Todos · ${d.insights.length}'),
                      showCheckmark: false,
                    ),
                    for (final (api, label, emoji) in kStatusInsight)
                      ChoiceChip(
                        selected: _status == api,
                        onSelected: (s) => setState(() => _status = s ? api : null),
                        label: Text('$emoji $label · ${d.resumo[api] ?? 0}'),
                        showCheckmark: false,
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (lista.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Text(
                      'Nenhum insight aqui.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: kCerTextSec),
                    ),
                  ),
                for (final i in lista)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: CerCard(
                      padding: const EdgeInsets.all(14),
                      onTap: () async {
                        await context.push('/cerebro/insights/${i.id}');
                        invalidarAcervo(ref);
                      },
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${rotulo(kStatusInsight, i.status)}${i.tipo != null ? ' · ${rotulo(kTiposInsight, i.tipo)}' : ''}'
                            '${i.categoria != null ? ' · ${i.categoria}' : ''}'
                            '${i.dataInsight != null ? ' · ${dataLonga(i.dataInsight!)}' : ''}',
                            style: const TextStyle(color: kCerTextSec, fontSize: 12),
                          ),
                          const SizedBox(height: 6),
                          if ((i.titulo ?? '').isNotEmpty)
                            Text(
                              i.titulo!,
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15),
                            ),
                          Text(
                            i.texto,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white70, fontSize: 13.5, height: 1.4),
                          ),
                          if (i.planoAcao != null || i.kpi != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              [
                                if (i.planoAcao != null) '✅ ${i.planoAcao!.titulo}',
                                if (i.kpi != null) '📊 ${i.kpi}',
                              ].join('  ·  '),
                              style: const TextStyle(color: kCerTextSec, fontSize: 12),
                            ),
                          ],
                          if (i.topicos.isNotEmpty) ...[const SizedBox(height: 6), TopicosTocaveis(topicos: i.topicos)],
                        ],
                      ),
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

class InsightFormScreen extends ConsumerWidget {
  final String? id;
  const InsightFormScreen({super.key, this.id});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(insightsProvider)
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
        data: (d) => _InsightForm(i: id == null ? null : d.insights.where((x) => x.id == id).firstOrNull, d: d),
      );
}

class _InsightForm extends ConsumerStatefulWidget {
  final Insight? i;
  final InsightsPayload d;
  const _InsightForm({required this.i, required this.d});

  @override
  ConsumerState<_InsightForm> createState() => _InsightFormState();
}

class _InsightFormState extends ConsumerState<_InsightForm> {
  Insight? get i => widget.i;
  late final _titulo = TextEditingController(text: i?.titulo);
  late final _texto = TextEditingController(text: i?.texto);
  late final _categoria = TextEditingController(text: i?.categoria);
  late final _kpi = TextEditingController(text: i?.kpi);
  late DateTime _data = i?.dataInsight ?? DateTime.now();
  late String _status = i?.status ?? 'novo';
  late String? _tipo = i?.tipo;
  late String? _plano = i?.planoAcao?.id;
  late final Set<String> _produtos = {for (final x in i?.produtos ?? const <Opcao>[]) x.id};
  late final Set<String> _reunioes = {for (final x in i?.reunioes ?? const <Opcao>[]) x.id};
  late final Set<String> _conteudos = {for (final x in i?.conteudos ?? const <Opcao>[]) x.id};
  late final List<String> _topicos = [...?i?.topicos];
  bool _salvando = false;

  @override
  void dispose() {
    for (final c in [_titulo, _texto, _categoria, _kpi]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _salvar() async {
    if (_texto.text.trim().isEmpty) {
      showCerSnack(context, 'Escreva o insight.', erro: true);
      return;
    }
    setState(() => _salvando = true);
    try {
      await ref.read(cerebroRepositoryProvider).salvarInsight({
        'id': ?i?.id,
        'titulo': _titulo.text.trim(),
        'texto': _texto.text.trim(),
        'categoria': _categoria.text.trim(),
        'dataInsight': _api(_data),
        'status': _status,
        'tipo': _tipo,
        'kpi': _kpi.text.trim(),
        'planoAcaoId': _plano,
        'produtos': _produtos.toList(),
        'reunioes': _reunioes.toList(),
        'conteudos': _conteudos.toList(),
        'topicos': _topicos,
      });
      invalidarAcervo(ref);
      ref.invalidate(topicosProvider);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        showCerSnack(context, erroAmigavel(e), erro: true);
      }
    }
  }

  Widget _multi(String titulo, List<Opcao> opcoes, Set<String> sel, String emoji, String vazio) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      cerSecao(titulo),
      if (opcoes.isEmpty) Text(vazio, style: const TextStyle(color: kCerTextSec, fontSize: 13)),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final o in opcoes.take(40))
            FilterChip(
              selected: sel.contains(o.id),
              onSelected: (s) => setState(() => s ? sel.add(o.id) : sel.remove(o.id)),
              label: Text('$emoji ${o.titulo}${o.sub != null ? ' · ${o.sub}' : ''}', overflow: TextOverflow.ellipsis),
            ),
        ],
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    return Scaffold(
      backgroundColor: kCerBg,
      appBar: AppBar(
        backgroundColor: kCerBg,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(i == null ? 'Novo insight' : 'Insight', style: const TextStyle(color: Colors.white)),
        actions: [
          if (i != null)
            IconButton(
              tooltip: 'Excluir',
              icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFF87171)),
              onPressed: () async {
                await ref.read(cerebroRepositoryProvider).excluirInsight(i!.id);
                invalidarAcervo(ref);
                if (context.mounted) context.pop();
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          TextField(controller: _titulo, style: cerTxt, decoration: cerDec('Título (opcional)')),
          const SizedBox(height: 10),
          TextField(controller: _texto, minLines: 3, maxLines: 10, style: cerTxt, decoration: cerDec('Insight')),
          const SizedBox(height: 10),
          Row(
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: kCerBorder),
                ),
                icon: const Icon(Icons.calendar_today_rounded, size: 16),
                label: Text('Data do insight · ${dataLonga(_data)}'),
                onPressed: () async {
                  final x = await showDatePicker(
                    context: context,
                    initialDate: _data,
                    firstDate: DateTime(2015),
                    lastDate: DateTime.now().add(const Duration(days: 1)),
                  );
                  if (x != null) setState(() => _data = x);
                },
              ),
            ],
          ),
          if (i?.ultimaEdicao != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '✏️ Última edição ${dataHora(i!.ultimaEdicao!)}',
                style: const TextStyle(color: kCerTextSec, fontSize: 12),
              ),
            ),
          cerSecao('Status'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (api, label, emoji) in kStatusInsight)
                ChoiceChip(
                  selected: _status == api,
                  onSelected: (_) => setState(() => _status = api),
                  label: Text('$emoji $label'),
                  showCheckmark: false,
                ),
            ],
          ),
          cerSecao('Tipo'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (api, label, emoji) in kTiposInsight)
                ChoiceChip(
                  selected: _tipo == api,
                  onSelected: (s) => setState(() => _tipo = s ? api : null),
                  label: Text('$emoji $label'),
                  showCheckmark: false,
                ),
            ],
          ),
          cerSecao('Categoria'),
          TextField(
            controller: _categoria,
            style: cerTxt,
            decoration: cerDec('Categoria', hint: 'Negócios, produto, conteúdo…'),
          ),
          if (d.categorias.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Wrap(
                spacing: 6,
                children: [
                  for (final c in d.categorias)
                    ActionChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(c, style: const TextStyle(fontSize: 12)),
                      onPressed: () => setState(() => _categoria.text = c),
                    ),
                ],
              ),
            ),
          cerSecao('KPI de produtos'),
          TextField(
            controller: _kpi,
            style: cerTxt,
            decoration: cerDec('KPI impactado', hint: 'Ex: conversão do checkout, churn, NPS…'),
          ),
          cerSecao('Plano de ação (conexão)'),
          if (d.projetos.isEmpty)
            const Text('Nenhum plano de ação no Triforce.', style: TextStyle(color: kCerTextSec, fontSize: 13)),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final p in d.projetos.take(30))
                ChoiceChip(
                  selected: _plano == p.id,
                  onSelected: (s) => setState(() => _plano = s ? p.id : null),
                  label: Text('${p.icone ?? '✅'} ${p.titulo}', overflow: TextOverflow.ellipsis),
                  showCheckmark: false,
                ),
            ],
          ),
          _multi(
            'Produtos & serviços',
            d.produtos,
            _produtos,
            '📦',
            'Cadastre produtos nos planos de ação do Triforce.',
          ),
          _multi('Produção de conteúdo', d.conteudos, _conteudos, '🎬', 'Nenhuma tarefa de conteúdo no Triforce.'),
          _multi('Reuniões & sprints', d.reunioes, _reunioes, '🗓️', 'Nenhuma reunião ou sprint nos planos de ação.'),
          cerSecao('Tópicos (conexão)'),
          TopicosEditor(topicos: _topicos, sugestoes: d.topicos),
          const SizedBox(height: 20),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kCerPrimary, minimumSize: const Size.fromHeight(50)),
            onPressed: _salvando ? null : _salvar,
            child: Text(_salvando ? 'Salvando…' : 'Salvar insight'),
          ),
        ],
      ),
    );
  }
}
