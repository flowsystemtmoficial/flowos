import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import "admin_avatar_button.dart";

import '../network/convex_client.dart';

class FlowHeader extends ConsumerWidget implements PreferredSizeWidget {
  final String title;
  final IconData? icon;
  final List<Widget>? actions;
  final bool automaticallyImplyLeading;
  final Widget? leading;
  final bool? centerTitle;

  const FlowHeader({
    super.key,
    required this.title,
    this.icon,
    this.actions,
    this.automaticallyImplyLeading = true,
    this.leading,
    this.centerTitle,
  });

  void _showContextSelector(BuildContext context, WidgetRef ref) {
    final defaultUrl = () {
      if (kIsWeb) {
        final host = Uri.base.host;
        if (host != 'localhost' && host != '127.0.0.1' && host.isNotEmpty) {
          return "";
        }
      }
      return "http://167.172.136.42:4000";
    }();

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF09090B),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              const Text("SELECIONAR ECOSSISTEMA (POSTGRESQL)", style: TextStyle(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
              const SizedBox(height: 12),
              _buildContextTile(ref, ctx, "Sentinela GPS", Icons.shield, defaultUrl, const Color(0xFF00E5FF)),
              _buildContextTile(ref, ctx, "BarberFlow", Icons.content_cut, defaultUrl, Colors.purpleAccent),
              _buildContextTile(ref, ctx, "GrillFlow", Icons.local_fire_department, defaultUrl, Colors.orangeAccent),
              const SizedBox(height: 20),
            ],
          ),
        );
      },
    );
  }

  Widget _buildContextTile(WidgetRef ref, BuildContext context, String label, IconData icon, String url, Color color) {
    final currentUrl = ref.watch(convexUrlProvider);
    final isSelected = currentUrl == url;

    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      subtitle: Text(url, style: const TextStyle(color: Colors.white24, fontSize: 10)),
      trailing: isSelected ? Icon(Icons.check_circle, color: color) : null,
      onTap: () {
        ref.read(convexUrlProvider.notifier).state = url;
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Conectado ao banco do $label"), backgroundColor: color.withValues(alpha: 0.8)));
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appConfig = ref.watch(appConfigProvider);
    final isAdmin = appConfig.flavor == Flavor.flowos;
    // ... resto do build igual ...

    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      automaticallyImplyLeading: automaticallyImplyLeading,
      leading: leading,
      centerTitle: centerTitle,
      title: Row(
        mainAxisAlignment: centerTitle == true ? MainAxisAlignment.center : MainAxisAlignment.start,
        mainAxisSize: centerTitle == true ? MainAxisSize.min : MainAxisSize.max,
        children: [
          if (icon != null) ...[
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: appConfig.flavor == Flavor.grillflow
                      ? const [Colors.orangeAccent, Colors.deepOrange]
                      : appConfig.flavor == Flavor.tracker
                          ? const [Color(0xFF00E5FF), Color(0xFF00B0FF)] // Azul Tecnológico para Guardian
                          : appConfig.flavor == Flavor.flowos
                              ? const [Color(0xFF007788), Color(0xFF00C853)] // Verde FlowOS Admin
                              : const [Colors.purpleAccent, Colors.deepPurple],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 20, color: Colors.white),
            ),
            const SizedBox(width: 12),
          ],
          if (centerTitle == true)
            Flexible(
              child: Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            )
          else
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
      ),
      actions: [
        ...?actions,
      ],
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}
