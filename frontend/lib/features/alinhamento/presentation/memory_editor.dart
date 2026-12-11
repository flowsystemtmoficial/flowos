import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import '../data/triforce_memory.dart';
import 'alinhamento_theme.dart';
import 'company_text_form.dart' show confirmCompanyDiscard;
import 'memory_form.dart';

Future<void> editTriforceMemory(
  BuildContext context, [
  MemoryRow row = const {},
]) => showDialog(
  context: context,
  barrierDismissible: false,
  builder: (_) => MemoryEditor(row: row),
);

class MemoryEditor extends ConsumerStatefulWidget {
  final MemoryRow row;
  const MemoryEditor({super.key, required this.row});
  @override
  ConsumerState<MemoryEditor> createState() => _MemoryEditorState();
}

class _MemoryEditorState extends ConsumerState<MemoryEditor> {
  late final draft = MemoryDraft(widget.row);
  late final String initial;
  bool busy = false, allowClose = false;
  String? error;
  @override
  void initState() {
    super.initState();
    initial = jsonEncode(draft.payload);
  }

  @override
  void dispose() {
    draft.dispose();
    super.dispose();
  }

  Future<void> close({bool saved = false}) async {
    if (busy) return;
    if (!saved &&
        jsonEncode(draft.payload) != initial &&
        !await confirmCompanyDiscard(context)) {
      return;
    }
    if (!mounted) return;
    setState(() => allowClose = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context);
    });
  }

  Future<void> save() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await ref.read(memoryRepositoryProvider).save(draft.payload);
      ref.invalidate(memoryEntriesProvider);
      if (mounted) {
        setState(() => busy = false);
        await close(saved: true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = '$e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: allowClose,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop) close();
    },
    child: Dialog.fullscreen(
      backgroundColor: kAlnBackground,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          automaticallyImplyLeading: false,
          leading: IconButton(
            onPressed: busy ? null : close,
            icon: const Icon(Icons.close),
          ),
          title: FlowAppBarTitle(
            title: widget.row['id'] == null
                ? 'Adicionar memória'
                : 'Editar memória',
            icon: Icons.bookmarks_outlined,
          ),
        ),
        body: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 850),
                    child: MemoryForm(
                      draft: draft,
                      enabled: !busy,
                      onChanged: () => setState(() {}),
                    ),
                  ),
                ),
              ),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  error!,
                  style: alnText(12, color: Colors.orangeAccent),
                ),
              ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: FilledButton.icon(
                  onPressed: busy ? null : save,
                  icon: const Icon(Icons.save_outlined),
                  label: Text(busy ? 'Salvando…' : 'Salvar memória'),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
