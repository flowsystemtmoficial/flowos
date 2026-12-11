import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/cerebro_repository.dart';
import '../data/conhecimento.dart';
import 'cer_widgets.dart';
import 'aprendizado_screen.dart' show rotaNivel;
import 'cerebro_theme.dart';
import 'hierarquia_screen.dart' show ConceitosDoTopico;
import 'camadas_screen.dart' show rotaNovaIdeia;
import 'cursos_screen.dart' show CerBottomNav;
import 'pesquisas_screen.dart' show invalidarConhecimento;

/// Tópicos: o elo entre livros, cursos, pesquisas, insights, pilares e habilidades.
class TopicosScreen extends ConsumerWidget {
  const TopicosScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(topicosProvider);
    return Scaffold(
      backgroundColor: kCerBg,
      bottomNavigationBar: const CerBottomNav(index: 4),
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
              'Tópicos',
              style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kCerPrimary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Novo tópico'),
        onPressed: () async {
          await context.push('/cerebro/topico');
          invalidarConhecimento(ref);
        },
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kCerPrimary)),
        error: (e, _) => Center(
          child: Text(erroAmigavel(e), style: const TextStyle(color: kCerTextSec)),
        ),
        data: (d) => RefreshIndicator(
          color: kCerPrimary,
          onRefresh: () async => invalidarConhecimento(ref),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            children: [
              const Text(
                'Cada tópico encontra sozinho os livros, cursos, pesquisas e insights marcados com ele.',
                style: TextStyle(color: kCerTextSec),
              ),
              const SizedBox(height: 12),
              if (d.topicos.isEmpty && d.soltos.isEmpty)
                const Text('Nenhum tópico ainda.', style: TextStyle(color: kCerTextSec)),
              for (final t in d.topicos)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: CerCard(
                    onTap: () async {
                      await context.push('/cerebro/topico?id=${t.id}');
                      invalidarConhecimento(ref);
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.tag_rounded, color: kCerPrimary, size: 18),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                t.nome,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text(
                              '${t.total}',
                              style: const TextStyle(color: kCerTextSec, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '📚 ${t.livros.length} · 🎓 ${t.cursos.length} · 🔎 ${t.pesquisas.length} · 💡 ${t.insights.length}'
                          '${t.pilares.isNotEmpty ? ' · ${t.pilares.map((p) => p.icone ?? '🏛️').join()}' : ''}'
                          '${t.habilidades.isNotEmpty ? ' · 🧠 ${t.habilidades.length}' : ''}',
                          style: const TextStyle(color: kCerTextSec, fontSize: 12.5),
                        ),
                      ],
                    ),
                  ),
                ),
              if (d.soltos.isNotEmpty) ...[
                const SizedBox(height: 14),
                const SecaoTitulo('Em uso, ainda sem cadastro', icon: Icons.label_outline_rounded),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final s in d.soltos)
                      ActionChip(
                        label: Text('${s.nome} · ${s.vezes}'),
                        onPressed: () async {
                          abrirTopico(context, s.nome);
                        },
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Página do tópico: conexões (livros, cursos, pesquisas, insights) + pilares, habilidades e similares editáveis.
class TopicoScreen extends ConsumerWidget {
  final String? id;
  final String? nome;
  const TopicoScreen({super.key, this.id, this.nome});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (id == null && (nome ?? '').isEmpty) return const _TopicoForm(d: null);
    final chave = id != null ? 'id:$id' : 'nome:$nome';
    return ref
        .watch(topicoProvider(chave))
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
          data: (d) => _TopicoForm(key: ValueKey(d.topico.id ?? d.topico.nome), d: d),
        );
  }
}

class _TopicoForm extends ConsumerStatefulWidget {
  final TopicoDetalhe? d;
  const _TopicoForm({super.key, required this.d});

  @override
  ConsumerState<_TopicoForm> createState() => _TopicoFormState();
}

class _TopicoFormState extends ConsumerState<_TopicoForm> {
  Topico? get t => widget.d?.topico;
  late final _nome = TextEditingController(text: t?.nome);
  late final _descricao = TextEditingController(text: t?.descricao);
  late final _sintese = TextEditingController(text: t?.sintese);
  late final Set<String> _pilares = {for (final p in t?.pilares ?? const <PilarRef>[]) p.id};
  late final Set<String> _habs = {for (final h in t?.habilidades ?? const <HabRef>[]) h.id};
  late final Set<String> _similares = {for (final s in t?.similares ?? const <({String id, String nome})>[]) s.id};
  bool _salvando = false;

