import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flow_os/features/alinhamento/data/identidade.dart';
import 'package:flow_os/features/alinhamento/presentation/habitos_fluidos_widgets.dart';

void main() {
  test('lê planos persistidos e mantém compatibilidade com hábitos antigos', () {
    final antigo = Tarefa.fromJson({'_id': 'h1', 'titulo': 'Ler'});
    expect(antigo.nivelConsciencia, isNull);
    expect(antigo.cenarioMinimo, isNull);
    final atual = Tarefa.fromJson({
      '_id': 'h2',
      'nivelConsciencia': 3,
      'cenarioMinimo': 'Uma página',
      'substituicao': 'Ler em vez de abrir a rede social',
      'alertaRetomada': 'Retome hoje',
    });
    expect(atual.nivelConsciencia, 3);
    expect(atual.cenarioMinimo, 'Uma página');
    expect(atual.substituicao, contains('Ler'));
    expect(atual.alertaRetomada, 'Retome hoje');
  });

  testWidgets('editor recupera valores, registra alterações e permite limpar', (tester) async {
    final plano = <String, dynamic>{'cenarioMinimo': 'Uma página', 'nivelConsciencia': 2};
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: HabitoFluidoEditor(valores: plano, mauHabito: true)),
        ),
      ),
    );
    await tester.tap(find.text('Hábitos fluidos · plano e aprendizado'));
    await tester.pumpAndSettle();
    expect(find.text('Uma página'), findsOneWidget);
    final minimo = find.byKey(const ValueKey('cenarioMinimo'));
    await tester.ensureVisible(minimo);
    await tester.enterText(minimo, '  Duas páginas  ');
    expect(plano['cenarioMinimo'], 'Duas páginas');
    await tester.enterText(minimo, '');
    expect(plano['cenarioMinimo'], isNull);
    final substituicao = find.byKey(const ValueKey('substituicao'));
    await tester.ensureVisible(substituicao);
    await tester.enterText(substituicao, 'Ler para relaxar');
    expect(plano['substituicao'], 'Ler para relaxar');
  });
}
