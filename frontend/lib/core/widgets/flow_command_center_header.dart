import 'dart:ui';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import '../config/app_config.dart';
import '../auth/auth_service.dart';
import '../notifications/notifications_provider.dart';
import '../utils/url_helper.dart';
import 'admin_avatar_button.dart' show profileDataProvider;
import 'touch_scale_effect.dart';
import 'status_pulse_led.dart';

class FlowCommandCenterHeader extends ConsumerWidget {
  final String title;
  final String? greeting;
  final String? subtitle;
  final Widget? subtitleWidget;
  final Color? glowColor;
  final List<Widget>? customActions;
  final VoidCallback? onPlusTap;

  const FlowCommandCenterHeader({
    super.key,
    required this.title,
    this.greeting,
    this.subtitle,
    this.subtitleWidget,
    this.glowColor,
    this.customActions,
    this.onPlusTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final primaryColor = glowColor ?? theme.primaryColor;
    final mediaQuery = MediaQuery.of(context);
    final screenWidth = mediaQuery.size.width;
    final appConfig = ref.watch(appConfigProvider);

    // Obtém o estado das notificações
    final notifications = ref.watch(notificationsProvider);
    final hasUnread = notifications.any((n) => n.status == 'unread');

    // Saudação inteligente dinâmica por horário (se não provida manualmente)
    String computedGreeting = greeting ?? 'Olá';
    if (greeting == null) {
      final hour = DateTime.now().hour;
      if (hour >= 5 && hour < 12) {
        computedGreeting = 'Bom dia';
      } else if (hour >= 12 && hour < 18) {
        computedGreeting = 'Boa tarde';
      } else {
        computedGreeting = 'Boa noite';
      }
    }

    // Obtém os dados do perfil
    final currentUser = ref.watch(currentUserProvider);
    final emailName = currentUser?.email.split('@').first ?? 'Abir';
    final fallbackUserName = emailName.isNotEmpty 
        ? emailName[0].toUpperCase() + emailName.substring(1) 
        : 'Abir';
        
    final profileDataAsync = ref.watch(profileDataProvider);
    final profileData = profileDataAsync.value ?? {};
    final userName = profileData['name'] ?? fallbackUserName;
    final cleanedUserName = userName.contains('@')
        ? (userName.split('@').first.isNotEmpty
            ? userName.split('@').first[0].toUpperCase() + userName.split('@').first.substring(1)
            : 'Abir')
        : userName;
    final firstName = cleanedUserName.split(' ').first;
    final imagePath = profileData['imagePath'];
    
    final bool isUrl = imagePath != null && (imagePath.startsWith('http://') || imagePath.startsWith('https://'));
    final bool hasLocalFile = imagePath != null && !isUrl && !kIsWeb && File(imagePath).existsSync();
    final bool hasImage = imagePath != null && (isUrl || hasLocalFile || (kIsWeb && !isUrl));


    double horizontalPadding = 20.0;
    if (screenWidth >= 900) {
      horizontalPadding = 40.0;
    } else if (screenWidth >= 600) {
      horizontalPadding = 30.0;
    }

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF16161C),
            Color(0xFF111116),
          ],
        ),
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(32),
          bottomRight: Radius.circular(32),
        ),
        border: Border(
          bottom: BorderSide(
            color: primaryColor.withValues(alpha: 0.35),
            width: 1.5,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: primaryColor.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: EdgeInsets.only(
        left: horizontalPadding,
        right: horizontalPadding,
        top: 24.0 + mediaQuery.padding.top,
        bottom: 30.0,
      ),
      child: Row(
        children: [
          // Avatar com HUD estilo Radar e ponto online ativo
          Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: primaryColor.withValues(alpha: 0.25),
                    width: 1.0,
                  ),
                ),
              ),
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: primaryColor.withValues(alpha: 0.5), width: 1.5),
                  color: primaryColor.withValues(alpha: 0.15),
                  image: hasImage
                      ? DecorationImage(
                          image: isUrl || kIsWeb
                              ? NetworkImage(normalizeUrl(imagePath)) as ImageProvider
                              : FileImage(File(imagePath)),
                          fit: BoxFit.cover,
                        )
                      : null,
                ),
                child: hasImage
                    ? null
                    : Center(
                        child: Text(
                          firstName.isNotEmpty ? firstName[0].toUpperCase() : 'U',
                          style: GoogleFonts.inter(
                            color: primaryColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                      ),
              ),
              Positioned(
                bottom: 1,
                right: 1,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981),
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFF16161C), width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF10B981).withValues(alpha: 0.6),
                        blurRadius: 6,
                        spreadRadius: 1,
                      )
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 14),
          // Textos de Saudação e Título
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    greeting != null ? computedGreeting : '$computedGreeting, $firstName',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: Colors.white.withValues(alpha: 0.6),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(height: 1),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    title,
                    maxLines: 1,
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
                if (subtitleWidget != null) ...[
                  const SizedBox(height: 6),
                  subtitleWidget!,
                ] else if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: Colors.white.withValues(alpha: 0.75),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          // Command Bar Pod - Vidro fosco com BackdropFilter
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.03),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: primaryColor.withValues(alpha: 0.18),
                    width: 1.0,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: primaryColor.withValues(alpha: 0.02),
                      blurRadius: 8,
                      spreadRadius: 0.5,
                    ),
                  ],
                ),
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: customActions ?? [
                    if (onPlusTap != null) ...[
                      TouchScaleEffect(
                        onTap: onPlusTap!,
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: const BoxDecoration(shape: BoxShape.circle),
                          child: const Icon(
                            Icons.add_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                      const SizedBox(width: 2),
                    ],
                    TouchScaleEffect(
                      onTap: () {
                        String notificationsRoute = '/notifications';
                        if (appConfig.flavor == Flavor.fitflow) {
                          final state = GoRouterState.of(context);
                          if (state.matchedLocation.startsWith('/aluno')) {
                            notificationsRoute = '/aluno/painel/notificacoes';
                          } else {
                            notificationsRoute = '/admin/painel/notificacoes';
                          }
                        }
                        context.push(notificationsRoute);
                      },
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: const BoxDecoration(shape: BoxShape.circle),
                            child: const Icon(
                              Icons.notifications_none_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                          if (hasUnread)
                            const Positioned(
                              right: 6,
                              top: 6,
                              child: StatusPulseLed(color: Colors.redAccent, size: 6),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 2),
                    TouchScaleEffect(
                      onTap: () {
                        String settingsRoute;
                        switch (appConfig.flavor) {
                          case Flavor.grillflow:
                            settingsRoute = '/grillflow/configuracoes';
                            break;
                          case Flavor.fitflow:
                            settingsRoute = '/admin/perfil/configuracoes';
                            break;
                          case Flavor.flowos:
                            settingsRoute = '/admin/settings';
                            break;
                          case Flavor.autoflow:
                            settingsRoute = '/admin/perfil';
                            break;
                          default:
                            settingsRoute = '/settings';
                        }
                        context.push(settingsRoute);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: const BoxDecoration(shape: BoxShape.circle),
                        child: const Icon(
                          Icons.settings_outlined,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                    const SizedBox(width: 2),
                    TouchScaleEffect(
                      onTap: () => ref.read(authStateProvider.notifier).logout(),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.redAccent.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.logout_rounded,
                          color: Colors.redAccent,
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
