import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/convex_client.dart';
import '../data/app_perfil_ai.dart';
import '../data/bu_odisseia_ai.dart' show carregarContextoOdisseia;
import '../data/bu_odisseia_io.dart' show OdisseiaEscopo;
import 'alinhamento_theme.dart';
import 'imob_ai_io_dialogs.dart';
import 'infra_workspace_config.dart';
import 'secao_recolhivel.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _origens = {
  'proprio': 'Sistema próprio',
  'revenda': 'Revendo de terceiros',
  'configuro': 'Configuro de terceiros',
};

const _status = {
  'ideia': ('Ideia', Color(0xFF94A3B8)),
  'construcao': ('Em construção', Color(0xFFF59E0B)),
  'piloto': ('Em teste (piloto)', Color(0xFF38BDF8)),
  'venda': ('À venda, sem pagantes', Color(0xFFA78BFA)),
  'operacao': ('Com clientes pagantes', Color(0xFF10B981)),
  'pausado': ('Pausado', Color(0xFFEF4444)),
};

const _precoSituacoes = {'cobro': 'Já cobro', 'pretendo': 'Penso em cobrar'};

/// Sugestões de cliente-alvo por infra; o detalhe livre cobre o que faltar.
const _publicos = {
  'growth-restaurante': ['Lanchonetes', 'Restaurantes pequenos', 'Pizzarias', 'Delivery', 'Casas maiores'],
  'imobgrowth': ['Corretor autônomo', 'Imobiliária pequena', 'Imobiliária média', 'Imobiliária grande ou rede'],
};

/// Vazio = não respondido (null); "0" é uma resposta.
num? _preco(String v) => num.tryParse(v.trim().replaceAll('.', '').replaceAll(',', '.'));
String _valor(Object? v) => v is num ? '$v'.replaceAll(RegExp(r'\.0$'), '').replaceAll('.', ',') : '';

typedef _AppChave = ({String infra, String app});

/// O que é o app e de quem é o sistema (`alinhamento:getAppPerfil` / `saveAppPerfil`).
final appPerfilProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, _AppChave>((ref, c) async {
  final r = await ref.watch(convexClientProvider).query('alinhamento:getAppPerfil', {'key': c.infra, 'app': c.app});
  return Map<String, dynamic>.from(r as Map);
});

/// Cartão "Sobre o app", no topo da tela de cada aplicação.
class AppPerfilCard extends ConsumerWidget {
  /// Chave da infra (`imobgrowth`, `growth-restaurante`) e do app (`app`, `sites`, `pdv`).
  final String infra;
  final String app;
  const AppPerfilCard({super.key, required this.infra, required this.app});

  Future<void> _editar(BuildContext context, WidgetRef ref, Map<String, dynamic> dados) async {
    final novo = await showDialog<Map<String, dynamic>>(context: context, builder: (_) => _PerfilDialog(infra: infra, dados: dados));
    if (novo == null || !context.mounted) return;
    await _salvar(context, ref, novo);
  }

  Future<void> _salvar(BuildContext context, WidgetRef ref, Map<String, dynamic> novo) async {
    final msg = ScaffoldMessenger.of(context);
    try {
      await ref.read(convexClientProvider).mutation('alinhamento:saveAppPerfil', {'key': infra, 'app': app, ...novo});
      ref.invalidate(appPerfilProvider((infra: infra, app: app)));
    } catch (_) {
      msg.showSnackBar(const SnackBar(backgroundColor: Colors.redAccent, content: Text('Não foi possível salvar. Tente novamente.')));
    }
  }

  String get _nome {
    final infraNome = InfraWorkspaceConfig.generated.where((c) => c.key == infra).firstOrNull?.label ?? infra;
    return '$infraNome ${const {'app': 'App', 'pdv': 'PDV', 'sites': 'Sites'}[app] ?? app}';
  }

  Future<void> _gerarPrompt(BuildContext context, WidgetRef ref, Map<String, dynamic> atual) async {
    final msg = ScaffoldMessenger.of(context);
    msg.showSnackBar(const SnackBar(content: Text('Reunindo os dados do sistema…')));
    var sistema = '';
    try {
      sistema = await carregarContextoOdisseia(ref, OdisseiaEscopo(key: infra, titulo: _nome));
      msg.hideCurrentSnackBar();
    } catch (_) {
      msg.hideCurrentSnackBar();
      msg.showSnackBar(const SnackBar(backgroundColor: Colors.redAccent, content: Text('Não deu para carregar os dados do sistema. O prompt saiu sem eles.')));
    }
    if (!context.mounted) return;
    await showImobPrompt(
      context,
      title: 'Prompt IA · $_nome',
      prompt: buildAppPerfilPrompt(nome: _nome, atual: atual, dados: sistema),
      onImport: () => _importar(context, ref, atual),
    );
  }

