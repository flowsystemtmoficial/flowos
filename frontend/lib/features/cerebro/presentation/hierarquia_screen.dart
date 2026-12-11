import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/cerebro_repository.dart';
import '../data/hierarquia.dart';
import 'cer_widgets.dart';
import 'cerebro_theme.dart';
import 'resumo_perfeito_widget.dart';

const _corSkill = Color(0xFF2B88D8);
const _corTopico = Color(0xFF7210BE);
const _corConceito = Color(0xFFBC34CF);

void invalidarHierarquia(WidgetRef ref) {
  ref.invalidate(hierarquiaProvider);
  ref.invalidate(conceitosProvider);
  ref.invalidate(arvoreSkillProvider);
  ref.invalidate(topicoProvider);
  ref.invalidate(topicosProvider);
}

String rotaTopico(String nome) => Uri(path: '/cerebro/topico', queryParameters: {'nome': nome}).toString();
String rotaNovoConceito({String? topico}) =>
    Uri(path: '/cerebro/conceitos/novo', queryParameters: {'topico': ?topico}).toString();

Color corImportancia(String? i) => switch (i) {
  'mais_valioso' || 'principal' => const Color(0xFFEF4444),
  'importante' => const Color(0xFFF97316),
  'exemplo' => const Color(0xFFEAB308),
  _ => Color(kImportancias.firstWhere((x) => x.$1 == i, orElse: () => kImportancias.first).$3),
};

/// Linha de um conceito (chunk).
class ConceitoTile extends ConsumerWidget {
  final Conceito c;
  final bool mostrarTopico;
  const ConceitoTile({super.key, required this.c, this.mostrarTopico = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    decoration: BoxDecoration(
      color: kCerSurface,
      borderRadius: BorderRadius.circular(10),
      border: Border(
        left: BorderSide(color: c.importancia == null ? _corConceito : corImportancia(c.importancia), width: 4),
      ),
    ),
    child: ListTile(
      dense: true,
      title: Row(
        children: [
          Expanded(
            child: Text(
              '📋 ${c.nome}',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
            ),
          ),
          if (c.importancia != null)
            Text(
              switch (c.importancia) {
                'mais_valioso' || 'principal' => '🔴',
                'importante' => '🟠',
                'exemplo' => '🟡',
                _ => '',
              },
              style: const TextStyle(fontSize: 12),
            ),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if ((c.definicao ?? '').isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                c.definicao!,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: kCerTextSec, fontSize: 12.5),
              ),
            ),
          if ((c.quandoNaoUsar ?? '').isNotEmpty) ...[
            const SizedBox(height: 3),
            Row(
              children: [
                const Text('🚫 Não usar: ', style: TextStyle(color: Color(0xFFF87171), fontSize: 11, fontWeight: FontWeight.w700)),
                Expanded(
                  child: Text(
                    c.quandoNaoUsar!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ),
              ],
            ),
          ],
          if ((c.beneficios ?? '').isNotEmpty) ...[
            const SizedBox(height: 2),
            Row(
              children: [
                const Text('✨ Vantagens: ', style: TextStyle(color: Color(0xFFFBBF24), fontSize: 11, fontWeight: FontWeight.w700)),
                Expanded(
                  child: Text(
                    c.beneficios!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ),
              ],
            ),
          ],
          if (mostrarTopico && c.topico != null) ...[
            const SizedBox(height: 2),
            Text('💬 ${c.topico}', style: const TextStyle(color: kCerTextSec, fontSize: 11)),
          ],
          if (c.origemTitulo != null) ...[
            const SizedBox(height: 2),
            Text('${kOrigensConceito[c.origemTipo] ?? '•'} ${c.origemTitulo}',
                style: const TextStyle(color: kCerTextSec, fontSize: 11)),
          ],
        ],
      ),
      onTap: () async {
        await context.push('/cerebro/conceitos/${c.id}');
        invalidarHierarquia(ref);
      },
    ),
  );
}

/// Na página do tópico: os conceitos que o compõem.
class ConceitosDoTopico extends ConsumerWidget {
  final String topico;
  const ConceitosDoTopico({super.key, required this.topico});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(conceitosProvider('t:$topico')).valueOrNull;
    final lista = d?.conceitos ?? const <Conceito>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SecaoTitulo(
          '📋 Conceitos (${lista.length})',
          trailing: TextButton(
            onPressed: () async {
              await context.push(rotaNovoConceito(topico: topico));
              invalidarHierarquia(ref);
            },
            child: const Text('+ Conceito'),
          ),
        ),
        if (lista.isEmpty)
          const Text(
            'Quais são os pequenos blocos (chunks) que formam este tópico?',
            style: TextStyle(color: kCerTextSec, fontSize: 13),
          ),
        for (final c in lista) ConceitoTile(c: c),
      ],
    );
  }
}

