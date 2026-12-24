import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/imob_infra_mode.dart';
import '../data/alinhamento_repository.dart';
import '../data/identidade.dart' show BlocoTempo;
import '../data/projeto.dart' show TipoProjeto;
import '../data/tarefa_vital.dart';
import '../data/triforce.dart' show EnergiaTarefa;
import '../data/visao.dart' show PrioridadeSonho, toApiDate;
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

/// Cadastro/edição completo de uma Tarefa Vital.
class TarefaFormScreen extends ConsumerWidget {
  final String? tarefaId;
  final String? projetoInicial;
  final String? batalhaInicial;

  /// Lista para onde voltar depois de excluir (ou de salvar sem tela anterior).
  final String rotaLista;
  const TarefaFormScreen({
    super.key,
    this.tarefaId,
    this.projetoInicial,
    this.batalhaInicial,
    this.rotaLista = '/alinhamento/tarefas',
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(tarefasVitaisProvider)
        .when(
          loading: () => const Scaffold(
            backgroundColor: kAlnBackground,
            body: Center(child: CircularProgressIndicator(color: kAlnPrimary)),
          ),
          error: (e, _) => Scaffold(
            backgroundColor: kAlnBackground,
            appBar: AppBar(backgroundColor: Colors.transparent),
            body: FlowErrorView(error: e, onRetry: () => ref.invalidate(tarefasVitaisProvider)),
          ),
          data: (d) {
            final t = tarefaId == null ? null : d.porId(tarefaId!);
            if (tarefaId != null && t == null) {
              return Scaffold(
                backgroundColor: kAlnBackground,
                appBar: AppBar(backgroundColor: Colors.transparent),
                body: Center(
                  child: Text('Tarefa não encontrada.', style: alnText(14, color: kAlnTextSec)),
                ),
              );
            }
            return _Form(
              tarefa: t,
              dados: d,
              projetoInicial: projetoInicial,
              batalhaInicial: batalhaInicial,
              rotaLista: rotaLista,
            );
          },
        );
  }
}

class _Form extends ConsumerStatefulWidget {
  final TarefaVital? tarefa;
  final TarefasDados dados;
  final String? projetoInicial;
  final String? batalhaInicial;
  final String rotaLista;
  const _Form({
    required this.tarefa,
    required this.dados,
    required this.rotaLista,
    this.projetoInicial,
    this.batalhaInicial,
  });

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  TarefaVital? get _t => widget.tarefa;

  late final _titulo = TextEditingController(text: _t?.titulo);
  late final _responsavel = TextEditingController(text: _t?.responsavel);
  late final _esperado = TextEditingController(text: _t?.tempoEsperado?.toString() ?? '');
  late final _gasto = TextEditingController(text: (_t?.minutos ?? 0) > 0 ? '${_t!.minutos}' : '');
  late final _intervalo = TextEditingController(text: '${_t?.recorrenciaIntervalo ?? 1}');
  late final _horario = TextEditingController(text: _t?.horario);
  late final _nota = TextEditingController(text: _t?.notaRapida);
  late final _link = TextEditingController(text: _t?.linkConteudo);
  late final _primeiroPasso = TextEditingController(text: _t?.primeiroPasso);
  late EnergiaTarefa? _energia = EnergiaTarefa.fromApi(_t?.energia);

  late bool _vital = _t?.vital ?? true;
  late bool _top3 = _t?.top3 ?? false;
  late bool _evento = _t?.evento ?? false;
  late TipoTarefa? _tipo = _t?.tipo ?? TipoTarefa.tarefa;
  late PrioridadeSonho? _prioridade = _t?.prioridade;
  late StatusTarefa _status = _t?.status ?? StatusTarefa.aFazer;
  late DateTime? _inicio = _t?.dataInicio;
  late DateTime? _prazo = _t?.dataPrevista;
  late DateTime? _fim = _t?.dataFim;
  late BlocoTempo? _bloco = _t?.bloco;
  late Recorrencia _recorrencia = _t?.recorrencia ?? Recorrencia.nenhuma;
  late String? _projectId = _t?.projectId ?? widget.projetoInicial;
  late String? _habitId = _t?.habitId;
  late String? _identityId = _t?.identityId;
  late String? _visionId = _t?.visionId;
  late String? _pillarId = _t?.pillarId;
  late String? _materialId = _t?.materialId;
  late String? _reuniaoId = _t?.reuniaoId;
  late String? _batalhaId = _t?.batalhaId ?? widget.batalhaInicial;
  late String? _clienteId = _t?.clienteId;
  late String? _consultoriaId = _t?.consultoriaId;
  late String? _temaId = _t?.temaId;
  late String? _canalId = _t?.canalId;
  late TipoConteudo? _tipoConteudo = _t?.tipoConteudo;
  late StatusConteudo? _statusConteudo = _t?.statusConteudo;
  bool _salvando = false;

