import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flow_os/core/network/convex_client.dart';
import 'package:flow_os/features/alinhamento/data/alinhamento_repository.dart';
import 'package:flow_os/features/alinhamento/data/dias.dart';
import 'package:flow_os/features/alinhamento/data/zona.dart';
import 'package:flow_os/features/alinhamento/presentation/assistente_bot.dart';
import 'package:flow_os/features/cerebro/data/cerebro_repository.dart'
    as cerebro;
import 'package:flow_os/features/cerebro/data/curso.dart';

class _Client extends ConvexClient {
  _Client(this.opcoes) : super('http://localhost');
  final Map<String, dynamic> opcoes;
  @override
  Future<dynamic> query(String route, Map<String, dynamic> args) async {
    if (route == 'alinhamento:assistenteOpcoes') return opcoes;
    if (route == 'alinhamento:getSemanaRegistro') {
      return {'focoSemana': 'Terminar projeto'};
    }
    throw StateError('Consulta inesperada: $route');
  }
}

class _Repo extends AlinhamentoRepository {
  _Repo({
    this.campos = const {},
    this.fechamento,
    Map<String, dynamic> opcoes = const {},
  }) : super(_Client(opcoes));
  final Map<String, dynamic> campos;
  final Map<String, dynamic>? fechamento;
  Map<String, dynamic>? diaSalvo;
  Map<String, dynamic>? fechamentoSalvo;
  Map<String, dynamic>? notaSalva;
  Map<String, dynamic>? habilidadeSalva;
  @override
  Future<void> addRegistro(
    String tipo,
    Map<String, dynamic> data, {
    String? identityId,
    String? visionId,
    String? pillarId,
  }) async {
    if (tipo != 'habilidade') throw StateError('Tipo inesperado: $tipo');
    habilidadeSalva = Map.of(data);
  }

  String? dataConsultada;
  @override
  Future<DiaCiclo> getDia(String dia) async {
    dataConsultada = dia;
    return DiaCiclo.fromJson({'dia': dia, ...campos});
  }

  @override
  Future<FechamentoCtx> getFechamento({String? dia}) async => FechamentoCtx(
    amanha: DateTime.now().add(const Duration(days: 1)),
    fechamento: fechamento,
    feitasHoje: [],
    habitosProgramados: 0,
    habitosFeitos: 0,
    candidatas: [],
  );
  @override
  Future<void> salvarDia(Map<String, dynamic> data) async {
    diaSalvo = Map.of(data);
  }

  @override
  Future<void> salvarFechamento(Map<String, dynamic> data) async {
    fechamentoSalvo = Map.of(data);
  }

  @override
  Future<void> createNota(Map<String, dynamic> data) async {
    notaSalva = Map.of(data);
  }

  Map<String, dynamic>? gratidaoSalva;
  Map<String, dynamic>? refeicaoCriada;
  Map<String, dynamic>? refeicaoMarcada;
  Map<String, dynamic>? habitoMarcado;
  @override
  Future<void> salvarGratidao(Map<String, dynamic> data) async {
    gratidaoSalva = Map.of(data);
  }

  @override
  Future<String> criarRefeicaoTri(Map<String, dynamic> data) async {
    refeicaoCriada = Map.of(data);
    return 'nova-refeicao';
  }

  @override
  Future<void> marcarRefeicaoDia(
    String id, {
    String? dia,
    required bool marcado,
  }) async {
    refeicaoMarcada = {'id': id, 'dia': dia, 'marcado': marcado};
  }

  @override
  Future<String?> marcarHoje(
    String id,
    bool feito, {
    int? addMl,
    double? addQtd,
    bool mini = false,
    int? minutos,
  }) async {
    habitoMarcado = {'id': id, 'feito': feito, 'mini': mini};
    return null;
  }
}

class _EstudosRepo extends cerebro.CerebroRepository {
  _EstudosRepo() : super(_Client({}));
  Map<String, dynamic>? cursoSalvo, pesquisaSalva;
  @override
  Future<Curso> salvarCurso(Map<String, dynamic> data) async {
    cursoSalvo = Map.of(data);
    return Curso(id: 'curso-novo', titulo: data['titulo'] as String);
  }

  @override
  Future<void> salvarPesquisa(Map<String, dynamic> data) async {
    pesquisaSalva = Map.of(data);
  }
}

