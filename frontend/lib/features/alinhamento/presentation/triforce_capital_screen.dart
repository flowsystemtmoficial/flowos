import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/convex_client.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';

const _ritmos = {
  'lucro': 'Crescer com lucro',
  'equilibrio': 'Reinvestir todo o lucro, sem prejuízo',
  'caixa': 'Crescer rápido, mesmo queimando caixa',
};
const _investimentos = {'nao': 'Não, só recursos próprios', 'talvez': 'Talvez, conforme os resultados', 'sim': 'Sim'};

/// Crescimento e capital da empresa (`alinhamento:getCapital` / `saveCapital`).
final capitalProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final r = await ref.watch(convexClientProvider).query('alinhamento:getCapital', {});
  return Map<String, dynamic>.from(r as Map);
});

num _num(String v) => num.tryParse(v.trim().replaceAll('.', '').replaceAll(',', '.')) ?? 0;
String _campo(Object? v) => v is num && v != 0 ? '$v'.replaceAll(RegExp(r'\.0$'), '').replaceAll('.', ',') : '';

/// Triforce › Empresa › Cultura & Propósito › Crescimento & Capital.
class TriforceCapitalScreen extends ConsumerWidget {
  const TriforceCapitalScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AlnScaffold(
      navIndex: AlnBottomNav.operacao,
      body: ref.watch(capitalProvider).when(
            loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
            error: (_, _) => Center(
              child: TextButton(onPressed: () => ref.invalidate(capitalProvider), child: const Text('Não carregou. Tentar de novo')),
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
  late String _ritmo = '${widget.dados['ritmo'] ?? ''}';
  late String _investimento = '${widget.dados['investimento'] ?? ''}';
  late final _queima = TextEditingController(text: _campo(widget.dados['queimaMaximaMensal']));
  late final _valor = TextEditingController(text: _campo(widget.dados['valorBuscado']));
  late final _quando = TextEditingController(text: '${widget.dados['quandoBuscar'] ?? ''}');
  late final _obs = TextEditingController(text: '${widget.dados['observacoes'] ?? ''}');
  bool _salvando = false;

  @override
  void dispose() {
    for (final c in [_queima, _valor, _quando, _obs]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _salvar() async {
    final msg = ScaffoldMessenger.of(context);
    setState(() => _salvando = true);
    try {
      await ref.read(convexClientProvider).mutation('alinhamento:saveCapital', {
        'ritmo': _ritmo,
        'queimaMaximaMensal': _num(_queima.text),
        'investimento': _investimento,
        'valorBuscado': _num(_valor.text),
        'quandoBuscar': _quando.text.trim(),
        'observacoes': _obs.text.trim(),
      });
      msg.showSnackBar(const SnackBar(content: Text('Resposta salva.')));
      ref.invalidate(capitalProvider);
    } catch (_) {
      msg.showSnackBar(const SnackBar(backgroundColor: Colors.redAccent, content: Text('Não foi possível salvar. Tente novamente.')));
    }
    if (mounted) setState(() => _salvando = false);
  }

  Widget _pergunta(String titulo, Map<String, String> opcoes, String valor, ValueChanged<String> onChanged) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titulo, style: alnText(14, weight: FontWeight.w800)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final o in opcoes.entries)
                ChoiceChip(
                  label: Text(o.value),
                  selected: valor == o.key,
                  onSelected: (_) => setState(() => onChanged(o.key)),
                ),
            ],
          ),
          const SizedBox(height: 14),
        ],
      );

  Widget _texto(TextEditingController c, String label, {bool numero = false, int linhas = 1}) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextField(
          controller: c,
          keyboardType: numero ? TextInputType.number : null,
          minLines: linhas,
          maxLines: linhas == 1 ? 1 : 6,
          style: alnText(14),
          decoration: InputDecoration(labelText: label, alignLabelWithHint: true),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Align(
          alignment: Alignment.topLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Crescimento & Capital', style: alnText(20, weight: FontWeight.w900)),
                const SizedBox(height: 4),
                Text('Essas respostas entram no prompt da Odisseia.', style: alnText(12, color: kAlnTextSec)),
                const SizedBox(height: 20),
                _pergunta('Crescer com lucro ou queimar caixa?', _ritmos, _ritmo, (v) => _ritmo = v),
                if (_ritmo == 'caixa') _texto(_queima, 'Quanto dá para queimar por mês (R\$)', numero: true),
                _pergunta('Vai buscar investimento?', _investimentos, _investimento, (v) => _investimento = v),
                if (_investimento == 'sim' || _investimento == 'talvez') ...[
                  _texto(_valor, 'Quanto (R\$)', numero: true),
                  _texto(_quando, 'Quando (ex.: 2º semestre de 2027)'),
                ],
                _texto(_obs, 'Observações (condições, limites, motivos)', linhas: 3),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton(onPressed: _salvando ? null : _salvar, child: const Text('Salvar')),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
