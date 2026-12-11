import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flow_os/fitflow/features/admin/widgets/bracket_tree_view.dart';

void main() {
  testWidgets('BracketTreeView destaca atleta pesquisado quando highlightQuery bate com o nome', (tester) async {
    final rounds = [
      {
        'roundIndex': 0,
        'title': 'Semifinal',
        'matches': [
          {
            'matchId': 'm1',
            'competitorA': {'id': 'ath_1', 'name': 'Alfonso Pinto Rogerio', 'photoUrl': null},
            'competitorB': {'id': 'ath_2', 'name': 'Carlos Eduardo Silva', 'photoUrl': null},
            'winnerId': null,
          },
        ],
      },
    ];

    final athletes = [
      {'registrationId': 'ath_1', 'name': 'Alfonso Pinto Rogerio', 'gender': 'Masc'},
      {'registrationId': 'ath_2', 'name': 'Carlos Eduardo Silva', 'gender': 'Masc'},
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BracketTreeView(
            rounds: rounds,
            athletes: athletes,
            primary: const Color(0xFF00E5FF),
            isBusy: false,
            highlightQuery: 'Alfonso',
            onSetCompetitor: (_, __, ___) {},
            onSetWinner: (_, __) {},
            avatarBuilder: (name, photoUrl, {double size = 32, double radius = 8}) => Text(name[0]),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verifica que o atleta pesquisado foi renderizado
    expect(find.text('Alfonso Pinto Rogerio [M]'), findsOneWidget);
    // Verifica que o ícone de destaque de atleta foi renderizado
    expect(find.byIcon(Icons.person_pin_circle), findsOneWidget);
  });

  testWidgets('BracketTreeView exibe aviso de FALTA PAGAR quando atleta está com pagamento pendente', (tester) async {
    final rounds = [
      {
        'roundIndex': 0,
        'title': 'Final',
        'matches': [
          {
            'matchId': 'm1',
            'competitorA': {
              'id': 'ath_pendente',
              'name': 'Francisco Anastácio',
              'isPaid': false,
              'paymentStatus': 'pending',
            },
            'competitorB': {
              'id': 'ath_pago',
              'name': 'José Santos',
              'isPaid': true,
              'paymentStatus': 'paid',
            },
            'winnerId': null,
          },
        ],
      },
    ];

    final athletes = [
      {
        'registrationId': 'ath_pendente',
        'name': 'Francisco Anastácio',
        'gender': 'Masc',
        'isPaid': false,
        'paymentStatus': 'pending',
      },
      {
        'registrationId': 'ath_pago',
        'name': 'José Santos',
        'gender': 'Masc',
        'isPaid': true,
        'paymentStatus': 'paid',
      },
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BracketTreeView(
            rounds: rounds,
            athletes: athletes,
            primary: const Color(0xFF00E5FF),
            isBusy: false,
            onSetCompetitor: (_, __, ___) {},
            onSetWinner: (_, __) {},
            avatarBuilder: (name, photoUrl, {double size = 32, double radius = 8}) => Text(name[0]),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verifica que o aviso FALTA PAGAR foi renderizado para o atleta pendente
    expect(find.text('FALTA PAGAR'), findsWidgets);
    expect(find.byIcon(Icons.warning_amber_rounded), findsWidgets);
  });
}
