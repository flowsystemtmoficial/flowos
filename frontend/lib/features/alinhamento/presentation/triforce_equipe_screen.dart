import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/convex_client.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'infra_workspace_config.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _vinculos = {'socio': 'Sócio', 'clt': 'CLT', 'pj': 'PJ', 'freelancer': 'Freelancer', 'estagio': 'Estágio'};

/// Equipe da empresa (`alinhamento:getEquipe` / `saveEquipe`).
final equipeProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final r = await ref.watch(convexClientProvider).query('alinhamento:getEquipe', {});
  return Map<String, dynamic>.from(r as Map);
});

/// Disponibilidade dos sócios que trabalham hoje, para os prompts pessoais; vazio se não houver.
String disponibilidadeDaEquipe(Map<String, dynamic>? dados) => [
      for (final m in (dados?['membros'] as List? ?? const []))
        if (m is Map && m['situacao'] == 'atual' && m['vinculo'] == 'socio' && '${m['disponibilidade'] ?? ''}'.isNotEmpty)
          '${m['disponibilidade']}${_campo(m['horasSemana']).isEmpty ? '' : ' (${_campo(m['horasSemana'])}h/semana)'}',
    ].join('; ');

num _num(String v) => num.tryParse(v.trim().replaceAll('.', '').replaceAll(',', '.')) ?? 0;
String _campo(Object? v) => v is num && v != 0 ? '$v'.replaceAll(RegExp(r'\.0$'), '').replaceAll('.', ',') : '';
num _percentual(Map<String, dynamic>? m) => (m?['percentualMrr'] as num?) ?? 0;
String _nomeArea(Object? key) =>
    InfraWorkspaceConfig.generated.where((c) => c.key == key).firstOrNull?.label ?? 'Empresa toda';

/// Triforce › Empresa › Equipe: quem trabalha hoje e quanto dá para contratar.
class TriforceEquipeScreen extends ConsumerWidget {
  const TriforceEquipeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final equipe = ref.watch(equipeProvider);
    return AlnScaffold(
      navIndex: AlnBottomNav.operacao,
      body: equipe.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(equipeProvider)),
        data: (dados) => _conteudo(context, ref, dados),
      ),
    );
  }

  Future<void> _salvar(BuildContext context, WidgetRef ref, Map<String, dynamic> dados) async {
    final msg = ScaffoldMessenger.of(context);
    try {
      await ref.read(convexClientProvider).mutation('alinhamento:saveEquipe', dados);
      ref.invalidate(equipeProvider);
    } catch (e) {
      msg.showSnackBar(SnackBar(backgroundColor: Colors.redAccent, content: Text('Não foi possível salvar: ${'$e'.replaceFirst('Exception: ', '')}')));
    }
  }

  Widget _conteudo(BuildContext context, WidgetRef ref, Map<String, dynamic> dados) {
    final membros = [for (final m in (dados['membros'] as List? ?? const [])) Map<String, dynamic>.from(m as Map)];

    Future<void> editar([int? i]) async {
      final r = await showDialog<_Resultado>(context: context, builder: (_) => _PessoaDialog(pessoa: i == null ? null : membros[i]));
      if (r == null || !context.mounted) return;
      final nova = [...membros];
      if (r.pessoa == null) {
        nova.removeAt(i!);
      } else if (i == null) {
        nova.add(r.pessoa!);
      } else {
        nova[i] = r.pessoa!;
      }
      await _salvar(context, ref, {...dados, 'membros': nova});
    }

    Widget secao(String titulo, String situacao) {
      final indices = [for (final (i, m) in membros.indexed) if (m['situacao'] == situacao) i];
      final custo = indices.fold<num>(0, (s, i) => s + ((membros[i]['custoMensal'] as num?) ?? 0));
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('$titulo (${indices.length})${custo > 0 ? ' · R\$ ${_campo(custo)}/mês' : ''}', style: alnText(14, weight: FontWeight.w800)),
          const SizedBox(height: 8),
          if (indices.isEmpty) Text('Ninguém cadastrado.', style: alnText(12.5, color: kAlnTextSec)),
          for (final i in indices)
            Card(
              color: kAlnSurface,
              child: ListTile(
                onTap: () => editar(i),
                title: Text(
                  '${membros[i]['funcao']}${'${membros[i]['nome'] ?? ''}'.isEmpty ? '' : ' · ${membros[i]['nome']}'}',
                  style: alnText(13.5, weight: FontWeight.w700),
                ),
                subtitle: Text(
                  [
                    _nomeArea(membros[i]['area']),
                    _vinculos[membros[i]['vinculo']] ?? '',
                    if (membros[i]['lider'] == true) 'Lidera',
                    if (_campo(membros[i]['horasSemana']).isNotEmpty) '${_campo(membros[i]['horasSemana'])}h/semana',
                    if ('${membros[i]['disponibilidade'] ?? ''}'.isNotEmpty) '${membros[i]['disponibilidade']}',
                    if (_percentual(membros[i]) > 0) '${_campo(_percentual(membros[i]))}% do MRR do ImobGrowth',
                    if (_campo(membros[i]['custoMensal']).isNotEmpty) 'R\$ ${_campo(membros[i]['custoMensal'])}/mês',
                    if ('${membros[i]['quando'] ?? ''}'.isNotEmpty) 'Entrada: ${membros[i]['quando']}',
                    if ((membros[i]['habilidades'] as List? ?? const []).isNotEmpty) (membros[i]['habilidades'] as List).join(', '),
                  ].join(' · '),
                  style: alnText(11.5, color: kAlnTextSec),
                ),
                trailing: const Icon(Icons.edit_outlined, size: 16, color: kAlnTextSec),
              ),
            ),
          const SizedBox(height: 18),
        ],
      );
    }

    final orcamento = _campo(dados['orcamentoContratacaoMensal']);
    final obs = '${dados['observacoes'] ?? ''}';

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Equipe', style: alnText(20, weight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text(
          'Quem trabalha hoje, o que sabe fazer e quem você quer contratar. Esses dados entram no prompt da Odisseia, sem os nomes.',
          style: alnText(12, color: kAlnTextSec),
        ),
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: () => editar(),
            icon: const Icon(Icons.person_add_alt_1_rounded, size: 16),
            label: const Text('Adicionar pessoa'),
          ),
        ),
        const SizedBox(height: 18),
        secao('Trabalham hoje', 'atual'),
        secao('Contratações planejadas', 'planejado'),
        Card(
          color: kAlnSurface,
          child: ListTile(
            onTap: () async {
              final novo = await showDialog<Map<String, dynamic>>(context: context, builder: (_) => _OrcamentoDialog(dados: dados));
              if (novo != null && context.mounted) await _salvar(context, ref, {...dados, ...novo});
            },
            title: Text(
              orcamento.isEmpty ? 'Quanto dá para contratar em 2027? (definir)' : 'Para contratar em 2027: R\$ $orcamento/mês',
              style: alnText(13.5, weight: FontWeight.w700),
            ),
            subtitle: obs.isEmpty ? null : Text(obs, style: alnText(11.5, color: kAlnTextSec)),
            trailing: const Icon(Icons.edit_outlined, size: 16, color: kAlnTextSec),
          ),
        ),
      ],
    );
  }
}