  /// Imagens anexadas: já salvas (url) ou recém-enviadas (bytes para pré-visualizar).
  late final List<({String id, String? url, Uint8List? bytes})> _imagens = [
    for (var i = 0; i < (_t?.imagens.length ?? 0); i++)
      (id: _t!.imagens[i], url: i < _t!.imagensUrls.length ? _t!.imagensUrls[i] : null, bytes: null),
  ];
  bool _enviandoImagem = false;

  /// Formulário enxuto: o essencial à vista, o resto em "Mais detalhes".
  late bool _maisDetalhes = _editando;

  bool get _editando => _t != null;
  bool get _conteudo => _tipo == TipoTarefa.conteudo || _tipoConteudo != null;

  @override
  void dispose() {
    for (final c in [_titulo, _responsavel, _esperado, _gasto, _intervalo, _horario, _nota, _link, _primeiroPasso]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _addImagem() async {
    if (_imagens.length >= 20) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Máximo de 20 imagens por tarefa.')));
      return;
    }
    final picked = await FilePicker.pickFile(type: FileType.image);
    if (picked == null || !mounted) return;
    setState(() => _enviandoImagem = true);
    try {
      final bytes = await picked.readAsBytes();
      final id = await ref.read(alinhamentoRepositoryProvider).uploadImagem(bytes, picked.name);
      if (mounted) setState(() => _imagens.add((id: id, url: null, bytes: bytes)));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _enviandoImagem = false);
    }
  }

  Widget _imagensSecao() => Wrap(
    spacing: 10,
    runSpacing: 10,
    children: [
      for (final img in _imagens)
        Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 110,
                height: 84,
                child: img.bytes != null
                    ? Image.memory(img.bytes!, fit: BoxFit.cover)
                    : (img.url == null
                          ? const Icon(Icons.broken_image_outlined, color: kAlnTextSec)
                          : Image.network(
                              img.url!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined, color: kAlnTextSec),
                            )),
              ),
            ),
            Positioned(
              top: 2,
              right: 2,
              child: InkWell(
                onTap: () => setState(() => _imagens.remove(img)),
                child: const CircleAvatar(
                  radius: 11,
                  backgroundColor: Colors.black54,
                  child: Icon(Icons.close_rounded, size: 14, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(foregroundColor: kAlnTextSec, side: const BorderSide(color: kAlnBorder)),
        onPressed: _enviandoImagem ? null : _addImagem,
        icon: _enviandoImagem
            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.add_photo_alternate_outlined, size: 18),
        label: const Text('Adicionar imagem'),
      ),
    ],
  );

  int? _num(TextEditingController c) => int.tryParse(c.text.trim());

