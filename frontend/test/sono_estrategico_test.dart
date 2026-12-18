import 'package:flow_os/features/alinhamento/data/sono_estrategico.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('minutosDeHora converte HH:MM e ignora inválidos', () {
    expect(minutosDeHora('23:30'), 23 * 60 + 30);
    expect(minutosDeHora('07:05'), 425);
    expect(minutosDeHora(null), isNull);
    expect(minutosDeHora('abc'), isNull);
  });

  test('SonoEstrategico.fromJson lê o payload do backend', () {
    final s = SonoEstrategico.fromJson({
      'periodo': 90,
      'metaHoras': 8,
      'score': 82,
      'scoreRotulo': 'Sono sólido',
      'dividaSemana': 2.5,
      'dividaTotal': -1,
      'deitarIdeal': '23:15',
      'ciclosAlvo': 5,
      'serie': [
        {'dia': '2026-12-10', 'diaSemana': 'Quinta', 'horas': 7.5, 'status': '🟢', 'mediaMovel': 7.5, 'divida': 0.5},
      ],
      'heatmap': [
        {'dia': '2026-12-10', 'diaSemana': 'Quinta', 'horas': 7.5},
        {'dia': '2026-12-11', 'diaSemana': 'Sexta', 'horas': null},
      ],
      'semanal': [
        {'diaSemana': 'Domingo', 'media': null, 'noites': 0},
      ],
      'ciclosHist': [
        {'rotulo': '5', 'noites': 3},
      ],
      'correlacao': {
        'bom': {'n': 3, 'scoreDia': 80},
        'ruim': {'n': 2},
        'insights': ['ok'],
      },
      'alertas': [],
    });
    expect(s.score, 82);
    expect(s.serie.single.horas, 7.5);
    expect(s.heatmap.last.horas, isNull);
    expect(s.noitesBoas.scoreDia, 80);
    expect(s.noitesRuins.n, 2);
    expect(s.insights, ['ok']);
    expect(s.dividaTotal, -1);
  });

  test('payload vazio não quebra', () {
    final s = SonoEstrategico.fromJson({});
    expect(s.score, isNull);
    expect(s.serie, isEmpty);
    expect(s.metaHoras, 8);
  });
}
