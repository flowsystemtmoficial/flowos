import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:flow_os/fitflow/features/admin/utils/event_registration_utils.dart';
import 'package:flow_os/fitflow/features/admin/utils/event_registrations_export.dart';

void main() {
  group('EventRegistrationsExport & utils - Cancelled registrations filter', () {
    final sampleRegistrations = [
      {
        '_id': 'reg1',
        'status': 'confirmed',
        'isPaid': true,
        'student': {'name': 'Atleta Ativo Confirmado', 'email': 'ativo@gmail.com', 'whatsapp': '11999999999'},
        'belt': 'Azul',
        'weight': '75',
        'modality': 'GI',
      },
      {
        '_id': 'reg2',
        'status': 'cancelled',
        'isPaid': false,
        'student': {'name': 'Atleta Cancelado', 'email': 'cancelado@gmail.com', 'whatsapp': '11888888888'},
        'belt': 'Branca',
        'weight': '80',
        'modality': 'NO-GI',
      },
      {
        '_id': 'reg3',
        'status': 'CANCELADO',
        'isPaid': false,
        'student': {'name': 'Outro Cancelado Caixa Alta', 'email': 'canc2@gmail.com', 'whatsapp': '11777777777'},
        'belt': 'Roxa',
        'weight': '85',
        'modality': 'GI',
      },
      {
        '_id': 'reg4',
        'status': 'pending',
        'isPaid': false,
        'student': {'name': 'Atleta Pendente Ativo', 'email': 'pendente@gmail.com', 'whatsapp': '11666666666'},
        'belt': 'Marrom',
        'weight': '90',
        'modality': 'GI',
      },
    ];

    test('isRegistrationCancelled should properly identify cancelled registrations', () {
      expect(isRegistrationCancelled({'status': 'cancelled'}), isTrue);
      expect(isRegistrationCancelled({'status': 'CANCELLED'}), isTrue);
      expect(isRegistrationCancelled({'status': 'cancelado'}), isTrue);
      expect(isRegistrationCancelled({'status': 'Cancelado'}), isTrue);

      expect(isRegistrationCancelled({'status': 'confirmed'}), isFalse);
      expect(isRegistrationCancelled({'status': 'pending'}), isFalse);
      expect(isRegistrationCancelled({'status': 'paid'}), isFalse);
      expect(isRegistrationCancelled({'status': 'waitlist'}), isFalse);
      expect(isRegistrationCancelled(null), isFalse);
      expect(isRegistrationCancelled({}), isFalse);
    });

    test('buildEventRegistrationsCsvBytes excludes cancelled registrations by default', () {
      final csvBytes = buildEventRegistrationsCsvBytes(
        registrations: sampleRegistrations,
      );
      final csvString = utf8.decode(csvBytes);

      expect(csvString.contains('Atleta Ativo Confirmado'), isTrue);
      expect(csvString.contains('Atleta Pendente Ativo'), isTrue);

      expect(csvString.contains('Atleta Cancelado'), isFalse);
      expect(csvString.contains('Outro Cancelado Caixa Alta'), isFalse);
    });

    test('buildPdfBytes excludes cancelled registrations by default', () async {
      final pdfBytes = await EventRegistrationsExport.buildPdfBytes(
        registrations: sampleRegistrations,
        eventTitle: 'Open Itapipoca',
      );

      expect(pdfBytes, isNotEmpty);
    });

    test('buildPdfBytes throws when all registrations are cancelled and none are active', () async {
      final onlyCancelled = [
        {
          '_id': 'reg_canc',
          'status': 'cancelled',
          'student': {'name': 'Apenas Cancelado'},
        }
      ];

      expect(
        () => EventRegistrationsExport.buildPdfBytes(
          registrations: onlyCancelled,
          eventTitle: 'Open Itapipoca',
        ),
        throwsA(isA<Exception>()),
      );
    });
  });
}
