import 'package:flutter/material.dart';
import 'fitflow_navigator_key.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../auth/auth_provider.dart';
import '../auth/admin_access.dart';
import '../services/error_reporter.dart';
import '../../../core/screens/screen_access.dart';
import '../../features/auth/register_page.dart';
import '../../features/auth/login_page.dart';
import '../../features/public/sponsores_telao_page.dart';
import '../../features/public/bjj_scoreboard_telao_page.dart';

// Admin Imports
import '../../features/admin/admin_shell.dart';
import '../../features/admin/dashboard_page.dart';
import '../../features/admin/fitflow_command_center_screen.dart';
import '../../features/admin/gestao_page.dart';
import '../../features/admin/operacao_page.dart';
import '../../features/admin/pipeline_page.dart';
import '../../features/admin/contatos_page.dart';
import '../../features/admin/agenda_operacao_page.dart';
import '../../features/admin/operacao_config_page.dart';
import '../../features/admin/ai_memory_page.dart';
import '../../features/admin/ai_mentor_page.dart';
import '../../features/admin/minha_evolucao_page.dart';
import '../../features/admin/atendimento_whatsapp_page.dart';
import '../../core/notifications/notifications_page.dart';
import '../../features/admin/admin_invoice_detail_page.dart';
import '../../features/admin/share_portal_page.dart';
import '../../features/admin/academy_page.dart';
import '../../features/admin/financeiro_page.dart';
import '../../features/admin/admin_profile_page.dart';
import '../../features/admin/admin_settings_page.dart';
import '../../features/admin/admin_preferences_page.dart';
import '../../features/admin/members_page.dart';
import '../../features/admin/members_list_page.dart';
import '../../features/admin/classes_page.dart';
import '../../features/admin/classes_list_page.dart';
import '../../features/admin/modalities_list_page.dart';
import '../../features/admin/admin_events_page.dart';
import '../../features/admin/marketing_tutorials_page.dart';
import '../../features/admin/marketing_site_page.dart';
import '../../features/admin/marketing_results_page.dart';
import '../../features/admin/marketing_site_preview_page.dart';
import '../../features/admin/marketing_site_config_page.dart';
import '../../features/admin/whatsapp_automation_page.dart';
import '../../features/admin/plans_page.dart';
import '../../features/admin/plans_list_page.dart';
import '../../features/admin/coupons_list_page.dart';
import '../../features/admin/marketing_sponsors_page.dart';
import '../../features/admin/sponsors_list_page.dart';
import '../../features/admin/sponsor_plans_list_page.dart';
import '../../features/admin/store_page.dart';
import '../../features/admin/store_orders_list_page.dart';
import '../../features/admin/store_products_list_page.dart';
import '../../features/admin/results_gallery_list_page.dart';
import '../../features/admin/results_testimonials_list_page.dart';
import '../../features/admin/store_product_form_page.dart';
import '../../features/admin/store_order_detail_page.dart';
import '../../features/admin/integrations_page.dart';
import '../../features/admin/mercado_pago_integration_page.dart';
import '../../features/admin/static_pix_integration_page.dart';
import '../../features/admin/vzaps_integration_page.dart';
import '../../features/admin/subscription_page.dart';
import '../../features/admin/admin_onboarding_page.dart';
import '../../features/student/about_app_page.dart';
import '../../features/admin/ct_admins_page.dart';
import '../../features/admin/settings_page.dart';
import '../../features/admin/change_password_page.dart';
import '../../features/admin/member_detail_page.dart';
import '../../features/admin/member_form_page.dart';
import '../../features/admin/class_form_page.dart';
import '../../features/admin/class_detail_page.dart';
import '../../features/admin/modality_detail_page.dart';
import '../../features/admin/modality_form_page.dart';
import '../../features/admin/class_attendance_page.dart';
import '../../features/admin/photo_attendance_page.dart';
import '../../features/admin/admin_event_form_page.dart';
import '../../features/admin/admin_event_detail_page.dart';
import '../../features/admin/admin_event_registration_edit_page.dart';
import '../../features/admin/plan_form_page.dart';
import '../../features/admin/coupon_form_page.dart';
import '../../features/admin/sponsor_detail_page.dart';
import '../../features/admin/sponsor_edit_page.dart';
import '../../features/admin/sponsor_plan_edit_page.dart';

