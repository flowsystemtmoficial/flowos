import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'dart:io';
import '../config/app_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

final profileUpdateProvider = StateProvider<int>((ref) => 0);

final profileDataProvider = FutureProvider<Map<String, String?>>((ref) async {
  ref.watch(profileUpdateProvider);
  final appConfig = ref.watch(appConfigProvider);
  final isGrill = appConfig.isGrill;
  final prefix = isGrill ? 'grill_' : 'barber_';
  final prefs = await SharedPreferences.getInstance();
  
  return {
    'name': prefs.getString('${prefix}profile_name') ?? (isGrill ? "Admin Grill" : "Admin Barber"),
    'email': prefs.getString('${prefix}profile_email') ?? (isGrill ? "admin@grillflow.com" : "admin@barberflow.com"),
    'imagePath': prefs.getString('${prefix}profile_image_path'),
  };
});

class AdminAvatarButton extends ConsumerWidget {
  const AdminAvatarButton({super.key});

  Widget _buildGlassMenu(BuildContext context, Color primaryColor, Map<String, String?> profileData) {
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        decoration: BoxDecoration(
          color: const Color(0xFF09090B).withOpacity(0.85),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          border: Border.all(color: const Color(0xFF1F2937), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.5),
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
                        profileData['name'] ?? '',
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
                          color: Colors.white.withOpacity(0.6),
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
                context.pop();
                context.push('/settings/profile');
              },
            ),
            _buildMenuOption(
              context,
              icon: Icons.settings_outlined,
              title: "Configurações",
              color: Colors.white,
              onTap: () {
                context.pop();
                context.push('/settings');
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
                // TODO: Logout logic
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
            Icon(Icons.chevron_right, color: Colors.white.withOpacity(0.3), size: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildAvatarIcon(Color primaryColor, {double size = 40, double iconSize = 20, String? imagePath}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        image: imagePath != null && File(imagePath).existsSync()
            ? DecorationImage(
                image: FileImage(File(imagePath)),
                fit: BoxFit.cover,
              )
            : null,
        gradient: imagePath == null || !File(imagePath).existsSync()
            ? LinearGradient(
          colors: [
            primaryColor.withOpacity(0.8),
            primaryColor.withOpacity(0.3),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ) : null,
        boxShadow: [
          BoxShadow(
            color: primaryColor.withOpacity(0.3),
            blurRadius: 8,
            spreadRadius: 2,
          ),
        ],
        border: Border.all(
          color: primaryColor.withOpacity(0.5),
          width: 1.5,
        ),
      ),
      child: imagePath == null || !File(imagePath).existsSync()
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
      'name': appConfig.isGrill ? "Admin Grill" : "Admin Barber",
      'email': appConfig.isGrill ? "admin@grillflow.com" : "admin@barberflow.com",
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
            return _buildGlassMenu(context, primaryColor, profileData);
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
