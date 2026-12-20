import 'package:flow_os/features/alinhamento/data/bu_odisseia_io.dart';
import 'package:flow_os/features/alinhamento/data/meses.dart' show AnoRegistro;
import 'package:flow_os/features/alinhamento/presentation/odisseia_ano_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'helpers/inter_stand_in.dart';

void main() {
  setUp(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await loadInterStandIn();
  });

  testWidgets('Odisseia de BU: anos 2027 a 2031, sem Prompt IA e sem navegar de ano', (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final pedidos = <OdisseiaChave>[];
    const escopo = OdisseiaEscopo(key: 'imobgrowth', produto: 'app', titulo: 'ImobGrowth · App');
    await tester.pumpWidget(ProviderScope(
      overrides: [
        anoOdisseiaProvider.overrideWith((ref, c) async {
          pedidos.add(c);
          return AnoRegistro({'ano': c.ano, 'palavra': 'Tema ${c.ano}', 'temasTrimestres': <String, dynamic>{}});
        }),
      ],
      child: const MaterialApp(home: Scaffold(body: OdisseiaAnoCard(fullScreen: true, escopo: escopo))),
    ));
    await tester.pumpAndSettle();

    for (final ano in [2027, 2028, 2029, 2030, 2031]) {
      expect(find.text('Ano $ano: Tema $ano'), findsOneWidget);
    }
    expect(find.textContaining('2032'), findsNothing);
    expect(find.text('2027–2031'), findsOneWidget);
    expect(find.text('Prompt IA Anual'), findsNothing);
    expect(find.byTooltip('Próximo ano'), findsNothing);
    expect(find.textContaining('ImobGrowth · App'), findsWidgets);
    expect(pedidos.every((c) => c.bu == 'imobgrowth' && c.produto == 'app'), isTrue);
  });
}
