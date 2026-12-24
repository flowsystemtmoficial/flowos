import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/convex_client.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'business_widgets.dart';

const _ritmos = {
  'lucro': 'Crescer com lucro',
  'equilibrio': 'Reinvestir todo o lucro, sem prejuízo',
  'caixa': 'Crescer rápido, mesmo queimando caixa',
};
const _investimentos = {'nao': 'Não, só recursos próprios', 'talvez': 'Talvez, conforme os resultados', 'sim': 'Sim'};

/// Ícone e explicação de cada opção.
const _detalhes = <String, (IconData, String)>{
  'lucro': (Icons.savings_outlined, 'Só gasta o que a operação já paga.'),
  'equilibrio': (Icons.autorenew_rounded, 'Todo o ganho volta ao negócio, sem fechar no vermelho.'),
  'caixa': (Icons.local_fire_department_outlined, 'Gasta mais do que entra para ganhar mercado.'),
  'nao': (Icons.account_balance_wallet_outlined, 'Cresce com o que a empresa gera e o que você põe.'),
  'talvez': (Icons.hourglass_empty_rounded, 'Decide depois de ver os resultados.'),
  'sim': (Icons.handshake_outlined, 'Vai atrás de sócio, investidor ou crédito.'),
};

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
  late Map<String, dynamic> _salvo = _payload();

  @override
  void dispose() {
    for (final c in [_queima, _valor, _quando, _obs]) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, dynamic> _payload() => {
        'ritmo': _ritmo,
        'queimaMaximaMensal': _ritmo == 'caixa' ? _num(_queima.text) : 0,
        'investimento': _investimento,
        'valorBuscado': _investimento == 'nao' ? 0 : _num(_valor.text),
        'quandoBuscar': _investimento == 'nao' ? '' : _quando.text.trim(),
        'observacoes': _obs.text.trim(),
      };

  Future<void> _salvar() async {
    final msg = ScaffoldMessenger.of(context);
    final dados = _payload();
    setState(() => _salvando = true);
    try {
      await ref.read(convexClientProvider).mutation('alinhamento:saveCapital', dados);
      _salvo = dados;
      msg.showSnackBar(const SnackBar(content: Text('Resposta salva.')));
      ref.invalidate(capitalProvider);
    } catch (_) {
      msg.showSnackBar(const SnackBar(backgroundColor: Colors.redAccent, content: Text('Não foi possível salvar. Tente novamente.')));
    }
    if (mounted) setState(() => _salvando = false);
  }

  Widget _cabecalho(Color cor) => Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [cor, cor.withValues(alpha: 0.55)],
              ),
            ),
            child: const Icon(Icons.trending_up_rounded, color: Colors.white, size: 26),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Crescimento & Capital', style: alnText(22, weight: FontWeight.w900)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('Como a empresa cresce e de onde vem o dinheiro.', style: alnText(12.5, color: kAlnTextSec)),
                    AlnPill(label: 'Alimenta a Odisseia', color: cor, icon: Icons.explore_rounded),
                  ],
                ),
              ],
            ),
          ),
        ],
      );

  Widget _secao(Color cor, String rotulo, String titulo, List<Widget> filhos) => BizCard(
        color: cor,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(rotulo.toUpperCase(), style: alnText(10.5, weight: FontWeight.w800, color: cor, spacing: 1.1)),
            const SizedBox(height: 4),
            Text(titulo, style: alnText(15, weight: FontWeight.w800)),
            const SizedBox(height: 14),
            ...filhos,
          ],
        ),
      );

  /// Lado a lado quando há largura, empilhado em tela estreita.
  Widget _linha(List<Widget> itens) => LayoutBuilder(
        builder: (context, box) {
          if (box.maxWidth < 600) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < itens.length; i++) ...[if (i > 0) const SizedBox(height: 10), itens[i]],
              ],
            );
          }
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < itens.length; i++) ...[if (i > 0) const SizedBox(width: 10), Expanded(child: itens[i])],
              ],
            ),
          );
        },
      );

  Widget _opcoes(Map<String, String> opcoes, String valor, ValueChanged<String> onChanged) => _linha([
        for (final o in opcoes.entries)
          _Opcao(
            icone: _detalhes[o.key]!.$1,
            titulo: o.value,
            descricao: _detalhes[o.key]!.$2,
            selecionada: valor == o.key,
            onTap: () => setState(() => onChanged(o.key)),
          ),
      ]);

  /// Campos que aparecem conforme a opção escolhida.
  Widget _extras(List<Widget> campos) => AnimatedSize(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        alignment: Alignment.topCenter,
        child: campos.isEmpty
            ? const SizedBox(width: double.infinity)
            : Padding(padding: const EdgeInsets.only(top: 14), child: _linha(campos)),
      );

  Widget _texto(
    TextEditingController c,
    String label, {
    bool numero = false,
    int linhas = 1,
    int? limite,
    String? dica,
  }) {
    OutlineInputBorder borda(Color cor) => OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: cor));
    return TextField(
      controller: c,
      onChanged: (_) => setState(() {}),
      keyboardType: numero ? TextInputType.number : null,
      minLines: linhas,
      maxLines: linhas == 1 ? 1 : 8,
      maxLength: limite,
      style: alnText(14),
      decoration: InputDecoration(
        labelText: label,
        hintText: dica,
        hintStyle: alnText(13, color: kAlnTextSec),
        hintMaxLines: 3,
        prefixText: numero ? 'R\$ ' : null,
        // Só o campo grande mostra o contador.
        counterText: linhas == 1 ? '' : null,
        alignLabelWithHint: true,
        floatingLabelBehavior: dica == null ? null : FloatingLabelBehavior.always,
        filled: true,
        fillColor: kAlnSurfaceAlt,
        enabledBorder: borda(kAlnBorder),
        focusedBorder: borda(Theme.of(context).colorScheme.primary),
      ),
    );
  }

  Widget _rodape(bool alterado) => Row(
        children: [
          Icon(
            alterado ? Icons.circle : Icons.check_circle_outline_rounded,
            size: alterado ? 9 : 16,
            color: alterado ? kAlnGold : kAlnTextSec,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(alterado ? 'Alterações não salvas' : 'Tudo salvo', style: alnText(12.5, color: alterado ? kAlnGold : kAlnTextSec)),
          ),
          FilledButton.icon(
            onPressed: _salvando || !alterado ? null : _salvar,
            icon: _salvando
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.check_rounded, size: 18),
            label: const Text('Salvar'),
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final cor = Theme.of(context).colorScheme.primary;
    final alterado = !mapEquals(_payload(), _salvo);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _cabecalho(cor),
                const SizedBox(height: 20),
                _secao(cor, 'Ritmo de crescimento', 'Crescer com lucro ou queimar caixa?', [
                  _opcoes(_ritmos, _ritmo, (v) => _ritmo = v),
                  _extras([
                    if (_ritmo == 'caixa') _texto(_queima, 'Quanto dá para queimar por mês', numero: true),
                  ]),
                ]),
                const SizedBox(height: 14),
                _secao(cor, 'Investimento', 'Vai buscar investimento?', [
                  _opcoes(_investimentos, _investimento, (v) => _investimento = v),
                  _extras([
                    if (_investimento == 'sim' || _investimento == 'talvez') ...[
                      _texto(_valor, 'Quanto', numero: true),
                      _texto(_quando, 'Quando (ex.: 2º semestre de 2027)', limite: 60),
                    ],
                  ]),
                ]),
                const SizedBox(height: 14),
                _secao(cor, 'Observações', 'O que mais a Odisseia precisa saber?', [
                  _texto(_obs, 'Condições, limites e motivos', linhas: 3, limite: 1000, dica: 'Ex.: só aceito sócio se mantiver o controle da empresa.'),
                ]),
                const SizedBox(height: 16),
                _rodape(alterado),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Opcao extends StatelessWidget {
  final IconData icone;
  final String titulo;
  final String descricao;
  final bool selecionada;
  final VoidCallback onTap;

  const _Opcao({
    required this.icone,
    required this.titulo,
    required this.descricao,
    required this.selecionada,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cor = Theme.of(context).colorScheme.primary;
    return Semantics(
      button: true,
      selected: selecionada,
      child: Material(
        color: selecionada ? cor.withValues(alpha: 0.14) : kAlnSurfaceAlt,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: selecionada ? cor : kAlnBorder, width: selecionada ? 1.5 : 1),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icone, size: 22, color: selecionada ? cor : kAlnTextSec),
                    const Spacer(),
                    Icon(
                      selecionada ? Icons.check_circle_rounded : Icons.circle_outlined,
                      size: 18,
                      color: selecionada ? cor : kAlnBorder,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(titulo, style: alnText(13.5, weight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(descricao, style: alnText(12, color: kAlnTextSec)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
