import 'package:flutter/material.dart';
import 'connection_panel.dart';

class ConsentPanel extends StatefulWidget {
  final CommunicationsCall call;
  const ConsentPanel({super.key, required this.call});
  @override
  State<ConsentPanel> createState() => _ConsentPanelState();
}

class _ConsentPanelState extends State<ConsentPanel> {
  final _search = TextEditingController();
  final _source = TextEditingController();
  List<Map<String, dynamic>> _members = [];
  String? _selected;
  String? _notice;
  bool _attested = false;
  bool _busy = false;

  @override
  void dispose() {
    _search.dispose();
    _source.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      final results =
          await widget.call('query', 'communications:listBillingContacts', {
                'search': _search.text,
              })
              as List;
      if (mounted) {
        setState(() {
          _members = results
              .map((item) => Map<String, dynamic>.from(item))
              .toList();
          _selected = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _notice = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    final member = _members.firstWhere((item) => item['id'] == _selected);
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      await widget.call('mutation', 'communications:recordConsent', {
        'memberId': member['id'],
        'phone': member['phone'],
        'source': _source.text,
        'attested': _attested,
      });
      if (mounted) {
        setState(() {
          _notice =
              'Autorização registrada. Pedidos de parada continuam respeitados.';
          _attested = false;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _notice = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white.withValues(alpha: .06),
    child: ExpansionTile(
      title: const Text('Autorizações para cobrança'),
      subtitle: const Text('Registre somente autorizações recebidas do aluno.'),
      childrenPadding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _search,
          decoration: const InputDecoration(
            labelText: 'Buscar aluno por nome ou telefone',
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: _busy ? null : _load,
          child: const Text('Buscar alunos'),
        ),
        if (_members.isNotEmpty)
          DropdownButton<String>(
            isExpanded: true,
            value: _selected,
            hint: const Text('Escolha o aluno'),
            items: _members
                .map(
                  (member) => DropdownMenuItem(
                    value: member['id'] as String,
                    child: Text(
                      '${member['name']} · ${member['optedOut'] == true
                          ? 'pediu para parar'
                          : member['consentAt'] != null
                          ? 'autorizado'
                          : member['phone'] ?? 'sem telefone'}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
                .toList(),
            onChanged: _busy
                ? null
                : (value) => setState(() => _selected = value),
          ),
        TextField(
          controller: _source,
          decoration: const InputDecoration(
            labelText: 'Origem e data da autorização',
          ),
          maxLength: 500,
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text(
            'Confirmo que o aluno autorizou mensagens de cobrança.',
          ),
          value: _attested,
          onChanged: _busy
              ? null
              : (value) => setState(() => _attested = value == true),
        ),
        FilledButton(
          onPressed: _busy || !_attested || _selected == null ? null : _save,
          child: const Text('Registrar autorização'),
        ),
        if (_notice != null)
          Padding(padding: const EdgeInsets.all(8), child: Text(_notice!)),
      ],
    ),
  );
}
