import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:flow_os/features/imobgrowth/data/imob_agreements.dart';
import 'package:flow_os/features/imobgrowth/data/imob_deals.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

/// Proprietário, captador e comissão do imóvel. Nada disso aparece no site.
Future<void> showImobOwnerSheet(BuildContext context, WidgetRef ref, String propertyId) async {
  final ImobOwner owner;
  try {
    owner = await ref.read(imobDealsRepositoryProvider).getOwner(propertyId);
  } catch (e) {
    if (context.mounted) imobSnack(context, '$e'.replaceFirst('Exception: ', ''), error: true);
    return;
  }
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.imob.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
        child: SingleChildScrollView(child: _OwnerForm(propertyId: propertyId, owner: owner)),
      ),
    ),
  );
}

class _OwnerForm extends ConsumerStatefulWidget {
  final String propertyId;
  final ImobOwner owner;
  const _OwnerForm({required this.propertyId, required this.owner});

  @override
  ConsumerState<_OwnerForm> createState() => _OwnerFormState();
}

class _OwnerFormState extends ConsumerState<_OwnerForm> {
  late final _name = TextEditingController(text: widget.owner.name);
  late final _phone = TextEditingController(text: widget.owner.phone);
  late final _email = TextEditingController(text: widget.owner.email);
  late final _commission = TextEditingController(text: widget.owner.commissionPercent);
  late final _notes = TextEditingController(text: widget.owner.notes);
  late String _captor = widget.owner.captorId;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _commission, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save(bool isManager) async {
    setState(() => _saving = true);
    try {
      await ref.read(imobDealsRepositoryProvider).saveOwner({
        'propertyId': widget.propertyId,
        'ownerName': _name.text,
        'ownerPhone': _phone.text,
        'ownerEmail': _email.text,
        'notes': _notes.text,
        if (isManager) 'captorId': _captor,
        if (isManager) 'commissionPercent': _commission.text,
      });
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      imobSnack(context, '$e'.replaceFirst('Exception: ', ''), error: true);
    }
  }

  /// Usa o proprietário já salvo. Sai da edição do imóvel, por isso pergunta antes.
  Future<void> _authorization() async {
    final router = GoRouter.of(context);
    if (!await imobConfirmDiscard(context) || !mounted) return;
    Navigator.pop(context);
    router.go(agreementNewPath('intermediation', propertyId: widget.propertyId));
  }

  Widget _field(TextEditingController c, String label, {TextInputType? type, String? suffix, int maxLines = 1}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: c,
          style: imobText(14),
          keyboardType: type,
          maxLines: maxLines,
          decoration: imobInput(context, label, suffix: suffix),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final isManager = ref.watch(imobMyTenantProvider).valueOrNull?.isManager ?? false;
    final members = isManager ? ref.watch(imobTeamProvider).valueOrNull?.members ?? const <ImobMember>[] : const <ImobMember>[];
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Proprietário e captação', style: imobText(18, weight: FontWeight.w900)),
      Text('Só você vê: não aparece no site.', style: imobText(12, color: context.imob.textSec)),
      const SizedBox(height: 14),
      _field(_name, 'Nome do proprietário'),
      _field(_phone, 'Telefone', type: TextInputType.phone),
      _field(_email, 'E-mail', type: TextInputType.emailAddress),
      if (isManager) ...[
        if (members.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: DropdownButtonFormField<String>(
              key: ValueKey(members.length),
              initialValue: members.any((m) => m.userId == _captor) ? _captor : '',
              isExpanded: true,
              dropdownColor: context.imob.surfaceAlt,
              style: imobText(14),
              decoration: imobInput(context, 'Captador'),
              items: [
                const DropdownMenuItem(value: '', child: Text('Não informado')),
                for (final m in members) DropdownMenuItem(value: m.userId, child: Text(m.name)),
              ],
              onChanged: (v) => _captor = v ?? '',
            ),
          ),
        _field(_commission, 'Comissão combinada', suffix: '%', type: TextInputType.number),
      ],
      _field(_notes, 'Observações (chaves, exclusividade)', maxLines: 3),
      const SizedBox(height: 6),
      FilledButton(onPressed: _saving ? null : () => _save(isManager), child: Text(_saving ? 'Salvando…' : 'Salvar')),
      TextButton(onPressed: _saving ? null : _authorization, child: const Text('Gerar autorização de intermediação')),
    ]);
  }
}