// Student Imports
import '../../features/student/student_shell.dart';
import '../../features/student/student_dashboard_page.dart';
import '../../features/student/student_command_center_screen.dart';
import '../../features/student/student_classes_page.dart';
import '../../features/student/student_attendance_page.dart';
import '../../features/student/student_events_page.dart';
import '../../features/student/student_store_page.dart';
import '../../features/student/student_profile_page.dart';
import '../../features/student/student_invoices_page.dart';
import '../../features/student/student_plans_page.dart';
import '../../features/student/face_registration_page.dart';
// assuming student uses same or there is a student onboarding
import '../../features/student/student_onboarding_page.dart';
import '../../features/student/student_tutorials_page.dart';
import '../../features/student/graduation_journey_page.dart';

/// Adaptador que converte um [ProviderListenable] do Riverpod em um
/// [ChangeNotifier] compatível com o [GoRouter.refreshListenable].
class _RouterNotifier extends ChangeNotifier {
  _RouterNotifier(this._ref) {
    _ref.listen(authNotifierProvider, (_, _) => notifyListeners());
    _ref.listen(screenAccessProvider, (_, _) => notifyListeners());
  }

  final Ref _ref;

  AuthState get _authState => _ref.read(authNotifierProvider);

  String? redirect(BuildContext context, GoRouterState state) {
    final authState = _authState;
    final status = authState.status;
    final location = state.uri.path;
    final isLoggingIn = location == '/login';
    final isRegistering = location == '/cadastro';

    final normalizedPath = normalizeRouterPath(location);
    if (normalizedPath != null) return normalizedPath;

    // Rotas públicas do telão e do placar de TV — nunca redirecionam para login
    if (location.startsWith('/tv/') ||
        location == '/placar' ||
        location.startsWith('/placar/') ||
        location.startsWith('/tatame')) {
      return null;
    }

    final home = resolveAuthenticatedHome(
      authState.currentUser,
      viewingAsStudent: authState.isViewingAsStudent,
    );

    if (status == AuthStatus.uninitialized || status == AuthStatus.loading) {
      if (home != null &&
          (isBootstrapRoute(location) || location == '/login') &&
          location != home) {
        return home;
      }
      return null;
    }

    if (status == AuthStatus.unauthenticated) {
      return (isLoggingIn || isRegistering) ? null : '/login';
    }

    if (isLoggingIn || isRegistering) {
      if (status == AuthStatus.authenticated) {
        return home ?? '/';
      }
      return null;
    }

    final currentUser = authState.currentUser;
    final isStudentPortal = isStudentPortalUser(
      currentUser,
      viewingAsStudent: authState.isViewingAsStudent,
    );

    // Se estiver na raiz, redireciona para o painel apropriado
    if (location == '/') {
      if (isStudentPortal) {
        return '/aluno/painel';
      }
      return defaultAdminHomeForUser(currentUser);
    }

    // Telas desligadas voltam para o início, que nunca é bloqueado.
    final screenHome = isStudentPortal ? '/aluno/painel' : defaultAdminHomeForUser(currentUser);
    if (location != screenHome && !_ref.read(screenGateProvider)(location)) return screenHome;

    // Impede que um aluno acesse rotas de admin
    if (location.startsWith('/admin')) {
      if (isStudentPortal) {
        return '/aluno/painel';
      }

      if (hasRestrictedAdminAccess(currentUser)) {
        final instructorMembersRedirect =
            redirectInstructorMembersRoute(currentUser, location);
        if (instructorMembersRedirect != null) {
          return instructorMembersRedirect;
        }

        final instructorProfileRedirect =
            redirectInstructorProfileRoute(currentUser, location);
        if (instructorProfileRedirect != null) {
          return instructorProfileRedirect;
        }

        final module = resolveAdminRouteModule(location);
        if (module != null && !canAccessAdminModule(currentUser, module)) {
          return defaultAdminHomeForUser(currentUser);
        }
      }
    }

    return null;
  }
}

