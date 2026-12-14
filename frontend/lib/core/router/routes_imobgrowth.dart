import 'package:go_router/go_router.dart';

import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_leads_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_plan_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_profile_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_properties_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_property_editor_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_site_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_support_screen.dart';

/// App ImobGrowth (corretor). Também acessível pelo Triforce em modo admin.
List<RouteBase> buildImobgrowthRoutes() => [
      GoRoute(path: '/imobgrowth', redirect: (context, state) => '/imobgrowth/imoveis'),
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
            path: '/imobgrowth/plano',
            name: 'imobgrowth_plano',
            builder: (context, state) => const ImobPlanScreen(),
          ),
          GoRoute(
            path: '/imobgrowth/perfil',
            name: 'imobgrowth_perfil',
            builder: (context, state) => const ImobProfileScreen(),
          ),
        ],
      ),
    ];
