import 'dart:convert';
import '../data/company_map.dart';
import 'company_text_form.dart';

class CompanyDraft {
  final String kind;
  final CompanyRow record;
  final String? stageId;
  CompanyDraft(this.kind, this.record, this.stageId) {
    initial = snapshot();
  }
  late final labels = kind == 'process'
      ? {
          if ('${record['activity_id']}'.startsWith('custom_'))
            'name': 'Nome da atividade',
          ...companyProcessLabels,
        }
      : kind == 'stage'
      ? companyStageLabels
      : companyProfileLabels;
  late final controllers = companyControllers(
    labels,
    kind == 'process'
        ? {...companyRow(record['details']), 'name': record['name']}
        : kind == 'stage'
        ? companyRow(record['value_flow'])[stageId]
        : record['profile'],
  );
  late String applicability = '${record['applicability'] ?? 'avaliar'}',
      maturity = '${record['maturity'] ?? 'desconhecida'}',
      priority = '${record['priority'] ?? 'media'}';
  late final String initial;
  String snapshot() => jsonEncode([
    companyControllerValues(controllers),
    applicability,
    maturity,
    priority,
  ]);
  bool get dirty => snapshot() != initial;
  CompanyRow get payload {
    final values = companyControllerValues(controllers);
    return kind == 'process'
        ? {
            ...record,
            'name': values['name'] ?? record['name'],
            'details': values,
            'applicability': applicability,
            'maturity': maturity,
            'priority': priority,
          }
        : {
            'revision': record['revision'] ?? 0,
            'profile': kind == 'stage' ? record['profile'] : values,
            'value_flow': kind == 'stage'
                ? {...companyRow(record['value_flow']), stageId!: values}
                : record['value_flow'],
          };
  }

  void dispose() {
    for (final controller in controllers.values) {
      controller.dispose();
    }
  }
}
