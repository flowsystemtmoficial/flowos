import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flow_os/features/alinhamento/data/alinhamento_repository.dart';
import 'package:flow_os/features/alinhamento/data/spotify_repository.dart';
import 'package:flow_os/features/alinhamento/presentation/triforce_header.dart';

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  for (final width in [360.0, 1200.0]) {
    testWidgets('Cabeçalho fixo e ações da conta em $width px', (tester) async {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final router = GoRouter(routes: [
        GoRoute(path: '/', builder: (_, _) => Scaffold(
          appBar: TriforceAppBar(toolbar: AppBar(title: const Text('Início'))),
          body: ListView(children: List.generate(40, (i) => SizedBox(height: 80, child: Text('Item $i')))),
        )),
      ]);
      addTearDown(router.dispose);
      await tester.pumpWidget(ProviderScope(overrides: [
        perfilProvider.overrideWith((ref) async => {'email': 'gabriel@example.com'}),
        lembretesProvider.overrideWith((ref) async => []),
        spotifyStatusProvider.overrideWith((ref) async => const SpotifyStatus()),
      ], child: MaterialApp.router(routerConfig: router)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final position = tester.getTopLeft(find.byType(TriforceHeader));
      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byType(TriforceHeader)), position);
      expect(find.byTooltip('Spotify Connect'), findsOneWidget);
      expect(find.byTooltip('Notificações'), findsOneWidget);
      await tester.tap(find.byTooltip('Minha conta'));
      await tester.pumpAndSettle();
      expect(find.text('Minha conta e configurações'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
