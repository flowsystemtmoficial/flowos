import 'package:flutter/material.dart';

import '../data/identidade.dart';
import '../data/visao.dart' show toApiDate;
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';

/// Resultado dos diálogos de registro: campos alterados, ou exclusão.
class EdicaoRegistro {
  final Map<String, dynamic> dados;
  final bool excluir;
  const EdicaoRegistro(this.dados) : excluir = false;
  const EdicaoRegistro.excluir() : dados = const {}, excluir = true;
}

String? _apiDate(DateTime? d) => d == null ? null : toApiDate(d);

/// Esqueleto comum: título, conteúdo e ações Excluir/Cancelar/Salvar.
class _RegistroDialog extends StatelessWidget {
  final String titulo;
  final List<Widget> children;
  final VoidCallback onSalvar;
  const _RegistroDialog({required this.titulo, required this.children, required this.onSalvar});

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: kAlnSurfaceAlt,
    title: Text(titulo, style: alnText(17, weight: FontWeight.w800)),
    content: SizedBox(
      width: 420,
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: children),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, const EdicaoRegistro.excluir()),
        child: const Text('Excluir', style: TextStyle(color: Color(0xFFF87171))),
      ),
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
      FilledButton(
        style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
        onPressed: onSalvar,
        child: const Text('Salvar'),
      ),
    ],
  );
}

class _DataTile extends StatelessWidget {
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final DateTime? last;
  const _DataTile({required this.label, required this.value, required this.onChanged, this.last});

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: const Icon(Icons.event_rounded, color: kAlnGold),
    title: Text(label, style: alnText(12, color: kAlnTextSec)),
    subtitle: Text(value == null ? 'Não definida' : dataLonga(value!), style: alnText(14, weight: FontWeight.w600)),
    trailing: value == null
        ? null
        : IconButton(
            icon: const Icon(Icons.close_rounded, size: 18, color: kAlnTextSec),
            onPressed: () => onChanged(null),
          ),
    onTap: () async {
      final now = DateTime.now();
      final d = await showDatePicker(
        context: context,
        initialDate: value ?? now,
        firstDate: DateTime(1950),
        lastDate: last ?? DateTime(now.year + 30),
        locale: const Locale('pt', 'BR'),
      );
      if (d != null) onChanged(d);
    },
  );
}

// ── Meta ──────────────────────────────────────────────────────────────────────

Future<EdicaoRegistro?> editarMeta(
  BuildContext context,
  Meta meta, {
  List<VisaoOpcao> visoes = const [],
  List<VisaoOpcao> pilares = const [],
}) => showDialog<EdicaoRegistro>(
  context: context,
  builder: (_) => _MetaDialog(meta: meta, visoes: visoes, pilares: pilares),
);

class _MetaDialog extends StatefulWidget {
  final Meta meta;
  final List<VisaoOpcao> visoes;
  final List<VisaoOpcao> pilares;
  const _MetaDialog({required this.meta, this.visoes = const [], this.pilares = const []});

  @override
  State<_MetaDialog> createState() => _MetaDialogState();
}

class _MetaDialogState extends State<_MetaDialog> {
  late String? _visionId = widget.meta.visionId;
  late String? _pillarId = widget.meta.pillarId;
  late final _titulo = TextEditingController(text: widget.meta.titulo);
  late double _progresso = widget.meta.progresso.toDouble();
  late DateTime? _alvo = widget.meta.dataAlvo;
  late DateTime? _atingida = widget.meta.atingidaEm;

