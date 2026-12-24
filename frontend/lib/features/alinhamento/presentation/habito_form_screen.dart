import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/widgets/flow_app_bar_title.dart';

import '../data/alinhamento_repository.dart';
import '../data/identidade.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'habval_widgets.dart';
import 'habitos_fluidos_widgets.dart';
import 'rotina_widgets.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

/// Cadastro/edição de um hábito (tarefa diária com agenda, blocos de tempo e versão mini).
class HabitoFormScreen extends ConsumerWidget {
  final String? habitoId;

  /// Pilar pré-selecionado (novo hábito criado a partir de um pilar).
  final String? pillarIdInicial;

  /// Meta pré-selecionada (hábito criado como processo vital de uma meta).
  final String? goalIdInicial;

  /// ID pré-selecionado (prove o ID com uma pequena vitória diária) e se começa pela versão mini.
  final String? identityIdInicial;
  final bool miniInicial;
  const HabitoFormScreen({
    super.key,
    this.habitoId,
    this.pillarIdInicial,
    this.goalIdInicial,
    this.identityIdInicial,
    this.miniInicial = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(habitosProvider)
        .when(
          loading: () => const Scaffold(
            backgroundColor: kAlnBackground,
            body: Center(child: CircularProgressIndicator(color: kAlnPrimary)),
          ),
          error: (e, _) => Scaffold(
            backgroundColor: kAlnBackground,
            appBar: AppBar(backgroundColor: Colors.transparent),
            body: FlowErrorView(error: e, onRetry: () => ref.invalidate(habitosProvider)),
          ),
          data: (d) {
            Tarefa? habito;
            if (habitoId != null) {
              for (final h in d.habitos) {
                if (h.id == habitoId) habito = h;
              }
              if (habito == null) {
                return Scaffold(
                  backgroundColor: kAlnBackground,
                  appBar: AppBar(backgroundColor: Colors.transparent),
                  body: Center(
                    child: Text('Hábito não encontrado.', style: alnText(14, color: kAlnTextSec)),
                  ),
                );
              }
            }
            return _Form(
              habito: habito,
              dados: d,
              pillarIdInicial: pillarIdInicial,
              goalIdInicial: goalIdInicial,
              identityIdInicial: identityIdInicial,
              miniInicial: miniInicial,
            );
          },
        );
  }
}

class _Form extends ConsumerStatefulWidget {
  final Tarefa? habito;
  final HabitosDados dados;
  final String? pillarIdInicial;
  final String? goalIdInicial;
  final String? identityIdInicial;
  final bool miniInicial;
  const _Form({
    required this.habito,
    required this.dados,
    this.pillarIdInicial,
    this.goalIdInicial,
    this.identityIdInicial,
    this.miniInicial = false,
  });

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  late final _titulo = TextEditingController(text: widget.habito?.titulo);
  late String _unidadeHabito = widget.habito?.unidadeHabito ?? 'min';
  late final _ideal = TextEditingController(
    text: _numD(widget.habito?.qtdIdeal ?? widget.habito?.minutos.toDouble()),
  );
  late final _mini = TextEditingController(
    text: widget.habito == null && widget.miniInicial
        ? '5'
        : _numD(widget.habito?.qtdMini ?? widget.habito?.versaoMini?.toDouble()),
  );
  late final _gatilho = TextEditingController(text: widget.habito?.gatilho);
  late final _desejo = TextEditingController(text: widget.habito?.desejo);
  late final _recompensa = TextEditingController(text: widget.habito?.recompensa);
  late int? _motivacao = widget.habito?.motivacao;
  late Map<String, int> _simplicidade = {...?widget.habito?.simplicidade};
  late String? _ritualId = widget.habito?.ritualId;
  late String? _skillId = widget.habito?.skillId;
  late bool _ativo = widget.habito?.ativo ?? true;
  late bool _vital = widget.habito?.vital ?? false;
  late final Set<int> _dias = {...?widget.habito?.diasFixos};
  late int _frequencia = widget.habito?.frequenciaSemanal ?? 7;
  late BlocoTempo? _bloco = widget.habito?.bloco;
  late String? _horario = widget.habito?.horario;
  late final Set<String> _pillarIds = {
    ...?widget.habito?.pillarIds,
    if (widget.habito?.pillarId != null) widget.habito!.pillarId!,
    if (widget.pillarIdInicial != null) widget.pillarIdInicial!,
  };
  late String? _identityId = widget.habito?.identityId ?? widget.identityIdInicial;
  late String? _goalId = widget.habito?.goalId ?? widget.goalIdInicial;
  late String? _livroId = widget.habito?.livroId;
  late bool _mauHabito = widget.habito?.mauHabito ?? false;
  late final _gatilhoRecaida = TextEditingController(text: widget.habito?.gatilhoRecaida);
  late final _comoEvitar = TextEditingController(text: widget.habito?.comoEvitar);
  late final Map<String, dynamic> _plano = {
    'nivelConsciencia': widget.habito?.nivelConsciencia,
    'cenarioIdeal': widget.habito?.cenarioIdeal,
    'cenarioReduzido': widget.habito?.cenarioReduzido,
    'cenarioMinimo': widget.habito?.cenarioMinimo,
    'respostaRapida': widget.habito?.respostaRapida,
    'substituicao': widget.habito?.substituicao,
    'consequencia': widget.habito?.consequencia,
    'revisaoFuncionou': widget.habito?.revisaoFuncionou,
    'revisaoMelhorar': widget.habito?.revisaoMelhorar,
  };
  bool _salvando = false;

