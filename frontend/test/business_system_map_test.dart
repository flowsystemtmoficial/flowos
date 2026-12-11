import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flow_os/features/alinhamento/data/business_system.dart';
import 'package:flow_os/features/alinhamento/presentation/business_map_layout.dart';
import 'package:flow_os/features/alinhamento/presentation/business_map_node.dart';
import 'package:flow_os/features/alinhamento/presentation/business_system_map.dart';

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets(
    'stage can move before the first node and persist a negative coordinate',
    (tester) async {
      final stages = leadSystemTemplate();
      Offset? moved;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: BizSystemMap(
              stages: stages,
              onMove: (_, position) => moved = position,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final camera = tester
          .widget<InteractiveViewer>(find.byType(InteractiveViewer))
          .transformationController!;
      final matrix = camera.value.clone();
      matrix.setTranslationRaw(matrix.storage[12] + 240, matrix.storage[13], 0);
      camera.value = matrix;
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(BizMapNode).first),
      );
      await gesture.moveBy(const Offset(-20, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(-40, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(-40, 0));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(moved, isNotNull);
      expect(moved!.dx, lessThan(0));
      stages.first['position'] = {'x': moved!.dx, 'y': moved!.dy};
      final restored = BizMapLayout.fromStages(stages);
      expect(restored.worldPosition(stages.first['id']), moved);
      expect(
        restored.positions[stages.first['id']]!.dx,
        greaterThanOrEqualTo(0),
      );
      expect(restored.worldPosition('triagem'), const Offset(350, 430));
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Enquadrar mapa'));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byType(BizMapNode).first).left,
        greaterThanOrEqualTo(0),
      );
    },
  );

  testWidgets('drag moves a stage and restores its saved position', (
    tester,
  ) async {
    final stages = leadSystemTemplate();
    Offset? moved;
    int? movedIndex;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          body: BizSystemMap(
            stages: stages,
            onMove: (index, position) {
              movedIndex = index;
              moved = position;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final before = BizMapLayout.fromStages(
      stages,
    ).positions[stages.first['id']]!;
    await tester.drag(find.byType(BizMapNode).first, const Offset(60, 30));
    await tester.pumpAndSettle();
    expect(movedIndex, 0);
    expect(moved, isNotNull);
    expect(moved!.dx, greaterThan(before.dx));
    expect(moved!.dy, greaterThan(before.dy));
    stages.first['position'] = {'x': moved!.dx, 'y': moved!.dy};
    expect(
      BizMapLayout.fromStages(stages).positions[stages.first['id']],
      moved,
    );
    expect((stages.first['transitions'] as List).first['to'], 'triagem');
    expect(tester.takeException(), isNull);
  });

  test(
    'layout keeps branches distinct and handles cycles and disconnected stages',
    () {
      final stages = leadSystemTemplate();
      final layout = BizMapLayout.fromStages(stages);
      expect(layout.positions.length, stages.length);
      expect(
        layout.positions['quente']!.dy,
        lessThan(layout.positions['morno']!.dy),
      );
      expect(
        layout.positions['morno']!.dy,
        lessThan(layout.positions['frio']!.dy),
      );
      final custom = BizMapLayout.fromStages([
        {
          'id': 'a',
          'transitions': [
            {'to': 'b'},
          ],
        },
        {
          'id': 'b',
          'transitions': [
            {'to': 'a'},
          ],
        },
        {'id': 'c', 'transitions': []},
      ]);
      expect(custom.positions.length, 3);
      expect(custom.positions.values.toSet().length, 3);
    },
  );

  testWidgets(
    'map opens stage details, editing and fullscreen on a narrow screen',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      int? edited;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: BizSystemMap(
                  stages: leadSystemTemplate(),
                  onEdit: (index) => edited = index,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final node = find.byType(BizMapNode).first;
      await tester.tap(node);
      await tester.pumpAndSettle();
      expect(find.textContaining('Conversões / LP Views'), findsOneWidget);
      await tester.tap(find.text('Editar etapa'));
      await tester.pumpAndSettle();
      expect(edited, 0);
      await tester.tap(find.byTooltip('Tela cheia'));
      await tester.pumpAndSettle();
      expect(find.text('Mapa do sistema'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Fechar mapa'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Aumentar zoom'));
      await tester.tap(find.byTooltip('Enquadrar mapa'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('desktop map renders all template stages', (tester) async {
    tester.view.physicalSize = const Size(1400, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          body: RepaintBoundary(
            key: key,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Aquisição e Qualificação de Leads',
                    style: TextStyle(fontSize: 24),
                  ),
                  const SizedBox(height: 24),
                  BizSystemMap(stages: leadSystemTemplate(), expanded: true),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(BizMapNode), findsNWidgets(14));
    expect(tester.takeException(), isNull);
    if (const bool.fromEnvironment('CAPTURE_MAP')) {
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final file = File('build/business-system-map.png');
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
  });
}
