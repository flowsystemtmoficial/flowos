import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/identidade.dart';
import '../data/visao.dart' show PrioridadeSonho, toApiDate;
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

/// Edição de uma Habilidade Valiosa.
class HabilidadeFormScreen extends ConsumerWidget {
  final String habilidadeId;

  /// Pré-preenchimento (ex.: "Habilidades necessárias" de um projeto, traço → soft skill).
  final Map<String, String> inicial;
  const HabilidadeFormScreen({
    super.key,
    required this.habilidadeId,
    this.inicial = const {},
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(habilidadesProvider)
        .when(
          loading: () => const Scaffold(
            backgroundColor: kAlnBackground,
            body: Center(child: CircularProgressIndicator(color: kAlnPrimary)),
          ),
          error: (e, _) => Scaffold(
            backgroundColor: kAlnBackground,
            appBar: AppBar(backgroundColor: Colors.transparent),
            body: FlowErrorView(error: e, onRetry: () => ref.invalidate(habilidadesProvider)),
          ),
          data: (d) {
            Habilidade? h;
            for (final x in d.habilidades) {
              if (x.id == habilidadeId) h = x;
            }
            if (h == null) {
              return Scaffold(
                backgroundColor: kAlnBackground,
                appBar: AppBar(backgroundColor: Colors.transparent),
                body: Center(
                  child: Text(
                    'Habilidade não encontrada.',
                    style: alnText(14, color: kAlnTextSec),
                  ),
                ),
              );
            }
            return _Form(habilidade: h, dados: d, inicial: inicial);
          },
        );
  }
}

class _Form extends ConsumerStatefulWidget {
  final Habilidade? habilidade;
  final HabilidadesDados dados;
  final Map<String, String> inicial;
  const _Form({
    required this.habilidade,
    required this.dados,
    this.inicial = const {},
  });

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  late final _nome = TextEditingController(
    text: widget.habilidade?.nome ?? widget.inicial['nome'],
  );
  late TipoSkill? _tipo =
      widget.habilidade?.tipo ?? TipoSkill.fromApi(widget.inicial['tipo']);
  late final String? _projectId =
      widget.habilidade?.projectId ?? widget.inicial['projeto'];
  late final _proposito = TextEditingController(
    text: widget.habilidade?.proposito,
  );
  late final _horas = TextEditingController(
    text: (widget.habilidade?.horas ?? 0) == 0
        ? ''
        : numeroCurto(widget.habilidade!.horas),
  );
  late StatusHabilidade _status =
      widget.habilidade?.status ?? StatusHabilidade.ativa;
  late PrioridadeSonho? _importancia = widget.habilidade?.importancia;
  late DateTime? _inicio =
      widget.habilidade?.inicio ??
      (widget.habilidade == null ? DateTime.now() : null);
  late String? _visionId =
      widget.habilidade?.visionId ?? widget.inicial['visao'];
  late String? _pillarId = widget.habilidade?.pillarId;
  late String? _identityId =
      widget.habilidade?.identityId ?? widget.inicial['identidade'];
  late String? _goalId = widget.habilidade?.goalId ?? widget.inicial['meta'];
  bool _salvando = false;

  bool get _editando => widget.habilidade != null;

