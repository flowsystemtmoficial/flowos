import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/identidade.dart';
import '../data/visao.dart' show PrioridadeSonho, toApiDate;
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

/// Cadastro/edição de meta: ciclo, alvo, prazo, ciclo maior e conexões.
class MetaFormScreen extends ConsumerWidget {
  final String? metaId;
  final String? parentIdInicial;
  final CicloMeta? cicloInicial;
  final String? visionIdInicial;
  const MetaFormScreen({super.key, this.metaId, this.parentIdInicial, this.cicloInicial, this.visionIdInicial});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(metasProvider)
        .when(
          loading: () => const Scaffold(
            backgroundColor: kAlnBackground,
            body: Center(child: CircularProgressIndicator(color: kAlnPrimary)),
          ),
          error: (e, _) => Scaffold(
            backgroundColor: kAlnBackground,
            appBar: AppBar(backgroundColor: Colors.transparent),
            body: FlowErrorView(error: e, onRetry: () => ref.invalidate(metasProvider)),
          ),
          data: (d) {
            Meta? meta;
            if (metaId != null) {
              for (final m in d.metas) {
                if (m.id == metaId) meta = m;
              }
              if (meta == null) {
                return Scaffold(
                  backgroundColor: kAlnBackground,
                  appBar: AppBar(backgroundColor: Colors.transparent),
                  body: Center(
                    child: Text('Meta não encontrada.', style: alnText(14, color: kAlnTextSec)),
                  ),
                );
              }
            }
            Meta? pai;
            for (final m in d.metas) {
              if (m.id == (meta?.parentId ?? parentIdInicial)) pai = m;
            }
            return _Form(
              meta: meta,
              dados: d,
              pai: pai,
              cicloInicial: cicloInicial ?? pai?.ciclo?.menor,
              visionIdInicial: visionIdInicial,
            );
          },
        );
  }
}

class _Form extends ConsumerStatefulWidget {
  final Meta? meta;
  final MetasDados dados;
  final Meta? pai;
  final CicloMeta? cicloInicial;
  final String? visionIdInicial;
  const _Form({
    required this.meta,
    required this.dados,
    required this.pai,
    required this.cicloInicial,
    this.visionIdInicial,
  });

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  late final _titulo = TextEditingController(text: widget.meta?.titulo);
  late final _alvo = TextEditingController(text: _n(widget.meta?.alvo));
  late final _atual = TextEditingController(text: _n(widget.meta?.atual));
  late final _unidade = TextEditingController(text: widget.meta?.unidade);
  late final _revisao = TextEditingController(text: widget.meta?.revisao);
  late CicloMeta? _ciclo = widget.meta?.ciclo ?? widget.cicloInicial;
  late PrioridadeSonho? _prioridade = widget.meta?.prioridade ?? widget.pai?.prioridade;
  late double _progresso = (widget.meta?.progresso ?? 0).toDouble();
  late DateTime? _dataAlvo = widget.meta?.dataAlvo;
  late DateTime? _atingidaEm = widget.meta?.atingidaEm;
  late String? _parentId = widget.meta?.parentId ?? widget.pai?.id;
  late String? _pillarId = widget.meta?.pillarId ?? widget.pai?.pillarId;
  late String? _visionId = widget.meta?.visionId ?? widget.pai?.visionId ?? widget.visionIdInicial;
  late bool _foco = widget.meta?.foco ?? false;
  late bool _audaciosa = widget.meta?.audaciosa ?? false;
  late String? _identityId = widget.meta?.identityId ?? widget.pai?.identityId;
  bool _salvando = false;

  bool get _editando => widget.meta != null;
  static String _n(double? v) => v == null || v == 0 ? '' : numeroCurto(v);
  static double? _parse(String s) => double.tryParse(s.trim().replaceAll(',', '.'));

  @override
  void dispose() {
    _titulo.dispose();
    _alvo.dispose();
    _atual.dispose();
    _unidade.dispose();
    _revisao.dispose();
    super.dispose();
  }

