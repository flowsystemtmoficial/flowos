import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/utils/file_saver.dart';
import 'event_registration_utils.dart';

class EventRegistrationsExport {
  static Future<String?> saveSpreadsheet({
    required List<dynamic> registrations,
    required String eventTitle,
    String? eventType,
    String? scopeLabel,
  }) async {
    if (registrations.isEmpty) {
      throw Exception('Não há inscritos para exportar.');
    }

    final bytes = buildEventRegistrationsCsvBytes(
      registrations: registrations,
      eventType: eventType,
    );
    final fileName = buildEventRegistrationsFileName(eventTitle, scopeLabel: scopeLabel);

    return FileSaver.saveFile(bytes: bytes, fileName: fileName);
  }

  static String successMessage({
    required int count,
    String? savedPath,
    bool filtered = false,
  }) {
    final label = filtered
        ? '$count inscrito${count == 1 ? '' : 's'} filtrado${count == 1 ? '' : 's'}'
        : '$count inscrito${count == 1 ? '' : 's'}';
    if (kIsWeb) {
      return 'Planilha com $label baixada no navegador.';
    }
    if (savedPath != null && savedPath.isNotEmpty) {
      return 'Planilha salva em: $savedPath';
    }
    return 'Planilha com $label exportada.';
  }
}
