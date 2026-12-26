import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:flow_os/features/imobgrowth/data/imob_agreements.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

class _SignerFields {
  final TextEditingController role, name, document, phone, email;

  _SignerFields([AgreementSigner? s])
      : role = TextEditingController(text: s?.role),
        name = TextEditingController(text: s?.name),
        document = TextEditingController(text: s?.document),
        phone = TextEditingController(text: s?.phone),
        email = TextEditingController(text: s?.email);

  AgreementSigner get value => AgreementSigner(
      role: role.text, name: name.text, document: document.text, phone: phone.text, email: email.text);

  void dispose() {
    for (final c in [role, name, document, phone, email]) {
      c.dispose();
    }
  }
}

/// Cria ou edita um rascunho. Vindo de uma tela de origem, o texto já chega preenchido.
class ImobAgreementFormScreen extends ConsumerStatefulWidget {
  /// Preenchido na edição de um rascunho.
  final String? agreementId;
  final AgreementSource source;
  const ImobAgreementFormScreen({super.key, this.agreementId, required this.source});

  @override
  ConsumerState<ImobAgreementFormScreen> createState() => _ImobAgreementFormScreenState();
}

class _ImobAgreementFormScreenState extends ConsumerState<ImobAgreementFormScreen> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  final List<_SignerFields> _signers = [];
  late String _kind = widget.source.kind;
  AgreementDraft? _draft;
  String? _id;
  Object? _error;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _id = widget.agreementId;
    _load();
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    for (final s in _signers) {
      s.dispose();
    }
    super.dispose();
  }

  void _fill(String title, String body, List<AgreementSigner> signers) {
    _title.text = title;
    _body.text = body;
    for (final s in _signers) {
      s.dispose();
    }
    _signers
      ..clear()
      ..addAll([for (final s in signers) _SignerFields(s)]);
    if (_signers.isEmpty) _signers.add(_SignerFields());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(imobAgreementRepositoryProvider);
      if (widget.agreementId != null) {
        final a = await repo.get(widget.agreementId!);
        if (!mounted) return;
        _kind = a.kind;
        _fill(a.title, a.body, a.signers);
      } else {
        final draft = await repo.draft((
          kind: _kind,
          rentContractId: widget.source.rentContractId,
          propertyId: widget.source.propertyId,
          proposalId: widget.source.proposalId,
        ));
        if (!mounted) return;
        _draft = draft;
        _fill(draft.title, draft.body, draft.signers);
      }
    } catch (e) {
      _error = e;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _changeKind(String kind) async {
    if (kind == _kind) return;
    if (_body.text.trim().isNotEmpty && !await imobConfirmDiscard(context)) return;
    _kind = kind;
    await _load();
  }

  Future<void> _save({required bool send}) async {
    setState(() => _saving = true);
    final repo = ref.read(imobAgreementRepositoryProvider);
    try {
      _id = await repo.save({
        'id': ?_id,
        'kind': _kind,
        'title': _title.text,
        'body': _body.text,
        'signers': [for (final s in _signers) s.value.toJson()],
        'propertyId': ?_draft?.propertyId,
        'leadId': ?_draft?.leadId,
        'rentContractId': ?_draft?.rentContractId,
        'proposalId': ?_draft?.proposalId,
      });
      if (send) await repo.send(_id!);
      ref.invalidate(imobAgreementsProvider);
      ref.invalidate(imobAgreementProvider(_id!));
      if (!mounted) return;
      imobSnack(context, send ? 'Pronto. Agora envie o link de cada pessoa.' : 'Rascunho salvo.');
      context.go('/imobgrowth/contratos-digitais/$_id');
    } catch (e) {
      if (mounted) imobSnack(context, imobErrorText(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(TextEditingController c, String label, {TextInputType? keyboard}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TextField(controller: c, style: imobText(14), keyboardType: keyboard, decoration: imobInput(context, label)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ImobCentered(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? ImobError(_error, onRetry: _load)
                : ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
                    ImobHeader(
                      eyebrow: 'Contratos digitais',
                      title: widget.agreementId == null ? 'Novo contrato' : 'Editar rascunho',
                      trailing: ImobHeaderButton(
                        icon: Icons.close_rounded,
                        tooltip: 'Fechar',
                        onPressed: () => context.go('/imobgrowth/contratos-digitais'),
                      ),
                    ),
                    if (widget.agreementId == null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Wrap(spacing: 8, runSpacing: 8, children: [
                          for (final k in kAgreementKinds.entries)
                            ChoiceChip(label: Text(k.value), selected: k.key == _kind, onSelected: (_) => _changeKind(k.key)),
                        ]),
                      ),
                    _field(_title, 'Título'),
                    TextField(
                      controller: _body,
                      style: imobText(13.5),
                      decoration: imobInput(context, 'Texto do contrato'),
                      minLines: 12,
                      maxLines: 24,
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text('Trechos como {{valor}} precisam ser preenchidos antes de enviar. Revise o texto com apoio jurídico.',
                          style: imobText(12, color: context.imob.textSec)),
                    ),
                    const SizedBox(height: 18),
                    Text('Quem vai confirmar', style: imobText(15, weight: FontWeight.w900)),
                    const SizedBox(height: 8),
                    for (final (i, s) in _signers.indexed)
                      Card(
                        key: ObjectKey(s),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                          child: Column(children: [
                            _field(s.name, 'Nome completo'),
                            _field(s.role, 'Papel (ex.: Locatário)'),
                            _field(s.document, 'CPF ou CNPJ (se souber)', keyboard: TextInputType.number),
                            _field(s.phone, 'WhatsApp', keyboard: TextInputType.phone),
                            _field(s.email, 'E-mail', keyboard: TextInputType.emailAddress),
                            if (_signers.length > 1)
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  // O descarte dos controladores espera o campo sair da árvore.
                                  onPressed: () {
                                    final removed = _signers[i];
                                    setState(() => _signers.removeAt(i));
                                    WidgetsBinding.instance.addPostFrameCallback((_) => removed.dispose());
                                  },
                                  child: const Text('Remover'),
                                ),
                              ),
                          ]),
                        ),
                      ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => setState(() => _signers.add(_SignerFields())),
                        icon: const Icon(Icons.person_add_alt_rounded, size: 18),
                        label: const Text('Adicionar pessoa'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _saving ? null : () => _save(send: true),
                      child: Text(_saving ? 'Salvando…' : 'Salvar e liberar os links'),
                    ),
                    TextButton(onPressed: _saving ? null : () => _save(send: false), child: const Text('Salvar rascunho')),
                  ]),
      ),
    );
  }
}

