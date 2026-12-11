import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/camadas.dart';
import '../data/cerebro_repository.dart';
import '../data/conhecimento.dart' show rotulo;
import 'cer_widgets.dart';
import 'cerebro_theme.dart';
import 'pclr_screen.dart' show MetaAnualSelector;

const _verde = Color(0xFF10B981);
const _laranja = Color(0xFFE8913A);
String _n(double? v) => v == null ? '—' : (v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2));
Color corCamada(int n) => Color(kCoresCamada[n]!.$1);

void invalidarCamadas(WidgetRef ref) {
  ref.invalidate(camadasProvider);
  ref.invalidate(estudosProvider);
  ref.invalidate(estudoProvider);
  ref.invalidate(ideiasProvider);
  ref.invalidate(insightsProvider);
}

String rotaNovaIdeia({String? topico, String? estudoId, String? conceitoId}) => Uri(
  path: '/cerebro/ideias/nova',
  queryParameters: {'topico': ?topico, 'estudo': ?estudoId, 'conceito': ?conceitoId},
).toString();

Widget _escala(String label, int? atual, ValueChanged<int?> set, {String? dica}) => Padding(
  padding: const EdgeInsets.only(bottom: 10),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
      ),
      if (dica != null) Text(dica, style: const TextStyle(color: kCerTextSec, fontSize: 11.5)),
      const SizedBox(height: 4),
      Wrap(
        spacing: 6,
        children: [
          for (var i = 1; i <= 5; i++)
            ChoiceChip(
              visualDensity: VisualDensity.compact,
              selected: atual == i,
              onSelected: (s) => set(s ? i : null),
              label: Text('$i'),
              showCheckmark: false,
            ),
        ],
      ),
    ],
  ),
);

// ── As 5 camadas ─────────────────────────────────────────────────────────────

class CamadasScreen extends ConsumerWidget {
  const CamadasScreen({super.key});

