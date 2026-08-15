import 'package:flutter/material.dart';

class StatusPulseLed extends StatefulWidget {
  final Color color;
  final double size;
  const StatusPulseLed({super.key, this.color = const Color(0xFF00F0FF), this.size = 6});

  @override
  State<StatusPulseLed> createState() => _StatusPulseLedState();
}

class _StatusPulseLedState extends State<StatusPulseLed> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    _animation = Tween<double>(begin: 0.35, end: 1.0).animate(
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
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: widget.color.withValues(alpha: _animation.value),
            boxShadow: [
              BoxShadow(
                color: widget.color.withValues(alpha: 0.55 * _animation.value),
                blurRadius: 6 * _animation.value,
                spreadRadius: 1.0 * _animation.value,
              ),
            ],
          ),
        );
      },
    );
  }
}