  Future<void> _importar(BuildContext context, WidgetRef ref, Map<String, dynamic> atual) async {
    final r = await showImobImport<Map<String, dynamic>>(
      context,
      title: 'Importar · $_nome',
      parse: parseAppPerfil,
      counts: contarAppPerfil,
    );
    if (r == null || !context.mounted) return;
    final (novo, substituir) = r;
    await _salvar(context, ref, mesclarAppPerfil(atual, novo, substituir: substituir));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final perfil = appPerfilProvider((infra: infra, app: app));
    final async = ref.watch(perfil);
    final dados = async.valueOrNull;

    Widget item(String pergunta, String resposta) => Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(pergunta, style: alnText(11.5, color: kAlnTextSec)),
              const SizedBox(height: 2),
              Text(resposta.isEmpty ? 'Não respondido' : resposta, style: alnText(13.5, weight: FontWeight.w700)),
            ],
          ),
        );

    final fornecedor = '${dados?['fornecedor'] ?? ''}';
    final origem = _origens[dados?['origem']] ?? '';
    final status = _status[dados?['status']];
    final proximo = '${dados?['proximoPasso'] ?? ''}';
    final implantacao = _valor(dados?['precoImplantacao']);
    final mensal = _valor(dados?['precoMensal']);
    final precoTexto = implantacao.isEmpty && mensal.isEmpty
        ? ''
        : [
            'Implantação: ${implantacao.isEmpty ? 'não definida' : 'R\$ $implantacao'}',
            'Mensalidade: ${mensal.isEmpty ? 'não definida' : 'R\$ $mensal'}',
            if (_precoSituacoes[dados?['precoSituacao']] != null) _precoSituacoes[dados?['precoSituacao']]!,
          ].join(' · ');
    final alvo = [
      (dados?['publicos'] as List? ?? const []).join(', '),
      '${dados?['publicoDetalhe'] ?? ''}',
    ].where((t) => t.isNotEmpty).join(' · ');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kAlnBorder),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: SecaoRecolhivel(
          titulo: 'Sobre o app',
          cabecalho: Row(
            children: [
              Expanded(child: Text('Sobre o app', style: alnText(15, weight: FontWeight.w800))),
              if (dados != null)
                TextButton.icon(
                  onPressed: () => _editar(context, ref, dados),
                  icon: const Icon(Icons.edit_outlined, size: 15),
                  label: const Text('Editar'),
                ),
              if (async.hasError && dados == null)
                FlowErrorView(error: async.error!, onRetry: () => ref.invalidate(perfil), compact: true),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
          if (dados != null) ...[
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 10),
              child: ImobAiButtons(onPrompt: () => _gerarPrompt(context, ref, dados)),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: (status?.$2 ?? kAlnTextSec).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  status?.$1 ?? 'Status não definido',
                  style: alnText(12, weight: FontWeight.w800, color: status?.$2 ?? kAlnTextSec),
                ),
              ),
            ),
            item('O que é o app?', '${dados['descricao'] ?? ''}'),
            item('É um sistema próprio ou de terceiros?', fornecedor.isEmpty ? origem : '$origem · $fornecedor'),
            item('O que falta ou qual o próximo passo?', proximo),
            item('Preço', precoTexto),
            item('Cliente-alvo', alvo),
            item('Concorrentes', (dados['concorrentes'] as List? ?? const []).join('\n')),
            item('Por que escolher o seu?', '${dados['diferencial'] ?? ''}'),
            if (InfraWorkspaceConfig.generated.where((c) => c.key == infra).firstOrNull case final cfg?)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => context.go(cfg.screenPath(InfraScreen.concorrentes)),
                  icon: const Icon(Icons.groups_2_rounded, size: 15),
                  label: const Text('Abrir mapeamento completo de concorrentes'),
                ),
              ),
          ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PerfilDialog extends StatefulWidget {
  final String infra;
  final Map<String, dynamic> dados;
  const _PerfilDialog({required this.infra, required this.dados});

  @override
  State<_PerfilDialog> createState() => _PerfilDialogState();
}

class _PerfilDialogState extends State<_PerfilDialog> {
  late final _descricao = TextEditingController(text: '${widget.dados['descricao'] ?? ''}');
  late final _fornecedor = TextEditingController(text: '${widget.dados['fornecedor'] ?? ''}');
  late final _proximo = TextEditingController(text: '${widget.dados['proximoPasso'] ?? ''}');
  late String _origem = '${widget.dados['origem'] ?? ''}';
  late String _situacao = '${widget.dados['status'] ?? ''}';
  late final _implantacao = TextEditingController(text: _valor(widget.dados['precoImplantacao']));
  late final _mensal = TextEditingController(text: _valor(widget.dados['precoMensal']));
  late final _detalhe = TextEditingController(text: '${widget.dados['publicoDetalhe'] ?? ''}');
  late final _concorrentes = TextEditingController(text: (widget.dados['concorrentes'] as List? ?? const []).join('\n'));
  late final _diferencial = TextEditingController(text: '${widget.dados['diferencial'] ?? ''}');
  late String _precoSituacao = '${widget.dados['precoSituacao'] ?? ''}';
  late final _alvos = <String>{for (final p in (widget.dados['publicos'] as List? ?? const [])) '$p'};

