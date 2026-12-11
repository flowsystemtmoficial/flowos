import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flow_os/core/network/convex_client.dart';
import 'package:flow_os/features/alinhamento/data/triforce_memory.dart';
import 'package:flow_os/features/alinhamento/presentation/memory_editor.dart';
import 'package:flow_os/features/alinhamento/presentation/memory_entries.dart';
import 'package:flow_os/features/alinhamento/presentation/mentor_message.dart';
import 'package:flow_os/features/alinhamento/presentation/aln_page_widgets.dart';

class FakeMemoryRepository extends MemoryRepository {
  FakeMemoryRepository() : super(ConvexClient('http://localhost'));
  MemoryRow? saved;
  @override
  Future<void> save(MemoryRow row) async {
    saved = row;
  }
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);
  test(
    'exportação contém só registros exibidos e não inclui dono ou identificadores',
    () {
      final rows =
          jsonDecode(
                exportMemoryEntries([
                  {
                    'id': 'private-id',
                    'owner_email': 'private@example.test',
                    'title': 'Minha memória',
                    'body': 'Contexto',
                    'use_in_mentor': false,
                  },
                ]),
              )
              as List;
      expect(rows.single['title'], 'Minha memória');
      expect(rows.single.containsKey('owner_email'), false);
      expect(rows.single.containsKey('id'), false);
      expect(
        AlnBottomNav.destinos(
          comeceAqui: false,
          desktop: true,
        ).singleWhere((row) => row.navIndex == AlnBottomNav.memoria).rota,
        '/alinhamento/memoria',
      );
    },
  );
  testWidgets(
    'adicionar memória salva conteúdo real e opção de uso no Mentor',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repository = FakeMemoryRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [memoryRepositoryProvider.overrideWithValue(repository)],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => editTriforceMemory(context),
                  child: const Text('Adicionar'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Adicionar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), 'Minha decisão');
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'Priorizar retenção este mês.',
      );
      await tester.tap(find.text('Salvar memória'));
      await tester.pumpAndSettle();
      expect(repository.saved!['title'], 'Minha decisão');
      expect(repository.saved!['body'], 'Priorizar retenção este mês.');
      expect(repository.saved!['use_in_mentor'], true);
      expect(repository.saved!['revision'], 0);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'guardar resposta do Mentor exige revisão e começa fora do contexto',
    (tester) async {
      final repository = FakeMemoryRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [memoryRepositoryProvider.overrideWithValue(repository)],
          child: const MaterialApp(
            home: Scaffold(
              body: MentorMessage(
                message: {
                  'role': 'assistant',
                  'body': 'Sugestão a revisar',
                  'sources': [],
                  'coverage': [],
                },
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byTooltip('Guardar na memória'));
      await tester.pumpAndSettle();
      expect(repository.saved, null);
      await tester.tap(find.text('Salvar memória'));
      await tester.pumpAndSettle();
      expect(repository.saved!['body'], 'Sugestão a revisar');
      expect(repository.saved!['use_in_mentor'], false);
    },
  );
  testWidgets('lista vazia não apresenta memórias simuladas', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MemoryEntries(
            data: const {'entries': [], 'total': 0},
            exporting: false,
            busy: false,
            offset: 0,
            onPage: (_) {},
            onEdit: (_) {},
            onPin: (_) {},
            onToggle: (_) {},
            onDelete: (_) {},
          ),
        ),
      ),
    );
    expect(find.textContaining('Nenhuma memória encontrada'), findsOneWidget);
  });
}
