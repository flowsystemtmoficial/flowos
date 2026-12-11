import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/auth/auth_service.dart';

/// Cadastro self-service da primeira revenda (tenant) do AutoFlow.
/// Não faz parte do fluxo padrão de login/onboarding compartilhado —
/// acessada diretamente em `/autoflow/cadastro`.
class AgencySignupScreen extends ConsumerStatefulWidget {
  const AgencySignupScreen({super.key});

  @override
  ConsumerState<AgencySignupScreen> createState() => _AgencySignupScreenState();
}

class _AgencySignupScreenState extends ConsumerState<AgencySignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _agencyNameController = TextEditingController();
  final _subdomainController = TextEditingController();
  bool _saving = false;
  String? _error;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final client = ref.read(convexClientProvider);
      await client.mutation('auth:registerAgencyOwner', {
        'name': _nameController.text.trim(),
        'email': _emailController.text.trim(),
        'phone': _phoneController.text.trim(),
        'password': _passwordController.text,
        'agencyName': _agencyNameController.text.trim(),
        'subdomain': _subdomainController.text.trim().toLowerCase(),
      });

      // Após criar a revenda, autentica pelo fluxo compartilhado (/auth/login)
      // para que authStateProvider/router fiquem consistentes com os demais flavors.
      final authNotifier = ref.read(authStateProvider.notifier);
      await authNotifier.login(_emailController.text.trim(), _passwordController.text);

      if (mounted) context.go('/autoflow/veiculos');
    } catch (e) {
      setState(() => _error = 'Erro ao criar revenda: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Criar minha revenda — AutoFlow')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _agencyNameController,
              decoration: const InputDecoration(labelText: 'Nome da revenda *', border: OutlineInputBorder()),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Obrigatório' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _subdomainController,
              decoration: const InputDecoration(labelText: 'Subdomínio (ex: minharevenda) *', border: OutlineInputBorder()),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Obrigatório' : null,
            ),
            const Divider(height: 32),
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Seu nome *', border: OutlineInputBorder()),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Obrigatório' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _emailController,
              decoration: const InputDecoration(labelText: 'E-mail *', border: OutlineInputBorder()),
              keyboardType: TextInputType.emailAddress,
              validator: (v) => (v == null || !v.contains('@')) ? 'E-mail inválido' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phoneController,
              decoration: const InputDecoration(labelText: 'Telefone', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _passwordController,
              decoration: const InputDecoration(labelText: 'Senha *', border: OutlineInputBorder()),
              obscureText: true,
              validator: (v) => (v == null || v.length < 6) ? 'Mínimo de 6 caracteres' : null,
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: Colors.red)),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _submit,
              child: _saving ? const CircularProgressIndicator() : const Text('Criar revenda e entrar'),
            ),
          ],
        ),
      ),
    );
  }
}
