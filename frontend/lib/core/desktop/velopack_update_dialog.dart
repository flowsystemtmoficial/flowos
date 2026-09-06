import 'dart:async';

import 'package:flutter/material.dart';

import 'velopack_api.dart';

/// Diálogo de atualização Velopack (Windows desktop empacotado com `vpk`).
class VelopackUpdateDialog extends StatefulWidget {
  const VelopackUpdateDialog({super.key});

  /// Mostra o fluxo completo se houver update. Retorna true se aplicou.
  static Future<bool> showIfAvailable(BuildContext context) async {
    if (!velopackSupported) return false;
    final available = await velopackIsUpdateAvailable();
    if (!available || !context.mounted) return false;

    final apply = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const VelopackUpdateDialog(),
    );
    return apply == true;
  }

  @override
  State<VelopackUpdateDialog> createState() => _VelopackUpdateDialogState();
}

class _VelopackUpdateDialogState extends State<VelopackUpdateDialog> {
  bool _downloading = false;
  int _progress = 0;
  String? _error;
  StreamSubscription<int>? _sub;

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _startUpdate() async {
    setState(() {
      _downloading = true;
      _error = null;
      _progress = 0;
    });

    try {
      _sub = velopackDownloadProgress().listen((p) {
        if (mounted) setState(() => _progress = p.clamp(0, 100));
      });
      await _sub?.asFuture<void>();
      await velopackUpdateAndRestart();
    } catch (e) {
      if (mounted) {
        setState(() {
          _downloading = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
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
                ? 'Baixando e preparando a atualização…'
                : 'Há uma nova versão do app. Deseja atualizar agora?',
            style: const TextStyle(color: Color(0xFFB0B3BA)),
          ),
          if (_downloading) ...[
            const SizedBox(height: 16),
            LinearProgressIndicator(
              value: _progress > 0 ? _progress / 100.0 : null,
              color: const Color(0xFFFF4500),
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
        if (!_downloading)
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Depois'),
          ),
        if (!_downloading)
          FilledButton(
            onPressed: _startUpdate,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFFF4500),
            ),
            child: const Text('Atualizar agora'),
          ),
      ],
    );
  }
}
