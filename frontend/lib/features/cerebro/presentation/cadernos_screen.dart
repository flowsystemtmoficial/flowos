import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/caderno.dart';
import '../data/cerebro_repository.dart';
import 'cer_widgets.dart';
import 'cerebro_theme.dart';

const _kCoresCapa = [
  Color(0xFF8B7CF6),
  Color(0xFF60A5FA),
  Color(0xFF10B981),
  Color(0xFFFBBF24),
  Color(0xFFF472B6),
  Color(0xFFF87171),
];

/// Lista de cadernos de notas escritos à mão (caneta/stylus no tablet).
class CadernosScreen extends ConsumerWidget {
  const CadernosScreen({super.key});

  Future<void> _novo(BuildContext context, WidgetRef ref) async {
    final r = await _dialogoCaderno(context);
    if (r == null) return;
    try {
      final id = await ref.read(cerebroRepositoryProvider).salvarCaderno(r);
      ref.invalidate(cadernosProvider);
      if (context.mounted) context.push('/cerebro/cadernos/$id');
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _editar(BuildContext context, WidgetRef ref, CadernoResumo c) async {
    final r = await _dialogoCaderno(context, atual: c);
    if (r == null) return;
    final repo = ref.read(cerebroRepositoryProvider);
    try {
      if (r.isEmpty) {
        await repo.excluirCaderno(c.id);
      } else {
        await repo.salvarCaderno({...r, 'id': c.id});
      }
      ref.invalidate(cadernosProvider);
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  /// Retorna {titulo, cor}, {} para excluir, ou null se cancelou.
  Future<Map<String, dynamic>?> _dialogoCaderno(BuildContext context, {CadernoResumo? atual}) {
    final titulo = TextEditingController(text: atual?.titulo);
    var cor = atual?.cor ?? _kCoresCapa.first;
    return showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          backgroundColor: kCerSurfaceAlt,
          title: Text(atual == null ? 'Novo caderno' : 'Caderno', style: const TextStyle(color: Colors.white)),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(controller: titulo, autofocus: true, style: cerTxt, decoration: cerDec('Nome do caderno')),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  children: [
                    for (final c in _kCoresCapa)
                      GestureDetector(
                        onTap: () => setState(() => cor = c),
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: c,
                            shape: BoxShape.circle,
                            border: Border.all(color: cor == c ? Colors.white : Colors.transparent, width: 2.5),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            if (atual != null)
              TextButton(
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: ctx,
                    builder: (c2) => AlertDialog(
                      title: const Text('Excluir caderno?'),
                      content: const Text('Todas as páginas e escritas serão apagadas. Não dá para desfazer.'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(c2, false), child: const Text('Cancelar')),
                        TextButton(onPressed: () => Navigator.pop(c2, true), child: const Text('Excluir')),
                      ],
                    ),
                  );
                  if (ok == true && ctx.mounted) Navigator.pop(ctx, <String, dynamic>{});
                },
                child: const Text('Excluir', style: TextStyle(color: Color(0xFFF87171))),
              ),
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: kCerPrimary),
              onPressed: () {
                if (titulo.text.trim().isEmpty) return;
                final hex = (cor.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();
                Navigator.pop(ctx, <String, dynamic>{'titulo': titulo.text.trim(), 'cor': '#$hex'});
              },
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(cadernosProvider);
    return Scaffold(
      backgroundColor: kCerBg,
      appBar: AppBar(
        backgroundColor: kCerBg,
        title: const Text('Cadernos', style: TextStyle(color: Colors.white)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kCerPrimary,
        onPressed: () => _novo(context, ref),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Novo caderno'),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('$e', style: const TextStyle(color: kCerTextSec), textAlign: TextAlign.center),
          ),
        ),
        data: (cadernos) {
          if (cadernos.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Nenhum caderno ainda.\nCrie um e escreva com a caneta no tablet.',
                  style: TextStyle(color: kCerTextSec),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () async => ref.refresh(cadernosProvider.future),
            child: GridView.builder(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 220,
                childAspectRatio: 0.78,
                crossAxisSpacing: 14,
                mainAxisSpacing: 14,
              ),
              itemCount: cadernos.length,
              itemBuilder: (_, i) {
                final c = cadernos[i];
                return InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => context.push('/cerebro/cadernos/${c.id}').then((_) => ref.invalidate(cadernosProvider)),
                  onLongPress: () => _editar(context, ref, c),
                  child: Container(
                    decoration: BoxDecoration(
                      color: kCerSurface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: kCerBorder),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: Container(
                            color: c.cor.withValues(alpha: 0.9),
                            alignment: Alignment.center,
                            child: const Icon(Icons.draw_outlined, size: 44, color: Colors.white70),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      c.titulo,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${c.paginas} ${c.paginas == 1 ? 'página' : 'páginas'}'
                                      '${c.atualizadoEm == null ? '' : ' · ${dataLonga(c.atualizadoEm!)}'}',
                                      style: const TextStyle(color: kCerTextSec, fontSize: 11.5),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Renomear / excluir',
                                icon: const Icon(Icons.more_vert, size: 18, color: kCerTextSec),
                                onPressed: () => _editar(context, ref, c),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
