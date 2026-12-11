import 'dart:convert';
import '../data/company_map.dart';
import '../data/opportunity.dart';
import 'company_text_form.dart';

class OpportunityDraft {
  final CompanyRow row;
  OpportunityDraft(this.row) {
    initial = snapshot();
  }
  late final controllers = companyControllers(
    {...opportunityDetailLabels, 'due_date': 'Prazo de execução (AAAA-MM-DD)'},
    {
      ...companyRow(row['details']),
      'title': row['title'],
      'due_date': row['due_date'],
    },
  );
  late final scores = {
    for (final key in opportunityCriteriaLabels.keys)
      key: (companyRow(row['scores'])[key] as num?)?.toInt(),
  };
  late String state = '${row['state'] ?? 'rascunho'}';
  late String? sourceId = row['source_process_id']?.toString();
  late final String initial;
  String snapshot() => jsonEncode([
    companyControllerValues(controllers),
    scores,
    state,
    sourceId,
  ]);
  bool get dirty => snapshot() != initial;
  CompanyRow get payload => {
    ...row,
    'revision': row['revision'] ?? 0,
    'title': controllers['title']!.text.trim(),
    'due_date': controllers['due_date']!.text.trim(),
    'state': state,
    'source_process_id': sourceId,
    'scores': scores,
    'details': companyControllerValues(controllers),
  };
  void dispose() {
    for (final controller in controllers.values) {
      controller.dispose();
    }
  }
}
