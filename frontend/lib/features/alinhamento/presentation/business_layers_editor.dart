import 'package:flutter/material.dart';
import '../data/business_layers.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart' show alnInputDecoration;

class BizLayerDraft {
  final TextEditingController plan, owner, evidence;
  String status;

  /// Preservado sem edição aqui: o inventário é editado nas telas de camada.
  final List<BizLayerItem> items;
  BizLayerDraft(BizLayerPlan? value)
    : plan = TextEditingController(text: value?.plan),
      owner = TextEditingController(text: value?.owner),
      evidence = TextEditingController(text: value?.evidence),
      status = value?.status ?? 'pendente',
      items = value?.items ?? const [];
  Map<String, dynamic> toJson() => {
    'status': status,
    'plan': plan.text.trim(),
    'owner': owner.text.trim(),
    'evidence': evidence.text.trim(),
    'items': [for (final i in items) i.toJson()],
  };
  void dispose() {
    plan.dispose();
    owner.dispose();
    evidence.dispose();
  }
}

class BizLayersEditor extends StatefulWidget {
  final Map<String, BizLayerDraft> drafts;
  const BizLayersEditor({super.key, required this.drafts});
  @override
  State<BizLayersEditor> createState() => _BizLayersEditorState();
}

class _BizLayersEditorState extends State<BizLayersEditor> {
  Widget _field(
    TextEditingController controller,
    String label, {
    int lines = 1,
    int limit = 4000,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      maxLines: lines,
      maxLength: limit,
      style: alnText(14),
      decoration: alnInputDecoration(label: label).copyWith(counterText: ''),
    ),
  );
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'As 5 camadas da infraestrutura',
        style: alnText(15, weight: FontWeight.w800),
      ),
      const SizedBox(height: 6),
      Text(
        'Dado bruto → dado com contexto · Resposta → ação · Interno → cliente · Operar → provar',
        style: alnText(12, color: kAlnTextSec),
      ),
      const SizedBox(height: 10),
      for (final spec in bizLayers)
        Builder(
          builder: (context) {
            final draft = widget.drafts[spec.id]!;
            return Card(
              color: Colors.white.withValues(alpha: .04),
              child: ExpansionTile(
                title: Text(
                  '${bizLayers.indexOf(spec) + 1}. ${spec.name} · ${spec.purpose}',
                  style: alnText(14, weight: FontWeight.w700),
                ),
                subtitle: Text(
                  bizLayerStatuses[draft.status] ?? draft.status,
                  style: alnText(12, color: kAlnTextSec),
                ),
                childrenPadding: const EdgeInsets.all(12),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '${spec.items.map((item) => '• $item').join('\n')}\n\n${spec.principle}',
                      style: alnText(12, color: kAlnTextSec),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _field(
                    draft.plan,
                    'Como esta camada vai funcionar?',
                    lines: 3,
                  ),
                  _field(draft.owner, 'Responsável', limit: 160),
                  _field(
                    draft.evidence,
                    'Evidências, KPIs e referência do resultado',
                    lines: 3,
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: draft.status,
                    isExpanded: true,
                    decoration: alnInputDecoration(label: 'Estágio'),
                    dropdownColor: kAlnSurfaceAlt,
                    items: [
                      for (final entry in bizLayerStatuses.entries)
                        DropdownMenuItem(
                          value: entry.key,
                          child: Text(entry.value),
                        ),
                    ],
                    onChanged: (value) =>
                        setState(() => draft.status = value ?? draft.status),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Validar exige plano, responsável e evidência. Registra a revisão da equipe; não certifica o resultado automaticamente.',
                    style: alnText(11, color: kAlnTextSec),
                  ),
                ],
              ),
            );
          },
        ),
      const SizedBox(height: 12),
    ],
  );
}
