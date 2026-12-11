import 'package:flutter/material.dart';

class FloatingCard extends StatefulWidget {
  final Widget child;
  final Duration duration;
  final double offset;
  final double startValue;
  final VoidCallback? onTap;

  const FloatingCard({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 3000),
    this.offset = 8.0,
    this.startValue = 0.0,
    this.onTap,
  });

  @override
  State<FloatingCard> createState() => _FloatingCardState();
}

class _FloatingCardState extends State<FloatingCard> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );

    _animation = Tween<double>(
      begin: -widget.offset,
      end: widget.offset,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeInOut,
      ),
    );

    // Ajusta o valor inicial do controller para dessincronizar as oscilações no grid
    _controller.value = widget.startValue;
    _controller.repeat(reverse: true);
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
        return Transform.translate(
          offset: Offset(0, _animation.value),
          child: widget.onTap != null
              ? InkWell(
                  onTap: widget.onTap,
                  borderRadius: BorderRadius.circular(16),
                  splashColor: const Color(0xFF007788).withValues(alpha: 0.15),
                  highlightColor: const Color(0xFF007788).withValues(alpha: 0.05),
                  child: widget.child,
                )
              : widget.child,
        );
      },
    );
  }
}
