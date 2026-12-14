import 'dart:async';
import 'package:flutter/material.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import '../data/triforce_memory.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'memory_entries.dart';
import 'memory_card.dart' show confirmMemoryRemoval;
import 'memory_filters.dart';
import 'memory_editor.dart';

class MemoryScreen extends ConsumerStatefulWidget {
  const MemoryScreen({super.key});
  @override
  ConsumerState<MemoryScreen> createState() => _MemoryScreenState();
}

class _MemoryScreenState extends ConsumerState<MemoryScreen> {
  String search = '', category = '', scope = '';
  int offset = 0;
  bool exporting = false, busy = false;
  String? error;
  Timer? debounce;
  MemoryFilter get filter =>
      (search: search, category: category, scope: scope, offset: offset);
  @override
  void dispose() {
    debounce?.cancel();
    super.dispose();
  }

  void onSearch(String value) {
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) {
        setState(() {
          search = value;
          offset = 0;
        });
      }
    });
  }

  Future<void> change(
    MemoryRow row, {
    String? toggle,
    bool remove = false,
  }) async {
    if (busy) return;
    if (remove) {
      final confirmed = await confirmMemoryRemoval(context);
      if (confirmed != true || !mounted) return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final repository = ref.read(memoryRepositoryProvider);
      if (remove) {
        await repository.remove(row);
      } else {
        await repository.save({...row, toggle!: row[toggle] != true});
      }
      ref.invalidate(memoryEntriesProvider);
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlnScaffold(
    backgroundColor: kAlnBackground,
    mostrarAssistente: false,
    bottomNavigationBar: AlnBottomNav(
      index: MediaQuery.sizeOf(context).width >= 800
          ? AlnBottomNav.memoria
          : AlnBottomNav.mentor,
    ),
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      title: const FlowAppBarTitle(
        title: 'Memória do Triforce',
        icon: Icons.bookmarks_outlined,
      ),
      actions: [
        IconButton(
          tooltip: 'Abrir Jarvis',
          onPressed: () => context.go('/alinhamento/mentor'),
          icon: const Icon(Icons.auto_awesome),
        ),
      ],
    ),
    body: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 920),
        child: Padding(
          padding: EdgeInsets.all(
            MediaQuery.sizeOf(context).width >= 800 ? 24 : 16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Contexto, decisões e aprendizados que você quer preservar.',
                style: alnText(13, color: kAlnTextSec),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SegmentedButton<bool>(
                    showSelectedIcon: false,
                    style: const ButtonStyle(
                      visualDensity: VisualDensity.compact,
                    ),
                    segments: const [
                      ButtonSegment(value: false, label: Text('Memórias')),
                      ButtonSegment(value: true, label: Text('Exportar')),
                    ],
                    selected: {exporting},
                    onSelectionChanged: (s) =>
                        setState(() => exporting = s.first),
                  ),
                  FilledButton.icon(
                    onPressed: () => editTriforceMemory(context),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Adicionar memória'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              MemoryFilters(
                category: category,
                scope: scope,
                onSearch: onSearch,
                onCategory: (value) => setState(() {
                  category = value;
                  offset = 0;
                }),
                onScope: (value) => setState(() {
                  scope = value;
                  offset = 0;
                }),
              ),
              const SizedBox(height: 14),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    error!,
                    style: alnText(12, color: Colors.orangeAccent),
                  ),
                ),
              Expanded(
                child: ref
                    .watch(memoryEntriesProvider(filter))
                    .when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (error, _) => Center(
                        child: TextButton(
                          onPressed: () =>
                              ref.invalidate(memoryEntriesProvider(filter)),
                          child: const Text(
                            'Não foi possível carregar. Tentar novamente',
                          ),
                        ),
                      ),
                      data: (data) => MemoryEntries(
                        data: data,
                        exporting: exporting,
                        busy: busy,
                        offset: offset,
                        onPage: (value) => setState(() => offset = value),
                        onEdit: (row) => editTriforceMemory(context, row),
                        onPin: (row) => change(row, toggle: 'pinned'),
                        onToggle: (row) => change(row, toggle: 'use_in_mentor'),
                        onDelete: (row) => change(row, remove: true),
                      ),
                    ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
