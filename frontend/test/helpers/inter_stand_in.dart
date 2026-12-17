import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Em teste o google_fonts não baixa a Inter e o Flutter cai na fonte "Ahem", em que cada letra
/// ocupa a largura inteira do corpo do texto. Isso gera overflows que não existem no app.
/// Registra a Roboto que vem no SDK do Flutter nas famílias que o `GoogleFonts.inter` pede
/// (Inter_regular, Inter_500…Inter_800). A Roboto é um pouco mais estreita que a Inter, então
/// use margem folgada ao validar layouts justos.
Future<void> loadInterStandIn() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return;
  const files = {
    'Inter_regular': 'roboto-regular.ttf',
    'Inter_500': 'roboto-medium.ttf',
    'Inter_600': 'roboto-bold.ttf',
    'Inter_700': 'roboto-bold.ttf',
    'Inter_800': 'roboto-bold.ttf',
  };
  for (final entry in files.entries) {
    final file = File('$root/bin/cache/artifacts/material_fonts/${entry.value}');
    if (!file.existsSync()) continue;
    final loader = FontLoader(entry.key)
      ..addFont(Future.value(ByteData.sublistView(Uint8List.fromList(file.readAsBytesSync()))));
    await loader.load();
  }
}
