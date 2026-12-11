import 'dart:convert';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

typedef CommunicationsCall =
    Future<dynamic> Function(
      String method,
      String path,
      Map<String, dynamic> args,
    );

class ConnectionPanel extends StatefulWidget {
  final Map<String, dynamic> config;
  final CommunicationsCall call;
  final Future<void> Function() onChanged;
  const ConnectionPanel({
    super.key,
    required this.config,
    required this.call,
    required this.onChanged,
  });
  @override
  State<ConnectionPanel> createState() => _ConnectionPanelState();
}

class _ConnectionPanelState extends State<ConnectionPanel> {
  bool _busy = false;
  String? _error;
  Map<String, dynamic>? _qr;
  Timer? _qrTimer;
  bool _refreshingQr = false;
  String? _connectionMessage;
  bool get _connected => (_qr?['state'] ?? widget.config['state']) == 'open';

  Future<void> _refreshQr() async {
    if (_busy || _refreshingQr || !mounted) return;
    _refreshingQr = true;
    try {
      final result = Map<String, dynamic>.from(
        await widget.call('action', 'communications:getConnectionQr', {}),
      );
      if (!mounted) return;
      if (result['state'] == 'open') {
        _qrTimer?.cancel();
        setState(() {
          _qr = null;
          _connectionMessage = 'WhatsApp conectado.';
        });
        await widget.onChanged();
      } else if (result['code'] != null || result['base64'] != null) {
        setState(() => _qr = result);
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      _refreshingQr = false;
    }
  }

  @override
  void dispose() {
    _qrTimer?.cancel();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() operation) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await operation();
      await widget.onChanged();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save([Map<String, dynamic> changes = const {}]) =>
      _run(() async {
        await widget.call('mutation', 'communications:updateConfig', {
          ...changes,
        });
      });

  Widget _qrImage() {
    if (_qr?['code'] != null) {
      return QrImageView(
        data: '${_qr!['code']}',
        size: 220,
        backgroundColor: Colors.white,
      );
    }
    final encoded = _qr?['base64']?.toString();
    if (encoded == null) {
      return const Text(
        'Conexão solicitada. Atualize o QR Code se necessário.',
      );
    }
    try {
      return Image.memory(
        base64Decode(encoded.split(',').last),
        width: 220,
        height: 220,
        errorBuilder: (_, _, _) =>
            const Text('QR Code inválido. Solicite novamente.'),
      );
    } catch (_) {
      return const Text('QR Code inválido. Solicite novamente.');
    }
  }

  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white.withValues(alpha: .06),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('WhatsApp do CT', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(_connected ? 'Conectado' : 'Aguardando conexão'),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _busy
                ? null
                : () => _run(() async {
                    final replace = _connected;
                    _qrTimer?.cancel();
                    final result = await widget.call(
                      'action',
                      'communications:connect',
                      {'replaceConnection': replace},
                    );
                    if (mounted) {
                      setState(() {
                        _qr = Map<String, dynamic>.from(result);
                        _connectionMessage = _qr?['message']?.toString();
                      });
                      _qrTimer?.cancel();
                      if (!_connected) {
                        _qrTimer = Timer.periodic(
                          const Duration(seconds: 5),
                          (_) => _refreshQr(),
                        );
                      }
                    }
                  }),
            icon: const Icon(Icons.qr_code),
            label: Text(
              _busy
                  ? 'Aguarde…'
                  : _connected
                  ? 'Trocar WhatsApp'
                  : 'Conectar / atualizar QR Code',
            ),
          ),
          if (_connectionMessage != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_connectionMessage!),
            ),
          if (_qr != null && !_connected)
            Padding(padding: const EdgeInsets.all(12), child: _qrImage()),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Atendimento ativo'),
            value: widget.config['enabled'] == true,
            onChanged: _busy ? null : (value) => _save({'enabled': value}),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Lembretes de mensalidade'),
            subtitle: const Text(
              'Às 9h: mensalidades pendentes e atrasadas, sem autorização individual. Novo lembrete a cada três dias de atraso. Pedidos de parada são respeitados.',
            ),
            value: widget.config['billingEnabled'] == true,
            onChanged: _busy
                ? null
                : (value) => _save({'billingEnabled': value}),
          ),
          if (_busy) const LinearProgressIndicator(),
          if (_error != null)
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
      ),
    ),
  );
}
