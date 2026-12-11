import 'package:flutter_test/flutter_test.dart';
import 'package:flow_os/features/alinhamento/data/business_system.dart';

void main() {
  test('funil preserva metas e caminhos de retorno', () {
    final stages = leadSystemTemplate();
    final byId = {for (final stage in stages) stage['id']: stage};
    for (final entry in {'aquisicao': 15, 'quente': 5, 'morno': 45, 'frio': 20, 'agendamento': 60, 'conteudo': 20}.entries) {
      expect(byId[entry.key]!['target'], entry.value);
    }
    expect((byId['nutricao']!['transitions'] as List).single['to'], 'morno');
    expect((byId['followup']!['transitions'] as List).map((e) => e['to']), ['fechamento', 'call']);
    for (final stage in stages) {
      for (final edge in stage['transitions'] as List) {
        expect(byId.containsKey(edge['to']), isTrue);
      }
    }
    final second = leadSystemTemplate();
    stages.first['name'] = 'Alterado';
    expect(second.first['name'], isNot('Alterado'));
  });
}
