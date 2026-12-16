import 'package:flutter/material.dart';

import '../../../core/router/router.dart' as core_router;
import '../router/fitflow_navigator_key.dart';
import 'android_ota_service.dart';

/// Diálogo OTA Android (APK sideload white-label).
class AndroidOtaUpdateDialog extends StatefulWidget {
  const AndroidOtaUpdateDialog({super.key, required this.release});

  final AndroidOtaRelease release;

  /// Contexto com Navigator (MaterialApp.builder fica ACIMA do Navigator).
  static BuildContext? _navigatorContext(BuildContext fallback) {
    final fromKey = rootNavigatorKey.currentContext;
    if (fromKey != null && fromKey.mounted) return fromKey;
    // Apps que usam o roteador central (ex.: ImobGrowth).
    final fromCore = core_router.rootNavigatorKey.currentContext;
    if (fromCore != null && fromCore.mounted) return fromCore;
    if (Navigator.maybeOf(fallback, rootNavigator: true) != null) {
      return fallback;
    }
    return null;
  }

  /// Retorna true se o fluxo de update foi iniciado com sucesso.
  static Future<bool> showIfAvailable(
    BuildContext context, {
    bool silentOnError = true,
  }) async {
    if (!AndroidOtaService.isSupported) return false;

    AndroidOtaRelease? release;
    try {
      release = await AndroidOtaService.fetchAvailableUpdate();
    } catch (e, st) {
      // ignore: avoid_print
      print('[AndroidOta] fetch falhou: $e\n$st');
      final messengerCtx = _navigatorContext(context) ?? context;
      if (!silentOnError && messengerCtx.mounted) {
        ScaffoldMessenger.maybeOf(messengerCtx)?.showSnackBar(
          const SnackBar(
            content: Text('Não foi possível verificar atualizações.'),
          ),
        );
      }
      return false;
    }

    if (release == null) {
      // ignore: avoid_print
      print('[AndroidOta] sem update (já atualizado ou feed ausente)');
      return false;
    }

    final dialogContext = _navigatorContext(context);
    if (dialogContext == null || !dialogContext.mounted) {
      // ignore: avoid_print
      print('[AndroidOta] Navigator indisponível para showDialog');
      return false;
    }

    final update = release;
    final force = update.force;
    // ignore: avoid_print
    print(
      '[AndroidOta] oferecendo ${update.versionName} (${update.versionCode})',
    );
    final applied = await showDialog<bool>(
      context: dialogContext,
      useRootNavigator: true,
      barrierDismissible: !force,
      builder: (ctx) => PopScope(
        canPop: !force,
        child: AndroidOtaUpdateDialog(release: update),
      ),
    );
    return applied == true;
  }

  @override
  State<AndroidOtaUpdateDialog> createState() => _AndroidOtaUpdateDialogState();
}

class _AndroidOtaUpdateDialogState extends State<AndroidOtaUpdateDialog> {
  bool _downloading = false;
  int _progress = 0;
  String? _error;

  Future<void> _startUpdate() async {
    setState(() {
      _downloading = true;
      _error = null;
      _progress = 0;
    });

    try {
      final path = await AndroidOtaService.downloadApk(
        widget.release,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      await AndroidOtaService.installApk(path);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _downloading = false;
          _error = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.release;
    return AlertDialog(
      backgroundColor: const Color(0xFF12141A),
      title: const Text(
        'Atualização disponível',
        style: TextStyle(color: Colors.white),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _downloading
                ? 'Baixando a nova versão…'
                : 'Nova versão: ${r.versionName} (${r.versionCode})\n\n'
                    'Deseja baixar e instalar agora?',
            style: const TextStyle(color: Color(0xFFB0B3BA)),
          ),
          if (_downloading) ...[
            const SizedBox(height: 16),
            LinearProgressIndicator(
              value: _progress > 0 ? _progress / 100.0 : null,
              color: const Color(0xFFFF6D00),
              backgroundColor: const Color(0xFF2A2D36),
            ),
            const SizedBox(height: 8),
            Text(
              '$_progress%',
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: const TextStyle(color: Color(0xFFFF6B6B), fontSize: 12),
            ),
          ],
        ],
      ),
      actions: [
        if (!_downloading && !r.force)
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Depois'),
          ),
        if (!_downloading)
          FilledButton(
            onPressed: _startUpdate,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFFF6D00),
            ),
            child: Text(_error == null ? 'Atualizar agora' : 'Tentar de novo'),
          ),
      ],
    );
  }
}