  @override
  void dispose() {
    _nome.dispose();
    _proposito.dispose();
    _horas.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    if (_nome.text.trim().isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Dê um nome à habilidade.')));
      return;
    }
    setState(() => _salvando = true);
    final data = <String, dynamic>{
      'nome': _nome.text.trim(),
      'status': _status.api,
      'importancia': _importancia?.api,
      'proposito': _proposito.text.trim(),
      'inicio': _inicio == null ? null : toApiDate(_inicio!),
      'horas': double.tryParse(_horas.text.trim().replaceAll(',', '.')) ?? 0,
      'visionId': _visionId,
      'pillarId': _pillarId,
      'goalId': _goalId,
      'tipoHabilidade': _tipo?.api,
      'projectId': _projectId,
    };
    try {
      final repo = ref.read(alinhamentoRepositoryProvider);
      if (_editando) {
        await repo.updateRegistro('habilidade', widget.habilidade!.id, {
          ...data,
          'identityId': _identityId,
        });
        ref.invalidate(habilidadeProvider(widget.habilidade!.id));
      }
      ref.invalidate(habilidadesProvider);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Widget _chip(String label, bool sel, VoidCallback onTap, {String? avatar}) =>
      ChoiceChip(
        selected: sel,
        onSelected: (_) => onTap(),
        avatar: avatar == null ? null : Text(avatar),
        label: Text(label, overflow: TextOverflow.ellipsis),
        labelStyle: alnText(
          12.5,
          weight: FontWeight.w600,
          color: sel ? Colors.white : kAlnTextSec,
        ),
        selectedColor: kAlnPrimary.withValues(alpha: 0.35),
        backgroundColor: kAlnSurface,
        side: BorderSide(color: sel ? kAlnPrimary : kAlnBorder),
        showCheckmark: false,
      );

  Widget _secao(String t) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Text(
      t.toUpperCase(),
      style: alnText(
        10.5,
        weight: FontWeight.w800,
        color: kAlnPrimary,
        spacing: 1.2,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final d = widget.dados;
    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.zona),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          'Editar habilidade',
          style: alnText(17, weight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          TextField(
            controller: _nome,
            textCapitalization: TextCapitalization.sentences,
            style: alnText(15),
            decoration: alnInputDecoration(
              label: 'Habilidade',
              hint: 'Ex: Escrita criativa',
            ),
          ),
          _secao('Status'),
          Wrap(
            spacing: 6,
            children: [
              for (final s in StatusHabilidade.values)
                _chip(
                  s.label,
                  _status == s,
                  () => setState(() => _status = s),
                  avatar: switch (s) {
                    StatusHabilidade.ativa => '📚',
                    StatusHabilidade.pausada => '⏸️',
                    StatusHabilidade.dominada => '🎓',
                  },
                ),
            ],
          ),
          _secao('Tipo'),
          Wrap(
            spacing: 6,
            children: [
              for (final t in TipoSkill.values)
                _chip(
                  t.label,
                  _tipo == t,
                  () => setState(() => _tipo = _tipo == t ? null : t),
                  avatar: t.emoji,
                ),
            ],
          ),
          if (_tipo != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                _tipo!.descricao,
                style: alnText(12, color: kAlnTextSec),
              ),
            ),
          _secao('Importância'),
          Wrap(
            spacing: 6,
            children: [
              for (final p in PrioridadeSonho.values)
                _chip(
                  p.label,
                  _importancia == p,
                  () => setState(
                    () => _importancia = _importancia == p ? null : p,
                  ),
                  avatar: p.emoji,
                ),
            ],
          ),
          _secao('Propósito'),
          TextField(
            controller: _proposito,
            minLines: 2,
            maxLines: 6,
            textCapitalization: TextCapitalization.sentences,
            style: alnText(14),
            decoration: alnInputDecoration(
              hint:
                  'Por que dominar esta habilidade importa? O que ela destrava?',
            ),
          ),
          _secao('Início e prática'),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: kAlnBorder),
                  ),
                  onPressed: () async {
                    final x = await showDatePicker(
                      context: context,
                      initialDate: _inicio ?? DateTime.now(),
                      firstDate: DateTime(1950),
                      lastDate: DateTime.now(),
                      locale: const Locale('pt', 'BR'),
                    );
                    if (x != null) setState(() => _inicio = x);
                  },
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: Text(
                    _inicio == null
                        ? 'Data de início'
                        : 'Início ${dataLonga(_inicio!)}',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _horas,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: alnText(14),
                  decoration: alnInputDecoration(label: 'Horas de prática'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'As horas dos materiais (livros, cursos…) somam automaticamente; aqui vai a prática fora deles.',
            style: alnText(11.5, color: kAlnTextSec),
          ),
          ...() {
            final metas =
                (ref.watch(metasProvider).valueOrNull?.metas ?? const <Meta>[])
                    .where((m) => !m.atingida)
                    .toList();
            if (metas.isEmpty) return const <Widget>[];
            return [
              _secao('Meta que esta habilidade capacita'),
              DropdownButtonFormField<String?>(
                initialValue: metas.any((m) => m.id == _goalId)
                    ? _goalId
                    : null,
                isExpanded: true,
                dropdownColor: kAlnSurfaceAlt,
                style: alnText(14),
                decoration: alnInputDecoration(
                  label: 'Vira processo vital da meta',
                ),
                items: [
                  DropdownMenuItem<String?>(
                    value: null,
                    child: Text(
                      'Nenhuma',
                      style: alnText(14, color: kAlnTextSec),
                    ),
                  ),
                  for (final m in metas)
                    DropdownMenuItem<String?>(
                      value: m.id,
                      child: Text(
                        '${m.foco ? '⭐ ' : '🎯 '}${m.titulo}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) => setState(() => _goalId = v),
              ),
            ];
          }(),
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
                    () => setState(
                      () => _visionId = _visionId == s.id ? null : s.id,
                    ),
                    avatar: s.icone ?? '🚀',
                  ),
              ],
            ),
          ],
          _secao('Pilar da vida'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final p in d.pilares)
                _chip(
                  p.titulo,
                  _pillarId == p.id,
                  () => setState(
                    () => _pillarId = _pillarId == p.id ? null : p.id,
                  ),
                  avatar: p.icone ?? '🏛️',
                ),
            ],
          ),
          if (d.identidades.isNotEmpty) ...[
            _secao('ID Pessoal'),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final i in d.identidades)
                  _chip(
                    i.titulo,
                    _identityId == i.id,
                    () => setState(
                      () => _identityId = _identityId == i.id ? null : i.id,
                    ),
                    avatar: i.icone ?? '🧬',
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
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _salvando ? null : _salvar,
              child: _salvando
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      'Salvar alterações',
                      style: alnText(15, weight: FontWeight.w700),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
