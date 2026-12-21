import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/auth/auth_service.dart';
import '../../data/autoflow_providers.dart';
import '../../data/models.dart';
import '../../widgets/common.dart';

class ProfileTab extends ConsumerWidget {
  const ProfileTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncView(
        ref.watch(autoflowProfileProvider),
        builder: (profile) => _ProfileForm(user: asJson(profile['user']), agency: asJson(profile['agency'])),
      );
}

class _ProfileForm extends ConsumerStatefulWidget {
  const _ProfileForm({required this.user, required this.agency});
  final Json user;
  final Json agency;

  @override
  ConsumerState<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<_ProfileForm> {
  late final _name = TextEditingController(text: widget.user['name'] as String?);
  late final _agencyName = TextEditingController(text: widget.agency['name'] as String?);
  late final _phone = TextEditingController(text: widget.agency['phone'] as String?);
  bool _saving = false;

  bool get _isAdmin => widget.user['role'] == 'admin';

  @override
  void dispose() {
    _name.dispose();
    _agencyName.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final api = ref.read(autoflowApiProvider);
    await guard(context, () async {
      await api.run('autoflow:updateProfile', {'name': _name.text.trim()});
      if (_isAdmin) await api.run('agencies:update', {'name': _agencyName.text.trim(), 'phone': _phone.text.trim()});
    }, success: 'Dados salvos.');
    if (mounted) setState(() => _saving = false);
  }

  Future<void> _upload(String path, String field) async {
    final id = await pickAndUpload(context, ref);
    if (id == null || !mounted) return;
    await guard(context, () => ref.read(autoflowApiProvider).run(path, {field: id}), success: 'Imagem atualizada.');
  }

  Widget _field(TextEditingController controller, String label) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: controller,
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return PageList(
      children: [
        Center(
          child: InkWell(
            onTap: () => _upload('autoflow:updateProfile', 'avatar'),
            child: RemotePhoto(widget.user['avatarUrl'] as String?, width: 96, height: 96, radius: 48, icon: Icons.person),
          ),
        ),
        TextButton(onPressed: () => _upload('autoflow:updateProfile', 'avatar'), child: const Text('Trocar foto')),
        Text(widget.user['email'] as String? ?? '', textAlign: TextAlign.center),
        const SizedBox(height: 16),
        _field(_name, 'Seu nome'),
        if (_isAdmin) ...[
          _field(_agencyName, 'Nome da revenda'),
          _field(_phone, 'Telefone da revenda'),
          Text('Imagem de fundo do Resumo', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          RemotePhoto(widget.agency['bannerImageUrl'] as String?, height: 120, width: double.infinity, icon: Icons.image),
          Wrap(
            spacing: 8,
            children: [
              TextButton(onPressed: () => _upload('agencies:update', 'bannerUrl'), child: const Text('Enviar imagem')),
              if (widget.agency['bannerImageUrl'] != null)
                TextButton(
                  onPressed: () => guard(
                      context, () => ref.read(autoflowApiProvider).run('agencies:update', {'bannerUrl': ''})),
                  child: const Text('Remover'),
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        FilledButton(onPressed: _saving ? null : _save, child: const Text('Salvar')),
        const Divider(height: 32),
        ListTile(
          leading: const Icon(Icons.description_outlined),
          title: const Text('Termos de uso'),
          onTap: () => context.push('/autoflow/termos'),
        ),
        ListTile(
          leading: const Icon(Icons.privacy_tip_outlined),
          title: const Text('Política de privacidade'),
          onTap: () => context.push('/autoflow/privacidade'),
        ),
        OutlinedButton.icon(
          onPressed: () => ref.read(authStateProvider.notifier).logout(),
          icon: const Icon(Icons.logout),
          label: const Text('Sair'),
        ),
      ],
    );
  }
}
