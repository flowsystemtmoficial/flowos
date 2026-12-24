import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/projeto.dart';
import '../data/visao.dart' show PrioridadeSonho, toApiDate;
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'visao_form_screen.dart' show showIconePicker;
import 'widgets/matriz_diferenciacao_dialog.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

/// Cadastro/edição de projeto / plano de ação.
class ProjetoFormScreen extends ConsumerWidget {
  final String? projetoId;
  final String? visionId;
  const ProjetoFormScreen({super.key, this.projetoId, this.visionId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(projetosProvider)
        .when(
          loading: () => const Scaffold(
            backgroundColor: kAlnBackground,
            body: Center(child: CircularProgressIndicator(color: kAlnPrimary)),
          ),
          error: (e, _) => Scaffold(
            backgroundColor: kAlnBackground,
            appBar: AppBar(backgroundColor: Colors.transparent),
            body: FlowErrorView(error: e, onRetry: () => ref.invalidate(projetosProvider)),
          ),
          data: (d) {
            Projeto? p;
            if (projetoId != null) {
              for (final x in d.projetos) {
                if (x.id == projetoId) p = x;
              }
              if (p == null) {
                return Scaffold(
                  backgroundColor: kAlnBackground,
                  appBar: AppBar(backgroundColor: Colors.transparent),
                  body: Center(
                    child: Text('Projeto não encontrado.', style: alnText(14, color: kAlnTextSec)),
                  ),
                );
              }
            }
            return _Form(projeto: p, dados: d, initialVisionId: visionId);
          },
        );
  }
}

class _Form extends ConsumerStatefulWidget {
  final Projeto? projeto;
  final ProjetosDados dados;
  final String? initialVisionId;
  const _Form({required this.projeto, required this.dados, this.initialVisionId});

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  late final _titulo = TextEditingController(text: widget.projeto?.titulo);
  late final _responsavel = TextEditingController(text: widget.projeto?.responsavel);
  late final _expectativas = TextEditingController(text: widget.projeto?.expectativas);
  late final _paraQuem = TextEditingController(text: widget.projeto?.paraQuem);
  late final _porQueAgora = TextEditingController(text: widget.projeto?.porQueAgora);
  late final _horasEstimadas = TextEditingController(
    text: widget.projeto?.horasEstimadas == null ? '' : widget.projeto!.horasEstimadas!.toString(),
  );
  late String? _pillarId = widget.projeto?.pillarId;
  late final _orcamento = TextEditingController(text: _moeda(widget.projeto?.orcamento));
  late final _investido = TextEditingController(text: _moeda(widget.projeto?.investido));

  static String _moeda(double? v) => v == null ? '' : v.toStringAsFixed(2).replaceAll('.', ',');
  static double? _lerMoeda(String s) => double.tryParse(s.trim().replaceAll('.', '').replaceAll(',', '.'));
  late String? _icone = widget.projeto?.icone;
  late TipoProjeto _tipo = widget.projeto?.tipo ?? TipoProjeto.projeto;
  late StatusProjeto _status = widget.projeto?.status ?? StatusProjeto.planejado;
  late PrioridadeSonho? _prioridade = widget.projeto?.prioridade;
  late DateTime? _inicio = widget.projeto?.inicio ?? (widget.projeto == null ? DateTime.now() : null);
  late DateTime? _prazo = widget.projeto?.prazo;
  late DateTime? _conclusao = widget.projeto?.conclusao;
  late String? _visionId = widget.projeto?.visionId ?? widget.initialVisionId;
  bool _salvando = false;

  bool get _editando => widget.projeto != null;

