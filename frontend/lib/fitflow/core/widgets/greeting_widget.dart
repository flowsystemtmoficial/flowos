import 'package:flutter/material.dart';

class GreetingWidget extends StatelessWidget {
  final String? prefix;
  final String? suffix;
  final TextStyle? style;

  const GreetingWidget({
    super.key,
    this.prefix,
    this.suffix,
    this.style,
  });

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Bom dia';
    if (hour < 18) return 'Boa tarde';
    return 'Boa noite';
  }

  @override
  Widget build(BuildContext context) {
    String greeting = _getGreeting();
    if (prefix != null) greeting = '$prefix $greeting';
    if (suffix != null) greeting = '$greeting, $suffix';

    return Text(
      greeting,
      style: style ?? const TextStyle(fontSize: 12, color: Colors.white54),
    );
  }
}
