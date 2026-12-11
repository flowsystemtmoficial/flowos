import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'dart:io';
import 'package:flutter/foundation.dart';
import '../config/app_config.dart';
import '../auth/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../auth/auth_provider.dart' show userContextProvider;
import '../utils/url_helper.dart';

final profileUpdateProvider = StateProvider<int>((ref) => 0);

final profileDataProvider = FutureProvider<Map<String, String?>>((ref) async {
  ref.watch(profileUpdateProvider);
  final appConfig = ref.watch(appConfigProvider);
  final flavor = appConfig.flavor;
  final currentUser = ref.watch(currentUserProvider);
  final userEmail = currentUser?.email ?? '';
  
  String globalPrefix;
  String defaultName;
  String defaultEmail;

  switch (flavor) {
    case Flavor.grillflow:
      globalPrefix = 'grill_';
      defaultName = "Admin Grill";
      defaultEmail = "admin@grillflow.com";
      break;
    case Flavor.tracker:
      globalPrefix = 'tracker_';
      defaultName = "Usuário Sentinela";
      defaultEmail = "cliente@sentinelagps.com";
      break;
    case Flavor.flowos:
      globalPrefix = 'admin_';
      defaultName = "FGA OS";
      defaultEmail = "suporte@flowos.com";
      break;
    case Flavor.barber:
      globalPrefix = 'barber_';
      defaultName = "Admin Barber";
      defaultEmail = "admin@barberflow.com";
      break;
    case Flavor.fitflow:
      globalPrefix = 'fitflow_';
      defaultName = "Usuário FitFlow";
      defaultEmail = "admin@fitflow.com";
      break;
    case Flavor.autoflow:
      globalPrefix = 'autoflow_';
      defaultName = "Usuário AutoFlow";
      defaultEmail = "admin@autoflow.com";
      break;
    case Flavor.financeiro:
      globalPrefix = 'financeiro_';
      defaultName = "Usuário Financeiro";
      defaultEmail = "admin@financeiro.com";
      break;
    case Flavor.alinhamento:
      globalPrefix = 'alinhamento_';
      defaultName = "Usuário Triforce";
      defaultEmail = "admin@alinhamento.com";
      break;
    case Flavor.cerebro:
      globalPrefix = 'cerebro_';
      defaultName = "Usuário Segundo Cérebro";
      defaultEmail = "admin@cerebro.com";
      break;
    case Flavor.imobgrowth:
      globalPrefix = 'imobgrowth_';
      defaultName = "Corretor ImobGrowth";
      defaultEmail = "admin@imobgrowth.com";
      break;
  }
  
  final userPrefix = '${globalPrefix}${userEmail}_';
  final prefs = await SharedPreferences.getInstance();

  String? dbName;
  String? dbEmail;
  String? dbImagePath;

  try {
    final userContextAsync = ref.watch(userContextProvider);
    if (userContextAsync is AsyncData && userContextAsync.value != null) {
      final user = userContextAsync.value!['user'];
      final member = userContextAsync.value!['member'];
      final gtClient = userContextAsync.value!['gtClient'];
      final dynamic profileSource = member ?? gtClient ?? user;
      
      if (profileSource != null) {
        dbName = profileSource['name'] as String?;
        dbEmail = profileSource['email'] as String?;
        dbImagePath = profileSource['avatarUrl'] as String?
            ?? profileSource['photoUrl'] as String?
            ?? profileSource['photo_url'] as String?;
        
        // Salva nas SharedPreferences locais para cache e exibição instantânea na reabertura do app
        if (dbName != null && dbName.isNotEmpty) {
          await prefs.setString('${userPrefix}profile_name', dbName);
        }
        if (dbEmail != null && dbEmail.isNotEmpty) {
          await prefs.setString('${userPrefix}profile_email', dbEmail);
        }
        if (dbImagePath != null && dbImagePath.isNotEmpty) {
          await prefs.setString('${userPrefix}profile_image_path', dbImagePath);
        }
      }
    }
  } catch (e) {
    debugPrint('[profileDataProvider] Erro ao assistir userContextProvider: $e');
  }

  final finalName = dbName ?? prefs.getString('${userPrefix}profile_name') ?? defaultName;
  final finalEmail = dbEmail ?? prefs.getString('${userPrefix}profile_email') ?? defaultEmail;
  final finalImagePath = dbImagePath
      ?? prefs.getString('${userPrefix}profile_image_path')
      ?? currentUser?.photoUrl;
  
  return {
    'name': finalName,
    'email': finalEmail,
    'imagePath': finalImagePath,
  };
});

class AdminAvatarButton extends ConsumerWidget {
  const AdminAvatarButton({super.key});

