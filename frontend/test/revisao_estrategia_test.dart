import 'package:flow_os/features/alinhamento/data/revisao_estrategia.dart';
import 'package:flow_os/features/alinhamento/presentation/widgets/revisao_epico.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

Map<String, dynamic> _ciclo(String nivel, {bool pendente = false}) => {
  'nivel': nivel,
  'emoji': '📒',
  'titulo': 'Planner Trimestral (12 semanas) $nivel',
  'descricao': 'Descrição',
  'lembrete': 'Lembrete',
  'duracao': '10 min',
  'status': pendente ? '⏰ revisão pendente' : '✅ em dia',
  'pendente': pendente,
  'periodo': 'hoje',
  'resumo': ['1/6 passos vitais', '0/4 planejadas feitas'],
  'execucao': 0,
  'tempoMes': {'minutos': 0, 'vezes': 0, 'recomendado': 300},
  'historico': [
    for (var i = 21; i > 14; i--) {'titulo': '$i/12', 'rota': '/alinhamento/dias', 'feito': i.isEven, 'detalhe': '1/6 passos'},
  ],
  'acoes': [
    {'titulo': 'Revisar', 'rota': '/alinhamento/revisar/$nivel'},
    {'titulo': 'Planejar 12 semanas', 'rota': '/alinhamento/trimestre'},
  ],
};

final _dados = <String, dynamic>{
  'hoje': '2026-12-21',
  'indicadores': [
    {'emoji': '🧠', 'titulo': 'Visão sistêmica', 'valor': 48, 'detalhe': '2/5 ciclos em dia · 3 elo(s) quebrado(s) na cascata'},
    {'emoji': '⏱', 'titulo': 'Gerenciamento do tempo', 'valor': 0, 'detalhe': 'revisão 0 de 917 min no mês'},
    {'emoji': '🎯', 'titulo': 'Priorização', 'valor': null, 'detalhe': 'Vital 3 0/0'},
  ],
  'ciclos': [
    _ciclo('dia', pendente: true),
    _ciclo('semana', pendente: true),
    _ciclo('mes'),
    _ciclo('trimestre'),
    _ciclo('ano', pendente: true),
  ],
  'cascata': [
    {'nivel': 'ano', 'titulo': 'Metas anuais', 'itens': <String>[]},
    {'nivel': 'trimestre', 'titulo': 'Metas do trimestre', 'itens': ['Uma meta de nome bem comprido para estourar a linha · 10%']},
    {'nivel': 'dia', 'titulo': 'Vital 3 de hoje', 'itens': ['Gravar']},
  ],
  'alertas': [
    '🌞 O Vital 3 de hoje está vazio.',
    '🎯 Sem ciclo de 12 semanas ativo: crie o trimestre.',
    '🧭 Nenhuma meta anual: o ano não dá direção aos trimestres.',
  ],
  'lembretes': [
    {'emoji': '🌙', 'texto': 'Feche o dia.', 'rota': '/alinhamento/acao'},
  ],
  'tempoRevisao': {'minutos': 0, 'esperadoAteHoje': 917, 'pct': 0},
};

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('score usa só os indicadores com valor', () {
    expect(scoreDoSistema(_dados), 24);
    expect(scoreDoSistema({}), isNull);
    expect(diasAteFimDoAno(DateTime(2026, 12, 21)), 10);
  });

  test('elos vêm de cima para baixo, com a rota do conserto', () {
    final elos = elosQuebrados(_dados);
    expect(elos.map((e) => e.nivel), ['ano', 'trimestre', 'dia']);
    expect(elos[1].rota, '/alinhamento/ciclos');
    expect(elos.first.texto, startsWith('Nenhuma meta anual'));
  });

  test('ordens: pendentes da mais pesada para a mais leve, no máximo 3', () {
    final ordens = ordensDaRevisao(_dados);
    expect(ordens.map((o) => o.titulo), ['Faça a revisão anual', 'Faça a revisão da semana', 'Feche o dia']);
    expect(ordens.last.rota, '/alinhamento/acao');
    expect(ordens.first.rota, '/alinhamento/revisar/ano');
    expect(ordensDaRevisao({}), isEmpty);
  });

  test('andar inicial: o da URL, senão o pendente mais baixo', () {
    expect(andarInicial(_dados, 'mes'), 'mes');
    expect(andarInicial(_dados, 'xyz'), 'dia');
    expect(andarInicial({'ciclos': [_ciclo('ano', pendente: true)]}, null), 'ano');
    expect(andarInicial({}, null), 'dia');
  });

  for (final largura in [1366.0, 390.0]) {
    testWidgets('torre sem overflow em ${largura.toInt()} px, troca de andar e abre rota', (tester) async {
      tester.view.physicalSize = Size(largura, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final rotas = <String>[];

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: RevisaoConteudo(d: _dados, onRota: rotas.add, onTempo: (_) {}, fluxo: const Text('fluxo')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('🏰 TORRE DOS CICLOS'), findsOneWidget);

      final elo = find.textContaining('Nenhuma meta anual').last;
      await tester.ensureVisible(elo);
      await tester.tap(elo);
      expect(rotas, ['/alinhamento/metas-planner']);

      final andarDoMes = find.text('Planner Trimestral (12 semanas) mes').first;
      await tester.ensureVisible(andarDoMes);
      await tester.tap(andarDoMes);
      await tester.pumpAndSettle();
      expect(find.text('Planejar 12 semanas'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('sem dados não quebra', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: RevisaoConteudo(d: const {}, onRota: (_) {}, onTempo: (_) {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