/// `pessoa` nula = remover.
class _Resultado {
  final Map<String, dynamic>? pessoa;
  const _Resultado(this.pessoa);
}

class _PessoaDialog extends StatefulWidget {
  final Map<String, dynamic>? pessoa;
  const _PessoaDialog({this.pessoa});

  @override
  State<_PessoaDialog> createState() => _PessoaDialogState();
}

class _PessoaDialogState extends State<_PessoaDialog> {
  late final _p = widget.pessoa ?? const <String, dynamic>{};
  late final _nome = TextEditingController(text: '${_p['nome'] ?? ''}');
  late final _funcao = TextEditingController(text: '${_p['funcao'] ?? ''}');
  late final _horas = TextEditingController(text: _campo(_p['horasSemana']));
  late final _disponibilidade = TextEditingController(text: '${_p['disponibilidade'] ?? ''}');
  late final _custo = TextEditingController(
      text: _percentual(_p) > 0 ? '${_campo(_percentual(_p))}%' : _campo(_p['custoMensal']));
  late final _quando = TextEditingController(text: '${_p['quando'] ?? ''}');
  late final _habilidades = TextEditingController(text: (_p['habilidades'] as List? ?? const []).join('\n'));
  late String _area = InfraWorkspaceConfig.generated.any((c) => c.key == _p['area']) ? '${_p['area']}' : '';
  late String _vinculo = _vinculos.containsKey(_p['vinculo']) ? '${_p['vinculo']}' : 'socio';
  late String _situacao = _p['situacao'] == 'planejado' ? 'planejado' : 'atual';
  late bool _lider = _p['lider'] == true;

