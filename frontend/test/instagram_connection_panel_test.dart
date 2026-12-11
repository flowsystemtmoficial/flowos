import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flow_os/fitflow/features/admin/communications/instagram_connection_panel.dart';

void main() {
  testWidgets('Instagram sem credenciais não oferece conexão fictícia', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: InstagramConnectionPanel(
              call: (method, path, args) async => {
                'configured': false,
                'connected': false,
                'enabled': false,
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text(
        'O aplicativo da Meta ainda precisa ser configurado no servidor.',
      ),
      findsOneWidget,
    );
    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Conectar Instagram'),
    );
    expect(button.onPressed, isNull);
    expect(find.byType(SwitchListTile), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('conexão solicita OAuth sem ativar atendimento', (tester) async {
    final calls = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: InstagramConnectionPanel(
              call: (method, path, args) async {
                calls.add(path);
                if (path == 'communications:connectInstagram') {
                  return {
                    'url':
                        'https://www.instagram.com/oauth/authorize?state=ficticio',
                  };
                }
                return {
                  'configured': true,
                  'connected': false,
                  'enabled': false,
                };
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Conectar Instagram'));
    await tester.pumpAndSettle();
    expect(calls, contains('communications:connectInstagram'));
    expect(calls, isNot(contains('communications:updateInstagramConfig')));
    expect(find.text('Abrir autorização do Instagram'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
