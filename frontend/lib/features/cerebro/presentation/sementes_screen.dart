import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/acervo.dart';
import '../data/cerebro_repository.dart';
import '../data/livro.dart' show ArquivoLivro;
import 'cer_widgets.dart';
import 'cerebro_theme.dart';
import 'cursos_screen.dart' show CerBottomNav;
import 'aprendizado_screen.dart' show rotaNivel;
import 'frases_screen.dart' show invalidarAcervo;
import 'resumo_perfeito_widget.dart';

const _verde = Color(0xFF22C55E);
Color corDestaque(String cor) =>
    Color(kCoresDestaque.firstWhere((c) => c.$1 == cor, orElse: () => kCoresDestaque.first).$3);

Future<String?> _pedirTitulo(BuildContext context, String titulo, {String? atual}) async {
  final c = TextEditingController(text: atual);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: kCerSurfaceAlt,
      title: Text(titulo, style: const TextStyle(color: Colors.white)),
      content: TextField(controller: c, autofocus: true, style: cerTxt, decoration: cerDec('Título')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Criar')),
      ],
    ),
  );
  final v = c.text.trim();
  c.dispose();
  return ok == true && v.isNotEmpty ? v : null;
}

/// Sementes do Conhecimento: sumário H1 → H2 → H3.
class SementesScreen extends ConsumerWidget {
  const SementesScreen({super.key});

  Future<void> _nova(BuildContext context, WidgetRef ref, {String? parentId, int nivel = 1}) async {
    final t = await _pedirTitulo(context, 'Nova ${kNiveisSemente[nivel]!.toLowerCase()} (H$nivel)');
    if (t == null) return;
    try {
      final id = await ref.read(cerebroRepositoryProvider).salvarSemente({'titulo': t, 'parentId': ?parentId});
      invalidarAcervo(ref);
      if (context.mounted && nivel == 3) context.push('/cerebro/sementes/$id');
    } catch (e) {
      if (context.mounted) showCerSnack(context, erroAmigavel(e), erro: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(sementesProvider);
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
              '🌱 Sementes do Conhecimento',
              style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700),
            ),
          ],
        ),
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
        backgroundColor: _verde,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Grande área'),
        onPressed: () => _nova(context, ref),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kCerPrimary)),
        error: (e, _) => Center(
          child: Text(erroAmigavel(e), style: const TextStyle(color: kCerTextSec)),
        ),
        data: (todas) {
          List<SementeResumo> filhos(String? pai) =>
              todas.where((s) => s.parentId == pai).toList()..sort((a, b) => a.ordem.compareTo(b.ordem));
          Widget linha(SementeResumo s) {
            final recuo = (s.nivel - 1) * 18.0;
            final estilo = switch (s.nivel) {
              1 => const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800),
              2 => const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700),
              _ => const TextStyle(color: Colors.white70, fontSize: 14),
            };
            return InkWell(
              onTap: () async {
                await context.push('/cerebro/sementes/${s.id}');
                invalidarAcervo(ref);
              },
              child: Padding(
                padding: EdgeInsets.only(left: recuo, top: 6, bottom: 6),
                child: Row(
                  children: [
                    Text(
                      s.icone ?? (s.nivel == 1 ? '🌳' : (s.nivel == 2 ? '🌿' : '🌱')),
                      style: const TextStyle(fontSize: 16),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(s.titulo, style: estilo)),
                    if (s.destaques > 0)
                      Text('🖍️${s.destaques} ', style: const TextStyle(color: kCerTextSec, fontSize: 11)),
                    if (s.anexos > 0) Text('📎${s.anexos}', style: const TextStyle(color: kCerTextSec, fontSize: 11)),
                    if (s.nivel < 3)
                      IconButton(
                        tooltip: 'Adicionar ${kNiveisSemente[s.nivel + 1]!.toLowerCase()} (H${s.nivel + 1})',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.add_rounded, size: 18, color: _verde),
                        onPressed: () => _nova(context, ref, parentId: s.id, nivel: s.nivel + 1),
                      ),
                  ],
                ),
              ),
            );
          }

          List<Widget> arvore(String? pai) => [
            for (final s in filhos(pai)) ...[linha(s), ...arvore(s.id)],
          ];

          return RefreshIndicator(
            color: kCerPrimary,
            onRefresh: () async => invalidarAcervo(ref),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
              children: [
                const ResumoPerfeitoCard(),
                const SizedBox(height: 10),
                _Aside(
                  emoji: '🌱',
                  titulo: 'Plante aqui todas as tuas sementes mais valiosas do conhecimento',
                  texto:
                      'Junte arquivos de estudos, livros, artigos, vídeos — tudo o que encontrar de mais valioso — e plante aqui para nunca se esquecer desse conhecimento rico.',
                ),
                const SizedBox(height: 8),
                const _Aside(
                  emoji: '🌳',
                  titulo: 'Hierarquia',
                  texto: 'H1 ⇒ Grande área do conhecimento · H2 ⇒ Sub-áreas · H3 ⇒ Estudos de cada sub-área',
                ),
                const SizedBox(height: 8),
                _Aside(
                  emoji: '🖍️',
                  titulo: 'Código de cores',
                  conteudo: Wrap(
                    spacing: 10,
                    runSpacing: 4,
                    children: [
                      for (final (_, label, cor) in kCoresDestaque)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(color: Color(cor), borderRadius: BorderRadius.circular(3)),
                            ),
                            const SizedBox(width: 5),
                            Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                          ],
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                const SecaoTitulo('Sumário', icon: Icons.list_alt_rounded),
                if (todas.isEmpty)
                  const Text(
                    'Comece por uma grande área (ex.: Negócios, Saúde, Espiritualidade).',
                    style: TextStyle(color: kCerTextSec),
                  ),
                ...arvore(null),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Aside extends StatelessWidget {
  final String emoji;
  final String titulo;
  final String? texto;
  final Widget? conteudo;
  const _Aside({required this.emoji, required this.titulo, this.texto, this.conteudo});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: kCerSurface,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: kCerBorder),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(emoji, style: const TextStyle(fontSize: 18)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titulo.toUpperCase(),
                style: const TextStyle(color: _verde, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1),
              ),
              const SizedBox(height: 4),
              if (texto != null) Text(texto!, style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.4)),
              ?conteudo,
            ],
          ),
        ),
      ],
    ),
  );
}

