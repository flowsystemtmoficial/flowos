import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../core/config/app_config.dart';
import '../config/client_config.dart';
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
  bool _scheduled = false;

  void _scheduleCheck() {
    if (_scheduled) return;
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final config = ref.read(appConfigProvider);
    final enabled = AndroidOtaConfig.enabledForFlavor(config.flavor);
    // ignore: avoid_print
    print(
      '[AndroidOta] host schedule flavor=${config.flavor} '
      'slug=${ClientConfig.orgSlug} custom=${ClientConfig.isCustomClient} '
      'enabled=$enabled',
    );
    if (!enabled) return;
    _scheduled = true;
    Future<void>.delayed(const Duration(seconds: 4), () async {
      if (!mounted) return;
      // ignore: avoid_print
      print('[AndroidOta] checando update…');
      try {
        await AndroidOtaUpdateDialog.showIfAvailable(context);
      } catch (e, st) {
        // ignore: avoid_print
        print('[AndroidOta] check falhou: $e\n$st');
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scheduleCheck();
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _scheduleCheck());
    return widget.child;
  }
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
