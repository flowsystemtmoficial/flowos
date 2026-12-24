import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/vida.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'registros_widgets.dart' show AlnSubSecao;
import 'segundo_cerebro_habilidades.dart';
import 'segundo_cerebro_estudos.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

const kCorCerebro = Color(0xFFF472B6);

/// Cria/edita uma nota do Segundo Cérebro. Retorna os campos, {} para excluir, ou null.
Future<Map<String, dynamic>?> editarNota(BuildContext context, {NotaCerebro? nota, CategoriaPara? paraInicial}) {
  final titulo = TextEditingController(text: nota?.titulo);
  final texto = TextEditingController(text: nota?.texto);
  final tags = TextEditingController(text: nota?.tags.join(', '));
  var para = nota?.para ?? paraInicial ?? CategoriaPara.inbox;
  var fixada = nota?.fixada ?? false;
  return showDialog<Map<String, dynamic>>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        backgroundColor: kAlnSurfaceAlt,
        title: Text(nota == null ? '🧠 Nova nota' : '🧠 Nota', style: alnText(17, weight: FontWeight.w800)),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: titulo,
                  style: alnText(14),
                  decoration: alnInputDecoration(label: 'Título (opcional)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: texto,
                  autofocus: nota == null,
                  minLines: 4,
                  maxLines: 14,
                  textCapitalization: TextCapitalization.sentences,
                  style: alnText(14),
                  decoration: alnInputDecoration(hint: 'Ideia, insight, referência, resumo…'),
                ),
                const SizedBox(height: 10),
                Text('Organizar (PARA)', style: alnText(12, color: kAlnTextSec)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final c in CategoriaPara.values)
                      ChoiceChip(
                        selected: para == c,
                        onSelected: (_) => setState(() => para = c),
                        label: Text('${c.emoji} ${c.label}'),
                        showCheckmark: false,
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: tags,
                  style: alnText(14),
                  decoration: alnInputDecoration(label: 'Tags (separadas por vírgula)'),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: fixada,
                  onChanged: (v) => setState(() => fixada = v == true),
                  title: Text('📌 Fixar no topo', style: alnText(13.5)),
                ),
                if (nota?.refTitulo != null)
                  Text('🔗 Ligada a: ${nota!.refTitulo}', style: alnText(12, color: kAlnTextSec)),
              ],
            ),
          ),
        ),
        actions: [
          if (nota != null)
            TextButton(
              onPressed: () => Navigator.pop(ctx, <String, dynamic>{}),
              child: const Text('Excluir', style: TextStyle(color: Color(0xFFF87171))),
            ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
            onPressed: () {
              if (texto.text.trim().isEmpty) return;
              Navigator.pop(ctx, <String, dynamic>{
                'titulo': titulo.text.trim(),
                'texto': texto.text.trim(),
                'para': para.api,
                'fixada': fixada,
                'tags': [
                  for (final t in tags.text.split(','))
                    if (t.trim().isNotEmpty) t.trim(),
                ],
              });
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    ),
  );
}

Future<void> _aplicarNota(
  BuildContext context,
  WidgetRef ref,
  NotaCerebro? nota,
  Map<String, dynamic>? r, {
  Map<String, dynamic> extra = const {},
}) async {
  if (r == null) return;
  final repo = ref.read(alinhamentoRepositoryProvider);
  try {
    if (nota == null) {
      await repo.createNota({...r, ...extra});
    } else if (r.isEmpty) {
      await repo.deleteNota(nota.id);
    } else {
      await repo.updateNota(nota.id, r);
    }
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
  }
  ref.invalidate(notasProvider);
  ref.invalidate(octogonoProvider);
}

/// Segundo Cérebro (integrado ao app Cérebro): notas organizadas pelo método PARA + biblioteca.
class SegundoCerebroScreen extends ConsumerStatefulWidget {
  const SegundoCerebroScreen({super.key});

