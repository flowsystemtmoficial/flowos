import 'package:flutter/material.dart';

class NavigationTab {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  const NavigationTab({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });
}

class AdminMenuOption {
  final IconData icon;
  final String title;
  final Color color;
  final VoidCallback onTap;

  const AdminMenuOption({
    required this.icon,
    required this.title,
    required this.color,
    required this.onTap,
  });
}
