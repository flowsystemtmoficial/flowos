import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';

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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appConfig = ref.watch(appConfigProvider);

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
