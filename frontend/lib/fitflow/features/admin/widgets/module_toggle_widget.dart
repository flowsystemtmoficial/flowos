import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flow_os/fitflow/core/auth/fitflow_localization.dart';

class ModuleToggleWidget extends ConsumerWidget {
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  const ModuleToggleWidget({
    super.key,
    required this.selectedIndex,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loc = ref.watch(fitflowLocalizationProvider);
    final isMartial = loc.isMartialArts;

    // Determina o índice visual ativo com base no selectedIndex real
    int visualIndex = 0;
    if (isMartial) {
      visualIndex = selectedIndex == 1 ? 1 : 0;
    } else {
      visualIndex = selectedIndex == 2 ? 1 : 0;
    }

    return Container(
      width: 100, // Reduced width since we only show 2 tabs now per segment
      height: 36,
      decoration: BoxDecoration(
        color: const Color(0xFF111827).withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.1),
          width: 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final tabWidth = constraints.maxWidth / 2;
              
              Color getActiveColor() {
                if (visualIndex == 0) return const Color(0xFFFFC107); // Geral (Yellow/Gold)
                return isMartial ? const Color(0xFF00F0FF) : const Color(0xFFFF3366); // Artes Marciais (Ciano) vs Musculação (Laranja/Rosa)
              }

              return Stack(
                children: [
                  // Animated Indicator
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                    left: visualIndex * tabWidth,
                    top: 0,
                    bottom: 0,
                    width: tabWidth,
                    child: Container(
                      decoration: BoxDecoration(
                        color: getActiveColor().withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: getActiveColor().withValues(alpha: 0.5),
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: getActiveColor().withValues(alpha: 0.2),
                            blurRadius: 12,
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Tabs
                  Row(
                    children: [
                      _buildTab(
                        context: context,
                        icon: Icons.dashboard_outlined,
                        isActive: visualIndex == 0,
                        activeColor: const Color(0xFFFFC107),
                        onTap: () => onChanged(0),
                      ),
                      if (isMartial)
                        _buildImageTab(
                          context: context,
                          imagePath: 'assets/images/martial-art.png',
                          isActive: visualIndex == 1,
                          activeColor: const Color(0xFF00F0FF),
                          onTap: () => onChanged(1),
                        )
                      else
                        _buildImageTab(
                          context: context,
                          imagePath: 'assets/images/bodybuilding.png',
                          isActive: visualIndex == 1,
                          activeColor: const Color(0xFFFF3366),
                          onTap: () => onChanged(2),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildTab({
    required BuildContext context,
    required IconData icon,
    required bool isActive,
    required Color activeColor,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Center(
          child: Icon(
            icon,
            size: 18,
            color: isActive ? activeColor : Colors.white54,
          ),
        ),
      ),
    );
  }

  Widget _buildImageTab({
    required BuildContext context,
    required String imagePath,
    required bool isActive,
    required Color activeColor,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Center(
          child: Image.asset(
            imagePath,
            width: 18,
            height: 18,
            color: isActive ? activeColor : Colors.white54,
          ),
        ),
      ),
    );
  }
}
