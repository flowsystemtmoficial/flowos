import 'package:flutter/material.dart';

class FlowAppBarTitle extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Color> gradientColors;

  const FlowAppBarTitle({
    super.key,
    required this.title,
    required this.icon,
    this.gradientColors = const [Colors.purpleAccent, Colors.deepPurple],
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: gradientColors,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 20, color: Colors.white),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