  Widget _buildGlassMenu(BuildContext context, WidgetRef ref, Color primaryColor, Map<String, String?> profileData, Flavor flavor) {
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        decoration: BoxDecoration(
          color: const Color(0xFF09090B).withValues(alpha: 0.85),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          border: Border.all(color: const Color(0xFF1F2937), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.5),
              blurRadius: 32,
              spreadRadius: 10,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Handle bar
            Center(
              child: Container(
                width: 48,
                height: 4,
                margin: const EdgeInsets.only(bottom: 24),
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            
            // User Info
            Row(
              children: [
                _buildAvatarIcon(primaryColor, size: 56, iconSize: 28, imagePath: profileData['imagePath']),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (() {
                          final name = profileData['name'] ?? '';
                          if (name.contains('@')) {
                            final part = name.split('@').first;
                            return part.isNotEmpty ? part[0].toUpperCase() + part.substring(1) : part;
                          }
                          return name;
                        })(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        profileData['email'] ?? '',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.6),
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            
            const SizedBox(height: 32),
            const Divider(color: Color(0xFF1F2937), height: 1),
            const SizedBox(height: 16),

            // Options
            _buildMenuOption(
              context,
              icon: Icons.person_outline,
              title: "Meu Perfil",
              color: Colors.white,
              onTap: () {
                final router = GoRouter.of(context);
                router.pop();
                Future.microtask(() {
                  router.push('/settings/profile');
                });
              },
            ),
            if (flavor == Flavor.tracker)
              _buildMenuOption(
                context,
                icon: Icons.directions_car_outlined,
                title: "Meus Veículos",
                color: Colors.white,
                onTap: () {
                  final router = GoRouter.of(context);
                  router.pop();
                  Future.microtask(() {
                    router.push('/vehicles');
                  });
                },
              ),
            _buildMenuOption(
              context,
              icon: Icons.star_border,
              title: "Minha Assinatura",
              color: primaryColor,
              onTap: () {
                context.pop();
                // TODO: route to subscription
              },
            ),
            
            const SizedBox(height: 16),
            const Divider(color: Color(0xFF1F2937), height: 1),
            const SizedBox(height: 16),
            
            _buildMenuOption(
              context,
              icon: Icons.logout,
              title: "Sair",
              color: Colors.redAccent,
              onTap: () {
                context.pop();
                ref.read(authStateProvider.notifier).logout();
              },
            ),
            
            const SizedBox(height: 32), // Safe area bottom padding
          ],
        ),
      ),
    );
  }

  Widget _buildMenuOption(BuildContext context, {
    required IconData icon,
    required String title,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        child: Row(
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: color,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Icon(Icons.chevron_right, color: Colors.white.withValues(alpha: 0.3), size: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildAvatarIcon(Color primaryColor, {double size = 40, double iconSize = 20, String? imagePath}) {
    final bool isUrl = imagePath != null && (imagePath.startsWith('http://') || imagePath.startsWith('https://'));
    final bool hasLocalFile = imagePath != null && !isUrl && !kIsWeb && File(imagePath).existsSync();
    final bool hasImage = imagePath != null && (isUrl || hasLocalFile || (kIsWeb && !isUrl));

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        image: hasImage
            ? DecorationImage(
                image: isUrl || kIsWeb
                    ? NetworkImage(
                        () {
                          final normalized = normalizeUrl(imagePath);
                          if (normalized.contains('?') || normalized.isEmpty) return normalized;
                          return '$normalized?t=${imagePath.hashCode}';
                        }(),
                      ) as ImageProvider
                    : FileImage(File(imagePath)),
                fit: BoxFit.cover,
              )
            : null,
        gradient: !hasImage
            ? LinearGradient(
          colors: [
            primaryColor.withValues(alpha: 0.8),
            primaryColor.withValues(alpha: 0.3),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ) : null,
        boxShadow: [
          BoxShadow(
            color: primaryColor.withValues(alpha: 0.3),
            blurRadius: 8,
            spreadRadius: 2,
          ),
        ],
        border: Border.all(
          color: primaryColor.withValues(alpha: 0.5),
          width: 1.5,
        ),
      ),
      child: !hasImage
          ? Center(
              child: Icon(
                Icons.person,
                color: Colors.white,
                size: iconSize,
              ),
            )
          : null,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appConfig = ref.watch(appConfigProvider);
    final primaryColor = appConfig.primaryColor;
    final profileDataAsync = ref.watch(profileDataProvider);

    final profileData = profileDataAsync.value ?? {
      'name': appConfig.flavor == Flavor.grillflow ? "Admin Grill" : 
              (appConfig.flavor == Flavor.tracker ? "Usuário Sentinela" : "Admin Barber"),
      'email': appConfig.flavor == Flavor.grillflow ? "admin@grillflow.com" : 
               (appConfig.flavor == Flavor.tracker ? "cliente@sentinelagps.com" : "admin@barberflow.com"),
      'imagePath': null,
    };

    return GestureDetector(
      onTap: () {
        showModalBottomSheet(
          context: context,
          useRootNavigator: true,
          backgroundColor: Colors.transparent,
          isScrollControlled: true,
          builder: (context) {
            return _buildGlassMenu(context, ref, primaryColor, profileData, appConfig.flavor);
          },
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: _buildAvatarIcon(primaryColor, imagePath: profileData['imagePath']),
      ),
    );
  }
}