  @override
  void dispose() {
    _nome.dispose();
    _descricao.dispose();
    _sintese.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    if (_nome.text.trim().isEmpty) {
      showCerSnack(context, 'Dê um nome ao tópico.', erro: true);
      return;
    }
    setState(() => _salvando = true);
    try {
      final id = await ref.read(cerebroRepositoryProvider).salvarTopico({
        if (t?.cadastrado == true) 'id': t!.id,
        'nome': _nome.text.trim(),
        'descricao': _descricao.text.trim(),
        'sintese': _sintese.text.trim(),
        'pilares': _pilares.toList(),
        'habilidades': _habs.toList(),
        'similares': _similares.toList(),
      });
      invalidarConhecimento(ref);
      if (!mounted) return;
      showCerSnack(context, '🏷️ Tópico salvo.');
      if (t?.cadastrado != true) context.pushReplacement('/cerebro/topico?id=$id');
      setState(() => _salvando = false);
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        showCerSnack(context, erroAmigavel(e), erro: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    final cadastrado = t?.cadastrado == true;
    return Scaffold(
      backgroundColor: kCerBg,
      appBar: AppBar(
        backgroundColor: kCerBg,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(t == null ? 'Novo tópico' : '# ${t!.nome}', style: const TextStyle(color: Colors.white)),
        actions: [
          if (cadastrado)
            IconButton(
              tooltip: 'Excluir tópico (as tags nos itens continuam)',
              icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFF87171)),
              onPressed: () async {
                await ref.read(cerebroRepositoryProvider).excluirTopico(t!.id!);
                invalidarConhecimento(ref);
                if (context.mounted) context.pop();
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          if (t != null && !cadastrado)
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(color: kCerSurface, borderRadius: BorderRadius.circular(12)),
              child: const Text(
                'Este tópico está em uso, mas ainda não foi cadastrado. Salve para ligá-lo a pilares, habilidades e similares.',
                style: TextStyle(color: kCerTextSec, fontSize: 13),
              ),
            ),
          TextField(
            controller: _nome,
            style: cerTxt,
            decoration: cerDec('Tópico', hint: 'Ex: gatilhos mentais'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _descricao,
            minLines: 2,
            maxLines: 6,
            style: cerTxt,
            decoration: cerDec('Descrição (opcional)', hint: 'O que esse tópico significa para você?'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _sintese,
            minLines: 3,
            maxLines: 14,
            style: cerTxt,
            decoration: cerDec(
              '💬 Síntese completa',
              hint: 'Junte os conceitos abaixo num texto seu: como eles se conectam e o que significam juntos.',
            ),
          ),
          if (t?.ultimaEdicao != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '✏️ Última edição ${dataHora(t!.ultimaEdicao!)}',
                style: const TextStyle(color: kCerTextSec, fontSize: 12),
              ),
            ),
          if (d != null) ...[
            cerSecao('Pilares da vida (conexão)'),
            if (d.pilares.isEmpty)
              const Text('Nenhum pilar no Triforce.', style: TextStyle(color: kCerTextSec, fontSize: 13)),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final p in d.pilares)
                  FilterChip(
                    selected: _pilares.contains(p.id),
                    onSelected: (s) => setState(() => s ? _pilares.add(p.id) : _pilares.remove(p.id)),
                    label: Text('${p.icone ?? '🏛️'} ${p.titulo}'),
                  ),
              ],
            ),
            cerSecao('Habilidades valiosas (conexão)'),
            HabilidadesSelector(opcoes: d.habilidades, selecionadas: _habs, onChanged: () => setState(() {})),
            cerSecao('Tópicos similares'),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final x in d.todos.where((x) => x.id != t?.id))
                  FilterChip(
                    selected: _similares.contains(x.id),
                    onSelected: (s) => setState(() => s ? _similares.add(x.id) : _similares.remove(x.id)),
                    label: Text('# ${x.nome}'),
                  ),
              ],
            ),
            if (t!.sugeridos.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Text('Aparecem junto com este tópico:', style: TextStyle(color: kCerTextSec, fontSize: 12)),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final s in t!.sugeridos)
                    ActionChip(label: Text('${s.nome} · ${s.vezes}×'), onPressed: () => abrirTopico(context, s.nome)),
                ],
              ),
            ],
          ],
          const SizedBox(height: 18),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kCerPrimary, minimumSize: const Size.fromHeight(48)),
            onPressed: _salvando ? null : _salvar,
            child: Text(_salvando ? 'Salvando…' : (cadastrado ? 'Salvar tópico' : 'Cadastrar tópico')),
          ),
          if (t != null && t!.nome.isNotEmpty) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: kCerBorder),
              ),
              icon: const Icon(Icons.psychology_alt_rounded),
              label: const Text('🧠 Nível de aprendizado e prática'),
              onPressed: () => context.push(rotaNivel('topico', t!.nome, nome: t!.nome)),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: kCerBorder),
              ),
              icon: const Icon(Icons.lightbulb_outline_rounded),
              label: const Text('💡 Ideia de aplicação a partir deste tópico'),
              onPressed: () => context.push(rotaNovaIdeia(topico: t!.nome)),
            ),
          ],
          if (t != null) ...[
            const SizedBox(height: 24),
            if (t!.nome.isNotEmpty) ...[ConceitosDoTopico(topico: t!.nome), const SizedBox(height: 12)],
            SecaoTitulo('Livros (${t!.livros.length})', icon: Icons.menu_book_rounded),
            for (final l in t!.livros) ItemConectado(emoji: '📚', item: l, rota: '/cerebro/biblioteca/${l.id}'),
            const SizedBox(height: 12),
            SecaoTitulo('Cursos (${t!.cursos.length})', icon: Icons.school_rounded),
            for (final c in t!.cursos) ItemConectado(emoji: '🎓', item: c, rota: '/cerebro/cursos/${c.id}'),
            const SizedBox(height: 12),
            SecaoTitulo('Pesquisas (${t!.pesquisas.length})', icon: Icons.search_rounded),
            for (final p in t!.pesquisas)
              ItemConectado(
                emoji: '🔎',
                item: (id: p.id, titulo: p.titulo, sub: rotulo(kStatusPesquisa, p.status), status: p.status),
                rota: '/cerebro/pesquisas/${p.id}',
              ),
            const SizedBox(height: 12),
            SecaoTitulo('Insights (${t!.insights.length})', icon: Icons.lightbulb_rounded),
            if (t!.insights.isEmpty)
              Text(
                'Notas do Segundo Cérebro com a tag "${t!.nome}" aparecem aqui.',
                style: const TextStyle(color: kCerTextSec, fontSize: 13),
              ),
            for (final n in t!.insights)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: CerCard(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if ((n.titulo ?? '').isNotEmpty)
                        Text(
                          n.titulo!,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                        ),
                      Text(
                        '${n.insight ? '💡 ' : ''}${n.texto}',
                        style: const TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
