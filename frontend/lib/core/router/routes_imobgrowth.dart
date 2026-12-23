import 'package:go_router/go_router.dart';

import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_clients_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_menu_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_network_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_transfer_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_content_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_dashboard_screen.dart';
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
      GoRoute(path: '/imobgrowth', redirect: (context, state) => '/imobgrowth/indicadores'),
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
            builder: (context, state) => const ImobNewLeadScreen(),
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
          GoRoute(
            path: '/imobgrowth/equipe',
            name: 'imobgrowth_equipe',
            builder: (context, state) => const ImobTeamScreen(),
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
