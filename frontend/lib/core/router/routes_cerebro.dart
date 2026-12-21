import 'package:go_router/go_router.dart';
import '../config/app_config.dart';
import '../../features/alinhamento/presentation/aln_page_widgets.dart'
    show AlnScaffold, AlnBottomNav;
import '../../features/alinhamento/presentation/assistente_bot.dart'
    show AssistenteRedirectScreen;
import '../../features/cerebro/presentation/biblioteca_screen.dart';
import '../../features/cerebro/presentation/cadernos_screen.dart';
import '../../features/cerebro/presentation/caderno_editor_screen.dart';
import '../../features/cerebro/presentation/livro_form_screen.dart';
import '../../features/cerebro/presentation/livro_detail_screen.dart';
import '../../features/cerebro/presentation/comunidades_screen.dart';
import '../../features/cerebro/presentation/cursos_screen.dart';
import '../../features/cerebro/presentation/pesquisas_screen.dart';
import '../../features/cerebro/presentation/topicos_screen.dart';
import '../../features/cerebro/presentation/fontes_screen.dart';
import '../../features/cerebro/presentation/frases_screen.dart';
import '../../features/cerebro/presentation/insights_screen.dart';
import '../../features/cerebro/presentation/sementes_screen.dart';
import '../../features/cerebro/presentation/aprendizado_screen.dart';
import '../../features/cerebro/presentation/hierarquia_screen.dart';
import '../../features/cerebro/presentation/camadas_screen.dart';
import '../../features/cerebro/presentation/pclr_screen.dart';
import '../../features/cerebro/presentation/emails_screen.dart';
import '../../features/cerebro/presentation/links_screen.dart';
import '../../features/cerebro/presentation/zona_maestria_screen.dart';

