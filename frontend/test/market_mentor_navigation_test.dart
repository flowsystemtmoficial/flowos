import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flow_os/core/network/convex_client.dart';
import 'package:flow_os/features/alinhamento/data/alinhamento_repository.dart';
import 'package:flow_os/features/alinhamento/data/mentor_repository.dart';
import 'package:flow_os/features/alinhamento/presentation/aln_page_widgets.dart';
import 'package:flow_os/features/alinhamento/presentation/market_mentor_launch.dart';
import 'package:flow_os/features/alinhamento/presentation/mentor_chat.dart';
import 'package:flow_os/features/alinhamento/presentation/mentor_route.dart';
import 'package:flow_os/features/alinhamento/presentation/mentor_screen.dart';
import 'helpers/inter_stand_in.dart';
import 'mentor_test.dart' show FakeMentorRepository;

/// Evita rede real: as telas largas (sidebar) disparam dezenas de consultas que,
/// no CI, demoravam e deixavam o teste instável.
class _OfflineConvexClient extends ConvexClient {
  _OfflineConvexClient() : super('https://example.invalid');

  @override
  Future<dynamic> query(String apiRoute, Map<String, dynamic> args) async =>
      throw Exception('offline no teste');
}

void main() {
  setUp(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    // Sem isso o teste usa a fonte Ahem (largura exagerada) e acusa overflow que não existe no app.
    await loadInterStandIn();
  });
  for (final width in [360.0, 1280.0]) {
    testWidgets(
      'Analisar abre Mentor pela rota, sem exceções visuais, em $width px',
      (tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final repository = FakeMentorRepository();
        final router = GoRouter(
          initialLocation: '/alinhamento/business?aba=8',
          routes: [
            GoRoute(
              path: '/alinhamento/business',
              builder: (context, _) => AlnScaffold(
                navIndex: AlnBottomNav.business,
                mostrarAssistente: false,
                body: Center(
                  child: TextButton(
                    onPressed: () => launchMarketMentor(context, {
                      'id': '11111111-1111-4111-8111-111111111111',
                      'name': 'Academias',
                      'details': {'geography': 'Ceará'},
                    }),
                    child: const Text('Analisar mercado'),
                  ),
                ),
              ),
            ),
            GoRoute(path: '/alinhamento/mentor', builder: buildMentorRoute),
          ],
        );
        addTearDown(router.dispose);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              convexClientProvider.overrideWithValue(_OfflineConvexClient()),
              mentorRepositoryProvider.overrideWithValue(repository),
              comeceConcluidoProvider.overrideWith((ref) async => true),
              perfilProvider.overrideWith(
                (ref) async => {'email': 'owner@example.test'},
              ),
              lembretesProvider.overrideWith((ref) async => []),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Analisar mercado'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Abrir conversa'));
        await tester.pumpAndSettle();
        expect(
          GoRouterState.of(tester.element(find.byType(MentorChat))).uri.path,
          '/alinhamento/mentor',
        );
        expect(find.byType(MentorScreen), findsOneWidget);
        expect(find.byType(MentorChat), findsOneWidget);
        expect(find.text('Mercado de Academias em Ceará'), findsOneWidget);
        expect(repository.asks, 0);
        expect(tester.takeException(), isNull);
        router.pop();
        await tester.pumpAndSettle();
        expect(
          router.routeInformationProvider.value.uri.queryParameters['aba'],
          '8',
        );
        expect(find.text('Analisar mercado'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}
