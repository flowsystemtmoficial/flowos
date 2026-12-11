import 'package:flutter/material.dart';
import '../../../core/config/client_config.dart';

class LoginHeader extends StatelessWidget {
  const LoginHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Center(
          child: Container(
            width: 100,
            height: 100,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.04),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.1),
                width: 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: ClientConfig.primaryColor.withValues(alpha: 0.2),
                  blurRadius: 24,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: ClientConfig.logoUrl.isNotEmpty
                ? Image.network(
                    ClientConfig.logoUrl,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) => Image.asset(
                      'assets/images/logo-atualizada-padded.png',
                      fit: BoxFit.contain,
                    ),
                  )
                : Image.asset(
                    'assets/images/logo-atualizada-padded.png',
                    fit: BoxFit.contain,
                  ),
          ),
        ),
        const SizedBox(height: 24),
        Center(
          child: ShaderMask(
            shaderCallback: (bounds) => LinearGradient(
              colors: [
                ClientConfig.primaryColor,
                ClientConfig.secondaryColor,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ).createShader(bounds),
            child: Text(
              ClientConfig.appName.toUpperCase(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 38,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                letterSpacing: 3.0,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
