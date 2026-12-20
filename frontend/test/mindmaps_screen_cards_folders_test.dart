import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flow_os/core/network/convex_client.dart';
import 'package:flow_os/core/config/app_config.dart';
import 'package:flow_os/features/alinhamento/presentation/assistente_bot.dart';
import 'package:flow_os/features/dashboard/presentation/flowos_mindmaps_screen.dart';
import 'package:flow_os/features/dashboard/presentation/mindmap_api.dart';

class MockMindMapsConvexClient extends ConvexClient {
  MockMindMapsConvexClient() : super('https://example.invalid');

  final List<Map<String, dynamic>> maps = [
    {
      '_id': 'map_1',
      'title': 'Maquina de Primeiros Clientes',
      'description': 'Funil de aquisição outbound e CRM',
      'updatedAt': 1760000000000,
      'data': {
        'folder': 'Vendas',
        'nodes': [
          {'id': 'root', 'text': 'Maquina', 'x': 0.0, 'y': 0.0, 'isRoot': true},
          {'id': 'n1', 'text': 'Lista', 'x': 200.0, 'y': 0.0},
          {'id': 'n2', 'text': 'Abordagem', 'x': 400.0, 'y': 0.0},
        ],
        'edges': [
          {'from': 'root', 'to': 'n1'},
          {'from': 'n1', 'to': 'n2'},
        ],
      },
    },
    {
      '_id': 'map_2',
      'title': 'Infraestrutura de IA',
      'description': 'Modelos locais e agentes autônomos',
      'updatedAt': 1760000000000,
      'data': {
        'folder': 'Infraestrutura',
        'nodes': [
          {'id': 'root', 'text': 'IA Core', 'x': 0.0, 'y': 0.0, 'isRoot': true},
        ],
        'edges': [],
      },
    },
  ];

  @override
  Future<dynamic> query(String apiRoute, Map<String, dynamic> args) async {
    if (apiRoute.endsWith(':list')) {
      return maps;
    }
    return [];
  }

  @override
  Future<dynamic> mutation(String apiRoute, Map<String, dynamic> args, {bool idempotent = false}) async {
    return true;
  }
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('FlowOSMindMapsScreen renderiza cards, pastas e chatbot TRI sem botoes obsoletos', (
    tester,
  ) async {
    final client = MockMindMapsConvexClient();
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          convexClientProvider.overrideWithValue(client),
          appConfigProvider.overrideWith(
            (ref) => const AppConfig(
              flavor: Flavor.alinhamento,
              appName: 'Triforce',
              initialRoute: '/',
              primaryColor: Colors.purple,
            ),
          ),
        ],
        child: const MaterialApp(
          home: FlowOSMindMapsScreen(api: MindMapApi.triforce),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // 1. Valida que os cards dos mapas mentais aparecem na tela
    expect(find.text('Maquina de Primeiros Clientes'), findsOneWidget);
    expect(find.text('Infraestrutura de IA'), findsOneWidget);
    expect(find.text('3 nós'), findsOneWidget);
    expect(find.text('1 nós'), findsOneWidget);

    // 2. Valida que as pastas são exibidas como chips no topo
    expect(find.text('Todas (2)'), findsOneWidget);
    expect(find.text('Vendas (1)'), findsOneWidget);
    expect(find.text('Infraestrutura (1)'), findsOneWidget);
    expect(find.text('Nova Pasta'), findsOneWidget);

    // 3. Valida que o Chatbot TRI oficial está presente na tela como FAB
    expect(find.byType(AssistenteFab), findsOneWidget);

    // 4. Valida que os botões obsoletos foram completamente removidos da AppBar
    expect(find.byTooltip('Trazer mapas do FGA OS'), findsNothing);
    expect(find.byTooltip('Importar mapa (JSON)'), findsNothing);

    // 5. Clica no filtro de pasta 'Vendas' e valida que filtra os cards
    await tester.tap(find.text('Vendas (1)'));
    await tester.pumpAndSettle();

    expect(find.text('Maquina de Primeiros Clientes'), findsOneWidget);
    expect(find.text('Infraestrutura de IA'), findsNothing);

    // 6. Volta para 'Todas (2)'
    await tester.tap(find.text('Todas (2)'));
    await tester.pumpAndSettle();

    expect(find.text('Maquina de Primeiros Clientes'), findsOneWidget);
    expect(find.text('Infraestrutura de IA'), findsOneWidget);
  });
}