  @override
  void dispose() {
    _descricao.dispose();
    _fornecedor.dispose();
    _proximo.dispose();
    _implantacao.dispose();
    _mensal.dispose();
    _detalhe.dispose();
    _concorrentes.dispose();
    _diferencial.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: kAlnSurface,
      title: Text('Sobre o app', style: alnText(17, weight: FontWeight.w800)),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _descricao,
                autofocus: true,
                minLines: 3,
                maxLines: 6,
                maxLength: 1000,
                style: alnText(14),
                decoration: const InputDecoration(labelText: 'O que é o app?', alignLabelWithHint: true),
              ),
              const SizedBox(height: 10),
              Text('Em que pé está?', style: alnText(13, weight: FontWeight.w700)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final o in _status.entries)
                    ChoiceChip(label: Text(o.value.$1), selected: _situacao == o.key, onSelected: (_) => setState(() => _situacao = o.key)),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _proximo,
                maxLength: 300,
                maxLines: 3,
                minLines: 1,
                style: alnText(14),
                decoration: const InputDecoration(labelText: 'O que falta ou qual o próximo passo?'),
              ),
              const SizedBox(height: 10),
              Text('É um sistema próprio ou de terceiros?', style: alnText(13, weight: FontWeight.w700)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final o in _origens.entries)
                    ChoiceChip(label: Text(o.value), selected: _origem == o.key, onSelected: (_) => setState(() => _origem = o.key)),
                ],
              ),
              if (_origem == 'revenda' || _origem == 'configuro') ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _fornecedor,
                  maxLength: 120,
                  style: alnText(14),
                  decoration: const InputDecoration(labelText: 'Qual sistema ou fornecedor?'),
                ),
              ],
              const SizedBox(height: 18),
              Text('Preço: quanto você cobra, ou pensa cobrar?', style: alnText(13, weight: FontWeight.w700)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final o in _precoSituacoes.entries)
                    ChoiceChip(label: Text(o.value), selected: _precoSituacao == o.key, onSelected: (_) => setState(() => _precoSituacao = o.key)),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _implantacao,
                keyboardType: TextInputType.number,
                style: alnText(14),
                decoration: const InputDecoration(labelText: 'Implantação (R\$)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _mensal,
                keyboardType: TextInputType.number,
                style: alnText(14),
                decoration: const InputDecoration(labelText: 'Mensalidade (R\$)'),
              ),
              const SizedBox(height: 18),
              Text('Cliente-alvo: qual é o foco?', style: alnText(13, weight: FontWeight.w700)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final p in {...?_publicos[widget.infra], ..._alvos})
                    FilterChip(
                      label: Text(p),
                      selected: _alvos.contains(p),
                      onSelected: (sim) => setState(() => sim ? _alvos.add(p) : _alvos.remove(p)),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _detalhe,
                maxLength: 500,
                minLines: 1,
                maxLines: 3,
                style: alnText(14),
                decoration: const InputDecoration(labelText: 'Detalhe (porte, região, perfil)'),
              ),
              const SizedBox(height: 18),
              Text('Concorrentes', style: alnText(13, weight: FontWeight.w700)),
              const SizedBox(height: 8),
              TextField(
                controller: _concorrentes,
                minLines: 3,
                maxLines: 8,
                style: alnText(14),
                decoration: const InputDecoration(labelText: 'Um por linha: nome, preço, ponto fraco (até 10)', alignLabelWithHint: true),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _diferencial,
                maxLength: 500,
                minLines: 1,
                maxLines: 3,
                style: alnText(14),
                decoration: const InputDecoration(labelText: 'Por que o cliente escolheria o seu?'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () => Navigator.pop(context, {
            'descricao': _descricao.text.trim(),
            'origem': _origem,
            'fornecedor': _fornecedor.text.trim(),
            'status': _situacao,
            'proximoPasso': _proximo.text.trim(),
            'precoSituacao': _precoSituacao,
            'precoImplantacao': _preco(_implantacao.text),
            'precoMensal': _preco(_mensal.text),
            'publicos': _alvos.toList(),
            'publicoDetalhe': _detalhe.text.trim(),
            'concorrentes': [for (final l in _concorrentes.text.split('\n')) if (l.trim().isNotEmpty) l.trim()].take(10).toList(),
            'diferencial': _diferencial.text.trim(),
          }),
          child: const Text('Salvar'),
        ),
      ],
    );
  }
}
