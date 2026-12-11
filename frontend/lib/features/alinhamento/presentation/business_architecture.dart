import 'package:flutter/material.dart';
import '../data/business_architecture.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart' show alnInputDecoration;

class BizArchitectureDraft {
  final Map<String, TextEditingController> fields;
  BizArchitectureDraft(Map<String, String>? value)
    : fields = {
        for (final field in bizArchitectureFields.keys)
          field: TextEditingController(
            text: value?[field] ?? bizArchitectureDefaults[field],
          ),
      };
  Map<String, dynamic> toJson() => {
    'version': 1,
    'pattern': 'ai-first',
    for (final entry in fields.entries) entry.key: entry.value.text.trim(),
  };
  void dispose() {
    for (final controller in fields.values) {
      controller.dispose();
    }
  }
}

class BizArchitecture extends StatelessWidget {
  final Map<String, String>? value;
  final BizArchitectureDraft? draft;
  const BizArchitecture({super.key, this.value, this.draft});
  @override
  Widget build(BuildContext context) => ExpansionTile(
    title: Text(
      'Arquitetura base · AI-first',
      style: alnText(15, weight: FontWeight.w800),
    ),
    subtitle: Text(
      'Contexto → decisão → ação → resultado',
      style: alnText(12, color: kAlnTextSec),
    ),
    children: [
      Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Modelo base para adaptar ao negócio. A arquitetura orienta a implementação; não ativa agentes ou integrações.',
              style: alnText(12, color: kAlnTextSec),
            ),
            const SizedBox(height: 12),
            for (final entry in bizArchitectureFields.entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: draft != null
                    ? TextFormField(
                        controller: draft!.fields[entry.key],
                        maxLines: 3,
                        maxLength: 4000,
                        style: alnText(13),
                        decoration: alnInputDecoration(
                          label: entry.value,
                        ).copyWith(counterText: ''),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.value,
                            style: alnText(12, weight: FontWeight.w700),
                          ),
                          Text(
                            (value?[entry.key] ?? '').isEmpty
                                ? 'A definir'
                                : value![entry.key]!,
                            style: alnText(13, color: kAlnTextSec),
                          ),
                        ],
                      ),
              ),
          ],
        ),
      ),
    ],
  );
}
