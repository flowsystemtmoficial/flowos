import 'package:flutter/material.dart';

class ContactAvatar extends StatelessWidget {
  final String? url;
  final double radius;
  const ContactAvatar({super.key, this.url, this.radius = 18});

  @override
  Widget build(BuildContext context) => ClipOval(
    child: SizedBox.square(
      dimension: radius * 2,
      child: url?.startsWith('https://') == true
          ? Image.network(
              url!,
              fit: BoxFit.cover,
              webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
              errorBuilder: (_, _, _) => _fallback(),
            )
          : _fallback(),
    ),
  );

  Widget _fallback() => const ColoredBox(
    color: Color(0xFF2A3942),
    child: Icon(Icons.person, color: Color(0xFFBCC9CF)),
  );
}