/// Página de uma semente: conteúdo, destaques por cor, links, arquivos e sub-níveis.
class SementeScreen extends ConsumerWidget {
  final String id;
  const SementeScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(sementeProvider(id))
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
        data: (d) => _SementeEditor(key: ValueKey(d.semente.id), d: d),
      );
}

class _SementeEditor extends ConsumerStatefulWidget {
  final SementeDetalhe d;
  const _SementeEditor({super.key, required this.d});

  @override
  ConsumerState<_SementeEditor> createState() => _SementeEditorState();
}

class _SementeEditorState extends ConsumerState<_SementeEditor> {
  Semente get s => widget.d.semente;
  late final _titulo = TextEditingController(text: s.titulo);
  late final _icone = TextEditingController(text: s.icone);
  late final _conteudo = TextEditingController(text: s.conteudo);
  late final List<(TextEditingController, String)> _destaques = [
    for (final x in s.destaques) (TextEditingController(text: x.texto), x.cor),
  ];
  late final List<(TextEditingController, TextEditingController)> _links = [
    for (final l in s.links) (TextEditingController(text: l.titulo), TextEditingController(text: l.url)),
  ];
  late final List<ArquivoLivro> _arquivos = [...s.arquivos];
  bool _salvando = false;
  bool _enviando = false;

