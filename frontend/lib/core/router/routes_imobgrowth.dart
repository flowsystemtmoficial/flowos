import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'package:flow_os/features/imobgrowth/data/imob_shared_contact.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_agreement_detail_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_agreement_form_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_agreements_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_terms_screen.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_clients_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_menu_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_network_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_transfer_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_content_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_dashboard_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_charges_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_collections_screens.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_finance_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_overview_screens.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_reconciliation_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_reports_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_contract_detail_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_contract_form_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_contracts_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_payouts_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_home_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_lead_detail_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_leads_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_new_lead_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_notifications_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_plan_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_profile_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_properties_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_property_editor_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_settings_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_site_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_support_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_team_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_today_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_whatsapp_screen.dart';

/// App ImobGrowth (corretor). Também acessível pelo Triforce em modo admin.
List<RouteBase> buildImobgrowthRoutes() => [
      GoRoute(path: '/imobgrowth', redirect: (context, state) => '/imobgrowth/inicio'),
      // Editor em tela cheia, fora do shell: tem Scaffold e barra "Publicar" próprios
      // (aninhado no shell, o Scaffold interno ficava sem altura e a tela aparecia vazia).
      // Estática antes do parâmetro.
      GoRoute(
        path: '/imobgrowth/imoveis/novo',
        name: 'imobgrowth_imovel_novo',
        builder: (context, state) => const ImobPropertyEditorScreen(),
      ),
      GoRoute(
        path: '/imobgrowth/imoveis/:id',
        name: 'imobgrowth_imovel_editar',
        builder: (context, state) => ImobPropertyEditorScreen(
          propertyId: state.pathParameters['id'],
          initial: state.extra is ImobProperty ? state.extra as ImobProperty : null,
        ),
      ),
      ShellRoute(
        builder: (context, state, child) => ImobShell(location: state.uri.path, child: child),
        routes: [
          GoRoute(
            path: '/imobgrowth/inicio',
            name: 'imobgrowth_inicio',
            builder: (context, state) => const ImobHomeScreen(),
          ),
          GoRoute(
            path: '/imobgrowth/imoveis',
            name: 'imobgrowth_imoveis',
            builder: (context, state) => const ImobPropertiesScreen(),
          ),
          GoRoute(
            path: '/imobgrowth/leads',
            name: 'imobgrowth_leads',
            builder: (context, state) => const ImobLeadsScreen(),
          ),
          // Estática antes do parâmetro.
          GoRoute(
            path: '/imobgrowth/leads/novo',
            name: 'imobgrowth_lead_novo',
            builder: (context, state) {
              final shared = state.extra is ImobSharedContact ? state.extra as ImobSharedContact : null;
              // A chave recria o formulário quando chega outro contato com a tela já aberta.
              return ImobNewLeadScreen(key: ObjectKey(shared), shared: shared);
            },
          ),
          GoRoute(
            path: '/imobgrowth/leads/:id',
            name: 'imobgrowth_lead',
            builder: (context, state) => ImobLeadDetailScreen(leadId: state.pathParameters['id']!),
          ),
          GoRoute(
            path: '/imobgrowth/notificacoes',
            name: 'imobgrowth_notificacoes',
            builder: (context, state) => const ImobNotificationsScreen(),
          ),
          GoRoute(
            path: '/imobgrowth/menu',
            name: 'imobgrowth_menu',
            builder: (context, state) => const ImobMenuScreen(),
          ),
          GoRoute(
            path: '/imobgrowth/clientes',
            name: 'imobgrowth_clientes',
            builder: (context, state) => const ImobClientsScreen(),
          ),
          GoRoute(
            path: '/imobgrowth/transferir',
            name: 'imobgrowth_transferir',
            builder: (context, state) => const ImobTransferScreen(),
          ),
          GoRoute(
            path: '/imobgrowth/comunidade',
            name: 'imobgrowth_comunidade',
            builder: (context, state) => const ImobNetworkScreen(),
          ),
          GoRoute(
            path: '/imobgrowth/agenda',
            name: 'imobgrowth_agenda',
            builder: (context, state) => const ImobTodayScreen(),
          ),
          GoRoute(
            path: '/imobgrowth/site',
            name: 'imobgrowth_site',
            builder: (context, state) => const ImobSiteScreen(),
          ),
          GoRoute(
            path: '/imobgrowth/suporte',
            name: 'imobgrowth_suporte',
            builder: (context, state) => const ImobSupportScreen(),
          ),
          GoRoute(
            path: '/imobgrowth/conteudo',
            name: 'imobgrowth_conteudo',
            builder: (context, state) => const ImobContentScreen(),
          ),
          GoRoute(
            path: '/imobgrowth/whatsapp',
            name: 'imobgrowth_whatsapp',
            builder: (context, state) => const ImobWhatsappScreen(),
          ),
          GoRoute(
            path: '/imobgrowth/indicadores',
            name: 'imobgrowth_indicadores',
            builder: (context, state) => const ImobDashboardScreen(),
          ),
          GoRoute(path: '/imobgrowth/gestao', redirect: (context, state) => '/imobgrowth/gestao/painel'),
          GoRoute(
            path: '/imobgrowth/gestao/painel',
            name: 'imobgrowth_erp_painel',
            builder: (context, state) => const ErpDashboardScreen(),
          ),
          GoRoute(
            path: '/imobgrowth/gestao/regua',
            name: 'imobgrowth_erp_regua',
            builder: (context, state) => const ErpCollectionsScreen(),
          ),
          GoRoute(
            path: '/imobgrowth/gestao/reajustes',
            name: 'imobgrowth_erp_reajustes',
            builder: (context, state) => const ErpAdjustmentsScreen(),
          ),
          GoRoute(
            path: '/imobgrowth/gestao/financeiro',
            name: 'imobgrowth_erp_financeiro',
            builder: (context, state) => const ErpFinanceScreen(),
          ),
          GoRoute(
            path: '/imobgrowth/gestao/dre',
            name: 'imobgrowth_erp_dre',
            builder: (context, state) => const ErpReportsScreen(),
          ),
          GoRoute(
            path: '/imobgrowth/gestao/conciliacao',
            name: 'imobgrowth_erp_conciliacao',
            builder: (context, state) => const ErpReconciliationScreen(),
          ),
          GoRoute(
            path: '/imobgrowth/gestao/fiscal',
            name: 'imobgrowth_erp_fiscal',
            builder: (context, state) => const ErpFiscalScreen(),
          ),
          GoRoute(
            path: '/imobgrowth/gestao/checklists',
            name: 'imobgrowth_erp_checklists',
            builder: (context, state) => const ErpChecklistsScreen(),
          ),
          GoRoute(
            path: '/imobgrowth/gestao/contratos',
            name: 'imobgrowth_contratos',
            builder: (context, state) => const ErpContractsScreen(),
          ),
          // Estática antes do parâmetro.
          GoRoute(
            path: '/imobgrowth/gestao/contratos/novo',
            name: 'imobgrowth_contrato_novo',
            builder: (context, state) => const ErpContractFormScreen(),
          ),
          GoRoute(
            path: '/imobgrowth/gestao/contratos/:id',
            name: 'imobgrowth_contrato',
            builder: (context, state) => ErpContractDetailScreen(contractId: state.pathParameters['id']!),
          ),
          GoRoute(
            path: '/imobgrowth/gestao/cobrancas',
            name: 'imobgrowth_cobrancas',
            builder: (context, state) => const ErpChargesScreen(),
          ),
          GoRoute(
            path: '/imobgrowth/gestao/repasses',
            name: 'imobgrowth_repasses',
            builder: (context, state) => const ErpPayoutsScreen(),
          ),
          GoRoute(
            path: '/imobgrowth/equipe',
            name: 'imobgrowth_equipe',
            builder: (context, state) => const ImobTeamScreen(),
          ),
          GoRoute(
            path: '/imobgrowth/termo',
            name: 'imobgrowth_termo',
            builder: (context, state) => const ImobTermsScreen(),
          ),
          GoRoute(
            path: '/imobgrowth/contratos-digitais',
            name: 'imobgrowth_contratos_digitais',
            builder: (context, state) => const ImobAgreementsScreen(),
          ),
          // Estáticas antes do parâmetro.
          GoRoute(
            path: '/imobgrowth/contratos-digitais/novo',
            name: 'imobgrowth_contrato_digital_novo',
            builder: (context, state) {
              final q = state.uri.queryParameters;
              return ImobAgreementFormScreen(
                // Outra origem recria o formulário.
                key: ValueKey(state.uri.toString()),
                agreementId: q['id'],
                source: (kind: q['tipo'] ?? 'custom', rentContractId: q['aluguel'], propertyId: q['imovel'], proposalId: q['proposta']),
              );
            },
          ),
          GoRoute(
            path: '/imobgrowth/contratos-digitais/modelos',
            name: 'imobgrowth_contrato_modelos',
            builder: (context, state) => const ImobAgreementTemplatesScreen(),
          ),
          GoRoute(
            path: '/imobgrowth/contratos-digitais/:id',
            name: 'imobgrowth_contrato_digital',
            builder: (context, state) => ImobAgreementDetailScreen(agreementId: state.pathParameters['id']!),
          ),
          GoRoute(
            path: '/imobgrowth/plano',
            name: 'imobgrowth_plano',
            builder: (context, state) => const ImobPlanScreen(),
          ),
          GoRoute(
            path: '/imobgrowth/configuracoes',
            name: 'imobgrowth_configuracoes',
            builder: (context, state) => const ImobSettingsScreen(),
          ),
          GoRoute(
            path: '/imobgrowth/perfil',
            name: 'imobgrowth_perfil',
            builder: (context, state) => const ImobProfileScreen(),
          ),
        ],
      ),
    ];
