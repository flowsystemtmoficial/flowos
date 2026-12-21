import 'package:flow_os/features/alinhamento/data/meses.dart';
import 'package:flow_os/features/alinhamento/data/meses_estrategia.dart';
import 'package:flow_os/features/alinhamento/data/semanas_estrategia.dart';
import 'package:flow_os/features/alinhamento/presentation/widgets/meses_epico.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

MesRegistro mes(
  int n, {
  int ano = 2026,
  bool atual = false,
  bool revisado = false,
  num? perf = 36.5,
  num? efet = 25,
  String? foco = 'Um foco de mês bem comprido para testar a quebra de linha no cartão',
  Map<String, dynamic> kpis = const {},
  String nome = 'novembro',
}) => MesRegistro({
  'mes': '$ano-${n.toString().padLeft(2, '0')}-01',
  'titulo': '$nome $ano',
  'atual': atual,
  'revisado': revisado,
  'performanceSemanal': perf,
  'efetividadeMensal': efet,
  'foco': foco,
  'kpis': kpis,
  'status': {'youtube': '⚪ Sem dados', 'produtos': '🟢 ▲ 20% vs anterior', 'instagram': '⚪ Sem dados'},
  'progressoChecklist': {'feitos': 0, 'total': 10},
  'semanas': perf == null
      ? []
      : [
          for (var i = 0; i < 5; i++)
            {'inicio': diaIso(DateTime(ano, n, 1 + i * 7)), 'titulo': 'Semana $i', 'performance': i == 4 ? null : 30 + i * 20},
        ],
});

/// Mês sem nada lançado, como janeiro a setembro na tela.
MesRegistro vazio(int n) => mes(n, perf: null, efet: null, foco: null);

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('estratégia', () {
    test('ordens: fecha o mês passado primeiro e não passa de 3', () {
      final ordens = ordensDoMes(mes(12, atual: true, foco: null), mes(11));
      expect(ordens.map((o) => o.titulo), ['Feche novembro', 'Defina o foco do mês', 'Efetividade em 25%: ataque aqui']);
    });

    test('ordens: pede os números quando nada foi lançado', () {
      final ordens = ordensDoMes(mes(12, atual: true, perf: 80, efet: 80), null);
      expect(ordens.map((o) => o.titulo), ['Semanas em 50%: ataque aqui', 'Lance os números', 'Avalie os pilares']);
      final comNumeros = ordensDoMes(mes(12, atual: true, perf: 80, efet: 80, kpis: {'mes': '2026-12-01', 'ytViews': 10}), null);
      expect(comNumeros.map((o) => o.titulo), isNot(contains('Lance os números')));
    });

    test('mês sem nada fica na névoa e sem dados de canal somem', () {
      expect(vazio(3).temAtividade, isFalse);
      expect(vazio(3).territorio, Territorio.nevoa);
      expect(mes(11).canaisComDado.keys, ['produtos']);
    });

    test('ano: 12 slots, placar, trimestre e gargalo', () {
      final slots = slotsDoAno(2026, [mes(12, atual: true), mes(11, perf: 70, efet: 90, revisado: true), mes(10, revisado: true)]);
      expect(slots, hasLength(12));
      expect(placarDoAno(slots).conquistados, 1);
      expect(placarDoAno(slots).revisadosSeguidos, 2);
      expect(mediaTrimestre(slots, 0), isNull);
      expect(mediaTrimestre(slots, 3), 48);
      expect(gargaloDoAno(slots), isNotNull);
    });
  });

  for (final largura in [1366.0, 390.0]) {
    testWidgets('painel sem overflow em ${largura.toInt()} px', (tester) async {
      tester.view.physicalSize = Size(largura, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              children: [
                MesesPainel(
                  ano: 2026,
                  meses: [mes(12, atual: true, nome: 'dezembro'), mes(11), mes(10, revisado: true), vazio(9), vazio(8)],
                  hoje: DateTime(2026, 12, 22),
                  onRota: (_) {},
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Faltam 9 dias'), findsOneWidget);
      expect(find.textContaining('2 meses na névoa'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