/// Na página da habilidade (Triforce): árvore Skill ▸ Tópicos ▸ Conceitos.
class ArvoreSkillSecao extends ConsumerWidget {
  final String skillId;
  const ArvoreSkillSecao({super.key, required this.skillId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(arvoreSkillProvider(skillId)).valueOrNull;
    if (a == null) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF16161C),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _corSkill.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '🎯 Hierarquia do conhecimento',
            style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800),
          ),
          Text(
            '🧠 Skill ▸ 💬 ${a.topicos.length} tópico(s) ▸ 📋 ${a.totalConceitos} conceito(s)',
            style: const TextStyle(color: kCerTextSec, fontSize: 12.5),
          ),
          const SizedBox(height: 8),
          if (a.topicos.isEmpty && a.conceitosDiretos.isEmpty)
            const Text(
              'Nenhum tópico ligado: no Segundo Cérebro, conecte tópicos a esta habilidade.',
              style: TextStyle(color: Color(0xFFE8913A), fontSize: 12.5),
            ),
          for (final t in a.topicos)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              collapsedIconColor: kCerTextSec,
              iconColor: Colors.white,
              title: Text(
                '💬 ${t.nome}',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                '${t.conceitos.length} conceito(s)${(t.sintese ?? '').isEmpty ? ' · sem síntese' : ''}',
                style: const TextStyle(color: kCerTextSec, fontSize: 12),
              ),
              children: [
                if ((t.sintese ?? '').isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(t.sintese!, style: const TextStyle(color: Colors.white70, fontSize: 13)),
                  ),
                for (final c in t.conceitos) ConceitoTile(c: c),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => context.push(rotaTopico(t.nome)),
                    child: const Text('Abrir tópico'),
                  ),
                ),
              ],
            ),
          if (a.conceitosDiretos.isNotEmpty) ...[
            const SizedBox(height: 6),
            const Text('Conceitos da habilidade (sem tópico)', style: TextStyle(color: kCerTextSec, fontSize: 12)),
            for (final c in a.conceitosDiretos) ConceitoTile(c: c),
          ],
        ],
      ),
    );
  }
}

// ── A hierarquia ─────────────────────────────────────────────────────────────

class HierarquiaScreen extends ConsumerStatefulWidget {
  const HierarquiaScreen({super.key});

  @override
  ConsumerState<HierarquiaScreen> createState() => _HierarquiaScreenState();
}

class _HierarquiaScreenState extends ConsumerState<HierarquiaScreen> {
  String _camada = 'skills';

  Future<void> _importar() async {
    try {
      final n = await ref.read(cerebroRepositoryProvider).importarConceitosHabilidades();
      if (mounted) showCerSnack(context, '📋 $n conceito(s) importado(s) das habilidades.');
    } catch (e) {
      if (mounted) showCerSnack(context, erroAmigavel(e), erro: true);
    }
    invalidarHierarquia(ref);
  }

