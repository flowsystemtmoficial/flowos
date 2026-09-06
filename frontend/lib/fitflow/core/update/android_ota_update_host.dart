import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../core/config/app_config.dart';
import 'android_ota_config.dart';
import 'android_ota_update_dialog.dart';

/// Checagem OTA única após o boot (FitFlow APK white-label).
class AndroidOtaUpdateHost extends ConsumerStatefulWidget {
  const AndroidOtaUpdateHost({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AndroidOtaUpdateHost> createState() =>
      _AndroidOtaUpdateHostState();
}

class _AndroidOtaUpdateHostState extends ConsumerState<AndroidOtaUpdateHost> {
  bool _checked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_checked) return;
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final config = ref.read(appConfigProvider);
    if (!AndroidOtaConfig.enabledForFlavor(config.flavor)) return;
    _checked = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _runCheck());
  }

  Future<void> _runCheck() async {
    await Future<void>.delayed(const Duration(seconds: 4));
    if (!mounted) return;
    try {
      await AndroidOtaUpdateDialog.showIfAvailable(context);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Tile para checagem manual (Sobre / Perfil).
class AndroidOtaCheckUpdateTile extends StatelessWidget {
  const AndroidOtaCheckUpdateTile({super.key});

  @override
  Widget build(BuildContext context) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return const SizedBox.shrink();
    }
    if (!AndroidOtaConfig.enabledForFlavor(Flavor.fitflow)) {
      return const SizedBox.shrink();
    }

    return ListTile(
      leading: const Icon(Icons.system_update_alt, color: Color(0xFFFF6D00)),
      title: const Text(
        'Verificar atualizações',
        style: TextStyle(color: Colors.white),
      ),
      subtitle: FutureBuilder<PackageInfo>(
        future: PackageInfo.fromPlatform(),
        builder: (context, snap) {
          final v = snap.data;
          return Text(
            v == null
                ? 'Android · OTA'
                : 'Versão instalada: ${v.version} (${v.buildNumber})',
            style: const TextStyle(color: Color(0xFF8B8F9A), fontSize: 12),
          );
        },
      ),
      onTap: () async {
        final ok = await AndroidOtaUpdateDialog.showIfAvailable(
          context,
          silentOnError: false,
        );
        if (!context.mounted) return;
        if (!ok) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Você já está na versão mais recente.'),
            ),
          );
        }
      },
    );
  }
}
