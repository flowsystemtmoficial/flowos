import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flow_os/core/network/convex_client.dart';
import 'package:flow_os/features/alinhamento/data/company_map.dart';
import 'package:flow_os/features/alinhamento/data/business_market.dart';
import 'package:flow_os/features/alinhamento/presentation/business_market_card.dart';
import 'package:flow_os/features/alinhamento/presentation/business_markets.dart';
import 'package:flow_os/features/alinhamento/presentation/market_editor.dart';
import 'package:flow_os/features/alinhamento/presentation/market_links_dialog.dart';
import 'package:flow_os/features/alinhamento/data/business.dart';
import 'package:flow_os/features/alinhamento/presentation/market_niche_view.dart';
import 'package:flow_os/features/alinhamento/presentation/business_forms.dart';

class FakeMarkets extends MarketRepository {
  FakeMarkets() : super(ConvexClient('http://localhost'));
  CompanyRow? saved;
  bool linked = false;
  List<CompanyRow> customMarkets = [
    {'id': 'market', 'name': 'Academias', 'status': 'ativo'},
  ];

  @override
  Future<CompanyRow> list() async => {
    'markets': customMarkets,
    'links': linked
        ? [
            {'market_id': 'market', 'infrastructure_id': 'infra'},
          ]
        : [],
    'infrastructures': [
      {'id': 'infra', 'name': 'Infra CT'},
    ],
  };

  @override
  Future<void> save(CompanyRow row) async {
    saved = row;
  }