  Widget _circulos(Hierarquia h) => LayoutBuilder(
    builder: (context, c) {
      final d = c.maxWidth.clamp(240.0, 380.0);
      Widget circulo(String chave, double tam, Color cor, String rotulo, int n) => GestureDetector(
        onTap: () => setState(() => _camada = chave),
        child: Container(
          width: tam,
          height: tam,
          decoration: BoxDecoration(
            color: cor,
            shape: BoxShape.circle,
            border: _camada == chave ? Border.all(color: Colors.white, width: 3) : null,
          ),
        ),
      );
      return Center(
        child: SizedBox(
          width: d,
          height: d,
          child: Stack(
            alignment: Alignment.center,
            children: [
              circulo('skills', d, _corSkill, '🧠 Skills', h.skills),
              circulo('topicos', d * 0.74, _corTopico, '💬 Tópicos', h.topicos),
              circulo('conceitos', d * 0.46, _corConceito, '📋 Conceitos', h.conceitos),
              Positioned(
                top: d * 0.035,
                child: IgnorePointer(child: _rotulo('🧠 Skills', h.skills)),
              ),
              Positioned(
                top: d * 0.165,
                child: IgnorePointer(child: _rotulo('💬 Tópicos', h.topicos)),
              ),
              IgnorePointer(child: _rotulo('📋 Conceitos', h.conceitos)),
            ],
          ),
        ),
      );
    },
  );