  @override
  void dispose() {
    _titulo.dispose();
    _responsavel.dispose();
    _expectativas.dispose();
    _paraQuem.dispose();
    _porQueAgora.dispose();
    _horasEstimadas.dispose();
    _orcamento.dispose();
    _investido.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    if (_titulo.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Dê um nome ao projeto.')));
      return;
    }
    setState(() => _salvando = true);
    final data = <String, dynamic>{
      'titulo': _titulo.text.trim(),
      'icone': _icone,
      'tipo': _tipo.api,
      'status': _status.api,
      'prioridade': _prioridade?.api,
      'responsavel': _responsavel.text.trim(),
      'expectativas': _expectativas.text.trim(),
      'paraQuem': _paraQuem.text.trim(),
      'porQueAgora': _porQueAgora.text.trim(),
      'pillarId': _pillarId,
      'horasEstimadas': double.tryParse(_horasEstimadas.text.trim().replaceAll(',', '.')),
      'orcamento': _lerMoeda(_orcamento.text),
      'investido': _lerMoeda(_investido.text),
      'inicio': _inicio == null ? null : toApiDate(_inicio!),
      'prazo': _prazo == null ? null : toApiDate(_prazo!),
      'conclusao': _conclusao == null ? null : toApiDate(_conclusao!),
      'visionId': _visionId,
    };
    try {
      final repo = ref.read(alinhamentoRepositoryProvider);
      if (_editando) {
        await repo.updateProjeto(widget.projeto!.id, data);
        ref.invalidate(projetoProvider(widget.projeto!.id));
        ref.invalidate(projetosProvider);
        if (mounted) context.pop();
      } else {
        final id = await repo.createProjeto(data);
        ref.invalidate(projetosProvider);
        if (mounted) context.pushReplacement('/alinhamento/projetos/$id');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _excluir() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurfaceAlt,
        title: Text('Excluir projeto?', style: alnText(17, weight: FontWeight.w800)),
        content: Text(
          'Vitórias, insights, reuniões, POPs e documentos do projeto serão apagados. '
          'Tarefas, metas e conquistas continuam existindo, apenas sem o projeto.',
          style: alnText(14, color: kAlnTextSec),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir', style: TextStyle(color: Color(0xFFF87171))),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(alinhamentoRepositoryProvider).removeProjeto(widget.projeto!.id);
    ref.invalidate(projetosProvider);
    if (mounted) context.go('/alinhamento/projetos');
  }

  Widget _chip(String label, bool sel, VoidCallback onTap, {String? avatar}) => ChoiceChip(
    selected: sel,
    onSelected: (_) => onTap(),
    avatar: avatar == null ? null : Text(avatar),
    label: Text(label, overflow: TextOverflow.ellipsis),
    labelStyle: alnText(12.5, weight: FontWeight.w600, color: sel ? Colors.white : kAlnTextSec),
    selectedColor: kAlnPrimary.withValues(alpha: 0.35),
    backgroundColor: kAlnSurface,
    side: BorderSide(color: sel ? kAlnPrimary : kAlnBorder),
    showCheckmark: false,
  );

  Widget _secao(String t) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Text(
      t.toUpperCase(),
      style: alnText(10.5, weight: FontWeight.w800, color: kAlnPrimary, spacing: 1.2),
    ),
  );

  Widget _data(String label, DateTime? v, ValueChanged<DateTime?> set, {DateTime? last}) => Row(
    children: [
      Expanded(
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            side: const BorderSide(color: kAlnBorder),
          ),
          onPressed: () async {
            final now = DateTime.now();
            final x = await showDatePicker(
              context: context,
              initialDate: v ?? now,
              firstDate: DateTime(2000),
              lastDate: last ?? DateTime(now.year + 20),
              locale: const Locale('pt', 'BR'),
            );
            if (x != null) set(x);
          },
          child: Text(v == null ? label : '$label: ${dataLonga(v)}'),
        ),
      ),
      if (v != null)
        IconButton(
          icon: const Icon(Icons.close_rounded, size: 18, color: kAlnTextSec),
          onPressed: () => set(null),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final d = widget.dados;
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(_editando ? 'Editar projeto' : 'Novo projeto', style: alnText(17, weight: FontWeight.w800)),
        actions: [
          IconButton(
            tooltip: 'Matriz de Diferenciação',
            icon: const Text('💎', style: TextStyle(fontSize: 18)),
            onPressed: () => abrirMatrizDiferenciacaoDialog(context),
          ),
          if (_editando)
            IconButton(
              tooltip: 'Excluir',
              icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFF87171)),
              onPressed: _excluir,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Row(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () async {
                  final e = await showIconePicker(context, atual: _icone);
                  if (e != null) setState(() => _icone = e.isEmpty ? null : e);
                },
                child: Container(
                  width: 56,
                  height: 56,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: kAlnSurface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: kAlnBorder),
                  ),
                  child: Text(_icone ?? _tipo.emoji, style: const TextStyle(fontSize: 26)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _titulo,
                  textCapitalization: TextCapitalization.sentences,
                  style: alnText(15),
                  decoration: alnInputDecoration(label: 'Projeto', hint: 'Ex: Lançamento do livro'),
                ),
              ),
            ],
          ),
          _secao('Tipo'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final t in TipoProjeto.values)
                _chip(t.label, _tipo == t, () => setState(() => _tipo = t), avatar: t.emoji),
            ],
          ),
          _secao('Status'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final s in StatusProjeto.values)
                _chip(s.label, _status == s, () {
                  setState(() {
                    _status = s;
                    if (s == StatusProjeto.concluido) _conclusao ??= DateTime.now();
                    if (s != StatusProjeto.concluido) _conclusao = null;
                  });
                }, avatar: s.emoji),
            ],
          ),
          _secao('Prioridade'),
          Wrap(
            spacing: 6,
            children: [
              for (final p in PrioridadeSonho.values)
                _chip(
                  p.label,
                  _prioridade == p,
                  () => setState(() => _prioridade = _prioridade == p ? null : p),
                  avatar: p.emoji,
                ),
            ],
          ),
          _secao('Datas'),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              '🚨 O deadline não é cobrança: é uma noção aproximada de tempo, esforço e dinheiro.',
              style: alnText(12, color: kAlnTextSec),
            ),
          ),
          _data('Início', _inicio, (v) => setState(() => _inicio = v)),
          const SizedBox(height: 8),
          _data('Prazo', _prazo, (v) => setState(() => _prazo = v)),
          const SizedBox(height: 8),
          _data('Conclusão', _conclusao, (v) {
            setState(() {
              _conclusao = v;
              if (v != null) _status = StatusProjeto.concluido;
            });
          }, last: DateTime.now()),
          _secao('🏛️ Pilar que este plano move (foco AGORA)'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final r in ref.watch(pilaresProvider).valueOrNull?.pilares ?? const [])
                ChoiceChip(
                  selected: _pillarId == r.pilar.id,
                  onSelected: (s) => setState(() => _pillarId = s ? r.pilar.id : null),
                  label: Text('${r.pilar.icone ?? '🏛️'} ${r.pilar.titulo}'),
                  showCheckmark: false,
                ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _porQueAgora,
            minLines: 1,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            style: alnText(14),
            decoration: alnInputDecoration(label: '❓ Por que executar este plano AGORA?'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _horasEstimadas,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: alnText(14),
            decoration: alnInputDecoration(label: '⏱ Esforço estimado (horas)', hint: 'Noção aproximada'),
          ),
          _secao('Para quem isso importa?'),
          TextField(
            controller: _paraQuem,
            textCapitalization: TextCapitalization.sentences,
            style: alnText(14),
            decoration: alnInputDecoration(hint: 'Família, clientes, equipe… quem ganha quando você vence?'),
          ),
          _secao('Dinheiro'),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _orcamento,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: alnText(14),
                  decoration: alnInputDecoration(label: 'Orçamento (R\$)'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _investido,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: alnText(14),
                  decoration: alnInputDecoration(label: 'Já investido (R\$)'),
                ),
              ),
            ],
          ),
          _secao('Responsável'),
          TextField(
            controller: _responsavel,
            style: alnText(14),
            decoration: alnInputDecoration(hint: 'Quem lidera este projeto?'),
          ),
          _secao('Expectativas'),
          TextField(
            controller: _expectativas,
            minLines: 3,
            maxLines: 8,
            textCapitalization: TextCapitalization.sentences,
            style: alnText(14),
            decoration: alnInputDecoration(hint: 'O que precisa ser verdade quando este projeto terminar?'),
          ),
          if (d.sonhos.isNotEmpty) ...[
            _secao('Grande sonho'),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final s in d.sonhos)
                  _chip(
                    s.titulo,
                    _visionId == s.id,
                    () => setState(() => _visionId = _visionId == s.id ? null : s.id),
                    avatar: s.icone ?? '🚀',
                  ),
              ],
            ),
          ],
          const SizedBox(height: 28),
          SizedBox(
            height: 52,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: kAlnPrimary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: _salvando ? null : _salvar,
              child: _salvando
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : Text(
                      _editando ? 'Salvar alterações' : 'Criar projeto',
                      style: alnText(15, weight: FontWeight.w700),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
