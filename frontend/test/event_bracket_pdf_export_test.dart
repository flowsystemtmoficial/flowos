import 'package:flutter_test/flutter_test.dart';
import 'package:flow_os/fitflow/features/admin/utils/event_bracket_pdf_export.dart';

void main() {
  group('EventBracketPdfExport Tests', () {
    test('cleanDivisionLabel formats and removes duplicate tokens cleanly', () {
      final divisionWithDups = {
        'divisionKey': 'ABSOLUTO|MASCULINO|AZUL|ABSOLUTO|ABSOLUTO',
        'divisionLabel': 'ABSOLUTO · MASCULINO · AZUL · ABSOLUTO · ABSOLUTO',
      };

      final cleaned = EventBracketPdfExport.cleanDivisionLabel(divisionWithDups);
      expect(cleaned.contains('ABSOLUTO • MASCULINO • FAIXA AZUL'), isTrue);
      // Não deve ter ABSOLUTO seguido de ABSOLUTO
      expect(cleaned.contains('ABSOLUTO • ABSOLUTO'), isFalse);
    });

    test('cleanDivisionLabel handles regular division properly', () {
      final regularDivision = {
        'divisionKey': 'GI|MASCULINO|AZUL|MEIO-PESADO|ADULTO',
        'divisionLabel': 'GI · Masculino · Azul · Meio-Pesado · Adulto',
      };

      final cleaned = EventBracketPdfExport.cleanDivisionLabel(regularDivision);
      expect(cleaned, equals('GI • MASCULINO • FAIXA AZUL • MEIO-PESADO • ADULTO'));
    });

    test('buildBracketsPdf generates valid PDF bytes for 2 athletes (direct final)', () async {
      final divisions = [
        {
          'divisionKey': 'ABSOLUTO|MASCULINO|AZUL|ABSOLUTO|ABSOLUTO',
          'divisionLabel': 'ABSOLUTO • MASCULINO • AZUL',
          'athletes': [
            {'id': 'a1', 'name': 'Levy Oliveira', 'academy': 'Top Team'},
            {'id': 'a2', 'name': 'Carlos Eduardo', 'academy': 'DGT'},
          ],
        }
      ];

      final bracketsData = {
        'ABSOLUTO|MASCULINO|AZUL|ABSOLUTO|ABSOLUTO': {
          'bracket': {
            'rounds': [
              {
                'roundIndex': 0,
                'matches': [
                  {
                    'id': 'm1',
                    'competitorA': {'id': 'a1', 'name': 'Levy Oliveira', 'academy': 'Top Team'},
                    'competitorB': {'id': 'a2', 'name': 'Carlos Eduardo', 'academy': 'DGT'},
                    'winnerId': 'a1',
                  }
                ],
              }
            ],
          }
        }
      };

      final bytes = await EventBracketPdfExport.buildBracketsPdf(
        divisions: divisions,
        bracketsData: bracketsData,
        eventTitle: 'Open Itapipoca',
      );

      expect(bytes, isNotEmpty);
      expect(bytes.length, greaterThan(1000));
    });

    test('buildBracketsPdf generates valid PDF bytes for multiple rounds (4 athletes)', () async {
      final divisions = [
        {
          'divisionKey': 'GI|MASCULINO|AZUL|PESADO|ADULTO',
          'divisionLabel': 'GI · Masculino · Azul · Pesado · Adulto',
          'athletes': [
            {'id': 'a1', 'name': 'Atleta 1', 'academy': 'Team A'},
            {'id': 'a2', 'name': 'Atleta 2', 'academy': 'Team B'},
            {'id': 'a3', 'name': 'Atleta 3', 'academy': 'Team C'},
            {'id': 'a4', 'name': 'Atleta 4', 'academy': 'Team D'},
          ],
        }
      ];

      final bracketsData = {
        'GI|MASCULINO|AZUL|PESADO|ADULTO': {
          'bracket': {
            'rounds': [
              {
                'roundIndex': 0,
                'matches': [
                  {
                    'id': 'm1',
                    'competitorA': {'id': 'a1', 'name': 'Atleta 1', 'academy': 'Team A'},
                    'competitorB': {'id': 'a2', 'name': 'Atleta 2', 'academy': 'Team B'},
                    'winnerId': 'a1',
                  },
                  {
                    'id': 'm2',
                    'competitorA': {'id': 'a3', 'name': 'Atleta 3', 'academy': 'Team C'},
                    'competitorB': {'id': 'a4', 'name': 'Atleta 4', 'academy': 'Team D'},
                    'winnerId': null,
                  },
                ],
              },
              {
                'roundIndex': 1,
                'matches': [
                  {
                    'id': 'm3',
                    'competitorA': {'id': 'a1', 'name': 'Atleta 1', 'academy': 'Team A'},
                    'competitorB': null,
                    'winnerId': null,
                  }
                ],
              }
            ],
          }
        }
      };

      final bytes = await EventBracketPdfExport.buildBracketsPdf(
        divisions: divisions,
        bracketsData: bracketsData,
        eventTitle: 'Open Itapipoca',
      );

      expect(bytes, isNotEmpty);
      expect(bytes.length, greaterThan(1000));
    });

    test('buildBracketsPdf handles athletes with and without photoUrl seamlessly', () async {
      final divisions = [
        {
          'divisionKey': 'GI|MASCULINO|AZUL|LEVE|ADULTO',
          'divisionLabel': 'GI · Masculino · Azul · Leve · Adulto',
          'athletes': [
            {'id': 'a1', 'registrationId': 'a1', 'name': 'Alfonso Pinto', 'academy': 'DGT', 'photoUrl': 'https://example.com/photo1.jpg'},
            {'id': 'a2', 'registrationId': 'a2', 'name': 'Carlos Eduardo', 'academy': 'Top Team', 'photoUrl': null},
          ],
        }
      ];

      final bracketsData = {
        'GI|MASCULINO|AZUL|LEVE|ADULTO': {
          'bracket': {
            'rounds': [
              {
                'roundIndex': 0,
                'matches': [
                  {
                    'id': 'm1',
                    'competitorA': {'id': 'a1', 'name': 'Alfonso Pinto', 'academy': 'DGT', 'photoUrl': 'https://example.com/photo1.jpg'},
                    'competitorB': {'id': 'a2', 'name': 'Carlos Eduardo', 'academy': 'Top Team'},
                    'winnerId': 'a1',
                  }
                ],
              }
            ],
          }
        }
      };

      final bytes = await EventBracketPdfExport.buildBracketsPdf(
        divisions: divisions,
        bracketsData: bracketsData,
        eventTitle: 'Open Itapipoca',
      );

      expect(bytes, isNotEmpty);
      expect(bytes.length, greaterThan(1000));
    });

    test('buildBracketsPdf throws exception when divisions list is empty', () async {
      expect(
        () => EventBracketPdfExport.buildBracketsPdf(
          divisions: [],
          bracketsData: {},
          eventTitle: 'Open Itapipoca',
        ),
        throwsA(isA<Exception>()),
      );
    });
  });
}