  Widget _rotulo(String t, int n) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        t,
        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15),
      ),
      Text(
        '$n',
        style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w700),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(hierarquiaProvider);
    return Scaffold(
      backgroundColor: kCerBg,
      appBar: AppBar(
        backgroundColor: kCerBg,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text('🎯 Hierarquia do Aprendizado', style: TextStyle(color: Colors.white)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _corConceito,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Conceito'),
        onPressed: () async {
          await context.push(rotaNovoConceito());
          invalidarHierarquia(ref);
        },
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kCerPrimary)),
        error: (e, _) => Center(
          child: Text(erroAmigavel(e), style: const TextStyle(color: kCerTextSec)),
        ),
        data: (h) => RefreshIndicator(
          color: kCerPrimary,
          onRefresh: () async => invalidarHierarquia(ref),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            children: [
              const Text(
                'Organização e estruturação do conhecimento: conceitos (pequenos blocos) formam tópicos (sínteses), '
                'que se aplicam em skills.',
                style: TextStyle(color: kCerTextSec),
              ),
              const SizedBox(height: 14),
              _circulos(h),
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                children: [
                  for (final (k, l) in const [
                    ('skills', '🧠 Skills'),
                    ('topicos', '💬 Tópicos'),
                    ('conceitos', '📋 Conceitos'),
                    ('soltos', '🧩 Elos soltos'),
                  ])
                    ChoiceChip(
                      selected: _camada == k,
                      onSelected: (_) => setState(() => _camada = k),
                      label: Text(l),
                      showCheckmark: false,
                    ),
                ],
              ),
              if (h.importarHabilidades > 0) ...[
                const SizedBox(height: 10),
                CerCard(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${h.importarHabilidades} item(ns) "Tópicos & Conceitos" das habilidades do Triforce podem virar conceitos.',
                          style: const TextStyle(color: Colors.white, fontSize: 13),
                        ),
                      ),
                      FilledButton.tonal(onPressed: _importar, child: const Text('Importar')),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              ...switch (_camada) {
                'skills' => [
                  const SecaoTitulo('🧠 Skills ▸ Tópicos ▸ Conceitos'),
                  if (h.arvore.isEmpty)
                    const Text('Nenhuma habilidade no Triforce.', style: TextStyle(color: kCerTextSec)),
                  for (final s in h.arvore)
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      collapsedIconColor: kCerTextSec,
                      iconColor: Colors.white,
                      title: Text(
                        '🧠 ${s.nome}',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(
                        '${s.topicos.length} tópico(s) · ${s.totalConceitos} conceito(s)',
                        style: const TextStyle(color: kCerTextSec, fontSize: 12),
                      ),
                      children: [
                        for (final t in s.topicos)
                          ListTile(
                            dense: true,
                            contentPadding: const EdgeInsets.only(left: 16),
                            title: Text('💬 ${t.nome}', style: const TextStyle(color: Colors.white)),
                            subtitle: Text(
                              '📋 ${t.conceitos} conceito(s)${t.sintese ? '' : ' · sem síntese'}',
                              style: const TextStyle(color: kCerTextSec, fontSize: 12),
                            ),
                            onTap: () async {
                              await context.push(rotaTopico(t.nome));
                              invalidarHierarquia(ref);
                            },
                          ),
                        for (final c in s.conceitosDiretos)
                          Padding(
                            padding: const EdgeInsets.only(left: 16),
                            child: ConceitoTile(c: c),
                          ),
                        if (s.topicos.isEmpty && s.conceitosDiretos.isEmpty)
                          const Padding(
                            padding: EdgeInsets.only(left: 16, bottom: 8),
                            child: Text(
                              'Sem tópicos: ligue tópicos a esta skill.',
                              style: TextStyle(color: Color(0xFFE8913A)),
                            ),
                          ),
                      ],
                    ),
                ],
                'topicos' => [
                  const SecaoTitulo('💬 Tópicos (sínteses)'),
                  for (final t in h.listaTopicos)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('💬 ${t.nome}', style: const TextStyle(color: Colors.white)),
                      subtitle: Text(
                        '📋 ${t.conceitos} conceito(s)${t.alerta != null ? '\n${t.alerta}' : ''}',
                        style: TextStyle(color: t.alerta != null ? const Color(0xFFE8913A) : kCerTextSec, fontSize: 12),
                      ),
                      onTap: () async {
                        await context.push(rotaTopico(t.nome));
                        invalidarHierarquia(ref);
                      },
                    ),
                ],
                'conceitos' => [
                  SecaoTitulo(
                    '📋 Conceitos',
                    trailing: TextButton(
                      onPressed: () => context.push('/cerebro/conceitos'),
                      child: const Text('Ver todos'),
                    ),
                  ),
                  Text(
                    '${h.conceitos} conceito(s) · ${h.conceitosSoltos.length} sem tópico',
                    style: const TextStyle(color: kCerTextSec),
                  ),
                  const SizedBox(height: 8),
                  for (final c in h.conceitosSoltos.take(20)) ConceitoTile(c: c),
                ],
                _ => [
                  const SecaoTitulo('🧩 Elos soltos'),
                  _grupo('📋 Conceitos sem tópico', [
                    for (final c in h.conceitosSoltos) (c.nome, '/cerebro/conceitos/${c.id}'),
                  ]),
                  _grupo('💬 Tópicos sem skill', [for (final t in h.topicosSemSkill) (t.nome, rotaTopico(t.nome))]),
                  _grupo('🧠 Skills sem tópicos', [
                    for (final s in h.skillsSemTopico) (s.nome, '/alinhamento/habilidades/${s.id}'),
                  ]),
                  _grupo('💬 Tópicos sem conceitos', [
                    for (final t in h.topicosSemConceito) (t.nome, rotaTopico(t.nome)),
                  ]),
                  _grupo('✍️ Tópicos com conceitos e sem síntese', [
                    for (final t in h.semSintese) (t.nome, rotaTopico(t.nome)),
                  ]),
                ],
              },
            ],
          ),
        ),
      ),
    );
  }

  Widget _grupo(String titulo, List<(String, String)> itens) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$titulo (${itens.length})',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        if (itens.isEmpty) const Text('✅ Nenhum.', style: TextStyle(color: kCerTextSec, fontSize: 12.5)),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (nome, rota) in itens.take(30))
              ActionChip(
                visualDensity: VisualDensity.compact,
                label: Text(nome, style: const TextStyle(fontSize: 12)),
                onPressed: () async {
                  await context.push(rota);
                  invalidarHierarquia(ref);
                },
              ),
          ],
        ),
      ],
    ),
  );
}

// ── Conceitos ────────────────────────────────────────────────────────────────

class ConceitosScreen extends ConsumerStatefulWidget {
  const ConceitosScreen({super.key});

