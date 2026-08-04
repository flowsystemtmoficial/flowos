import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../config/app_config.dart';

class FlowBackground extends ConsumerWidget {
  final Widget child;

  const FlowBackground({Key? key, required this.child}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider);

    final backgroundAsset = switch (config.flavor) {
      Flavor.grillflow => 'assets/capas/grillflow/background-grillfolow.png',
      Flavor.tracker    => 'assets/capas/barberflow/background.png',
      _                => 'assets/capas/barberflow/background.png',
    };

    return Stack(
      children: [
        Positioned.fill(
          child: Image.asset(
            backgroundAsset,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => Container(color: Colors.black),
          ),
        ),
        Positioned.fill(
          child: ColoredBox(
            color: const Color(0xFF000000).withOpacity(0.85),
          ),
        ),
        child,
      ],
    );
  }
}
