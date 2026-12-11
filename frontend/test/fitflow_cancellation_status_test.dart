import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flow_os/fitflow/features/student/widgets/financial_card.dart';

void main() {
  testWidgets('cadastro inativo não aparece em dia mesmo com valor zero', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(ProviderScope(child: MaterialApp(home: Scaffold(
      body: FinancialCard(member: {'status': 'inactive', 'paymentStatus': 'paid', 'finalAmount': 0, 'planId': 'plan'}, onRefresh: () {}),
    ))));
    await tester.pumpAndSettle();
    expect(find.text('Cancelou'), findsOneWidget);
    expect(find.text('Em dia'), findsNothing);
    expect(find.text('Pagar Agora'), findsNothing);
  });
}