  static const _rotas = {
    1: '/cerebro/biblioteca',
    2: '/cerebro/hierarquia',
    3: '/cerebro/estudos',
    4: '/cerebro/ideias',
    5: '/cerebro/ideias?aba=resultados',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(camadasProvider);
    return Scaffold(
      backgroundColor: kCerBg,
      appBar: AppBar(
        backgroundColor: kCerBg,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text('🌐 5 Camadas do Segundo Cérebro', style: TextStyle(color: Colors.white)),
        actions: [
          TextButton(
            onPressed: () => context.push('/cerebro/pclr'),
            child: const Text('🔁 PCLR', style: TextStyle(color: kCerPrimary)),
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kCerPrimary)),
        error: (e, _) => Center(
          child: Text(erroAmigavel(e), style: const TextStyle(color: kCerTextSec)),
        ),
        data: (d) => RefreshIndicator(
          color: kCerPrimary,
          onRefresh: () async => invalidarCamadas(ref),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
            children: [
              LayoutBuilder(
                builder: (context, c) {
                  final tam = c.maxWidth.clamp(240.0, 360.0);
                  return Center(
                    child: SizedBox(
                      width: tam,
                      height: tam,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          for (var n = 5; n >= 1; n--)
                            GestureDetector(
                              onTap: () => context.push(_rotas[n]!),
                              child: Container(
                                width: tam * (0.36 + (n - 1) * 0.16),
                                height: tam * (0.36 + (n - 1) * 0.16),
                                decoration: BoxDecoration(color: corCamada(n), shape: BoxShape.circle),
                              ),
                            ),
                          for (var n = 2; n <= 5; n++)
                            Positioned(
                              top: tam * (0.5 - (0.36 + (n - 1) * 0.16) / 2) + 6,
                              child: IgnorePointer(
                                child: Text(
                                  'Camada $n',
                                  style: TextStyle(
                                    color: n == 3 ? Colors.black87 : Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                            ),
                          const IgnorePointer(
                            child: Text(
                              'Camada 1',
                              style: TextStyle(color: Colors.black87, fontWeight: FontWeight.w800, fontSize: 12.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
              for (final c in d.camadas)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: CerCard(
                    padding: const EdgeInsets.all(12),
                    onTap: () => context.push(_rotas[c.n]!),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: corCamada(c.n), shape: BoxShape.circle),
                          child: Text(
                            '${c.n}',
                            style: TextStyle(
                              color: c.n == 1 || c.n == 3 ? Colors.black : Colors.white,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                c.titulo,
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                              ),
                              Text(c.sub, style: const TextStyle(color: kCerTextSec, fontSize: 12)),
                              Text(c.detalhe, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                            ],
                          ),
                        ),
                        Text(
                          '${c.total}',
                          style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF4C02A).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFF4C02A).withValues(alpha: 0.5)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Expansão da mente · Retenção · Clareza mental',
                      style: TextStyle(color: Color(0xFFF4C02A), fontSize: 15, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        _placar('🧠 Expansão', '${d.expansao}', 'itens adquiridos em 30 dias'),
                        _placar(
                          '🔁 Retenção',
                          d.retencao == null ? '—' : '${d.retencao}%',
                          '${d.respostasRevisao} revisões respondidas',
                        ),
                        _placar('✨ Clareza', d.clareza == null ? '—' : '${d.clareza}%', 'sínteses e estudos autorais'),
                        _placar(
                          '🚀 Aplicação',
                          d.aplicacao == null ? '—' : '${d.aplicacao}%',
                          'ideias aplicadas e medidas',
                        ),
                      ],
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

  Widget _placar(String titulo, String valor, String sub) => Container(
    width: 150,
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(color: kCerSurface, borderRadius: BorderRadius.circular(12)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(titulo, style: const TextStyle(color: kCerTextSec, fontSize: 12)),
        Text(
          valor,
          style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900),
        ),
        Text(sub, style: const TextStyle(color: kCerTextSec, fontSize: 11)),
      ],
    ),
  );
}

// ── Camada 3: Estudos autorais ───────────────────────────────────────────────

class EstudosScreen extends ConsumerWidget {
  const EstudosScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(estudosProvider);
    return Scaffold(
      backgroundColor: kCerBg,
      appBar: AppBar(
        backgroundColor: kCerBg,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text('🧪 Estudos autorais', style: TextStyle(color: Colors.white)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: corCamada(3),
        foregroundColor: Colors.black,
        icon: const Icon(Icons.science_rounded),
        label: const Text('Novo estudo'),
        onPressed: () async {
          await context.push('/cerebro/estudos/novo');
          invalidarCamadas(ref);
        },
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kCerPrimary)),
        error: (e, _) => Center(
          child: Text(erroAmigavel(e), style: const TextStyle(color: kCerTextSec)),
        ),
        data: (d) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
          children: [
            const Text(
              'Misture tópicos e habilidades para criar um estudo inovador e pessoal — a sua tese, não um resumo.',
              style: TextStyle(color: kCerTextSec),
            ),
            if (d.sugestoes.isNotEmpty) ...[
              const SizedBox(height: 12),
              const SecaoTitulo('Combinações sugeridas', icon: Icons.auto_awesome_rounded),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final s in d.sugestoes)
                    ActionChip(
                      label: Text(s.topicos.join(' × ')),
                      onPressed: () async {
                        await context.push(
                          Uri(
                            path: '/cerebro/estudos/novo',
                            queryParameters: {'topicos': s.topicos.join('|')},
                          ).toString(),
                        );
                        invalidarCamadas(ref);
                      },
                    ),
                ],
              ),
            ],
            const SizedBox(height: 14),
            if (d.estudos.isEmpty) const Text('Nenhum estudo autoral ainda.', style: TextStyle(color: kCerTextSec)),
            for (final e in d.estudos)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: CerCard(
                  onTap: () async {
                    await context.push('/cerebro/estudos/${e.id}');
                    invalidarCamadas(ref);
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        e.titulo,
                        style: const TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        '${rotulo(kStatusEstudo, e.status)} · 💬 ${e.topicos.join(' × ')}'
                        '${e.habilidades.isNotEmpty ? ' · 🧠 ${e.habilidades.map((h) => h.nome).join(', ')}' : ''}'
                        '${e.ideias > 0 ? ' · 💡 ${e.ideias}' : ''}',
                        style: const TextStyle(color: kCerTextSec, fontSize: 12.5),
                      ),
                      if ((e.tese ?? '').isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            '“${e.tese}”',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white70, fontStyle: FontStyle.italic, fontSize: 13),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class EstudoFormScreen extends ConsumerWidget {
  final String? id;
  final List<String> topicosIniciais;
  const EstudoFormScreen({super.key, this.id, this.topicosIniciais = const []});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(estudoProvider(id ?? ''))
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
        data: (d) => _EstudoForm(key: ValueKey(d.estudo?.id ?? 'novo'), d: d, topicosIniciais: topicosIniciais),
      );
}

class _EstudoForm extends ConsumerStatefulWidget {
  final EstudoDetalhe d;
  final List<String> topicosIniciais;
  const _EstudoForm({super.key, required this.d, this.topicosIniciais = const []});

  @override
  ConsumerState<_EstudoForm> createState() => _EstudoFormState();
}

class _EstudoFormState extends ConsumerState<_EstudoForm> {
  Estudo? get e => widget.d.estudo;
  late final _titulo = TextEditingController(text: e?.titulo);
  late final _tese = TextEditingController(text: e?.tese);
  late final _conexoes = TextEditingController(text: e?.conexoes);
  late final _ninguem = TextEditingController(text: e?.ninguemDiz);
  late final _desenv = TextEditingController(text: e?.desenvolvimento);
  late final List<String> _topicos = [...(e?.topicos ?? widget.topicosIniciais)];
  late final Set<String> _habs = {...?e?.skillIds};
  late String _status = e?.status ?? 'rascunho';
  bool _salvando = false;

  @override
  void dispose() {
    for (final c in [_titulo, _tese, _conexoes, _ninguem, _desenv]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _salvar() async {
    if (_titulo.text.trim().isEmpty) {
      showCerSnack(context, 'Dê um título ao estudo.', erro: true);
      return;
    }
    if (_topicos.length < 2 && _habs.isEmpty) {
      showCerSnack(context, 'Um estudo autoral mistura pelo menos 2 tópicos (ou tópicos + habilidades).', erro: true);
      return;
    }
    setState(() => _salvando = true);
    try {
      final id = await ref.read(cerebroRepositoryProvider).salvarEstudo({
        'id': ?e?.id,
        'titulo': _titulo.text.trim(),
        'topicos': _topicos,
        'habilidades': _habs.toList(),
        'tese': _tese.text.trim(),
        'conexoes': _conexoes.text.trim(),
        'ninguemDiz': _ninguem.text.trim(),
        'desenvolvimento': _desenv.text,
        'status': _status,
      });
      invalidarCamadas(ref);
      if (!mounted) return;
      showCerSnack(context, '🧪 Estudo salvo.');
      if (e == null) context.pushReplacement('/cerebro/estudos/$id');
      setState(() => _salvando = false);
    } catch (err) {
      if (mounted) {
        setState(() => _salvando = false);
        showCerSnack(context, erroAmigavel(err), erro: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    return Scaffold(
      backgroundColor: kCerBg,
      appBar: AppBar(
        backgroundColor: kCerBg,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(e == null ? 'Novo estudo autoral' : 'Estudo autoral', style: const TextStyle(color: Colors.white)),
        actions: [
          if (e != null)
            IconButton(
              tooltip: 'Excluir',
              icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFF87171)),
              onPressed: () async {
                await ref.read(cerebroRepositoryProvider).excluirEstudo(e!.id);
                invalidarCamadas(ref);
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
            decoration: cerDec('Título do estudo', hint: 'Ex: Neurociência aplicada a vendas'),
          ),
          cerSecao('Status'),
          Wrap(
            spacing: 6,
            children: [
              for (final (api, label, emoji) in kStatusEstudo)
                ChoiceChip(
                  selected: _status == api,
                  onSelected: (_) => setState(() => _status = api),
                  label: Text('$emoji $label'),
                  showCheckmark: false,
                ),
            ],
          ),
          if (e != null) MetaAnualSelector(tipo: 'estudo', id: e!.id),
          cerSecao('💬 Tópicos que você está misturando (2+)'),
          TopicosEditor(topicos: _topicos, sugestoes: d.topicos),
          cerSecao('🧠 Habilidades valiosas'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final h in d.habilidades)
                FilterChip(
                  selected: _habs.contains(h.id),
                  onSelected: (s) => setState(() => s ? _habs.add(h.id) : _habs.remove(h.id)),
                  label: Text('${emojiHab(h.tipo)} ${h.nome}'),
                ),
            ],
          ),
          if (d.materia.isNotEmpty) ...[
            cerSecao('Matéria-prima (sínteses e conceitos dos tópicos)'),
            for (final m in d.materia)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                collapsedIconColor: kCerTextSec,
                iconColor: Colors.white,
                title: Text('💬 ${m.topico}', style: const TextStyle(color: Colors.white)),
                subtitle: Text(
                  '${m.conceitos.length} conceito(s)',
                  style: const TextStyle(color: kCerTextSec, fontSize: 12),
                ),
                children: [
                  if ((m.sintese ?? '').isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(m.sintese!, style: const TextStyle(color: Colors.white70, fontSize: 13)),
                    ),
                  for (final c in m.conceitos)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          '📋 ${c.nome}${c.definicao != null ? ' — ${c.definicao}' : ''}',
                          style: const TextStyle(color: kCerTextSec, fontSize: 12.5),
                        ),
                      ),
                    ),
                ],
              ),
          ],
          cerSecao('💎 Minha tese / ideia original'),
          TextField(
            controller: _tese,
            minLines: 2,
            maxLines: 6,
            style: cerTxt,
            decoration: cerDec('Tese', hint: 'O que você conclui ao juntar esses tópicos?'),
          ),
          cerSecao('🔗 Conexões inesperadas'),
          TextField(
            controller: _conexoes,
            minLines: 2,
            maxLines: 6,
            style: cerTxt,
            decoration: cerDec('Onde um tópico explica o outro?'),
          ),
          cerSecao('🤫 O que ninguém está dizendo'),
          TextField(
            controller: _ninguem,
            minLines: 2,
            maxLines: 6,
            style: cerTxt,
            decoration: cerDec('O seu ângulo único'),
          ),
          cerSecao('📝 Desenvolvimento'),
          TextField(
            controller: _desenv,
            minLines: 5,
            maxLines: 30,
            style: cerTxt.copyWith(height: 1.5),
            decoration: cerDec('O estudo completo'),
          ),
          const SizedBox(height: 18),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: corCamada(3), minimumSize: const Size.fromHeight(50)),
            onPressed: _salvando ? null : _salvar,
            child: Text(_salvando ? 'Salvando…' : 'Salvar estudo', style: const TextStyle(color: Colors.black)),
          ),
          if (e != null) ...[
            const SizedBox(height: 24),
            SecaoTitulo(
              '💡 Ideias de aplicação (${d.ideias.length})',
              trailing: TextButton(
                onPressed: () async {
                  await context.push(
                    rotaNovaIdeia(estudoId: e!.id, topico: _topicos.isNotEmpty ? _topicos.first : null),
                  );
                  invalidarCamadas(ref);
                },
                child: const Text('+ Ideia'),
              ),
            ),
            if (d.ideias.isEmpty)
              const Text(
                'Camada 4: como aplicar este estudo nos seus projetos?',
                style: TextStyle(color: kCerTextSec, fontSize: 13),
              ),
            for (final i in d.ideias)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Text(rotulo(kFasesIdeia, i.status).split(' ').first, style: const TextStyle(fontSize: 18)),
                title: Text(
                  i.titulo ?? i.texto,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white),
                ),
                onTap: () => context.push('/cerebro/ideias/${i.id}'),
              ),
          ],
        ],
      ),
    );
  }
}

// ── Camadas 4 e 5: Ideias de aplicação e mensuração ──────────────────────────

class IdeiasScreen extends ConsumerStatefulWidget {
  final String? aba;
  const IdeiasScreen({super.key, this.aba});

  @override
  ConsumerState<IdeiasScreen> createState() => _IdeiasScreenState();
}

class _IdeiasScreenState extends ConsumerState<IdeiasScreen> {
  late String _aba = widget.aba ?? 'pipeline';
  String? _fase;

  Widget _ideiaCard(Ideia i) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: CerCard(
      padding: const EdgeInsets.all(12),
      onTap: () async {
        await context.push('/cerebro/ideias/${i.id}');
        invalidarCamadas(ref);
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  i.titulo ?? i.texto,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                ),
              ),
              if (i.ice != null)
                Text(
                  'ICE ${i.ice}',
                  style: const TextStyle(color: Color(0xFFF4C02A), fontWeight: FontWeight.w800, fontSize: 12),
                ),
            ],
          ),
          Text(
            [
              rotulo(kFasesIdeia, i.status),
              if (i.projeto != null) '✅ ${i.projeto!.titulo}',
              if (i.estudo != null) '🧪 ${i.estudo!.titulo}',
            ].join(' · '),
            style: const TextStyle(color: kCerTextSec, fontSize: 12),
          ),
          if (i.resultado != null)
            Text(
              '${i.resultado!.emoji} ${i.kpi ?? 'KPI'}: ${_n(i.kpiAntes)} → ${_n(i.kpiDepois)}${i.kpiUnidade != null ? ' ${i.kpiUnidade}' : ''}'
              '${i.resultado!.variacao != null ? ' (${i.resultado!.variacao! > 0 ? '+' : ''}${i.resultado!.variacao}%)' : ''}'
              '${i.resultado!.metaAtingida == true ? ' · 🎯 meta atingida' : ''}',
              style: TextStyle(
                color: i.resultado!.status == 'melhorou'
                    ? _verde
                    : (i.resultado!.status == 'piorou' ? const Color(0xFFF87171) : kCerTextSec),
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(ideiasProvider);
    return Scaffold(
      backgroundColor: kCerBg,
      appBar: AppBar(
        backgroundColor: kCerBg,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text('💡 Ideias de aplicação', style: TextStyle(color: Colors.white)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: corCamada(4),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.lightbulb_rounded),
        label: const Text('Nova ideia'),
        onPressed: () async {
          await context.push(rotaNovaIdeia());
          invalidarCamadas(ref);
        },
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kCerPrimary)),
        error: (e, _) => Center(
          child: Text(erroAmigavel(e), style: const TextStyle(color: kCerTextSec)),
        ),
        data: (d) {
          final ativas = d.ideias.where((i) => i.status != 'descartado').toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            children: [
              Wrap(
                spacing: 6,
                children: [
                  for (final (k, l) in const [
                    ('pipeline', '🔄 Ciclo'),
                    ('matriz', '🧭 Impacto × esforço'),
                    ('resultados', '📊 Resultados'),
                  ])
                    ChoiceChip(
                      selected: _aba == k,
                      onSelected: (_) => setState(() => _aba = k),
                      label: Text(l),
                      showCheckmark: false,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (_aba == 'pipeline') ...[
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ChoiceChip(
                      selected: _fase == null,
                      onSelected: (_) => setState(() => _fase = null),
                      label: Text('Todas · ${d.ideias.length}'),
                      showCheckmark: false,
                    ),
                    for (final (api, label, emoji) in kFasesIdeia)
                      ChoiceChip(
                        selected: _fase == api,
                        onSelected: (s) => setState(() => _fase = s ? api : null),
                        label: Text('$emoji $label · ${d.porFase[api] ?? 0}'),
                        showCheckmark: false,
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                for (final i
                    in (d.ideias.where((i) => _fase == null || i.status == _fase).toList()
                      ..sort((a, b) => (b.ice ?? -1).compareTo(a.ice ?? -1))))
                  _ideiaCard(i),
              ] else if (_aba == 'matriz') ...[
                const Text(
                  'Dê impacto e esforço às ideias para posicioná-las. Comece pelos ganhos rápidos.',
                  style: TextStyle(color: kCerTextSec, fontSize: 12.5),
                ),
                const SizedBox(height: 10),
                for (final q in kQuadrantes.entries) ...[
                  Text(
                    q.value.$1,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                  ),
                  Text(q.value.$2, style: const TextStyle(color: kCerTextSec, fontSize: 12)),
                  const SizedBox(height: 6),
                  for (final i in ativas.where((i) => i.quadrante == q.key)) _ideiaCard(i),
                  if (!ativas.any((i) => i.quadrante == q.key))
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Text('—', style: TextStyle(color: kCerTextSec)),
                    ),
                  const SizedBox(height: 10),
                ],
                if (ativas.any((i) => i.quadrante == null)) ...[
                  const Text(
                    'Sem avaliação de impacto/esforço',
                    style: TextStyle(color: _laranja, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  for (final i in ativas.where((i) => i.quadrante == null)) _ideiaCard(i),
                ],
              ] else ...[
                Text(
                  '${d.ideias.where((i) => i.resultado != null).length} ideia(s) medida(s) · '
                  '${d.ideias.where((i) => i.resultado?.status == 'melhorou').length} melhoraram o resultado',
                  style: const TextStyle(color: kCerTextSec),
                ),
                if (d.conhecimento.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const SecaoTitulo('Conhecimento que gerou resultado', icon: Icons.insights_rounded),
                  for (final c in d.conhecimento)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Text('💬'),
                      title: Text(c.topico, style: const TextStyle(color: Colors.white)),
                      subtitle: Text(
                        '${c.melhorou}/${c.ideias} ideia(s) melhoraram${c.variacaoMedia != null ? ' · variação média ${c.variacaoMedia! > 0 ? '+' : ''}${c.variacaoMedia}%' : ''}',
                        style: const TextStyle(color: kCerTextSec, fontSize: 12),
                      ),
                      onTap: () => abrirTopico(context, c.topico),
                    ),
                ],
                const SizedBox(height: 12),
                const SecaoTitulo('Aplicadas aguardando medição', icon: Icons.hourglass_bottom_rounded),
                for (final i in d.ideias.where(
                  (i) => (i.status == 'aplicado' || i.status == 'testando') && i.resultado == null,
                ))
                  _ideiaCard(i),
                const SizedBox(height: 12),
                const SecaoTitulo('Medidas', icon: Icons.bar_chart_rounded),
                for (final i in d.ideias.where((i) => i.resultado != null)) _ideiaCard(i),
              ],
            ],
          );
        },
      ),
    );
  }
}

class IdeiaFormScreen extends ConsumerWidget {
  final String? id;
  final String? topico;
  final String? estudoId;
  final String? conceitoId;
  const IdeiaFormScreen({super.key, this.id, this.topico, this.estudoId, this.conceitoId});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(ideiasProvider)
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
        data: (d) => _IdeiaForm(
          i: id == null ? null : d.ideias.where((x) => x.id == id).firstOrNull,
          d: d,
          topico: topico,
          estudoId: estudoId,
          conceitoId: conceitoId,
        ),
      );
}

class _IdeiaForm extends ConsumerStatefulWidget {
  final Ideia? i;
  final IdeiasPayload d;
  final String? topico;
  final String? estudoId;
  final String? conceitoId;
  const _IdeiaForm({required this.i, required this.d, this.topico, this.estudoId, this.conceitoId});

  @override
  ConsumerState<_IdeiaForm> createState() => _IdeiaFormState();
}

class _IdeiaFormState extends ConsumerState<_IdeiaForm> {
  Ideia? get i => widget.i;
  late final _titulo = TextEditingController(text: i?.titulo);
  late final _texto = TextEditingController(text: i?.texto);
  late final _hipotese = TextEditingController(text: i?.hipotese);
  late final _kpi = TextEditingController(text: i?.kpi);
  late final _antes = TextEditingController(text: i?.kpiAntes == null ? '' : _n(i!.kpiAntes));
  late final _meta = TextEditingController(text: i?.kpiMeta == null ? '' : _n(i!.kpiMeta));
  late final _unidade = TextEditingController(text: i?.kpiUnidade);
  late int? _impacto = i?.impacto;
  late int? _confianca = i?.confianca;
  late int? _esforco = i?.esforco;
  late String _status = i?.status ?? 'novo';
  late String? _projeto = i?.projeto?.id;
  late String? _metaId = i?.meta?.id;
  late String? _disciplinaId = i?.disciplinaId;
  late String? _estudo = i?.estudo?.id ?? widget.estudoId;
  late bool _maiorMelhor = i?.kpiMaiorMelhor ?? true;
  late final List<String> _topicos = [
    ...(i?.topicos ?? [if (widget.topico != null) widget.topico!]),
  ];
  bool _salvando = false;

  @override
  void dispose() {
    for (final c in [_titulo, _texto, _hipotese, _kpi, _antes, _meta, _unidade]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _salvar() async {
    if (_texto.text.trim().isEmpty) {
      showCerSnack(context, 'Descreva a ideia.', erro: true);
      return;
    }
    setState(() => _salvando = true);
    try {
      await ref.read(cerebroRepositoryProvider).salvarIdeia({
        'id': ?i?.id,
        'titulo': _titulo.text.trim(),
        'texto': _texto.text.trim(),
        'hipotese': _hipotese.text.trim(),
        'impacto': _impacto,
        'confianca': _confianca,
        'esforco': _esforco,
        'status': _status,
        'planoAcaoId': _projeto,
        'metaId': _metaId,
        'disciplinaId': _disciplinaId,
        'origemEstudoId': _estudo,
        'origemConceitoId': ?widget.conceitoId,
        'topicos': _topicos,
        'kpi': _kpi.text.trim(),
        'kpiAntes': _antes.text.trim(),
        'kpiMeta': _meta.text.trim(),
        'kpiUnidade': _unidade.text.trim(),
        'kpiMaiorMelhor': _maiorMelhor,
      });
      invalidarCamadas(ref);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        showCerSnack(context, erroAmigavel(e), erro: true);
      }
    }
  }

  Future<void> _medir() async {
    final depois = TextEditingController();
    final aprendizado = TextEditingController(text: i?.aprendizado);
    var atualizarMeta = i?.meta != null;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          backgroundColor: kCerSurfaceAlt,
          title: const Text('📊 Medir resultado', style: TextStyle(color: Colors.white)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${_kpi.text.isEmpty ? 'KPI' : _kpi.text} · antes: ${_antes.text.isEmpty ? '—' : _antes.text}'
                '${_meta.text.isNotEmpty ? ' · meta: ${_meta.text}' : ''}',
                style: const TextStyle(color: kCerTextSec, fontSize: 12.5),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: depois,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                style: cerTxt,
                decoration: cerDec('Valor medido agora'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: aprendizado,
                minLines: 2,
                maxLines: 5,
                style: cerTxt,
                decoration: cerDec('Aprendizado'),
              ),
              if (i?.meta != null)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: atualizarMeta,
                  onChanged: (v) => set(() => atualizarMeta = v),
                  title: Text(
                    'Atualizar a meta "${i!.meta!.titulo}"',
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Registrar')),
          ],
        ),
      ),
    );
    if (ok == true && depois.text.trim().isNotEmpty) {
      try {
        // Garante que a base (antes/meta/KPI) editada no formulário vai junto.
        await _salvarSilencioso();
        final r = await ref.read(cerebroRepositoryProvider).medirIdeia({
          'id': i!.id,
          'kpiDepois': depois.text.trim(),
          'aprendizado': aprendizado.text.trim(),
          'atualizarMeta': atualizarMeta,
        });
        if (mounted) showCerSnack(context, r);
        invalidarCamadas(ref);
        if (mounted) context.pop();
      } catch (e) {
        if (mounted) showCerSnack(context, erroAmigavel(e), erro: true);
      }
    }
    depois.dispose();
    aprendizado.dispose();
  }

  Future<void> _salvarSilencioso() => ref.read(cerebroRepositoryProvider).salvarIdeia({
    'id': i!.id,
    'texto': _texto.text.trim(),
    'kpi': _kpi.text.trim(),
    'kpiAntes': _antes.text.trim(),
    'kpiMeta': _meta.text.trim(),
    'kpiUnidade': _unidade.text.trim(),
    'kpiMaiorMelhor': _maiorMelhor,
  });

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    final ice = _impacto != null && _confianca != null && _esforco != null
        ? ((_impacto! * _confianca! * (6 - _esforco!)) / 125 * 100).round()
        : null;
    return Scaffold(
      backgroundColor: kCerBg,
      appBar: AppBar(
        backgroundColor: kCerBg,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          i == null ? 'Nova ideia de aplicação' : 'Ideia de aplicação',
          style: const TextStyle(color: Colors.white),
        ),
        actions: [
          if (i != null)
            IconButton(
              tooltip: 'Excluir',
              icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFF87171)),
              onPressed: () async {
                await ref.read(cerebroRepositoryProvider).excluirInsight(i!.id);
                invalidarCamadas(ref);
                if (context.mounted) context.pop();
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          if (i?.resultado != null)
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(color: kCerSurface, borderRadius: BorderRadius.circular(12)),
              child: Text(
                '${i!.resultado!.emoji} ${i!.kpi ?? 'KPI'}: ${_n(i!.kpiAntes)} → ${_n(i!.kpiDepois)}'
                '${i!.resultado!.variacao != null ? ' (${i!.resultado!.variacao! > 0 ? '+' : ''}${i!.resultado!.variacao}%)' : ''}'
                '${i!.dataMedicao != null ? ' · medido em ${dataLonga(i!.dataMedicao!)}' : ''}'
                '${(i!.aprendizado ?? '').isNotEmpty ? '\n💡 ${i!.aprendizado}' : ''}',
                style: const TextStyle(color: Colors.white, fontSize: 13),
              ),
            ),
          TextField(controller: _titulo, style: cerTxt, decoration: cerDec('Título (opcional)')),
          const SizedBox(height: 10),
          TextField(
            controller: _texto,
            minLines: 2,
            maxLines: 8,
            style: cerTxt,
            decoration: cerDec('A ideia', hint: 'Como aplicar o conhecimento?'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _hipotese,
            minLines: 1,
            maxLines: 4,
            style: cerTxt,
            decoration: cerDec('Hipótese', hint: 'Se eu aplicar X, então Y vai acontecer, porque…'),
          ),
          cerSecao('Fase'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (api, label, emoji) in kFasesIdeia)
                ChoiceChip(
                  selected: _status == api,
                  onSelected: (_) => setState(() => _status = api),
                  label: Text('$emoji $label'),
                  showCheckmark: false,
                ),
            ],
          ),
          cerSecao('ICE${ice != null ? ' · $ice/100' : ''}'),
          _escala(
            '🎯 Impacto',
            _impacto,
            (v) => setState(() => _impacto = v),
            dica: 'Quanto move o resultado do projeto?',
          ),
          _escala(
            '🤝 Confiança',
            _confianca,
            (v) => setState(() => _confianca = v),
            dica: 'Quão seguro você está de que funciona?',
          ),
          _escala(
            '💪 Esforço',
            _esforco,
            (v) => setState(() => _esforco = v),
            dica: '1 = muito fácil · 5 = muito trabalhoso',
          ),
          cerSecao('✅ Plano de ação (projeto)'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final p in d.projetos.take(30))
                ChoiceChip(
                  selected: _projeto == p.id,
                  onSelected: (s) => setState(() => _projeto = s ? p.id : null),
                  label: Text('${p.icone ?? '✅'} ${p.titulo}', overflow: TextOverflow.ellipsis),
                  showCheckmark: false,
                ),
            ],
          ),
          cerSecao('Origem do conhecimento'),
          TopicosEditor(topicos: _topicos),
          if (d.estudos.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final e in d.estudos)
                  ChoiceChip(
                    selected: _estudo == e.id,
                    onSelected: (s) => setState(() => _estudo = s ? e.id : null),
                    label: Text('🧪 ${e.titulo}'),
                    showCheckmark: false,
                  ),
              ],
            ),
          ],
          cerSecao('📊 Resultado-chave (camada 5)'),
          TextField(
            controller: _kpi,
            style: cerTxt,
            decoration: cerDec('KPI', hint: 'Ex: taxa de conversão, leads/semana'),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _antes,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  style: cerTxt,
                  decoration: cerDec('Valor antes'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _meta,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  style: cerTxt,
                  decoration: cerDec('Meta'),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 80,
                child: TextField(controller: _unidade, style: cerTxt, decoration: cerDec('Unid.')),
              ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _maiorMelhor,
            onChanged: (v) => setState(() => _maiorMelhor = v),
            title: Text(
              _maiorMelhor ? '📈 Quanto maior, melhor' : '📉 Quanto menor, melhor',
              style: const TextStyle(color: Colors.white, fontSize: 13.5),
            ),
          ),
          if (d.metas.isNotEmpty) ...[
            const Text('Meta do Triforce ligada (opcional)', style: TextStyle(color: kCerTextSec, fontSize: 12.5)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final m in d.metas.take(20))
                  ChoiceChip(
                    selected: _metaId == m.id,
                    onSelected: (s) => setState(() => _metaId = s ? m.id : null),
                    label: Text('🎯 ${m.titulo}', overflow: TextOverflow.ellipsis),
                    showCheckmark: false,
                  ),
              ],
            ),
          ],
          if (d.disciplinas.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text('🧑‍🎓 Vida Acadêmica (opcional)', style: TextStyle(color: kCerTextSec, fontSize: 12.5)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final disc in d.disciplinas.take(20))
                  ChoiceChip(
                    selected: _disciplinaId == disc.id,
                    onSelected: (s) => setState(() => _disciplinaId = s ? disc.id : null),
                    label: Text('📚 ${disc.titulo}', overflow: TextOverflow.ellipsis),
                    showCheckmark: false,
                  ),
              ],
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: corCamada(4), minimumSize: const Size.fromHeight(50)),
            onPressed: _salvando ? null : _salvar,
            child: Text(_salvando ? 'Salvando…' : 'Salvar ideia'),
          ),
          if (i != null &&
              (i!.status == 'aplicado' ||
                  i!.status == 'testando' ||
                  i!.status == 'medido' ||
                  i!.resultado != null)) ...[
            const SizedBox(height: 10),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: corCamada(5), minimumSize: const Size.fromHeight(50)),
              icon: const Icon(Icons.bar_chart_rounded),
              label: const Text('📊 Medir resultado'),
              onPressed: _medir,
            ),
          ],
        ],
      ),
    );
  }
}
