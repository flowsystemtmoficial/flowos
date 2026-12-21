import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/auth_service.dart';
import '../data/autoflow_providers.dart';
import '../data/models.dart';
import '../widgets/common.dart';

/// Primeiro acesso de um administrador convidado (rota pública).
class InviteScreen extends ConsumerStatefulWidget {
  const InviteScreen({super.key, this.token});
  final String? token;

  @override
  ConsumerState<InviteScreen> createState() => _InviteScreenState();
}

class _InviteScreenState extends ConsumerState<InviteScreen> {
  late final _token = TextEditingController(text: widget.token);
  final _name = TextEditingController();
  final _password = TextEditingController();
  Json? _invite;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.token != null) WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    _token.dispose();
    _name.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    setState(() => _busy = true);
    await guard(context, () async {
      final res = await ref.read(autoflowApiProvider).query('autoflow:invitation', {'token': _token.text.trim()});
      if (res == null) throw Exception('Convite inválido ou expirado.');
      if (mounted) setState(() => _invite = asJson(res));
    });
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _accept() async {
    setState(() => _busy = true);
    await guard(context, () async {
      final res = asJson(await ref.read(autoflowApiProvider).run('autoflow:acceptInvite', {
        'token': _token.text.trim(),
        'name': _name.text.trim(),
        'password': _password.text,
      }));
      await ref.read(authStateProvider.notifier).login(res['email'] as String, _password.text);
      if (mounted) context.go('/autoflow/inicio');
    });
    if (mounted) setState(() => _busy = false);
  }

  Widget _field(TextEditingController controller, String label, {bool obscure = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: controller,
          obscureText: obscure,
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final invite = _invite;
    final hasAccount = invite?['hasAccount'] == true;
    return Scaffold(
      appBar: AppBar(title: const Text('Convite')),
      body: PageList(
        children: [
          if (invite == null) ...[
            _field(_token, 'Código do convite'),
            FilledButton(onPressed: _busy ? null : _check, child: const Text('Continuar')),
          ] else ...[
            Text('Você foi convidado para administrar ${invite['agencyName']}.'),
            Text(invite['email'] as String),
            const SizedBox(height: 16),
            _field(_name, 'Seu nome'),
            _field(_password, hasAccount ? 'Senha da sua conta' : 'Crie uma senha', obscure: true),
            FilledButton(onPressed: _busy ? null : _accept, child: const Text('Aceitar convite')),
          ],
        ],
      ),
    );
  }
}
