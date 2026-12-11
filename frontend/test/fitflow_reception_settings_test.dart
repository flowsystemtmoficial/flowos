import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/fitflow/features/admin/communications/connection_panel.dart';
import '../lib/fitflow/features/admin/communications/conversation_message.dart';

void main() {
  testWidgets('configurações simplificadas não apagam o catálogo do CT', (
    tester,
  ) async {
    Map<String, dynamic>? changes;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ConnectionPanel(
              config: const {
                'state': 'open',
                'enabled': false,
                'billingEnabled': false,
              },
              call: (method, path, args) async {
                changes = args;
                return {};
              },
              onChanged: () async {},
            ),
          ),
        ),
      ),
    );
    expect(find.text('Horários públicos'), findsNothing);
    expect(find.text('Planos e valores públicos'), findsNothing);
    expect(find.text('Salvar informações'), findsNothing);
    await tester.tap(find.byType(Switch).first);
    await tester.pump();
    expect(changes?['enabled'], true);
    expect(changes?.containsKey('publicInfo'), false);
  });

  testWidgets('histórico exibe texto enviado e nomes dos botões', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ConversationMessage(
            message: {
              'direction': 'out',
              'kind': 'text',
              'body': 'Conseguiu pagar?',
              'status': 'read',
              'createdAt': '2026-10-14T12:00:00Z',
              'displayButtons': ['Já paguei', 'Ainda não paguei'],
            },
          ),
        ),
      ),
    );
    expect(find.text('Conseguiu pagar?'), findsOneWidget);
    expect(find.text('Já paguei'), findsOneWidget);
    expect(find.text('Ainda não paguei'), findsOneWidget);
  });
}