  bool get _editando => widget.habito != null;

  static String _numD(double? v) {
    if (v == null || v == 0) return '';
    return v == v.roundToDouble() ? '${v.toInt()}' : v.toStringAsFixed(1).replaceAll('.', ',');
  }

  @override
  void dispose() {
    _titulo.dispose();
    _ideal.dispose();
    _mini.dispose();
    _gatilho.dispose();
    _desejo.dispose();
    _recompensa.dispose();
    _gatilhoRecaida.dispose();
    _comoEvitar.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    if (_titulo.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Dê um nome ao hábito.')));
      return;
    }
    final idealVal = double.tryParse(_ideal.text.trim().replaceAll(',', '.')) ?? 0;
    final miniVal = double.tryParse(_mini.text.trim().replaceAll(',', '.'));
    if (miniVal != null && idealVal > 0 && miniVal > idealVal) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('A versão mini deve ser menor que a meta ideal.')));
      return;
    }
    final porTempo = _unidadeHabito == 'min';
    setState(() => _salvando = true);
    final dias = _dias.toList()..sort();
    final data = <String, dynamic>{
      ..._plano,
      'titulo': _titulo.text.trim(),
      'diaria': true,
      'ativo': _ativo,
      'vital': _vital,
      'diasFixos': dias.isEmpty ? null : dias.join(','),
      // Com dias fixos, a frequência é a quantidade de dias escolhidos.
      'frequenciaSemanal': dias.isEmpty ? _frequencia : dias.length,
      'bloco': _bloco?.api,
      'horario': _horario,
      'unidadeHabito': _unidadeHabito,
      'qtdIdeal': idealVal,
      'qtdMini': miniVal,
      'minutos': porTempo ? idealVal.round() : 0,
      'versaoMini': miniVal?.round(),
      'pillarId': _pillarIds.firstOrNull,
      'pillarIds': _pillarIds.isEmpty ? null : _pillarIds.join(','),
      'goalId': _goalId,
      'livroId': _livroId,
      'gatilho': _gatilho.text.trim(),
      'desejo': _desejo.text.trim(),
      'recompensa': _recompensa.text.trim(),
      'motivacao': _motivacao,
      'simplicidade': _simplicidade.isEmpty ? null : _simplicidade,
      'ritualId': _ritualId,
      'skillId': _skillId,
      'mauHabito': _mauHabito,
      'gatilhoRecaida': _gatilhoRecaida.text.trim().isEmpty ? null : _gatilhoRecaida.text.trim(),
      'comoEvitar': _comoEvitar.text.trim().isEmpty ? null : _comoEvitar.text.trim(),
    };
    try {
      final repo = ref.read(alinhamentoRepositoryProvider);
      if (_editando) {
        await repo.updateRegistro('tarefa', widget.habito!.id, {...data, 'identityId': _identityId});
      } else {
        await repo.addRegistro('tarefa', data, identityId: _identityId);
      }
      ref.invalidate(habitosProvider);
      ref.invalidate(hojeProvider);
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
        title: Text('Excluir hábito?', style: alnText(17, weight: FontWeight.w800)),
        content: Text(
          'O histórico de dias vencidos deste hábito também será apagado. '
          'Se quiser só pausar, use o botão "Ativo".',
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
    await ref.read(alinhamentoRepositoryProvider).removeRegistro('tarefa', widget.habito!.id);
    ref.invalidate(habitosProvider);
    if (mounted) context.pop();
  }

  Future<void> _escolherHorario() async {
    final partes = (_horario ?? '07:00').split(':');
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: int.parse(partes[0]), minute: int.parse(partes[1])),
    );
    if (t == null) return;
    setState(() {
      _horario = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
      // Sugere o bloco pelo horário, se ainda não escolhido.
      _bloco ??= t.hour < 12 ? BlocoTempo.manha : (t.hour < 18 ? BlocoTempo.tarde : BlocoTempo.noite);
    });
  }

  Widget _chip(String label, bool sel, VoidCallback onTap, {Widget? avatar}) => ChoiceChip(
    selected: sel,
    onSelected: (_) => onTap(),
    avatar: avatar,
    label: Text(label),
    labelStyle: alnText(12.5, weight: FontWeight.w600, color: sel ? Colors.white : kAlnTextSec),
    selectedColor: kAlnPrimary.withValues(alpha: 0.35),
    backgroundColor: kAlnSurface,
    side: BorderSide(color: sel ? kAlnPrimary : kAlnBorder),
    showCheckmark: false,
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
        title: FlowAppBarTitle(
          title: _editando ? 'Editar hábito' : 'Novo hábito',
          icon: Icons.repeat_rounded,
          gradientColors: const [kAlnPrimary, kAlnSurfaceAlt],
        ),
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
            decoration: alnInputDecoration(label: 'Hábito', hint: 'Ex: Escrever 500 palavras'),
          ),
          Container(
            margin: const EdgeInsets.only(top: 12, bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: kAlnSurface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _mauHabito ? const Color(0xFFEF4444).withValues(alpha: 0.5) : kAlnBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Tipo de Hábito', style: alnText(13, weight: FontWeight.w700)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => setState(() => _mauHabito = false),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                          decoration: BoxDecoration(
                            color: !_mauHabito ? kAlnPrimary.withValues(alpha: 0.2) : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: !_mauHabito ? kAlnPrimary : kAlnBorder),
                          ),
                          child: Column(
                            children: [
                              const Text('🟢', style: TextStyle(fontSize: 18)),
                              const SizedBox(height: 4),
                              Text(
                                'Hábito Positivo',
                                style: alnText(
                                  12,
                                  weight: FontWeight.w700,
                                  color: !_mauHabito ? Colors.white : kAlnTextSec,
                                ),
                              ),
                              Text('Construir rotina', style: alnText(10.5, color: kAlnTextSec)),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: InkWell(
                        onTap: () => setState(() => _mauHabito = true),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                          decoration: BoxDecoration(
                            color: _mauHabito ? const Color(0xFFEF4444).withValues(alpha: 0.2) : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: _mauHabito ? const Color(0xFFEF4444) : kAlnBorder),
                          ),
                          child: Column(
                            children: [
                              const Text('🛡️', style: TextStyle(fontSize: 18)),
                              const SizedBox(height: 4),
                              Text(
                                'Anti-Hábito / Mau Hábito',
                                style: alnText(
                                  12,
                                  weight: FontWeight.w700,
                                  color: _mauHabito ? const Color(0xFFFCA5A5) : kAlnTextSec,
                                ),
                              ),
                              Text('Eliminar / Dia Limpo', style: alnText(10.5, color: kAlnTextSec)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (_mauHabito) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Anti-hábitos monitoram dias limpos (resistidos) e alimentam a Corrente de Maus Hábitos semanal. Cada dia sem recair é uma vitória!',
                    style: alnText(11.5, color: const Color(0xFFFCA5A5)),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _gatilhoRecaida,
                    textCapitalization: TextCapitalization.sentences,
                    style: alnText(14),
                    decoration: alnInputDecoration(
                      label: '⚠️ Gatilho de recaída',
                      hint: 'Ex: Tédio à noite, estresse após reunião, celular na cama',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _comoEvitar,
                    textCapitalization: TextCapitalization.sentences,
                    style: alnText(14),
                    decoration: alnInputDecoration(
                      label: '🛡️ Como evitar / Estratégia de defesa',
                      hint: 'Ex: Deixar o celular na sala, tomar um copo d\'água, fazer 10 flexões',
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeThumbColor: kAlnPrimary,
            value: _ativo,
            title: Text('Ativo', style: alnText(14, weight: FontWeight.w600)),
            subtitle: Text(
              _ativo ? 'Aparece na tela Hoje nos dias da agenda.' : 'Pausado: guarda o histórico, sem cobrar.',
              style: alnText(12, color: kAlnTextSec),
            ),
            onChanged: (v) => setState(() => _ativo = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeThumbColor: kAlnPrimary,
            value: _vital,
            title: Text('⚔️ Batalha vital', style: alnText(14, weight: FontWeight.w600)),
            subtitle: Text(
              'Hábito essencial: conta no ritmo da coerência e rende bônus de sequência.',
              style: alnText(12, color: kAlnTextSec),
            ),
            onChanged: (v) => setState(() => _vital = v),
          ),
          _titulo2('Dias fixos'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < 7; i++)
                _chip(kDiasSemanaCurto[i], _dias.contains(i), () {
                  setState(() => _dias.contains(i) ? _dias.remove(i) : _dias.add(i));
                }),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            _dias.isEmpty
                ? 'Sem dias fixos: use a frequência semanal abaixo.'
                : '${_dias.length}×/semana nos dias escolhidos.',
            style: alnText(12, color: kAlnTextSec),
          ),
          if (_dias.isEmpty) ...[
            _titulo2('Frequência semanal'),
            Row(
              children: [
                IconButton.filledTonal(
                  onPressed: _frequencia > 1 ? () => setState(() => _frequencia--) : null,
                  icon: const Icon(Icons.remove_rounded),
                ),
                const SizedBox(width: 12),
                Text(
                  _frequencia >= 7 ? 'Todos os dias' : '$_frequencia× por semana',
                  style: alnText(15, weight: FontWeight.w700),
                ),
                const SizedBox(width: 12),
                IconButton.filledTonal(
                  onPressed: _frequencia < 7 ? () => setState(() => _frequencia++) : null,
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
            ),
          ],
          _titulo2('Bloco de tempo'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final b in BlocoTempo.values)
                _chip(
                  b.label,
                  _bloco == b,
                  () => setState(() => _bloco = _bloco == b ? null : b),
                  avatar: Text(b.emoji),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: kAlnBorder),
                ),
                onPressed: _escolherHorario,
                icon: const Icon(Icons.schedule_rounded, size: 18),
                label: Text(_horario ?? 'Definir horário'),
              ),
              if (_horario != null)
                IconButton(
                  tooltip: 'Remover horário',
                  icon: const Icon(Icons.close_rounded, size: 18, color: kAlnTextSec),
                  onPressed: () => setState(() => _horario = null),
                ),
            ],
          ),
          _titulo2('Meta diária & Unidade de medida'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (un, rotulo) in const [
                ('min', '⏱️ Minutos (min)'),
                ('L', '💧 Litros (L)'),
                ('ml', '🥤 Mililitros (ml)'),
                ('páginas', '📖 Páginas'),
                ('km', '🏃 Quilômetros (km)'),
                ('vezes', '🔢 Vezes / Repetições'),
                ('un', '📦 Unidades'),
              ])
                _chip(
                  rotulo,
                  _unidadeHabito == un,
                  () => setState(() => _unidadeHabito = un),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _ideal,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: alnText(14),
                  decoration: alnInputDecoration(
                    label: _unidadeHabito == 'min'
                        ? 'Tempo ideal (min)'
                        : 'Meta ideal ($_unidadeHabito)',
                    hint: _unidadeHabito == 'L'
                        ? '2'
                        : (_unidadeHabito == 'ml' ? '2000' : '30'),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _mini,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: alnText(14),
                  decoration: alnInputDecoration(
                    label: 'Versão mini ($_unidadeHabito)',
                    hint: _unidadeHabito == 'L'
                        ? '1'
                        : (_unidadeHabito == 'ml' ? '1000' : '5'),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'A versão mini é o mínimo para não quebrar a corrente nos dias difíceis (ex: beber pelo menos 1 L de água ou ler 5 páginas).',
            style: alnText(12, color: kAlnTextSec),
          ),
          _titulo2('🧩 Anatomia do hábito'),
          Text(
            'Comportamento = Motivação + Habilidade + Gatilho. Estímulo → Desejo → Resposta (o hábito) → Recompensa.',
            style: alnText(12, color: kAlnTextSec),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _gatilho,
            textCapitalization: TextCapitalization.sentences,
            style: alnText(14),
            decoration: alnInputDecoration(
              label: '🔔 Gatilho (estímulo) — "Depois de…"',
              hint: 'Depois de tomar o café',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _desejo,
            textCapitalization: TextCapitalization.sentences,
            style: alnText(14),
            decoration: alnInputDecoration(
              label: '💭 Desejo — que estado interno você busca?',
              hint: 'Me sentir no controle',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _recompensa,
            textCapitalization: TextCapitalization.sentences,
            style: alnText(14),
            decoration: alnInputDecoration(
              label: '🎁 Recompensa — o que te satisfaz logo depois?',
              hint: 'Um café especial / riscar no app',
            ),
          ),
          const SizedBox(height: 12),
          Text('🔥 Motivação para este hábito', style: alnText(13, weight: FontWeight.w600)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            children: [
              for (var n = 1; n <= 5; n++)
                _chip('$n', _motivacao == n, () => setState(() => _motivacao = _motivacao == n ? null : n)),
            ],
          ),
          _titulo2('🪶 Os 6 elementos da simplicidade'),
          SimplicidadeEditor(valores: _simplicidade, onChanged: (v) => setState(() => _simplicidade = v)),
          _titulo2('🎬 Rotina de pré-performance'),
          RitualSelector(ritualId: _ritualId, onChanged: (v) => setState(() => _ritualId = v)),
          _titulo2('🧠 Habilidade que exercita'),
          HabilidadeSelector(skillId: _skillId, onChanged: (v) => setState(() => _skillId = v)),
          HabitoFluidoEditor(valores: _plano, mauHabito: _mauHabito),
          _titulo2('Pilares da vida (pode selecionar mais de um)'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final p in d.pilares)
                _chip(
                  p.titulo,
                  _pillarIds.contains(p.id),
                  () => setState(() {
                    if (_pillarIds.contains(p.id)) {
                      _pillarIds.remove(p.id);
                    } else {
                      _pillarIds.add(p.id);
                    }
                  }),
                  avatar: Text(p.icone ?? '🏛️'),
                ),
            ],
          ),
          _MetaSelector(value: _goalId, onChanged: (v) => setState(() => _goalId = v)),
          if (d.livros.isNotEmpty) ...[
            _titulo2('📚 Livro conectado (Biblioteca do 2º Cérebro)'),
            DropdownButtonFormField<String?>(
              initialValue: d.livros.any((l) => l.id == _livroId) ? _livroId : null,
              isExpanded: true,
              dropdownColor: kAlnSurfaceAlt,
              style: alnText(14),
              decoration: alnInputDecoration(
                label: 'Livro que está lendo neste hábito',
              ),
              items: [
                DropdownMenuItem<String?>(
                  value: null,
                  child: Text('Nenhum livro vinculado', style: alnText(14, color: kAlnTextSec)),
                ),
                for (final l in d.livros)
                  DropdownMenuItem<String?>(
                    value: l.id,
                    child: Text(
                      '${l.status == 'lendo' ? '📖 ' : l.status == 'lido' ? '✅ ' : '📌 '}${l.titulo}${l.autor != null ? ' (${l.autor})' : ''}${l.conta != null ? ' · 📦 ${l.conta}' : ''}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) => setState(() => _livroId = v),
            ),
          ],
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
                    avatar: Text(i.icone ?? '🧬'),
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
                  : Text(_editando ? 'Salvar alterações' : 'Criar hábito', style: alnText(15, weight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _titulo2(String t) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Text(
      t.toUpperCase(),
      style: alnText(10.5, weight: FontWeight.w800, color: kAlnPrimary, spacing: 1.2),
    ),
  );
}

/// Meta (resultado vital) que este hábito move — vira processo vital da meta.
class _MetaSelector extends ConsumerWidget {
  final String? value;
  final ValueChanged<String?> onChanged;
  const _MetaSelector({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final metas = (ref.watch(metasProvider).valueOrNull?.metas ?? const <Meta>[]).where((m) => !m.atingida).toList();
    if (metas.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: DropdownButtonFormField<String?>(
        initialValue: metas.any((m) => m.id == value) ? value : null,
        isExpanded: true,
        dropdownColor: kAlnSurfaceAlt,
        style: alnText(14),
        decoration: alnInputDecoration(label: 'Meta que este hábito move'),
        items: [
          DropdownMenuItem<String?>(
            value: null,
            child: Text('Nenhuma', style: alnText(14, color: kAlnTextSec)),
          ),
          for (final m in metas)
            DropdownMenuItem<String?>(
              value: m.id,
              child: Text('${m.foco ? '⭐ ' : '🎯 '}${m.titulo}', overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: onChanged,
      ),
    );
  }
}