  @override
  ConsumerState<SegundoCerebroScreen> createState() => _SegundoCerebroScreenState();
}

class _SegundoCerebroScreenState extends ConsumerState<SegundoCerebroScreen> {
  CategoriaPara? _filtro;
  String _busca = '';

  @override
  Widget build(BuildContext context) {
    final notas = ref.watch(notasProvider(null));
    final biblioteca = ref.watch(bibliotecaProvider).value;
    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.cerebro),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('🧠 Segundo Cérebro', style: alnText(18, weight: FontWeight.w800)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kCorCerebro,
        foregroundColor: Colors.white,
        onPressed: () async {
          final r = await editarNota(context, paraInicial: _filtro);
          if (context.mounted) await _aplicarNota(context, ref, null, r);
        },
        icon: const Text('🧠'),
        label: const Text('Capturar'),
      ),
      body: notas.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(notasProvider(null))),
        data: (d) {
          final busca = _busca.toLowerCase();
          final lista = d.notas.where((n) {
            if (_filtro != null && n.para != _filtro) return false;
            if (busca.isEmpty) return true;
            return '${n.titulo ?? ''} ${n.texto} ${n.tags.join(' ')}'.toLowerCase().contains(busca);
          }).toList();
          return ListView(
            padding: const EdgeInsets.only(bottom: 96),
            children: [
              AlnCentro(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const AlnCitacao(
                      'Sua mente é para ter ideias, não para guardá-las. Capture, organize (PARA) e use na hora certa. '
                      'As notas ficam no seu app Segundo Cérebro.',
                    ),
                    const SizedBox(height: 12),
                    const AlnLinksRapidos(links: [
                      ('🗺️', 'Mapas Mentais', '/alinhamento/mapas-mentais'),
                      ('📚', 'Biblioteca de Livros', '/cerebro/biblioteca'),
                      ('🧠', 'Habilidades', '/alinhamento/habilidades'),
                      ('🎓', 'Cursos', '/cerebro/cursos'),
                      ('🔎', 'Pesquisas', '/cerebro/pesquisas'),
                    ]),
                    const SizedBox(height: 14),
                    const SegundoCerebroHabilidades(),
                    const SizedBox(height: 20),
                    const SegundoCerebroEstudos(),
                    const SizedBox(height: 20),
                    TextField(
                      style: alnText(14),
                      decoration: alnInputDecoration(hint: '🔎 Buscar nas notas'),
                      onChanged: (v) => setState(() => _busca = v),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        ChoiceChip(
                          selected: _filtro == null,
                          onSelected: (_) => setState(() => _filtro = null),
                          label: Text('Todas · ${d.notas.length}'),
                          showCheckmark: false,
                        ),
                        for (final c in CategoriaPara.values)
                          ChoiceChip(
                            selected: _filtro == c,
                            onSelected: (_) => setState(() => _filtro = _filtro == c ? null : c),
                            label: Text('${c.emoji} ${c.label} · ${d.notas.where((n) => n.para == c).length}'),
                            showCheckmark: false,
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (lista.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Text(
                          'Nenhuma nota aqui.',
                          textAlign: TextAlign.center,
                          style: alnText(14, color: kAlnTextSec),
                        ),
                      ),
                    for (final n in lista) _NotaCard(n: n),
                    if (biblioteca != null) ...[
                      const SizedBox(height: 24),
                      AlnSubSecao(
                        titulo: 'Biblioteca',
                        emoji: '📚',
                        cor: kCorCerebro,
                        pergunta:
                            '${biblioteca.lendo} lendo · ${biblioteca.lidosNoAno} lido(s) no ano · ${biblioteca.total} no total',
                        children: [
                          Row(
                            children: [
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  foregroundColor: kCorCerebro,
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  backgroundColor: kCorCerebro.withValues(alpha: 0.12),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                onPressed: () => context.push('/cerebro/biblioteca/novo'),
                                icon: const Icon(Icons.add_rounded, size: 16),
                                label: Text('Adicionar livro', style: alnText(12, weight: FontWeight.w700, color: kCorCerebro)),
                              ),
                              const SizedBox(width: 8),
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  foregroundColor: Colors.white70,
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  backgroundColor: Colors.white.withValues(alpha: 0.05),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                onPressed: () => context.push('/cerebro/biblioteca'),
                                icon: const Icon(Icons.menu_book_rounded, size: 16),
                                label: Text('Ver biblioteca completa', style: alnText(12, weight: FontWeight.w600)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          for (final l in biblioteca.livros.where((l) => l.status == 'lendo').take(6))
                            AlnLinha(
                              lead: const Text('📖', style: TextStyle(fontSize: 15)),
                              texto: l.titulo,
                              subtitulo: '${l.autor ?? ''}${l.autor != null ? ' · ' : ''}${l.progresso}%',
                              trailing: const Icon(Icons.chevron_right_rounded, size: 16, color: Colors.white38),
                              onTap: () => context.push('/cerebro/biblioteca/${l.id}'),
                            ),
                          if (biblioteca.lendo == 0)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Text('Nenhum livro em leitura no momento. Toque em "Adicionar livro" para começar.', style: alnText(12.5, color: kAlnTextSec)),
                            ),
                        ],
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

class _NotaCard extends ConsumerWidget {
  final NotaCerebro n;
  const _NotaCard({required this.n});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            final r = await editarNota(context, nota: n);
            if (context.mounted) await _aplicarNota(context, ref, n, r);
          },
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('${n.fixada ? '📌 ' : ''}${n.para.emoji} ', style: const TextStyle(fontSize: 13)),
                    Expanded(
                      child: Text(
                        (n.titulo ?? '').isNotEmpty ? n.titulo! : n.texto.split('\n').first,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: alnText(14, weight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                if ((n.titulo ?? '').isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      n.texto,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: alnText(12.5, color: kAlnTextSec),
                    ),
                  ),
                if (n.tags.isNotEmpty || n.refTitulo != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      [if (n.refTitulo != null) '🔗 ${n.refTitulo}', ...n.tags.map((t) => '#$t')].join('  '),
                      style: alnText(11.5, color: kCorCerebro),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Notas do Segundo Cérebro ligadas a um registro (projeto, pilar, habilidade…), com captura rápida.
class NotasRefSecao extends ConsumerWidget {
  final String refTipo;
  final String refId;
  final String refTitulo;
  const NotasRefSecao({super.key, required this.refTipo, required this.refId, required this.refTitulo});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notas = ref.watch(notasProvider('$refTipo:$refId')).value?.notas ?? const [];
    return AlnSubSecao(
      titulo: 'Segundo Cérebro',
      emoji: '🧠',
      cor: kCorCerebro,
      pergunta: 'Ideias, referências e aprendizados ligados a "$refTitulo".',
      children: [
        for (final n in notas)
          AlnLinha(
            lead: Text(n.para.emoji, style: const TextStyle(fontSize: 14)),
            texto: (n.titulo ?? '').isNotEmpty ? n.titulo! : n.texto.split('\n').first,
            subtitulo: (n.titulo ?? '').isNotEmpty ? n.texto.split('\n').first : null,
            onTap: () async {
              final r = await editarNota(context, nota: n);
              if (context.mounted) await _aplicarNota(context, ref, n, r);
            },
          ),
        AlnAddField(
          hint: 'Capturar uma nota',
          onAdd: (t) => _aplicarNota(
            context,
            ref,
            null,
            {'texto': t, 'para': refTipo == 'projeto' ? 'projeto' : (refTipo == 'pilar' ? 'area' : 'recurso')},
            extra: {'refTipo': refTipo, 'refId': refId, 'refTitulo': refTitulo},
          ),
        ),
      ],
    );
  }
}
