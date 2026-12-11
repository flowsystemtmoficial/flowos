import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/auth/auth_provider.dart';

class AdminWhatsappNumbersCard extends ConsumerStatefulWidget {
  const AdminWhatsappNumbersCard({super.key});

  @override
  ConsumerState<AdminWhatsappNumbersCard> createState() =>
      _AdminWhatsappNumbersCardState();
}

class _AdminWhatsappNumbersCardState
    extends ConsumerState<AdminWhatsappNumbersCard> {
  Map<String, dynamic>? _data;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final auth = ref.read(authNotifierProvider.notifier).authService;
      final token = await auth.getToken();
      if (token == null) throw Exception('Entre novamente na sua conta.');
      final result = await auth.client.query(
        'communications:getAdminWhatsappNumbers',
        {'token': token},
      );
      if (mounted) setState(() => _data = Map<String, dynamic>.from(result));
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error.toString().replaceFirst('Exception: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save(String operation, Map<String, dynamic> args) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final auth = ref.read(authNotifierProvider.notifier).authService;
      final token = await auth.getToken();
      if (token == null) throw Exception('Entre novamente na sua conta.');
      final result = await auth.client.mutation(operation, {
        ...args,
        'token': token,
      });
      if (mounted) setState(() => _data = Map<String, dynamic>.from(result));
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error.toString().replaceFirst('Exception: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _add() async {
    final phone = TextEditingController(), label = TextEditingController();
    final form = GlobalKey<FormState>();
    final values = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: const Text('Adicionar administrador no WhatsApp'),
        content: SizedBox(
          width: 360,
          child: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Este número poderá consultar alunos, confirmar pagamentos, cadastrar e inativar alunos, e receber os avisos do CT.',
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'WhatsApp com DDD',
                    hintText: '(88) 99999-9999',
                  ),
                  validator: (value) =>
                      RegExp(
                        r'^\d{10,15}$',
                      ).hasMatch((value ?? '').replaceAll(RegExp(r'\D'), ''))
                      ? null
                      : 'Informe um telefone válido com DDD.',
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: label,
                  maxLength: 60,
                  decoration: const InputDecoration(
                    labelText: 'Nome ou descrição (opcional)',
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(dialogContext, {
                  'phone': phone.text,
                  'label': label.text,
                });
              }
            },
            child: const Text('Adicionar'),
          ),
        ],
      ),
    );
    phone.dispose();
    label.dispose();
    if (values != null && mounted) {
      await _save('communications:addAdminWhatsappNumber', values);
    }
  }

  Future<void> _remove(Map<String, dynamic> number) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remover número administrador?'),
        content: Text(
          '+${number['phone']} perderá o acesso administrativo e deixará de receber os avisos do CT.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Manter'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remover'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _save('communications:removeAdminWhatsappNumber', {
        'id': number['id'],
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final numbers = (_data?['numbers'] as List? ?? [])
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'ADMINISTRADORES NO WHATSAPP',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        const Text(
          'Cadastre os números que podem administrar seu CT e receber relatórios e avisos.',
          style: TextStyle(color: Colors.white70),
        ),
        if (_busy)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: LinearProgressIndicator(),
          ),
        if (_data?['primary'] != null)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.verified_user_outlined),
            title: Text('+${_data!['primary']}'),
            subtitle: const Text(
              'Seu número principal · altere em Editar perfil',
            ),
          ),
        for (final number in numbers)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.phone_outlined),
            title: Text('+${number['phone']}'),
            subtitle: Text(
              (number['label'] as String?)?.isNotEmpty == true
                  ? number['label']
                  : 'Número adicional',
            ),
            trailing: IconButton(
              tooltip: 'Remover acesso',
              onPressed: _busy ? null : () => _remove(number),
              icon: const Icon(Icons.delete_outline),
            ),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              _error!,
              style: const TextStyle(color: Colors.orangeAccent),
            ),
          ),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: _busy || _data == null || numbers.length >= 10
                  ? null
                  : _add,
              icon: const Icon(Icons.add),
              label: const Text('Adicionar número'),
            ),
            if (_error != null)
              TextButton(
                onPressed: _busy ? null : _load,
                child: const Text('Tentar novamente'),
              ),
          ],
        ),
      ],
    );
  }
}