Future<void> _abrir(
  WidgetTester tester,
  _Repo repo, {
  double largura = 1100,
  String rota = '/alinhamento/revisao',
  String? fluxo,
  Map<String, dynamic>? preset,
  _EstudosRepo? estudos,
  List<GoRoute> extras = const [],
}) async {
  tester.view.physicalSize = Size(largura, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => Scaffold(
          body: TextButton(
            onPressed: () => abrirAssistente(
              context,
              fluxo: fluxo,
              preset: preset,
              rota: rota,
            ),
            child: const Text('Abrir TRI'),
          ),
        ),
      ),
      ...extras,
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        alinhamentoRepositoryProvider.overrideWithValue(repo),
        if (estudos != null)
          cerebro.cerebroRepositoryProvider.overrideWithValue(estudos),
        perfilProvider.overrideWith((ref) async => {}),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.tap(find.text('Abrir TRI'));
  await tester.pumpAndSettle();
  if (fluxo == null) {
    await tester.tap(find.byTooltip('Nova conversa / Limpar histórico'));
    await tester.pumpAndSettle();
  }
}

Future<void> _digitar(WidgetTester tester, String texto) async {
  await tester.enterText(find.byType(TextField), texto);
  await tester.tap(find.byTooltip('Enviar'));
  await tester.pumpAndSettle();
}