  @override
  void dispose() {
    for (final c in [
      _titulo,
      _icone,
      _conteudo,
      for (final d in _destaques) d.$1,
      for (final l in _links) ...[l.$1, l.$2],
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _salvar() async {
    setState(() => _salvando = true);
    try {
      await ref.read(cerebroRepositoryProvider).salvarSemente({
        'id': s.id,
        'titulo': _titulo.text.trim(),
        'icone': _icone.text.trim(),
        'conteudo': _conteudo.text,
        'destaques': [
          for (final d in _destaques)
            if (d.$1.text.trim().isNotEmpty) {'texto': d.$1.text.trim(), 'cor': d.$2},
        ],
        'links': [
          for (final l in _links)
            if (l.$2.text.trim().isNotEmpty) {'titulo': l.$1.text.trim(), 'url': l.$2.text.trim()},
        ],
        'arquivos': [for (final a in _arquivos) a.toJson()],
      });
      invalidarAcervo(ref);
      if (mounted) {
        setState(() => _salvando = false);
        showCerSnack(context, '🌱 Semente salva.');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        showCerSnack(context, erroAmigavel(e), erro: true);
      }
    }
  }

  Future<void> _anexar() async {
    final picked = await FilePicker.pickFile(type: FileType.any);
    if (picked == null) return;
    setState(() => _enviando = true);
    try {
      final bytes = await picked.readAsBytes();
      if (bytes.length > 10 * 1024 * 1024) throw Exception('Arquivo maior que 10 MB.');
      final storageId = await ref.read(cerebroRepositoryProvider).uploadArquivo(bytes, picked.name);
      if (!mounted) return;
      setState(
        () => _arquivos.add(
          ArquivoLivro(
            storageId: storageId,
            nome: picked.name,
            mime: mimeFromFileName(picked.name),
            tamanho: bytes.length,
          ),
        ),
      );
    } catch (e) {
      if (mounted) showCerSnack(context, 'Falha ao enviar: ${erroAmigavel(e)}', erro: true);
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Future<void> _abrirArquivo(ArquivoLivro a) async {
    final url = await ref.read(cerebroRepositoryProvider).arquivoUrl(a.storageId);
    if (url != null) await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  Future<void> _novoFilho() async {
    final nivel = s.nivel + 1;
    final t = await _pedirTitulo(context, 'Nova ${kNiveisSemente[nivel]!.toLowerCase()} (H$nivel)');
    if (t == null) return;
    try {
      final id = await ref.read(cerebroRepositoryProvider).salvarSemente({'titulo': t, 'parentId': s.id});
      invalidarAcervo(ref);
      if (mounted) context.push('/cerebro/sementes/$id');
    } catch (e) {
      if (mounted) showCerSnack(context, erroAmigavel(e), erro: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    final repo = ref.read(cerebroRepositoryProvider);
    return Scaffold(
      backgroundColor: kCerBg,
      appBar: AppBar(
        backgroundColor: kCerBg,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          'H${s.nivel} · ${kNiveisSemente[s.nivel]}',
          style: const TextStyle(color: Colors.white, fontSize: 16),
        ),
        actions: [
          IconButton(
            tooltip: 'Subir',
            icon: const Icon(Icons.arrow_upward_rounded, color: Colors.white),
            onPressed: () async {
              await repo.moverSemente(s.id, -1);
              invalidarAcervo(ref);
            },
          ),
          IconButton(
            tooltip: 'Descer',
            icon: const Icon(Icons.arrow_downward_rounded, color: Colors.white),
            onPressed: () async {
              await repo.moverSemente(s.id, 1);
              invalidarAcervo(ref);
            },
          ),
          IconButton(
            tooltip: 'Excluir (com os sub-níveis)',
            icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFF87171)),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  backgroundColor: kCerSurfaceAlt,
                  title: const Text('Excluir?', style: TextStyle(color: Colors.white)),
                  content: Text(
                    d.filhos.isEmpty
                        ? 'Esta semente será excluída.'
                        : 'Esta semente e os ${d.filhos.length} sub-nível(is) serão excluídos.',
                    style: const TextStyle(color: kCerTextSec),
                  ),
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
              await repo.excluirSemente(s.id);
              invalidarAcervo(ref);
              if (context.mounted) context.pop();
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          if (d.trilha.isNotEmpty)
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final t in d.trilha) ...[
                  InkWell(
                    onTap: () => context.pushReplacement('/cerebro/sementes/${t.id}'),
                    child: Text(t.titulo, style: const TextStyle(color: kCerPrimary, fontSize: 12.5)),
                  ),
                  const Text('  ›  ', style: TextStyle(color: kCerTextSec, fontSize: 12.5)),
                ],
                Text(s.titulo, style: const TextStyle(color: kCerTextSec, fontSize: 12.5)),
              ],
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              SizedBox(
                width: 60,
                child: TextField(
                  controller: _icone,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 20),
                  decoration: cerDec(''),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _titulo,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: s.nivel == 1 ? 22 : (s.nivel == 2 ? 19 : 17),
                    fontWeight: FontWeight.w800,
                  ),
                  decoration: cerDec('Título'),
                ),
              ),
            ],
          ),
          if (s.ultimaEdicao != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '✏️ Última edição ${dataHora(s.ultimaEdicao!)}',
                style: const TextStyle(color: kCerTextSec, fontSize: 12),
              ),
            ),
          cerSecao('Conteúdo'),
          TextField(
            controller: _conteudo,
            minLines: 6,
            maxLines: 30,
            style: cerTxt.copyWith(height: 1.5),
            decoration: cerDec('Escreva o conhecimento', hint: 'Resumo, explicação com as suas palavras, aplicações…'),
          ),
          cerSecao('Destaques (código de cores)'),
          for (var i = 0; i < _destaques.length; i++)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.only(left: 10),
              decoration: BoxDecoration(
                border: Border(left: BorderSide(color: corDestaque(_destaques[i].$2), width: 4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _destaques[i].$1,
                    minLines: 1,
                    maxLines: 4,
                    style: cerTxt,
                    decoration: cerDec('Destaque'),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      for (final (cor, label, _) in kCoresDestaque)
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: ChoiceChip(
                            visualDensity: VisualDensity.compact,
                            selected: _destaques[i].$2 == cor,
                            selectedColor: corDestaque(cor).withValues(alpha: 0.35),
                            onSelected: (_) => setState(() => _destaques[i] = (_destaques[i].$1, cor)),
                            label: Text(label, style: const TextStyle(fontSize: 11)),
                            showCheckmark: false,
                          ),
                        ),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18, color: kCerTextSec),
                        onPressed: () => setState(() => _destaques.removeAt(i).$1.dispose()),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          Wrap(
            spacing: 6,
            children: [
              for (final (cor, label, _) in kCoresDestaque)
                ActionChip(
                  avatar: CircleAvatar(backgroundColor: corDestaque(cor), radius: 6),
                  label: Text('+ $label', style: const TextStyle(fontSize: 12)),
                  onPressed: () => setState(() => _destaques.add((TextEditingController(), cor))),
                ),
            ],
          ),
          cerSecao('Links (livros, artigos, vídeos)'),
          for (var i = 0; i < _links.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(controller: _links[i].$1, style: cerTxt, decoration: cerDec('Título')),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _links[i].$2,
                      keyboardType: TextInputType.url,
                      style: cerTxt,
                      decoration: cerDec('https://…'),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.open_in_new_rounded, size: 18, color: kCerTextSec),
                    onPressed: () {
                      final u = Uri.tryParse(_links[i].$2.text.trim());
                      if (u != null && u.hasScheme) launchUrl(u, mode: LaunchMode.externalApplication);
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18, color: kCerTextSec),
                    onPressed: () => setState(() {
                      final l = _links.removeAt(i);
                      l.$1.dispose();
                      l.$2.dispose();
                    }),
                  ),
                ],
              ),
            ),
          TextButton.icon(
            icon: const Icon(Icons.link_rounded),
            label: const Text('Adicionar link'),
            onPressed: () => setState(() => _links.add((TextEditingController(), TextEditingController()))),
          ),
          cerSecao('Arquivos de estudo'),
          for (final a in _arquivos)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.insert_drive_file_rounded, color: kCerTextSec),
              title: Text(a.nome, style: const TextStyle(color: Colors.white)),
              onTap: () => _abrirArquivo(a),
              trailing: IconButton(
                icon: const Icon(Icons.close_rounded, size: 18, color: kCerTextSec),
                onPressed: () => setState(() => _arquivos.remove(a)),
              ),
            ),
          TextButton.icon(
            icon: _enviando
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.attach_file_rounded),
            label: const Text('Anexar arquivo (até 10 MB)'),
            onPressed: _enviando ? null : _anexar,
          ),
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _verde, minimumSize: const Size.fromHeight(50)),
            onPressed: _salvando ? null : _salvar,
            child: Text(_salvando ? 'Salvando…' : 'Salvar semente'),
          ),
          if (s.nivel == 3) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: kCerBorder),
              ),
              icon: const Icon(Icons.psychology_alt_rounded),
              label: const Text('🧠 Nível de aprendizado deste estudo'),
              onPressed: () => context.push(rotaNivel('semente', s.id, nome: s.titulo)),
            ),
          ],
          if (s.destaques.any((x) => x.cor == 'laranja' || x.cor == 'vermelho')) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: kCerBorder),
              ),
              icon: const Icon(Icons.view_module_rounded),
              label: const Text('📋 Transformar destaques 🟧🟥 em conceitos'),
              onPressed: () async {
                try {
                  final n = await ref.read(cerebroRepositoryProvider).conceitosDeDestaques(s.id);
                  if (context.mounted) {
                    showCerSnack(
                      context,
                      n == 0
                          ? 'Todos os destaques já viraram conceitos.'
                          : '📋 $n conceito(s) criado(s). Ligue-os a um tópico.',
                    );
                  }
                } catch (e) {
                  if (context.mounted) showCerSnack(context, erroAmigavel(e), erro: true);
                }
              },
            ),
          ],
          if (s.nivel < 3) ...[
            const SizedBox(height: 24),
            SecaoTitulo(
              '${kNiveisSemente[s.nivel + 1]}s (H${s.nivel + 1})',
              icon: Icons.account_tree_rounded,
              trailing: TextButton(onPressed: _novoFilho, child: const Text('+ Adicionar')),
            ),
            if (d.filhos.isEmpty) const Text('Nenhum ainda.', style: TextStyle(color: kCerTextSec, fontSize: 13)),
            for (final f in d.filhos)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Text(f.icone ?? (f.nivel == 2 ? '🌿' : '🌱'), style: const TextStyle(fontSize: 18)),
                title: Text(f.titulo, style: const TextStyle(color: Colors.white)),
                trailing: const Icon(Icons.chevron_right_rounded, color: kCerTextSec),
                onTap: () => context.push('/cerebro/sementes/${f.id}'),
              ),
          ],
        ],
      ),
    );
  }
}

