import 'package:flutter_test/flutter_test.dart';
import 'package:flow_os/features/alinhamento/data/business.dart';
import 'package:flow_os/features/alinhamento/presentation/business_architecture.dart';

void main() {
  test('infraestrutura antiga recebe base sem inventar resultado e edição preserva personalização', () {
    final legacy = BizInfra.fromJson({});
    expect(legacy.architecture.keys.length, 10);
    expect(legacy.architecture['outcome'], isEmpty);
    expect(legacy.architecture['execution'], contains('fila'));
    final custom = BizInfra.fromJson({'architecture': {'outcome': 'Reduzir espera'}});
    final draft = BizArchitectureDraft(custom.architecture);
    addTearDown(draft.dispose);
    expect(draft.toJson()['pattern'], 'ai-first');
    expect(draft.toJson()['version'], 1);
    expect(draft.toJson()['outcome'], 'Reduzir espera');
    expect(draft.toJson()['oversight'], contains('Revisão humana'));
  });
}
