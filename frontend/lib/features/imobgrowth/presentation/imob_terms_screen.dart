import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:flow_os/features/imobgrowth/data/imob_agreements.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

/// Termo de adesão: texto, confirmação pelo gestor e comprovante.
class ImobTermsScreen extends ConsumerStatefulWidget {
  const ImobTermsScreen({super.key});

  @override
  ConsumerState<ImobTermsScreen> createState() => _ImobTermsScreenState();
}

class _ImobTermsScreenState extends ConsumerState<ImobTermsScreen> {
  final _name = TextEditingController();
  final _document = TextEditingController();
  bool _accepted = false;
  bool _sending = false;

  @override
  void dispose() {
    _name.dispose();
    _document.dispose();
    super.dispose();
  }

  Future<void> _confirm(ImobTerms terms) async {
    if (!_accepted) {
      imobSnack(context, 'Marque que leu e aceita o termo.', error: true);
      return;
    }
    setState(() => _sending = true);
    try {
      await ref.read(imobAgreementRepositoryProvider).acceptTerms(terms.version, _name.text, _document.text);
      ref.invalidate(imobTermsProvider);
      if (mounted) imobSnack(context, 'Termo confirmado.');
    } catch (e) {
      if (mounted) imobSnack(context, imobErrorText(e), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(imobTermsProvider);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ImobCentered(
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => ImobError(e, onRetry: () => ref.invalidate(imobTermsProvider)),
          data: (terms) => ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
            ImobHeader(eyebrow: 'Versão ${terms.version}', title: 'Termo de adesão'),
            if (terms.acceptedAt != null)
              Card(
                child: ListTile(
                  leading: Icon(Icons.verified_rounded, color: context.imob.success),
                  title: Text('Confirmado em ${imobWhen(terms.acceptedAt)}', style: imobText(14, weight: FontWeight.w800)),
                  subtitle: Text('${terms.acceptedName} · ${terms.acceptedDocument}\nRegistro: ${terms.hash}',
                      style: imobText(12, color: context.imob.textSec)),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: SelectableText(terms.text, style: imobText(13.5).copyWith(height: 1.5)),
            ),
            if (terms.pending) ...[
              TextField(controller: _name, style: imobText(14), decoration: imobInput(context, 'Seu nome completo')),
              const SizedBox(height: 10),
              TextField(
                controller: _document,
                style: imobText(14),
                keyboardType: TextInputType.number,
                decoration: imobInput(context, 'CPF ou CNPJ'),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _accepted,
                onChanged: (v) => setState(() => _accepted = v == true),
                title: Text('Li e aceito o termo de adesão.', style: imobText(13.5)),
              ),
              FilledButton(
                onPressed: _sending ? null : () => _confirm(terms),
                child: Text(_sending ? 'Confirmando…' : 'Confirmar'),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}

/// Aviso no início para o gestor que ainda não confirmou a versão atual. Não bloqueia nada.
class ImobTermsBanner extends ConsumerWidget {
  const ImobTermsBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(imobTermsProvider).valueOrNull?.pending != true) return const SizedBox.shrink();
    return Material(
      color: context.imob.surfaceAlt,
      child: ListTile(
        dense: true,
        onTap: () => context.push('/imobgrowth/termo'),
        leading: Icon(Icons.assignment_turned_in_outlined, color: imobAccent(ref)),
        title: Text('Confirme o termo de adesão', style: imobText(13.5, weight: FontWeight.w800)),
        subtitle: Text('Leia e confirme quando puder.', style: imobText(12, color: context.imob.textSec)),
        trailing: Icon(Icons.chevron_right_rounded, color: context.imob.textSec),
      ),
    );
  }
}
