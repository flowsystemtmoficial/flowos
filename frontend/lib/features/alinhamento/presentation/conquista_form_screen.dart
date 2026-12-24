import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/identidade.dart';
import '../data/visao.dart' show toApiDate;
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

/// Cadastro/edição de uma Conquista da Jornada.
class ConquistaFormScreen extends ConsumerWidget {
  final String? conquistaId;
  const ConquistaFormScreen({super.key, this.conquistaId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(conquistasProvider)
        .when(
          loading: () => const Scaffold(
            backgroundColor: kAlnBackground,
            body: Center(child: CircularProgressIndicator(color: kAlnPrimary)),
          ),
          error: (e, _) => Scaffold(
            backgroundColor: kAlnBackground,
            appBar: AppBar(backgroundColor: Colors.transparent),
            body: FlowErrorView(error: e, onRetry: () => ref.invalidate(conquistasProvider)),
          ),
          data: (d) {
            Conquista? c;
            if (conquistaId != null) {
              for (final x in d.conquistas) {
                if (x.id == conquistaId) c = x;
              }
              if (c == null) {
                return Scaffold(
                  backgroundColor: kAlnBackground,
                  appBar: AppBar(backgroundColor: Colors.transparent),
                  body: Center(
                    child: Text('Conquista não encontrada.', style: alnText(14, color: kAlnTextSec)),
                  ),
                );
              }
            }
            return _Form(conquista: c, dados: d);
          },
        );
  }
}

class _Form extends ConsumerStatefulWidget {
  final Conquista? conquista;
  final ConquistasDados dados;
  const _Form({required this.conquista, required this.dados});

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  late final _titulo = TextEditingController(text: widget.conquista?.titulo);
  late final _funcionou = TextEditingController(text: widget.conquista?.oQueFuncionou);
  late final _categoria = TextEditingController(text: widget.conquista?.categoria);
  late final _link = TextEditingController(text: widget.conquista?.link);
  late bool _marco = widget.conquista?.marco ?? false;
  late DateTime _data = widget.conquista?.data ?? DateTime.now();
  late DateTime? _inicio = widget.conquista?.inicio;
  late DificuldadeConquista? _dificuldade = widget.conquista?.dificuldade;
  late String? _identityId = widget.conquista?.identityId;
  late String? _visionId = widget.conquista?.visionId;
  late String? _goalId = widget.conquista?.goalId;
  bool _salvando = false;

  bool get _editando => widget.conquista != null;

