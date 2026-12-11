import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

enum HapticType { light, medium, heavy, selection, success, error }

class HapticFeedbackWrapper extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final HapticType type;

  const HapticFeedbackWrapper({
    super.key,
    required this.child,
    this.onTap,
    this.type = HapticType.light,
  });

  void _triggerHaptic() {
    switch (type) {
      case HapticType.light:
        HapticFeedback.lightImpact();
        break;
      case HapticType.medium:
        HapticFeedback.mediumImpact();
        break;
      case HapticType.heavy:
        HapticFeedback.heavyImpact();
        break;
      case HapticType.selection:
        HapticFeedback.selectionClick();
        break;
      case HapticType.success:
        // Success feedback pattern (usually light twice or similar)
        HapticFeedback.lightImpact();
        break;
      case HapticType.error:
        HapticFeedback.heavyImpact();
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        if (onTap != null) {
          _triggerHaptic();
          onTap!();
        }
      },
      child: child,
    );
  }
}
