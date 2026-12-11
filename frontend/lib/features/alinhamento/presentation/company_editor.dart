import 'company_draft.dart';
import 'company_process_options.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import '../data/company_map.dart';
import 'alinhamento_theme.dart';
import 'company_text_form.dart';

Future<void> editCompanyMap(
  BuildContext context,
  String id,
  String kind,
  CompanyRow record, {
  String? stageId,
  String? title,
}) => showDialog(
  context: context,
  barrierDismissible: false,
  builder: (_) => CompanyEditor(
    infrastructureId: id,
    kind: kind,
    record: record,
    stageId: stageId,
    title: title,
  ),
);

class CompanyEditor extends ConsumerStatefulWidget {
  final String infrastructureId, kind;
  final CompanyRow record;
  final String? stageId, title;
  const CompanyEditor({
    super.key,
    required this.infrastructureId,
    required this.kind,
    required this.record,
    this.stageId,
    this.title,
  });
  @override
  ConsumerState<CompanyEditor> createState() => _CompanyEditorState();
}

class _CompanyEditorState extends ConsumerState<CompanyEditor> {
  late final draft = CompanyDraft(widget.kind, widget.record, widget.stageId);
  bool busy = false, allowClose = false;
  String? error;
  @override
  void dispose() {
    draft.dispose();
    super.dispose();
  }

  Future<void> close({bool saved = false}) async {
    if (busy) return;
    if (!saved && draft.dirty && !await confirmCompanyDiscard(context)) return;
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
      await ref
          .read(companyRepositoryProvider)
          .save(
            widget.kind == 'process' ? 'process' : 'profile',
            widget.infrastructureId,
            draft.payload,
          );
      ref.invalidate(companyMapProvider(widget.infrastructureId));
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
            title: widget.title ?? 'Mapear empresa',
            icon: Icons.account_tree_outlined,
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Registre o funcionamento real. Melhorias e automações propostas ficam separadas do processo atual.',
                          style: alnText(12, color: kAlnTextSec),
                        ),
                        const SizedBox(height: 18),
                        if (widget.kind == 'process')
                          CompanyProcessOptions(
                            draft: draft,
                            enabled: !busy,
                            onChanged: () => setState(() {}),
                          ),
                        CompanyTextFields(
                          controllers: draft.controllers,
                          labels: draft.labels,
                          enabled: !busy,
                        ),
                      ],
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
                  icon: busy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_outlined),
                  label: Text(busy ? 'Salvando…' : 'Salvar mapeamento'),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