  @override
  ConsumerState<ConceitosScreen> createState() => _ConceitosScreenState();
}

class _ConceitosScreenState extends ConsumerState<ConceitosScreen> {
  String? _topico;
  bool _soltos = false;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(conceitosProvider('todos'));
    return Scaffold(
      backgroundColor: kCerBg,
      appBar: AppBar(
        backgroundColor: kCerBg,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text('📋 Conceitos', style: TextStyle(color: Colors.white)),
        actions: [
          IconButton(
            tooltip: 'Anatomia do Resumo Perfeito 📝',
            icon: const Text('📝', style: TextStyle(fontSize: 20)),
            onPressed: () => abrirResumoPerfeitoModal(context),
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _corConceito,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Conceito'),
        onPressed: () async {
          await context.push(rotaNovoConceito(topico: _topico));
          invalidarHierarquia(ref);
        },
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kCerPrimary)),
        error: (e, _) => Center(
          child: Text(erroAmigavel(e), style: const TextStyle(color: kCerTextSec)),
        ),
        data: (d) {
          final lista = d.conceitos
              .where(
                (c) =>
                    (!_soltos || c.topico == null) &&
                    (_topico == null || c.topico?.toLowerCase() == _topico!.toLowerCase()),
              )
              .toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            children: [
              const ResumoPerfeitoCard(),
              const SizedBox(height: 12),
              const Text(
                'Pequenos blocos de informação: nome + definição curta. Agrupe-os em tópicos.',
                style: TextStyle(color: kCerTextSec),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    selected: _topico == null && !_soltos,
                    onSelected: (_) => setState(() {
                      _topico = null;
                      _soltos = false;
                    }),
                    label: Text('Todos · ${d.conceitos.length}'),
                    showCheckmark: false,
                  ),
                  ChoiceChip(
                    selected: _soltos,
                    onSelected: (s) => setState(() {
                      _soltos = s;
                      _topico = null;
                    }),
                    label: const Text('🧩 Sem tópico'),
                    showCheckmark: false,
                  ),
                  for (final t in d.topicos)
                    ChoiceChip(
                      selected: _topico == t,
                      onSelected: (s) => setState(() {
                        _topico = s ? t : null;
                        _soltos = false;
                      }),
                      label: Text('💬 $t'),
                      showCheckmark: false,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (lista.isEmpty) const Text('Nenhum conceito aqui.', style: TextStyle(color: kCerTextSec)),
              for (final c in lista) ConceitoTile(c: c, mostrarTopico: _topico == null),
            ],
          );
        },
      ),
    );
  }
}

class ConceitoFormScreen extends ConsumerWidget {
  final String? id;
  final String? topico;
  const ConceitoFormScreen({super.key, this.id, this.topico});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(conceitosProvider('todos'))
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
        data: (d) => _ConceitoForm(
          c: id == null ? null : d.conceitos.where((x) => x.id == id).firstOrNull,
          topicos: d.topicos,
          topico: topico,
        ),
      );
}

class _ConceitoForm extends ConsumerStatefulWidget {
  final Conceito? c;
  final List<String> topicos;
  final String? topico;
  const _ConceitoForm({required this.c, required this.topicos, this.topico});

  @override
  ConsumerState<_ConceitoForm> createState() => _ConceitoFormState();
}

class _ConceitoFormState extends ConsumerState<_ConceitoForm> {
  Conceito? get c => widget.c;
  late final _nome = TextEditingController(text: c?.nome);
  late final _definicao = TextEditingController(text: c?.definicao);
  late final _exemplo = TextEditingController(text: c?.exemplo);
  late final _aplico = TextEditingController(text: c?.comoAplico);
  late final _porque = TextEditingController(text: c?.porque);
  late final _onde = TextEditingController(text: c?.onde);
  late final _quando = TextEditingController(text: c?.quando);
  late final _quandoNaoUsar = TextEditingController(text: c?.quandoNaoUsar);
  late final _beneficios = TextEditingController(text: c?.beneficios);
  late final _topico = TextEditingController(text: c?.topico ?? widget.topico);
  late String? _importancia = c?.importancia;
  bool _salvando = false;

