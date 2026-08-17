import 'dart:ui';
import 'package:flutter/material.dart';

class ModuleToggleWidget extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  const ModuleToggleWidget({
    super.key,
    required this.selectedIndex,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 140, // Increased width for 3 tabs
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
              final tabWidth = constraints.maxWidth / 3;
              
              Color getActiveColor() {
                if (selectedIndex == 0) return const Color(0xFFFFC107); // Geral (Yellow/Gold)
                if (selectedIndex == 1) return const Color(0xFF00F0FF); // Artes Marciais
                return const Color(0xFFFF3366); // Musculação
              }

              return Stack(
                children: [
                  // Animated Indicator
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                    left: selectedIndex * tabWidth,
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
                        isActive: selectedIndex == 0,
                        activeColor: const Color(0xFFFFC107),
                        onTap: () => onChanged(0),
                      ),
                      _buildImageTab(
                        context: context,
                        imagePath: 'assets/images/martial-art.png',
                        isActive: selectedIndex == 1,
                        activeColor: const Color(0xFF00F0FF),
                        onTap: () => onChanged(1),
                      ),
                      _buildImageTab(
                        context: context,
                        imagePath: 'assets/images/bodybuilding.png',
                        isActive: selectedIndex == 2,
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