Future<void> _toque(WidgetTester tester, String texto) async {
  final alvo = find.text(texto).last;
  await tester.ensureVisible(alvo);
  await tester.pumpAndSettle();
  await tester.tap(alvo);
  await tester.pumpAndSettle();
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;
  testWidgets('Entrada mostra só as sugestões da tela e "registrar algo" abre o segundo nível', (
    tester,
  ) async {
    await _abrir(tester, _Repo());
    expect(find.text('⚔️ Tarefa vital'), findsNothing);
    await _toque(tester, '✍️ Registrar algo');
    expect(find.text('O que você quer registrar?'), findsOneWidget);
    expect(find.text('⚔️ Tarefa vital'), findsOneWidget);
    expect(find.text('💡 Ideia ou nota'), findsOneWidget);
    expect(find.text('👤 ID pessoal'), findsNothing);
    await _toque(tester, 'Voltar');
    expect(find.text('O que você quer registrar?'), findsNothing);
    expect(find.text('⚔️ Tarefa vital'), findsNothing);
    expect(find.text('✍️ Registrar algo'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Check-in reutiliza dados, corrige mindset e preserva data selecionada',
    (tester) async {
      final repo = _Repo(
        campos: {
          'comoMeSinto': 4,
          'mindset': 'Consistência',
          'minutosSonoManual': 480,
        },
      );
      await _abrir(
        tester,
        repo,
        fluxo: 'checkin_dia',
        preset: {'dia': '2026-10-07'},
      );
      expect(find.text('Como você se sente neste dia?'), findsNothing);
      expect(find.textContaining('Terminar projeto'), findsWidgets);
      await _toque(tester, 'Só o essencial');
      await _toque(tester, 'Corrigir uma resposta');
      await _toque(tester, 'Qual é o seu mindset de performance?');
      await tester.enterText(find.byType(TextField), 'Foco no processo');
      await tester.tap(find.byTooltip('Enviar'));
      await tester.pumpAndSettle();
      expect(find.text('Adicionar detalhes'), findsNothing);
      await _toque(tester, '✅ Salvar');
      expect(repo.diaSalvo?['dia'], '2026-10-07');
      expect(repo.diaSalvo?['mindset'], 'Foco no processo');
      expect(repo.diaSalvo?['comoMeSinto'], 4);
      expect(repo.diaSalvo?['minutosSonoManual'], 480);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Voltar altera a resposta sem apagar as demais', (tester) async {
    final repo = _Repo();
    await _abrir(tester, repo, fluxo: 'checkin_dia');
    await _toque(tester, '🙂 Bem');
    await _toque(tester, 'Voltar uma pergunta');
    await _toque(tester, '🤩 Excelente');
    await _toque(tester, 'Pular');
    await _toque(tester, 'Pular');
    await _toque(tester, 'Pular');
    await _toque(tester, '8');
    await _toque(tester, 'Só o essencial');
    await _toque(tester, '✅ Salvar');
    expect(repo.diaSalvo?['comoMeSinto'], 5);
    expect(repo.diaSalvo?['minutosSonoManual'], 480);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Fechamento do dia abre a tela dedicada, não o chat', (tester) async {
    await _abrir(
      tester,
      _Repo(),
      fluxo: 'fechamento_dia',
      extras: [
        GoRoute(
          path: '/alinhamento/fechamento',
          builder: (context, state) => const Scaffold(body: Text('TELA FECHAMENTO')),
        ),
      ],
    );
    expect(find.text('TELA FECHAMENTO'), findsOneWidget);
    expect(find.text('Só o essencial'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Habilidade só é criada após confirmar no TRI', (tester) async {
    final repo = _Repo();
    await _abrir(tester, repo, fluxo: 'habilidade');
    await tester.enterText(find.byType(TextField), 'Escrita criativa');
    await tester.tap(find.byTooltip('Enviar'));
    await tester.pumpAndSettle();
    await _toque(tester, 'Hard skill');
    await tester.enterText(find.byType(TextField), 'Escrever meu livro');
    await tester.tap(find.byTooltip('Enviar'));
    await tester.pumpAndSettle();
    expect(repo.habilidadeSalva, isNull);
    await _toque(tester, '✅ Salvar');
    expect(repo.habilidadeSalva?['nome'], 'Escrita criativa');
    expect(repo.habilidadeSalva?['tipoHabilidade'], 'hard');
    expect(repo.habilidadeSalva?['proposito'], 'Escrever meu livro');
    expect(repo.habilidadeSalva?['status'], 'ativa');
    expect(tester.takeException(), isNull);
  });

  testWidgets('TRI cadastra curso após confirmação e permite pular opcionais', (
    tester,
  ) async {
    final estudos = _EstudosRepo();
    await _abrir(tester, _Repo(), fluxo: 'curso', estudos: estudos);
    await tester.enterText(find.byType(TextField), 'Dart');
    await tester.tap(find.byTooltip('Enviar'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await _toque(tester, 'Pular');
    }
    await _toque(tester, '📖 Fazendo');
    await tester.enterText(find.byType(TextField), '12');
    await tester.tap(find.byTooltip('Enviar'));
    await tester.pumpAndSettle();
    await _toque(tester, 'Pular');
    expect(estudos.cursoSalvo, isNull);
    await _toque(tester, '✅ Salvar');
    expect(estudos.cursoSalvo?['titulo'], 'Dart');
    expect(estudos.cursoSalvo?['totalAulas'], 12);
    expect(estudos.cursoSalvo?['status'], 'fazendo');
    expect(tester.takeException(), isNull);
  });

  testWidgets('TRI valida link da pesquisa antes de salvar', (tester) async {
    final estudos = _EstudosRepo();
    await _abrir(tester, _Repo(), fluxo: 'pesquisa', estudos: estudos);
    await tester.enterText(find.byType(TextField), 'Aprendizado ativo');
    await tester.tap(find.byTooltip('Enviar'));
    await tester.pumpAndSettle();
    await _toque(tester, '📰 Artigo');
    await tester.enterText(find.byType(TextField), 'link inválido');
    await tester.tap(find.byTooltip('Enviar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Use um link completo'), findsOneWidget);
    expect(estudos.pesquisaSalva, isNull);
    await tester.enterText(
      find.byType(TextField),
      'https://example.com/artigo',
    );
    await tester.tap(find.byTooltip('Enviar'));
    await tester.pumpAndSettle();
    await _toque(tester, '🔖 A pesquisar');
    await _toque(tester, 'Pular');
    expect(estudos.pesquisaSalva, isNull);
    await _toque(tester, '✅ Salvar');
    expect(estudos.pesquisaSalva?['titulo'], 'Aprendizado ativo');
    expect(estudos.pesquisaSalva?['link'], 'https://example.com/artigo');
    expect(estudos.pesquisaSalva?['tipo'], 'artigo');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Aprender e evoluir reúne os cadastros de estudos', (
    tester,
  ) async {
    await _abrir(tester, _Repo());
    await _digitar(tester, 'registrar algo');
    await _toque(tester, 'Aprender e evoluir');
    expect(find.text('🧠 Nova habilidade'), findsOneWidget);
    expect(find.text('🎓 Novo curso'), findsOneWidget);
    expect(find.text('🔎 Nova pesquisa'), findsOneWidget);
    await _toque(tester, '🧠 Nova habilidade');
    expect(find.textContaining('Pergunta 1 de'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Pedido natural preenche o curso e permite confirmar por texto', (
    tester,
  ) async {
    final estudos = _EstudosRepo();
    await _abrir(tester, _Repo(), estudos: estudos);
    await tester.enterText(
      find.byType(TextField),
      'Quero cadastrar um curso de inglês',
    );
    await tester.tap(find.byTooltip('Enviar'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await _toque(tester, 'Pular');
    }
    await _toque(tester, '🔖 Quero fazer');
    await _toque(tester, 'Pular');
    await _toque(tester, 'Pular');
    expect(estudos.cursoSalvo, isNull);
    expect(find.text('Revisar e salvar'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'salvar');
    await tester.tap(find.byTooltip('Enviar'));
    await tester.pumpAndSettle();
    expect(estudos.cursoSalvo?['titulo'], 'inglês');
    expect(find.text('Concluído'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Quero aprender inicia habilidade e cancelar não salva', (
    tester,
  ) async {
    final repo = _Repo();
    await _abrir(tester, repo, rota: '/alinhamento/cerebro');
    await _digitar(tester, 'Quero aprender inglês');
    expect(find.textContaining('técnica ou comportamental'), findsOneWidget);
    await _digitar(tester, 'cancelar');
    expect(repo.habilidadeSalva, isNull);
    expect(find.textContaining('técnica ou comportamental'), findsOneWidget);
    expect(find.byTooltip('Voltar ao menu'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Exemplo de ideia prepara a nota sem salvar automaticamente', (
    tester,
  ) async {
    final repo = _Repo();
    await _abrir(tester, repo);
    await _digitar(tester, 'Ideia estudar inglês');
    expect(repo.notaSalva, isNull);
    expect(find.text('Revisar e salvar'), findsOneWidget);
    await _toque(tester, '✅ Salvar');
    expect(repo.notaSalva?['texto'], 'estudar inglês');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Ideia é enviada para Inbox do Segundo Cérebro', (tester) async {
    final repo = _Repo();
    await _abrir(tester, repo, fluxo: 'ideia');
    await tester.enterText(
      find.byType(TextField),
      'Criar uma biblioteca de estudos',
    );
    await tester.tap(find.byTooltip('Enviar'));
    await tester.pumpAndSettle();
    await _toque(tester, '✅ Salvar');
    expect(repo.notaSalva?['para'], 'inbox');
    expect(repo.notaSalva?['texto'], 'Criar uma biblioteca de estudos');
    expect(tester.takeException(), isNull);
  });
  testWidgets('Sugestões financeiras mostram apenas saídas e entradas', (
    tester,
  ) async {
    await _abrir(tester, _Repo(), rota: '/alinhamento/planner-financeiro');
    expect(find.text('💸 Nova conta / saída'), findsOneWidget);
    expect(find.text('💵 Nova entrada do mês'), findsOneWidget);
    expect(find.text('⚔️ Tarefa vital'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Tarefas de uma infra sugerem a tarefa direto na infra', (tester) async {
    await _abrir(
      tester,
      _Repo(),
      rota: '/alinhamento/operacao/infra-ia/growth-restaurante/tarefas',
    );
    expect(find.text('🏗️ Tarefa para Growth Restaurante'), findsOneWidget);
    expect(find.text('⚔️ Tarefa vital'), findsOneWidget);
    expect(find.text('🏗️ Tarefa para ImobGrowth'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Tarefas do ImobGrowth sugerem a tarefa do ImobGrowth', (tester) async {
    await _abrir(
      tester,
      _Repo(),
      rota: '/alinhamento/operacao/infra-ia/imobgrowth/tarefas',
    );
    expect(find.text('🏗️ Tarefa para ImobGrowth'), findsOneWidget);
    expect(find.text('🏗️ Tarefa para Growth Restaurante'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('"tarefa X" na tela de Tarefas da infra abre o fluxo da infra', (tester) async {
    await _abrir(
      tester,
      _Repo(),
      rota: '/alinhamento/operacao/infra-ia/growth-restaurante/tarefas',
    );
    await tester.enterText(find.byType(TextField), 'tarefa gravar vídeo');
    await tester.tap(find.byTooltip('Enviar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('direto na infraestrutura Growth Restaurante'), findsOneWidget);
    expect(find.text('Para quando?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Tela de custos sugere Novo custo e entende a frase', (tester) async {
    await _abrir(
      tester,
      _Repo(),
      rota: '/alinhamento/operacao/infra-ia/growth-restaurante/financeiro',
    );
    expect(find.text('💸 Novo custo'), findsOneWidget);
    expect(find.text('💸 Nova conta / saída'), findsNothing);
    await tester.enterText(find.byType(TextField), 'custo Claude 55 mensal');
    await tester.tap(find.byTooltip('Enviar'));
    await tester.pumpAndSettle();
    // Nome, valor, recorrência e categoria já vieram da frase: pergunta só o rateio.
    expect(find.text('Qual é o custo? (ex.: VPS Contabo, API Gemini, Domínio .com.br)'), findsNothing);
    expect(find.textContaining('Algum outro SaaS divide esse custo?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Botão Registrar algo aparece também na tela de custos e de mercados', (tester) async {
    await _abrir(
      tester,
      _Repo(),
      rota: '/alinhamento/operacao/infra-ia/growth-restaurante/financeiro',
    );
    expect(find.text('✍️ Registrar algo'), findsOneWidget);
  });

  testWidgets('Fora da tela de custos o Novo custo não existe', (tester) async {
    await _abrir(tester, _Repo(), rota: '/alinhamento/planner-financeiro');
    expect(find.text('💸 Novo custo'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Check-in iniciado por texto usa o dia da tela', (tester) async {
    final repo = _Repo(
      campos: {'comoMeSinto': 4, 'mindset': 'Foco', 'minutosSonoManual': 420},
    );
    await _abrir(tester, repo, rota: '/alinhamento/dias/2026-10-06');
    await _digitar(tester, 'começar meu dia');
    await _toque(tester, 'Só o essencial');
    await _toque(tester, '✅ Salvar');
    expect(repo.diaSalvo?['dia'], '2026-10-06');
    expect(tester.takeException(), isNull);
  });
  testWidgets('Menu e check-in funcionam em uma tela estreita', (tester) async {
    final repo = _Repo(
      campos: {'comoMeSinto': 4, 'mindset': 'Foco', 'minutosSonoManual': 420},
    );
    await _abrir(tester, repo, largura: 360);
    await _digitar(tester, 'começar meu dia');
    await _toque(tester, 'Só o essencial');
    await _toque(tester, '✅ Salvar');
    expect(repo.diaSalvo?['comoMeSinto'], 4);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Comando rápido aproveita os valores informados', (tester) async {
    await _abrir(tester, _Repo(), rota: '/alinhamento/planner-financeiro');
    await tester.enterText(find.byType(TextField), 'gastei 50 almoço');
    await tester.tap(find.byTooltip('Enviar'));
    await tester.pumpAndSettle();
    expect(find.text('O que é? (nome da conta ou do gasto)'), findsNothing);
    expect(find.text('Quando vence (a próxima)?'), findsNothing);
    await _toque(tester, 'Pular');
    expect(find.textContaining('Almoço ·'), findsWidgets);
    expect(find.text('✅ Salvar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('TRI inicia o cadastro de restaurante e de cliente ImobGrowth pelo texto', (tester) async {
    await _abrir(tester, _Repo(), rota: '/alinhamento/operacao/clientes');
    await tester.enterText(find.byType(TextField), 'cadastrar restaurante Braga');
    await tester.tap(find.byTooltip('Enviar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Qual o identificador (slug)? Será "braga"'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TRI abre o fluxo de cliente ImobGrowth já com o nome', (tester) async {
    await _abrir(tester, _Repo(), rota: '/alinhamento/operacao/clientes');
    await tester.enterText(find.byType(TextField), 'novo cliente imob Assis Almeida');
    await tester.tap(find.byTooltip('Enviar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('assis-almeida'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Saúde e rotina reúne as seis opções', (tester) async {
    await _abrir(tester, _Repo(), largura: 360);
    await _digitar(tester, 'registrar algo');
    await _toque(tester, 'Saúde e rotina');
    for (final texto in [
      '💧 Adicionar garrafas',
      '🍽️ Registrar refeição',
      '🏋️ Registrar treino',
      '🙏 Diário de Gratidão',
      '🧘 Meditação',
      '✅ Marcar hábito de hoje',
    ]) {
      await tester.ensureVisible(find.text(texto));
      await tester.pumpAndSettle();
      expect(find.text(texto), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('Água soma garrafas na data selecionada sem abrir check-in', (
    tester,
  ) async {
    final repo = _Repo(campos: {'garrafas': 3});
    await _abrir(tester, repo, rota: '/alinhamento/dias/2026-10-06');
    await tester.enterText(find.byType(TextField), 'bebi 2 garrafas');
    await tester.tap(find.byTooltip('Enviar'));
    await tester.pumpAndSettle();
    expect(find.text('Como você se sente neste dia?'), findsNothing);
    await _toque(tester, '✅ Salvar');
    expect(repo.diaSalvo, {'dia': '2026-10-06', 'garrafas': 5});
    expect(tester.takeException(), isNull);
  });

  testWidgets('Nova refeição é criada e vinculada ao dia', (tester) async {
    final repo = _Repo();
    await _abrir(
      tester,
      repo,
      fluxo: 'refeicao',
      preset: {'dia': '2026-10-06'},
    );
    await tester.enterText(find.byType(TextField), 'Arroz, feijão e salada');
    await tester.tap(find.byTooltip('Enviar'));
    await tester.pumpAndSettle();
    await _toque(tester, '✅ Sim');
    await _toque(tester, '✅ Salvar');
    expect(repo.refeicaoCriada?['nome'], 'Arroz, feijão e salada');
    expect(repo.refeicaoCriada?['saudavel'], true);
    expect(repo.refeicaoMarcada, {
      'id': 'nova-refeicao',
      'dia': '2026-10-06',
      'marcado': true,
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets('Treino soma minutos e preserva descrição anterior', (
    tester,
  ) async {
    final repo = _Repo(campos: {'treinos': 'Caminhada', 'treinoMin': 20});
    await _abrir(tester, repo, fluxo: 'treino');
    await _toque(tester, 'Musculação');
    await _toque(tester, '30');
    await _toque(tester, '✅ Salvar');
    expect(repo.diaSalvo?['treinar'], true);
    expect(repo.diaSalvo?['treinoMin'], 50);
    expect(repo.diaSalvo?['treinos'], contains('Caminhada\nMusculação'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Gratidão nova é salva no diário com a data selecionada', (
    tester,
  ) async {
    final repo = _Repo();
    await _abrir(
      tester,
      repo,
      fluxo: 'gratidao',
      preset: {'dia': '2026-10-06'},
    );
    await tester.enterText(find.byType(TextField), 'Minha família');
    await tester.tap(find.byTooltip('Enviar'));
    await tester.pumpAndSettle();
    await _toque(tester, '✅ Salvar');
    expect(repo.gratidaoSalva?['titulo'], 'Minha família');
    expect(repo.gratidaoSalva?['dia'], '2026-10-06');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Meditação soma duração e altera apenas o período registrado', (
    tester,
  ) async {
    final repo = _Repo(campos: {'meditacaoMin': 10, 'meditacaoManha': true});
    await _abrir(tester, repo, fluxo: 'meditacao');
    await _toque(tester, '🌙 Noite');
    await _toque(tester, '5');
    await _toque(tester, '✅ Salvar');
    expect(repo.diaSalvo?['meditacaoMin'], 15);
    expect(repo.diaSalvo?['meditacaoNoite'], true);
    expect(repo.diaSalvo?.containsKey('meditacaoManha'), false);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Hábito existente registra a versão mínima', (tester) async {
    final repo = _Repo(
      opcoes: {
        'habitos': [
          {'_id': 'h1', 'titulo': 'Ler'},
        ],
      },
    );
    await _abrir(
      tester,
      repo,
      fluxo: 'registrar_habito',
      preset: {'dia': '2026-10-06'},
    );
    await _toque(tester, 'Ler');
    await _toque(tester, 'Versão mínima');
    await _toque(tester, '✅ Salvar');
    expect(repo.habitoMarcado, {'id': 'h1', 'feito': true, 'mini': true});
    expect(tester.takeException(), isNull);
  });

  testWidgets('Refeição cadastrada é marcada sem criar duplicata', (
    tester,
  ) async {
    final repo = _Repo(
      campos: {
        'refeicoesDia': [
          {'_id': 'r1', 'nome': 'Salada', 'marcado': false},
        ],
      },
    );
    await _abrir(tester, repo, fluxo: 'refeicao');
    await _toque(tester, 'Salada');
    await _toque(tester, '✅ Salvar');
    expect(repo.refeicaoCriada, isNull);
    expect(repo.refeicaoMarcada?['id'], 'r1');
    expect(tester.takeException(), isNull);
  });
}
