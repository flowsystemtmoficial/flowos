import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../config/app_config.dart';

class FlowBackground extends ConsumerWidget {
  final Widget child;

  const FlowBackground({Key? key, required this.child}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider);

    return Stack(
      children: [
        Positioned.fill(
          child: Image.asset(
            config.flavor == Flavor.grillflow 
                ? 'assets/capas/grillflow/background-grillfolow.png'
                : 'assets/capas/barberflow/background.png',
            fit: BoxFit.cover,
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
