import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:flow_os/features/imobgrowth/data/imob_shared_contact.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_crm_widgets.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

const kImobLeadChannels = {
  'ligacao': 'Ligação',
  'indicacao': 'Indicação',
  'plantao': 'Plantão',
  'portal': 'Portal',
  'instagram': 'Instagram',
  'outro': 'Outro',
};

String _digits(String? v) => (v ?? '').replaceAll(RegExp(r'\D'), '');

/// Cadastro de atendimento em página: dados do cliente e dados do atendimento.
class ImobNewLeadScreen extends ConsumerStatefulWidget {
  /// Dados recebidos pelo "Compartilhar" do Android.
  final ImobSharedContact? shared;
  const ImobNewLeadScreen({super.key, this.shared});

  @override
  ConsumerState<ImobNewLeadScreen> createState() => _ImobNewLeadState();
}

class _ImobNewLeadState extends ConsumerState<ImobNewLeadScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _message = TextEditingController();
  String _purpose = 'sale';
  String _channel = 'ligacao';
  String? _propertyId;
  String? _brokerId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final shared = widget.shared;
    if (shared == null) return;
    _name.text = shared.name;
    _phone.text = shared.phone;
    _email.text = shared.email;
    _message.text = shared.message;
    _channel = 'outro';
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _message.dispose();
    super.dispose();
  }

  bool _leaving = false;

  Future<void> _leave() async {
    if (_leaving) return;
    _leaving = true;
    final dirty = _propertyId != null || [_name, _phone, _email, _message].any((c) => c.text.trim().isNotEmpty);
    final ok = !dirty || await imobConfirmDiscard(context);
    _leaving = false;
    if (!ok || !mounted) return;
    context.canPop() ? context.pop() : context.go('/imobgrowth/leads');
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty && _phone.text.trim().isEmpty) {
      imobSnack(context, 'Informe o nome ou o telefone do cliente.', error: true);
      return;
    }
    setState(() => _saving = true);
    var id = '';
    final ok = await imobCrmRun(context, ref, (repo, slug) async {
      id = await repo.createLead({
        'name': _name.text,
        'phone': _phone.text,
        'email': _email.text,
        'message': _message.text,
        'purpose': _purpose,
        'channel': _channel,
        'propertyId': ?_propertyId,
      }, tenantSlug: slug);
    });
    if (!mounted) return;
    if (!ok) {
      setState(() => _saving = false);
      return;
    }
    // O atendimento já existe: falha ao atribuir só avisa, sem criar de novo.
    if (_brokerId != null && id.isNotEmpty) {
      await imobCrmRun(context, ref, (repo, slug) => repo.assignLead(id, _brokerId, tenantSlug: slug));
      if (!mounted) return;
    }
    id.isEmpty ? context.go('/imobgrowth/leads') : context.pushReplacement('/imobgrowth/leads/$id');
  }

  Widget _card(String title, List<Widget> children) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.imob.surface,
          borderRadius: BorderRadius.circular(context.imob.card(20)),
          border: Border.all(color: context.imob.border),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: imobText(16, weight: FontWeight.w800)),
          const SizedBox(height: 12),
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            children[i],
          ],
        ]),
      );

  /// Atendimentos anteriores com o mesmo telefone, do mais recente para o mais antigo.
  Widget? _knownClient(List<ImobLead> leads) {
    final phone = _digits(_phone.text);
    if (phone.length < 8) return null;
    final same = [
      for (final l in leads)
        if (!l.isClick && _digits(l.phone).endsWith(phone)) l,
    ];
    if (same.isEmpty) return null;
    final last = same.first;
    return _card('Cliente já atendido', [
      Text(last.name ?? last.phone ?? '', style: imobText(15, weight: FontWeight.w800)),
      Text('Cliente desde ${imobDateTime(same.last.createdAt)}', style: imobText(12, color: context.imob.textSec)),
      Text(
        'Último atendimento ${imobDateTime(last.createdAt)} · ${ref.watch(imobFunnelProvider).label(last.status)}',
        style: imobText(12, color: context.imob.textSec),
      ),
      OutlinedButton(onPressed: () => context.push('/imobgrowth/leads/${last.id}'), child: const Text('Ficha do cliente')),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final properties = ref.watch(imobPropertiesProvider).valueOrNull ?? const <ImobProperty>[];
    final leads = ref.watch(imobLeadsProvider).valueOrNull ?? const <ImobLead>[];
    final isManager = ref.watch(imobMyTenantProvider).valueOrNull?.isManager ?? false;
    final members = isManager
        ? [
            for (final m in ref.watch(imobTeamProvider).valueOrNull?.members ?? const <ImobMember>[])
              if (m.active) m,
          ]
        : const <ImobMember>[];
    final options = [
      for (final p in properties)
        if (p.purpose == _purpose) p,
    ];
    final known = _knownClient(leads);
    final wide = MediaQuery.sizeOf(context).width >= 900;

    final form = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _card('Dados do cliente', [
        TextField(controller: _name, style: imobText(14), decoration: imobInput(context, 'Nome'), textCapitalization: TextCapitalization.words),
        TextField(
          controller: _phone,
          style: imobText(14),
          decoration: imobInput(context, 'Telefone / WhatsApp'),
          keyboardType: TextInputType.phone,
          onChanged: (_) => setState(() {}),
        ),
        TextField(controller: _email, style: imobText(14), decoration: imobInput(context, 'E-mail'), keyboardType: TextInputType.emailAddress),
      ]),
      _card('Dados do atendimento', [
        SegmentedButton<String>(
          segments: [for (final e in kImobPurposes.entries) ButtonSegment(value: e.key, label: Text(e.value))],
          selected: {_purpose},
          onSelectionChanged: (s) => setState(() {
            _purpose = s.first;
            _propertyId = null;
          }),
        ),
        DropdownButtonFormField<String>(
          initialValue: _channel,
          dropdownColor: context.imob.surfaceAlt,
          style: imobText(14, color: context.imob.text),
          decoration: imobInput(context, 'Origem do atendimento'),
          items: [for (final e in kImobLeadChannels.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
          onChanged: (v) => _channel = v ?? _channel,
        ),
        DropdownButtonFormField<String>(
          // Trocar Venda/Locação muda as opções: recria o campo para limpar a escolha.
          key: ValueKey(_purpose),
          initialValue: _propertyId,
          isExpanded: true,
          dropdownColor: context.imob.surfaceAlt,
          style: imobText(14, color: context.imob.text),
          decoration: imobInput(context, 'Imóvel de interesse (opcional)'),
          items: [
            for (final p in options)
              DropdownMenuItem(value: p.id, child: Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (v) => _propertyId = v,
        ),
        TextField(controller: _message, style: imobText(14), decoration: imobInput(context, 'O que procura'), maxLines: 4, minLines: 2),
        if (members.isNotEmpty)
          DropdownButtonFormField<String>(
            initialValue: _brokerId,
            isExpanded: true,
            dropdownColor: context.imob.surfaceAlt,
            style: imobText(14, color: context.imob.text),
            decoration: imobInput(context, 'Responsável (vazio = você)'),
            items: [for (final m in members) DropdownMenuItem(value: m.userId, child: Text(m.name))],
            onChanged: (v) => _brokerId = v,
          ),
      ]),
      FilledButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'Salvando…' : 'Salvar atendimento')),
    ]);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: imobAppBar('Novo atendimento', leading: IconButton(icon: const Icon(Icons.arrow_back_rounded), onPressed: _leave)),
      body: ImobCentered(
        maxWidth: 1040,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          children: [
            if (wide)
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (known != null) ...[SizedBox(width: 280, child: known), const SizedBox(width: 14)],
                Expanded(child: form),
              ])
            else ...[
              ?known,
              form,
            ],
          ],
        ),
      ),
    ),
    );
  }
}
