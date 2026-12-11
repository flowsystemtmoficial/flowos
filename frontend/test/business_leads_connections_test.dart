import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flow_os/features/alinhamento/data/business.dart';
import 'package:flow_os/features/alinhamento/presentation/business_lead_card.dart';
import 'package:flow_os/features/alinhamento/presentation/lead_editor_dialog.dart';

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  final mockBusinessData = BusinessData(
    [
      BizInfra.fromJson({
        'id': 'infra_1',
        'name': 'Atendimento 24h IA',
        'status': 'ativa',
      }),
    ],
    const [],
    const [],
    const [],
    const [],
    [
      BizOffer.fromJson({
        'id': 'off_1',
        'name': 'Plano Flow Saúde',
        'plans': [
          {'name': 'Pro', 'price': 990},
        ],
      }),
    ],
    const [],
    const [],
    const [],
    const [],
    const {},
  );

  testWidgets('BusinessLeadCard exibe badges de conexões e próximo passo', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final lead = {
      'id': 'lead_123',
      'name': 'Clínica Odonto Prime',
      'status': 'diagnostico',
      'market_name': 'Saúde & Estética',
      'contact_name': 'Dra. Camila',
      'contact_phone': '(11) 99999-8888',
      'niche': 'Ortodontia Digital',
      'infrastructure_name': 'Atendimento 24h IA',
      'offer_name': 'Plano Flow Saúde',
      'indicated_plan': 'Pro',
      'next_step': 'Apresentar diagnóstico e ROI para os sócios',
      'next_step_date': '2026-11-20',
      'monthly_contacts': 100,
      'conversion_rate': 10.0,
      'average_ticket': 250.0,
      'diagnosis': {},
      'simulation': {},
    };

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          businessProvider.overrideWith((ref) => mockBusinessData),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: BusinessLeadCard(
              lead: lead,
              onRefresh: () {},
            ),
          ),
        ),
      ),
    );

    // Badges de Conexões Estratégicas
    expect(find.text('Nicho: Ortodontia Digital'), findsOneWidget);
    expect(find.text('Infra: Atendimento 24h IA'), findsOneWidget);
    expect(find.text('Plano Flow Saúde (Pro)'), findsOneWidget);

    // Bloco de Próximo Passo + Data
    expect(find.text('PRÓXIMO PASSO'), findsOneWidget);
    expect(find.text('Apresentar diagnóstico e ROI para os sócios'), findsOneWidget);
    expect(find.textContaining('20/11/2026'), findsOneWidget);
  });

  testWidgets('LeadEditorDialog renderiza campos de conexões e próximo passo', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final lead = {
      'id': 'lead_456',
      'name': 'Academia Iron Power',
      'niche': 'Crossfit & Funcional',
      'indicated_plan': 'Elite',
      'next_step': 'Agendar call de demonstração',
      'next_step_date': '2026-11-15',
    };

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          businessProvider.overrideWith((ref) => mockBusinessData),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: LeadEditorDialog(
              lead: lead,
              markets: const [
                {
                  'id': 'mkt_1',
                  'name': 'Fitness & Saúde',
                  'details': {
                    'niches': 'Crossfit, Musculação',
                  },
                }
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.text('CONEXÕES ESTRATÉGICAS DO LEAD'), findsOneWidget);
    expect(find.text('PRÓXIMO PASSO & DATA'), findsOneWidget);
    expect(find.text('Academia Iron Power'), findsOneWidget);
    expect(find.text('Crossfit & Funcional'), findsOneWidget);
    expect(find.text('Agendar call de demonstração'), findsOneWidget);
    expect(find.text('15/11/2026'), findsOneWidget);
  });
}