  @override
  void dispose() {
    _titulo.dispose();
    _funcionou.dispose();
    _categoria.dispose();
    _link.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    if (_titulo.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Dê um nome à conquista.')));
      return;
    }
    var link = _link.text.trim();
    if (link.isNotEmpty && !RegExp(r'^https?://', caseSensitive: false).hasMatch(link)) link = 'https://$link';
    setState(() => _salvando = true);
    final data = <String, dynamic>{
      'titulo': _titulo.text.trim(),
      'tipo': _marco ? 'marco' : 'conquista',
      'data': toApiDate(_data),
      'inicio': _inicio == null ? null : toApiDate(_inicio!),
      'oQueFuncionou': _funcionou.text.trim(),
      'categoria': _categoria.text.trim(),
      'dificuldade': _dificuldade?.api,
      'link': link,
      'visionId': _visionId,
      'goalId': _goalId,
    };
    try {
      final repo = ref.read(alinhamentoRepositoryProvider);
      if (_editando) {
        await repo.updateRegistro('conquista', widget.conquista!.id, {...data, 'identityId': _identityId});
      } else {
        await repo.addRegistro('conquista', data, identityId: _identityId);
      }
      ref.invalidate(conquistasProvider);
      if (mounted) context.pop();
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
        title: Text('Excluir conquista?', style: alnText(17, weight: FontWeight.w800)),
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
    await ref.read(alinhamentoRepositoryProvider).removeRegistro('conquista', widget.conquista!.id);
    ref.invalidate(conquistasProvider);
    if (mounted) context.pop();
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

  Future<DateTime?> _escolherData(DateTime? inicial) => showDatePicker(
    context: context,
    initialDate: inicial ?? DateTime.now(),
    firstDate: DateTime(1950),
    lastDate: DateTime.now(),
    locale: const Locale('pt', 'BR'),
  );

  @override
  Widget build(BuildContext context) {
    final d = widget.dados;
    final dias = _inicio == null ? null : _data.difference(_inicio!).inDays;
    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.zona),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(_editando ? 'Editar conquista' : 'Nova conquista', style: alnText(17, weight: FontWeight.w800)),
        actions: [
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
          TextField(
            controller: _titulo,
            textCapitalization: TextCapitalization.sentences,
            style: alnText(15),
            decoration: alnInputDecoration(label: 'Conquista', hint: 'Ex: Terminei o primeiro capítulo'),
          ),
          const SizedBox(height: 12),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('🏅 Conquista')),
              ButtonSegment(value: true, label: Text('🚩 Marco / milestone')),
            ],
            selected: {_marco},
            onSelectionChanged: (s) => setState(() => _marco = s.first),
          ),
          const SizedBox(height: 6),
          Text('Marcos são as grandes viradas da jornada e valem mais XP.', style: alnText(12, color: kAlnTextSec)),
          _secao('Datas'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: kAlnBorder),
                ),
                onPressed: () async {
                  final x = await _escolherData(_data);
                  if (x != null) setState(() => _data = x);
                },
                icon: const Icon(Icons.emoji_events_rounded, size: 18),
                label: Text('Dia da conquista: ${dataLonga(_data)}'),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: kAlnBorder),
                ),
                onPressed: () async {
                  final x = await _escolherData(_inicio ?? _data);
                  if (x != null) setState(() => _inicio = x);
                },
                icon: const Icon(Icons.play_arrow_rounded, size: 18),
                label: Text(_inicio == null ? 'Início (opcional)' : 'Início: ${dataLonga(_inicio!)}'),
              ),
              if (_inicio != null)
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 18, color: kAlnTextSec),
                  onPressed: () => setState(() => _inicio = null),
                ),
            ],
          ),
          if (dias != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                dias < 0 ? 'O início precisa ser antes do dia da conquista.' : 'Levou $dias dia(s).',
                style: alnText(12.5, weight: FontWeight.w700, color: dias < 0 ? const Color(0xFFF87171) : kAlnGold),
              ),
            ),
          _secao('Nível de dificuldade'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final x in DificuldadeConquista.values)
                _chip(
                  x.label,
                  _dificuldade == x,
                  () => setState(() => _dificuldade = _dificuldade == x ? null : x),
                  avatar: x.emoji,
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Quanto mais difícil, mais XP: Fácil ×0,7 · Média ×1 · Difícil ×1,7 · Épica ×2,7.',
            style: alnText(11.5, color: kAlnTextSec),
          ),
          _secao('Categoria'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final c in kCategoriasConquista)
                _chip(c, _categoria.text == c, () => setState(() => _categoria.text = _categoria.text == c ? '' : c)),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _categoria,
            style: alnText(14),
            onChanged: (_) => setState(() {}),
            decoration: alnInputDecoration(hint: 'Ou escreva outra categoria'),
          ),
          _secao('O que funcionou?'),
          TextField(
            controller: _funcionou,
            minLines: 3,
            maxLines: 8,
            textCapitalization: TextCapitalization.sentences,
            style: alnText(14),
            decoration: alnInputDecoration(
              hint: 'Que decisões, hábitos ou pessoas fizeram isso acontecer? Isso vira o seu manual para as próximas.',
            ),
          ),
          _secao('Link'),
          TextField(
            controller: _link,
            keyboardType: TextInputType.url,
            style: alnText(14),
            decoration: alnInputDecoration(hint: 'https://… (foto, post, certificado, artigo)'),
          ),
          if (d.metas.isNotEmpty) ...[
            _secao('Projeto / plano'),
            DropdownButtonFormField<String?>(
              initialValue: d.metas.any((m) => m.id == _goalId) ? _goalId : null,
              isExpanded: true,
              dropdownColor: kAlnSurfaceAlt,
              style: alnText(14),
              decoration: alnInputDecoration(label: 'Meta / projeto desta conquista'),
              items: [
                DropdownMenuItem<String?>(
                  value: null,
                  child: Text('Nenhum', style: alnText(14, color: kAlnTextSec)),
                ),
                for (final m in d.metas)
                  DropdownMenuItem<String?>(
                    value: m.id,
                    child: Text('🎯 ${m.titulo}', overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => setState(() => _goalId = v),
            ),
          ],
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
                    () => setState(() => _identityId = _identityId == i.id ? null : i.id),
                    avatar: i.icone ?? '🧬',
                  ),
              ],
            ),
          ],
          if (d.visoes.isNotEmpty) ...[
            _secao('Vision Board'),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final v in d.visoes)
                  _chip(
                    v.titulo,
                    _visionId == v.id,
                    () => setState(() => _visionId = _visionId == v.id ? null : v.id),
                    avatar: v.icone ?? '✨',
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
                      _editando ? 'Salvar alterações' : 'Registrar conquista',
                      style: alnText(15, weight: FontWeight.w700),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
