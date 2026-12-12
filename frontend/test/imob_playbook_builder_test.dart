import 'dart:convert';

import 'package:flow_os/features/alinhamento/data/business.dart';
import 'package:flow_os/features/alinhamento/data/imob_playbook_builder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('monta o playbook só com o que está preenchido', () {
    final market = {
      'id': 'm1',
      'details': {
        'market_map_json': jsonEncode({
          'resumo': 'Mercado imobiliário local',
          'tese_uma_linha': 'Corretor perde lead por demora',
          'tendencias': ['IA no atendimento', ''],
        }),
      },
    };
    final persona = BizPersona.fromJson({
      'infrastructure_id': 'i1',
      'name': 'Corretor autônomo',
      'central_problem': 'Responde tarde',
    });
    final pb = buildImobPlaybook(market: market, infra: null, personas: [persona], generatedAt: '01/01/2026');

    expect(pb.sections.map((s) => s.id), contains('persona'));
    expect(pb.sections.firstWhere((s) => s.id == 'mercado').isEmpty, isFalse);
    expect(pb.sections.firstWhere((s) => s.id == 'marca').isEmpty, isTrue);

    final md = pb.toMarkdown(includeEmpty: false);
    expect(md, contains('# Playbook ImobGrowth'));
    expect(md, contains('Mercado imobiliário local'));
    expect(md, contains('IA no atendimento'));
    expect(md, contains('**Problema central:** Responde tarde'));
    expect(md, isNot(contains('Marca')));

    final only = pb.toMarkdown(only: {'persona'});
    expect(only, isNot(contains('Mercado imobiliário local')));
    expect(jsonDecode(pb.toJson(only: {'persona'}))['secoes'], hasLength(1));
  });
}
