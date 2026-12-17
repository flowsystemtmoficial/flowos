import 'package:flow_os/features/alinhamento/data/alinhamento_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fechamento de hoje só libera a partir das 20h', () {
    expect(kFechamentoHoraLiberacao, 20);
    expect(fechamentoLiberado(DateTime(2026, 12, 17, 19, 59)), isFalse);
    expect(fechamentoLiberado(DateTime(2026, 12, 17, 20, 0)), isTrue);
    expect(fechamentoLiberado(DateTime(2026, 12, 17, 23, 59)), isTrue);
    expect(fechamentoLiberado(DateTime(2026, 12, 18, 0, 0)), isFalse);
  });

  test('FechamentoStatus lê o payload do servidor', () {
    final s = FechamentoStatus.fromJson({
      'dia': '2026-12-17',
      'fechado': false,
      'diaAnterior': '2026-12-16',
      'diaAnteriorFechado': false,
      'sequencia': 3,
      'melhorSequencia': 7,
      'ultimos7': [
        {'dia': '2026-12-16', 'fechado': true},
      ],
    });
    expect(s.diaAnteriorFechado, isFalse);
    expect(s.sequencia, 3);
    expect(s.ultimos7.single.fechado, isTrue);
  });
}
