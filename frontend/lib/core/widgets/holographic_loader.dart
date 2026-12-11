import 'package:flutter/material.dart';

class HolographicLoader extends StatefulWidget {
  final String text;
  final IconData icon;
  const HolographicLoader({
    super.key,
    this.text = 'INICIALIZANDO...',
    this.icon = Icons.dashboard_customize_rounded,
  });

  @override
  State<HolographicLoader> createState() => _HolographicLoaderState();
}

class _HolographicLoaderState extends State<HolographicLoader> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
    _animation = Tween<double>(begin: 0.25, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primaryColor = theme.primaryColor;
    return Center(
      child: AnimatedBuilder(
        animation: _animation,
        builder: (context, child) {
          return Opacity(
            opacity: _animation.value,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: primaryColor.withValues(alpha: 0.5),
                      width: 2.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: primaryColor.withValues(alpha: 0.25 * _animation.value),
                        blurRadius: 20 * _animation.value,
                        spreadRadius: 2.0 * _animation.value,
                      ),
                    ],
                  ),
                  child: Icon(
                    widget.icon,
                    color: primaryColor,
                    size: 32,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  widget.text,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    color: primaryColor,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
