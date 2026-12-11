import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import '../data/company_map.dart';
import '../data/opportunity.dart';
import 'alinhamento_theme.dart';
import 'company_text_form.dart';
import 'opportunity_draft.dart';
import 'opportunity_scores.dart';
import 'opportunity_source.dart';

Future<void> editOpportunity(
  BuildContext context,
  String id,
  CompanyRow row,
  List<CompanyRow> processes,
) => showDialog(
  context: context,
  barrierDismissible: false,
  builder: (_) =>
      OpportunityEditor(infrastructureId: id, row: row, processes: processes),
);

class OpportunityEditor extends ConsumerStatefulWidget {
  final String infrastructureId;
  final CompanyRow row;
  final List<CompanyRow> processes;
  const OpportunityEditor({
    super.key,
    required this.infrastructureId,
    required this.row,
    required this.processes,
  });
  @override
  ConsumerState<OpportunityEditor> createState() => _OpportunityEditorState();
}

class _OpportunityEditorState extends ConsumerState<OpportunityEditor> {
  late final draft = OpportunityDraft(widget.row);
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
          .read(opportunityRepositoryProvider)
          .save(widget.infrastructureId, draft.payload);
      ref.invalidate(opportunityMatrixProvider(widget.infrastructureId));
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
          title: const FlowAppBarTitle(
            title: 'Avaliar oportunidade',
            icon: Icons.grid_view_outlined,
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
                        OpportunitySource(
                          draft: draft,
                          processes: widget.processes,
                          enabled: !busy,
                          onChanged: () => setState(() {}),
                        ),
                        CompanyTextFields(
                          controllers: draft.controllers,
                          labels: {
                            for (final key in ['title', 'problem', 'proposal'])
                              key: opportunityDetailLabels[key]!,
                          },
                          enabled: !busy,
                        ),
                        const SizedBox(height: 16),
                        OpportunityScores(
                          draft: draft,
                          enabled: !busy,
                          onChanged: () => setState(() {}),
                        ),
                        DropdownButtonFormField<String>(
                          initialValue: draft.state,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Etapa',
                            border: OutlineInputBorder(),
                          ),
                          items: [
                            for (final entry in opportunityStateLabels.entries)
                              DropdownMenuItem(
                                value: entry.key,
                                child: Text(entry.value),
                              ),
                          ],
                          onChanged: busy
                              ? null
                              : (value) => setState(() => draft.state = value!),
                        ),
                        const SizedBox(height: 16),
                        CompanyTextFields(
                          controllers: draft.controllers,
                          labels: {
                            for (final entry
                                in opportunityDetailLabels.entries.where(
                                  (e) => ![
                                    'title',
                                    'problem',
                                    'proposal',
                                  ].contains(e.key),
                                ))
                              entry.key: entry.value,
                            'due_date': 'Prazo de execução (AAAA-MM-DD)',
                          },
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
                  icon: const Icon(Icons.save_outlined),
                  label: Text(busy ? 'Salvando…' : 'Salvar avaliação'),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
