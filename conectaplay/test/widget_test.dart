import 'package:conectaplay/app/app.dart';
import 'package:conectaplay/app/theme.dart';
import 'package:conectaplay/core/constants/app_env.dart';
import 'package:conectaplay/core/errors/app_exception.dart';
import 'package:conectaplay/core/network/api_client.dart';
import 'package:conectaplay/data/models/playback_request.dart';
import 'package:conectaplay/data/repositories/demo_catalog_repository.dart';
import 'package:conectaplay/data/repositories/media_source_repository.dart';
import 'package:conectaplay/features/auth/providers/auth_provider.dart';
import 'package:conectaplay/features/auth/screens/login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AppEnv defaults to demo mode', () {
    expect(AppEnv.isDemo, isTrue);
    expect(AppEnv.current, AppEnvironment.demo);
  });

  test('DemoCatalogRepository returns movies, series, and channels', () async {
    final repo = DemoCatalogRepository();
    final categories = await repo.getCategories();
    final movies = await repo.getMovies();
    final series = await repo.getSeries();
    final channels = await repo.getChannels();

    expect(categories, contains('Todos'));
    expect(movies, isNotEmpty);
    expect(series, isNotEmpty);
    expect(series.first.seasons, isNotEmpty);
    expect(series.first.seasons.first.episodes, isNotEmpty);
    expect(channels, isNotEmpty);
  });

  testWidgets('LoginScreen renders ConectaPlay branding and demo action',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith(
            (ref) => AuthNotifier(ref.watch(authRepositoryProvider)),
          ),
        ],
        child: MaterialApp(
          theme: ConectaTheme.darkTheme,
          home: const LoginScreen(),
        ),
      ),
    );

    expect(find.text('Entrar'), findsAtLeastNWidgets(1));
    expect(find.text('Entrar no Modo Demonstração'), findsOneWidget);
    expect(find.textContaining('APP_ENV=demo'), findsOneWidget);
  });

  testWidgets('ConectaPlayApp boots on SplashScreen without provider errors',
      (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: ConectaPlayApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('MODO DEMONSTRAÇÃO'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1300));
  });

  test('DemoMediaSource allows authorized demo URLs and rejects unknown hosts',
      () async {
    final source = DemoMediaSource();
    const valid = PlaybackRequest(
      contentId: 'mov-1',
      title: 'Teste',
      subtitle: 'Demo',
      videoUrl:
          'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
    );
    final resolved = await source.preparePlayback(valid);
    expect(resolved.videoUrl, valid.videoUrl);

    const invalid = PlaybackRequest(
      contentId: 'mov-x',
      title: 'Bloqueado',
      subtitle: 'Demo',
      videoUrl: 'https://example.com/video.mp4',
    );
    expect(
      () => source.preparePlayback(invalid),
      throwsA(isA<AppException>()),
    );
  });

  test('ProviderMediaSource throws pending integration AppException', () async {
    final source = ProviderMediaSource(ApiClient());
    const request = PlaybackRequest(
      contentId: 'mov-1',
      title: 'Teste',
      subtitle: 'Prod',
      videoUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
    );
    expect(
      () => source.preparePlayback(request),
      throwsA(isA<AppException>()),
    );
  });
}