/// Modelos da imobiliária (só o gestor).
class ImobAgreementTemplatesScreen extends ConsumerStatefulWidget {
  const ImobAgreementTemplatesScreen({super.key});

  @override
  ConsumerState<ImobAgreementTemplatesScreen> createState() => _ImobAgreementTemplatesScreenState();
}

class _ImobAgreementTemplatesScreenState extends ConsumerState<ImobAgreementTemplatesScreen> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  String _kind = 'rent';
  Object? _error;
  bool _loading = true;
  bool _custom = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final t = await ref.read(imobAgreementRepositoryProvider).template(_kind);
      if (!mounted) return;
      _title.text = t.title;
      _body.text = t.body;
      _custom = t.custom;
    } catch (e) {
      _error = e;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _run(Future<void> Function(ImobAgreementRepository repo) action, String done) async {
    setState(() => _saving = true);
    try {
      await action(ref.read(imobAgreementRepositoryProvider));
      if (!mounted) return;
      imobSnack(context, done);
      await _load();
    } catch (e) {
      if (mounted) imobSnack(context, imobErrorText(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
        body: ImobCentered(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
            ImobHeader(
              eyebrow: 'Contratos digitais',
              title: 'Modelos',
              trailing: ImobHeaderButton(
                icon: Icons.close_rounded,
                tooltip: 'Fechar',
                onPressed: () => context.go('/imobgrowth/contratos-digitais'),
              ),
            ),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final k in kAgreementKinds.entries)
                ChoiceChip(
                  label: Text(k.value),
                  selected: k.key == _kind,
                  onSelected: (_) {
                    _kind = k.key;
                    _load();
                  },
                ),
            ]),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              ImobError(_error, onRetry: _load)
            else ...[
              TextField(controller: _title, style: imobText(14), decoration: imobInput(context, 'Título')),
              const SizedBox(height: 8),
              TextField(
                controller: _body,
                style: imobText(13.5),
                decoration: imobInput(context, 'Texto do modelo'),
                minLines: 14,
                maxLines: 28,
              ),
              const SizedBox(height: 6),
              Text('Os trechos entre chaves duplas, como {{valor}}, são preenchidos ao gerar o contrato.',
                  style: imobText(12, color: context.imob.textSec)),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _saving ? null : () => _run((r) => r.saveTemplate(_kind, _title.text, _body.text), 'Modelo salvo.'),
                child: const Text('Salvar meu modelo'),
              ),
              if (_custom)
                TextButton(
                  onPressed: _saving ? null : () => _run((r) => r.resetTemplate(_kind), 'Modelo padrão restaurado.'),
                  child: const Text('Voltar ao modelo padrão'),
                ),
            ],
          ]),
        ),
      );
}