  @override
  void dispose() {
    for (final c in [_nome, _funcao, _horas, _disponibilidade, _custo, _quando, _habilidades]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _texto(TextEditingController c, String label, {TextInputType? teclado}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(controller: c, keyboardType: teclado, style: alnText(14), decoration: InputDecoration(labelText: label)),
      );

  Widget _escolha(String label, String valor, Map<String, String> opcoes, ValueChanged<String> onChanged) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: DropdownButtonFormField<String>(
          initialValue: valor,
          dropdownColor: kAlnSurface,
          style: alnText(14),
          decoration: InputDecoration(labelText: label),
          items: [for (final e in opcoes.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
          onChanged: (v) => setState(() => onChanged(v ?? valor)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: kAlnSurface,
      title: Text(widget.pessoa == null ? 'Adicionar pessoa' : 'Editar pessoa', style: alnText(17, weight: FontWeight.w800)),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _escolha('Situação', _situacao, const {'atual': 'Trabalha hoje', 'planejado': 'Contratação planejada'}, (v) => _situacao = v),
              _texto(_funcao, 'Função (obrigatório)'),
              _texto(_nome, 'Nome (opcional)'),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TextField(
                  controller: _habilidades,
                  minLines: 2,
                  maxLines: 6,
                  style: alnText(14),
                  decoration: const InputDecoration(labelText: 'Habilidades (uma por linha)', alignLabelWithHint: true),
                ),
              ),
              _escolha('Área', _area, {'': 'Empresa toda', for (final c in InfraWorkspaceConfig.generated) c.key: c.label}, (v) => _area = v),
              _escolha('Vínculo', _vinculo, _vinculos, (v) => _vinculo = v),
              _texto(_horas, 'Horas por semana', teclado: TextInputType.number),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TextField(
                  controller: _disponibilidade,
                  minLines: 1,
                  maxLines: 3,
                  maxLength: 300,
                  style: alnText(14),
                  decoration: const InputDecoration(
                    labelText: 'Quando está disponível',
                    hintText: 'Trabalho das 7h30 às 17h24; só noites e fins de semana',
                  ),
                ),
              ),
              _texto(_custo, 'Custo por mês (R\$ ou %)'),
              if (_situacao == 'planejado') _texto(_quando, 'Quando entra (ex.: mar/2027)'),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Lidera a área', style: alnText(13.5)),
                value: _lider,
                onChanged: (v) => setState(() => _lider = v),
              ),
            ],
          ),
        ),
      ),
      actions: [
        if (widget.pessoa != null)
          TextButton(
            onPressed: () => Navigator.pop(context, const _Resultado(null)),
            child: const Text('Remover', style: TextStyle(color: Colors.redAccent)),
          ),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () {
            if (_funcao.text.trim().isEmpty) return;
            Navigator.pop(
              context,
              _Resultado({
                // Mantém o que só a gestão do ImobGrowth edita (ex.: usuário vinculado).
                ...?widget.pessoa,
                'nome': _nome.text.trim(),
                'habilidades': [for (final l in _habilidades.text.split('\n')) if (l.trim().isNotEmpty) l.trim()].take(20).toList(),
                'funcao': _funcao.text.trim(),
                'area': _area,
                'vinculo': _vinculo,
                'situacao': _situacao,
                'horasSemana': _num(_horas.text),
                'disponibilidade': _disponibilidade.text.trim(),
                'custoMensal': _custo.text.contains('%') ? 0 : _num(_custo.text),
                'percentualMrr': _custo.text.contains('%') ? _num(_custo.text.replaceAll('%', '')).clamp(0, 100) : 0,
                'lider': _lider,
                'quando': _situacao == 'planejado' ? _quando.text.trim() : '',
                // Marcadas na gestão do ImobGrowth; aqui só são preservadas.
                'frentes': widget.pessoa?['frentes'] ?? const [],
              }),
            );
          },
          child: const Text('Salvar'),
        ),
      ],
    );
  }
}

class _OrcamentoDialog extends StatefulWidget {
  final Map<String, dynamic> dados;
  const _OrcamentoDialog({required this.dados});

  @override
  State<_OrcamentoDialog> createState() => _OrcamentoDialogState();
}

class _OrcamentoDialogState extends State<_OrcamentoDialog> {
  late final _valor = TextEditingController(text: _campo(widget.dados['orcamentoContratacaoMensal']));
  late final _obs = TextEditingController(text: '${widget.dados['observacoes'] ?? ''}');

  @override
  void dispose() {
    _valor.dispose();
    _obs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: kAlnSurface,
      title: Text('Contratação em 2027', style: alnText(17, weight: FontWeight.w800)),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _valor,
              keyboardType: TextInputType.number,
              style: alnText(14),
              decoration: const InputDecoration(labelText: 'Quanto dá para gastar por mês (R\$)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _obs,
              minLines: 2,
              maxLines: 5,
              maxLength: 1000,
              style: alnText(14),
              decoration: const InputDecoration(labelText: 'Observações (condição para contratar, prioridade…)', alignLabelWithHint: true),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () => Navigator.pop(context, {'orcamentoContratacaoMensal': _num(_valor.text), 'observacoes': _obs.text.trim()}),
          child: const Text('Salvar'),
        ),
      ],
    );
  }
}
