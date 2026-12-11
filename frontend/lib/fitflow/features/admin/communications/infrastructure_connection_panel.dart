import 'package:flutter/material.dart';
import 'connection_panel.dart' show CommunicationsCall;

class InfrastructureConnectionPanel extends StatefulWidget {
  final CommunicationsCall call;
  const InfrastructureConnectionPanel({super.key, required this.call});
  @override
  State<InfrastructureConnectionPanel> createState() =>
      _InfrastructureConnectionPanelState();
}

class _InfrastructureConnectionPanelState
    extends State<InfrastructureConnectionPanel> {
  final code = TextEditingController();
  List<dynamic> connections = [];
  Map<String, dynamic>? preview;
  String? error, notice;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    code.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final result = await widget.call(
        'query',
        'fitflow:listInfrastructureConnections',
        {},
      );
      if (mounted) setState(() => connections = result as List);
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    }
  }

  Future<void> run(Future<void> Function() action) async {
    setState(() {
      busy = true;
      error = null;
      notice = null;
    });
    try {
      await action();
      await load();
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> revoke(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Revogar a conexão?'),
        content: const Text(
          'A infraestrutura perderá acesso e sua cópia dos dados será excluída. Os dados do CT continuam no FitFlow.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Voltar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Revogar'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await run(() async {
        await widget.call(
          'mutation',
          'fitflow:revokeInfrastructureConnection',
          {'id': id},
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Dados e infraestrutura',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        const Text(
          'Conecte este CT a uma infraestrutura do Triforce Business. Serão compartilhados dados comerciais, alunos, presenças e histórico dos canais. Essa autorização não ativa IA nem permite alterar pagamentos.',
        ),
        TextField(
          controller: code,
          maxLength: 32,
          onChanged: (_) => setState(() => preview = null),
          decoration: const InputDecoration(
            labelText: 'Código gerado na infraestrutura',
          ),
        ),
        OutlinedButton(
          onPressed: busy
              ? null
              : () => run(() async {
                  final result = await widget.call(
                    'query',
                    'fitflow:previewInfrastructureConnection',
                    {'code': code.text.trim()},
                  );
                  if (mounted) {
                    setState(
                      () => preview = Map<String, dynamic>.from(result as Map),
                    );
                  }
                }),
          child: const Text('Conferir destino'),
        ),
        if (preview != null) ...[
          Text(
            'Infraestrutura: ${preview!['infrastructureName']}\nConta responsável: ${preview!['ownerEmail']}',
          ),
          FilledButton(
            onPressed: busy
                ? null
                : () => run(() async {
                    await widget.call(
                      'mutation',
                      'fitflow:approveInfrastructureConnection',
                      {'code': code.text.trim()},
                    );
                    if (mounted) {
                      setState(() {
                        preview = null;
                        code.clear();
                        notice =
                            'Conexão autorizada. A primeira importação será feita em segundo plano.';
                      });
                    }
                  }),
            child: const Text('Autorizar acesso aos dados deste CT'),
          ),
        ],
        if (error != null)
          Text(error!, style: const TextStyle(color: Colors.orangeAccent)),
        if (notice != null) Text(notice!),
        const SizedBox(height: 18),
        const Text('Infraestruturas autorizadas'),
        if (connections.isEmpty)
          const Text('Nenhuma infraestrutura conectada.'),
        for (final item in connections)
          ListTile(
            title: Text('${item['infrastructure_name']}'),
            subtitle: Text(
              '${item['owner_email']}\n${item['active'] == true ? 'Autorizada' : 'Desativada'}',
            ),
            trailing: TextButton(
              onPressed: busy ? null : () => revoke(item['id'].toString()),
              child: const Text('Revogar'),
            ),
          ),
        if (busy) const LinearProgressIndicator(),
      ],
    ),
  );
}
