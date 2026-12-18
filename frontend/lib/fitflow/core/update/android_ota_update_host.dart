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

class _AndroidOtaUpdateHostState extends ConsumerState<AndroidOtaUpdateHost>
    with WidgetsBindingObserver {
  bool _scheduled = false;
  bool _checking = false;
  DateTime _lastCheck = DateTime.fromMillisecondsSinceEpoch(0);
  static const _recheckEvery = Duration(minutes: 10);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Ao voltar para o app, rechecar o feed (com intervalo mínimo e sem
  /// abrir um segundo diálogo enquanto outro check/diálogo está ativo).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !_scheduled || _checking) return;
    if (DateTime.now().difference(_lastCheck) < _recheckEvery) return;
    _runCheck();
  }

  Future<void> _runCheck() async {
    if (!mounted || _checking) return;
    _checking = true;
    _lastCheck = DateTime.now();
    try {
      await AndroidOtaUpdateDialog.showIfAvailable(context);
    } catch (e, st) {
      // ignore: avoid_print
      print('[AndroidOta] check falhou: $e\n$st');
    } finally {
      _checking = false;
      _lastCheck = DateTime.now();
    }
  }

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
      await _runCheck();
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
