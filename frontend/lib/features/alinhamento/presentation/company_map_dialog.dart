import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import '../data/company_map.dart';
import 'alinhamento_theme.dart';
import 'business_widgets.dart';
import 'company_areas.dart';
import 'company_overview.dart';
import 'company_value_flow.dart';
import 'opportunity_matrix.dart';

Future<void> openCompanyMap(BuildContext context, String id, String name, {String categoryLabel = 'Lead / Empresa'}) =>
    showDialog(
      context: context,
      builder: (_) => CompanyMapDialog(infrastructureId: id, name: name, categoryLabel: categoryLabel),
    );

class CompanyMapDialog extends ConsumerStatefulWidget {
  final String infrastructureId, name;
  final String categoryLabel;
  const CompanyMapDialog({
    super.key,
    required this.infrastructureId,
    required this.name,
    this.categoryLabel = 'Lead / Empresa',
  });
  @override
  ConsumerState<CompanyMapDialog> createState() => _CompanyMapDialogState();
}

class _CompanyMapDialogState extends ConsumerState<CompanyMapDialog> {
  int tab = 0;
  bool gymExamples = false;
  @override
  Widget build(BuildContext context) => Dialog.fullscreen(
    backgroundColor: kAlnBackground,
    child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const FlowAppBarTitle(
          title: 'Mapa da empresa',
          icon: Icons.account_tree_outlined,
        ),
      ),
      body: ref
          .watch(companyMapProvider(widget.infrastructureId))
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Não foi possível carregar o mapa.', style: alnText(14)),
                  TextButton(
                    onPressed: () => ref.invalidate(
                      companyMapProvider(widget.infrastructureId),
                    ),
                    child: const Text('Tentar novamente'),
                  ),
                ],
              ),
            ),
            data: (data) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFF00E5FF).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: const Color(0xFF00E5FF).withValues(alpha: 0.35)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.business_rounded, size: 12, color: kBizCyan),
                                const SizedBox(width: 4),
                                Text(
                                  widget.categoryLabel,
                                  style: alnText(11, weight: FontWeight.w800, color: kBizCyan),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              widget.name,
                              style: alnText(14, color: Colors.white, weight: FontWeight.w700),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final entry in {
                            0: 'Visão da empresa',
                            1: 'Áreas e processos',
                            2: 'Fluxo de valor',
                            3: 'Matriz de IA',
                          }.entries)
                            ChoiceChip(
                              label: Text(entry.value),
                              selected: tab == entry.key,
                              onSelected: (_) =>
                                  setState(() => tab = entry.key),
                            ),
                          FilterChip(
                            label: const Text('Exemplos: academia'),
                            selected: gymExamples,
                            onSelected: (value) =>
                                setState(() => gymExamples = value),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    key: ValueKey(tab),
                    padding: const EdgeInsets.all(20),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1100),
                        child: switch (tab) {
                          3 => OpportunityMatrix(
                            infrastructureId: widget.infrastructureId,
                            processes: companyRows(data['processes']),
                          ),
                          1 => CompanyAreas(
                            infrastructureId: widget.infrastructureId,
                            data: data,
                            gymExamples: gymExamples,
                          ),
                          2 => CompanyValueFlow(
                            infrastructureId: widget.infrastructureId,
                            data: data,
                            gymExamples: gymExamples,
                          ),
                          _ => CompanyOverview(
                            infrastructureId: widget.infrastructureId,
                            data: data,
                          ),
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
    ),
  );
}