/// "Mais" do Segundo Cérebro: Tópicos, Fontes, Frases e Insights.
class CerMaisScreen extends StatelessWidget {
  const CerMaisScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const itens = [
      ('🌱', 'Sementes do Conhecimento', 'Áreas H1 · sub-áreas H2 · estudos H3.', '/cerebro/sementes'),
      ('🔁', 'Fluxograma PCLR', 'Meta → pesquisa → captura → lapidação → repetição → aplicação.', '/cerebro/pclr'),
      ('🎯', 'Metas anuais', 'O que estudar para atingir cada meta do ano.', '/cerebro/metas'),
      ('📥', 'Importar', 'Kindle, Readwise e Notion para dentro do cérebro.', '/cerebro/importar'),
      ('🧑‍🎓', 'Vida Acadêmica', 'Disciplinas, provas e revisão antes da prova.', '/cerebro/academico'),
      ('🏷️', 'Tópicos', 'O elo entre livros, cursos, pesquisas e insights.', '/cerebro/topicos'),
      ('✨', 'Fontes de inspiração', 'Quem e o que te inspira.', '/cerebro/fontes'),
      ('💬', 'Frases', 'Banco de frases e a frase do dia.', '/cerebro/frases'),
      ('💡', 'Insights', 'Ideias e aprendizados conectados à execução.', '/cerebro/insights'),
      ('🧠', 'Níveis do Aprendizado', 'Conceitos → prática deliberada → maestria.', '/cerebro/aprendizado'),
      ('🔁', 'Revisar hoje', 'Revisão espaçada: internalize o que importa.', '/cerebro/revisar'),
      ('🎯', 'Hierarquia do Aprendizado', 'Conceitos ⊂ tópicos ⊂ skills.', '/cerebro/hierarquia'),
      ('📋', 'Conceitos', 'Pequenos blocos de informação.', '/cerebro/conceitos'),
      ('🌐', '5 Camadas', 'Da aquisição ao resultado medido.', '/cerebro/camadas'),
      ('🧪', 'Estudos autorais', 'Misture tópicos e habilidades numa tese sua.', '/cerebro/estudos'),
      ('💡', 'Ideias de aplicação', 'Brainstorm nos projetos e mensuração.', '/cerebro/ideias'),
    ];
    return Scaffold(
      backgroundColor: kCerBg,
      bottomNavigationBar: const CerBottomNav(index: 4),
      appBar: AppBar(
        backgroundColor: kCerBg,
        surfaceTintColor: Colors.transparent,
        title: const Text('Mais', style: TextStyle(color: Colors.white)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final (emoji, titulo, sub, rota) in itens)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: CerCard(
                onTap: () => context.push(rota),
                child: Row(
                  children: [
                    Text(emoji, style: const TextStyle(fontSize: 26)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            titulo,
                            style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
                          ),
                          Text(sub, style: const TextStyle(color: kCerTextSec, fontSize: 12.5)),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: kCerTextSec),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
