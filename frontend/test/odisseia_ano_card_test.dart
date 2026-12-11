import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flow_os/features/alinhamento/data/alinhamento_repository.dart';
import 'package:flow_os/features/alinhamento/data/meses.dart';
import 'package:flow_os/features/alinhamento/presentation/odisseia_ano_card.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;
  for (final width in [360.0, 1100.0]) {
    testWidgets('Mapa anual expande trimestre e troca ano em $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 1500);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            anoProvider.overrideWith(
              (ref, ano) async => AnoRegistro({
                'ano': ano,
                'palavra': 'Construir solidez',
                'temasTrimestres': {'2': 'Consolidar minha carreira'},
              }),
            ),
            ciclosProvider.overrideWith((ref) async => []),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(child: OdisseiaAnoCard()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Construir solidez'), findsNWidgets(5));
      expect(find.text('Visualização dos Horizontes 👁'), findsOneWidget);
      expect(
        find.textContaining('Como minha vida será daqui'),
        findsNWidgets(3),
      );
      final primeiroAno = find.text(
        'Ano ${DateTime.now().year}: Construir solidez',
      );
      if (width < 600) {
        await tester.drag(find.byType(InteractiveViewer), const Offset(-260, 0));
        await tester.pumpAndSettle();
      }
      await tester.ensureVisible(primeiroAno);
      await tester.tap(primeiroAno);
      await tester.pumpAndSettle();
      expect(find.textContaining('º Trimestre:'), findsNWidgets(4));
      expect(
        find.text('2º Trimestre: Consolidar minha carreira'),
        findsOneWidget,
      );
      if (width < 600) {
        await tester.drag(find.byType(InteractiveViewer), const Offset(-460, 0));
        await tester.pumpAndSettle();
      }
      await tester.ensureVisible(find.byTooltip('Editar tema do 2º trimestre'));
      await tester.tap(find.byTooltip('Editar tema do 2º trimestre'));
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(TextField, 'Consolidar minha carreira'),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('1º Trimestre: Trabalho duro'));
      await tester.tap(find.text('1º Trimestre: Trabalho duro'));
      await tester.pumpAndSettle();
      expect(find.text('Estratégia 🎯'), findsOneWidget);
      expect(find.text('Planejamento 🗓️'), findsOneWidget);
      expect(find.text('Janeiro'), findsOneWidget);
      expect(find.text('Fevereiro'), findsOneWidget);
      expect(find.text('Março'), findsOneWidget);
      expect(find.text('Semana 4: Revisão Mensal'), findsOneWidget);
      expect(find.text('Semana 8: Revisão Mensal'), findsOneWidget);
      expect(find.text('Semana 12: Revisão Mensal'), findsOneWidget);
      expect(find.text('Objetivos 🎯'), findsOneWidget);
      expect(find.text('Metas 🎯 (Alvo Trimestral)'), findsOneWidget);
      expect(find.text('Projetos Alvo 📝'), findsOneWidget);
      await tester.ensureVisible(find.byTooltip('Próximo ano'));
      await tester.tap(find.byTooltip('Próximo ano'));
      await tester.pumpAndSettle();
      expect(
        find.text('Ano ${DateTime.now().year + 1}: Construir solidez'),
        findsOneWidget,
      );
      expect(find.text('Janeiro'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