  @override
  Widget build(BuildContext context) => _RegistroDialog(
    titulo: 'Meta',
    onSalvar: () {
      if (_titulo.text.trim().isEmpty) return;
      Navigator.pop(
        context,
        EdicaoRegistro({
          'titulo': _titulo.text.trim(),
          'progresso': _progresso.round(),
          'dataAlvo': _apiDate(_alvo),
          'atingidaEm': _apiDate(_atingida),
          if (widget.visoes.isNotEmpty) 'visionId': _visionId,
          if (widget.pilares.isNotEmpty) 'pillarId': _pillarId,
        }),
      );
    },
    children: [
      TextField(
        controller: _titulo,
        style: alnText(14),
        decoration: alnInputDecoration(label: 'Meta'),
      ),
      const SizedBox(height: 16),
      Text('Progresso: ${_progresso.round()}%', style: alnText(13, weight: FontWeight.w600)),
      Slider(
        value: _progresso,
        max: 100,
        divisions: 20,
        activeColor: kAlnPrimary,
        onChanged: (v) => setState(() {
          _progresso = v;
          if (v >= 100) _atingida ??= DateTime.now();
        }),
      ),
      _DataTile(label: 'Data alvo', value: _alvo, onChanged: (d) => setState(() => _alvo = d)),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        activeThumbColor: kAlnPrimary,
        value: _atingida != null,
        title: Text('Meta atingida', style: alnText(14, weight: FontWeight.w600)),
        subtitle: _atingida == null ? null : Text(dataLonga(_atingida!), style: alnText(12, color: kAlnTextSec)),
        onChanged: (v) => setState(() {
          _atingida = v ? DateTime.now() : null;
          if (v) _progresso = 100;
        }),
      ),
      if (widget.visoes.isNotEmpty) ...[
        const SizedBox(height: 12),
        _VisaoSelector(visoes: widget.visoes, value: _visionId, onChanged: (v) => setState(() => _visionId = v)),
      ],
      if (widget.pilares.isNotEmpty) ...[
        const SizedBox(height: 12),
        _VisaoSelector(
          visoes: widget.pilares,
          value: _pillarId,
          label: 'Pilar da vida',
          vazio: 'Nenhum pilar',
          onChanged: (v) => setState(() => _pillarId = v),
        ),
      ],
    ],
  );
}

// ── Conquista / Marco ─────────────────────────────────────────────────────────

Future<EdicaoRegistro?> editarConquista(BuildContext context, Conquista c, {List<VisaoOpcao> visoes = const []}) =>
    showDialog<EdicaoRegistro>(
      context: context,
      builder: (_) => _ConquistaDialog(conquista: c, visoes: visoes),
    );

class _ConquistaDialog extends StatefulWidget {
  final Conquista conquista;
  final List<VisaoOpcao> visoes;
  const _ConquistaDialog({required this.conquista, this.visoes = const []});

  @override
  State<_ConquistaDialog> createState() => _ConquistaDialogState();
}

class _ConquistaDialogState extends State<_ConquistaDialog> {
  late String? _visionId = widget.conquista.visionId;
  late final _titulo = TextEditingController(text: widget.conquista.titulo);
  late bool _marco = widget.conquista.marco;
  late DateTime? _data = widget.conquista.data;

  @override
  Widget build(BuildContext context) => _RegistroDialog(
    titulo: 'Conquista',
    onSalvar: () {
      if (_titulo.text.trim().isEmpty) return;
      Navigator.pop(
        context,
        EdicaoRegistro({
          'titulo': _titulo.text.trim(),
          'tipo': _marco ? 'marco' : 'conquista',
          'data': _apiDate(_data),
          if (widget.visoes.isNotEmpty) 'visionId': _visionId,
        }),
      );
    },
    children: [
      TextField(
        controller: _titulo,
        style: alnText(14),
        decoration: alnInputDecoration(label: 'Conquista'),
      ),
      const SizedBox(height: 14),
      SegmentedButton<bool>(
        segments: const [
          ButtonSegment(value: false, label: Text('🏅 Conquista')),
          ButtonSegment(value: true, label: Text('🚩 Marco')),
        ],
        selected: {_marco},
        onSelectionChanged: (s) => setState(() => _marco = s.first),
      ),
      const SizedBox(height: 6),
      Text('Marcos são grandes viradas na jornada e valem mais XP.', style: alnText(11.5, color: kAlnTextSec)),
      _DataTile(label: 'Data', value: _data, last: DateTime.now(), onChanged: (d) => setState(() => _data = d)),
      if (widget.visoes.isNotEmpty) ...[
        const SizedBox(height: 12),
        _VisaoSelector(visoes: widget.visoes, value: _visionId, onChanged: (v) => setState(() => _visionId = v)),
      ],
    ],
  );
}

// ── Habilidade ────────────────────────────────────────────────────────────────

Future<EdicaoRegistro?> editarHabilidade(
  BuildContext context,
  Habilidade h, {
  List<VisaoOpcao> visoes = const [],
  List<VisaoOpcao> pilares = const [],
}) => showDialog<EdicaoRegistro>(
  context: context,
  builder: (_) => _HabilidadeDialog(habilidade: h, visoes: visoes, pilares: pilares),
);

