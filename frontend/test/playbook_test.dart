import 'package:flutter_test/flutter_test.dart';
import 'package:flow_os/features/alinhamento/data/playbook_data.dart';
import 'package:flow_os/features/alinhamento/data/business_market.dart';

void main() {
  group('PlaybookData Tests', () {
    test('Carrega dados do JSON do GrowthAI Playbook corretamente', () {
      final jsonSample = {
        "app": "growthai-playbook",
        "version": 1,
        "salvoEm": "2026-10-26T13:58:51.981Z",
        "respostas": {
          "m01": "Clínicas Odontológicas",
          "n_nicho": "Clínicas Odontológicas",
          "md_0_1": "25 a 40 consultórios/clínicas",
          "md_1_1": "+6% a +9% a.a.",
          "sc_0": "5",
          "sc_1": "3",
          "sc_2": "5",
          "sc_3": "5",
          "sc_4": "5",
          "sc_5": "5",
          "sc_6": "4",
          "sc_7": "5",
          "sc_8": "5",
          "sc_9": "5",
          "nm_final": "OdontoFlow OS™",
          "k_setup": "3000",
          "k_mrr": "1200",
          "k_novos": "2",
          "k_rec": "15",
          "ot_0": true,
          "ot_1": true,
        }
      };

      final playbook = PlaybookData.fromJson(jsonSample);

      expect(playbook.nomeNicho, equals('Clínicas Odontológicas'));
      expect(playbook.mdNumEmpresas, equals('25 a 40 consultórios/clínicas'));
      expect(playbook.totalNicheScore, equals(47));
      expect(playbook.nomeMecanismoFinal, equals('OdontoFlow OS™'));
      expect(playbook.numNovos, equals(2));
      expect(playbook.numRecorrentes, equals(15));
      expect(playbook.totalSetupCenario, equals(6000.0));
      expect(playbook.totalMrrCenario, equals(18000.0));
      expect(playbook.totalReceitaCenario, equals(24000.0));
      expect(playbook.pctMeta100k, equals(24.0));
      expect(playbook.isChecklistChecked(0), isTrue);
      expect(playbook.isChecklistChecked(1), isTrue);
    });

    test('Converte de volta para JSON mantendo formato padrão', () {
      final data = PlaybookData(respostas: {
        'n_nicho': 'Clínicas Odontológicas',
        'k_setup': '3000',
      });

      final jsonMap = data.toJson();
      expect(jsonMap['app'], equals('growthai-playbook'));
      expect(jsonMap['respostas']['n_nicho'], equals('Clínicas Odontológicas'));
    });

    test('PlaybookData.fromSystem compila dados de MarketNiche corretamente', () {
      final niche = MarketNiche(
        id: 'niche_1',
        name: 'Clínicas Odontológicas',
        description: 'Clínicas particulares em expansão',
        whyMarket: 'Dor cara e comprovada',
        whyNow: 'Demanda de WhatsApp não atendida',
        score: const MarketNicheScore(
          mercadoGrande: 5,
          mercadoCrescendo: 4,
          capacidadeFinanceira: 5,
          dorFrequente: 5,
          dorRelevante: 5,
          facilEncontrar: 5,
          facilReunioes: 4,
          valorMensuravel: 5,
          iaFechaGap: 5,
          potencialRecorrencia: 5,
        ),
      );

      final playbook = PlaybookData.fromSystem(niche: niche);

      expect(playbook.nomeNicho, equals('Clínicas Odontológicas'));
      expect(playbook.icpDetalhado, equals('Clínicas particulares em expansão'));
      expect(playbook.totalNicheScore, equals(48));
      expect(playbook.porQueEsteMercado, equals('Dor cara e comprovada'));
      expect(playbook.porQueAgora, equals('Demanda de WhatsApp não atendida'));
    });
  });
}