  @override
  Future<void> link(String marketId, String infraId, bool value) async {
    expect(marketId, 'market');
    expect(infraId, 'infra');
    linked = value;
  }
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('cadastro de mercado salva os campos informados em celular', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = FakeMarkets();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [marketRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => editBusinessMarket(context),
                child: const Text('Novo mercado'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Novo mercado'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Academias');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'Centros de treinamento',
    );
    await tester.tap(find.text('Salvar mercado'));
    await tester.pumpAndSettle();
    expect(repository.saved!['name'], 'Academias');
    expect(
      companyRow(repository.saved!['details'])['description'],
      'Centros de treinamento',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('vínculo pode ser criado e removido pela infraestrutura', (
    tester,
  ) async {
    final repository = FakeMarkets();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [marketRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(
          home: MarketLinksDialog(infrastructureId: 'infra', name: 'Infra CT'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Academias'));
    await tester.pumpAndSettle();
    expect(repository.linked, true);
    await tester.tap(find.text('Academias'));
    await tester.pumpAndSettle();
    expect(repository.linked, false);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'cards transparentes em 3 colunas abrem ao clicar, novo nicho vem vazio, foco ◎ nas perdas de valor e campo O QUE VOCÊ PODE VENDER na Solução',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 960);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repository = FakeMarkets();
      final niche1 = MarketNiche(
        id: 'n1',
        name: 'Clínicas e Consultórios',
        description: 'Consultórios médicos e odontológicos',
        opportunity: const MarketNicheOpportunity(
          thesis: 'Tese focada em conversão de agenda',
          valueLosses: [
            MarketValueLossItem(
              title: 'Demora no primeiro contato',
              businessEffect: 'Leads pagos esfriam no WhatsApp',
              aiInvestigation: 'Triagem imediata por IA',
              focus:
                  '◎ Margem de contribuição e esforço por oportunidade convertida',
            ),
          ],
          stakeholders: [
            MarketStakeholderItem(
              role: 'Diretor Clínico',
              perception: 'Agenda previsível',
            ),
          ],
        ),
        solution: const MarketNicheSolution(
          whatToSell: 'Infraestrutura comercial de atendimento e confirmação',
          startWithCut: 'Recepção digital no WhatsApp',
          trackResult: 'Taxa de comparecimento',
        ),
        account: const MarketNicheAccount(
          monthlyOpportunities: 200,
          conversionImprovementPercent: 5,
          contributionMarginPerSale: 500,
        ),
      );
      final niche2 = MarketNiche.createDefault(
        name: 'Estúdios e Academias',
        description: 'Fitness e pilates',
      );

      // Verifica que createDefault gera tudo vazio
      expect(niche2.opportunity.thesis, isEmpty);
      expect(niche2.opportunity.valueLosses, isEmpty);
      expect(niche2.opportunity.stakeholders, isEmpty);
      expect(niche2.solution.whatToSell, isEmpty);
      expect(niche2.solution.startWithCut, isEmpty);
      expect(niche2.solution.trackResult, isEmpty);
      expect(niche2.solution.firstConversationQuestions, isEmpty);
      expect(niche2.account.monthlyOpportunities, 0);
      expect(niche2.account.additionalContributionPerMonth, 0);

      final marketRow1 = <String, dynamic>{
        'id': 'm1',
        'name': 'Saúde e Bem-Estar',
        'status': 'ativo',
        'infrastructure_count': 1,
        'details': {
          'description':
              'Setor de saúde recorrente com alta demanda no WhatsApp',
          'sector_context_json': jsonEncode(
            kDefaultSectorStats.map((e) => e.toJson()).toList(),
          ),
          'niches_json': jsonEncode([niche1.toJson(), niche2.toJson()]),
        },
      };
      final marketRow2 = <String, dynamic>{
        'id': 'm2',
        'name': 'Educação & Cursos',
        'status': 'ativo',
        'infrastructure_count': 0,
        'details': {'description': 'Escolas livres e profissionalizantes'},
      };
      final marketRow3 = <String, dynamic>{
        'id': 'm3',
        'name': 'Serviços Automotivos',
        'status': 'ativo',
        'infrastructure_count': 2,
        'details': {'description': 'Oficinas, estética e rastreamento'},
      };

      repository.customMarkets = [marketRow1, marketRow2, marketRow3];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            marketRepositoryProvider.overrideWithValue(repository),
            businessProvider.overrideWith(
              (ref) async => const BusinessData([], [], []),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.all(24),
                child: BusinessMarkets(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Verifica que os 3 cards estão em 3 colunas (mesmo Y)
      final cards = find.byType(BusinessMarketCard);
      expect(cards, findsNWidgets(3));
      final y0 = tester.getTopLeft(cards.at(0)).dy;
      final y1 = tester.getTopLeft(cards.at(1)).dy;
      final y2 = tester.getTopLeft(cards.at(2)).dy;
      expect(y0, equals(y1));
      expect(y1, equals(y2));

      // 2. Verifica que NÃO há botão "Visualizar Mercado", NÃO há trilha Atrai..Fideliza, NÃO há links de nichos e NÃO há receita no card
      expect(find.text('Visualizar Mercado'), findsNothing);
      expect(find.text('Atrai'), findsNothing);
      expect(find.text('Clínicas e Consultórios'), findsNothing);
      expect(find.text('+R\$ 5.000/mês'), findsNothing);
      expect(find.text('2 nichos'), findsOneWidget);

      // 3. Clique direto no card abre a Tela Dedicada do Mercado
      await tester.tap(find.text('Saúde e Bem-Estar'));
      await tester.pumpAndSettle();

      expect(find.byType(MarketDetailScreen), findsOneWidget);
      expect(find.text('NICHOS DO MERCADO (2)'), findsOneWidget);
      // Dentro do mercado, exibe ONDE A IA ENTRA NA JORNADA (Atrai..Fideliza)
      expect(
        find.text(
          'ONDE A IA ENTRA NA JORNADA (ATRAI · CAPTURA · CONVERTE · ENTREGA · FIDELIZA)',
        ),
        findsOneWidget,
      );
      expect(find.text('Atrai'), findsOneWidget);
      expect(find.text('Captura'), findsOneWidget);
      expect(find.text('Converte'), findsOneWidget);
      expect(find.text('Entrega'), findsOneWidget);
      expect(find.text('Fideliza'), findsOneWidget);

      // 4. Clica em "Oportunidade" do primeiro nicho -> abre o Nicho lateralmente
      await tester.ensureVisible(find.text('Oportunidade').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Oportunidade').first);
      await tester.pumpAndSettle();

      expect(find.byType(MarketNichePlaybookPanel), findsOneWidget);
      expect(find.text('A TESE DA OPORTUNIDADE'), findsOneWidget);
      expect(find.text('Por que este mercado?'), findsOneWidget);
      expect(find.text('Por que agora?'), findsOneWidget);
      expect(find.text('Conectar persona'), findsOneWidget);
      expect(find.text('Criar persona'), findsOneWidget);
      expect(find.text('Conectar infraestrutura'), findsOneWidget);
      expect(find.text('Criar infraestrutura'), findsOneWidget);
      expect(find.text('ONDE O NEGÓCIO PERDE VALOR'), findsOneWidget);
      // Verifica o campo de Foco (◎) no ponto de perda de valor
      expect(
        find.text(
          '◎ Margem de contribuição e esforço por oportunidade convertida',
        ),
        findsOneWidget,
      );

      // 5. Navega para a aba Solução no painel do Nicho -> verifica o campo O QUE VOCÊ PODE VENDER
      final panelFinder = find.byType(MarketNichePlaybookPanel);
      final solucaoTabFinder = find.descendant(of: panelFinder, matching: find.text('Solução'));
      await tester.ensureVisible(solucaoTabFinder);
      await tester.pumpAndSettle();
      await tester.tap(solucaoTabFinder);
      await tester.pumpAndSettle();

      expect(find.text('UMA OPERAÇÃO, DO INÍCIO AO FIM'), findsOneWidget);
      expect(find.text('O QUE VOCÊ PODE VENDER'), findsWidgets);
      expect(
        find.text('Infraestrutura comercial de atendimento e confirmação'),
        findsOneWidget,
      );
      expect(find.text('COMECE COM UM RECORTE'), findsOneWidget);
      expect(find.text('ACOMPANHE O RESULTADO'), findsOneWidget);

      // 6. Navega para a aba A conta -> verifica o Simulador
      final contaTabFinder = find.descendant(of: panelFinder, matching: find.text('A conta'));
      await tester.ensureVisible(contaTabFinder);
      await tester.pumpAndSettle();
      await tester.tap(contaTabFinder);
      await tester.pumpAndSettle();

      expect(find.text('SIMULADOR DE OPORTUNIDADE'), findsOneWidget);
      expect(find.text('CONTRIBUIÇÃO ADICIONAL / MÊS'), findsOneWidget);
      expect(find.text('R\$ 5.000 / mês'), findsOneWidget);

      // 7. Navega para a nova aba Market Data -> verifica os critérios quantitativos
      final marketDataTabFinder = find.descendant(of: panelFinder, matching: find.text('Market Data'));
      await tester.ensureVisible(marketDataTabFinder);
      await tester.pumpAndSettle();
      await tester.tap(marketDataTabFinder);
      await tester.pumpAndSettle();

      expect(find.text('DADOS DE MERCADO & TAMANHO DO NICHO'), findsOneWidget);
      expect(find.text('SCORE DE ATRATIVIDADE'), findsOneWidget);

      // 8. Navega para a nova aba Money Gap -> verifica os 7 campos de vazamento financeiro
      final moneyGapTabFinder = find.descendant(of: panelFinder, matching: find.text('Money Gap'));
      await tester.ensureVisible(moneyGapTabFinder);
      await tester.pumpAndSettle();
      await tester.tap(moneyGapTabFinder);
      await tester.pumpAndSettle();

      expect(find.text('LACUNA DE DINHEIRO (ONDE O CAPITAL ESCAPA)'), findsOneWidget);
      expect(find.text('Onde o dinheiro está sendo perdido?'), findsOneWidget);
      expect(
        find.text('Qual desses problemas parece mais caro para o negócio?'),
        findsOneWidget,
      );
      // 9. Navega para a nova aba Niche Score -> verifica o Radar Chart e critérios de 1 a 5
      final nicheScoreTabFinder = find.descendant(of: panelFinder, matching: find.text('Niche Score'));
      await tester.ensureVisible(nicheScoreTabFinder);
      await tester.pumpAndSettle();
      await tester.tap(nicheScoreTabFinder);
      await tester.pumpAndSettle();

      expect(find.text('TRANSFORME INTUIÇÃO EM CRITÉRIO.'), findsOneWidget);
      expect(find.text('O desenho da sua avaliação'), findsOneWidget);
      expect(find.text('SEU NICHO'), findsOneWidget);
      expect(find.text('0 de 10 critérios avaliados'), findsOneWidget);
      expect(find.text('1. Mercado grande'), findsOneWidget);
      expect(find.text('10. Potencial de recorrência'), findsOneWidget);

      // Avalia o critério com nota 4 e verifica a atualização do score
      await tester.ensureVisible(find.text('4').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('4').first);
      await tester.pumpAndSettle();

      expect(find.text('1 de 10 critérios avaliados'), findsOneWidget);
      expect(find.text('/ 50'), findsOneWidget);

      // 10. Gap Analysis: card Do problema à consequência + seções A–D
      final gapTabFinder = find.descendant(
        of: panelFinder,
        matching: find.text('Gap Analysis'),
      );
      await tester.ensureVisible(gapTabFinder);
      await tester.pumpAndSettle();
      await tester.tap(gapTabFinder);
      await tester.pumpAndSettle();

      expect(find.text('Do problema à consequência'), findsOneWidget);
      expect(find.text('A · Problema Nº 1'), findsOneWidget);
      expect(find.text('B · The Old Way'), findsOneWidget);
      expect(find.text('C · Consequence Chain'), findsOneWidget);
      expect(find.text('D · Prova'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Qual problema vamos atacar?'),
        'Orçamentos esfriam sem follow-up',
      );
      await tester.pumpAndSettle();
      expect(find.text('Orçamentos esfriam sem follow-up'), findsWidgets);

      // 11. Custos: adicionar custo e ver o total
      final costsTabFinder = find.descendant(
        of: panelFinder,
        matching: find.text('Custos'),
      );
      await tester.ensureVisible(costsTabFinder);
      await tester.pumpAndSettle();
      await tester.tap(costsTabFinder);
      await tester.pumpAndSettle();

      expect(find.text('CUSTO TOTAL'), findsOneWidget);
      expect(find.text('R\$ 0'), findsWidgets);
      await tester.ensureVisible(find.text('+ Equipe'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('+ Equipe'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Valor (R\$)'),
        '3500',
      );
      await tester.ensureVisible(find.text('Salvar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Salvar'));
      await tester.pumpAndSettle();
      expect(find.text('R\$ 3.500'), findsWidgets);
    },
  );

  testWidgets('BizInfraDialog renderiza card superior de visão e abas A, B e C', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: BizInfraDialog(modules: []),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Card superior conectado e campos dentro de Tab A: AI Growth Infrastructure
    expect(find.text('FAÇA O RESULTADO APARECER NO FLUXO.'), findsOneWidget);
    expect(find.text('Sua infraestrutura em uma visão'), findsOneWidget);
    expect(find.text('ENTRADA'), findsOneWidget);
    expect(find.text('INTELIGÊNCIA'), findsOneWidget);
    expect(find.text('AUTOMAÇÃO'), findsOneWidget);
    expect(find.text('AÇÃO'), findsOneWidget);
    expect(find.text('RESULTADO'), findsOneWidget);

    // 2. Abas disponíveis
    expect(find.text('Infraestrutura de Crescimento de IA'), findsOneWidget);
    expect(find.text('Mecanismo único'), findsOneWidget);
    expect(find.text('Produtização'), findsOneWidget);

    // 3. Tab A ativa: Transformation Flow, AI Use Case e Tech Stack integrados
    expect(find.text('O que entra no sistema?'), findsOneWidget);
    expect(find.text('O que a IA identifica, interpreta ou decide?'), findsOneWidget);
    expect(find.text('O que acontece sem intervenção manual?'), findsOneWidget);
    expect(find.text('Qual ação é executada?'), findsOneWidget);
    expect(find.text('Qual resultado de negócio é produzido?'), findsOneWidget);

    // AI Use Case dentro da mesma Tab A
    final aiRoleFinder = find.text('Qual é o papel específico da IA? Qual gargalo ela elimina?');
    await tester.ensureVisible(aiRoleFinder);
    await tester.pumpAndSettle();
    expect(aiRoleFinder, findsOneWidget);
    expect(find.text('Qual ação antes manual passa a ser automatizada?'), findsOneWidget);
    expect(find.text('Por que esse mecanismo é superior ao processo atual?'), findsOneWidget);
    expect(find.text('Proposta de valor já validada?'), findsOneWidget);
    expect(find.text('Existe case ou evidência?'), findsOneWidget);

    // Tech Stack dentro da mesma Tab A
    final crmFinder = find.text('CRM / System of Record');
    await tester.ensureVisible(crmFinder);
    await tester.pumpAndSettle();
    expect(crmFinder, findsOneWidget);
    expect(find.text('AI / Agent'), findsOneWidget);
    expect(find.text('Automation'), findsNWidgets(2));
    expect(find.text('Data / Knowledge'), findsOneWidget);
    expect(find.text('Integrations'), findsOneWidget);
    expect(find.text('Reporting'), findsOneWidget);

    // 4. Alternar para Tab B: Mecanismo Único
    final tabMecanismoFinder = find.text('Mecanismo único');
    await tester.ensureVisible(tabMecanismoFinder);
    await tester.pumpAndSettle();
    await tester.tap(tabMecanismoFinder);
    await tester.pumpAndSettle();

    // Card do Topo (como na imagem 2)
    expect(find.text('DÊ NOME À TRANSFORMAÇÃO.'), findsOneWidget);
    expect(find.text('A identidade da sua solução'), findsOneWidget);
    expect(find.text('SEU MECANISMO'), findsOneWidget);
    expect(find.text('O nome ganha força quando explica como você produz o resultado.'), findsOneWidget);

    // Seção A: Name the Mechanism (5 campos de opções)
    final secAFinder = find.text('A · Name the Mechanism');
    await tester.ensureVisible(secAFinder);
    await tester.pumpAndSettle();
    expect(secAFinder, findsOneWidget);
    expect(find.text('Opção 1 · Nome do Mecanismo'), findsOneWidget);
    expect(find.text('Opção 5 · Nome do Mecanismo'), findsOneWidget);

    // Seção B: Nome Escolhido + Suffixes de Autoridade
    final secBFinder = find.text('B · Nome escolhido');
    await tester.ensureVisible(secBFinder);
    await tester.pumpAndSettle();
    expect(secBFinder, findsOneWidget);
    expect(find.text('SYSTEM'), findsOneWidget);
    expect(find.text('ENGINE'), findsOneWidget);
    expect(find.text('PROTOCOL'), findsOneWidget);
    expect(find.text('OS'), findsOneWidget);
    expect(find.text('METHOD'), findsOneWidget);
    expect(find.text('FRAMEWORK'), findsOneWidget);

    // Seção C: Why it's different
    final secCFinder = find.text('C · Why it\'s different');
    await tester.ensureVisible(secCFinder);
    await tester.pumpAndSettle();
    expect(secCFinder, findsOneWidget);
    expect(find.text('O que existe de novo nessa abordagem?'), findsOneWidget);
    expect(find.text('O que torna a solução difícil de comparar diretamente?'), findsOneWidget);
    expect(find.text('Por que o cliente compraria isso em vez de "uma automação"?'), findsOneWidget);

    // Seção D: One-liner (como na imagem 1)
    final secDFinder = find.text('D · One-liner — como o mecanismo funciona?');
    await tester.ensureVisible(secDFinder);
    await tester.pumpAndSettle();
    expect(secDFinder, findsOneWidget);
    expect(find.text('o mecanismo'), findsOneWidget);
    expect(find.text('o quê'), findsOneWidget);
    expect(find.text('input'), findsOneWidget);
    expect(find.text('resultado'), findsOneWidget);
    expect(find.text('método antigo'), findsOneWidget);

    // 5. Alternar para Tab C: Produtização
    final tabProdutizacaoFinder = find.text('Produtização');
    await tester.ensureVisible(tabProdutizacaoFinder);
    await tester.pumpAndSettle();
    await tester.tap(tabProdutizacaoFinder);
    await tester.pumpAndSettle();

    // 5.1 Bloco Core Assets dentro de Produtização
    expect(find.text('— o que será construído uma única vez?'), findsOneWidget);
    expect(find.text('Estrutura do CRM'), findsOneWidget);
    expect(find.text('Workflows'), findsOneWidget);
    expect(find.text('Prompt Master'), findsOneWidget);
    expect(find.text('Knowledge Base'), findsOneWidget);
    expect(find.text('SOPs / Checklists'), findsOneWidget);

    // 5.2 Bloco Client Variables dentro de Produtização
    final clientVarFinder = find.text('— o que muda de cliente para cliente?');
    await tester.ensureVisible(clientVarFinder);
    await tester.pumpAndSettle();
    expect(clientVarFinder, findsOneWidget);
    final addVarFinder = find.text('Adicionar variável');
    await tester.ensureVisible(addVarFinder);
    await tester.pumpAndSettle();
    await tester.tap(addVarFinder);
    await tester.pumpAndSettle();
    expect(find.text('VAR #1'), findsOneWidget);

    // 5.3 Bloco Deployment Logic dentro de Produtização
    final deployLogicFinder = find.text('— conjunto de passos fixo para implantação de cada cliente');
    await tester.ensureVisible(deployLogicFinder);
    await tester.pumpAndSettle();
    expect(deployLogicFinder, findsOneWidget);
    expect(find.text('Duplicar a estrutura-base'), findsOneWidget);
    expect(find.text('Inserir dados e contexto do cliente'), findsOneWidget);
    expect(find.text('Conectar contas e fontes de dados'), findsOneWidget);
    expect(find.text('Configurar variáveis específicas'), findsOneWidget);
    expect(find.text('Validar o funcionamento'), findsOneWidget);
    expect(find.text('Liberar a infraestrutura'), findsOneWidget);

    // 5.4 Bloco Productization Test dentro de Produtização
    final prodTestFinder = find.text('quanto pode ser padronizado?');
    await tester.ensureVisible(prodTestFinder);
    await tester.pumpAndSettle();
    expect(prodTestFinder, findsOneWidget);
    expect(find.text('20%'), findsOneWidget);
    expect(find.text('40%'), findsOneWidget);
    expect(find.text('60%'), findsOneWidget);
    expect(find.text('80%'), findsOneWidget);
    expect(find.text('90%+'), findsOneWidget);
    expect(find.text('O que ainda impede essa infraestrutura de ser altamente replicável?'), findsOneWidget);
  });
}
