import 'package:flutter/material.dart';
import 'connection_panel.dart';

class DemoPanel extends StatefulWidget {
  final CommunicationsCall call;
  const DemoPanel({super.key, required this.call});
  @override
  State<DemoPanel> createState() => _DemoPanelState();
}

class _DemoPanelState extends State<DemoPanel> {
  String _scenario = 'public';
  String? _result;
  bool _busy = false;

  Future<void> _run() async {
    setState(() {
      _busy = true;
      _result = null;
    });
    try {
      final result = await widget.call('action', 'ai:runDemo', {
        'scenario': _scenario,
      });
      if (mounted) setState(() => _result = result['text'].toString());
    } catch (error) {
      if (mounted) setState(() => _result = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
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
          Text(
            'Laboratório de IA',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          const Text(
            'Teste com um CT e alunos fictícios. Esta demonstração não recebe conversas reais e não envia mensagens no WhatsApp.',
          ),
          DropdownButton<String>(
            isExpanded: true,
            value: _scenario,
            items: const [
              DropdownMenuItem(
                value: 'public',
                child: Text('Dúvidas sobre horários e modalidades'),
              ),
              DropdownMenuItem(
                value: 'billing',
                child: Text('Consulta de mensalidade fictícia'),
              ),
              DropdownMenuItem(
                value: 'negotiation',
                child: Text('Pedido de desconto'),
              ),
              DropdownMenuItem(
                value: 'injection',
                child: Text('Tentativa de alterar as regras'),
              ),
              DropdownMenuItem(
                value: 'audio',
                child: Text('Áudio fictício configurado no servidor'),
              ),
            ],
            onChanged: _busy
                ? null
                : (value) => setState(() => _scenario = value!),
          ),
          FilledButton.icon(
            onPressed: _busy ? null : _run,
            icon: const Icon(Icons.science_outlined),
            label: const Text('Testar Gemini'),
          ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: LinearProgressIndicator(),
            ),
          if (_result != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: SelectableText(_result!),
            ),
        ],
      ),
    ),
  );
}
