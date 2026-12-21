import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/auth/auth_service.dart';
import '../../widgets/common.dart';

class SecurityTab extends ConsumerStatefulWidget {
  const SecurityTab({super.key});

  @override
  ConsumerState<SecurityTab> createState() => _SecurityTabState();
}

class _SecurityTabState extends ConsumerState<SecurityTab> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirmation = TextEditingController();
  final _code = TextEditingController();
  bool _codeSent = false;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_current, _next, _confirmation, _code]) {
      c.dispose();
    }
    super.dispose();
  }

  String get _email => ref.read(currentUserProvider)?.email ?? '';

  Future<void> _forgot() async {
    final ok = await guard(context, () => ref.read(authServiceProvider).forgotPassword(_email),
        success: 'Enviamos um código para $_email.');
    if (ok && mounted) setState(() => _codeSent = true);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final service = ref.read(authServiceProvider);
    final ok = await guard(
      context,
      () => _codeSent
          ? service.resetPassword(_email, _code.text.trim(), _next.text)
          : service.changePassword(
              token: AuthNotifier.currentToken ?? '',
              currentPassword: _current.text,
              newPassword: _next.text,
            ),
      success: 'Senha alterada.',
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (ok) {
        _codeSent = false;
        for (final c in [_current, _next, _confirmation, _code]) {
          c.clear();
        }
      }
    });
  }

  Widget _field(TextEditingController controller, String label,
          {bool obscure = true, String? Function(String?)? validator}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: controller,
          obscureText: obscure,
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
          validator: validator ?? (v) => (v?.isEmpty ?? true) ? 'Obrigatório' : null,
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: PageList(
        children: [
          if (_codeSent)
            _field(_code, 'Código recebido por e-mail', obscure: false)
          else
            _field(_current, 'Senha atual'),
          _field(_next, 'Nova senha', validator: (v) => (v?.length ?? 0) < 6 ? 'Mínimo de 6 caracteres' : null),
          _field(_confirmation, 'Confirmar nova senha', validator: (v) => v == _next.text ? null : 'As senhas não conferem'),
          FilledButton(onPressed: _saving ? null : _save, child: const Text('Alterar senha')),
          TextButton(
            onPressed: _codeSent ? () => setState(() => _codeSent = false) : _forgot,
            child: Text(_codeSent ? 'Usar a senha atual' : 'Esqueci a senha atual'),
          ),
        ],
      ),
    );
  }
}
