import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class FlowModuleGridCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String eyebrow;
  final String coverPath;
  final VoidCallback onTap;
  final Color accentColor;
  final Color? secondaryColor;
  final bool useOrgBranding;
  final bool isLocked;
  final double coverWidthFactor;

  const FlowModuleGridCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.eyebrow,
    required this.coverPath,
    required this.onTap,
    required this.accentColor,
    this.secondaryColor,
    this.useOrgBranding = false,
    this.isLocked = false,
    this.coverWidthFactor = 0.65,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Opacity(
          opacity: isLocked ? 0.75 : 1,
          child: Material(
            color: const Color(0xFF16161C).withValues(alpha: 0.85),
            child: InkWell(
              onTap: onTap,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Positioned.fill(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FractionallySizedBox(
                        widthFactor: coverWidthFactor,
                        heightFactor: 1,
                        child: ShaderMask(
                          shaderCallback: (rect) => LinearGradient(
                            begin: Alignment.centerRight,
                            end: Alignment.centerLeft,
                            colors: [
                              Colors.black.withValues(alpha: 0.55),
                              Colors.transparent,
                            ],
                          ).createShader(rect),
                          blendMode: BlendMode.dstIn,
                          child: Image.asset(
                            coverPath,
                            fit: BoxFit.cover,
                            width: double.infinity,
                            height: double.infinity,
                            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildEyebrow(),
                        const Spacer(),
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            color: Colors.white60,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEyebrow() {
    final label = isLocked ? '$eyebrow 🔒' : eyebrow;
    final style = GoogleFonts.inter(
      fontSize: 9,
      fontWeight: FontWeight.w800,
      letterSpacing: 1.4,
      color: Colors.white,
    );

    if (isLocked) {
      return Text(label, style: style.copyWith(color: Colors.white38));
    }

    if (useOrgBranding && secondaryColor != null) {
      return ShaderMask(
        shaderCallback: (bounds) => LinearGradient(
          colors: [accentColor, secondaryColor!],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ).createShader(bounds),
        blendMode: BlendMode.srcIn,
        child: Text(label, style: style),
      );
    }

    return Text(label, style: style.copyWith(color: accentColor));
  }
}

/// Calcula o aspect ratio dos cards do Command Center (altura fixa 140).
double flowModuleGridAspectRatio(double screenWidth, {double padding = 20, int crossAxisCount = 1}) {
  const cardHeight = 140.0;
  final totalSpacing = (crossAxisCount - 1) * 16.0;
  final cellWidth = (screenWidth - (padding * 2) - totalSpacing) / crossAxisCount;
  return cellWidth / cardHeight;
}
