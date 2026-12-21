import 'package:flow_os/features/alinhamento/data/semanas.dart';
import 'package:flow_os/features/alinhamento/data/semanas_estrategia.dart';
import 'package:flow_os/features/alinhamento/presentation/widgets/semanas_epico.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

SemanaRegistro semana(
  String inicio, {
  bool atual = false,
  bool futura = false,
  bool concluida = false,
  int? score = 70,
  String? foco = 'Fechar 3 contratos de um nome bem comprido para testar a quebra de linha',
  bool vitais = true,
  int tarefas = 4,
  int habitosPct = 80,
}) => SemanaRegistro({
  'inicio': inicio,
  'titulo': 'Semana $inicio',
  'atual': atual,
  'futura': futura,
  'concluida': concluida,
  'performanceDiaria': score,
  'scoreAcao': score,
  'focoSemana': foco,
  'dias': [if (score != null) {'registrado': true}],
  'meses': [
    {'titulo': 'dezembro 2026'},
  ],
  'trimestre': {'titulo': 'Ciclo de teste com título longo', 'semana': 11},
  'vitais': vitais
      ? [
          {'titulo': 'Uma batalha vital com um título realmente muito longo', 'feita': true},
          {'titulo': 'Segunda', 'feita': false},
          null,
        ]
      : [null, null, null],
  'tarefas': {'total': tarefas, 'feitas': tarefas, 'pct': tarefas == 0 ? null : 100},
  'habitos': {'programados': 39, 'feitos': 6, 'pct': habitosPct},
  'horasSono': score == null ? null : 7.5,
  'statusSono': '🟢 7.5h de 8h',
  'statusTarefas': '🟢 4/4 tarefas',
  'statusHabitos': '🔴 6/39 hábitos',
  'statusVidas': '❤️❤️🤍🤍🤍',
  'statusPilares': '⚪ Avalie os pilares',
  'progressoChecklist': {'feitos': 0, 'total': 18, 'pct': 0},
  'correnteMausHabitos': [
    {'id': 'mau_comida', 'correnteIntacta': true},
  ],
});

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('estratégia', () {
    test('ordens: semana passada aberta vem primeiro e nunca passam de 3', () {
      final ordens = ordensDaSemana(
        semana('2026-12-21', atual: true, vitais: false, foco: null, tarefas: 0),
        semana('2026-12-14'),
      );
      expect(ordens.map((o) => o.titulo), ['Feche a semana passada', 'Escolha suas 3 batalhas', 'Defina o foco']);
    });

    test('ordens: aponta a frente mais fraca', () {
      final ordens = ordensDaSemana(semana('2026-12-21', atual: true, habitosPct: 15), null);
      expect(ordens.first.titulo, 'Hábitos em 15%: ataque aqui');
    });

    test('semana futura ou vazia fica na névoa', () {
      expect(semana('2026-12-28', futura: true).territorio, Territorio.nevoa);
      expect(semana('2026-12-28', futura: true).notaDa(Frente.habitos), isNull);
      final vazia = semana('2026-12-07', score: null, tarefas: 0);
      expect(vazia.temAtividade, isFalse);
      expect(vazia.territorio, Territorio.nevoa);
    });

    test('correntes padrão sem cadastro são ignoradas', () {
      expect(semana('2026-12-21').correntes, isNull);
    });

    test('campanha completa as semanas do ciclo e acha o gargalo', () {
      final slots = slotsDaCampanha(
        SemanasPayload(
          {'inicio': '2026-10-01', 'fim': '2026-12-31'},
          [semana('2026-12-21', atual: true, habitosPct: 10), semana('2026-12-14', concluida: true, habitosPct: 20)],
          '2026-12-21',
        ),
      );
      expect(slots.first.inicio, '2026-09-28');
      expect(slots.last.inicio, '2026-12-28');
      expect(slots, hasLength(14));
      expect(gargaloDaCampanha(slots)!.frente, Frente.habitos);
      expect(placarDaCampanha(slots).revisadasSeguidas, 1);
    });
  });

  for (final largura in [1366.0, 390.0]) {
    testWidgets('painel e cards sem overflow em ${largura.toInt()} px', (tester) async {
      tester.view.physicalSize = Size(largura, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final atual = semana('2026-12-21', atual: true);
      final anterior = semana('2026-12-14', score: 35);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              children: [
                SemanasPainel(
                  campanha: SemanasPayload(
                    {'titulo': 'Ciclo de teste', 'inicio': '2026-10-05', 'fim': '2026-12-27'},
                    [atual, anterior],
                    '2026-12-21',
                  ),
                  hoje: DateTime(2026, 12, 22),
                  onRota: (_) {},
                ),
                SemanaCardEpico(s: atual, anterior: anterior, onTap: () {}),
                SemanaCardEpico(s: semana('2026-12-28', futura: true, score: null), anterior: atual, onTap: () {}),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Dia 2 de 7'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