class _HabilidadeDialog extends StatefulWidget {
  final Habilidade habilidade;
  final List<VisaoOpcao> visoes;
  final List<VisaoOpcao> pilares;
  const _HabilidadeDialog({required this.habilidade, this.visoes = const [], this.pilares = const []});

  @override
  State<_HabilidadeDialog> createState() => _HabilidadeDialogState();
}

class _HabilidadeDialogState extends State<_HabilidadeDialog> {
  late String? _visionId = widget.habilidade.visionId;
  late String? _pillarId = widget.habilidade.pillarId;
  late final _nome = TextEditingController(text: widget.habilidade.nome);
  late final _horas = TextEditingController(text: _fmtHoras(widget.habilidade.horas));
  late StatusHabilidade _status = widget.habilidade.status;

  static String _fmtHoras(double h) => h == h.roundToDouble() ? h.toInt().toString() : h.toString();

  @override
  Widget build(BuildContext context) => _RegistroDialog(
    titulo: 'Habilidade',
    onSalvar: () {
      if (_nome.text.trim().isEmpty) return;
      Navigator.pop(
        context,
        EdicaoRegistro({
          'nome': _nome.text.trim(),
          'status': _status.api,
          'horas': double.tryParse(_horas.text.replaceAll(',', '.')) ?? 0,
          if (widget.visoes.isNotEmpty) 'visionId': _visionId,
          if (widget.pilares.isNotEmpty) 'pillarId': _pillarId,
        }),
      );
    },
    children: [
      TextField(
        controller: _nome,
        style: alnText(14),
        decoration: alnInputDecoration(label: 'Habilidade'),
      ),
      const SizedBox(height: 14),
      Wrap(
        spacing: 8,
        children: [
          for (final s in StatusHabilidade.values)
            ChoiceChip(
              label: Text(s.label),
              selected: _status == s,
              selectedColor: kAlnPrimary.withValues(alpha: 0.35),
              backgroundColor: kAlnSurface,
              labelStyle: alnText(12.5, weight: FontWeight.w600, color: _status == s ? Colors.white : kAlnTextSec),
              showCheckmark: false,
              onSelected: (_) => setState(() => _status = s),
            ),
        ],
      ),
      const SizedBox(height: 14),
      TextField(
        controller: _horas,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        style: alnText(14),
        decoration: alnInputDecoration(label: 'Horas de estudo/prática'),
      ),
      if (widget.visoes.isNotEmpty) ...[
        const SizedBox(height: 12),
        _VisaoSelector(visoes: widget.visoes, value: _visionId, onChanged: (v) => setState(() => _visionId = v)),
      ],
      if (widget.pilares.isNotEmpty) ...[
        const SizedBox(height: 12),
        _VisaoSelector(
          visoes: widget.pilares,
          value: _pillarId,
          label: 'Pilar da vida',
          vazio: 'Nenhum pilar',
          onChanged: (v) => setState(() => _pillarId = v),
        ),
      ],
    ],
  );
}

// ── Tarefa ────────────────────────────────────────────────────────────────────

Future<EdicaoRegistro?> editarTarefa(
  BuildContext context,
  Tarefa t, {
  List<VisaoOpcao> visoes = const [],
  List<VisaoOpcao> pilares = const [],
}) => showDialog<EdicaoRegistro>(
  context: context,
  builder: (_) => _TarefaDialog(tarefa: t, visoes: visoes, pilares: pilares),
);

class _TarefaDialog extends StatefulWidget {
  final Tarefa tarefa;
  final List<VisaoOpcao> visoes;
  final List<VisaoOpcao> pilares;
  const _TarefaDialog({required this.tarefa, this.visoes = const [], this.pilares = const []});

  @override
  State<_TarefaDialog> createState() => _TarefaDialogState();
}

class _TarefaDialogState extends State<_TarefaDialog> {
  late String? _visionId = widget.tarefa.visionId;
  late String? _pillarId = widget.tarefa.pillarId;
  late final _titulo = TextEditingController(text: widget.tarefa.titulo);
  late final _minutos = TextEditingController(text: widget.tarefa.minutos == 0 ? '' : widget.tarefa.minutos.toString());
  late bool _vital = widget.tarefa.vital;
  late bool _diaria = widget.tarefa.diaria;
  late DateTime? _prevista = widget.tarefa.dataPrevista;
  late DateTime? _feita = widget.tarefa.feitaEm;

