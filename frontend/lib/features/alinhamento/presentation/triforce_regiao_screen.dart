import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/convex_client.dart';
import '../data/regiao.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';

String _campo(Object? v) => v is num && v != 0 ? '$v'.replaceAll(RegExp(r'\.0$'), '').replaceAll('.', ',') : '';

/// Triforce › Empresa › Região: de onde o dono atende.
class TriforceRegiaoScreen extends ConsumerWidget {
  const TriforceRegiaoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AlnScaffold(
      navIndex: AlnBottomNav.operacao,
      body: ref.watch(regiaoProvider).when(
            loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
            error: (_, _) => Center(
              child: TextButton(onPressed: () => ref.invalidate(regiaoProvider), child: const Text('Não carregou. Tentar de novo')),
            ),
            data: (dados) => _Formulario(dados: dados),
          ),
    );
  }
}

class _Formulario extends ConsumerStatefulWidget {
  final Map<String, dynamic> dados;
  const _Formulario({required this.dados});

  @override
  ConsumerState<_Formulario> createState() => _FormularioState();
}

class _FormularioState extends ConsumerState<_Formulario> {
  late final _cidade = TextEditingController(text: '${widget.dados['cidade'] ?? ''}');
  late final _estado = TextEditingController(text: '${widget.dados['estado'] ?? ''}');
  late final _horas = TextEditingController(text: _campo(widget.dados['horasDeslocamento']));
  late final _obs = TextEditingController(text: '${widget.dados['observacoes'] ?? ''}');
  bool _salvando = false;

  @override
  void dispose() {
    for (final c in [_cidade, _estado, _horas, _obs]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _salvar() async {
    final msg = ScaffoldMessenger.of(context);
    setState(() => _salvando = true);
    try {
      await ref.read(convexClientProvider).mutation('alinhamento:saveRegiao', {
        'cidade': _cidade.text.trim(),
        'estado': _estado.text.trim(),
        'horasDeslocamento': num.tryParse(_horas.text.trim().replaceAll(',', '.')) ?? 0,
        'observacoes': _obs.text.trim(),
      });
      ref.invalidate(regiaoProvider);
      msg.showSnackBar(const SnackBar(content: Text('Região salva.')));
    } catch (e) {
      msg.showSnackBar(SnackBar(backgroundColor: Colors.redAccent, content: Text('Não foi possível salvar: ${'$e'.replaceFirst('Exception: ', '')}')));
    }
    if (mounted) setState(() => _salvando = false);
  }

  Widget _texto(TextEditingController c, String label, {TextInputType? teclado, int linhas = 1, int? max}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          keyboardType: teclado,
          minLines: linhas,
          maxLines: linhas == 1 ? 1 : linhas + 3,
          maxLength: max,
          style: alnText(14),
          decoration: InputDecoration(labelText: label, alignLabelWithHint: true),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Região', style: alnText(20, weight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text('Entra no começo dos prompts de IA, para os planos partirem de onde você está.', style: alnText(12, color: kAlnTextSec)),
        const SizedBox(height: 16),
        _texto(_cidade, 'Cidade'),
        _texto(_estado, 'Estado'),
        _texto(_horas, 'Atende presencialmente até quantas horas de distância?', teclado: TextInputType.number),
        _texto(_obs, 'Observações (cidades próximas, onde quer começar…)', linhas: 3, max: 1000),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton(onPressed: _salvando ? null : _salvar, child: const Text('Salvar')),
        ),
      ],
    );
  }
}
