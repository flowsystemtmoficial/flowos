import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/config/client_config.dart';
import '../../../core/pwa/pwa_utils.dart';

/// Banner para instalar o PWA no celular (Android) ou instruções no iOS.
class PwaInstallBanner extends StatefulWidget {
  const PwaInstallBanner({super.key});

  @override
  State<PwaInstallBanner> createState() => _PwaInstallBannerState();
}

class _PwaInstallBannerState extends State<PwaInstallBanner> {
  static const _dismissKey = 'fitflow_pwa_install_dismissed';

  bool _visible = false;
  bool _installing = false;
  bool _isIos = false;

  Future<void> _evaluateVisibility() async {
    if (!isMobileWebExperience() || isStandalonePwa()) return;

    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_dismissKey) == true) return;

    if (!mounted) return;
    setState(() {
      _isIos = isIosWeb();
      _visible = isPwaInstallAvailable() || _isIos;
    });
  }

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      _evaluateVisibility();
      Future.delayed(const Duration(seconds: 2), _evaluateVisibility);
    }
  }

  Future<void> _dismiss() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_dismissKey, true);
    if (mounted) setState(() => _visible = false);
  }

  Future<void> _install() async {
    setState(() => _installing = true);
    final outcome = await promptPwaInstall();
    if (!mounted) return;
    setState(() => _installing = false);
    if (outcome == 'accepted') {
      setState(() => _visible = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();

    final appName = ClientConfig.appName;
    final primary = ClientConfig.primaryColor;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Material(
        color: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFF1A1A1E),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: primary.withValues(alpha: 0.35)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.install_mobile, color: primary, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Instale o app $appName',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _isIos
                          ? 'Toque em Compartilhar → Adicionar à Tela de Início para usar como app.'
                          : 'Adicione à tela inicial para abrir em tela cheia, como o APK.',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.7),
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                    if (!_isIos && isPwaInstallAvailable()) ...[
                      const SizedBox(height: 10),
                      FilledButton(
                        onPressed: _installing ? null : _install,
                        style: FilledButton.styleFrom(
                          backgroundColor: primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: _installing
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Instalar app'),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: _dismiss,
                icon: Icon(
                  Icons.close,
                  size: 18,
                  color: Colors.white.withValues(alpha: 0.5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