  @override
  Widget build(BuildContext context) => _RegistroDialog(
    titulo: 'Tarefa',
    onSalvar: () {
      if (_titulo.text.trim().isEmpty) return;
      Navigator.pop(
        context,
        EdicaoRegistro({
          'titulo': _titulo.text.trim(),
          'vital': _vital,
          'diaria': _diaria,
          'dataPrevista': _apiDate(_prevista),
          'feitaEm': _apiDate(_feita),
          'minutos': int.tryParse(_minutos.text.trim()) ?? 0,
          if (widget.visoes.isNotEmpty) 'visionId': _visionId,
          if (widget.pilares.isNotEmpty) 'pillarId': _pillarId,
        }),
      );
    },
    children: [
      TextField(
        controller: _titulo,
        style: alnText(14),
        decoration: alnInputDecoration(label: 'Tarefa'),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        activeThumbColor: kAlnPrimary,
        value: _vital,
        title: Text('⚔️ Batalha vital', style: alnText(14, weight: FontWeight.w600)),
        subtitle: Text('Tarefa essencial — vale XP extra.', style: alnText(12, color: kAlnTextSec)),
        onChanged: (v) => setState(() => _vital = v),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        activeThumbColor: kAlnPrimary,
        value: _diaria,
        title: Text('🔁 Diária', style: alnText(14, weight: FontWeight.w600)),
        subtitle: Text(
          _diaria
              ? 'Volta todo dia na tela Hoje. Cada dia vencido conta XP e sequência.'
              : 'Tarefa única: some depois de concluída.',
          style: alnText(12, color: kAlnTextSec),
        ),
        onChanged: (v) => setState(() => _diaria = v),
      ),
      if (!_diaria) ...[
        _DataTile(label: 'Data prevista', value: _prevista, onChanged: (d) => setState(() => _prevista = d)),
        _DataTile(label: 'Feita em', value: _feita, last: DateTime.now(), onChanged: (d) => setState(() => _feita = d)),
      ],
      const SizedBox(height: 6),
      TextField(
        controller: _minutos,
        keyboardType: TextInputType.number,
        style: alnText(14),
        decoration: alnInputDecoration(label: _diaria ? 'Tempo por dia (minutos)' : 'Tempo gasto (minutos)'),
      ),
      if (widget.visoes.isNotEmpty) ...[
        const SizedBox(height: 12),
        _VisaoSelector(visoes: widget.visoes, value: _visionId, onChanged: (v) => setState(() => _visionId = v)),
      ],
      if (widget.pilares.isNotEmpty) ...[
        const SizedBox(height: 12),
        _VisaoSelector(
          visoes: widget.pilares,
          value: _pillarId,
          label: 'Pilar da vida',
          vazio: 'Nenhum pilar',
          onChanged: (v) => setState(() => _pillarId = v),
        ),
      ],
    ],
  );
}

/// Visão (do ID) que o registro serve — elo Visão → ID → execução.
typedef VisaoOpcao = ({String id, String titulo, String? icone});

class _VisaoSelector extends StatelessWidget {
  final List<VisaoOpcao> visoes;
  final String? value;
  final ValueChanged<String?> onChanged;
  final String label;
  final String vazio;
  const _VisaoSelector({
    required this.visoes,
    required this.value,
    required this.onChanged,
    this.label = 'Serve à visão',
    this.vazio = 'Nenhuma visão específica',
  });

  @override
  Widget build(BuildContext context) {
    // Registro ligado a uma visão que não está mais no ID continua selecionável.
    final ids = visoes.map((v) => v.id).toSet();
    return DropdownButtonFormField<String?>(
      initialValue: value == null || ids.contains(value) ? value : null,
      isExpanded: true,
      dropdownColor: kAlnSurfaceAlt,
      style: alnText(14),
      decoration: alnInputDecoration(label: label),
      items: [
        DropdownMenuItem<String?>(
          value: null,
          child: Text(vazio, style: alnText(14, color: kAlnTextSec)),
        ),
        for (final v in visoes)
          DropdownMenuItem<String?>(
            value: v.id,
            child: Text('${v.icone ?? '✨'}  ${v.titulo}', overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: onChanged,
    );
  }
}
