import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flow_os/features/alinhamento/data/business_foundation.dart';
import 'package:flow_os/features/alinhamento/presentation/business_foundation.dart';

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);
  testWidgets('base estratégica exige as cinco definições na ordem correta', (
    tester,
  ) async {
    final draft = BizFoundationDraft(null);
    addTearDown(draft.dispose);
    final form = GlobalKey<FormState>();
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Form(
                key: form,
                child: BizFoundationFields(draft: draft),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(form.currentState!.validate(), isFalse);
    for (final field in businessFoundationFields) {
      draft.controllers[field]!.text = 'Definição de $field';
    }
    expect(form.currentState!.validate(), isTrue);
    expect(draft.toJson().keys.toList(), businessFoundationFields);
    final foundation = BizFoundation.fromJson(draft.toJson());
    expect(foundation.complete, isTrue);
    expect(BizFoundation.fromJson({}).complete, isFalse);
    expect(tester.takeException(), isNull);
  });
}
