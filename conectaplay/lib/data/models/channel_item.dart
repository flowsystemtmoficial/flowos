import 'package:flutter/material.dart';

class ChannelItem {
  const ChannelItem({
    required this.id,
    required this.number,
    required this.name,
    required this.category,
    required this.description,
    required this.currentProgram,
    required this.streamUrl,
    required this.icon,
    required this.accentColors,
    this.isDemoOnly = true,
  });

  final String id;
  final String number;
  final String name;
  final String category;
  final String description;
  final String currentProgram;
  final String streamUrl;
  final IconData icon;
  final List<Color> accentColors;
  final bool isDemoOnly;
}
