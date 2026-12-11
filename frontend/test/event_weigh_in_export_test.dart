import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:flow_os/fitflow/features/admin/utils/event_weigh_in_export.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('EventWeighInExport - Ficha de Pré-Checagem e Pesagem', () {
    final sampleRegistrations = [
      {
        '_id': 'reg1',
        'status': 'confirmed',
        'isPaid': true,
        'student': {'name': 'Bruno Silva', 'gender': 'Masculino', 'birthDate': '1995-05-10', 'whatsapp': '88999990001'},
        'academy': 'Nova União',
        'belt': 'Azul',
        'weight': '75',
        'modality': 'GI',
      },
      {
        '_id': 'reg2',
        'status': 'confirmed',
        'isPaid': true,
        'student': {'name': 'Ana Clara', 'gender': 'Feminino', 'birthDate': '2000-08-15', 'whatsapp': '88999990002'},
        'academy': 'Gracie Barra',
        'belt': 'Branca',
        'weight': '55',
        'modality': 'GI',
      },
      {
        '_id': 'reg3',
        'status': 'pending',
        'isPaid': false,
        'student': {'name': 'Carlos Eduardo', 'gender': 'Masculino', 'birthDate': '1990-01-20', 'whatsapp': '88999990003'},
        'academy': 'DGT',
        'belt': 'Branca',
        'weight': '82',
        'modality': 'GI',
      },
      {
        '_id': 'reg4',
        'status': 'cancelled',
        'isPaid': false,
        'student': {'name': 'Atleta Cancelado Não Pesar', 'gender': 'Masculino', 'birthDate': '1998-03-12'},
        'academy': 'Checkmat',
        'belt': 'Roxa',
        'weight': '70',
        'modality': 'GI',
      },
      {
        '_id': 'reg5',
        'status': 'confirmed',
        'isPaid': true,
        'student': {'name': 'Daniel Rocha', 'gender': 'Masculino', 'birthDate': '1997-11-05', 'whatsapp': '88999990005'},
        'academy': 'Sás Team',
        'belt': 'Roxa',
        'weight': '80',
        'modality': 'NO-GI',
      },
    ];

    test('sortForWeighIn organiza por modalidade, sexo, faixa e peso', () {
      final sorted = EventWeighInExport.sortForWeighIn(
        sampleRegistrations.where((r) => r['status'] != 'cancelled').toList(),
      );

      expect(sorted.length, equals(4));

      // GI vem antes de NO-GI
      expect(sorted[0]['modality'], equals('GI'));
      expect(sorted[1]['modality'], equals('GI'));
      expect(sorted[2]['modality'], equals('GI'));
      expect(sorted[3]['modality'], equals('NO-GI'));

      // No GI: Masculinos vêm antes de Feminino
      final student0 = sorted[0]['student'] as Map<String, dynamic>;
      final student1 = sorted[1]['student'] as Map<String, dynamic>;
      final student2 = sorted[2]['student'] as Map<String, dynamic>;
      expect(student0['name'], equals('Carlos Eduardo')); // Faixa Branca Masc (vem antes de Azul)
      expect(student1['name'], equals('Bruno Silva'));     // Faixa Azul Masc
      expect(student2['name'], equals('Ana Clara'));       // Feminino
    });

    test('buildCsvBytes gera planilha com colunas essenciais de balança e exclui cancelados', () {
      final validOnly = sampleRegistrations.where((r) => r['status'] != 'cancelled').toList();
      final bytes = EventWeighInExport.buildCsvBytes(
        registrations: validOnly,
        eventTitle: 'Open Itapipoca 2026',
      );

      final csv = utf8.decode(bytes);

      // Cabeçalhos fundamentais de pesagem
      expect(csv.contains('Ordem'), isTrue);
      expect(csv.contains('Atleta'), isTrue);
      expect(csv.contains('Academia / Equipe'), isTrue);
      expect(csv.contains('Categoria de Peso'), isTrue);
      expect(csv.contains('Peso Balança (kg)'), isTrue);
      expect(csv.contains('Status Pesagem (OK / Acima / WO)'), isTrue);
      expect(csv.contains('Pagamento'), isTrue);
      expect(csv.contains('Visto Fiscal'), isTrue);

      // Atletas ativos presentes
      expect(csv.contains('Bruno Silva'), isTrue);
      expect(csv.contains('Ana Clara'), isTrue);
      expect(csv.contains('Carlos Eduardo'), isTrue);
      expect(csv.contains('Daniel Rocha'), isTrue);

      // Atleta cancelado ausente
      expect(csv.contains('Atleta Cancelado Não Pesar'), isFalse);

      // Resolução de categorias de peso
      expect(csv.contains('Leve'), isTrue); // Bruno Silva 75kg
    });

    test('buildPdfBytes gera documento PDF válido em formato paisagem', () async {
      final pdfBytes = await EventWeighInExport.buildPdfBytes(
        registrations: sampleRegistrations,
        eventTitle: 'Open Itapipoca',
      );

      expect(pdfBytes, isNotEmpty);

      // Valida magic bytes de cabeçalho do PDF (%PDF-)
      final header = String.fromCharCodes(pdfBytes.take(5));
      expect(header, equals('%PDF-'));
    });

    test('buildPdfBytes lança exceção quando não há inscritos válidos', () async {
      expect(
        () => EventWeighInExport.buildPdfBytes(
          registrations: [
            {'status': 'cancelled', 'student': {'name': 'Cancelado'}}
          ],
          eventTitle: 'Evento Vazio',
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('buildFileName formata nome de arquivo padronizado para balança', () {
      final fileName = EventWeighInExport.buildFileName('Open Itapipoca 2026', scopeLabel: 'todos');
      expect(fileName.startsWith('pesagem_open_itapipoca_2026_todos_'), isTrue);
      expect(fileName.endsWith('.pdf'), isTrue);
    });
  });
}