  /// Metas que podem ser o ciclo maior: qualquer uma exceto a própria e suas descendentes.
  List<Meta> get _candidatasPai {
    final metas = widget.dados.metas;
    if (widget.meta == null) return metas;
    final excluir = <String>{widget.meta!.id};
    var mudou = true;
    while (mudou) {
      mudou = false;
      for (final m in metas) {
        if (m.parentId != null && excluir.contains(m.parentId) && excluir.add(m.id)) mudou = true;
      }
    }
    return metas.where((m) => !excluir.contains(m.id)).toList();
  }

  Future<void> _salvar() async {
    if (_titulo.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Dê um nome à meta.')));
      return;
    }
    setState(() => _salvando = true);
    final alvo = _parse(_alvo.text);
    final data = <String, dynamic>{
      'titulo': _titulo.text.trim(),
      'ciclo': _ciclo?.api,
      'prioridade': _prioridade?.api,
      'alvo': alvo,
      'atual': _parse(_atual.text) ?? 0,
      'unidade': _unidade.text.trim(),
      if (alvo == null) 'progresso': _progresso.round(),
      'dataAlvo': _dataAlvo == null ? null : toApiDate(_dataAlvo!),
      'atingidaEm': _atingidaEm == null ? null : toApiDate(_atingidaEm!),
      'parentId': _parentId,
      'pillarId': _pillarId,
      'visionId': _visionId,
      'revisao': _revisao.text.trim(),
      'foco': _foco,
      'audaciosa': _audaciosa,
    };
    try {
      final repo = ref.read(alinhamentoRepositoryProvider);
      if (_editando) {
        await repo.updateRegistro('meta', widget.meta!.id, {...data, 'identityId': _identityId});
        ref.invalidate(metaProvider(widget.meta!.id));
      } else {
        await repo.addRegistro('meta', data, identityId: _identityId);
      }
      ref.invalidate(metasProvider);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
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

  Widget _titulo2(String t) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Text(
      t.toUpperCase(),
      style: alnText(10.5, weight: FontWeight.w800, color: kAlnPrimary, spacing: 1.2),
    ),
  );

  Future<DateTime?> _data(DateTime? inicial, {DateTime? last}) {
    final now = DateTime.now();
    return showDatePicker(
      context: context,
      initialDate: inicial ?? now,
      firstDate: DateTime(2000),
      lastDate: last ?? DateTime(now.year + 30),
      locale: const Locale('pt', 'BR'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.dados;
    final semAlvo = _parse(_alvo.text) == null;
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(_editando ? 'Editar meta' : 'Nova meta', style: alnText(17, weight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          TextField(
            controller: _titulo,
            textCapitalization: TextCapitalization.sentences,
            style: alnText(15),
            decoration: alnInputDecoration(label: 'Meta', hint: 'Ex: Escrever o primeiro livro'),
          ),
          _titulo2('Ciclo'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final c in CicloMeta.values)
                _chip(c.label, _ciclo == c, () => setState(() => _ciclo = _ciclo == c ? null : c)),
            ],
          ),
          _titulo2('Prioridade'),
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
          _titulo2('Alvo'),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: TextField(
                  controller: _alvo,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: alnText(14),
                  onChanged: (_) => setState(() {}),
                  decoration: alnInputDecoration(label: 'Alvo', hint: '300'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: TextField(
                  controller: _unidade,
                  style: alnText(14),
                  decoration: alnInputDecoration(label: 'Unidade', hint: 'páginas'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: TextField(
                  controller: _atual,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: alnText(14),
                  decoration: alnInputDecoration(label: 'Atual', hint: '0'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Com alvo, o progresso é (atual + soma dos ciclos menores) ÷ alvo, e a meta diária é calculada pelo prazo. '
            'Use a mesma unidade nos ciclos menores.',
            style: alnText(11.5, color: kAlnTextSec),
          ),
          if (semAlvo) ...[
            const SizedBox(height: 12),
            Text(
              'Progresso manual: ${_progresso.round()}% (sem alvo; com ciclos menores vale a média deles)',
              style: alnText(12.5, weight: FontWeight.w600),
            ),
            Slider(
              value: _progresso,
              max: 100,
              divisions: 20,
              activeColor: kAlnPrimary,
              onChanged: (v) => setState(() => _progresso = v),
            ),
          ],
          _titulo2('Prazo'),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: kAlnBorder),
                  ),
                  onPressed: () async {
                    final x = await _data(_dataAlvo);
                    if (x != null) setState(() => _dataAlvo = x);
                  },
                  icon: const Icon(Icons.flag_rounded, size: 18),
                  label: Text(_dataAlvo == null ? 'Data alvo' : 'Alvo ${dataLonga(_dataAlvo!)}'),
                ),
              ),
              if (_dataAlvo != null)
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 18, color: kAlnTextSec),
                  onPressed: () => setState(() => _dataAlvo = null),
                ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeThumbColor: kAlnPrimary,
            value: _atingidaEm != null,
            title: Text('Feito', style: alnText(14, weight: FontWeight.w600)),
            subtitle: Text(
              _atingidaEm == null ? 'Marque quando a meta for atingida.' : 'Conquistada em ${dataLonga(_atingidaEm!)}',
              style: alnText(12, color: kAlnTextSec),
            ),
            onChanged: (v) async {
              if (!v) return setState(() => _atingidaEm = null);
              final x = await _data(DateTime.now(), last: DateTime.now());
              if (x != null) setState(() => _atingidaEm = x);
            },
          ),
          _titulo2('Ciclo maior'),
          DropdownButtonFormField<String?>(
            initialValue: _candidatasPai.any((m) => m.id == _parentId) ? _parentId : null,
            isExpanded: true,
            dropdownColor: kAlnSurfaceAlt,
            style: alnText(14),
            decoration: alnInputDecoration(label: 'Esta meta faz parte de…'),
            items: [
              DropdownMenuItem<String?>(
                value: null,
                child: Text('Nenhuma (meta principal)', style: alnText(14, color: kAlnTextSec)),
              ),
              for (final m in _candidatasPai)
                DropdownMenuItem<String?>(
                  value: m.id,
                  child: Text(
                    '${m.ciclo != null ? '[${m.ciclo!.label}] ' : ''}${m.titulo}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (v) => setState(() => _parentId = v),
          ),
          if (d.sonhos.isNotEmpty) ...[
            _titulo2('Grande sonho'),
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
          _titulo2('Pilar da vida'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final p in d.pilares)
                _chip(
                  p.titulo,
                  _pillarId == p.id,
                  () => setState(() => _pillarId = _pillarId == p.id ? null : p.id),
                  avatar: p.icone ?? '🏛️',
                ),
            ],
          ),
          if (d.identidades.isNotEmpty) ...[
            _titulo2('ID Pessoal'),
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
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeThumbColor: kAlnGold,
            value: _foco,
            title: Text('⭐ Meta em foco', style: alnText(14, weight: FontWeight.w600)),
            subtitle: Text(
              'Crucialmente importante: aparece na tela Hoje. No máximo 3 ao mesmo tempo.',
              style: alnText(12, color: kAlnTextSec),
            ),
            onChanged: (v) => setState(() => _foco = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeThumbColor: const Color(0xFFF472B6),
            value: _audaciosa,
            title: Text('🚀 Meta audaciosa', style: alnText(14, weight: FontWeight.w600)),
            subtitle: Text(
              'Uma meta que exige que você cresça 10x (BHAG). Ligue-a a um valor para que tenha raiz.',
              style: alnText(12, color: kAlnTextSec),
            ),
            onChanged: (v) => setState(() => _audaciosa = v),
          ),
          _titulo2('Revisão de performance'),
          TextField(
            controller: _revisao,
            minLines: 3,
            maxLines: 8,
            textCapitalization: TextCapitalization.sentences,
            style: alnText(14),
            decoration: alnInputDecoration(hint: 'O que funcionou, o que travou e o que muda no próximo ciclo?'),
          ),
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
                  : Text(_editando ? 'Salvar alterações' : 'Criar meta', style: alnText(15, weight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }
}