/// Provider do [GoRouter] que observa o estado de autenticação.
final routerProvider = Provider<GoRouter>((ref) {
  final notifier = _RouterNotifier(ref);
  final bootPath = Uri.base.path;
  final isPublicBoot = bootPath.startsWith('/tv/') ||
      bootPath == '/placar' ||
      bootPath.startsWith('/placar/') ||
      bootPath.startsWith('/tatame');
  final initialLoc = isPublicBoot
      ? (Uri.base.hasQuery ? '$bootPath?${Uri.base.query}' : bootPath)
      : '/';

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: initialLoc,
    observers: [FitflowRouteObserver.instance],
    onException: (context, state, router) {
      final path = state.uri.path;
      debugPrint('[FitFlow Router] onException path=$path error=${state.error}');

      final normalized = normalizeRouterPath(path);
      if (normalized != null) {
        router.go(normalized);
        return;
      }

      final authState = ref.read(authNotifierProvider);
      final home = resolveAuthenticatedHome(
        authState.currentUser,
        viewingAsStudent: authState.isViewingAsStudent,
      );
      if (home != null &&
          (authState.status == AuthStatus.authenticated ||
              authState.currentUser != null)) {
        router.go(home);
        return;
      }

      router.go('/login');
    },
    refreshListenable: notifier,
    redirect: notifier.redirect,
    routes: [
      GoRoute(path: '/login', builder: (context, state) => const LoginPage()),
      GoRoute(
        path: '/cadastro',
        builder: (context, state) => const RegisterPage(),
      ),
      GoRoute(
        path: '/tv/:ctId',
        builder: (context, state) {
          final ctId = state.pathParameters['ctId']!;
          return SponsoresTelaoPage(ctId: ctId);
        },
      ),
      GoRoute(
        path: '/tatame1',
        builder: (context, state) => const BjjScoreboardTelaoPage(
          initialMatId: '1',
          tvDisplayOnly: true,
        ),
      ),
      GoRoute(
        path: '/tatame2',
        builder: (context, state) => const BjjScoreboardTelaoPage(
          initialMatId: '2',
          tvDisplayOnly: true,
        ),
      ),
      GoRoute(
        path: '/tatame3',
        builder: (context, state) => const BjjScoreboardTelaoPage(
          initialMatId: '3',
          tvDisplayOnly: true,
        ),
      ),
      GoRoute(
        path: '/tatame4',
        builder: (context, state) => const BjjScoreboardTelaoPage(
          initialMatId: '4',
          tvDisplayOnly: true,
        ),
      ),
      GoRoute(
        path: '/tatame/:matId',
        builder: (context, state) => BjjScoreboardTelaoPage(
          initialMatId: state.pathParameters['matId'] ?? '1',
          tvDisplayOnly: true,
        ),
      ),
      GoRoute(
        path: '/placar',
        builder: (context, state) {
          return BjjScoreboardTelaoPage(
            initialMatId: state.uri.queryParameters['mat'],
            initialDivisionKey: state.uri.queryParameters['division'],
            initialMatchId: state.uri.queryParameters['match'],
            tvDisplayOnly: state.uri.queryParameters['mode'] == 'tv',
          );
        },
      ),
      GoRoute(
        path: '/placar/:eventId',
        builder: (context, state) {
          final eventId = state.pathParameters['eventId'];
          return BjjScoreboardTelaoPage(
            eventId: eventId,
            initialMatId: state.uri.queryParameters['mat'],
            initialDivisionKey: state.uri.queryParameters['division'],
            initialMatchId: state.uri.queryParameters['match'],
            tvDisplayOnly: state.uri.queryParameters['mode'] == 'tv',
          );
        },
      ),

      // Rota raiz — redirecionamento real ocorre no redirect global
      GoRoute(
        path: '/',
        builder: (context, state) => const Scaffold(
          backgroundColor: Color(0xFF0B0C10),
          body: Center(
            child: CircularProgressIndicator(),
          ),
        ),
      ),
      GoRoute(
        path: '/admin/gestao',
        redirect: (context, state) => '/admin/painel/gestao',
      ),
      GoRoute(
        path: '/admin/operacao',
        redirect: (context, state) => '/admin/painel/operacao',
      ),
      GoRoute(
        path: '/admin/operacao/atendimento',
        redirect: (context, state) => '/admin/painel/operacao/atendimento',
      ),
      GoRoute(
        path: '/admin/operacao/pipeline',
        redirect: (context, state) => '/admin/painel/operacao/pipeline',
      ),
      GoRoute(
        path: '/admin/operacao/contatos',
        redirect: (context, state) => '/admin/painel/operacao/contatos',
      ),
      GoRoute(
        path: '/admin/operacao/agenda',
        redirect: (context, state) => '/admin/painel/operacao/agenda',
      ),
      GoRoute(
        path: '/admin/operacao/configuracoes',
        redirect: (context, state) => '/admin/painel/operacao/configuracoes',
      ),

      // --- Admin Shell ---
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AdminShell(
            navigationShell: navigationShell,
          );
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin/painel',
                builder: (context, state) => const FitflowCommandCenterScreen(),
                routes: [
                  GoRoute(
                    path: 'notificacoes',
                    builder: (context, state) => const NotificationsPage(),
                  ),
                  GoRoute(
                    path: 'evolucao',
                    builder: (context, state) => const MinhaEvolucaoPage(),
                  ),
                  GoRoute(
                    path: 'memoria',
                    builder: (context, state) => const AiMemoryPage(),
                  ),
                  GoRoute(
                    path: 'mentor',
                    builder: (context, state) => const AiMentorPage(),
                  ),
                  GoRoute(
                    path: 'compartilhar',
                    builder: (context, state) => const SharePortalPage(),
                  ),
                  GoRoute(
                    path: 'metricas',
                    builder: (context, state) => const DashboardPage(),
                  ),
                  GoRoute(
                    path: 'gestao',
                    builder: (context, state) => const GestaoPage(),
                  ),
                  GoRoute(
                    path: 'operacao',
                    builder: (context, state) => const OperacaoPage(),
                    routes: [
                      GoRoute(
                        path: 'atendimento',
                        builder: (context, state) => const AtendimentoWhatsappPage(),
                      ),
                      GoRoute(
                        path: 'pipeline',
                        builder: (context, state) => const PipelinePage(),
                      ),
                      GoRoute(
                        path: 'contatos',
                        builder: (context, state) => const ContatosPage(),
                      ),
                      GoRoute(
                        path: 'agenda',
                        builder: (context, state) => const AgendaOperacaoPage(),
                      ),
                      GoRoute(
                        path: 'configuracoes',
                        builder: (context, state) => const OperacaoConfigPage(),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin/academia',
                builder: (context, state) => const AcademyPage(),
                routes: [
                  GoRoute(
                    path: 'membros',
                    builder: (context, state) => const MembersPage(),
                    routes: [
                      GoRoute(
                        path: 'formulario',
                        builder: (context, state) {
                          final member = state.extra as Map<String, dynamic>?;
                          final initialRole = state.uri.queryParameters['role'];
                          return MemberFormPage(member: member, initialRole: initialRole);
                        },
                      ),
                      GoRoute(
                        path: 'fatura',
                        builder: (context, state) {
                          final extra = state.extra as Map<String, dynamic>;
                          return AdminInvoiceDetailPage(
                            payment: extra['payment'],
                            studentName: extra['studentName'],
                          );
                        },
                      ),
                      GoRoute(
                        path: 'lista/:role',
                        builder: (context, state) {
                          final role = state.pathParameters['role']!;
                          return MembersListPage(roleFilter: role);
                        },
                      ),
                      GoRoute(
                        path: ':id',
                        builder: (context, state) {
                          final memberId = state.pathParameters['id']!;
                          return MemberDetailPage(memberId: memberId);
                        },
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'turmas',
                    builder: (context, state) {
                      final tab =
                          int.tryParse(
                            state.uri.queryParameters['tab'] ?? '0',
                          ) ??
                          0;
                      return ClassesPage(initialTab: tab);
                    },
                    routes: [
                      GoRoute(
                        path: 'lista',
                        builder: (context, state) => const ClassesListPage(),
                      ),
                      GoRoute(
                        path: 'modalidades_lista',
                        builder: (context, state) => const ModalitiesListPage(),
                      ),
                      GoRoute(
                        path: 'formulario',
                        builder: (context, state) {
                          final category =
                              state.extra as Map<String, dynamic>?;
                          return ClassFormPage(category: category);
                        },
                      ),
                      GoRoute(
                        path: 'detalhe',
                        builder: (context, state) {
                          final category =
                              state.extra as Map<String, dynamic>;
                          return ClassDetailPage(category: category);
                        },
                      ),
                      GoRoute(
                        path: 'modalidade/detalhe',
                        builder: (context, state) {
                          final modalityName = state.extra as String;
                          return ModalityDetailPage(
                            modalityName: modalityName,
                          );
                        },
                      ),
                      GoRoute(
                        path: 'modalidade/formulario',
                        builder: (context, state) => const ModalityFormPage(),
                      ),
                      GoRoute(
                        path: 'presenca',
                        builder: (context, state) {
                          final category =
                              state.extra as Map<String, dynamic>;
                          return ClassAttendancePage(category: category);
                        },
                      ),
                      GoRoute(
                        path: 'chamada-foto',
                        builder: (context, state) {
                          final category = state.extra as Map<String, dynamic>;
                          return PhotoAttendancePage(category: category);
                        },
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'eventos',
                    builder: (context, state) => const AdminEventsPage(),
                    routes: [
                      GoRoute(
                        path: 'formulario',
                        builder: (context, state) {
                          final event = state.extra as Map<String, dynamic>?;
                          return AdminEventFormPage(event: event);
                        },
                      ),
                      GoRoute(
                        path: 'detalhe',
                        builder: (context, state) {
                          final eventId = state.extra as String;
                          return AdminEventDetailPage(eventId: eventId);
                        },
                      ),
                      GoRoute(
                        path: 'inscricao/editar',
                        builder: (context, state) {
                          final extra = state.extra as Map<String, dynamic>;
                          return AdminEventRegistrationEditPage(
                            eventId: extra['eventId'] as String,
                            registration: extra['registration'] as Map<String, dynamic>,
                          );
                        },
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'tutoriais',
                    builder: (context, state) =>
                        const MarketingTutorialsPage(),
                  ),
                  GoRoute(
                    path: 'site',
                    builder: (context, state) => const MarketingSitePage(),
                    routes: [
                      GoRoute(
                        path: 'previa',
                        builder: (context, state) => const MarketingSitePreviewPage(),
                      ),
                      GoRoute(
                        path: 'configuracoes',
                        builder: (context, state) => const MarketingSiteConfigPage(),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'resultados',
                    builder: (context, state) => const MarketingResultsPage(),
                    routes: [
                      GoRoute(
                        path: 'galeria',
                        builder: (context, state) => const ResultsGalleryListPage(),
                      ),
                      GoRoute(
                        path: 'depoimentos',
                        builder: (context, state) => const ResultsTestimonialsListPage(),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'automacao-whatsapp',
                    builder: (context, state) =>
                        const WhatsappAutomationPage(),
                  ),
                  GoRoute(
                    path: 'planos',
                    builder: (context, state) => const PlansPage(),
                    routes: [
                      GoRoute(
                        path: 'lista',
                        builder: (context, state) => const PlansListPage(),
                      ),
                      GoRoute(
                        path: 'cupons',
                        builder: (context, state) => const CouponsListPage(),
                      ),
                      GoRoute(
                        path: 'formulario',
                        builder: (context, state) {
                          final plan = state.extra as Map<String, dynamic>?;
                          return PlanFormPage(plan: plan);
                        },
                      ),
                      GoRoute(
                        path: 'cupons/formulario',
                        builder: (context, state) {
                          final coupon =
                              state.extra as Map<String, dynamic>?;
                          return CouponFormPage(coupon: coupon);
                        },
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'patrocinadores',
                    builder: (context, state) =>
                        const MarketingSponsorsPage(),
                    routes: [
                      GoRoute(
                        path: 'lista',
                        builder: (context, state) => const SponsorsListPage(),
                      ),
                      GoRoute(
                        path: 'planos',
                        builder: (context, state) => const SponsorPlansListPage(),
                      ),
                      GoRoute(
                        path: 'detalhe',
                        builder: (context, state) {
                          final sponsor =
                              state.extra as Map<String, dynamic>;
                          return SponsorDetailPage(sponsor: sponsor);
                        },
                      ),
                      GoRoute(
                        path: 'formulario',
                        builder: (context, state) {
                          final sponsor =
                              state.extra as Map<String, dynamic>?;
                          return SponsorEditPage(sponsor: sponsor);
                        },
                      ),
                      GoRoute(
                        path: 'plano',
                        builder: (context, state) {
                          final plan = state.extra as Map<String, dynamic>?;
                          return SponsorPlanEditPage(plan: plan);
                        },
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'loja',
                    builder: (context, state) => const StorePage(),
                    routes: [
                      GoRoute(
                        path: 'pedidos',
                        builder: (context, state) => const StoreOrdersListPage(),
                      ),
                      GoRoute(
                        path: 'produtos',
                        builder: (context, state) => const StoreProductsListPage(),
                      ),
                      GoRoute(
                        path: 'formulario',
                        builder: (context, state) {
                          final product = state.extra as Map<String, dynamic>?;
                          return StoreProductFormPage(product: product);
                        },
                      ),
                      GoRoute(
                        path: 'pedido/detalhe',
                        builder: (context, state) {
                          final orderId = state.extra as String;
                          return StoreOrderDetailPage(orderId: orderId);
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin/financeiro',
                builder: (context, state) =>
                    const FinanceiroPage(storeEnabled: true),
                routes: [
                  GoRoute(
                    path: 'dashboard',
                    redirect: (context, state) => '/admin/financeiro',
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin/perfil',
                builder: (context, state) => const AdminProfilePage(),
                routes: [
                  GoRoute(
                    path: 'faturas',
                    builder: (context, state) => const StudentInvoicesPage(),
                  ),
                  GoRoute(
                    path: 'assinatura',
                    builder: (context, state) => const SubscriptionPage(),
                  ),
                  GoRoute(
                    path: 'preferencias',
                    builder: (context, state) => const AdminPreferencesPage(),
                  ),
                  GoRoute(
                    path: 'configuracoes',
                    builder: (context, state) {
                      final extra =
                          state.extra as Map<String, dynamic>? ?? {};
                      return AdminSettingsPage(
                        onShowEditProfile: extra['onShowEditProfile'],
                        onShowDeleteAccount: extra['onShowDeleteAccount'],
                      );
                    },
                    routes: [
                      GoRoute(
                        path: 'admins',
                        builder: (context, state) => const CtAdminsPage(),
                      ),
                      GoRoute(
                        path: 'geral',
                        builder: (context, state) => const SettingsPage(),
                      ),
                      GoRoute(
                        path: 'alterar-senha',
                        builder: (context, state) => const ChangePasswordPage(),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'onboarding',
                    builder: (context, state) {
                      final extra =
                          state.extra as Map<String, dynamic>? ?? {};
                      return AdminOnboardingPage(
                        isReplay: extra['isReplay'] ?? true,
                      );
                    },
                  ),
                  GoRoute(
                    path: 'sobre',
                    builder: (context, state) => const AboutAppPage(),
                  ),
                  GoRoute(
                    path: 'integracoes',
                    builder: (context, state) => const IntegrationsPage(),
                    routes: [
                      GoRoute(
                        path: 'mercado-pago',
                        builder: (context, state) =>
                            const MercadoPagoIntegrationPage(),
                      ),
                      GoRoute(
                        path: 'pix',
                        builder: (context, state) =>
                            const StaticPixIntegrationPage(),
                      ),
                      GoRoute(
                        path: 'vzaps',
                        builder: (context, state) =>
                            const VzapsIntegrationPage(),
                        routes: [
                          GoRoute(
                            path: 'automacao',
                            builder: (context, state) =>
                                const WhatsappAutomationPage(),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),

      // --- Student Shell ---
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return StudentShell(
            navigationShell: navigationShell,
          );
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/aluno/painel',
                builder: (context, state) => const StudentCommandCenterScreen(),
                routes: [
                  GoRoute(
                    path: 'dashboard',
                    builder: (context, state) => const StudentDashboardPage(),
                  ),
                  GoRoute(
                    path: 'notificacoes',
                    builder: (context, state) => const NotificationsPage(),
                  ),
                  GoRoute(
                    path: 'jornada-graduacao',
                    builder: (context, state) => const GraduationJourneyPage(),
                  ),
                  GoRoute(
                    path: 'turmas',
                    builder: (context, state) => const StudentClassesPage(),
                    routes: [
                      GoRoute(
                        path: 'detalhe',
                        builder: (context, state) {
                          final category =
                              state.extra as Map<String, dynamic>;
                          return ClassDetailPage(
                            category: category,
                            readOnly: true,
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/aluno/treinar',
                builder: (context, state) => const StudentAttendancePage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/aluno/eventos',
                builder: (context, state) => const StudentEventsPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/aluno/loja',
                builder: (context, state) => const StudentStorePage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/aluno/perfil',
                builder: (context, state) => const StudentProfilePage(),
                routes: [
                  GoRoute(
                    path: 'planos',
                    builder: (context, state) => const StudentPlansPage(),
                  ),
                  GoRoute(
                    path: 'faturas',
                    redirect: (context, state) => '/aluno/perfil/planos',
                  ),
                  GoRoute(
                    path: 'biometria',
                    builder: (context, state) {
                      return FaceRegistrationPage(
                        onRegisterComplete: () {
                          // Note: FaceRegistrationPage will pop, caller refreshes if needed, or we use provider.
                        },
                      );
                    },
                  ),
                  GoRoute(
                    path: 'onboarding',
                    builder: (context, state) => const StudentOnboardingPage(isReplay: true),
                  ),
                  GoRoute(
                    path: 'tutoriais',
                    builder: (context, state) => const StudentTutorialsPage(),
                    routes: [
                      GoRoute(
                        path: 'video',
                        builder: (context, state) {
                          final tutorial = state.extra as Map<String, dynamic>;
                          return VideoPlayerWebViewPage(tutorial: tutorial);
                        },
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'sobre',
                    builder: (context, state) => const AboutAppPage(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