List<RouteBase> buildCerebroRoutes(AppConfig config) => [
  // === ROTAS: SEGUNDO CÉREBRO APP ===
  // Estáticas antes de /:id para "novo" não virar parâmetro.
  ShellRoute(
    builder: (context, state, child) => config.flavor == Flavor.alinhamento
        ? AlnScaffold(
            navIndex: AlnBottomNav.cerebro,
            mostrarAssistente: true,
            body: child,
          )
        : child,
    routes: [
      GoRoute(
        path: '/cerebro/zona',
        name: 'cerebro_zona',
        builder: (context, state) => const ZonaMaestriaScreen(),
      ),
      GoRoute(
        path: '/cerebro/pclr',
        name: 'cerebro_pclr',
        builder: (context, state) => const PclrScreen(),
      ),
      GoRoute(
        path: '/cerebro/metas',
        name: 'cerebro_metas',
        builder: (context, state) => const MetasAnuaisScreen(),
      ),
      GoRoute(
        path: '/cerebro/camadas',
        name: 'cerebro_camadas',
        builder: (context, state) => const CamadasScreen(),
      ),
      GoRoute(
        path: '/cerebro/estudos',
        name: 'cerebro_estudos',
        builder: (context, state) => const EstudosScreen(),
      ),
      GoRoute(
        path: '/cerebro/estudos/novo',
        name: 'cerebro_estudo_novo',
        builder: (context, state) => EstudoFormScreen(
          topicosIniciais: (state.uri.queryParameters['topicos'] ?? '')
              .split('|')
              .where((t) => t.isNotEmpty)
              .toList(),
        ),
      ),
      GoRoute(
        path: '/cerebro/estudos/:id',
        name: 'cerebro_estudo',
        builder: (context, state) =>
            EstudoFormScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/cerebro/ideias',
        name: 'cerebro_ideias',
        builder: (context, state) =>
            IdeiasScreen(aba: state.uri.queryParameters['aba']),
      ),
      GoRoute(
        path: '/cerebro/ideias/nova',
        name: 'cerebro_ideia_nova',
        builder: (context, state) => IdeiaFormScreen(
          topico: state.uri.queryParameters['topico'],
          estudoId: state.uri.queryParameters['estudo'],
          conceitoId: state.uri.queryParameters['conceito'],
        ),
      ),
      GoRoute(
        path: '/cerebro/ideias/:id',
        name: 'cerebro_ideia',
        builder: (context, state) =>
            IdeiaFormScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/cerebro/cadernos',
        name: 'cerebro_cadernos',
        builder: (context, state) => const CadernosScreen(),
      ),
      GoRoute(
        path: '/cerebro/cadernos/:id',
        name: 'cerebro_caderno',
        builder: (context, state) =>
            CadernoEditorScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/cerebro/hierarquia',
        name: 'cerebro_hierarquia',
        builder: (context, state) => const HierarquiaScreen(),
      ),
      GoRoute(
        path: '/cerebro/conceitos',
        name: 'cerebro_conceitos',
        builder: (context, state) => const ConceitosScreen(),
      ),
      GoRoute(
        path: '/cerebro/conceitos/novo',
        name: 'cerebro_conceito_novo',
        builder: (context, state) =>
            ConceitoFormScreen(topico: state.uri.queryParameters['topico']),
      ),
      GoRoute(
        path: '/cerebro/conceitos/:id',
        name: 'cerebro_conceito',
        builder: (context, state) =>
            ConceitoFormScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/cerebro/aprendizado',
        name: 'cerebro_aprendizado',
        builder: (context, state) => const AprendizadoScreen(),
      ),
      GoRoute(
        path: '/cerebro/nivel',
        name: 'cerebro_nivel',
        builder: (context, state) => NivelAlvoScreen(
          tipo: state.uri.queryParameters['tipo'] ?? 'topico',
          id: state.uri.queryParameters['id'] ?? '',
          nome: state.uri.queryParameters['nome'],
        ),
      ),
      GoRoute(
        path: '/cerebro/revisar',
        name: 'cerebro_revisar',
        builder: (context, state) => const RevisaoEspacadaScreen(),
      ),
      GoRoute(
        path: '/cerebro/mais',
        name: 'cerebro_mais',
        builder: (context, state) => const CerMaisScreen(),
      ),
      GoRoute(
        path: '/cerebro/frases',
        name: 'cerebro_frases',
        builder: (context, state) => const FrasesScreen(),
      ),
      GoRoute(
        path: '/cerebro/frases/nova',
        name: 'cerebro_frase_nova',
        builder: (context, state) => const FraseFormScreen(),
      ),
      GoRoute(
        path: '/cerebro/frases/:id',
        name: 'cerebro_frase',
        builder: (context, state) =>
            FraseFormScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/cerebro/insights',
        name: 'cerebro_insights',
        builder: (context, state) => const CerInsightsScreen(),
      ),
      GoRoute(
        path: '/cerebro/insights/novo',
        name: 'cerebro_insight_novo',
        builder: (context, state) => const InsightFormScreen(),
      ),
      GoRoute(
        path: '/cerebro/insights/:id',
        name: 'cerebro_insight',
        builder: (context, state) =>
            InsightFormScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/cerebro/sementes',
        name: 'cerebro_sementes',
        builder: (context, state) => const SementesScreen(),
      ),
      GoRoute(
        path: '/cerebro/sementes/:id',
        name: 'cerebro_semente',
        builder: (context, state) =>
            SementeScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/cerebro/pesquisas',
        name: 'cerebro_pesquisas',
        builder: (context, state) => const PesquisasScreen(),
      ),
      GoRoute(
        path: '/cerebro/pesquisas/nova',
        name: 'cerebro_pesquisa_nova',
        redirect: (context, state) => '/cerebro/pesquisas',
      ),
      GoRoute(
        path: '/cerebro/pesquisas/:id',
        name: 'cerebro_pesquisa',
        builder: (context, state) =>
            PesquisaFormScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/cerebro/topicos',
        name: 'cerebro_topicos',
        builder: (context, state) => const TopicosScreen(),
      ),
      // Tópico por ?id= (cadastrado) ou ?nome= (em uso); sem parâmetros = novo tópico.
      GoRoute(
        path: '/cerebro/topico',
        name: 'cerebro_topico',
        builder: (context, state) => TopicoScreen(
          id: state.uri.queryParameters['id'],
          nome: state.uri.queryParameters['nome'],
        ),
      ),
      GoRoute(
        path: '/cerebro/fontes',
        name: 'cerebro_fontes',
        builder: (context, state) => const FontesScreen(),
      ),
      GoRoute(
        path: '/cerebro/fontes/nova',
        name: 'cerebro_fonte_nova',
        builder: (context, state) => const FonteFormScreen(),
      ),
      GoRoute(
        path: '/cerebro/fontes/:id',
        name: 'cerebro_fonte',
        builder: (context, state) =>
            FonteFormScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/cerebro/emails',
        name: 'cerebro_emails',
        builder: (context, state) => const EmailsScreen(),
      ),
      GoRoute(
        path: '/cerebro/links',
        name: 'cerebro_links',
        builder: (context, state) => const LinksScreen(),
      ),
      GoRoute(
        path: '/cerebro/cursos',
        name: 'cerebro_cursos',
        builder: (context, state) => const CursosScreen(),
      ),
      GoRoute(
        path: '/cerebro/cursos/novo',
        name: 'cerebro_curso_novo',
        builder: (context, state) => CursoFormScreen(
          id: 'novo',
          comunidadeId: state.uri.queryParameters['comunidade'],
        ),
      ),
      GoRoute(
        path: '/cerebro/comunidades',
        name: 'cerebro_comunidades',
        builder: (context, state) => const ComunidadesScreen(),
      ),
      GoRoute(
        path: '/cerebro/comunidades/novo/editar',
        name: 'cerebro_comunidade_nova',
        builder: (context, state) => const ComunidadeFormScreen(id: 'novo'),
      ),
      GoRoute(
        path: '/cerebro/comunidades/:id/editar',
        name: 'cerebro_comunidade_editar',
        builder: (context, state) =>
            ComunidadeFormScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/cerebro/comunidades/:id',
        name: 'cerebro_comunidade',
        builder: (context, state) =>
            ComunidadeDetailScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/cerebro/cursos/:id/editar',
        name: 'cerebro_curso_editar',
        builder: (context, state) =>
            CursoFormScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/cerebro/cursos/:id',
        name: 'cerebro_curso',
        builder: (context, state) =>
            CursoDetailScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/cerebro/biblioteca',
        name: 'cerebro_biblioteca',
        builder: (context, state) => const BibliotecaScreen(),
      ),
      GoRoute(
        path: '/cerebro/biblioteca/novo',
        name: 'cerebro_livro_novo',
        // Livros são adicionados exclusivamente pelo 🤖 Tri.
        builder: (context, state) =>
            const AssistenteRedirectScreen(fluxo: 'livro'),
      ),
      GoRoute(
        path: '/cerebro/biblioteca/:id/editar',
        name: 'cerebro_livro_editar',
        builder: (context, state) =>
            LivroFormScreen(livroId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/cerebro/biblioteca/:id',
        name: 'cerebro_livro_detalhe',
        builder: (context, state) =>
            LivroDetailScreen(livroId: state.pathParameters['id']!),
      ),
    ],
  ),
];