  @override
  void dispose() {
    for (final x in [
      _nome,
      _definicao,
      _exemplo,
      _aplico,
      _porque,
      _onde,
      _quando,
      _quandoNaoUsar,
      _beneficios,
      _topico,
    ]) {
      x.dispose();
    }
    super.dispose();
  }

  void _carregarTemplateEstrategico() {
    setState(() {
      if (_nome.text.isEmpty) _nome.text = 'Hábitos Atômicos';
      if (_definicao.text.isEmpty) {
        _definicao.text = 'Pequenos comportamentos que geram grandes resultados a longo prazo.';
      }
      if (_porque.text.isEmpty) {
        _porque.text = 'Fácil de fazer e tem benefícios em outras áreas da vida.';
      }
      if (_aplico.text.isEmpty) {
        _aplico.text = 'Me tornar mais organizado(a), disciplinado(a) e produtivo(a).';
      }
      if (_quando.text.isEmpty) {
        _quando.text = 'Em qualquer comportamento saudável que desejo sustentar.';
      }
      if (_quandoNaoUsar.text.isEmpty) {
        _quandoNaoUsar.text = 'Em nenhum comportamento negativo ou vício.';
      }
      if (_beneficios.text.isEmpty) {
        _beneficios.text =
            '1. Me custa pouco tempo e energia\n2. Aumenta minha motivação para repetir\n3. Gera admiração nas pessoas\n4. Fica mais fácil de criar novos hábitos';
      }
      _importancia ??= 'mais_valioso';
      if (_topico.text.trim().isEmpty) _topico.text = 'Desenvolvimento Pessoal';
    });
    showCerSnack(context, '📝 Template estratégico carregado.');
  }