  Future<void> _salvar() async {
    if (_titulo.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Dê um nome à tarefa.')));
      return;
    }
    if (_enviandoImagem) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Aguarde o envio da imagem terminar.')));
      return;
    }
    var link = _link.text.trim();
    if (link.isNotEmpty && !RegExp(r'^https?://', caseSensitive: false).hasMatch(link)) link = 'https://$link';
    String? data(DateTime? d) => d == null ? null : toApiDate(d);
    final dados = <String, dynamic>{
      'titulo': _titulo.text.trim(),
      'vital': _vital,
      'top3': _top3,
      'evento': _evento,
      'tipoTarefa': _tipo?.api,
      'prioridade': _prioridade?.api,
      'status': _status.api,
      'dataInicio': data(_inicio),
      'dataPrevista': data(_prazo),
      'dataFim': data(_fim),
      'tempoEsperado': _num(_esperado),
      'minutos': _num(_gasto) ?? 0,
      'bloco': _bloco?.api,
      'horario': _horario.text.trim(),
      'recorrencia': _recorrencia.api,
      'recorrenciaIntervalo': _recorrencia == Recorrencia.nenhuma ? null : (_num(_intervalo) ?? 1),
      'responsavel': _responsavel.text.trim(),
      'projectId': _projectId,
      'habitId': _habitId,
      'identityId': _identityId,
      'visionId': _visionId,
      'pillarId': _pillarId,
      'materialId': _materialId,
      'reuniaoId': _reuniaoId,
      'batalhaId': _batalhaId,
      'clienteId': _clienteId,
      'consultoriaId': _consultoriaId,
      'temaId': _temaId,
      'canalId': _canalId,
      'tipoConteudo': _tipoConteudo?.api,
      'statusConteudo': _statusConteudo?.api,
      'notaRapida': _nota.text.trim(),
      'imagens': [for (final i in _imagens) i.id],
      'linkConteudo': link,
      'primeiroPasso': _primeiroPasso.text.trim(),
      'energia': _energia?.api,
    };
    setState(() => _salvando = true);
    try {
      final repo = ref.read(alinhamentoRepositoryProvider);
      if (_editando) {
        // Feito? é controlado pelo status (o backend sincroniza a data).
        await repo.updateRegistro('tarefa', _t!.id, dados);
        ref.invalidate(tarefasVitaisProvider);
        if (mounted) context.canPop() ? context.pop() : context.go(widget.rotaLista);
      } else {
        final id = await repo.criarTarefa(dados);
        ref.invalidate(tarefasVitaisProvider);
        if (mounted) context.pushReplacement('/alinhamento/tarefas/$id');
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
        title: Text('Excluir tarefa?', style: alnText(17, weight: FontWeight.w800)),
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
    try {
      await ref.read(alinhamentoRepositoryProvider).removeRegistro('tarefa', _t!.id);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      return;
    }
    if (!mounted) return;
    // Sai antes de atualizar a lista, para o formulário não piscar "não encontrada".
    context.go(widget.rotaLista);
    ref.invalidate(tarefasVitaisProvider);
  }

  // ── Componentes ──

  Widget _secao(String t) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 8),
    child: Text(
      t.toUpperCase(),
      style: alnText(10.5, weight: FontWeight.w800, color: kAlnPrimary, spacing: 1.2),
    ),
  );

  Widget _chip(String label, bool sel, VoidCallback onTap) => ChoiceChip(
    selected: sel,
    onSelected: (_) => onTap(),
    label: Text(label, overflow: TextOverflow.ellipsis),
    labelStyle: alnText(12.5, weight: FontWeight.w600, color: sel ? Colors.white : kAlnTextSec),
    selectedColor: kAlnPrimary.withValues(alpha: 0.35),
    backgroundColor: kAlnSurface,
    side: BorderSide(color: sel ? kAlnPrimary : kAlnBorder),
    showCheckmark: false,
  );

  Widget _chips<T>(List<T> valores, T? atual, String Function(T) label, ValueChanged<T?> set, {bool limpar = true}) =>
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [for (final v in valores) _chip(label(v), atual == v, () => set(limpar && atual == v ? null : v))],
      );

  Widget _data(String label, DateTime? v, ValueChanged<DateTime?> set) => Row(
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
              lastDate: DateTime(now.year + 20),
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

  Widget _ref(String label, String? valor, List<(String, String)> opcoes, ValueChanged<String?> set) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: DropdownButtonFormField<String?>(
      initialValue: opcoes.any((o) => o.$1 == valor) ? valor : null,
      isExpanded: true,
      dropdownColor: kAlnSurfaceAlt,
      style: alnText(14),
      decoration: alnInputDecoration(label: label),
      items: [
        DropdownMenuItem<String?>(
          value: null,
          child: Text('— Nenhum', style: alnText(14, color: kAlnTextSec)),
        ),
        for (final (id, txt) in opcoes)
          DropdownMenuItem<String?>(
            value: id,
            child: Text(txt, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: set,
    ),
  );

  Widget _numero(TextEditingController c, String label, {String? hint}) => TextField(
    controller: c,
    keyboardType: TextInputType.number,
    style: alnText(14),
    decoration: alnInputDecoration(label: label, hint: hint),
  );

  @override
  Widget build(BuildContext context) {
    final d = widget.dados;
    String cad(Cadastro c) => '${c.emoji} ${c.nome}';
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(_editando ? 'Editar tarefa' : 'Nova tarefa vital', style: alnText(17, weight: FontWeight.w800)),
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
          AlnCentro(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _titulo,
                  autofocus: !_editando,
                  textCapitalization: TextCapitalization.sentences,
                  style: alnText(15),
                  decoration: alnInputDecoration(label: 'Tarefa', hint: 'Ex: Gravar vídeo do lançamento'),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    FilterChip(
                      selected: _vital,
                      onSelected: (v) => setState(() => _vital = v),
                      label: const Text('⚔️ Vital'),
                      labelStyle: alnText(12.5, weight: FontWeight.w600),
                      selectedColor: kAlnPrimary.withValues(alpha: 0.35),
                      backgroundColor: kAlnSurface,
                    ),
                    FilterChip(
                      selected: _top3,
                      onSelected: (v) => setState(() => _top3 = v),
                      label: const Text('⭐ Vital 3'),
                      labelStyle: alnText(12.5, weight: FontWeight.w600),
                      selectedColor: kAlnGold.withValues(alpha: 0.3),
                      backgroundColor: kAlnSurface,
                    ),
                    FilterChip(
                      selected: _tipo == TipoTarefa.conteudo,
                      onSelected: (v) => setState(() => _tipo = v ? TipoTarefa.conteudo : TipoTarefa.tarefa),
                      label: const Text('🎬 Conteúdo'),
                      labelStyle: alnText(12.5, weight: FontWeight.w600),
                      selectedColor: kAlnPrimary.withValues(alpha: 0.35),
                      backgroundColor: kAlnSurface,
                    ),
                    FilterChip(
                      selected: _evento,
                      onSelected: (v) => setState(() => _evento = v),
                      label: const Text('📅 É evento'),
                      labelStyle: alnText(12.5, weight: FontWeight.w600),
                      selectedColor: kAlnPrimary.withValues(alpha: 0.35),
                      backgroundColor: kAlnSurface,
                    ),
                  ],
                ),
                // ── Essencial: o que, para qual batalha, quando e quanto tempo ──
                _secao('Batalha'),
                _ref(
                  'Projeto / Plano de ação',
                  _projectId,
                  [
                    for (final p in d.projetos)
                      (
                        p.id,
                        '${p.icone ?? TipoProjeto.fromApi(p.tipo).emoji} ${p.titulo} · ${TipoProjeto.fromApi(p.tipo).label}',
                      ),
                  ],
                  (v) => setState(() {
                    _projectId = v;
                    if (_batalhaId != null && !batalhasDoProjeto(d, v).any((b) => b.id == _batalhaId)) {
                      _batalhaId = null;
                    }
                  }),
                ),
                if (_projectId != null)
                  batalhasDoProjeto(d, _projectId).isEmpty
                      ? Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(
                            'Este projeto ainda não tem batalhas vitais — defina-as na página do projeto.',
                            style: alnText(12, color: kAlnTextSec),
                          ),
                        )
                      : _ref(
                          'Batalha vital',
                          _batalhaId,
                          [for (final b in batalhasDoProjeto(d, _projectId)) (b.id, '⚔️ ${b.titulo}')],
                          (v) => setState(() {
                            _batalhaId = v;
                            if (v != null) _vital = true;
                          }),
                        ),
                if (_vital &&
                    _projectId == null &&
                    _batalhaId == null &&
                    _visionId == null &&
                    _identityId == null &&
                    _pillarId == null &&
                    !_top3)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      '⚔️ Vital sem conexão vale XP de tarefa comum. Ligue a um projeto, batalha, visão ou ID.',
                      style: alnText(12, color: kAlnGold),
                    ),
                  ),
                _data('Data prazo', _prazo, (v) => setState(() => _prazo = v)),
                const SizedBox(height: 10),
                _numero(_esperado, 'Tempo esperado (min)', hint: 'Entra na carga do dia'),
                const SizedBox(height: 10),
                TextField(
                  controller: _primeiroPasso,
                  textCapitalization: TextCapitalization.sentences,
                  style: alnText(14),
                  decoration: alnInputDecoration(
                    label: '👣 Primeiro passo (5 min)',
                    hint: 'A menor ação que tira a tarefa do zero',
                  ),
                ),
                _secao('Imagens'),
                _imagensSecao(),
                _secao('Prioridade'),
                _chips(
                  PrioridadeSonho.values,
                  _prioridade,
                  (p) => '${p.emoji} ${p.label}',
                  (v) => setState(() => _prioridade = v),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: kAlnTextSec,
                    side: const BorderSide(color: kAlnBorder),
                  ),
                  onPressed: () => setState(() => _maisDetalhes = !_maisDetalhes),
                  icon: Icon(_maisDetalhes ? Icons.expand_less_rounded : Icons.expand_more_rounded),
                  label: Text(
                    _maisDetalhes ? 'Menos detalhes' : 'Mais detalhes (tipo, status, datas, recorrência, conexões…)',
                  ),
                ),
                if (_maisDetalhes) ...[
                  _secao('Tipo de tarefa'),
                  _chips(TipoTarefa.values, _tipo, (t) => '${t.emoji} ${t.label}', (v) => setState(() => _tipo = v)),
                  _secao('Status'),
                  _chips(
                    StatusTarefa.values,
                    _status,
                    (s) => '${s.emoji} ${s.label}',
                    (v) => setState(() => _status = v ?? StatusTarefa.aFazer),
                    limpar: false,
                  ),
                  _secao('Datas'),
                  _data(_evento ? 'Início do evento' : 'Data de início', _inicio, (v) => setState(() => _inicio = v)),
                  const SizedBox(height: 8),
                  _data(_evento ? 'Fim do evento' : 'Data fim', _fim, (v) => setState(() => _fim = v)),
                  _secao('Tempo'),
                  _numero(_gasto, 'Tempo gasto (min)'),
                  const SizedBox(height: 10),
                  Text('Bloco de tempo', style: alnText(12, color: kAlnTextSec)),
                  const SizedBox(height: 6),
                  _chips(BlocoTempo.values, _bloco, (b) => '${b.emoji} ${b.label}', (v) => setState(() => _bloco = v)),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _horario,
                    style: alnText(14),
                    decoration: alnInputDecoration(label: 'Horário (HH:MM)', hint: '09:00'),
                  ),
                  _secao('Energia que exige'),
                  _chips(
                    EnergiaTarefa.values,
                    _energia,
                    (e) => '${e.emoji} ${e.label}',
                    (v) => setState(() => _energia = v),
                  ),
                  _secao('Recorrência'),
                  _chips(
                    Recorrencia.values,
                    _recorrencia,
                    (r) => r.label,
                    (v) => setState(() => _recorrencia = v ?? Recorrencia.nenhuma),
                    limpar: false,
                  ),
                  if (_recorrencia != Recorrencia.nenhuma) ...[
                    const SizedBox(height: 10),
                    _numero(_intervalo, 'Frequência: a cada quantos ${_recorrencia.unidade}', hint: '1'),
                    const SizedBox(height: 6),
                    Text(
                      'Ao concluir, a próxima ocorrência é criada automaticamente.',
                      style: alnText(12, color: kAlnTextSec),
                    ),
                  ],
                  _secao('Conexões'),
                  _ref('Hábito', _habitId, [
                    for (final h in d.habitos) (h.id, '🔁 ${h.titulo}'),
                  ], (v) => setState(() => _habitId = v)),
                  _ref('Avatar (ID Pessoal)', _identityId, [
                    for (final i in d.identidades) (i.id, '${i.icone ?? '🧬'} ${i.titulo}'),
                  ], (v) => setState(() => _identityId = v)),
                  _ref('Visão / Grande sonho', _visionId, [
                    for (final v in d.visoes) (v.id, '${v.icone ?? '✨'} ${v.titulo}'),
                  ], (v) => setState(() => _visionId = v)),
                  _ref('Pilar', _pillarId, [
                    for (final p in d.pilares) (p.id, '${p.icone ?? '🏛️'} ${p.titulo}'),
                  ], (v) => setState(() => _pillarId = v)),
                  _ref('Livro / Curso', _materialId, [
                    for (final m in d.materiais)
                      (
                        m.id,
                        '${m.tipo == 'curso' ? '🎓' : '📖'} ${m.titulo}${m.habilidade != null ? ' · ${m.habilidade}' : ''}',
                      ),
                  ], (v) => setState(() => _materialId = v)),
                  _ref('Reunião / Sprint', _reuniaoId, [
                    for (final r in d.reunioes)
                      (
                        r.id,
                        '${r.tipo == 'sprint' ? '🏃' : '🗓️'} ${r.titulo}${r.projeto != null ? ' · ${r.projeto}' : ''}',
                      ),
                  ], (v) => setState(() => _reuniaoId = v)),
                  _ref('Cliente', _clienteId, [
                    for (final c in d.de(TipoCadastro.cliente)) (c.id, cad(c)),
                  ], (v) => setState(() => _clienteId = v)),
                  _ref('Consultoria', _consultoriaId, [
                    for (final c in d.de(TipoCadastro.consultoria)) (c.id, cad(c)),
                  ], (v) => setState(() => _consultoriaId = v)),
                  TextField(
                    controller: _responsavel,
                    style: alnText(14),
                    decoration: alnInputDecoration(label: 'Responsável'),
                  ),
                  _secao('Nota rápida'),
                  TextField(
                    controller: _nota,
                    minLines: 2,
                    maxLines: 8,
                    textCapitalization: TextCapitalization.sentences,
                    style: alnText(14),
                    decoration: alnInputDecoration(hint: 'Ideias, roteiro, contexto…'),
                  ),
                ],

                // ── Conteúdo: só para tarefas do tipo Conteúdo ──
                if (_conteudo) ...[
                  _secao('Conteúdo'),
                  _chips(
                    TipoConteudo.values,
                    _tipoConteudo,
                    (t) => '${t.emoji} ${t.label}',
                    (v) => setState(() => _tipoConteudo = v),
                  ),
                  const SizedBox(height: 12),
                  Text('Status do conteúdo', style: alnText(12, color: kAlnTextSec)),
                  const SizedBox(height: 6),
                  _chips(
                    StatusConteudo.values,
                    _statusConteudo,
                    (s) => '${s.emoji} ${s.label}',
                    (v) => setState(() => _statusConteudo = v),
                  ),
                  const SizedBox(height: 12),
                  _ref('Canal', _canalId, [
                    for (final c in d.de(TipoCadastro.canal)) (c.id, cad(c)),
                  ], (v) => setState(() => _canalId = v)),
                  _ref('Tema do conteúdo', _temaId, [
                    for (final c in d.de(TipoCadastro.tema)) (c.id, cad(c)),
                  ], (v) => setState(() => _temaId = v)),
                  // A tela de cadastros fica fora das rotas do ImobGrowth web.
                  if (!isImobInfraOnlyOf(context) &&
                      (d.de(TipoCadastro.canal).isEmpty || d.de(TipoCadastro.tema).isEmpty))
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () async {
                          await context.push('/alinhamento/tarefas/cadastros');
                          ref.invalidate(tarefasVitaisProvider);
                        },
                        icon: const Icon(Icons.hub_outlined, size: 16),
                        label: const Text('Cadastrar canais e temas'),
                      ),
                    ),
                  TextField(
                    controller: _link,
                    keyboardType: TextInputType.url,
                    style: alnText(14),
                    decoration: alnInputDecoration(label: 'Link do conteúdo', hint: 'https://…'),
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
                            _editando ? 'Salvar alterações' : 'Criar tarefa',
                            style: alnText(15, weight: FontWeight.w700),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Batalhas vitais de um projeto (para o seletor da tarefa).
List<BatalhaRef> batalhasDoProjeto(TarefasDados d, String? projectId) =>
    projectId == null ? const [] : d.batalhas.where((b) => b.projectId == projectId).toList();