  Future<void> _salvar() async {
    if (_nome.text.trim().isEmpty) {
      showCerSnack(context, 'Dê um nome ao conceito.', erro: true);
      return;
    }
    setState(() => _salvando = true);
    try {
      await ref.read(cerebroRepositoryProvider).salvarConceito({
        'id': ?c?.id,
        'nome': _nome.text.trim(),
        'definicao': _definicao.text.trim(),
        'exemplo': _exemplo.text.trim(),
        'comoAplico': _aplico.text.trim(),
        'porque': _porque.text.trim(),
        'onde': _onde.text.trim(),
        'quando': _quando.text.trim(),
        'quandoNaoUsar': _quandoNaoUsar.text.trim(),
        'beneficios': _beneficios.text.trim(),
        'importancia': _importancia,
        'topico': _topico.text.trim(),
      });
      invalidarHierarquia(ref);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        showCerSnack(context, erroAmigavel(e), erro: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: kCerBg,
    appBar: AppBar(
      backgroundColor: kCerBg,
      surfaceTintColor: Colors.transparent,
      iconTheme: const IconThemeData(color: Colors.white),
      title: Text(c == null ? 'Novo conceito' : 'Conceito', style: const TextStyle(color: Colors.white)),
      actions: [
        IconButton(
          tooltip: 'Anatomia do Resumo Perfeito 📝',
          icon: const Text('📝', style: TextStyle(fontSize: 18)),
          onPressed: () => abrirResumoPerfeitoModal(context),
        ),
        if (c != null)
          IconButton(
            tooltip: 'Excluir',
            icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFF87171)),
            onPressed: () async {
              await ref.read(cerebroRepositoryProvider).excluirConceito(c!.id);
              invalidarHierarquia(ref);
              if (context.mounted) context.pop();
            },
          ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
      children: [
        // Atalho Template Estratégico
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF8B5CF6).withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              const Text('💡', style: TextStyle(fontSize: 17)),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Anotações Estratégicas (As 6 Perguntas)',
                  style: TextStyle(color: Color(0xFFA78BFA), fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: const Color(0xFFA78BFA),
                ),
                onPressed: _carregarTemplateEstrategico,
                icon: const Icon(Icons.auto_fix_high_rounded, size: 15),
                label: const Text('Exemplo'),
              ),
            ],
          ),
        ),
        TextField(
          controller: _nome,
          style: cerTxt,
          decoration: cerDec('Conceito', hint: 'Ex: Hábitos Atômicos'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _definicao,
          minLines: 2,
          maxLines: 5,
          style: cerTxt,
          decoration: cerDec('Definições do conceito (O que é?)', hint: 'Pequenos comportamentos que geram grandes resultados...'),
        ),
        const SizedBox(height: 10),
        TextField(controller: _exemplo, minLines: 1, maxLines: 4, style: cerTxt, decoration: cerDec('Exemplo ou dado')),
        const SizedBox(height: 10),
        TextField(controller: _aplico, minLines: 1, maxLines: 4, style: cerTxt, decoration: cerDec('Como pode me ajudar / Como aplico')),
        cerSecao('🎯 As 6 Perguntas Estratégicas & Glossário'),
        TextField(
          controller: _porque,
          minLines: 1,
          maxLines: 3,
          style: cerTxt,
          decoration: cerDec('Por que é importante?', hint: 'Fácil de fazer e tem benefícios em outras áreas...'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _onde,
          minLines: 1,
          maxLines: 3,
          style: cerTxt,
          decoration: cerDec('Onde?', hint: 'Em que área/contexto ele aparece?'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _quando,
          minLines: 1,
          maxLines: 3,
          style: cerTxt,
          decoration: cerDec('Quando usar?', hint: 'Ex: Em qualquer comportamento saudável...'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _quandoNaoUsar,
          minLines: 1,
          maxLines: 3,
          style: cerTxt,
          decoration: cerDec('Quando NÃO usar? (Anti-padrões / Restrições)', hint: 'Ex: Em nenhum comportamento negativo...'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _beneficios,
          minLines: 2,
          maxLines: 5,
          style: cerTxt,
          decoration: cerDec('Qual(is) vantagem(ns) de aplicá-lo(s)? (Benefícios)', hint: '1. Me custa pouco tempo\n2. Aumenta motivação...'),
        ),
        if (c?.origemTitulo != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Origem: ${kOrigensConceito[c!.origemTipo] ?? '•'} ${c!.origemTitulo}',
              style: const TextStyle(color: kCerTextSec, fontSize: 12),
            ),
          ),
        cerSecao('Importância'),
        Wrap(
          spacing: 6,
          children: [
            for (final (api, label, cor) in kImportancias)
              ChoiceChip(
                selected: _importancia == api,
                selectedColor: Color(cor).withValues(alpha: 0.35),
                onSelected: (s) => setState(() => _importancia = s ? api : null),
                label: Text(label),
                showCheckmark: false,
              ),
          ],
        ),
        cerSecao('💬 Tópico (a síntese a que pertence)'),
        TextField(
          controller: _topico,
          style: cerTxt,
          decoration: cerDec('Tópico', hint: 'Ex: finanças pessoais'),
        ),
        if (widget.topicos.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final t in widget.topicos.take(24))
                  ChoiceChip(
                    visualDensity: VisualDensity.compact,
                    selected: _topico.text.trim().toLowerCase() == t.toLowerCase(),
                    onSelected: (_) => setState(() => _topico.text = t),
                    label: Text(t, style: const TextStyle(fontSize: 12)),
                    showCheckmark: false,
                  ),
              ],
            ),
          ),
        if (c?.ultimaEdicao != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              '✏️ Última edição ${dataHora(c!.ultimaEdicao!)}',
              style: const TextStyle(color: kCerTextSec, fontSize: 12),
            ),
          ),
        const SizedBox(height: 20),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: _corConceito, minimumSize: const Size.fromHeight(50)),
          onPressed: _salvando ? null : _salvar,
          child: Text(_salvando ? 'Salvando…' : 'Salvar conceito'),
        ),
      ],
    ),
  );
}
